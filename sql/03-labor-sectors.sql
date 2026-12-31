-- Sectoral wages, employment, and vacancies across Poland (DBW NACE 2 & 2.1) and EU (Eurostat jvs_q_r21).
-- Uses exact calendar-date joins so missing periods never corrupt YoY calculations.
WITH base AS (
    SELECT
        series_id,
        source_api,
        country_code,
        country_name,
        indicator_code,
        indicator_name,
        classification_version,
        sector_code,
        sector_group,
        sector_name,
        frequency,
        period_date,
        value,
        unit,
        is_rate_or_pct,
        obs_status
    FROM lakehouse.canary.observations
    WHERE region_level = 'country'
      AND indicator_code IN (
          'avg_gross_wage', 'employment', 'vacancies', 'vacancy_rate',
          'nat_mean_wage', 'nat_median_wage', 'nat_employment',
          'lfs_emp_nace2d', 'firm_registrations', 'firm_bankruptcies',
          'services_prod', 'services_turnover'
      )
      AND value IS NOT NULL
)
SELECT
    c.source_api,
    c.country_code,
    c.country_name,
    c.indicator_code,
    c.indicator_name,
    c.classification_version,
    c.sector_code,
    c.sector_group,
    c.sector_name,
    c.frequency,
    format_datetime(c.period_date, 'yyyy-MM-dd') AS period_date,
    round(c.value, 2) AS value,
    round(
        CASE
            WHEN p.value IS NULL THEN NULL
            WHEN c.is_rate_or_pct THEN c.value - p.value
            ELSE (c.value - p.value) * 100e0 / nullif(p.value, 0)
        END,
        2
    ) AS yoy_pct,
    c.unit,
    c.obs_status
FROM base c
LEFT JOIN base p
  ON p.series_id = c.series_id
 AND p.period_date = date_add('month', -12, c.period_date)
ORDER BY c.source_api, c.country_code, c.indicator_code, c.sector_code, c.period_date
