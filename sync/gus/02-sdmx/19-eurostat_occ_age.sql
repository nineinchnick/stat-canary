-- Pure Trino SQL sync of Eurostat quarterly employment by ISCO-08 occupation, age, and working status (lfsq_egais).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['age'].category.index AS age_idx,
            dimension['wstatus'].category.index AS ws_idx,
            dimension['isco08'].category.index AS occ_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['wstatus'].category.index) AS n_ws,
            cardinality(dimension['isco08'].category.index) AS n_occ,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'lfsq_egais'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND isco08 = ARRAY['TOTAL', 'OC1', 'OC2', 'OC3', 'OC4', 'OC5', 'OC6', 'OC7', 'OC8', 'OC9']
          AND age = ARRAY['Y15-24', 'Y15-64']
          AND wstatus = ARRAY['EMP', 'SAL', 'SELF_NS']
          AND sex = ARRAY['T']
          AND unit = 'THS_PER'
          AND since_time_period = '2021-Q1'
    ),
    unpacked AS (
        SELECT
            a.code AS age_code,
            w.code AS ws_code,
            o.code AS occ_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST((((a.idx * r.n_ws + w.idx) * r.n_occ + o.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST((((a.idx * r.n_ws + w.idx) * r.n_occ + o.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.age_idx)) AS a(code, idx)
        CROSS JOIN UNNEST(map_entries(r.ws_idx)) AS w(code, idx)
        CROSS JOIN UNNEST(map_entries(r.occ_idx)) AS o(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'lfsq_egais' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'labor_market' AS domain,
        'lfs_occ_age' AS indicator_code,
        'LFS Employment by Occupation, Age & Status' AS indicator_name,
        occ_code || '|' || age_code || '|' || ws_code AS sector_code,
        CASE
            WHEN occ_code IN ('OC1', 'OC2', 'OC3', 'OC4') THEN 'knowledge_ai'
            WHEN occ_code IN ('OC6', 'OC7', 'OC8', 'OC9') THEN 'physical_industrial'
            WHEN occ_code = 'OC5' THEN 'trade_hospitality'
            ELSE 'total'
        END AS sector_group,
        CASE occ_code
            WHEN 'TOTAL' THEN 'All Occupations'
            WHEN 'OC1' THEN 'Managers (OC1)'
            WHEN 'OC2' THEN 'Professionals (OC2)'
            WHEN 'OC3' THEN 'Technicians (OC3)'
            WHEN 'OC4' THEN 'Clerical Support (OC4)'
            WHEN 'OC5' THEN 'Service & Sales (OC5)'
            WHEN 'OC6' THEN 'Skilled Agriculture (OC6)'
            WHEN 'OC7' THEN 'Craft & Trades (OC7)'
            WHEN 'OC8' THEN 'Plant & Machine Operators (OC8)'
            WHEN 'OC9' THEN 'Elementary Occupations (OC9)'
            ELSE occ_code
        END || ' (' || age_code || ', ' || ws_code || ')' AS sector_name,
        'Q' AS frequency,
        CAST(date_parse(substr(period_str, 1, 4) || '-' || lpad(CAST((CAST(substr(period_str, 7, 1) AS integer) - 1) * 3 + 1 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'thousands' AS unit,
        false AS is_rate_or_pct,
        true AS higher_is_better,
        obs_status,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}-Q[1-4]$')
      AND (
          ws_code = 'EMP'
          OR (age_code = 'Y15-64' AND occ_code IN ('TOTAL', 'OC2'))
      )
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
