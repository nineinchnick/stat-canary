-- Pure Trino SQL sync of full PSE Polish Power System (KSE) daily demand & generation mix (2024-06-14 to present).
-- Queries one calendar month per OData filter ($first=5000 covers all 15-min intervals in a month) and aggregates daily.
MERGE INTO lakehouse.canary.raw_pse_grid t
USING (
    WITH watermark AS (
        SELECT coalesce(max(business_date), DATE '2024-06-13') AS max_date
        FROM lakehouse.canary.raw_pse_grid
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
        avg(src.demand) AS demand_mw,
        avg(src.jg) AS thermal_mw,
        avg(src.pv) AS pv_mw,
        avg(src.wi) AS wind_mw,
        avg(coalesce(src.swm_p, 0e0) + coalesce(src.swm_np, 0e0)) AS net_import_mw,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM pse.default.his_wlk_cal src
    WHERE src."$filter" IN (SELECT odata_filter FROM due_months)
      AND src."$first" = 5000
      AND src.business_date IS NOT NULL
      AND src.demand IS NOT NULL
    GROUP BY CAST(date_parse(src.business_date, '%Y-%m-%d') AS date)
) s
ON t.business_date = s.business_date
WHEN MATCHED AND (
    t.demand_mw IS DISTINCT FROM s.demand_mw
    OR t.thermal_mw IS DISTINCT FROM s.thermal_mw
    OR t.wind_mw IS DISTINCT FROM s.wind_mw
) THEN UPDATE SET
    demand_mw = s.demand_mw,
    thermal_mw = s.thermal_mw,
    pv_mw = s.pv_mw,
    wind_mw = s.wind_mw,
    net_import_mw = s.net_import_mw,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    business_date, demand_mw, thermal_mw, pv_mw, wind_mw, net_import_mw, synced_at
) VALUES (
    s.business_date, s.demand_mw, s.thermal_mw, s.pv_mw, s.wind_mw, s.net_import_mw, s.synced_at
);
