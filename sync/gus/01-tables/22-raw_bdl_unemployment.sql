CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_bdl_unemployment (
    var_id      integer,
    month       integer,
    region_code varchar,
    region_name varchar,
    year        integer,
    period_date date,
    value       double,
    synced_at   timestamp(6)
);
