-- Fetch DBW measures/presentation dictionary once (refreshed every 30 days)
MERGE INTO lakehouse.canary.raw_dbw_measures t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_dbw_measures
    )
    SELECT
        src.id_sposob_prezentacji_miara,
        src.nazwa,
        src.nazwa_sposob_prezentacji,
        src.oznaczenie_jednostki,
        src.nazwa_jednostki,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM dbw.default.api_dictionaries_way_of_presentation src
    CROSS JOIN freshness f
    WHERE f.last_sync < CAST(current_timestamp - INTERVAL '30' DAY AS timestamp(6))
) s
ON t.id_sposob_prezentacji_miara = s.id_sposob_prezentacji_miara
WHEN MATCHED AND t.nazwa IS DISTINCT FROM s.nazwa THEN UPDATE SET
    nazwa = s.nazwa,
    nazwa_sposob_prezentacji = s.nazwa_sposob_prezentacji,
    oznaczenie_jednostki = s.oznaczenie_jednostki,
    nazwa_jednostki = s.nazwa_jednostki,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    id_sposob_prezentacji_miara, nazwa, nazwa_sposob_prezentacji, oznaczenie_jednostki, nazwa_jednostki, synced_at
) VALUES (
    s.id_sposob_prezentacji_miara, s.nazwa, s.nazwa_sposob_prezentacji, s.oznaczenie_jednostki, s.nazwa_jednostki, s.synced_at
);
