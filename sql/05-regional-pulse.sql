-- Poland 16-voivodeship IT & Comms monthly gross wages (GUS BDL P2687, 2020-2026) and tech-hub spread.
-- Uses exact 12-month calendar join so missing years never produce multi-year fake YoY jumps.
WITH
raw_reg AS (
    SELECT
        region_code,
        region_name,
        upper(region_name) IN ('MAZOWIECKIE', 'MAŁOPOLSKIE', 'DOLNOŚLĄSKIE', 'POMORSKIE') AS is_tech_hub,
        indicator_code,
        indicator_name,
        year(period_date) AS year,
        month(period_date) AS month,
        period_date,
        value,
        unit
    FROM lakehouse.canary.observations
    WHERE region_level = 'voivodeship'
      AND indicator_code = 'avg_gross_wage_it'
      AND value IS NOT NULL
      AND value > 0
)
, reg AS (
    SELECT
        c.*,
        CASE
            WHEN p.value IS NULL THEN NULL
            ELSE (c.value - p.value) * 100e0 / nullif(p.value, 0)
        END AS yoy_pct
    FROM raw_reg c
    LEFT JOIN raw_reg p
      ON p.region_code = c.region_code
     AND p.period_date = date_add('month', -12, c.period_date)
)
, medians AS (
    SELECT
        period_date,
        approx_percentile(yoy_pct, 0.5) AS national_median_yoy
    FROM reg
    WHERE yoy_pct IS NOT NULL
    GROUP BY period_date
)
SELECT
    r.region_code,
    r.region_name,
    r.is_tech_hub,
    r.indicator_code,
    r.indicator_name,
    r.year,
    r.month,
    format_datetime(r.period_date, 'yyyy-MM-dd') AS period_date,
    round(r.value, 2) AS value,
    round(r.yoy_pct, 2) AS yoy_pct,
    round(m.national_median_yoy, 2) AS national_median_yoy,
    round(r.yoy_pct - m.national_median_yoy, 2) AS spread_vs_poland_pp,
    r.unit
FROM reg r
LEFT JOIN medians m ON m.period_date = r.period_date
ORDER BY r.period_date, r.region_name
