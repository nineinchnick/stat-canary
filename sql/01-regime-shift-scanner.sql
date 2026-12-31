-- Cross-indicator early-trend & structural-break scanner (Poland + Major Economies).
-- Compares recent YoY changes against the 2019-2024 pre-agent baseline (watch >= 1.5 sigma, breakout >= 2.0 sigma).
WITH
series_monthly AS (
    SELECT
        series_id,
        country_code,
        country_name,
        source_api,
        domain,
        indicator_code,
        indicator_name,
        sector_code,
        sector_group,
        sector_name,
        frequency,
        period_date,
        value,
        unit,
        is_rate_or_pct,
        CASE
            WHEN frequency = 'M' AND lag(period_date, 12) OVER (PARTITION BY series_id ORDER BY period_date) = date_add('month', -12, period_date) THEN
                CASE
                    WHEN is_rate_or_pct THEN value - lag(value, 12) OVER (PARTITION BY series_id ORDER BY period_date)
                    ELSE (value - lag(value, 12) OVER (PARTITION BY series_id ORDER BY period_date)) * 100e0
                        / nullif(abs(lag(value, 12) OVER (PARTITION BY series_id ORDER BY period_date)), 0)
                END
            WHEN frequency = 'Q' AND lag(period_date, 4) OVER (PARTITION BY series_id ORDER BY period_date) = date_add('month', -12, period_date) THEN
                CASE
                    WHEN is_rate_or_pct THEN value - lag(value, 4) OVER (PARTITION BY series_id ORDER BY period_date)
                    ELSE (value - lag(value, 4) OVER (PARTITION BY series_id ORDER BY period_date)) * 100e0
                        / nullif(abs(lag(value, 4) OVER (PARTITION BY series_id ORDER BY period_date)), 0)
                END
        END AS yoy
    FROM lakehouse.canary.observations
    WHERE region_level = 'country'
      AND frequency IN ('M', 'Q')
      AND value IS NOT NULL
)
, with_rolling AS (
    SELECT
        *,
        avg(yoy) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS yoy_3m,
        avg(yoy) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 5 PRECEDING AND CURRENT ROW) AS yoy_6m,
        lag(yoy, 6) OVER (PARTITION BY series_id ORDER BY period_date) AS yoy_prev_6m
    FROM series_monthly
)
, baseline AS (
    SELECT
        series_id,
        avg(yoy) AS baseline_mean,
        stddev_samp(yoy) AS baseline_sd,
        count(yoy) AS baseline_n
    FROM with_rolling
    WHERE period_date BETWEEN DATE '2019-01-01' AND DATE '2024-12-31'
      AND yoy IS NOT NULL
    GROUP BY series_id
    HAVING count(yoy) >= 12 AND stddev_samp(yoy) > 0
)
, scored AS (
    SELECT
        r.*,
        b.baseline_mean,
        b.baseline_sd,
        (r.yoy - b.baseline_mean) / b.baseline_sd AS z_score,
        row_number() OVER (PARTITION BY r.series_id ORDER BY r.period_date DESC) AS recency_rank
    FROM with_rolling r
    LEFT JOIN baseline b ON b.series_id = r.series_id
    WHERE r.yoy IS NOT NULL
)
, streaks AS (
    SELECT
        series_id,
        count(*) FILTER (WHERE recency_rank <= 3 AND abs(z_score) >= 1.5) AS streak_months
    FROM scored
    GROUP BY series_id
)
SELECT
    s.series_id,
    s.country_code,
    s.country_name,
    s.source_api,
    s.domain,
    s.indicator_code,
    s.indicator_name,
    s.sector_code,
    s.sector_group,
    s.sector_name,
    s.frequency,
    format_datetime(s.period_date, 'yyyy-MM') AS latest_period,
    round(s.value, 2) AS latest_value,
    s.unit,
    round(s.yoy, 2) AS yoy_latest,
    round(s.yoy_3m, 2) AS yoy_3m,
    round(s.yoy_6m, 2) AS yoy_6m,
    round(s.yoy - s.yoy_prev_6m, 2) AS accel_6m,
    round(s.baseline_mean, 2) AS baseline_mean,
    round(s.baseline_sd, 2) AS baseline_sd,
    round(s.z_score, 2) AS z_score,
    coalesce(st.streak_months, 0) AS streak_months,
    CASE
        WHEN s.z_score >= 2.0 THEN 'BREAKOUT HIGH'
        WHEN s.z_score <= -2.0 THEN 'BREAKOUT LOW'
        WHEN s.z_score >= 1.5 THEN 'WATCH HIGH'
        WHEN s.z_score <= -1.5 THEN 'WATCH LOW'
        ELSE 'NORMAL'
    END AS status
FROM scored s
LEFT JOIN streaks st ON st.series_id = s.series_id
WHERE s.recency_rank = 1
ORDER BY abs(coalesce(s.z_score, 0)) DESC, s.country_code, s.indicator_code
