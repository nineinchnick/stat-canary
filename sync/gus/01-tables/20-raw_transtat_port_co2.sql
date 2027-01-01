CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_transtat_port_co2 (
    id           bigint,
    year         integer,
    month        integer,
    period_date  date,
    port_name    varchar,
    cargo_kg     double,
    passenger_kg double,
    tanker_kg    double,
    other_kg     double,
    synced_at    timestamp(6)
);
