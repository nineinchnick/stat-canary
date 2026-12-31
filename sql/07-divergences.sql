-- Ranked falsifiable divergence signals computed directly from the normalized warehouse.
-- Each row pairs a headline trend with its benchmark and explicit counterevidence so the home page leads with findings.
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

-- 1. Contractor shift: Polish LFS J62 (incl. B2B) vs GUS enterprise payroll & section J firm births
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
        cur.value AS latest_val,
        cur.avg_4q AS avg_4q_now,
        prev.avg_4q AS avg_4q_prev,
        (cur.avg_4q - prev.avg_4q) * 100e0 / nullif(prev.avg_4q, 0) AS avg_4q_yoy
    FROM lfs_j62_pl cur
    LEFT JOIN lfs_j62_pl prev
      ON prev.period_date = date_add('month', -12, cur.period_date)
    WHERE cur.rn = 1
)
, payroll_j_pl AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'dbw' AND country_code = 'POL'
      AND indicator_code = 'employment' AND sector_code = 'J'
)
, births_j_pl AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat' AND country_code = 'POL'
      AND indicator_code = 'firm_registrations' AND sector_code = 'J'
)
, card_contractor_shift AS (
    SELECT
        'contractor_shift' AS id,
        1 AS rank,
        'Poland''s hidden IT workforce: B2B vs payroll' AS title,
        CASE
            WHEN l.avg_4q_yoy >= 3 AND coalesce(p.yoy, 0) <= 1 THEN 'DIVERGING'
            WHEN coalesce(b.yoy, 0) <= -5 THEN 'WATCH'
            ELSE 'NEUTRAL'
        END AS verdict,
        CASE
            WHEN l.avg_4q_yoy >= 3 AND coalesce(p.yoy, 0) <= 1 THEN 'warn'
            ELSE 'neutral'
        END AS tone,
        format('%d-Q%d', year(l.period_date), quarter(l.period_date)) AS period_label,
        'LFS J62 total (4Q avg)' AS primary_label,
        format('%.0fk (%+.1f%% YoY)', l.avg_4q_now, l.avg_4q_yoy) AS primary_value,
        'GUS payroll (section J)' AS comparison_label,
        format('%.0fk (%+.1f%% YoY)', p.value, p.yoy) AS comparison_value,
        format('Ratio %.2fx; IT firm births %+.1f%% YoY', l.avg_4q_now / nullif(p.value, 0), b.yoy) AS spread_label,
        format(
            'Eurostat''s labour force survey counts %.0fk people in Polish computer programming (J62), %s %.1f%% on a 4-quarter average, while GUS enterprise payroll for all of section J sits flat at %.0fk.',
            l.avg_4q_now,
            CASE WHEN l.avg_4q_yoy >= 0 THEN 'up' ELSE 'down' END,
            abs(l.avg_4q_yoy),
            p.value
        ) AS summary,
        format(
            'New IT firm registrations %s %.1f%% YoY in %d-Q%d, suggesting fewer new sole proprietorships even as total J62 headcount remains elevated.',
            CASE WHEN b.yoy < 0 THEN 'fell' ELSE 'rose' END,
            abs(b.yoy),
            year(b.period_date),
            quarter(b.period_date)
        ) AS counterevidence,
        './ai-labor#contractor-shift' AS page_link
    FROM lfs_j62_summary l
    CROSS JOIN (SELECT * FROM payroll_j_pl WHERE rn = 1) p
    CROSS JOIN (SELECT * FROM births_j_pl WHERE rn = 1) b
)

-- 2. AI adoption depth paradox: Poland headline AI doubled, yet >=3-tech depth trails EU by ~3x
, ai_latest_year AS (
    SELECT max(year(period_date)) AS yr
    FROM lakehouse.canary.raw_sdmx
    WHERE dataset_code = 'isoc_e_aits' AND value IS NOT NULL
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
        max(CASE WHEN s.country_code = 'POL' AND s.indicator_code = 'genai_users_total' AND year(s.period_date) = y.yr THEN s.value END) AS pl_genai,
        max(CASE WHEN s.country_code = 'EU27' AND s.indicator_code = 'genai_users_total' AND year(s.period_date) = y.yr THEN s.value END) AS eu_genai
    FROM ai_latest_year y
    JOIN lakehouse.canary.raw_sdmx s
      ON s.dataset_code IN ('isoc_e_aits', 'isoc_ai_iaiu')
     AND s.country_code IN ('POL', 'EU27')
    GROUP BY y.yr
)
, card_ai_depth AS (
    SELECT
        'ai_depth_paradox' AS id,
        2 AS rank,
        'Poland AI adoption doubled, yet deep use lags 3x' AS title,
        CASE
            WHEN (eu_any - pl_any) > (eu_any_prev - pl_any_prev) AND eu_ge3 >= pl_ge3 * 2 THEN 'SHALLOW ADOPTION'
            ELSE 'WATCH'
        END AS verdict,
        'warn' AS tone,
        CAST(yr AS varchar) AS period_label,
        'Poland >=3 AI techs' AS primary_label,
        format('%.1f%% (any AI: %.1f%%)', pl_ge3, pl_any) AS primary_value,
        'EU27 >=3 AI techs' AS comparison_label,
        format('%.1f%% (any AI: %.1f%%)', eu_ge3, eu_any) AS comparison_value,
        format('EU gap widened from %.1f pp to %.1f pp', eu_any_prev - pl_any_prev, eu_any - pl_any) AS spread_label,
        format(
            'Polish enterprise AI use jumped from %.1f%% to %.1f%% in %d, yet the gap to the EU27 widened and multi-tool deployment (>=3 technologies) sits at %.1f%% versus %.1f%% in the EU.',
            pl_any_prev, pl_any, yr, pl_ge3, eu_ge3
        ) AS summary,
        format(
            'Individual generative AI uptake is faster: %.1f%% of Poles used GenAI in %d versus %.1f%% across the EU27.',
            pl_genai, yr, eu_genai
        ) AS counterevidence,
        './ai-labor#ai-depth' AS page_link
    FROM ai_depth_pivot
    WHERE pl_any IS NOT NULL AND eu_any IS NOT NULL
)

-- 3. European IT vacancies resilience (counter-evidence to simple AI displacement)
, vac_k_latest AS (
    SELECT
        country_code,
        period_date,
        value,
        yoy,
        row_number() OVER (PARTITION BY country_code ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'eurostat'
      AND indicator_code = 'vacancy_rate'
      AND classification_version = 'NACE_2_1'
      AND sector_code = 'K'
      AND country_code IN ('POL', 'DEU', 'FRA', 'CZE', 'SWE')
      AND yoy IS NOT NULL
)
, vac_k_agg AS (
    SELECT
        max(period_date) AS period_date,
        count(*) AS n_countries,
        count(*) FILTER (WHERE yoy > 0) AS n_rising,
        count(*) FILTER (WHERE yoy < 0) AS n_falling,
        max(CASE WHEN country_code = 'POL' THEN value END) AS pl_val,
        max(CASE WHEN country_code = 'POL' THEN yoy END) AS pl_yoy,
        max(CASE WHEN country_code = 'DEU' THEN value END) AS de_val,
        max(CASE WHEN country_code = 'DEU' THEN yoy END) AS de_yoy
    FROM vac_k_latest
    WHERE rn = 1
)
, card_it_vacancies AS (
    SELECT
        'it_vacancies_resilience' AS id,
        3 AS rank,
        'IT vacancies rose across Europe in 2026' AS title,
        CASE
            WHEN n_rising > n_falling THEN 'COUNTER-EVIDENCE'
            WHEN n_falling >= 4 THEN 'DIVERGING'
            ELSE 'NEUTRAL'
        END AS verdict,
        CASE
            WHEN n_rising > n_falling THEN 'up'
            WHEN n_falling >= 4 THEN 'down'
            ELSE 'neutral'
        END AS tone,
        format('%d-Q%d', year(period_date), quarter(period_date)) AS period_label,
        'Rising IT vacancy rates' AS primary_label,
        format('%d of %d countries', n_rising, n_countries) AS primary_value,
        'Poland / Germany (K)' AS comparison_label,
        format('%.1f%% (%+.1f pp) / %.1f%% (%+.1f pp)', pl_val, pl_yoy, de_val, de_yoy) AS comparison_value,
        'Live Eurostat jvs_q_r21 (NACE Rev. 2.1)' AS spread_label,
        format(
            'Under the live NACE Rev. 2.1 vacancy survey (section K), IT vacancy rates rose year-on-year in %d of %d tracked European countries, including Poland and Germany.',
            n_rising, n_countries
        ) AS summary,
        'Higher vacancy rates contradict a broad AI hiring freeze, though aggregate rates cannot separate junior versus senior openings.' AS counterevidence,
        './ai-labor#european-vacancies' AS page_link
    FROM vac_k_agg
    WHERE n_countries >= 3
)

-- 4. Division 62 Computer Programming pay skew (mean vs median wage)
, div62_latest AS (
    SELECT max(period_date) AS period_date
    FROM obs
    WHERE source_api = 'dbw' AND indicator_code = 'nat_mean_wage' AND sector_code = '62'
)
, div62_pivot AS (
    SELECT
        l.period_date,
        max(CASE WHEN o.indicator_code = 'nat_mean_wage' AND o.sector_code = '62' THEN o.value END) AS mean_62,
        max(CASE WHEN o.indicator_code = 'nat_median_wage' AND o.sector_code = '62' THEN o.value END) AS med_62,
        max(CASE WHEN o.indicator_code = 'nat_mean_wage' AND o.sector_code = 'TOTAL' THEN o.value END) AS mean_tot,
        max(CASE WHEN o.indicator_code = 'nat_median_wage' AND o.sector_code = 'TOTAL' THEN o.value END) AS med_tot
    FROM div62_latest l
    JOIN obs o
      ON o.source_api = 'dbw'
     AND o.period_date = l.period_date
     AND o.indicator_code IN ('nat_mean_wage', 'nat_median_wage')
     AND o.sector_code IN ('62', 'TOTAL')
    GROUP BY l.period_date
)
, card_div62_skew AS (
    SELECT
        'div62_pay_skew' AS id,
        4 AS rank,
        'Programming pay skew tracks the national baseline' AS title,
        CASE
            WHEN (mean_62 / nullif(med_62, 0)) - (mean_tot / nullif(med_tot, 0)) >= 0.05 THEN 'DIVERGING'
            ELSE 'NEUTRAL'
        END AS verdict,
        CASE
            WHEN (mean_62 / nullif(med_62, 0)) - (mean_tot / nullif(med_tot, 0)) >= 0.05 THEN 'warn'
            ELSE 'neutral'
        END AS tone,
        format_datetime(period_date, 'yyyy-MM') AS period_label,
        'Div. 62 mean / median' AS primary_label,
        format('%,.0f / %,.0f PLN', mean_62, med_62) AS primary_value,
        'Mean-to-median ratio' AS comparison_label,
        format('%.2fx vs %.2fx overall', mean_62 / nullif(med_62, 0), mean_tot / nullif(med_tot, 0)) AS comparison_value,
        format('Excess skew %+.1f pp', ((mean_62 / nullif(med_62, 0)) - (mean_tot / nullif(med_tot, 0))) * 100) AS spread_label,
        format(
            'In Polish computer programming (PKD 2025 division 62), the mean wage is %.1f%% above the median, closely matching the %.1f%% right-skew of the whole economy.',
            (mean_62 / nullif(med_62, 0) - 1) * 100,
            (mean_tot / nullif(med_tot, 0) - 1) * 100
        ) AS summary,
        'A null finding so far: payroll wage distribution has not stretched sharply toward senior staff, though B2B contractors sit outside payroll data.' AS counterevidence,
        './ai-labor#div62-pay-skew' AS page_link
    FROM div62_pivot
    WHERE mean_62 IS NOT NULL AND med_62 IS NOT NULL
)

-- 5. Jobless growth in Poland: real GDP grows while enterprise payroll shrinks and unemployment ticks up
, gdp_pl AS (
    SELECT period_date, value, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM obs
    WHERE country_code = 'POL' AND indicator_code = 'gdp_yoy'
)
, emp_tot_pl AS (
    SELECT
        period_date,
        value,
        yoy,
        row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE source_api = 'dbw' AND country_code = 'POL'
      AND indicator_code = 'employment' AND sector_code = 'TOTAL'
      AND yoy IS NOT NULL
)
, emp_neg_streak AS (
    SELECT count(*) FILTER (WHERE yoy < 0) AS neg_months, count(*) AS total_months
    FROM emp_tot_pl
    WHERE rn <= 12
)
, unemp_pl AS (
    SELECT period_date, value, yoy, row_number() OVER (ORDER BY period_date DESC) AS rn
    FROM with_yoy
    WHERE country_code = 'POL'
      AND indicator_code = 'unemp_total'
      AND yoy IS NOT NULL
)
, card_jobless_growth AS (
    SELECT
        'jobless_growth' AS id,
        5 AS rank,
        'Poland''s jobless growth: GDP expands as payroll shrinks' AS title,
        CASE
            WHEN g.value >= 2.0 AND e.yoy < 0 AND u.yoy > 0 THEN 'DIVERGING'
            WHEN g.value >= 2.0 AND e.yoy < 0 THEN 'WATCH'
            ELSE 'NEUTRAL'
        END AS verdict,
        CASE
            WHEN g.value >= 2.0 AND e.yoy < 0 THEN 'warn'
            ELSE 'neutral'
        END AS tone,
        format_datetime(e.period_date, 'yyyy-MM') AS period_label,
        'Real GDP growth (PL)' AS primary_label,
        format('%+.1f%% (%d-Q%d)', g.value, year(g.period_date), quarter(g.period_date)) AS primary_value,
        'Payroll / Unemployment' AS comparison_label,
        format('%+.1f%% YoY / %.1f%% (%+.1f pp)', e.yoy, u.value, u.yoy) AS comparison_value,
        format('Payroll shrank in %d of last %d months', ns.neg_months, ns.total_months) AS spread_label,
        format(
            'Poland''s real GDP expanded %.1f%% YoY while enterprise-sector payroll %s %.1f%% YoY and harmonized unemployment reached %.1f%%.',
            g.value,
            CASE WHEN e.yoy < 0 THEN 'fell' ELSE 'rose' END,
            abs(e.yoy),
            u.value
        ) AS summary,
        'Demographic aging shrinks labour supply, but rising unemployment alongside falling headcount points to softer labour demand too.' AS counterevidence,
        './global' AS page_link
    FROM (SELECT * FROM gdp_pl WHERE rn = 1) g
    CROSS JOIN (SELECT * FROM emp_tot_pl WHERE rn = 1) e
    CROSS JOIN emp_neg_streak ns
    CROSS JOIN (SELECT * FROM unemp_pl WHERE rn = 1) u
)

SELECT * FROM card_contractor_shift
UNION ALL SELECT * FROM card_ai_depth
UNION ALL SELECT * FROM card_it_vacancies
UNION ALL SELECT * FROM card_div62_skew
UNION ALL SELECT * FROM card_jobless_growth
ORDER BY rank
