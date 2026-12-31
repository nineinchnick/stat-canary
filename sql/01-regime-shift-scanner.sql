-- Cross-indicator early-trend & structural-break scanner (Poland + Major Economies).
-- Uses exact calendar-date joins (immune to intervening gaps) and flags STALE (>6 mo) and NO BASELINE explicitly.
WITH
country_obs AS (
    SELECT
        series_id,
        country_code,
        country_name,
        source_api,
        domain,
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
        higher_is_better,
        obs_status
    FROM lakehouse.canary.observations
    WHERE region_level = 'country'
      AND frequency IN ('M', 'Q')
      AND value IS NOT NULL
)
, global_max AS (
    SELECT max(period_date) AS max_period_date FROM country_obs
)
, series_yoy AS (
    SELECT
        c.*,
        CASE
            WHEN p.value IS NULL THEN NULL
            WHEN c.is_rate_or_pct THEN c.value - p.value
            ELSE (c.value - p.value) * 100e0 / nullif(abs(p.value), 0)
        END AS yoy
    FROM country_obs c
    LEFT JOIN country_obs p
      ON p.series_id = c.series_id
     AND p.period_date = date_add('month', -12, c.period_date)
)
, with_rolling AS (
    SELECT
        *,
        avg(yoy) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS yoy_3m,
        avg(yoy) OVER (PARTITION BY series_id ORDER BY period_date ROWS BETWEEN 5 PRECEDING AND CURRENT ROW) AS yoy_6m,
        lag(yoy, 6) OVER (PARTITION BY series_id ORDER BY period_date) AS yoy_prev_6m
    FROM series_yoy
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
        date_diff('month', r.period_date, gm.max_period_date) AS months_stale,
        row_number() OVER (PARTITION BY r.series_id ORDER BY r.period_date DESC) AS recency_rank
    FROM with_rolling r
    CROSS JOIN global_max gm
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
    s.classification_version,
    s.sector_code,
    s.sector_group,
    s.sector_name,
    s.frequency,
    format_datetime(s.period_date, 'yyyy-MM') AS latest_period,
    s.months_stale,
    s.obs_status,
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
        WHEN s.months_stale > 6 THEN 'STALE'
        WHEN s.z_score IS NULL THEN 'NO BASELINE'
        WHEN s.z_score >= 2.0 THEN 'BREAKOUT HIGH'
        WHEN s.z_score <= -2.0 THEN 'BREAKOUT LOW'
        WHEN s.z_score >= 1.5 THEN 'WATCH HIGH'
        WHEN s.z_score <= -1.5 THEN 'WATCH LOW'
        ELSE 'NORMAL'
    END AS status
FROM scored s
LEFT JOIN streaks st ON st.series_id = s.series_id
WHERE s.recency_rank = 1
ORDER BY
    CASE WHEN s.months_stale > 6 THEN 2 WHEN s.z_score IS NULL THEN 1 ELSE 0 END,
    abs(coalesce(s.z_score, 0)) DESC,
    s.country_code,
    s.indicator_code
