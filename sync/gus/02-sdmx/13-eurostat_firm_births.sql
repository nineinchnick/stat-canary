-- Pure Trino SQL sync of Eurostat quarterly business registrations and bankruptcies (sts_rb_q) via JSON-stat 2.0.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['indic_bt'].category.index AS ind_idx,
            dimension['nace_r2'].category.index AS nace_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['nace_r2'].category.index) AS n_nace,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'sts_rb_q'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND indic_bt = ARRAY['REG', 'BKRT']
          AND nace_r2 = ARRAY['J', 'C']
          AND s_adj = 'SCA'
          AND unit = 'I21'
          AND since_time_period = '2021-Q1'
    ),
    unpacked AS (
        SELECT
            ib.code AS ind_code,
            n.code AS nace_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST(((ib.idx * r.n_nace + n.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST(((ib.idx * r.n_nace + n.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.ind_idx)) AS ib(code, idx)
        CROSS JOIN UNNEST(map_entries(r.nace_idx)) AS n(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'sts_rb_q' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'business_demography' AS domain,
        CASE ind_code WHEN 'REG' THEN 'firm_registrations' ELSE 'firm_bankruptcies' END AS indicator_code,
        CASE ind_code WHEN 'REG' THEN 'New Business Registrations Index (2021=100)' ELSE 'Business Bankruptcies Index (2021=100)' END AS indicator_name,
        nace_code AS sector_code,
        CASE WHEN nace_code = 'J' THEN 'knowledge_ai' ELSE 'physical_industrial' END AS sector_group,
        CASE nace_code WHEN 'J' THEN 'Information & Communication (J)' WHEN 'C' THEN 'Manufacturing (C)' ELSE nace_code END AS sector_name,
        'Q' AS frequency,
        CAST(date_parse(substr(period_str, 1, 4) || '-' || lpad(CAST((CAST(substr(period_str, 7, 1) AS integer) - 1) * 3 + 1 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'index_2021_100' AS unit,
        false AS is_rate_or_pct,
        ind_code = 'REG' AS higher_is_better,
        obs_status,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}-Q[1-4]$')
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
