-- Pure Trino SQL sync of Eurostat monthly unemployment (Total & Youth <25) for EU peers via JSON-stat 2.0.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            dimension['age'].category.index AS age_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'une_rt_m'
          AND geo = ARRAY['FR', 'CZ', 'SE', 'EU27_2020']
          AND s_adj = 'SA'
          AND age = ARRAY['TOTAL', 'Y_LT25']
          AND sex = ARRAY['T']
          AND unit = 'PC_ACT'
          AND since_time_period = '2014-01'
    ),
    unpacked AS (
        SELECT
            a.code AS age_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST((a.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.age_idx)) AS a(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'une_rt_m' AS dataset_code,
        CASE geo_code WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'labor_market' AS domain,
        CASE age_code WHEN 'TOTAL' THEN 'unemp_total' ELSE 'unemp_youth' END AS indicator_code,
        CASE age_code WHEN 'TOTAL' THEN 'Unemployment Rate (Total 15+)' ELSE 'Youth Unemployment Rate (<25)' END AS indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Total Economy' AS sector_name,
        'M' AS frequency,
        CAST(date_parse(period_str || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        false AS higher_is_better,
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
WHEN MATCHED AND t.value IS DISTINCT FROM s.value THEN UPDATE SET
    value = s.value,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    source_api, dataset_code, country_code, country_name, domain, indicator_code, indicator_name,
    sector_code, sector_group, sector_name, frequency, period_date, value, unit, is_rate_or_pct, higher_is_better, synced_at
) VALUES (
    s.source_api, s.dataset_code, s.country_code, s.country_name, s.domain, s.indicator_code, s.indicator_name,
    s.sector_code, s.sector_group, s.sector_name, s.frequency, s.period_date, s.value, s.unit, s.is_rate_or_pct, s.higher_is_better, s.synced_at
);
