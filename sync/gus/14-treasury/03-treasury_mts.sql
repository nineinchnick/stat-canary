-- Pure Trino SQL sync of US Monthly Treasury Statement (Receipts, Outlays, Deficit/Surplus in billion USD).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'treasury' AND dataset_code = 'mts_table_1'
    ),
    raw AS (
        SELECT
            CAST(date_trunc('month', date_parse(src.record_date, '%Y-%m-%d')) AS date) AS period_date,
            try_cast(src.current_month_gross_rcpt_amt AS double) / 1e9 AS receipts_bn,
            try_cast(src.current_month_gross_outly_amt AS double) / 1e9 AS outlays_bn,
            try_cast(src.current_month_dfct_sur_amt AS double) / 1e9 AS deficit_bn
        FROM treasury.default.v1_accounting_mts_mts_table_1 src
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND src.filter = 'record_date:gte:2014-01-01,record_type_cd:eq:MTH'
          AND src."page[size]" = 5000
          AND src."page[number]" = 1
          AND regexp_like(src.record_date, '^\d{4}-\d{2}-\d{2}$')
          AND lower(trim(src.classification_desc)) = lower(format_datetime(date_parse(src.record_date, '%Y-%m-%d'), 'MMMM'))
    ),
    agg AS (
        SELECT
            period_date,
            max(receipts_bn) AS receipts_bn,
            max(outlays_bn) AS outlays_bn,
            max(deficit_bn) AS deficit_bn
        FROM raw
        GROUP BY period_date
    )
    SELECT
        'treasury' AS source_api,
        'mts_table_1' AS dataset_code,
        'USA' AS country_code,
        'United States' AS country_name,
        'finance' AS domain,
        m.indicator_code,
        m.indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Federal Budget' AS sector_name,
        'M' AS frequency,
        a.period_date,
        m.val AS value,
        'bn_USD' AS unit,
        false AS is_rate_or_pct,
        m.higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM agg a
    CROSS JOIN UNNEST(ARRAY[
        ROW('us_federal_receipts', 'US Federal Monthly Receipts (Bn USD, Treasury)', a.receipts_bn, true),
        ROW('us_federal_outlays', 'US Federal Monthly Outlays (Bn USD, Treasury)', a.outlays_bn, false),
        ROW('us_federal_deficit', 'US Federal Monthly Deficit/Surplus (Bn USD, Treasury)', a.deficit_bn, true)
    ]) AS m(indicator_code, indicator_name, val, higher_is_better)
    WHERE m.val IS NOT NULL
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
