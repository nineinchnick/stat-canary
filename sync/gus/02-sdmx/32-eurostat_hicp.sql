-- Pure Trino SQL sync of Eurostat monthly HICP annual inflation rates (prc_hicp_manr: headline, core, energy, services).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['coicop'].category.index AS c_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'prc_hicp_manr'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND coicop = ARRAY['CP00', 'TOT_X_NRG_FOOD', 'NRG', 'SERV']
          AND since_time_period = '2014-01'
    ),
    unpacked AS (
        SELECT
            c.code AS coicop_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST((c.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST((c.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.c_idx)) AS c(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'prc_hicp_manr' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'prices' AS domain,
        'hicp_yoy' AS indicator_code,
        'HICP Annual Inflation Rate (Eurostat, YoY %)' AS indicator_name,
        CASE coicop_code
            WHEN 'CP00' THEN 'TOTAL'
            WHEN 'TOT_X_NRG_FOOD' THEN 'CORE'
            WHEN 'NRG' THEN 'ENERGY'
            WHEN 'SERV' THEN 'SERVICES'
            ELSE coicop_code
        END AS sector_code,
        'total' AS sector_group,
        CASE coicop_code
            WHEN 'CP00' THEN 'All Items (Headline HICP)'
            WHEN 'TOT_X_NRG_FOOD' THEN 'Core (ex Energy & Food)'
            WHEN 'NRG' THEN 'Energy'
            WHEN 'SERV' THEN 'Services'
            ELSE coicop_code
        END AS sector_name,
        'M' AS frequency,
        CAST(date_parse(period_str || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        false AS higher_is_better,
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
