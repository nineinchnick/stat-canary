-- Pure Trino SQL sync of Eurostat Economic Sentiment & Business/Consumer Confidence (ei_bssi_m_r2, monthly SA).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['indic'].category.index AS ind_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'ei_bssi_m_r2'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND indic = ARRAY['BS-ESI-I', 'BS-ICI-BAL', 'BS-SCI-BAL', 'BS-RCI-BAL', 'BS-CCI-BAL', 'BS-CSMCI-BAL']
          AND s_adj = 'SA'
          AND since_time_period = '2014-01'
    ),
    unpacked AS (
        SELECT
            i.code AS ind_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST((i.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST((i.idx * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.ind_idx)) AS i(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'ei_bssi_m_r2' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'macro' AS domain,
        CASE ind_code
            WHEN 'BS-ESI-I' THEN 'esi_sentiment'
            ELSE 'confidence_balance'
        END AS indicator_code,
        CASE ind_code
            WHEN 'BS-ESI-I' THEN 'Economic Sentiment Indicator (Eurostat ESI)'
            ELSE 'Business & Consumer Confidence Balance (Eurostat)'
        END AS indicator_name,
        CASE ind_code
            WHEN 'BS-ESI-I' THEN 'TOTAL'
            WHEN 'BS-ICI-BAL' THEN 'INDUSTRY'
            WHEN 'BS-SCI-BAL' THEN 'SERVICES'
            WHEN 'BS-RCI-BAL' THEN 'RETAIL'
            WHEN 'BS-CCI-BAL' THEN 'CONSTRUCTION'
            WHEN 'BS-CSMCI-BAL' THEN 'CONSUMER'
            ELSE ind_code
        END AS sector_code,
        CASE ind_code
            WHEN 'BS-ESI-I' THEN 'total'
            WHEN 'BS-ICI-BAL' THEN 'physical_industrial'
            WHEN 'BS-CCI-BAL' THEN 'physical_industrial'
            WHEN 'BS-RCI-BAL' THEN 'trade_hospitality'
            ELSE 'other'
        END AS sector_group,
        CASE ind_code
            WHEN 'BS-ESI-I' THEN 'Total Economy (ESI)'
            WHEN 'BS-ICI-BAL' THEN 'Industry Confidence'
            WHEN 'BS-SCI-BAL' THEN 'Services Confidence'
            WHEN 'BS-RCI-BAL' THEN 'Retail Trade Confidence'
            WHEN 'BS-CCI-BAL' THEN 'Construction Confidence'
            WHEN 'BS-CSMCI-BAL' THEN 'Consumer Confidence'
            ELSE ind_code
        END AS sector_name,
        'M' AS frequency,
        CAST(date_parse(period_str || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        CASE ind_code WHEN 'BS-ESI-I' THEN 'index_100' ELSE 'balance' END AS unit,
        true AS is_rate_or_pct,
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
