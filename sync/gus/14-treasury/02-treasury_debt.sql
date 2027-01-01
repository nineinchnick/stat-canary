-- Pure Trino SQL sync of US Treasury Debt to the Penny (monthly average in trillion USD, 2014-present).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'treasury' AND dataset_code = 'debt_to_penny'
    ),
    raw AS (
        SELECT
            CAST(date_trunc('month', date_parse(src.record_date, '%Y-%m-%d')) AS date) AS period_date,
            avg(try_cast(src.tot_pub_debt_out_amt AS double)) / 1e12 AS total_debt_t,
            avg(try_cast(src.debt_held_public_amt AS double)) / 1e12 AS public_debt_t
        FROM treasury.default.v2_accounting_od_debt_to_penny src
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND src.filter = 'record_date:gte:2014-01-01'
          AND src."page[size]" = 5000
          AND src."page[number]" = 1
          AND regexp_like(src.record_date, '^\d{4}-\d{2}-\d{2}$')
        GROUP BY CAST(date_trunc('month', date_parse(src.record_date, '%Y-%m-%d')) AS date)
    )
    SELECT
        'treasury' AS source_api,
        'debt_to_penny' AS dataset_code,
        'USA' AS country_code,
        'United States' AS country_name,
        'finance' AS domain,
        'us_public_debt' AS indicator_code,
        'US Public Debt Outstanding (Trillion USD, Treasury)' AS indicator_name,
        m.sector_code,
        'total' AS sector_group,
        m.sector_name,
        'M' AS frequency,
        r.period_date,
        m.val AS value,
        'trn_USD' AS unit,
        false AS is_rate_or_pct,
        false AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM raw r
    CROSS JOIN UNNEST(ARRAY[
        ROW('TOTAL', 'Total Public Debt Outstanding', r.total_debt_t),
        ROW('HELD_PUBLIC', 'Debt Held by the Public', r.public_debt_t)
    ]) AS m(sector_code, sector_name, val)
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
