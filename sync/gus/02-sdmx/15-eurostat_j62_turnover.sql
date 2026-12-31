-- Pure Trino SQL sync of Eurostat monthly services turnover indexes (sts_setu_m) across knowledge, BPO, and physical services.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['nace_r2'].category.index AS nace_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'sts_setu_m'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND indic_bt = ARRAY['NETTUR']
          AND nace_r2 = ARRAY['H', 'I', 'J62', 'J63', 'M69_M702', 'M71', 'M73', 'N78', 'N82']
          AND s_adj = 'SCA'
          AND unit = 'I21'
          AND since_time_period = '2021-01'
    ),
    unpacked AS (
        SELECT
            n.code AS nace_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST((n.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST((n.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.nace_idx)) AS n(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'sts_setu_m' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'services' AS domain,
        'services_turnover' AS indicator_code,
        'Services Turnover Index (2021=100)' AS indicator_name,
        nace_code AS sector_code,
        CASE
            WHEN nace_code IN ('J62', 'J63', 'M69_M702', 'M71', 'M73') THEN 'knowledge_ai'
            WHEN nace_code = 'H' THEN 'physical_industrial'
            WHEN nace_code = 'I' THEN 'trade_hospitality'
            ELSE 'other'
        END AS sector_group,
        CASE nace_code
            WHEN 'J62' THEN 'Computer Programming & Consultancy (J62)'
            WHEN 'J63' THEN 'Data Processing & Hosting (J63)'
            WHEN 'M69_M702' THEN 'Legal, Accounting & Management (M69-70.2)'
            WHEN 'M71' THEN 'Architecture & Engineering (M71)'
            WHEN 'M73' THEN 'Advertising & Market Research (M73)'
            WHEN 'N78' THEN 'Employment & Staffing Agencies (N78)'
            WHEN 'N82' THEN 'Office Admin & BPO Support (N82)'
            WHEN 'H' THEN 'Transportation & Storage (H)'
            WHEN 'I' THEN 'Accommodation & Food (I)'
            ELSE nace_code
        END AS sector_name,
        'M' AS frequency,
        CAST(date_parse(period_str || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'index_2021_100' AS unit,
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
