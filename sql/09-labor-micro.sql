-- Labor Micro-Dynamics & Cohort Reports:
-- 1) labor_flows: quarterly job-finding vs separation rates and steady-state u* (lfsi_long_q)
-- 2) unemp_education: quarterly unemployment by education level (lfsq_urgaed, Y25-64)
-- 3) genai_divide: 2026 GenAI any-use vs work-use cohort dumbbell & conversion (isoc_ai_iaiu)
-- 4) first_rung_wedge: ISCO-08 occupation x age (15-24 vs 15-64) 4Q wedge with blue-collar placebos (lfsq_egais)
-- 5) j62_demographics: J62 employment growth by under-40 vs 40-64 and women's share (lfsq_egan22d)
-- 6) pay_geometry: monthly mean/median bonus-month amplitude + median vs mean gender pay gap (DBW 1713/1714 sec 2729)
WITH
sdmx AS (
    SELECT * FROM lakehouse.canary.raw_sdmx WHERE value IS NOT NULL
)

-- 1. Job-finding vs separation flows
, flows_pivot AS (
    SELECT
        country_code,
        country_name,
        period_date,
        max(CASE WHEN indicator_code = 'job_finding_rate' THEN value END) AS find_rate,
        max(CASE WHEN indicator_code = 'job_separation_rate' THEN value END) AS sep_rate
    FROM sdmx
    WHERE dataset_code = 'lfsi_long_q'
    GROUP BY 1, 2, 3
)
, sec_labor_flows AS (
    SELECT
        'labor_flows' AS report_section,
        country_code AS entity_code,
        country_name AS entity_name,
        'flows' AS category,
        format('%d-Q%d', year(period_date), quarter(period_date)) AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(find_rate, 2) AS metric_a,
        round(sep_rate, 2) AS metric_b,
        round(100e0 * sep_rate / nullif(sep_rate + find_rate, 0), 2) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'Job-finding rate %, Separation rate %, Implied steady-state u* %' AS note
    FROM flows_pivot
    WHERE find_rate IS NOT NULL AND sep_rate IS NOT NULL
)

-- 2. Unemployment by education (25-64)
, sec_unemp_edu AS (
    SELECT
        'unemp_education' AS report_section,
        country_code AS entity_code,
        country_name AS entity_name,
        split_part(sector_code, '|', 1) AS category,
        format('%d-Q%d', year(period_date), quarter(period_date)) AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(value, 2) AS metric_a,
        CAST(NULL AS double) AS metric_b,
        CAST(NULL AS double) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        sector_name AS note
    FROM sdmx
    WHERE dataset_code = 'lfsq_urgaed'
      AND split_part(sector_code, '|', 2) = 'Y25-64'
      AND country_code IN ('POL', 'DEU', 'FRA', 'CZE', 'SWE', 'EU27')
)

-- 3. GenAI class divide (latest year cohort dumbbell: Poland vs EU27)
, genai_yr AS (
    SELECT max(period_date) AS max_d FROM sdmx WHERE dataset_code = 'isoc_ai_iaiu'
)
, genai_pivot AS (
    SELECT
        s.country_code,
        s.country_name,
        s.sector_code,
        s.sector_name,
        s.period_date,
        max(CASE WHEN s.indicator_code = 'genai_users_total' THEN s.value END) AS any_pct,
        max(CASE WHEN s.indicator_code = 'genai_users_work' THEN s.value END) AS work_pct
    FROM sdmx s
    JOIN genai_yr y ON s.period_date = y.max_d
    WHERE s.dataset_code = 'isoc_ai_iaiu'
      AND s.country_code IN ('POL', 'EU27')
    GROUP BY 1, 2, 3, 4, 5
)
, sec_genai_divide AS (
    SELECT
        'genai_divide' AS report_section,
        country_code || ':' || sector_code AS entity_code,
        sector_name AS entity_name,
        country_code AS category,
        CAST(year(period_date) AS varchar) AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(any_pct, 1) AS metric_a,
        round(work_pct, 1) AS metric_b,
        round(100e0 * work_pct / nullif(any_pct, 0), 1) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'Any GenAI %, At-work GenAI %, Work conversion %' AS note
    FROM genai_pivot
    WHERE any_pct IS NOT NULL AND work_pct IS NOT NULL
)

-- 4. Vanishing first rung (ISCO-08 occupation x age 4Q wedge, dropping 'u' unreliable cells)
, occ_clean AS (
    SELECT
        country_code,
        country_name,
        split_part(sector_code, '|', 1) AS occ_code,
        split_part(sector_code, '|', 2) AS age_code,
        period_date,
        avg(value) OVER (
            PARTITION BY country_code, sector_code
            ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) AS avg_4q,
        count(*) OVER (
            PARTITION BY country_code, sector_code
            ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) AS n_q
    FROM sdmx
    WHERE dataset_code = 'lfsq_egais'
      AND split_part(sector_code, '|', 3) = 'EMP'
      AND (obs_status IS NULL OR obs_status NOT LIKE '%u%')
      AND country_code IN ('EU27', 'DEU', 'POL')
)
, occ_yoy AS (
    SELECT
        c.country_code,
        c.country_name,
        c.occ_code,
        c.age_code,
        c.period_date,
        (c.avg_4q - p.avg_4q) * 100e0 / nullif(p.avg_4q, 0) AS yoy_4q,
        row_number() OVER (PARTITION BY c.country_code, c.occ_code, c.age_code ORDER BY c.period_date DESC) AS rn
    FROM occ_clean c
    JOIN occ_clean p
      ON p.country_code = c.country_code AND p.occ_code = c.occ_code AND p.age_code = c.age_code
     AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.n_q = 4 AND p.n_q = 4
)
, occ_piv AS (
    SELECT
        country_code,
        country_name,
        occ_code,
        max(period_date) AS period_date,
        max(CASE WHEN age_code = 'Y15-24' THEN yoy_4q END) AS youth_yoy,
        max(CASE WHEN age_code = 'Y15-64' THEN yoy_4q END) AS all_yoy
    FROM occ_yoy
    WHERE rn = 1
    GROUP BY 1, 2, 3
)
, sec_first_rung AS (
    SELECT
        'first_rung_wedge' AS report_section,
        o.country_code || ':' || o.occ_code AS entity_code,
        CASE o.occ_code
            WHEN 'OC1' THEN 'Managers (OC1)'
            WHEN 'OC2' THEN 'Professionals (OC2)'
            WHEN 'OC3' THEN 'Technicians (OC3)'
            WHEN 'OC4' THEN 'Clerical Support (OC4)'
            WHEN 'OC5' THEN 'Service & Sales (OC5)'
            WHEN 'OC6' THEN 'Skilled Agriculture (OC6)'
            WHEN 'OC7' THEN 'Craft & Trades (OC7)'
            WHEN 'OC8' THEN 'Plant Operators (OC8)'
            WHEN 'OC9' THEN 'Elementary (OC9)'
            ELSE o.occ_code
        END AS entity_name,
        o.country_code AS category,
        format('%d-Q%d', year(o.period_date), quarter(o.period_date)) AS period_label,
        format_datetime(o.period_date, 'yyyy-MM-dd') AS period_date,
        round((o.youth_yoy - o.all_yoy) - (t.youth_yoy - t.all_yoy), 2) AS metric_a,
        round(o.youth_yoy, 2) AS metric_b,
        round(o.all_yoy, 2) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        CASE WHEN o.occ_code IN ('OC2', 'OC4') THEN 'ai_exposed_desk' ELSE 'other_or_placebo' END AS note
    FROM occ_piv o
    JOIN occ_piv t ON t.country_code = o.country_code AND t.occ_code = 'TOTAL'
    WHERE o.occ_code <> 'TOTAL'
      AND o.youth_yoy IS NOT NULL AND o.all_yoy IS NOT NULL
      AND t.youth_yoy IS NOT NULL AND t.all_yoy IS NOT NULL
)

-- 5. J62 age & gender cohort shift (4Q averages, PL vs DE vs EU27)
, j62_coh AS (
    SELECT
        country_code,
        country_name,
        period_date,
        max(CASE WHEN sector_code = 'J62' THEN value END) AS tot_val,
        max(CASE WHEN sector_code = 'J62|Y15-39|T' THEN value END) AS u40_val,
        max(CASE WHEN sector_code = 'J62|Y40-64|T' THEN value END) AS o40_val,
        max(CASE WHEN sector_code = 'J62|Y15-64|F' THEN value END) AS fem_val
    FROM sdmx
    WHERE dataset_code = 'lfsq_egan22d'
      AND country_code IN ('POL', 'DEU', 'EU27')
    GROUP BY 1, 2, 3
)
, j62_coh_4q AS (
    SELECT
        country_code,
        country_name,
        period_date,
        avg(tot_val) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS tot_4q,
        avg(u40_val) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS u40_4q,
        avg(o40_val) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS o40_4q,
        avg(fem_val) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS fem_4q,
        count(*) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS n_q
    FROM j62_coh
    WHERE tot_val IS NOT NULL
)
, sec_j62_demo AS (
    SELECT
        'j62_demographics' AS report_section,
        c.country_code AS entity_code,
        c.country_name AS entity_name,
        'J62' AS category,
        format('%d-Q%d', year(c.period_date), quarter(c.period_date)) AS period_label,
        format_datetime(c.period_date, 'yyyy-MM-dd') AS period_date,
        round((c.u40_4q - p.u40_4q) * 100e0 / nullif(p.u40_4q, 0), 2) AS metric_a,
        round((c.o40_4q - p.o40_4q) * 100e0 / nullif(p.o40_4q, 0), 2) AS metric_b,
        round(100e0 * c.fem_4q / nullif(c.tot_4q, 0), 1) AS metric_c,
        round(c.tot_4q - p.tot_4q, 1) AS metric_d,
        'Under-40 YoY %, 40-64 YoY %, Female share %, Total 4Q YoY delta (k)' AS note
    FROM j62_coh_4q c
    JOIN j62_coh_4q p ON p.country_code = c.country_code AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.n_q = 4 AND p.n_q = 4
)

-- 6. Pay geometry: monthly bonus-month skew amplitude + median vs mean gender pay gap (DBW 1713/1714 sec 2729)
, dbw_pay AS (
    SELECT
        p2.symbol AS div_code,
        CASE p2.symbol
            WHEN 'OG486844' THEN 'National Economy Total'
            WHEN 'K' THEN 'IT & Telecoms (K)'
            WHEN '62' THEN 'Computer Programming (62)'
            WHEN '63' THEN 'Computing & Data (63)'
            WHEN 'N' THEN 'Professional & Scientific (N)'
            WHEN '69' THEN 'Legal & Accounting (69)'
            WHEN '70' THEN 'Management Consultancy (70)'
            WHEN '73' THEN 'Advertising & Research (73)'
            WHEN 'C' THEN 'Manufacturing (C)'
            WHEN 'F' THEN 'Construction (F)'
            WHEN 'G' THEN 'Wholesale & Retail (G)'
            WHEN 'H' THEN 'Transport & Storage (H)'
            WHEN 'L' THEN 'Finance & Insurance (L)'
            ELSE p2.nazwa_pozycja
        END AS div_name,
        CAST(date_parse(CAST(d.id_daty AS varchar) || '-' || lpad(CAST(d.id_okres - 246 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        max(CASE WHEN d.id_zmienna = 1713 AND p3.symbol = '0' THEN d.wartosc END) AS mean_all,
        max(CASE WHEN d.id_zmienna = 1714 AND p3.symbol = '0' THEN d.wartosc END) AS med_all,
        max(CASE WHEN d.id_zmienna = 1713 AND p3.symbol = '1' THEN d.wartosc END) AS mean_m,
        max(CASE WHEN d.id_zmienna = 1713 AND p3.symbol = '2' THEN d.wartosc END) AS mean_f,
        max(CASE WHEN d.id_zmienna = 1714 AND p3.symbol = '1' THEN d.wartosc END) AS med_m,
        max(CASE WHEN d.id_zmienna = 1714 AND p3.symbol = '2' THEN d.wartosc END) AS med_f
    FROM lakehouse.canary.raw_dbw_data d
    JOIN lakehouse.canary.raw_dbw_positions p2
      ON p2.id_przekroj = d.id_przekroj AND p2.id_wymiar = d.id_wymiar_2 AND p2.id_pozycja = d.id_pozycja_2
    JOIN lakehouse.canary.raw_dbw_positions p3
      ON p3.id_przekroj = d.id_przekroj AND p3.id_wymiar = d.id_wymiar_3 AND p3.id_pozycja = d.id_pozycja_3
    WHERE d.id_zmienna IN (1713, 1714)
      AND d.id_przekroj = 2729
      AND d.id_pozycja_1 = 33617
      AND d.id_sposob_prezentacji_miara = 243
      AND d.id_okres BETWEEN 247 AND 258
      AND d.wartosc IS NOT NULL
      AND p2.symbol IN ('OG486844', 'K', '62', '63', 'N', '69', '70', '73', 'L', 'C', 'F', 'G', 'H')
    GROUP BY 1, 2, 3
)
, pay_geo_agg AS (
    SELECT
        div_code,
        div_name,
        max(period_date) AS latest_date,
        max(mean_all / nullif(med_all, 0)) AS max_ratio,
        min(mean_all / nullif(med_all, 0)) AS min_ratio,
        avg((1e0 - med_f / nullif(med_m, 0)) * 100e0) AS median_gender_gap_pct,
        avg((1e0 - mean_f / nullif(mean_m, 0)) * 100e0) AS mean_gender_gap_pct
    FROM dbw_pay
    WHERE mean_all IS NOT NULL AND med_all IS NOT NULL
    GROUP BY 1, 2
)
, sec_pay_geometry AS (
    SELECT
        'pay_geometry' AS report_section,
        CASE WHEN div_code = 'OG486844' THEN 'TOTAL' ELSE div_code END AS entity_code,
        div_name AS entity_name,
        CASE WHEN div_code IN ('62', '63', '69', '70', '73', 'K', 'L', 'N') THEN 'knowledge_ai' ELSE 'other' END AS category,
        format_datetime(latest_date, 'yyyy-MM') AS period_label,
        format_datetime(latest_date, 'yyyy-MM-dd') AS period_date,
        round(median_gender_gap_pct, 2) AS metric_a,
        round(mean_gender_gap_pct, 2) AS metric_b,
        round(max_ratio, 2) AS metric_c,
        round(max_ratio - min_ratio, 2) AS metric_d,
        'X=Median gender gap %, Y=Mean gender gap %, Peak mean/median ratio, Bonus amplitude' AS note
    FROM pay_geo_agg
    WHERE median_gender_gap_pct IS NOT NULL AND mean_gender_gap_pct IS NOT NULL
)

SELECT * FROM sec_labor_flows
UNION ALL SELECT * FROM sec_unemp_edu
UNION ALL SELECT * FROM sec_genai_divide
UNION ALL SELECT * FROM sec_first_rung
UNION ALL SELECT * FROM sec_j62_demo
UNION ALL SELECT * FROM sec_pay_geometry
ORDER BY report_section, entity_code, period_date
