-- Pure Trino SQL sync of full PSE Polish Market Electricity Price (RCE, PLN/MWh) daily stats (2024-06-14 to present).
MERGE INTO lakehouse.canary.raw_pse_prices t
USING (
    WITH watermark AS (
        SELECT coalesce(max(business_date), DATE '2024-06-13') AS max_date
        FROM lakehouse.canary.raw_pse_prices
    ),
    months AS (
        SELECT
            m_start,
            least(date_add('day', -1, date_add('month', 1, m_start)), date_add('day', -1, current_date)) AS m_end
        FROM UNNEST(sequence(DATE '2024-06-01', date_trunc('month', date_add('day', -2, current_date)), INTERVAL '1' MONTH)) AS u(m_start)
    ),
    due_months AS (
        SELECT
            'business_date ge ''' || format_datetime(greatest(m.m_start, DATE '2024-06-14'), 'yyyy-MM-dd')
                || ''' and business_date le ''' || format_datetime(m.m_end, 'yyyy-MM-dd') || '''' AS odata_filter
        FROM months m
        CROSS JOIN watermark wm
        WHERE m.m_end > wm.max_date
           OR m.m_end >= date_add('day', -7, current_date)
    )
    SELECT
        CAST(date_parse(src.business_date, '%Y-%m-%d') AS date) AS business_date,
        avg(src.rce_pln) AS avg_rce_pln,
        min(src.rce_pln) AS min_rce_pln,
        max(src.rce_pln) AS max_rce_pln,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM pse.default.rce_pln src
    WHERE src."$filter" IN (SELECT odata_filter FROM due_months)
      AND src."$first" = 5000
      AND src.business_date IS NOT NULL
      AND src.rce_pln IS NOT NULL
    GROUP BY CAST(date_parse(src.business_date, '%Y-%m-%d') AS date)
) s
ON t.business_date = s.business_date
WHEN MATCHED AND t.avg_rce_pln IS DISTINCT FROM s.avg_rce_pln THEN UPDATE SET
    avg_rce_pln = s.avg_rce_pln,
    min_rce_pln = s.min_rce_pln,
    max_rce_pln = s.max_rce_pln,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    business_date, avg_rce_pln, min_rce_pln, max_rce_pln, synced_at
) VALUES (
    s.business_date, s.avg_rce_pln, s.min_rce_pln, s.max_rce_pln, s.synced_at
);
