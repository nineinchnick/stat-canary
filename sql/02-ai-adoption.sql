-- Enterprise AI adoption: Poland 2026 by NACE Rev. 2.1 sector (GUS DBW 1658/1942) + EU cross-country 2021-2025 (Eurostat isoc_eb_ai).
SELECT
    'poland_sector' AS scope,
    CASE WHEN p2.symbol = 'OG486844' THEN 'TOTAL' ELSE p2.symbol END AS entity_code,
    CASE
        WHEN p2.symbol = 'OG486844' THEN 'Total Enterprises (Poland)'
        WHEN p2.symbol = 'K' THEN 'IT & Telecoms (K)'
        WHEN p2.symbol = 'J' THEN 'Publishing & Media (J)'
        WHEN p2.symbol = 'N' THEN 'Professional & Scientific (N)'
        WHEN p2.symbol = 'O' THEN 'Admin & Support (O)'
        WHEN p2.symbol = 'C' THEN 'Manufacturing (C)'
        WHEN p2.symbol = 'D' THEN 'Energy Supply (D)'
        WHEN p2.symbol = 'E' THEN 'Water & Waste (E)'
        WHEN p2.symbol = 'F' THEN 'Construction (F)'
        WHEN p2.symbol = 'G' THEN 'Wholesale & Retail (G)'
        WHEN p2.symbol = 'H' THEN 'Transport & Storage (H)'
        WHEN p2.symbol = 'I' THEN 'Hospitality (I)'
        WHEN p2.symbol = 'M' THEN 'Real Estate (M)'
        WHEN p2.symbol = '95.1' THEN 'Computer Repair (95.1)'
        ELSE p2.nazwa_pozycja
    END AS entity_name,
    d.id_daty AS year,
    round(d.wartosc, 2) AS ai_pct,
    CASE p3.symbol
        WHEN '0' THEN 'Any AI technology'
        WHEN '1' THEN 'Written language analysis'
        WHEN '2' THEN 'Speech recognition'
        WHEN '3' THEN 'Text/speech generation'
        WHEN '4' THEN 'Image recognition'
        WHEN '5' THEN 'Machine learning'
        WHEN '6' THEN 'Workflow automation / decision assist'
        WHEN '7' THEN 'Autonomous physical machines'
        WHEN '8' THEN 'Image/video/audio generation'
        ELSE p3.nazwa_pozycja
    END AS ai_type,
    'dbw' AS source_api
FROM lakehouse.canary.raw_dbw_data d
JOIN lakehouse.canary.raw_dbw_positions p2
  ON p2.id_przekroj = d.id_przekroj AND p2.id_wymiar = d.id_wymiar_2 AND p2.id_pozycja = d.id_pozycja_2
JOIN lakehouse.canary.raw_dbw_positions p3
  ON p3.id_przekroj = d.id_przekroj AND p3.id_wymiar = d.id_wymiar_3 AND p3.id_pozycja = d.id_pozycja_3
WHERE d.id_zmienna = 1658
  AND d.id_przekroj = 1942
  AND d.id_pozycja_1 = 33617
  AND d.id_sposob_prezentacji_miara = 111
  AND d.wartosc IS NOT NULL

UNION ALL

SELECT
    'eu_country' AS scope,
    country_code AS entity_code,
    country_name AS entity_name,
    year(period_date) AS year,
    round(value, 2) AS ai_pct,
    'Any AI technology' AS ai_type,
    'eurostat' AS source_api
FROM lakehouse.canary.raw_sdmx
WHERE indicator_code = 'ai_adoption'
  AND value IS NOT NULL

UNION ALL

SELECT
    'eu_ai_depth' AS scope,
    country_code AS entity_code,
    country_name AS entity_name,
    year(period_date) AS year,
    round(value, 2) AS ai_pct,
    CASE indicator_code
        WHEN 'ai_adoption_r21' THEN 'Any AI (NACE 2.1)'
        WHEN 'ai_depth_ge2' THEN '2+ AI technologies'
        WHEN 'ai_depth_ge3' THEN '3+ AI technologies'
        ELSE indicator_name
    END AS ai_type,
    'eurostat' AS source_api
FROM lakehouse.canary.raw_sdmx
WHERE dataset_code = 'isoc_e_aits'
  AND value IS NOT NULL

UNION ALL

SELECT
    'eu_genai_users' AS scope,
    country_code AS entity_code,
    country_name AS entity_name,
    year(period_date) AS year,
    round(value, 2) AS ai_pct,
    CASE indicator_code
        WHEN 'genai_users_total' THEN 'GenAI users (all individuals)'
        WHEN 'genai_users_work' THEN 'GenAI users (at work)'
        ELSE indicator_name
    END AS ai_type,
    'eurostat' AS source_api
FROM lakehouse.canary.raw_sdmx
WHERE dataset_code = 'isoc_ai_iaiu'
  AND sector_code = 'TOTAL'
  AND value IS NOT NULL
ORDER BY scope, year DESC, ai_pct DESC
