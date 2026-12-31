CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_transtat_port_cargo (
    id           bigint,
    year         integer,
    month        integer,
    period_date  date,
    port_name    varchar,
    import_kt    double,
    export_kt    double,
    synced_at    timestamp(6)
);
