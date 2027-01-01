-- Cross-indicator early-trend & structural-break scanner (Poland + Major Economies).
-- Uses exact calendar-date joins, avoids second-differencing YoY indicators (CPI/GDP),
-- scores against a robust median/MAD baseline (trimmed to 2015-2019 + 2024 when available),
-- and requires same-direction persistence for streaks.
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
      AND sector_group <> 'cohort'
      AND indicator_code NOT IN ('lfs_emp_nace2d_cohort', 'lfs_occ_age', 'bop_ict_services', 'electricity_gen_mix', 'hotel_nights')
)
, global_max AS (
    SELECT max(period_date) AS max_period_date FROM country_obs
)
, series_yoy AS (
    SELECT
        c.*,
        CASE
            WHEN c.indicator_code IN ('cpi_yoy', 'gdp_yoy', 'hicp_yoy', 'negotiated_wages_yoy') THEN c.value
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
, trimmed_med AS (
    SELECT
        series_id,
        approx_percentile(yoy, 0.5) AS med,
        count(yoy) AS n
    FROM with_rolling
    WHERE yoy IS NOT NULL
      AND (
          period_date BETWEEN DATE '2015-01-01' AND DATE '2019-12-31'
          OR period_date BETWEEN DATE '2024-01-01' AND DATE '2024-12-31'
      )
    GROUP BY series_id
    HAVING count(yoy) >= 12
)
, trimmed_baseline AS (
    SELECT
        r.series_id,
        m.med AS baseline_mean,
        greatest(
            1.4826 * approx_percentile(abs(r.yoy - m.med), 0.5),
            CASE WHEN arbitrary(r.is_rate_or_pct) THEN 0.15 ELSE 0.5 END
        ) AS baseline_sd,
        m.n AS baseline_n,
        'trimmed_2015_2019_2024' AS baseline_method
    FROM with_rolling r
    JOIN trimmed_med m ON m.series_id = r.series_id
    WHERE r.yoy IS NOT NULL
      AND (
          r.period_date BETWEEN DATE '2015-01-01' AND DATE '2019-12-31'
          OR r.period_date BETWEEN DATE '2024-01-01' AND DATE '2024-12-31'
      )
    GROUP BY r.series_id, m.med, m.n
)
, full_med AS (
    SELECT
        series_id,
        approx_percentile(yoy, 0.5) AS med,
        count(yoy) AS n
    FROM with_rolling
    WHERE yoy IS NOT NULL
      AND period_date BETWEEN DATE '2015-01-01' AND DATE '2024-12-31'
    GROUP BY series_id
    HAVING count(yoy) >= 12
)
, full_baseline AS (
    SELECT
        r.series_id,
        m.med AS baseline_mean,
        greatest(
            1.4826 * approx_percentile(abs(r.yoy - m.med), 0.5),
            CASE WHEN arbitrary(r.is_rate_or_pct) THEN 0.15 ELSE 0.5 END
        ) AS baseline_sd,
        m.n AS baseline_n,
        'full_2015_2024' AS baseline_method
    FROM with_rolling r
    JOIN full_med m ON m.series_id = r.series_id
    WHERE r.yoy IS NOT NULL
      AND r.period_date BETWEEN DATE '2015-01-01' AND DATE '2024-12-31'
    GROUP BY r.series_id, m.med, m.n
)
, baseline AS (
    SELECT
        f.series_id,
        coalesce(t.baseline_mean, f.baseline_mean) AS baseline_mean,
        coalesce(t.baseline_sd, f.baseline_sd) AS baseline_sd,
        coalesce(t.baseline_n, f.baseline_n) AS baseline_n,
        coalesce(t.baseline_method, f.baseline_method) AS baseline_method
    FROM full_baseline f
    LEFT JOIN trimmed_baseline t ON t.series_id = f.series_id
)
, scored AS (
    SELECT
        r.*,
        b.baseline_mean,
        b.baseline_sd,
        b.baseline_method,
        (r.yoy - b.baseline_mean) / b.baseline_sd AS z_score,
        date_diff('month', r.period_date, gm.max_period_date) AS months_stale,
        row_number() OVER (PARTITION BY r.series_id ORDER BY r.period_date DESC) AS recency_rank
    FROM with_rolling r
    CROSS JOIN global_max gm
    LEFT JOIN baseline b ON b.series_id = r.series_id
    WHERE r.yoy IS NOT NULL
)
, latest_sign AS (
    SELECT series_id, sign(z_score) AS cur_sign
    FROM scored
    WHERE recency_rank = 1
)
, streaks AS (
    SELECT
        s.series_id,
        count(*) FILTER (
            WHERE s.recency_rank <= 3
              AND abs(s.z_score) >= 1.5
              AND sign(s.z_score) = ls.cur_sign
        ) AS streak_months
    FROM scored s
    JOIN latest_sign ls ON ls.series_id = s.series_id
    GROUP BY s.series_id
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
    s.baseline_method,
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
