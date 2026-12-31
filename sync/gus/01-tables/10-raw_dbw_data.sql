CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_dbw_data (
    id_zmienna                  integer,
    id_przekroj                 bigint,
    id_daty                     integer,
    id_okres                    integer,
    id_wymiar_1                 bigint,
    id_pozycja_1                bigint,
    id_wymiar_2                 bigint,
    id_pozycja_2                bigint,
    id_wymiar_3                 bigint,
    id_pozycja_3                bigint,
    id_sposob_prezentacji_miara integer,
    id_brak_wartosci            integer,
    wartosc                     double,
    synced_at                   timestamp(6)
);
