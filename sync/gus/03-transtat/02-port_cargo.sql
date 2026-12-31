MERGE INTO lakehouse.canary.raw_transtat_port_cargo t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_transtat_port_cargo
    )
    SELECT
        src.id,
        CAST(src.year AS integer) AS year,
        CAST(src.mc_old AS integer) AS month,
        CAST(date_parse(src.year || '-' || lpad(src.mc_old, 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        src.map_param AS port_name,
        src.import AS import_kt,
        src.export AS export_kt,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM transtat.default.api_v2__c014_m_ind121e src
    CROSS JOIN freshness f
    WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
      AND try_cast(src.mc_old AS integer) BETWEEN 1 AND 12
) s
ON t.year = s.year AND t.month = s.month AND t.port_name = s.port_name
WHEN MATCHED AND (
    t.import_kt IS DISTINCT FROM s.import_kt
    OR t.export_kt IS DISTINCT FROM s.export_kt
) THEN UPDATE SET
    id = s.id,
    import_kt = s.import_kt,
    export_kt = s.export_kt,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    id, year, month, period_date, port_name, import_kt, export_kt, synced_at
) VALUES (
    s.id, s.year, s.month, s.period_date, s.port_name, s.import_kt, s.export_kt, s.synced_at
);
