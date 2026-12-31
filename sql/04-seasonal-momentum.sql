-- Pure-SQL centered 12M seasonal adjustment + 3M moving-average SAAR vs 12M YoY momentum inflection detector.
-- Respects higher_is_better polarity so falling unemployment is labeled IMPROVING rather than EARLY DOWNTURN.
WITH
monthly_series AS (
    SELECT
        series_id,
        country_code,
        country_name,
        source_api,
        indicator_code,
        indicator_name,
        period_date,
        month(period_date) AS cal_month,
        value,
        unit,
        is_rate_or_pct,
        higher_is_better
    FROM lakehouse.canary.observations
    WHERE region_level = 'country'
      AND frequency = 'M'
      AND indicator_code IN ('trucks_over_12t', 'port_cargo_kt', 'ind_prod', 'oecd_cli', 'unemp_total', 'unemp_youth')
      AND value IS NOT NULL
      AND value > 0
)
, with_cma AS (
    SELECT
        *,
        CASE
            WHEN count(value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 6 PRECEDING AND 5 FOLLOWING) = 12
             AND count(value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 5 PRECEDING AND 6 FOLLOWING) = 12
            THEN 0.5 * (
                avg(value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 6 PRECEDING AND 5 FOLLOWING)
                + avg(value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 5 PRECEDING AND 6 FOLLOWING)
            )
        END AS cma_12
    FROM monthly_series
)
, raw_factors AS (
    SELECT
        series_id,
        cal_month,
        avg(value / nullif(cma_12, 0)) AS raw_factor
    FROM with_cma
    WHERE cma_12 IS NOT NULL
    GROUP BY series_id, cal_month
)
, norm_factors AS (
    SELECT
        series_id,
        cal_month,
        raw_factor / nullif(avg(raw_factor) OVER (PARTITION BY series_id), 0) AS seasonal_factor
    FROM raw_factors
)
, sa AS (
    SELECT
        m.series_id,
        m.country_code,
        m.country_name,
        m.source_api,
        m.indicator_code,
        m.indicator_name,
        m.period_date,
        m.value,
        m.unit,
        m.is_rate_or_pct,
        m.higher_is_better,
        CASE
            WHEN m.indicator_code IN ('ind_prod', 'oecd_cli', 'unemp_total', 'unemp_youth') THEN m.value
            ELSE m.value / coalesce(f.seasonal_factor, 1.0)
        END AS sa_value
    FROM monthly_series m
    LEFT JOIN norm_factors f
      ON f.series_id = m.series_id AND f.cal_month = m.cal_month
)
, sa_avg AS (
    SELECT
        *,
        CASE
            WHEN count(sa_value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) = 3
            THEN avg(sa_value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
        END AS sa_3m_avg,
        CASE
            WHEN count(sa_value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 5 PRECEDING AND 3 PRECEDING) = 3
            THEN avg(sa_value) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 5 PRECEDING AND 3 PRECEDING)
        END AS prev_3m_avg
    FROM sa
)
, momentum AS (
    SELECT
        c.*,
        CASE
            WHEN lag(c.period_date, 5) OVER (PARTITION BY c.series_id ORDER BY c.period_date) = date_add('month', -5, c.period_date)
             AND c.sa_3m_avg IS NOT NULL AND c.prev_3m_avg IS NOT NULL THEN
                CASE
                    WHEN c.is_rate_or_pct THEN (c.sa_3m_avg - c.prev_3m_avg) * 4e0
                    ELSE (power(c.sa_3m_avg / nullif(c.prev_3m_avg, 0), 4e0) - 1e0) * 100e0
                END
        END AS saar_3m,
        CASE
            WHEN p.sa_value IS NULL THEN NULL
            WHEN c.is_rate_or_pct THEN c.sa_value - p.sa_value
            ELSE (c.sa_value - p.sa_value) * 100e0 / nullif(p.sa_value, 0)
        END AS yoy_12m
    FROM sa_avg c
    LEFT JOIN sa p
      ON p.series_id = c.series_id
     AND p.period_date = date_add('month', -12, c.period_date)
)
SELECT
    series_id,
    country_code,
    country_name,
    source_api,
    indicator_code,
    indicator_name,
    format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
    round(value, 2) AS value,
    round(sa_value, 2) AS sa_value,
    round(saar_3m, 2) AS saar_3m,
    round(yoy_12m, 2) AS yoy_12m,
    round(saar_3m - yoy_12m, 2) AS spread_3m_vs_12m,
    CASE
        WHEN saar_3m IS NULL OR yoy_12m IS NULL THEN 'INSUFFICIENT HISTORY'
        WHEN higher_is_better = false THEN
            CASE
                WHEN saar_3m > 0.25 AND yoy_12m <= 0 THEN 'EARLY WORSENING'
                WHEN saar_3m < -0.25 AND yoy_12m >= 0 THEN 'EARLY IMPROVEMENT'
                WHEN saar_3m - yoy_12m >= 1.0 THEN 'WORSENING'
                WHEN saar_3m - yoy_12m <= -1.0 THEN 'IMPROVING'
                ELSE 'STEADY'
            END
        ELSE
            CASE
                WHEN saar_3m < 0 AND yoy_12m >= 0 THEN 'EARLY DOWNTURN'
                WHEN saar_3m > 0 AND yoy_12m <= 0 THEN 'EARLY RECOVERY'
                WHEN saar_3m - yoy_12m >= 2.0 THEN 'ACCELERATING'
                WHEN saar_3m - yoy_12m <= -2.0 THEN 'DECELERATING'
                ELSE 'STEADY'
            END
    END AS inflection_signal,
    unit
FROM momentum
WHERE period_date >= DATE '2021-01-01'
ORDER BY series_id, period_date
