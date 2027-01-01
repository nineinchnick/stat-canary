-- Pure Trino SQL sync of full NBP daily gold prices in PLN/g (2015-present, <=90-day windows).
-- Runs in the same batch loop started by 01-nbp_fx.sql.
MERGE INTO lakehouse.canary.raw_nbp_gold t
USING (
    WITH windows AS (
        SELECT
            w_start,
            least(date_add('day', 89, w_start), current_date) AS w_end
        FROM UNNEST(sequence(DATE '2015-01-01', date_add('day', -7, current_date), INTERVAL '90' DAY)) AS u(w_start)
    ),
    window_coverage AS (
        SELECT
            w.w_start,
            w.w_end,
            count(r.price_date) AS row_cnt,
            max(r.synced_at) AS last_synced
        FROM windows w
        LEFT JOIN lakehouse.canary.raw_nbp_gold r
          ON r.price_date BETWEEN w.w_start AND w.w_end
        GROUP BY w.w_start, w.w_end
    ),
    due_window AS (
        SELECT
            format_datetime(w_start, 'yyyy-MM-dd') AS start_str,
            format_datetime(w_end, 'yyyy-MM-dd') AS end_str
        FROM window_coverage
        WHERE row_cnt = 0
           OR (w_end >= date_add('day', -14, current_date)
               AND coalesce(last_synced, TIMESTAMP '2000-01-01 00:00:00') < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6)))
        ORDER BY w_start DESC
        LIMIT 1
    )
    SELECT
        CAST(date_parse(src.data, '%Y-%m-%d') AS date) AS price_date,
        src.cena AS price_pln_g,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM nbp.default.cenyzlota_ src
    WHERE src.format = 'json'
      AND src.start_date IN (SELECT start_str FROM due_window)
      AND src.end_date IN (SELECT end_str FROM due_window)
      AND src.cena IS NOT NULL
) s
ON t.price_date = s.price_date
WHEN MATCHED AND t.price_pln_g IS DISTINCT FROM s.price_pln_g THEN UPDATE SET
    price_pln_g = s.price_pln_g,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    price_date, price_pln_g, synced_at
) VALUES (
    s.price_date, s.price_pln_g, s.synced_at
);
