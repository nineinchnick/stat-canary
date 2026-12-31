MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    SELECT
        source_api,
        dataset_code,
        country_code,
        country_name,
        domain,
        indicator_code,
        indicator_name,
        sector_code,
        sector_group,
        sector_name,
        frequency,
        CAST(period_date AS date) AS period_date,
        try_cast(value AS double) AS value,
        unit,
        CAST(is_rate_or_pct AS boolean) AS is_rate_or_pct,
        CAST(higher_is_better AS boolean) AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM (
        SELECT
            *,
            row_number() OVER (
                PARTITION BY source_api, dataset_code, country_code, indicator_code, sector_code, frequency, period_date
                ORDER BY value DESC
            ) AS rn
        FROM staging.sdmx.observations
        WHERE try_cast(value AS double) IS NOT NULL
    )
    WHERE rn = 1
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
    indicator_name = s.indicator_name,
    sector_name = s.sector_name,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    source_api,
    dataset_code,
    country_code,
    country_name,
    domain,
    indicator_code,
    indicator_name,
    sector_code,
    sector_group,
    sector_name,
    frequency,
    period_date,
    value,
    unit,
    is_rate_or_pct,
    higher_is_better,
    synced_at
) VALUES (
    s.source_api,
    s.dataset_code,
    s.country_code,
    s.country_name,
    s.domain,
    s.indicator_code,
    s.indicator_name,
    s.sector_code,
    s.sector_group,
    s.sector_name,
    s.frequency,
    s.period_date,
    s.value,
    s.unit,
    s.is_rate_or_pct,
    s.higher_is_better,
    s.synced_at
);
