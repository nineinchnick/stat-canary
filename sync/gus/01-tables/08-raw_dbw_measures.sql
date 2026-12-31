CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_dbw_measures (
    id_sposob_prezentacji_miara integer,
    nazwa                       varchar,
    nazwa_sposob_prezentacji    varchar,
    oznaczenie_jednostki        varchar,
    nazwa_jednostki             varchar,
    synced_at                   timestamp(6)
);
