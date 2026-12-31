-- Pure Trino SQL sync of Eurostat quarterly LFS employment by 2-digit NACE division, age, and sex (lfsq_egan22d).
-- Keeps Y15-64 + T as J62/J63 for continuity while adding under-40, 40-64, and sex breakdowns for cohort analysis.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['age'].category.index AS age_idx,
            dimension['sex'].category.index AS sex_idx,
            dimension['nace_r2'].category.index AS nace_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['sex'].category.index) AS n_sex,
            cardinality(dimension['nace_r2'].category.index) AS n_nace,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'lfsq_egan22d'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'EU27_2020']
          AND nace_r2 = ARRAY['J62', 'J63']
          AND age = ARRAY['Y15-64', 'Y15-39', 'Y40-64']
          AND sex = ARRAY['T', 'M', 'F']
          AND unit = 'THS_PER'
          AND since_time_period = '2021-Q1'
    ),
    unpacked AS (
        SELECT
            a.code AS age_code,
            sx.code AS sex_code,
            n.code AS nace_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST((((a.idx * r.n_sex + sx.idx) * r.n_nace + n.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST((((a.idx * r.n_sex + sx.idx) * r.n_nace + n.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.age_idx)) AS a(code, idx)
        CROSS JOIN UNNEST(map_entries(r.sex_idx)) AS sx(code, idx)
        CROSS JOIN UNNEST(map_entries(r.nace_idx)) AS n(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'lfsq_egan22d' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'labor_market' AS domain,
        CASE
            WHEN age_code = 'Y15-64' AND sex_code = 'T' THEN 'lfs_emp_nace2d'
            ELSE 'lfs_emp_nace2d_cohort'
        END AS indicator_code,
        CASE
            WHEN age_code = 'Y15-64' AND sex_code = 'T' THEN 'LFS Total Employment (incl. B2B/Self-Employed)'
            ELSE 'LFS Employment by Division, Age & Sex'
        END AS indicator_name,
        CASE
            WHEN age_code = 'Y15-64' AND sex_code = 'T' THEN nace_code
            ELSE nace_code || '|' || age_code || '|' || sex_code
        END AS sector_code,
        'knowledge_ai' AS sector_group,
        CASE
            WHEN age_code = 'Y15-64' AND sex_code = 'T' AND nace_code = 'J62' THEN 'Computer Programming & Consultancy (J62)'
            WHEN age_code = 'Y15-64' AND sex_code = 'T' AND nace_code = 'J63' THEN 'Information Service Activities (J63)'
            ELSE nace_code || ' (' || age_code || ', ' || sex_code || ')'
        END AS sector_name,
        'Q' AS frequency,
        CAST(date_parse(substr(period_str, 1, 4) || '-' || lpad(CAST((CAST(substr(period_str, 7, 1) AS integer) - 1) * 3 + 1 AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'thousands' AS unit,
        false AS is_rate_or_pct,
        true AS higher_is_better,
        obs_status,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}-Q[1-4]$')
      AND (
          (age_code = 'Y15-64' AND sex_code IN ('T', 'M', 'F'))
          OR (sex_code = 'T' AND age_code IN ('Y15-39', 'Y40-64'))
      )
) s
ON t.source_api = s.source_api
   AND t.dataset_code = s.dataset_code
   AND t.country_code = s.country_code
   AND t.indicator_code = s.indicator_code
   AND t.sector_code = s.sector_code
   AND t.frequency = s.frequency
   AND t.period_date = s.period_date
WHEN MATCHED AND (t.value IS DISTINCT FROM s.value OR t.obs_status IS DISTINCT FROM s.obs_status) THEN UPDATE SET
    value = s.value,
    obs_status = s.obs_status,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    source_api, dataset_code, country_code, country_name, domain, indicator_code, indicator_name,
    sector_code, sector_group, sector_name, frequency, period_date, value, unit, is_rate_or_pct, higher_is_better, obs_status, synced_at
) VALUES (
    s.source_api, s.dataset_code, s.country_code, s.country_name, s.domain, s.indicator_code, s.indicator_name,
    s.sector_code, s.sector_group, s.sector_name, s.frequency, s.period_date, s.value, s.unit, s.is_rate_or_pct, s.higher_is_better, s.obs_status, s.synced_at
);
