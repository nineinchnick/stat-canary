-- Software & Nearshoring Economics:
-- 1) productivity_decomp: 4Q output/worker vs implicit price/mix decomposition (PL/DE/CZ/FR/SE)
-- 2) productivity_trail: quarterly connected-scatter trail of headcount YoY vs output YoY
-- 3) modular_scissors: 9 service sectors (modular cognitive vs compute vs regulated/physical), PL vs DE spread & billing deflator
-- 4) regional_wage_hurdle: 16 Polish voivodeships BDL IT wage growth minus J62 SPPI growth
-- 5) bop_mirror: bilateral DE vs PL reported ICT import share of Germany
-- 6) capital_vs_recruitment: IP investment tilt (N117G/N11G) vs relative IT vacancy rate (K - B-T)
-- 7) cli_holdout: DE OECD CLI 3M change vs subsequent 3M PL J62/industry outperformance (train <=2024 vs holdout 2025+)
WITH
sdmx AS (
    SELECT * FROM lakehouse.canary.raw_sdmx WHERE value IS NOT NULL
)
-- 1 & 2. Programming productivity decomposition & quarterly trail
, j62_m AS (
    SELECT
        country_code,
        country_name,
        date_trunc('quarter', period_date) AS q_date,
        avg(CASE WHEN indicator_code = 'services_prod' THEN value END) AS prod_q,
        avg(CASE WHEN indicator_code = 'services_turnover' THEN value END) AS turn_q,
        count(CASE WHEN indicator_code = 'services_prod' THEN 1 END) AS n_prod,
        count(CASE WHEN indicator_code = 'services_turnover' THEN 1 END) AS n_turn
    FROM sdmx
    WHERE dataset_code IN ('sts_sepr_m', 'sts_setu_m')
      AND sector_code = 'J62'
      AND country_code IN ('POL', 'DEU', 'CZE', 'FRA', 'SWE')
    GROUP BY 1, 2, 3
    HAVING count(CASE WHEN indicator_code = 'services_prod' THEN 1 END) = 3
       AND count(CASE WHEN indicator_code = 'services_turnover' THEN 1 END) = 3
)
, j62_emp AS (
    SELECT country_code, period_date AS q_date, value AS emp_q
    FROM sdmx
    WHERE dataset_code = 'lfsq_egan22d' AND indicator_code = 'lfs_emp_nace2d' AND sector_code = 'J62'
)
, j62_roll AS (
    SELECT
        m.country_code,
        m.country_name,
        m.q_date,
        m.prod_q,
        m.turn_q,
        e.emp_q,
        avg(m.prod_q) OVER (PARTITION BY m.country_code ORDER BY m.q_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS prod_4q,
        avg(m.turn_q) OVER (PARTITION BY m.country_code ORDER BY m.q_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS turn_4q,
        avg(e.emp_q) OVER (PARTITION BY m.country_code ORDER BY m.q_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS emp_4q,
        count(*) OVER (PARTITION BY m.country_code ORDER BY m.q_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS n_q
    FROM j62_m m
    JOIN j62_emp e ON e.country_code = m.country_code AND e.q_date = m.q_date
)
, j62_yoy AS (
    SELECT
        c.country_code,
        c.country_name,
        c.q_date,
        100e0 * ln(c.prod_4q / nullif(p.prod_4q, 0)) AS g_prod,
        100e0 * ln(c.turn_4q / nullif(p.turn_4q, 0)) AS g_turn,
        100e0 * ln(c.emp_4q / nullif(p.emp_4q, 0)) AS g_emp,
        (c.prod_q - p.prod_q) * 100e0 / nullif(p.prod_q, 0) AS q_prod_yoy,
        (c.emp_4q - p.emp_4q) * 100e0 / nullif(p.emp_4q, 0) AS q_emp4_yoy,
        row_number() OVER (PARTITION BY c.country_code ORDER BY c.q_date DESC) AS rn
    FROM j62_roll c
    JOIN j62_roll p ON p.country_code = c.country_code AND p.q_date = date_add('month', -12, c.q_date)
    WHERE c.n_q = 4 AND p.n_q = 4
)
, sec_prod_decomp AS (
    SELECT
        'productivity_decomp' AS report_section,
        country_code AS entity_code,
        country_name AS entity_name,
        'J62' AS category,
        format('%d-Q%d', year(q_date), quarter(q_date)) AS period_label,
        format_datetime(q_date, 'yyyy-MM-dd') AS period_date,
        round(g_prod - g_emp, 2) AS metric_a,
        round(g_turn - g_prod, 2) AS metric_b,
        round(g_turn - g_emp, 2) AS metric_c,
        round(g_emp, 2) AS metric_d,
        'Real output/worker, implicit price/mix, nominal rev/worker, headcount (4Q log pts)' AS note
    FROM j62_yoy
    WHERE rn = 1
)
, sec_prod_trail AS (
    SELECT
        'productivity_trail' AS report_section,
        country_code AS entity_code,
        country_name AS entity_name,
        'J62' AS category,
        format('%d-Q%d', year(q_date), quarter(q_date)) AS period_label,
        format_datetime(q_date, 'yyyy-MM-dd') AS period_date,
        round(q_emp4_yoy, 2) AS metric_a,
        round(g_prod, 2) AS metric_b,
        round(g_prod - g_emp, 2) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'X=4Q headcount YoY %, Y=4Q output YoY log pts' AS note
    FROM j62_yoy
    WHERE rn <= 8
)

-- 3. Modular-Work Scissors across 9 service sectors (PL vs DE output YoY spread + implied billing deflator)
, svc_both AS (
    SELECT
        p.country_code,
        p.sector_code,
        p.sector_name,
        p.period_date,
        p.value AS prod_val,
        t.value AS turn_val,
        (t.value * 100e0) / nullif(p.value, 0) AS deflator_idx
    FROM sdmx p
    JOIN sdmx t
      ON t.dataset_code = 'sts_setu_m' AND p.dataset_code = 'sts_sepr_m'
     AND t.country_code = p.country_code AND t.sector_code = p.sector_code AND t.period_date = p.period_date
    WHERE p.country_code IN ('POL', 'DEU')
)
, svc_yoy AS (
    SELECT
        c.country_code,
        c.sector_code,
        c.sector_name,
        c.period_date,
        (c.prod_val - p.prod_val) * 100e0 / nullif(p.prod_val, 0) AS prod_yoy,
        (c.turn_val - p.turn_val) * 100e0 / nullif(p.turn_val, 0) AS turn_yoy,
        (c.deflator_idx - p.deflator_idx) * 100e0 / nullif(p.deflator_idx, 0) AS deflator_yoy
    FROM svc_both c
    JOIN svc_both p
      ON p.country_code = c.country_code AND p.sector_code = c.sector_code
     AND p.period_date = date_add('month', -12, c.period_date)
)
, svc_latest AS (
    SELECT
        pl.sector_code,
        pl.sector_name,
        pl.period_date,
        pl.prod_yoy AS pl_prod_yoy,
        de.prod_yoy AS de_prod_yoy,
        pl.prod_yoy - de.prod_yoy AS pl_minus_de_pp,
        pl.deflator_yoy AS pl_deflator_yoy,
        pl.turn_yoy AS pl_turn_yoy,
        row_number() OVER (PARTITION BY pl.sector_code ORDER BY pl.period_date DESC) AS rn
    FROM svc_yoy pl
    JOIN svc_yoy de ON de.country_code = 'DEU' AND pl.country_code = 'POL'
      AND de.sector_code = pl.sector_code AND de.period_date = pl.period_date
)
, sec_modular_scissors AS (
    SELECT
        'modular_scissors' AS report_section,
        sector_code AS entity_code,
        sector_name AS entity_name,
        CASE
            WHEN sector_code IN ('J62', 'M73', 'N78') THEN 'modular_cognitive'
            WHEN sector_code = 'J63' THEN 'compute_spine'
            ELSE 'regulated_or_physical'
        END AS category,
        format_datetime(period_date, 'yyyy-MM') AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(pl_minus_de_pp, 2) AS metric_a,
        round(pl_deflator_yoy, 2) AS metric_b,
        round(pl_prod_yoy, 2) AS metric_c,
        round(de_prod_yoy, 2) AS metric_d,
        'X=PL minus DE real output YoY pp, Y=PL implied billing deflator YoY %' AS note
    FROM svc_latest
    WHERE rn = 1
)

-- 4. Regional IT wage growth vs J62 SPPI productivity hurdle across 16 Polish voivodeships
, sppi_pl_latest AS (
    SELECT
        c.period_date,
        100e0 * ln(c.value / nullif(p.value, 0)) AS sppi_lp,
        row_number() OVER (ORDER BY c.period_date DESC) AS rn
    FROM sdmx c
    JOIN sdmx p ON p.dataset_code = c.dataset_code AND p.country_code = c.country_code
      AND p.sector_code = c.sector_code AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.dataset_code = 'sts_sepp_q' AND c.country_code = 'POL' AND c.sector_code = 'J62'
)
, bdl_reg AS (
    SELECT
        region_code,
        region_name,
        period_date,
        value,
        row_number() OVER (PARTITION BY region_code ORDER BY period_date DESC) AS rn
    FROM lakehouse.canary.raw_bdl_wages
    WHERE value IS NOT NULL AND value > 0
)
, bdl_3m AS (
    SELECT
        c.region_code,
        c.region_name,
        max(c.period_date) AS period_date,
        100e0 * ln(avg(c.value) / nullif(avg(p.value), 0)) AS wage_lp
    FROM bdl_reg c
    JOIN bdl_reg p ON p.region_code = c.region_code AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.rn <= 3
    GROUP BY c.region_code, c.region_name
)
, sec_regional_hurdle AS (
    SELECT
        'regional_wage_hurdle' AS report_section,
        b.region_code AS entity_code,
        b.region_name AS entity_name,
        CASE WHEN b.region_code IN ('071400000000', '011200000000', '030200000000', '042200000000') THEN 'tech_hub' ELSE 'other_region' END AS category,
        format_datetime(b.period_date, 'yyyy-MM') AS period_label,
        format_datetime(b.period_date, 'yyyy-MM-dd') AS period_date,
        round(b.wage_lp - s.sppi_lp, 2) AS metric_a,
        round(b.wage_lp, 2) AS metric_b,
        round(s.sppi_lp, 2) AS metric_c,
        round(pl_p.metric_a, 2) AS metric_d,
        'Required productivity hurdle (wage - SPPI log pts) vs national J62 output/worker' AS note
    FROM bdl_3m b
    CROSS JOIN (SELECT * FROM sppi_pl_latest WHERE rn = 1) s
    LEFT JOIN sec_prod_decomp pl_p ON pl_p.entity_code = 'POL'
)

-- 5. Bilateral German-Polish ICT mirror trade (bop_c6_q)
, bop_pivot AS (
    SELECT
        period_date,
        max(CASE WHEN country_code = 'DEU' AND sector_code = 'PL|DEB' THEN value END) AS de_imp_from_pl,
        max(CASE WHEN country_code = 'DEU' AND sector_code = 'WRL_REST|DEB' THEN value END) AS de_imp_world,
        max(CASE WHEN country_code = 'POL' AND sector_code = 'DE|CRE' THEN value END) AS pl_exp_to_de
    FROM sdmx
    WHERE dataset_code = 'bop_c6_q'
    GROUP BY period_date
)
, sec_bop_mirror AS (
    SELECT
        'bop_mirror' AS report_section,
        'PL_DE_ICT' AS entity_code,
        'Poland Share of German ICT Imports' AS entity_name,
        'SI' AS category,
        format('%d-Q%d', year(period_date), quarter(period_date)) AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(100e0 * de_imp_from_pl / nullif(de_imp_world, 0), 2) AS metric_a,
        round(100e0 * pl_exp_to_de / nullif(de_imp_world, 0), 2) AS metric_b,
        round(100e0 * ln(pl_exp_to_de / nullif(de_imp_from_pl, 0)), 2) AS metric_c,
        round(pl_exp_to_de, 1) AS metric_d,
        'Buyer (DE) share %, Seller (PL) share %, mirror log gap, PL->DE EUR M' AS note
    FROM bop_pivot
    WHERE de_imp_from_pl IS NOT NULL AND de_imp_world IS NOT NULL AND pl_exp_to_de IS NOT NULL
)

-- 6. Capital vs recruitment tilt (namq_10_an6 IP tilt vs jvs_q_r21 relative IT vacancies)
, inv_pivot AS (
    SELECT
        country_code,
        country_name,
        period_date,
        max(CASE WHEN sector_code = 'N117G' THEN value END) AS ip_val,
        max(CASE WHEN sector_code = 'N11G' THEN value END) AS tot_val
    FROM sdmx
    WHERE dataset_code = 'namq_10_an6'
    GROUP BY 1, 2, 3
)
, inv_tilt AS (
    SELECT
        c.country_code,
        c.country_name,
        c.period_date,
        100e0 * ln((c.ip_val / nullif(c.tot_val, 0)) / nullif(p.ip_val / nullif(p.tot_val, 0), 0)) AS inv_tilt_lp
    FROM inv_pivot c
    JOIN inv_pivot p ON p.country_code = c.country_code AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.ip_val IS NOT NULL AND c.tot_val IS NOT NULL AND p.ip_val IS NOT NULL AND p.tot_val IS NOT NULL
)
, vac_rel AS (
    SELECT
        country_code,
        period_date,
        max(CASE WHEN sector_code = 'K' THEN value END) - max(CASE WHEN sector_code = 'B-T' THEN value END) AS rel_vac
    FROM sdmx
    WHERE dataset_code = 'jvs_q_r21'
    GROUP BY 1, 2
)
, vac_rel_yoy AS (
    SELECT
        c.country_code,
        c.period_date,
        c.rel_vac - p.rel_vac AS rel_vac_yoy_pp,
        row_number() OVER (PARTITION BY c.country_code ORDER BY c.period_date DESC) AS rn
    FROM vac_rel c
    JOIN vac_rel p ON p.country_code = c.country_code AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.rel_vac IS NOT NULL AND p.rel_vac IS NOT NULL
)
, sec_capital_recruit AS (
    SELECT
        'capital_vs_recruitment' AS report_section,
        i.country_code AS entity_code,
        i.country_name AS entity_name,
        'IP_vs_K' AS category,
        format('%d-Q%d', year(i.period_date), quarter(i.period_date)) AS period_label,
        format_datetime(i.period_date, 'yyyy-MM-dd') AS period_date,
        round(i.inv_tilt_lp, 2) AS metric_a,
        round(v.rel_vac_yoy_pp, 2) AS metric_b,
        CAST(NULL AS double) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'X=IP vs total investment tilt (log pts), Y=Relative IT vacancy rate YoY (pp)' AS note
    FROM inv_tilt i
    JOIN vac_rel_yoy v ON v.country_code = i.country_code AND v.period_date = i.period_date
    WHERE v.rn <= 4
)

-- 7. Countercyclical holdout test: DE OECD CLI 3M change vs future 3M PL J62 / industry outperformance
, cli_de AS (
    SELECT period_date, value AS cli
    FROM sdmx WHERE country_code = 'DEU' AND indicator_code = 'oecd_cli'
)
, sw_ind_pl AS (
    SELECT
        s.period_date,
        s.value AS sw_val,
        i.value AS ind_val
    FROM sdmx s
    JOIN sdmx i ON i.country_code = 'POL' AND i.indicator_code = 'ind_prod' AND i.period_date = s.period_date
    WHERE s.dataset_code = 'sts_sepr_m' AND s.country_code = 'POL' AND s.sector_code = 'J62'
)
, cli_pairs AS (
    SELECT
        c.period_date,
        CASE WHEN c.period_date < DATE '2025-01-01' THEN 'train_pre2025' ELSE 'holdout_2025plus' END AS split,
        c.cli - cp.cli AS de_cli_3m_chg,
        100e0 * ln((sf.sw_val / nullif(sf.ind_val, 0)) / nullif(s0.sw_val / nullif(s0.ind_val, 0), 0)) AS fwd_sw_outperf_3m
    FROM cli_de c
    JOIN cli_de cp ON cp.period_date = date_add('month', -3, c.period_date)
    JOIN sw_ind_pl s0 ON s0.period_date = c.period_date
    JOIN sw_ind_pl sf ON sf.period_date = date_add('month', 3, c.period_date)
)
, cli_stats AS (
    SELECT
        split,
        corr(de_cli_3m_chg, fwd_sw_outperf_3m) AS r_val,
        regr_slope(fwd_sw_outperf_3m, de_cli_3m_chg) AS slope_val
    FROM cli_pairs
    GROUP BY split
)
, sec_cli_holdout AS (
    SELECT
        'cli_holdout' AS report_section,
        p.split AS entity_code,
        CASE p.split WHEN 'train_pre2025' THEN 'Training (2021-2024)' ELSE 'Holdout (2025+)' END AS entity_name,
        p.split AS category,
        format_datetime(p.period_date, 'yyyy-MM') AS period_label,
        format_datetime(p.period_date, 'yyyy-MM-dd') AS period_date,
        round(p.de_cli_3m_chg, 3) AS metric_a,
        round(p.fwd_sw_outperf_3m, 2) AS metric_b,
        round(s.r_val, 2) AS metric_c,
        round(s.slope_val, 2) AS metric_d,
        'X=DE CLI 3M change, Y=Future 3M PL J62 vs industry outperformance (log pts)' AS note
    FROM cli_pairs p
    JOIN cli_stats s ON s.split = p.split
)

SELECT * FROM sec_prod_decomp
UNION ALL SELECT * FROM sec_prod_trail
UNION ALL SELECT * FROM sec_modular_scissors
UNION ALL SELECT * FROM sec_regional_hurdle
UNION ALL SELECT * FROM sec_bop_mirror
UNION ALL SELECT * FROM sec_capital_recruit
UNION ALL SELECT * FROM sec_cli_holdout
ORDER BY report_section, entity_code, period_date
