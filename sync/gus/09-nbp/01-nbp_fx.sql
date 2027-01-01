-- Pure Trino SQL sync of full NBP Table A daily exchange rates (all ~33 currencies, 2015-present).
-- Fetches one <=90-day window per batch iteration to respect NBP's 93-day range limit without Cartesian splits.
-- loop: batches
MERGE INTO lakehouse.canary.raw_nbp_fx t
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
            count(r.effective_date) AS row_cnt,
            max(r.synced_at) AS last_synced
        FROM windows w
        LEFT JOIN lakehouse.canary.raw_nbp_fx r
          ON r.effective_date BETWEEN w.w_start AND w.w_end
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
        src.no AS table_no,
        CAST(date_parse(src.effective_date, '%Y-%m-%d') AS date) AS effective_date,
        r.code AS currency_code,
        r.currency AS currency_name,
        r.mid AS mid_rate,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM nbp.default.exchangerates_tables_ src
    CROSS JOIN UNNEST(src.rates) AS r(currency, code, mid)
    WHERE src."table" = 'A'
      AND src.format = 'json'
      AND src.start_date IN (SELECT start_str FROM due_window)
      AND src.end_date IN (SELECT end_str FROM due_window)
      AND r.mid IS NOT NULL
) s
ON t.effective_date = s.effective_date AND t.currency_code = s.currency_code
WHEN MATCHED AND t.mid_rate IS DISTINCT FROM s.mid_rate THEN UPDATE SET
    table_no = s.table_no,
    currency_name = s.currency_name,
    mid_rate = s.mid_rate,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    table_no, effective_date, currency_code, currency_name, mid_rate, synced_at
) VALUES (
    s.table_no, s.effective_date, s.currency_code, s.currency_name, s.mid_rate, s.synced_at
);
