-- GUS BDL: Monthly registered unemployment rate by Polish voivodeship (var_id 461680..461691 = Jan..Dec).
-- Fetches all available years per variable in one call, refreshing only variables older than 7 days.
MERGE INTO lakehouse.canary.raw_bdl_unemployment t
USING (
    WITH monthly_vars(var_id, month_num) AS (
        VALUES
            (461680, 1),
            (461681, 2),
            (461682, 3),
            (461683, 4),
            (461684, 5),
            (461685, 6),
            (461686, 7),
            (461687, 8),
            (461688, 9),
            (461689, 10),
            (461690, 11),
            (461691, 12)
    ),
    last_synced AS (
        SELECT var_id, max(synced_at) AS synced_at
        FROM lakehouse.canary.raw_bdl_unemployment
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
