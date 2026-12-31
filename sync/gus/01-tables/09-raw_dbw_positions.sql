CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_dbw_positions (
    id_przekroj   bigint,
    id_wymiar     bigint,
    nazwa_wymiar  varchar,
    id_pozycja    bigint,
    nazwa_pozycja varchar,
    symbol        varchar,
    synced_at     timestamp(6)
);
