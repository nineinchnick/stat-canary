-- Major economies macro comparison (OECD + Eurostat): CLI, Total & Youth Unemployment, CPI, GDP, Industrial Production.
-- Uses exact calendar-date self-join so intervening gaps (e.g. US CPI) do not break later annual comparisons.
WITH
raw_macro AS (
    SELECT
        series_id,
        country_code,
        country_name,
        source_api,
        indicator_code,
        indicator_name,
        frequency,
        period_date,
        value,
        unit,
        is_rate_or_pct
    FROM lakehouse.canary.observations
    WHERE region_level = 'country'
      AND source_api IN ('oecd', 'eurostat')
      AND indicator_code IN ('unemp_total', 'unemp_youth', 'cpi_yoy', 'oecd_cli', 'gdp_yoy', 'ind_prod')
      AND value IS NOT NULL
)
, base AS (
    SELECT
        c.*,
        CASE
            WHEN p.value IS NULL THEN NULL
            WHEN c.is_rate_or_pct THEN c.value - p.value
            ELSE (c.value - p.value) * 100e0 / nullif(p.value, 0)
        END AS yoy_change
    FROM raw_macro c
    LEFT JOIN raw_macro p
      ON p.series_id = c.series_id
     AND p.period_date = date_add('month', -12, c.period_date)
)
, pre2025 AS (
    SELECT
        country_code,
        indicator_code,
        avg(value) AS base_mean,
        stddev_samp(value) AS base_sd
    FROM base
    WHERE period_date BETWEEN DATE '2019-01-01' AND DATE '2024-12-31'
    GROUP BY country_code, indicator_code
    HAVING count(*) >= 12 AND stddev_samp(value) > 0
)
SELECT
    b.country_code,
    b.country_name,
    b.source_api,
    b.indicator_code,
    b.indicator_name,
    b.frequency,
    format_datetime(b.period_date, 'yyyy-MM-dd') AS period_date,
    round(b.value, 2) AS value,
    round(b.yoy_change, 2) AS yoy_change,
    round((b.value - p.base_mean) / p.base_sd, 2) AS z_score_vs_pre2025,
    b.unit
FROM base b
LEFT JOIN pre2025 p
  ON p.country_code = b.country_code AND p.indicator_code = b.indicator_code
ORDER BY b.indicator_code, b.country_code, b.period_date
