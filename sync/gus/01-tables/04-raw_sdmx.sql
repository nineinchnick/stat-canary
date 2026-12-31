CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_sdmx (
    source_api       varchar,
    dataset_code     varchar,
    country_code     varchar,
    country_name     varchar,
    domain           varchar,
    indicator_code   varchar,
    indicator_name   varchar,
    sector_code      varchar,
    sector_group     varchar,
    sector_name      varchar,
    frequency        varchar,
    period_date      date,
    value            double,
    unit             varchar,
    is_rate_or_pct   boolean,
    higher_is_better boolean,
    synced_at        timestamp(6)
);
