CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_transtat_road_vehicles (
    year        integer,
    month       integer,
    period_date date,
    road_code   varchar,
    vehicles    bigint,
    synced_at   timestamp(6)
);
