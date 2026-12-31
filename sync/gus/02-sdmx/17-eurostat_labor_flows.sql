-- Pure Trino SQL sync of Eurostat quarterly labour market transition flows (lfsi_long_q): job-finding vs separation rates.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH finding_raw AS (
        SELECT
            'job_finding_rate' AS indicator_code,
            'Quarterly Job-Finding Rate (Unemp -> Emp, % of Unemp)' AS indicator_name,
            true AS higher_is_better,
            value AS val_map,
            status AS status_map,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'lfsi_long_q'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND s_adj = 'SA'
          AND wstatus = ARRAY['UNE_EMP']
          AND sex = ARRAY['T']
          AND unit = 'PC_UNE'
          AND since_time_period = '2018-Q1'
    ),
    separation_raw AS (
        SELECT
            'job_separation_rate' AS indicator_code,
            'Quarterly Job-Separation Rate (Emp -> Unemp, % of Emp)' AS indicator_name,
            false AS higher_is_better,
            value AS val_map,
            status AS status_map,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'lfsi_long_q'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND s_adj = 'SA'
          AND wstatus = ARRAY['EMP_UNE']
          AND sex = ARRAY['T']
          AND unit = 'PC_EMP'
          AND since_time_period = '2018-Q1'
    ),
    combined AS (
        SELECT * FROM finding_raw
        UNION ALL
        SELECT * FROM separation_raw
    ),
    unpacked AS (
        SELECT
            r.indicator_code,
            r.indicator_name,
            r.higher_is_better,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST(g.idx * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST(g.idx * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM combined r
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'lfsi_long_q' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'labor_market' AS domain,
        indicator_code,
        indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Total Economy' AS sector_name,
        'Q' AS frequency,
        CAST(date_parse(substr(period_str, 1, 4) || '-' || lpad(CAST((CAST(substr(period_str, 7, 1) AS integer) - 1) * 3 + 1 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        higher_is_better,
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
