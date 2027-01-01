-- Pure Trino SQL sync of US Treasury Monthly Average Interest Rates on Public Debt (2014-present).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'treasury' AND dataset_code = 'avg_interest_rates'
    ),
    raw AS (
        SELECT
            src.record_date,
            src.security_desc,
            try_cast(src.avg_interest_rate_amt AS double) AS value
        FROM treasury.default.v2_accounting_od_avg_interest_rates src
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND src.filter = 'record_date:gte:2014-01-01'
          AND src."page[size]" = 5000
          AND src."page[number]" = 1
          AND src.security_desc IN (
              'Total Interest-bearing Debt',
              'Treasury Bills',
              'Treasury Notes',
              'Treasury Bonds'
          )
    )
    SELECT
        'treasury' AS source_api,
        'avg_interest_rates' AS dataset_code,
        'USA' AS country_code,
        'United States' AS country_name,
        'finance' AS domain,
        'us_treasury_avg_rate' AS indicator_code,
        'US Treasury Average Interest Rate (Fiscal Data)' AS indicator_name,
        CASE security_desc
            WHEN 'Total Interest-bearing Debt' THEN 'TOTAL'
            WHEN 'Treasury Bills' THEN 'T_BILLS'
            WHEN 'Treasury Notes' THEN 'T_NOTES'
            WHEN 'Treasury Bonds' THEN 'T_BONDS'
        END AS sector_code,
        'total' AS sector_group,
        security_desc AS sector_name,
        'M' AS frequency,
        CAST(date_trunc('month', date_parse(record_date, '%Y-%m-%d')) AS date) AS period_date,
        avg(value) AS value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        false AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM raw
    WHERE value IS NOT NULL
      AND regexp_like(record_date, '^\d{4}-\d{2}-\d{2}$')
    GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 15, 16, 17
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
