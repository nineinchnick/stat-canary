CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_transtat_road_tx (
    year         integer,
    month        integer,
    period_date  date,
    road_code    varchar,
    transactions bigint,
    synced_at    timestamp(6)
);
