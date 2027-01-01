-- Pure Trino SQL sync of UK ONS Monthly Real GDP across 5 whole-economy sectors (2014-present).
-- Dynamically resolves the latest dataset version from /v1/datasets/gdp-to-four-decimal-places.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'ons' AND dataset_code = 'gdp-to-four-decimal-places'
    ),
    latest_ver AS (
        SELECT
            regexp_extract(links.latest_version.href, '/editions/([^/]+)/versions/([^/]+)$', 1) AS edition,
            regexp_extract(links.latest_version.href, '/editions/([^/]+)/versions/([^/]+)$', 2) AS version
        FROM ons.default.datasets
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND dataset_id = 'gdp-to-four-decimal-places'
    ),
    sectors(sic_code, sector_code, sector_group, sector_name) AS (
        VALUES
            ('A--T', 'TOTAL', 'total', 'Total Economy (A-T)'),
            ('B--E', 'B-E', 'physical_industrial', 'Production Industries (B-E)'),
            ('C', 'C', 'physical_industrial', 'Manufacturing (C)'),
            ('F', 'F', 'physical_industrial', 'Construction (F)'),
            ('G--T', 'G-T', 'other', 'Services (G-T)')
    ),
    raw AS (
        SELECT
            sec.sector_code,
            sec.sector_group,
            sec.sector_name,
            obs.dimensions."Time".id AS time_id,
            try_cast(obs.observation AS double) AS value
        FROM latest_ver lv
        CROSS JOIN sectors sec
        JOIN ons.default.datasets_editions_versions_observations obs
          ON obs.dataset_id = 'gdp-to-four-decimal-places'
         AND obs.edition = lv.edition
         AND obs.version = lv.version
         AND obs.time = '*'
         AND obs.geography = 'K02000001'
         AND obs.unofficialstandardindustrialclassification = sec.sic_code
    )
    SELECT
        'ons' AS source_api,
        'gdp-to-four-decimal-places' AS dataset_code,
        'GBR' AS country_code,
        'United Kingdom' AS country_name,
        'macro' AS domain,
        'uk_monthly_gdp' AS indicator_code,
        'UK Monthly Real GDP Index (ONS)' AS indicator_name,
        sector_code,
        sector_group,
        sector_name,
        'M' AS frequency,
        CAST(date_parse('20' || substr(time_id, 5, 2) || '-' || substr(time_id, 1, 3) || '-01', '%Y-%b-%d') AS date) AS period_date,
        value,
        'index' AS unit,
        false AS is_rate_or_pct,
        true AS higher_is_better,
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
