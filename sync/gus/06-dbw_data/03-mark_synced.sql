-- Mark the fetched (variable, section, year) batch as attempted so Sync.java advances to the next batch.
MERGE INTO lakehouse.canary.dbw_sync_targets t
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
    )
    SELECT t.id_zmienna, t.id_przekroj, t.id_rok, t.id_okres
    FROM lakehouse.canary.dbw_sync_targets t
    JOIN due_groups g
      ON g.id_zmienna = t.id_zmienna
     AND g.id_przekroj = t.id_przekroj
     AND g.id_rok = t.id_rok
    WHERE t.last_attempt_at IS NULL
       OR (t.id_rok >= year(current_date) - 1 AND t.last_attempt_at < CAST(current_timestamp - INTERVAL '7' DAY AS timestamp(6)))
) s
ON t.id_zmienna = s.id_zmienna
   AND t.id_przekroj = s.id_przekroj
   AND t.id_rok = s.id_rok
   AND t.id_okres = s.id_okres
WHEN MATCHED THEN UPDATE SET
    last_attempt_at = CAST(current_timestamp AS timestamp(6));
