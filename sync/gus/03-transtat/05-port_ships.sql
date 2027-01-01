-- Pure Trino SQL sync of TranStat monthly ships in Polish seaports by ship type (/api/v2/C005MInd115e).
MERGE INTO lakehouse.canary.raw_transtat_port_ships t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_transtat_port_ships
    )
    SELECT
        src.id,
        CAST(src.year AS integer) AS year,
        CAST(src.data_x AS integer) AS month,
        CAST(date_parse(CAST(src.year AS varchar) || '-' || lpad(trim(src.data_x), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        src.map_param AS port_name,
        CAST(src.cargo AS bigint) AS cargo,
        CAST(src.passenger AS bigint) AS passenger,
        CAST(src.tanker AS bigint) AS tanker,
        CAST(src.other AS bigint) AS other,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM transtat.default.api_v2__c005_m_ind115e src
    CROSS JOIN freshness f
    WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
      AND try_cast(trim(src.data_x) AS integer) BETWEEN 1 AND 12
) s
ON t.year = s.year AND t.month = s.month AND t.port_name = s.port_name
WHEN MATCHED AND (
    t.cargo IS DISTINCT FROM s.cargo
    OR t.tanker IS DISTINCT FROM s.tanker
    OR t.passenger IS DISTINCT FROM s.passenger
) THEN UPDATE SET
    id = s.id,
    cargo = s.cargo,
    passenger = s.passenger,
    tanker = s.tanker,
    other = s.other,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    id, year, month, period_date, port_name, cargo, passenger, tanker, other, synced_at
) VALUES (
    s.id, s.year, s.month, s.period_date, s.port_name, s.cargo, s.passenger, s.tanker, s.other, s.synced_at
);
