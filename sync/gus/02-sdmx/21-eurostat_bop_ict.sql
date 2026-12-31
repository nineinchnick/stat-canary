-- Pure Trino SQL sync of Eurostat bilateral ICT services balance of payments (bop_c6_q, SI, MIO_EUR) for PL-DE mirror check.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['stk_flow'].category.index AS flow_idx,
            dimension['partner'].category.index AS part_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['partner'].category.index) AS n_part,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'bop_c6_q'
          AND geo = ARRAY['PL', 'DE']
          AND partner = ARRAY['PL', 'DE', 'WRL_REST']
          AND stk_flow = ARRAY['CRE', 'DEB']
          AND currency = 'MIO_EUR'
          AND sector10 = 'S1'
          AND sectpart = 'S1'
          AND bop_item = 'SI'
          AND since_time_period = '2021-Q1'
    ),
    unpacked AS (
        SELECT
            f.code AS flow_code,
            p.code AS partner_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST(((f.idx * r.n_part + p.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST(((f.idx * r.n_part + p.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.flow_idx)) AS f(code, idx)
        CROSS JOIN UNNEST(map_entries(r.part_idx)) AS p(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'bop_c6_q' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' ELSE geo_code END AS country_name,
        'trade' AS domain,
        'bop_ict_services' AS indicator_code,
        'Bilateral ICT Services Trade (EUR M)' AS indicator_name,
        partner_code || '|' || flow_code AS sector_code,
        'knowledge_ai' AS sector_group,
        'ICT Services (' || partner_code || ' ' || CASE flow_code WHEN 'CRE' THEN 'Exports' ELSE 'Imports' END || ')' AS sector_name,
        'Q' AS frequency,
        CAST(date_parse(substr(period_str, 1, 4) || '-' || lpad(CAST((CAST(substr(period_str, 7, 1) AS integer) - 1) * 3 + 1 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'EUR_M' AS unit,
        false AS is_rate_or_pct,
        true AS higher_is_better,
        obs_status,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}-Q[1-4]$')
      AND geo_code <> partner_code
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
