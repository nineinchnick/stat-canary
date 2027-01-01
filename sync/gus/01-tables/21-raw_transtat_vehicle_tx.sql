CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_transtat_vehicle_tx (
    id                bigint,
    year              integer,
    month             integer,
    period_date       date,
    coaches           bigint,
    trucks_3_5_to_12t bigint,
    trucks_over_12t   bigint,
    synced_at         timestamp(6)
);
