CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_transtat_port_ships (
    id          bigint,
    year        integer,
    month       integer,
    period_date date,
    port_name   varchar,
    cargo       bigint,
    passenger   bigint,
    tanker      bigint,
    other       bigint,
    synced_at   timestamp(6)
);
