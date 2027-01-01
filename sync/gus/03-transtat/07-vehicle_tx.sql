-- Pure Trino SQL sync of TranStat monthly e-TOLL highway transactions by vehicle class (/api/v2/C035DInd214e).
MERGE INTO lakehouse.canary.raw_transtat_vehicle_tx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_transtat_vehicle_tx
    )
    SELECT
        src.id,
        CAST(src.year AS integer) AS year,
        CAST(regexp_extract(src.data_x, '^(\d+)', 1) AS integer) AS month,
        CAST(date_parse(trim(src.year) || '-' || lpad(regexp_extract(src.data_x, '^(\d+)', 1), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        CAST(src.coaches_with9_seats_driver_seat_included_of_any_maximum_permissible_weight AS bigint) AS coaches,
        CAST(src.heavy_duty_vehicles_with_a_maximum_permissible_weight35_tonnes_and12_tonnes AS bigint) AS trucks_3_5_to_12t,
        CAST(src.heavy_duty_vehicles_with_a_maximum_permissible_weight12_tonnes AS bigint) AS trucks_over_12t,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM transtat.default.api_v2__c035_d_ind214e src
    CROSS JOIN freshness f
    WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
      AND regexp_extract(src.data_x, '^(\d+)', 1) IS NOT NULL
) s
ON t.year = s.year AND t.month = s.month
WHEN MATCHED AND (
    t.trucks_over_12t IS DISTINCT FROM s.trucks_over_12t
    OR t.trucks_3_5_to_12t IS DISTINCT FROM s.trucks_3_5_to_12t
    OR t.coaches IS DISTINCT FROM s.coaches
) THEN UPDATE SET
    id = s.id,
    coaches = s.coaches,
    trucks_3_5_to_12t = s.trucks_3_5_to_12t,
    trucks_over_12t = s.trucks_over_12t,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    id, year, month, period_date, coaches, trucks_3_5_to_12t, trucks_over_12t, synced_at
) VALUES (
    s.id, s.year, s.month, s.period_date, s.coaches, s.trucks_3_5_to_12t, s.trucks_over_12t, s.synced_at
);
