-- Fetch one due (variable, section, year) batch per iteration so trino-openapi avoids Cartesian explosions.
-- Controlled by SYNC_MAX_ITERATIONS (default 4 per run -> <= 30-40 anonymous DBW calls per scheduled run).
-- loop: batches
MERGE INTO lakehouse.canary.raw_dbw_data t
USING (
    WITH due_groups AS (
        SELECT
            id_zmienna,
            id_przekroj,
            id_rok,
            min(priority) AS min_priority
        FROM lakehouse.canary.dbw_sync_targets
        WHERE last_attempt_at IS NULL
           OR (id_rok >= year(current_date) - 1 AND last_attempt_at < CAST(current_timestamp - INTERVAL '7' DAY AS timestamp(6)))
        GROUP BY id_zmienna, id_przekroj, id_rok
        ORDER BY min_priority ASC, id_rok DESC, id_zmienna ASC
        LIMIT 1
    ),
    batch AS (
        SELECT t.id_zmienna, t.id_przekroj, t.id_rok, t.id_okres
        FROM lakehouse.canary.dbw_sync_targets t
        JOIN due_groups g
          ON g.id_zmienna = t.id_zmienna
         AND g.id_przekroj = t.id_przekroj
         AND g.id_rok = t.id_rok
        WHERE t.last_attempt_at IS NULL
           OR (t.id_rok >= year(current_date) - 1 AND t.last_attempt_at < CAST(current_timestamp - INTERVAL '7' DAY AS timestamp(6)))
    ),
    fetched AS (
        SELECT
            src.id_zmienna,
            src.id_przekroj,
            src.id_daty,
            src.id_okres,
            coalesce(src.id_wymiar_1, -1) AS id_wymiar_1,
            coalesce(src.id_pozycja_1, -1) AS id_pozycja_1,
            coalesce(src.id_wymiar_2, -1) AS id_wymiar_2,
            coalesce(src.id_pozycja_2, -1) AS id_pozycja_2,
            coalesce(src.id_wymiar_3, -1) AS id_wymiar_3,
            coalesce(src.id_pozycja_3, -1) AS id_pozycja_3,
            src.id_sposob_prezentacji_miara,
            src.id_brak_wartosci,
            -- DBW encodes suppressed values as 0.0 with id_brak_wartosci = 38; normalize to NULL
            CASE WHEN src.id_brak_wartosci = 38 THEN NULL ELSE src.wartosc END AS wartosc,
            CAST(current_timestamp AS timestamp(6)) AS synced_at,
            row_number() OVER (
                PARTITION BY
                    src.id_zmienna,
                    src.id_przekroj,
                    src.id_daty,
                    src.id_okres,
                    coalesce(src.id_wymiar_1, -1),
                    coalesce(src.id_pozycja_1, -1),
                    coalesce(src.id_wymiar_2, -1),
                    coalesce(src.id_pozycja_2, -1),
                    coalesce(src.id_wymiar_3, -1),
                    coalesce(src.id_pozycja_3, -1),
                    src.id_sposob_prezentacji_miara
                ORDER BY src.rownumber
            ) AS rn
        FROM dbw.default.api_variable_variable_data_section src
        WHERE src.id_zmienna IN (SELECT DISTINCT id_zmienna FROM batch)
          AND src.id_przekroj_req IN (SELECT DISTINCT id_przekroj FROM batch)
          AND src.id_rok IN (SELECT DISTINCT id_rok FROM batch)
          AND src.id_okres IN (SELECT DISTINCT id_okres FROM batch)
          AND src.numer_strony = 0
          AND src.ile_na_stronie = 5000
    )
    SELECT *
    FROM fetched
    WHERE rn = 1
) s
ON t.id_zmienna = s.id_zmienna
   AND t.id_przekroj = s.id_przekroj
   AND t.id_daty = s.id_daty
   AND t.id_okres = s.id_okres
   AND t.id_wymiar_1 = s.id_wymiar_1
   AND t.id_pozycja_1 = s.id_pozycja_1
   AND t.id_wymiar_2 = s.id_wymiar_2
   AND t.id_pozycja_2 = s.id_pozycja_2
   AND t.id_wymiar_3 = s.id_wymiar_3
   AND t.id_pozycja_3 = s.id_pozycja_3
   AND t.id_sposob_prezentacji_miara = s.id_sposob_prezentacji_miara
WHEN MATCHED AND (t.wartosc IS DISTINCT FROM s.wartosc OR t.id_brak_wartosci IS DISTINCT FROM s.id_brak_wartosci) THEN UPDATE SET
    wartosc = s.wartosc,
    id_brak_wartosci = s.id_brak_wartosci,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    id_zmienna,
    id_przekroj,
    id_daty,
    id_okres,
    id_wymiar_1,
    id_pozycja_1,
    id_wymiar_2,
    id_pozycja_2,
    id_wymiar_3,
    id_pozycja_3,
    id_sposob_prezentacji_miara,
    id_brak_wartosci,
    wartosc,
    synced_at
) VALUES (
    s.id_zmienna,
    s.id_przekroj,
    s.id_daty,
    s.id_okres,
    s.id_wymiar_1,
    s.id_pozycja_1,
    s.id_wymiar_2,
    s.id_pozycja_2,
    s.id_wymiar_3,
    s.id_pozycja_3,
    s.id_sposob_prezentacji_miara,
    s.id_brak_wartosci,
    s.wartosc,
    s.synced_at
);
