-- Pure Trino SQL sync of Eurostat monthly Ukrainian temporary-protection stocks by age cohort (migr_asytpsm).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['age'].category.index AS age_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'migr_asytpsm'
          AND geo = ARRAY['PL', 'DE', 'CZ', 'EU27_2020']
          AND citizen = 'UA'
          AND sex = ARRAY['T']
          AND age = ARRAY['TOTAL', 'Y_LT18', 'Y18-34', 'Y35-64']
          AND unit = 'PER'
          AND since_time_period = '2022-03'
    ),
    unpacked AS (
        SELECT
            a.code AS age_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST((a.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST((a.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.age_idx)) AS a(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'migr_asytpsm' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'CZ' THEN 'CZE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'CZ' THEN 'Czechia' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'demographics' AS domain,
        'ua_temp_protection' AS indicator_code,
        'Ukrainian Temporary Protection Beneficiaries' AS indicator_name,
        age_code AS sector_code,
        'cohort' AS sector_group,
        CASE age_code
            WHEN 'TOTAL' THEN 'All Ages'
            WHEN 'Y_LT18' THEN 'Under 18'
            WHEN 'Y18-34' THEN 'Ages 18-34'
            WHEN 'Y35-64' THEN 'Ages 35-64'
            ELSE age_code
        END AS sector_name,
        'M' AS frequency,
        CAST(date_parse(period_str || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'persons' AS unit,
        false AS is_rate_or_pct,
        true AS higher_is_better,
        obs_status,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}-\d{2}$')
) s
ON t.source_api = s.source_api
   AND t.dataset_code = s.dataset_code
   AND t.country_code = s.country_code
   AND t.indicator_code = s.indicator_code
   AND t.sector_code = s.sector_code
   AND t.frequency = s.frequency
   AND t.period_date = s.period_date
WHEN MATCHED AND (t.value IS DISTINCT FROM s.value OR t.obs_status IS DISTINCT FROM s.obs_status) THEN UPDATE SET
    value = s.value,
    obs_status = s.obs_status,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    source_api, dataset_code, country_code, country_name, domain, indicator_code, indicator_name,
    sector_code, sector_group, sector_name, frequency, period_date, value, unit, is_rate_or_pct, higher_is_better, obs_status, synced_at
) VALUES (
    s.source_api, s.dataset_code, s.country_code, s.country_name, s.domain, s.indicator_code, s.indicator_name,
    s.sector_code, s.sector_group, s.sector_name, s.frequency, s.period_date, s.value, s.unit, s.is_rate_or_pct, s.higher_is_better, s.obs_status, s.synced_at
);
