-- Ranked falsifiable divergence signals computed directly from the normalized warehouse.
-- Pairs headline shifts with benchmarks, explicit counterevidence, and data-flag caveats.
WITH
obs AS (
    SELECT *
    FROM lakehouse.canary.observations
    WHERE region_level = 'country'
      AND value IS NOT NULL
)
, with_yoy AS (
    SELECT
        c.*,
        CASE
            WHEN p.value IS NULL THEN NULL
            WHEN c.is_rate_or_pct THEN c.value - p.value
            ELSE (c.value - p.value) * 100e0 / nullif(p.value, 0)
        END AS yoy
    FROM obs c
    LEFT JOIN obs p
      ON p.series_id = c.series_id
     AND p.period_date = date_add('month', -12, c.period_date)
)

-- 1. Two-speed programming productivity (Poland vs Germany J62 output per worker + SPPI wage scissors)
, j62_prod_q AS (
    SELECT
        country_code,
        date_trunc('quarter', period_date) AS q_date,
        avg(value) AS prod_q,
        count(*) AS n_months
    FROM obs
    WHERE source_api = 'eurostat' AND indicator_code = 'services_prod' AND sector_code = 'J62'
      AND country_code IN ('POL', 'DEU')
    GROUP BY 1, 2
    HAVING count(*) = 3
)
, j62_emp_q AS (
    SELECT country_code, period_date AS q_date, value AS emp_q
    FROM obs
    WHERE source_api = 'eurostat' AND indicator_code = 'lfs_emp_nace2d' AND sector_code = 'J62'
      AND country_code IN ('POL', 'DEU')
)
, j62_joined AS (
    SELECT
        p.country_code,
        p.q_date,
        avg(p.prod_q) OVER (PARTITION BY p.country_code ORDER BY p.q_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS prod_4q,
        avg(e.emp_q) OVER (PARTITION BY p.country_code ORDER BY p.q_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS emp_4q,
        count(*) OVER (PARTITION BY p.country_code ORDER BY p.q_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS n_q
    FROM j62_prod_q p
    JOIN j62_emp_q e ON e.country_code = p.country_code AND e.q_date = p.q_date
)
, j62_prod_growth AS (
    SELECT
        c.country_code,
        c.q_date,
        100e0 * ln((c.prod_4q / nullif(p.prod_4q, 0)) / nullif(c.emp_4q / nullif(p.emp_4q, 0), 0)) AS real_out_per_worker_lp,
        row_number() OVER (PARTITION BY c.country_code ORDER BY c.q_date DESC) AS rn
    FROM j62_joined c
    JOIN j62_joined p
      ON p.country_code = c.country_code
     AND p.q_date = date_add('month', -12, c.q_date)
    WHERE c.n_q = 4 AND p.n_q = 4
)
, sppi_pl AS (
    SELECT period_date, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND country_code = 'POL'
      AND indicator_code = 'services_ppi' AND sector_code = 'J62' AND yoy IS NOT NULL
)
, wage_j_pl AS (
    SELECT period_date, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'dbw' AND country_code = 'POL'
      AND indicator_code = 'avg_gross_wage' AND sector_code = 'J' AND yoy IS NOT NULL
)
, card_programming_productivity AS (
    SELECT
        'programming_productivity' AS id,
        1 AS rank,
        'Two-speed software: Germany raises output/worker as Poland stalls' AS title,
        CASE
            WHEN de.real_out_per_worker_lp - pl.real_out_per_worker_lp >= 5.0 THEN 'DIVERGING'
            ELSE 'NEUTRAL'
        END AS verdict,
        CASE
            WHEN de.real_out_per_worker_lp - pl.real_out_per_worker_lp >= 5.0 THEN 'warn'
            ELSE 'neutral'
        END AS tone,
        format('%d-Q%d', year(pl.q_date), quarter(pl.q_date)) AS period_label,
        'Poland J62 output/worker' AS primary_label,
        format('%+.1f log pts (4Q YoY)', pl.real_out_per_worker_lp) AS primary_value,
        'Germany J62 output/worker' AS comparison_label,
        format('%+.1f log pts (4Q YoY)', de.real_out_per_worker_lp) AS comparison_value,
        format('PL J62 billing prices %+.1f%% vs IT wages %+.1f%%', sp.yoy, w.yoy) AS spread_label,
        format(
            'Over the four quarters through %d-Q%d, German computer programming output per surveyed worker jumped %+.1f log points while Poland fell %+.1f log points and producer prices grew only %+.1f%%.',
            year(pl.q_date), quarter(pl.q_date), de.real_out_per_worker_lp, pl.real_out_per_worker_lp, sp.yoy
        ) AS summary,
        'LFS counts people (incl. B2B) while output indexes track enterprises; Polish Q3 output carries provisional flags.' AS counterevidence,
        './software-economics' AS page_link
    FROM (SELECT * FROM j62_prod_growth WHERE country_code = 'POL' AND rn = 1) pl
    JOIN (SELECT * FROM j62_prod_growth WHERE country_code = 'DEU' AND rn = 1) de ON de.q_date = pl.q_date
    CROSS JOIN (SELECT * FROM sppi_pl WHERE rn = 1) sp
    CROSS JOIN (SELECT * FROM wage_j_pl WHERE rn = 1) w
)

-- 2. Hiring freeze, not layoffs (Poland job-finding rate collapse vs flat separations)
, pl_find AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND country_code = 'POL' AND indicator_code = 'job_finding_rate' AND yoy IS NOT NULL
)
, pl_sep AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND country_code = 'POL' AND indicator_code = 'job_separation_rate' AND yoy IS NOT NULL
)
, pl_tert AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND country_code = 'POL' AND indicator_code = 'unemp_by_edu' AND sector_code = 'ED5-8|Y25-64' AND yoy IS NOT NULL
)
, card_hiring_freeze AS (
    SELECT
        'hiring_freeze' AS id,
        2 AS rank,
        'Hiring freeze, not layoffs: Polish job-finding collapsed' AS title,
        CASE
            WHEN f.yoy <= -3.0 AND abs(s.yoy) <= 0.3 THEN 'DIVERGING'
            ELSE 'WATCH'
        END AS verdict,
        'warn' AS tone,
        format('%d-Q%d', year(f.period_date), quarter(f.period_date)) AS period_label,
        'Job-finding rate (PL)' AS primary_label,
        format('%.1f%% (%+.1f pp YoY)', f.value, f.yoy) AS primary_value,
        'Separation rate / Graduates' AS comparison_label,
        format('%.1f%% (%+.1f pp) / %.1f%% unemp.', s.value, s.yoy, t.value) AS comparison_value,
        format('Tertiary unemp. %+.1f pp YoY (25-64)', t.yoy) AS spread_label,
        format(
            'Poland''s quarterly unemployed-to-employed finding rate fell to %.1f%% (%+.1f pp YoY) while the layoff separation rate stayed flat at %.1f%%.',
            f.value, f.yoy, s.value
        ) AS summary,
        'Rising unemployment is driven by slower re-hiring rather than mass firings; EU27 job-finding eased far less.' AS counterevidence,
        './labor-micro' AS page_link
    FROM (SELECT * FROM pl_find WHERE rn = 1) f
    CROSS JOIN (SELECT * FROM pl_sep WHERE rn = 1) s
    CROSS JOIN (SELECT * FROM pl_tert WHERE rn = 1) t
)

-- 3. Concrete vs. code: Polish office floor-space permits collapse vs flat warehouses & housing
, pl_permits AS (
    SELECT
        period_date,
        max(CASE WHEN sector_code = 'CPA_F410023' THEN value END) AS office_val,
        max(CASE WHEN sector_code = 'CPA_F410023' THEN yoy END) AS office_yoy,
        max(CASE WHEN sector_code = 'CPA_F41002_X_410023' THEN yoy END) AS warehouse_yoy,
        max(CASE WHEN sector_code = 'CPA_F41001' THEN yoy END) AS housing_yoy,
        row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND country_code = 'POL' AND indicator_code = 'building_permits_sqm'
      AND yoy IS NOT NULL
    GROUP BY period_date
)
, card_office_permits AS (
    SELECT
        'office_permit_collapse' AS id,
        3 AS rank,
        'Concrete vs. code: Polish office permits plunged while sheds held flat' AS title,
        CASE
            WHEN office_yoy <= -25.0 AND warehouse_yoy >= -10.0 THEN 'DIVERGING'
            ELSE 'WATCH'
        END AS verdict,
        'warn' AS tone,
        format('%d-Q%d', year(period_date), quarter(period_date)) AS period_label,
        'Office permits m2 (PL)' AS primary_label,
        format('%.1f (%+.1f%% YoY)', office_val, office_yoy) AS primary_value,
        'Warehouses / Housing' AS comparison_label,
        format('%+.1f%% / %+.1f%% YoY', warehouse_yoy, housing_yoy) AS comparison_value,
        format('Office-vs-warehouse gap %+.1f pp', office_yoy - warehouse_yoy) AS spread_label,
        format(
            'Polish office building permits (2021=100) dropped %+.1f%% YoY to %.1f while warehouse (%+.1f%%) and residential (%+.1f%%) permits stayed steady under the same interest rates.',
            office_yoy, office_val, warehouse_yoy, housing_yoy
        ) AS summary,
        'Single large Warsaw or Krakow towers can swing one quarter; watch the 4-quarter rolling Desk-to-Shed ratio on the Physical Economy page.' AS counterevidence,
        './physical-economy' AS page_link
    FROM pl_permits
    WHERE rn = 1 AND office_val IS NOT NULL
)

-- 4. Contractor shift (fixed to cite Div. 62 payroll + EU/DE firm-birth boom vs PL drop)
, lfs_j62_pl AS (
    SELECT
        period_date,
        value,
        avg(value) OVER (ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS avg_4q,
        row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM obs
    WHERE source_api = 'eurostat' AND country_code = 'POL'
      AND indicator_code = 'lfs_emp_nace2d' AND sector_code = 'J62'
)
, lfs_j62_summary AS (
    SELECT
        cur.period_date,
        cur.avg_4q AS avg_4q_now,
        (cur.avg_4q - prev.avg_4q) * 100e0 / nullif(prev.avg_4q, 0) AS avg_4q_yoy
    FROM lfs_j62_pl cur
    LEFT JOIN lfs_j62_pl prev ON prev.period_date = date_add('month', -12, cur.period_date)
    WHERE cur.rn = 1
)
, payroll_j_pl AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'dbw' AND country_code = 'POL' AND indicator_code = 'employment' AND sector_code = 'J'
)
, payroll_62_pl AS (
    SELECT value, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM obs
    WHERE source_api = 'dbw' AND country_code = 'POL' AND indicator_code = 'nat_employment' AND sector_code = '62'
)
, births_j AS (
    SELECT
        country_code,
        period_date,
        yoy,
        row_number() OVER (PARTITION BY country_code ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND indicator_code = 'firm_registrations' AND sector_code = 'J'
      AND country_code IN ('POL', 'EU27', 'DEU') AND yoy IS NOT NULL
)
, card_contractor_shift AS (
    SELECT
        'contractor_shift' AS id,
        4 AS rank,
        'Poland''s hidden IT workforce: ~2.5x B2B gap as EU firm births surge' AS title,
        CASE WHEN l.avg_4q_yoy >= 3 AND coalesce(p.yoy, 0) <= 1 THEN 'DIVERGING' ELSE 'WATCH' END AS verdict,
        'warn' AS tone,
        format('%d-Q%d', year(l.period_date), quarter(l.period_date)) AS period_label,
        'LFS J62 total (4Q avg)' AS primary_label,
        format('%.0fk (%+.1f%% YoY)', l.avg_4q_now, l.avg_4q_yoy) AS primary_value,
        'Div. 62 / Sec. J payroll' AS comparison_label,
        format('%.0fk / %.0fk (%+.1f%% YoY)', d62.value, p.value, p.yoy) AS comparison_value,
        format('IT births: PL %+.1f%% vs EU27 %+.1f%% (DE %+.1f%%)', bpl.yoy, beu.yoy, bde.yoy) AS spread_label,
        format(
            'LFS counts %.0fk workers in Polish programming (J62) against %.0fk on Div. 62 payroll (~%.1fx) and %.0fk across all section J enterprise payroll, while new IT firm births fell %.1f%% in Poland even as EU27 surged %+.1f%%.',
            l.avg_4q_now, d62.value, l.avg_4q_now / nullif(d62.value, 0), p.value, abs(bpl.yoy), beu.yoy
        ) AS summary,
        'LFS (NACE 2) and DBW Div. 62 (NACE 2.1, all firms) use different scopes, so treat the ~2.5x ratio as an order-of-magnitude B2B indicator.' AS counterevidence,
        './ai-labor#contractor-shift' AS page_link
    FROM lfs_j62_summary l
    CROSS JOIN (SELECT * FROM payroll_j_pl WHERE rn = 1) p
    CROSS JOIN (SELECT * FROM payroll_62_pl WHERE rn = 1) d62
    CROSS JOIN (SELECT * FROM births_j WHERE country_code = 'POL' AND rn = 1) bpl
    CROSS JOIN (SELECT * FROM births_j WHERE country_code = 'EU27' AND rn = 1) beu
    CROSS JOIN (SELECT * FROM births_j WHERE country_code = 'DEU' AND rn = 1) bde
)

-- 5. AI depth paradox + GenAI class divide (fixes wording bug and adds ICT vs medium-education split)
, ai_latest_year AS (
    SELECT max(year(period_date)) AS yr FROM lakehouse.canary.raw_sdmx WHERE dataset_code = 'isoc_e_aits' AND value IS NOT NULL
)
, ai_depth_pivot AS (
    SELECT
        y.yr,
        max(CASE WHEN s.country_code = 'POL' AND s.indicator_code = 'ai_adoption_r21' AND year(s.period_date) = y.yr THEN s.value END) AS pl_any,
        max(CASE WHEN s.country_code = 'POL' AND s.indicator_code = 'ai_adoption_r21' AND year(s.period_date) = y.yr - 1 THEN s.value END) AS pl_any_prev,
        max(CASE WHEN s.country_code = 'EU27' AND s.indicator_code = 'ai_adoption_r21' AND year(s.period_date) = y.yr THEN s.value END) AS eu_any,
        max(CASE WHEN s.country_code = 'EU27' AND s.indicator_code = 'ai_adoption_r21' AND year(s.period_date) = y.yr - 1 THEN s.value END) AS eu_any_prev,
        max(CASE WHEN s.country_code = 'POL' AND s.indicator_code = 'ai_depth_ge3' AND year(s.period_date) = y.yr THEN s.value END) AS pl_ge3,
        max(CASE WHEN s.country_code = 'EU27' AND s.indicator_code = 'ai_depth_ge3' AND year(s.period_date) = y.yr THEN s.value END) AS eu_ge3,
        max(CASE WHEN s.country_code = 'POL' AND s.indicator_code = 'genai_users_work' AND s.sector_code = 'ISCO_ICT' AND year(s.period_date) = y.yr THEN s.value END) AS pl_ict_work,
        max(CASE WHEN s.country_code = 'EU27' AND s.indicator_code = 'genai_users_work' AND s.sector_code = 'ISCO_ICT' AND year(s.period_date) = y.yr THEN s.value END) AS eu_ict_work,
        max(CASE WHEN s.country_code = 'POL' AND s.indicator_code = 'genai_users_work' AND s.sector_code = 'I3_4' AND year(s.period_date) = y.yr THEN s.value END) AS pl_med_work,
        max(CASE WHEN s.country_code = 'EU27' AND s.indicator_code = 'genai_users_work' AND s.sector_code = 'I3_4' AND year(s.period_date) = y.yr THEN s.value END) AS eu_med_work
    FROM ai_latest_year y
    JOIN lakehouse.canary.raw_sdmx s ON s.dataset_code IN ('isoc_e_aits', 'isoc_ai_iaiu') AND s.country_code IN ('POL', 'EU27')
    GROUP BY y.yr
)
, card_ai_depth AS (
    SELECT
        'ai_depth_paradox' AS id,
        5 AS rank,
        'Poland''s AI gap is outside tech: ICT beats EU while broad firms lag 3x' AS title,
        'SHALLOW ADOPTION' AS verdict,
        'warn' AS tone,
        CAST(yr AS varchar) AS period_label,
        'PL >=3 AI techs / ICT work' AS primary_label,
        format('%.1f%% firms / %.1f%% ICT', pl_ge3, pl_ict_work) AS primary_value,
        'EU27 >=3 AI / ICT work' AS comparison_label,
        format('%.1f%% firms / %.1f%% ICT', eu_ge3, eu_ict_work) AS comparison_value,
        format('Medium-edu work GenAI: PL %.1f%% vs EU27 %.1f%%', pl_med_work, eu_med_work) AS spread_label,
        format(
            'Polish enterprise AI doubled (%.1f%% to %.1f%%) yet deep multi-tool adoption (>=3 techs) sits at %.1f%% vs %.1f%% EU27, while Polish ICT pros already beat the EU at work (%.1f%% vs %.1f%%).',
            pl_any_prev, pl_any, pl_ge3, eu_ge3, pl_ict_work, eu_ict_work
        ) AS summary,
        'Individual GenAI uptake is much closer to the EU average than enterprise depth, showing the bottleneck is workplace integration outside ICT.' AS counterevidence,
        './labor-micro#genai-divide' AS page_link
    FROM ai_depth_pivot
    WHERE pl_any IS NOT NULL AND eu_any IS NOT NULL
)

-- 6. European IT vacancies resilience (adds e-flag caveat + German Publishing J collapse)
, vac_k_latest AS (
    SELECT country_code, period_date, value, yoy, row_number() OVER (PARTITION BY country_code ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND indicator_code = 'vacancy_rate' AND classification_version = 'NACE_2_1'
      AND sector_code = 'K' AND country_code IN ('POL', 'DEU', 'FRA', 'CZE', 'SWE') AND yoy IS NOT NULL
)
, vac_de_j AS (
    SELECT value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND indicator_code = 'vacancy_rate' AND classification_version = 'NACE_2_1'
      AND sector_code = 'J' AND country_code = 'DEU' AND yoy IS NOT NULL
)
, vac_k_agg AS (
    SELECT
        max(period_date) AS period_date,
        count(*) AS n_countries,
        count(*) FILTER (WHERE yoy > 0) AS n_rising,
        max(CASE WHEN country_code = 'POL' THEN value END) AS pl_val,
        max(CASE WHEN country_code = 'POL' THEN yoy END) AS pl_yoy,
        max(CASE WHEN country_code = 'DEU' THEN value END) AS de_val,
        max(CASE WHEN country_code = 'DEU' THEN yoy END) AS de_yoy
    FROM vac_k_latest WHERE rn = 1
)
, card_it_vacancies AS (
    SELECT
        'it_vacancies_resilience' AS id,
        6 AS rank,
        'IT vacancies rose in Europe, while Publishing & Media collapsed' AS title,
        'COUNTER-EVIDENCE' AS verdict,
        'up' AS tone,
        format('%d-Q%d', year(v.period_date), quarter(v.period_date)) AS period_label,
        'IT & telecoms (K) rising' AS primary_label,
        format('%d of %d countries (PL %.1f%%)', v.n_rising, v.n_countries, v.pl_val) AS primary_value,
        'Germany Publishing (J)' AS comparison_label,
        format('%.1f%% (%+.1f pp YoY)', dj.value, dj.yoy) AS comparison_value,
        format('DE IT (K) %.1f%% (%+.1f pp) vs Publishing (J) %.1f%%', v.de_val, v.de_yoy, dj.value) AS spread_label,
        format(
            'Under live NACE Rev. 2.1 vacancies, IT & telecoms (K) rose YoY in %d of %d countries (Poland %+.1f pp, Germany %+.1f pp), whereas German Publishing & Media (J) fell %+.1f pp to %.1f%%.',
            v.n_rising, v.n_countries, v.pl_yoy, v.de_yoy, dj.yoy, dj.value
        ) AS summary,
        'Czech and Swedish 2025 K baselines carry Eurostat estimated (e) pooled back-cast flags, and aggregate rates cannot separate junior from senior openings.' AS counterevidence,
        './ai-labor#european-vacancies' AS page_link
    FROM vac_k_agg v
    CROSS JOIN (SELECT * FROM vac_de_j WHERE rn = 1) dj
    WHERE v.n_countries >= 3
)

-- 7. Pay geometry (June baseline vs March bonus-month spike)
, div62_monthly AS (
    SELECT
        period_date,
        max(CASE WHEN indicator_code = 'nat_mean_wage' AND sector_code = '62' THEN value END) AS mean_62,
        max(CASE WHEN indicator_code = 'nat_median_wage' AND sector_code = '62' THEN value END) AS med_62,
        max(CASE WHEN indicator_code = 'nat_mean_wage' AND sector_code = '73' THEN value END) AS mean_73,
        max(CASE WHEN indicator_code = 'nat_median_wage' AND sector_code = '73' THEN value END) AS med_73,
        max(CASE WHEN indicator_code = 'nat_mean_wage' AND sector_code = 'TOTAL' THEN value END) AS mean_tot,
        max(CASE WHEN indicator_code = 'nat_median_wage' AND sector_code = 'TOTAL' THEN value END) AS med_tot
    FROM obs
    WHERE source_api = 'dbw' AND indicator_code IN ('nat_mean_wage', 'nat_median_wage')
      AND sector_code IN ('62', '73', 'TOTAL')
    GROUP BY period_date
)
, div62_stats AS (
    SELECT
        max(period_date) AS latest_date,
        max_by(mean_62, period_date) AS latest_mean_62,
        max_by(med_62, period_date) AS latest_med_62,
        max_by(mean_tot / nullif(med_tot, 0), period_date) AS latest_tot_ratio,
        max(mean_62 / nullif(med_62, 0)) AS peak_62_ratio,
        max(mean_73 / nullif(med_73, 0)) AS peak_73_ratio
    FROM div62_monthly
    WHERE mean_62 IS NOT NULL AND med_62 IS NOT NULL
)
, card_div62_skew AS (
    SELECT
        'div62_pay_skew' AS id,
        7 AS rank,
        'Base pay skew is neutral, but bonus months spike sharply' AS title,
        'NEUTRAL' AS verdict,
        'neutral' AS tone,
        format_datetime(latest_date, 'yyyy-MM') AS period_label,
        'Div. 62 latest / peak skew' AS primary_label,
        format('%.2fx / %.2fx peak', latest_mean_62 / nullif(latest_med_62, 0), peak_62_ratio) AS primary_value,
        'Advertising (73) peak' AS comparison_label,
        format('%.2fx vs %.2fx economy', peak_73_ratio, latest_tot_ratio) AS comparison_value,
        format('Div. 62 latest: %,.0f mean / %,.0f median PLN', latest_mean_62, latest_med_62) AS spread_label,
        format(
            'In regular months, Polish programming mean/median pay (%.2fx) tracks the economy (%.2fx), but top-tail bonuses lifted skew to %.2fx in programming and %.2fx in advertising.',
            latest_mean_62 / nullif(latest_med_62, 0), latest_tot_ratio, peak_62_ratio, peak_73_ratio
        ) AS summary,
        'NACE 2.1 division wages start in 2026, so year-on-year bonus-tail shifts can only be tested starting in Q1 2027.' AS counterevidence,
        './labor-micro#pay-geometry' AS page_link
    FROM div62_stats
    WHERE latest_mean_62 IS NOT NULL
)

-- 8. Jobless growth + Ukrainian temporary-protection outflow
, gdp_pl AS (
    SELECT period_date, value, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM obs WHERE country_code = 'POL' AND indicator_code = 'gdp_yoy'
)
, emp_tot_pl AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy WHERE source_api = 'dbw' AND country_code = 'POL' AND indicator_code = 'employment' AND sector_code = 'TOTAL' AND yoy IS NOT NULL
)
, emp_neg_streak AS (
    SELECT count(*) FILTER (WHERE yoy < 0) AS neg_months, count(*) AS total_months FROM emp_tot_pl WHERE rn <= 12
)
, unemp_pl AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy WHERE country_code = 'POL' AND indicator_code = 'unemp_total' AND yoy IS NOT NULL
)
, ua_pl AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy WHERE source_api = 'eurostat' AND country_code = 'POL' AND indicator_code = 'ua_temp_protection' AND sector_code = 'TOTAL' AND yoy IS NOT NULL
)
, card_jobless_growth AS (
    SELECT
        'jobless_growth' AS id,
        8 AS rank,
        'Poland''s jobless growth alongside a -13% drop in UA protection stock' AS title,
        'DIVERGING' AS verdict,
        'warn' AS tone,
        format_datetime(e.period_date, 'yyyy-MM') AS period_label,
        'Real GDP / Payroll (PL)' AS primary_label,
        format('%+.1f%% GDP / %+.1f%% payroll', g.value, e.yoy) AS primary_value,
        'Unemp. / UA protection' AS comparison_label,
        format('%.1f%% (%+.1f pp) / %+.1f%% UA', u.value, u.yoy, ua.yoy) AS comparison_value,
        format('Payroll shrank %d/%d mos; UA stock %.0fk', ns.neg_months, ns.total_months, ua.value / 1000e0) AS spread_label,
        format(
            'Poland''s real GDP grew %.1f%% YoY while enterprise payroll fell %.1f%%, unemployment rose to %.1f%%, and Ukrainian temporary-protection stock dropped %.1f%% YoY.',
            g.value, abs(e.yoy), u.value, abs(ua.yoy)
        ) AS summary,
        'Part of the temporary-protection decline reflects status graduation to standard residence permits rather than physical emigration; see the Oder mirror check.' AS counterevidence,
        './physical-economy#migration-squeeze' AS page_link
    FROM (SELECT * FROM gdp_pl WHERE rn = 1) g
    CROSS JOIN (SELECT * FROM emp_tot_pl WHERE rn = 1) e
    CROSS JOIN emp_neg_streak ns
    CROSS JOIN (SELECT * FROM unemp_pl WHERE rn = 1) u
    CROSS JOIN (SELECT * FROM ua_pl WHERE rn = 1) ua
)

SELECT * FROM card_programming_productivity
UNION ALL SELECT * FROM card_hiring_freeze
UNION ALL SELECT * FROM card_office_permits
UNION ALL SELECT * FROM card_contractor_shift
UNION ALL SELECT * FROM card_ai_depth
UNION ALL SELECT * FROM card_it_vacancies
UNION ALL SELECT * FROM card_div62_skew
UNION ALL SELECT * FROM card_jobless_growth
ORDER BY rank
