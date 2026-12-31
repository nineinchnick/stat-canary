CREATE TABLE IF NOT EXISTS staging.sdmx.observations (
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
    period_date      varchar,
    value            varchar,
    unit             varchar,
    is_rate_or_pct   varchar,
    higher_is_better varchar
)
WITH (
    format = 'CSV',
    external_location = 'local:///sdmx'
);
