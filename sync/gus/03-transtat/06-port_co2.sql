-- Pure Trino SQL sync of TranStat monthly CO2 emissions in Polish seaports by ship type (/api/v2/C023MInd132e).
MERGE INTO lakehouse.canary.raw_transtat_port_co2 t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_transtat_port_co2
    )
    SELECT
        src.id,
        CAST(src.year AS integer) AS year,
        CAST(trim(src.data_x) AS integer) AS month,
        CAST(date_parse(trim(src.year) || '-' || lpad(trim(src.data_x), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        src.map_param AS port_name,
        src.cargo AS cargo_kg,
        src.passenger AS passenger_kg,
        src.tanker AS tanker_kg,
        src.other AS other_kg,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM transtat.default.api_v2__c023_m_ind132e src
    CROSS JOIN freshness f
    WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
      AND try_cast(trim(src.data_x) AS integer) BETWEEN 1 AND 12
) s
ON t.year = s.year AND t.month = s.month AND t.port_name = s.port_name
WHEN MATCHED AND (
    t.cargo_kg IS DISTINCT FROM s.cargo_kg
    OR t.tanker_kg IS DISTINCT FROM s.tanker_kg
) THEN UPDATE SET
    id = s.id,
    cargo_kg = s.cargo_kg,
    passenger_kg = s.passenger_kg,
    tanker_kg = s.tanker_kg,
    other_kg = s.other_kg,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    id, year, month, period_date, port_name, cargo_kg, passenger_kg, tanker_kg, other_kg, synced_at
) VALUES (
    s.id, s.year, s.month, s.period_date, s.port_name, s.cargo_kg, s.passenger_kg, s.tanker_kg, s.other_kg, s.synced_at
);
