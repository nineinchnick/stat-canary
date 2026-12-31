-- Sectoral wages, employment, and vacancies across Poland (DBW NACE 2 & 2.1) and EU (Eurostat jvs_q_nace2).
WITH base AS (
    SELECT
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
        is_rate_or_pct
    FROM lakehouse.canary.observations
    WHERE region_level = 'country'
      AND indicator_code IN ('avg_gross_wage', 'employment', 'vacancies', 'vacancy_rate')
      AND value IS NOT NULL
)
SELECT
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
    format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
    round(value, 2) AS value,
    round(
        CASE
            WHEN frequency = 'M' AND lag(period_date, 12) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date) = date_add('month', -12, period_date) THEN
                CASE
                    WHEN is_rate_or_pct THEN value - lag(value, 12) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date)
                    ELSE (value - lag(value, 12) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date)) * 100e0
                        / nullif(lag(value, 12) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date), 0)
                END
            WHEN frequency = 'Q' AND lag(period_date, 4) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date) = date_add('month', -12, period_date) THEN
                CASE
                    WHEN is_rate_or_pct THEN value - lag(value, 4) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date)
                    ELSE (value - lag(value, 4) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date)) * 100e0
                        / nullif(lag(value, 4) OVER (PARTITION BY source_api, country_code, indicator_code, classification_version, sector_code ORDER BY period_date), 0)
                END
        END,
        2
    ) AS yoy_pct,
    unit
FROM base
ORDER BY source_api, country_code, indicator_code, sector_code, period_date
