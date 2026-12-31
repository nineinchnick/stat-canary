-- Moonshot: The Coasean Firm Shrinker (GUS DBW F-01 corporate ledgers + physical mobility exhaust).
-- De-cumulates YTD F-01 outlays (id_okres 274..277 = Q1..Q1-Q4) into quarterly flows via pure-SQL LAG
-- and joins them alongside foreign/domestic hotel nights (tour_occ_nim) and TranStat intercity coaches.
WITH
f01_raw AS (
    SELECT
        d.id_zmienna,
        d.id_przekroj,
        d.id_daty AS year,
        d.id_okres,
        CASE WHEN p2.symbol = 'OG119340' THEN 'TOTAL' ELSE p2.symbol END AS sector_code,
        CASE p2.symbol
            WHEN 'OG119340' THEN 'All Non-Financial Firms (50+)'
            WHEN 'C' THEN 'Manufacturing (C)'
            WHEN 'F' THEN 'Construction (F)'
            WHEN 'G' THEN 'Wholesale & Retail (G)'
            WHEN 'H' THEN 'Transport & Storage (H)'
            WHEN 'I' THEN 'Hospitality (I)'
            WHEN 'J' THEN 'Information & Comm. (J)'
            WHEN 'M' THEN 'Professional & Scientific (M)'
            WHEN 'N' THEN 'Admin & Support (N)'
            ELSE p2.nazwa_pozycja
        END AS sector_name,
        d.wartosc AS ytd_val
    FROM lakehouse.canary.raw_dbw_data d
    JOIN lakehouse.canary.raw_dbw_positions p2
      ON p2.id_przekroj = d.id_przekroj AND p2.id_wymiar = d.id_wymiar_2 AND p2.id_pozycja = d.id_pozycja_2
    WHERE d.id_pozycja_1 = 33617
      AND d.id_sposob_prezentacji_miara = 288
      AND d.id_okres BETWEEN 274 AND 277
      AND d.wartosc IS NOT NULL
      AND (
          (d.id_przekroj = 710 AND d.id_zmienna IN (1466, 1418, 1486, 1253, 1416, 1273) AND d.id_pozycja_3 = 5478242)
          OR (d.id_przekroj = 1210 AND d.id_zmienna = 1343)
      )
      AND p2.symbol IN ('OG119340', 'C', 'F', 'G', 'H', 'I', 'J', 'M', 'N')
)
, f01_flows AS (
    SELECT
        id_zmienna,
        sector_code,
        sector_name,
        year,
        id_okres - 273 AS q_num,
        CAST(date_parse(CAST(year AS varchar) || '-' || lpad(CAST((id_okres - 274) * 3 + 1 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        CASE
            WHEN id_okres = 274 THEN ytd_val
            WHEN lag(id_okres) OVER (PARTITION BY id_zmienna, sector_code, year ORDER BY id_okres) = id_okres - 1
            THEN ytd_val - lag(ytd_val) OVER (PARTITION BY id_zmienna, sector_code, year ORDER BY id_okres)
            ELSE NULL
        END AS q_flow
    FROM f01_raw
)
, f01_piv AS (
    SELECT
        sector_code,
        sector_name,
        year,
        q_num,
        period_date,
        max(CASE WHEN id_zmienna = 1466 THEN q_flow END) AS q_software,
        max(CASE WHEN id_zmienna = 1343 THEN q_flow END) AS q_capex,
        max(CASE WHEN id_zmienna = 1418 THEN q_flow END) AS q_ext_services,
        max(CASE WHEN id_zmienna = 1486 THEN q_flow END) AS q_wages,
        max(CASE WHEN id_zmienna = 1253 THEN q_flow END) AS q_trips,
        max(CASE WHEN id_zmienna = 1416 THEN q_flow END) AS q_mat_energy,
        max(CASE WHEN id_zmienna = 1273 THEN q_flow END) AS q_revenues
    FROM f01_flows
    GROUP BY 1, 2, 3, 4, 5
)
, sec_f01 AS (
    SELECT
        'f01_anatomy' AS report_section,
        sector_code AS entity_code,
        sector_name AS entity_name,
        'F-01' AS category,
        format('%d-Q%d', year, q_num) AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(q_ext_services / nullif(q_wages, 0), 2) AS metric_a,
        round(q_software * 100e0 / nullif(q_capex, 0), 2) AS metric_b,
        round(q_trips * 1000e0 / nullif(q_revenues, 0), 2) AS metric_c,
        round(q_mat_energy * 100e0 / nullif(q_revenues, 0), 1) AS metric_d,
        'External services / Wages, Software share of Capex %, Business trips per 1k rev, Mat/energy % rev' AS note
    FROM f01_piv
    WHERE q_ext_services IS NOT NULL AND q_wages IS NOT NULL
)
, hotel_pl AS (
    SELECT
        c.sector_code,
        c.sector_name,
        c.period_date,
        c.value,
        (c.value - p.value) * 100e0 / nullif(p.value, 0) AS yoy_pct
    FROM lakehouse.canary.raw_sdmx c
    JOIN lakehouse.canary.raw_sdmx p
      ON p.dataset_code = c.dataset_code AND p.country_code = c.country_code
     AND p.sector_code = c.sector_code AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.dataset_code = 'tour_occ_nim' AND c.country_code = 'POL'
)
, coaches_pl AS (
    SELECT
        c.period_date,
        CAST(c.coaches AS double) AS value,
        (CAST(c.coaches AS double) - CAST(p.coaches AS double)) * 100e0 / nullif(CAST(p.coaches AS double), 0) AS yoy_pct
    FROM lakehouse.canary.raw_transtat_vehicles c
    JOIN lakehouse.canary.raw_transtat_vehicles p
      ON p.period_date = date_add('month', -12, c.period_date)
    WHERE c.coaches IS NOT NULL AND p.coaches IS NOT NULL
)
, sec_mobility AS (
    SELECT
        'mobility_exhaust' AS report_section,
        'HOTEL_' || sector_code AS entity_code,
        'Poland Hotel Nights (' || sector_name || ')' AS entity_name,
        'tour_occ_nim' AS category,
        format_datetime(period_date, 'yyyy-MM') AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(yoy_pct, 1) AS metric_a,
        round(value / 1e6, 2) AS metric_b,
        CAST(NULL AS double) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'YoY %, Millions of nights' AS note
    FROM hotel_pl
    UNION ALL
    SELECT
        'mobility_exhaust' AS report_section,
        'COACHES_PL' AS entity_code,
        'Poland Intercity Coaches (TranStat >=9 seats)' AS entity_name,
        'transtat' AS category,
        format_datetime(period_date, 'yyyy-MM') AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(yoy_pct, 1) AS metric_a,
        round(value / 1e3, 1) AS metric_b,
        CAST(NULL AS double) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'YoY %, Thousands of unique coaches' AS note
    FROM coaches_pl
)

SELECT * FROM sec_f01
UNION ALL SELECT * FROM sec_mobility
ORDER BY report_section, entity_code, period_date
