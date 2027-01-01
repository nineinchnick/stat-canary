CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_nbp_fx (
    table_no       varchar,
    effective_date date,
    currency_code  varchar,
    currency_name  varchar,
    mid_rate       double,
    synced_at      timestamp(6)
);
