-- Pure Trino SQL sync of Eurostat enterprise AI adoption (isoc_eb_ai) via JSON-stat 2.0.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'isoc_eb_ai'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'DK', 'NL', 'EU27_2020']
          AND size_emp = 'GE10'
          AND indic_is = ARRAY['E_AI_TANY']
          AND unit = 'PC_ENT'
          AND since_time_period = '2021'
    ),
    unpacked AS (
        SELECT
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST(g.idx * r.n_time + tm.idx AS varchar)) AS value
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'isoc_eb_ai' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'DK' THEN 'DNK' WHEN 'NL' THEN 'NLD' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'DK' THEN 'Denmark' WHEN 'NL' THEN 'Netherlands' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'ai' AS domain,
        'ai_adoption' AS indicator_code,
        'Enterprises Using AI (10+ Employees)' AS indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'All Enterprises (10+)' AS sector_name,
        'A' AS frequency,
        CAST(date_parse(period_str || '-01-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        true AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}$')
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
