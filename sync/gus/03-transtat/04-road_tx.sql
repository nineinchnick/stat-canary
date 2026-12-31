-- Pure Trino SQL sync of TranStat monthly e-TOLL transactions by Polish motorway/expressway corridor (/api/v2/C037DInd216e).
MERGE INTO lakehouse.canary.raw_transtat_road_tx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_transtat_road_tx
    ),
    unpivoted AS (
        SELECT
            CAST(src.year AS integer) AS year,
            CAST(regexp_extract(src.data_x, '^(\d+)', 1) AS integer) AS month,
            CAST(date_parse(src.year || '-' || lpad(regexp_extract(src.data_x, '^(\d+)', 1), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
            r.road_code,
            CAST(r.transactions AS bigint) AS transactions
        FROM transtat.default.api_v2__c037_d_ind216e src
        CROSS JOIN freshness f
        CROSS JOIN UNNEST(
            ARRAY['A1', 'A2', 'A4', 'A6', 'A8', 'A18', 'S1', 'S3', 'S5', 'S6', 'S7', 'S8', 'S19', 'S61'],
            ARRAY[src.a1, src.a2, src.a4, src.a6, src.a8, src.a18, src.s1, src.s3, src.s5, src.s6, src.s7, src.s8, src.s19, src.s61]
        ) AS r(road_code, transactions)
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND regexp_extract(src.data_x, '^(\d+)', 1) IS NOT NULL
          AND r.transactions IS NOT NULL
    )
    SELECT year, month, period_date, road_code, transactions, CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpivoted
) s
ON t.year = s.year AND t.month = s.month AND t.road_code = s.road_code
WHEN MATCHED AND t.transactions IS DISTINCT FROM s.transactions THEN UPDATE SET
    transactions = s.transactions,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    year, month, period_date, road_code, transactions, synced_at
) VALUES (
    s.year, s.month, s.period_date, s.road_code, s.transactions, s.synced_at
);
