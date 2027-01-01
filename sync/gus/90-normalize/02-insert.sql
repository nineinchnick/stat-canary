-- Rebuild canonical normalized Iceberg table lakehouse.canary.observations from raw tables.
-- Preserves classification_version in series_id, passes through Eurostat obs_status break flags,
-- normalizes DBW suppressed 0.0 -> NULL (on ingest), filters BDL suppressed 0 wages, and maps
-- NACE Rev. 2 section N (Admin & Support) to 'other' instead of knowledge_ai.
INSERT INTO lakehouse.canary.observations (
    series_id,
    source_api,
    country_code,
    country_name,
    domain,
    indicator_code,
    indicator_name,
    classification_version,
    sector_code,
    sector_group,
    sector_name,
    region_code,
    region_level,
    region_name,
    frequency,
    period_date,
    value,
    unit,
    is_rate_or_pct,
    higher_is_better,
    obs_status,
    ingested_at
)
-- 1. Eurostat + OECD SDMX observations
SELECT
    source_api || ':' || indicator_code || ':' || country_code || ':'
        || CASE
               WHEN dataset_code IN ('jvs_q_r21', 'isoc_e_aits') THEN 'r21:'
               WHEN dataset_code = 'jvs_q_nace2' THEN 'r2:'
               ELSE ''
           END
        || sector_code AS series_id,
    source_api,
    country_code,
    country_name,
    domain,
    indicator_code,
    indicator_name,
    CASE
        WHEN dataset_code IN ('jvs_q_r21', 'isoc_e_aits') THEN 'NACE_2_1'
        WHEN dataset_code IN ('jvs_q_nace2', 'lfsq_egan22d', 'sts_rb_q', 'sts_sepr_m', 'sts_setu_m') THEN 'NACE_2'
        ELSE 'NONE'
    END AS classification_version,
    sector_code,
    sector_group,
    sector_name,
    country_code AS region_code,
    'country' AS region_level,
    country_name AS region_name,
    frequency,
    period_date,
    value,
    unit,
    is_rate_or_pct,
    higher_is_better,
    obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_sdmx
WHERE value IS NOT NULL

UNION ALL

-- 2. GUS TranStat heavy trucks >12t (monthly real-economy leading signal)
SELECT
    'transtat:trucks_over_12t:POL:H' AS series_id,
    'transtat' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    'transport' AS domain,
    'trucks_over_12t' AS indicator_code,
    'Heavy Trucks >12t Active (TranStat)' AS indicator_name,
    'NONE' AS classification_version,
    'H' AS sector_code,
    'physical_industrial' AS sector_group,
    'Road Freight (>12t)' AS sector_name,
    'POL' AS region_code,
    'country' AS region_level,
    'Poland' AS region_name,
    'M' AS frequency,
    period_date,
    CAST(trucks_over_12t AS double) AS value,
    'vehicles' AS unit,
    false AS is_rate_or_pct,
    true AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_transtat_vehicles
WHERE trucks_over_12t IS NOT NULL

UNION ALL

-- 3. GUS TranStat total maritime port cargo (import + export, monthly)
SELECT
    'transtat:port_cargo_kt:POL:H' AS series_id,
    'transtat' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    'transport' AS domain,
    'port_cargo_kt' AS indicator_code,
    'Maritime Port Cargo Total (TranStat)' AS indicator_name,
    'NONE' AS classification_version,
    'H' AS sector_code,
    'physical_industrial' AS sector_group,
    'Maritime Ports (Total)' AS sector_name,
    'POL' AS region_code,
    'country' AS region_level,
    'Poland' AS region_name,
    'M' AS frequency,
    period_date,
    sum(coalesce(import_kt, 0e0) + coalesce(export_kt, 0e0)) AS value,
    'kt' AS unit,
    false AS is_rate_or_pct,
    true AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_transtat_port_cargo
GROUP BY period_date

UNION ALL

-- 4. GUS BDL P2687 monthly IT & Comms gross wages by voivodeship (2020-2026)
SELECT
    'bdl:avg_gross_wage_it:' || region_code AS series_id,
    'bdl' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    'wages' AS domain,
    'avg_gross_wage_it' AS indicator_code,
    'Gross Monthly Wage - IT & Comms (BDL)' AS indicator_name,
    'NACE_2' AS classification_version,
    'J' AS sector_code,
    'knowledge_ai' AS sector_group,
    'Information & Communication (J)' AS sector_name,
    region_code,
    'voivodeship' AS region_level,
    region_name,
    'M' AS frequency,
    period_date,
    value,
    'PLN' AS unit,
    false AS is_rate_or_pct,
    true AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_bdl_wages
WHERE value IS NOT NULL
  AND value > 0

UNION ALL

-- 5. GUS DBW monthly enterprise wages (376/12, PLN) and employment (375/12, thousands FTE) - NACE Rev. 2
SELECT
    'dbw:' || CASE WHEN d.id_zmienna = 376 THEN 'avg_gross_wage' ELSE 'employment' END
        || ':POL:r2:' || CASE WHEN p2.symbol = 'GR235269' THEN 'TOTAL' ELSE p2.symbol END AS series_id,
    'dbw' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    CASE WHEN d.id_zmienna = 376 THEN 'wages' ELSE 'labor_market' END AS domain,
    CASE WHEN d.id_zmienna = 376 THEN 'avg_gross_wage' ELSE 'employment' END AS indicator_code,
    CASE WHEN d.id_zmienna = 376 THEN 'Enterprise Gross Monthly Wage (DBW)' ELSE 'Enterprise Paid Employment (DBW)' END AS indicator_name,
    'NACE_2' AS classification_version,
    CASE WHEN p2.symbol = 'GR235269' THEN 'TOTAL' ELSE p2.symbol END AS sector_code,
    CASE
        WHEN p2.symbol = 'GR235269' THEN 'total'
        WHEN p2.symbol IN ('J', 'K', 'M') THEN 'knowledge_ai'
        WHEN p2.symbol IN ('B', 'C', 'D', 'E', 'F', 'H') THEN 'physical_industrial'
        WHEN p2.symbol IN ('G', 'I') THEN 'trade_hospitality'
        ELSE 'other'
    END AS sector_group,
    CASE
        WHEN p2.symbol = 'GR235269' THEN 'Enterprise Sector Total'
        WHEN p2.symbol = 'J' THEN 'Information & Communication (J)'
        WHEN p2.symbol = 'N' THEN 'Admin & Support Services (N)'
        WHEN p2.symbol = 'C' THEN 'Manufacturing (C)'
        WHEN p2.symbol = 'F' THEN 'Construction (F)'
        WHEN p2.symbol = 'H' THEN 'Transportation & Storage (H)'
        WHEN p2.symbol = 'G' THEN 'Wholesale & Retail Trade (G)'
        WHEN p2.symbol = 'I' THEN 'Accommodation & Food (I)'
        ELSE p2.nazwa_pozycja
    END AS sector_name,
    'POL' AS region_code,
    'country' AS region_level,
    'Poland' AS region_name,
    'M' AS frequency,
    CAST(date_parse(CAST(d.id_daty AS varchar) || '-' || lpad(CAST(d.id_okres - 246 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
    d.wartosc AS value,
    CASE WHEN d.id_zmienna = 376 THEN 'PLN' ELSE 'thousands' END AS unit,
    false AS is_rate_or_pct,
    true AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_dbw_data d
JOIN lakehouse.canary.raw_dbw_positions p2
  ON p2.id_przekroj = d.id_przekroj AND p2.id_wymiar = d.id_wymiar_2 AND p2.id_pozycja = d.id_pozycja_2
WHERE d.id_przekroj = 12
  AND d.id_pozycja_1 = 33617
  AND d.id_okres BETWEEN 247 AND 258
  AND d.wartosc IS NOT NULL
  AND ((d.id_zmienna = 376 AND d.id_sposob_prezentacji_miara = 243)
       OR (d.id_zmienna = 375 AND d.id_sposob_prezentacji_miara = 273))
  AND (length(p2.symbol) = 1 OR p2.symbol = 'GR235269')

UNION ALL

-- 6. GUS DBW quarterly vacancies by NACE Rev. 2.1 section (426/2197, thousands)
SELECT
    'dbw:vacancies:POL:r21:' || CASE WHEN p2.symbol = 'OG486844' THEN 'TOTAL' ELSE p2.symbol END AS series_id,
    'dbw' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    'labor_market' AS domain,
    'vacancies' AS indicator_code,
    'Job Vacancies (DBW, NACE 2.1)' AS indicator_name,
    'NACE_2_1' AS classification_version,
    CASE WHEN p2.symbol = 'OG486844' THEN 'TOTAL' ELSE p2.symbol END AS sector_code,
    CASE
        WHEN p2.symbol = 'OG486844' THEN 'total'
        WHEN p2.symbol IN ('J', 'K', 'L', 'N') THEN 'knowledge_ai'
        WHEN p2.symbol IN ('B', 'C', 'D', 'E', 'F', 'H') THEN 'physical_industrial'
        WHEN p2.symbol IN ('G', 'I') THEN 'trade_hospitality'
        ELSE 'other'
    END AS sector_group,
    CASE
        WHEN p2.symbol = 'OG486844' THEN 'Total Economy'
        WHEN p2.symbol = 'K' THEN 'IT & Telecoms (NACE 2.1 K)'
        WHEN p2.symbol = 'N' THEN 'Professional & Scientific (NACE 2.1 N)'
        WHEN p2.symbol = 'L' THEN 'Finance & Insurance (NACE 2.1 L)'
        WHEN p2.symbol = 'J' THEN 'Publishing & Media (NACE 2.1 J)'
        WHEN p2.symbol = 'C' THEN 'Manufacturing (C)'
        WHEN p2.symbol = 'F' THEN 'Construction (F)'
        WHEN p2.symbol = 'H' THEN 'Transportation & Storage (H)'
        ELSE p2.nazwa_pozycja
    END AS sector_name,
    'POL' AS region_code,
    'country' AS region_level,
    'Poland' AS region_name,
    'Q' AS frequency,
    CAST(date_parse(CAST(d.id_daty AS varchar) || '-' || lpad(CAST((d.id_okres - 270) * 3 + 1 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
    d.wartosc AS value,
    'thousands' AS unit,
    false AS is_rate_or_pct,
    true AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_dbw_data d
JOIN lakehouse.canary.raw_dbw_positions p2
  ON p2.id_przekroj = d.id_przekroj AND p2.id_wymiar = d.id_wymiar_2 AND p2.id_pozycja = d.id_pozycja_2
WHERE d.id_zmienna = 426
  AND d.id_przekroj = 2197
  AND d.id_pozycja_1 = 33617
  AND d.id_pozycja_3 = 660772
  AND d.id_sposob_prezentacji_miara = 356
  AND d.id_okres BETWEEN 270 AND 273
  AND d.wartosc IS NOT NULL

UNION ALL

-- 7. GUS DBW annual AI adoption in enterprises (1658/1942, Any AI technology, NACE 2.1)
SELECT
    'dbw:ai_adoption:POL:r21:' || CASE WHEN p2.symbol = 'OG486844' THEN 'TOTAL' ELSE p2.symbol END AS series_id,
    'dbw' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    'ai' AS domain,
    'ai_adoption' AS indicator_code,
    'Enterprises Using AI (DBW, NACE 2.1)' AS indicator_name,
    'NACE_2_1' AS classification_version,
    CASE WHEN p2.symbol = 'OG486844' THEN 'TOTAL' ELSE p2.symbol END AS sector_code,
    CASE
        WHEN p2.symbol = 'OG486844' THEN 'total'
        WHEN p2.symbol IN ('J', 'K', 'L', 'N') THEN 'knowledge_ai'
        WHEN p2.symbol IN ('B', 'C', 'D', 'E', 'F', 'H') THEN 'physical_industrial'
        WHEN p2.symbol IN ('G', 'I') THEN 'trade_hospitality'
        ELSE 'other'
    END AS sector_group,
    CASE WHEN p2.symbol = 'OG486844' THEN 'Total Enterprises' ELSE p2.nazwa_pozycja END AS sector_name,
    'POL' AS region_code,
    'country' AS region_level,
    'Poland' AS region_name,
    'A' AS frequency,
    CAST(date_parse(CAST(d.id_daty AS varchar) || '-01-01', '%Y-%m-%d') AS date) AS period_date,
    d.wartosc AS value,
    'pct' AS unit,
    true AS is_rate_or_pct,
    true AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_dbw_data d
JOIN lakehouse.canary.raw_dbw_positions p2
  ON p2.id_przekroj = d.id_przekroj AND p2.id_wymiar = d.id_wymiar_2 AND p2.id_pozycja = d.id_pozycja_2
WHERE d.id_zmienna = 1658
  AND d.id_przekroj = 1942
  AND d.id_pozycja_1 = 33617
  AND d.id_pozycja_3 = 12170677
  AND d.id_sposob_prezentacji_miara = 111
  AND d.wartosc IS NOT NULL

UNION ALL

-- 8. GUS DBW national monthly industrial production (814/807), registered unemployment (875/143), job offers (508/143)
SELECT
    'dbw:' || CASE d.id_zmienna
        WHEN 814 THEN 'ind_prod_gus'
        WHEN 875 THEN 'reg_unemp_rate'
        WHEN 508 THEN 'job_offers'
    END || ':POL:TOTAL' AS series_id,
    'dbw' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    CASE d.id_zmienna
        WHEN 814 THEN 'industry'
        ELSE 'labor_market'
    END AS domain,
    CASE d.id_zmienna
        WHEN 814 THEN 'ind_prod_gus'
        WHEN 875 THEN 'reg_unemp_rate'
        WHEN 508 THEN 'job_offers'
    END AS indicator_code,
    CASE d.id_zmienna
        WHEN 814 THEN 'Sold Industrial Production SA (DBW, 2021=100)'
        WHEN 875 THEN 'Registered Unemployment Rate (DBW)'
        WHEN 508 THEN 'Registered Job Offers (DBW)'
    END AS indicator_name,
    'NONE' AS classification_version,
    'TOTAL' AS sector_code,
    'total' AS sector_group,
    'Total Economy' AS sector_name,
    'POL' AS region_code,
    'country' AS region_level,
    'Poland' AS region_name,
    'M' AS frequency,
    CAST(date_parse(CAST(d.id_daty AS varchar) || '-' || lpad(CAST(d.id_okres - 246 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
    d.wartosc AS value,
    CASE d.id_zmienna
        WHEN 814 THEN 'index_2021_100'
        WHEN 875 THEN 'pct'
        WHEN 508 THEN 'count'
    END AS unit,
    CASE WHEN d.id_zmienna = 875 THEN true ELSE false END AS is_rate_or_pct,
    CASE WHEN d.id_zmienna = 875 THEN false ELSE true END AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_dbw_data d
WHERE d.id_pozycja_1 = 33617
  AND d.id_okres BETWEEN 247 AND 258
  AND d.wartosc IS NOT NULL
  AND (
      (d.id_zmienna = 814 AND d.id_przekroj = 807 AND d.id_pozycja_2 = 6661769 AND d.id_sposob_prezentacji_miara = 359)
      OR (d.id_zmienna = 875 AND d.id_przekroj = 143 AND d.id_sposob_prezentacji_miara = 95)
      OR (d.id_zmienna = 508 AND d.id_przekroj = 143 AND d.id_sposob_prezentacji_miara = 94)
  )

UNION ALL

-- 9. GUS DBW national-economy mean/median wages (1713/1714, sec 2729) and employment (1715, sec 2402) by NACE 2.1 division
SELECT
    'dbw:' || CASE d.id_zmienna
        WHEN 1713 THEN 'nat_mean_wage'
        WHEN 1714 THEN 'nat_median_wage'
        WHEN 1715 THEN 'nat_employment'
    END || ':POL:r21:' || CASE WHEN p2.symbol = 'OG486844' THEN 'TOTAL' ELSE p2.symbol END AS series_id,
    'dbw' AS source_api,
    'POL' AS country_code,
    'Poland' AS country_name,
    CASE WHEN d.id_zmienna = 1715 THEN 'labor_market' ELSE 'wages' END AS domain,
    CASE d.id_zmienna
        WHEN 1713 THEN 'nat_mean_wage'
        WHEN 1714 THEN 'nat_median_wage'
        WHEN 1715 THEN 'nat_employment'
    END AS indicator_code,
    CASE d.id_zmienna
        WHEN 1713 THEN 'National Economy Mean Gross Wage (NACE 2.1)'
        WHEN 1714 THEN 'National Economy Median Gross Wage (NACE 2.1)'
        WHEN 1715 THEN 'National Economy Paid Employment (NACE 2.1)'
    END AS indicator_name,
    'NACE_2_1' AS classification_version,
    CASE WHEN p2.symbol = 'OG486844' THEN 'TOTAL' ELSE p2.symbol END AS sector_code,
    CASE
        WHEN p2.symbol = 'OG486844' THEN 'total'
        WHEN p2.symbol IN ('K', '62', '63', 'N', '69', '70', '73') THEN 'knowledge_ai'
        WHEN p2.symbol IN ('C') THEN 'physical_industrial'
        ELSE 'other'
    END AS sector_group,
    CASE p2.symbol
        WHEN 'OG486844' THEN 'National Economy Total'
        WHEN 'K' THEN 'IT & Telecoms (K)'
        WHEN '62' THEN 'Computer Programming (62)'
        WHEN '63' THEN 'Computing Infrastructure & Data (63)'
        WHEN 'N' THEN 'Professional & Scientific (N)'
        WHEN '69' THEN 'Legal & Accounting (69)'
        WHEN '70' THEN 'Head Offices & Management Consultancy (70)'
        WHEN '73' THEN 'Advertising & Market Research (73)'
        WHEN 'C' THEN 'Manufacturing (C)'
        ELSE p2.nazwa_pozycja
    END AS sector_name,
    'POL' AS region_code,
    'country' AS region_level,
    'Poland' AS region_name,
    'M' AS frequency,
    CAST(date_parse(CAST(d.id_daty AS varchar) || '-' || lpad(CAST(d.id_okres - 246 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
    d.wartosc AS value,
    CASE WHEN d.id_zmienna = 1715 THEN 'thousands' ELSE 'PLN' END AS unit,
    false AS is_rate_or_pct,
    true AS higher_is_better,
    CAST(NULL AS varchar) AS obs_status,
    CAST(current_timestamp AS timestamp(6)) AS ingested_at
FROM lakehouse.canary.raw_dbw_data d
JOIN lakehouse.canary.raw_dbw_positions p2
  ON p2.id_przekroj = d.id_przekroj AND p2.id_wymiar = d.id_wymiar_2 AND p2.id_pozycja = d.id_pozycja_2
LEFT JOIN lakehouse.canary.raw_dbw_positions p3
  ON p3.id_przekroj = d.id_przekroj AND p3.id_wymiar = d.id_wymiar_3 AND p3.id_pozycja = d.id_pozycja_3
WHERE d.id_pozycja_1 = 33617
  AND d.id_okres BETWEEN 247 AND 258
  AND d.wartosc IS NOT NULL
  AND p2.symbol IN ('OG486844', 'K', '62', '63', 'N', '69', '70', '73', 'C')
  AND (
      (d.id_zmienna IN (1713, 1714) AND d.id_przekroj = 2729 AND d.id_sposob_prezentacji_miara = 243 AND p3.symbol = '0')
      OR (d.id_zmienna = 1715 AND d.id_przekroj = 2402 AND d.id_sposob_prezentacji_miara = 273)
  );
