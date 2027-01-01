-- Fetch DBW section dimension positions for our curated sections (only missing sections are queried)
MERGE INTO lakehouse.canary.raw_dbw_positions t
USING (
    WITH wanted(id_przekroj) AS (
        VALUES (12), (16), (143), (710), (807), (1210), (1942), (2197), (2402), (2729)
    ),
    missing AS (
        SELECT w.id_przekroj
        FROM wanted w
        LEFT JOIN (
            SELECT DISTINCT CAST(id_przekroj AS integer) AS id_przekroj
            FROM lakehouse.canary.raw_dbw_positions
        ) existing ON existing.id_przekroj = w.id_przekroj
        WHERE existing.id_przekroj IS NULL
    )
    SELECT
        src.id_przekroj,
        src.id_wymiar,
        src.nazwa_wymiar,
        src.id_pozycja,
        src.nazwa_pozycja,
        src.symbol,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM dbw.default.api_variable_variable_section_position src
    WHERE src.id_przekroj_req IN (SELECT id_przekroj FROM missing)
) s
ON t.id_przekroj = s.id_przekroj AND t.id_wymiar = s.id_wymiar AND t.id_pozycja = s.id_pozycja
WHEN MATCHED AND t.nazwa_pozycja IS DISTINCT FROM s.nazwa_pozycja THEN UPDATE SET
    nazwa_wymiar = s.nazwa_wymiar,
    nazwa_pozycja = s.nazwa_pozycja,
    symbol = s.symbol,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    id_przekroj, id_wymiar, nazwa_wymiar, id_pozycja, nazwa_pozycja, symbol, synced_at
) VALUES (
    s.id_przekroj, s.id_wymiar, s.nazwa_wymiar, s.id_pozycja, s.nazwa_pozycja, s.symbol, s.synced_at
);
