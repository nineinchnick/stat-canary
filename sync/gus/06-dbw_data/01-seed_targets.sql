-- Seed curated DBW (variable, section, year, period) sync targets dynamically through the current year.
-- Priorities 1-3 load recent flagship AI/labor/wages first; priorities 4-8 gradually backfill earlier years.
MERGE INTO lakehouse.canary.dbw_sync_targets t
USING (
    -- Priority 1: Enterprises using AI by NACE 2.1 section (annual, id_okres=282)
    SELECT 1658 AS id_zmienna, 1942 AS id_przekroj, y AS id_rok, 282 AS id_okres, 1 AS priority
    FROM UNNEST(sequence(2025, year(current_date))) AS t(y)

    UNION ALL

    -- Priority 2: Quarterly job vacancies by NACE 2.1 section (id_okres 270..273 = Q1..Q4)
    SELECT 426, 2197, y, p, 2
    FROM UNNEST(sequence(2025, year(current_date))) AS ty(y)
    CROSS JOIN UNNEST(ARRAY[270, 271, 272, 273]) AS tp(p)

    UNION ALL

    -- Priority 2: Monthly national-economy mean/median wages (1713/1714, sec 2729) and employment (1715, sec 2402) by NACE 2.1 division
    SELECT v.id_zmienna, v.id_przekroj, y, p, 2
    FROM (VALUES (1713, 2729), (1714, 2729), (1715, 2402)) AS v(id_zmienna, id_przekroj)
    CROSS JOIN UNNEST(sequence(2026, year(current_date))) AS ty(y)
    CROSS JOIN UNNEST(sequence(247, 258)) AS tp(p)

    UNION ALL

    -- Priority 3 / 6: Monthly enterprise-sector gross wages by section (id_okres 247..258 = M01..M12)
    SELECT 376, 12, y, p, CASE WHEN y >= year(current_date) - 1 THEN 3 ELSE 6 END
    FROM UNNEST(sequence(2022, year(current_date))) AS ty(y)
    CROSS JOIN UNNEST(sequence(247, 258)) AS tp(p)

    UNION ALL

    -- Priority 4 / 7: Monthly enterprise-sector paid employment by section
    SELECT 375, 12, y, p, CASE WHEN y >= year(current_date) - 1 THEN 4 ELSE 7 END
    FROM UNNEST(sequence(2022, year(current_date))) AS ty(y)
    CROSS JOIN UNNEST(sequence(247, 258)) AS tp(p)

    UNION ALL

    -- Priority 5 / 8: Industrial production (814/807), Registered unemployment (875/143), Job offers (508/143),
    -- National CPI index (305/16), Industrial PPI (314/16), and Dwellings completed (381/16)
    SELECT v.id_zmienna, v.id_przekroj, y, p, CASE WHEN y >= year(current_date) - 1 THEN 5 ELSE 8 END
    FROM (VALUES (814, 807), (875, 143), (508, 143), (305, 16), (314, 16), (381, 16)) AS v(id_zmienna, id_przekroj)
    CROSS JOIN UNNEST(sequence(2022, year(current_date))) AS ty(y)
    CROSS JOIN UNNEST(sequence(247, 258)) AS tp(p)

    UNION ALL

    -- Priority 9: Quarterly YTD F-01 corporate ledger outlays (software 1466, external services 1418, wages 1486,
    -- business trips 1253, materials/energy 1416, revenues 1273 on section 710; total Capex 1343 on section 1210)
    SELECT v.id_zmienna, v.id_przekroj, y, p, 9
    FROM (VALUES (1466, 710), (1418, 710), (1486, 710), (1253, 710), (1416, 710), (1273, 710), (1343, 1210)) AS v(id_zmienna, id_przekroj)
    CROSS JOIN UNNEST(sequence(2022, year(current_date))) AS ty(y)
    CROSS JOIN UNNEST(ARRAY[274, 275, 276, 277]) AS tp(p)
) s
ON t.id_zmienna = s.id_zmienna
   AND t.id_przekroj = s.id_przekroj
   AND t.id_rok = s.id_rok
   AND t.id_okres = s.id_okres
WHEN NOT MATCHED THEN INSERT (
    id_zmienna, id_przekroj, id_rok, id_okres, priority, last_attempt_at
) VALUES (
    s.id_zmienna, s.id_przekroj, s.id_rok, s.id_okres, s.priority, NULL
);
