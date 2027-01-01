-- Pure Trino SQL sync of UK ONS Monthly CPIH Consumer Price Index (Overall, Food, Housing & Energy).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'ons' AND dataset_code = 'cpih01'
    ),
    latest_ver AS (
        SELECT
            regexp_extract(links.latest_version.href, '/editions/([^/]+)/versions/([^/]+)$', 1) AS edition,
            regexp_extract(links.latest_version.href, '/editions/([^/]+)/versions/([^/]+)$', 2) AS version
        FROM ons.default.datasets
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND dataset_id = 'cpih01'
    ),
    baskets(agg_code, sector_code, sector_name) AS (
        VALUES
            ('CP00', 'TOTAL', 'Overall CPIH'),
            ('CP01', 'FOOD', 'Food & Non-Alcoholic Beverages'),
            ('CP04', 'HOUSING_ENERGY', 'Housing, Water & Energy')
    ),
    raw AS (
        SELECT
            b.sector_code,
            b.sector_name,
            obs.dimensions."Time".id AS time_id,
            try_cast(obs.observation AS double) AS value
        FROM latest_ver lv
        CROSS JOIN baskets b
        JOIN ons.default.datasets_editions_versions_observations obs
          ON obs.dataset_id = 'cpih01'
         AND obs.edition = lv.edition
         AND obs.version = lv.version
         AND obs.time = '*'
         AND obs.geography = 'K02000001'
         AND obs.aggregate = b.agg_code
    )
    SELECT
        'ons' AS source_api,
        'cpih01' AS dataset_code,
        'GBR' AS country_code,
        'United Kingdom' AS country_name,
        'prices' AS domain,
        'uk_cpih_index' AS indicator_code,
        'UK CPIH Consumer Price Index (ONS)' AS indicator_name,
        sector_code,
        'total' AS sector_group,
        sector_name,
        'M' AS frequency,
        CAST(date_parse('20' || substr(time_id, 5, 2) || '-' || substr(time_id, 1, 3) || '-01', '%Y-%b-%d') AS date) AS period_date,
        value,
        'index' AS unit,
        false AS is_rate_or_pct,
        false AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM raw
    WHERE value IS NOT NULL
      AND regexp_like(time_id, '^[A-Za-z]{3}-\d{2}$')
      AND CAST(substr(time_id, 5, 2) AS integer) BETWEEN 14 AND 49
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
