-- GUS BDL P2687: Monthly gross wages in Information & Communication by voivodeship (2020-2026 in 12 calls).
-- Only fetches variables that have never been synced or are older than 7 days.
MERGE INTO lakehouse.canary.raw_bdl_wages t
USING (
    WITH monthly_vars(var_id, month_num) AS (
        VALUES
            (1543325, 1),
            (1543328, 2),
            (1543331, 3),
            (1543334, 4),
            (1543337, 5),
            (1543340, 6),
            (1543343, 7),
            (1543346, 8),
            (1543349, 9),
            (1543352, 10),
            (1543355, 11),
            (1543358, 12)
    ),
    last_synced AS (
        SELECT var_id, max(synced_at) AS synced_at
        FROM lakehouse.canary.raw_bdl_wages
        GROUP BY var_id
    ),
    due_vars AS (
        SELECT m.var_id, m.month_num
        FROM monthly_vars m
        LEFT JOIN last_synced ls ON ls.var_id = m.var_id
        WHERE ls.synced_at IS NULL
           OR ls.synced_at < CAST(current_timestamp - INTERVAL '7' DAY AS timestamp(6))
    )
    SELECT
        b.var_id,
        d.month_num AS month,
        b.id AS region_code,
        b.name AS region_name,
        CAST(u.v_year AS integer) AS year,
        CAST(date_parse(u.v_year || '-' || lpad(CAST(d.month_num AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        coalesce(u.v_val, u.v_value) AS value,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM bdl.default.data_by_variable b
    JOIN due_vars d ON d.var_id = b.var_id
    CROSS JOIN UNNEST(b."values") AS u(v_year, v_value, v_formatted, v_attr, v_precision, v_val)
    WHERE b.unit_level = 2
      AND b.page = 0
      AND b.format = 'json'
      AND b.var_id IN (SELECT var_id FROM due_vars)
      AND coalesce(u.v_val, u.v_value) IS NOT NULL
) s
ON t.var_id = s.var_id AND t.region_code = s.region_code AND t.year = s.year
WHEN MATCHED AND t.value IS DISTINCT FROM s.value THEN UPDATE SET
    region_name = s.region_name,
    value = s.value,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    var_id, month, region_code, region_name, year, period_date, value, synced_at
) VALUES (
    s.var_id, s.month, s.region_code, s.region_name, s.year, s.period_date, s.value, s.synced_at
);
