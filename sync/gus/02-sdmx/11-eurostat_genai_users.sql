-- Pure Trino SQL sync of Eurostat individuals using generative AI by demographic/education/occupation cohort (isoc_ai_iaiu).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            value AS val_map,
            status AS status_map,
            dimension['ind_type'].category.index AS it_idx,
            dimension['indic_is'].category.index AS ind_idx,
            dimension['geo'].category.index AS geo_idx,
            dimension['time'].category.index AS time_idx,
            cardinality(dimension['indic_is'].category.index) AS n_ind,
            cardinality(dimension['geo'].category.index) AS n_geo,
            cardinality(dimension['time'].category.index) AS n_time
        FROM eurostat.default.data
        WHERE dataset = 'isoc_ai_iaiu'
          AND geo = ARRAY['PL', 'DE', 'FR', 'CZ', 'SE', 'DK', 'NL', 'EU27_2020']
          AND ind_type = ARRAY['IND_TOTAL', 'ISCO_ICT', 'ISCO_ICTX', 'ISCO6_9', 'I5_8', 'I3_4', 'I0_2', 'Y16_24', 'Y25_34', 'M_Y25_34', 'F_Y25_34']
          AND indic_is = ARRAY['I_IUAI', 'I_IUAIWP']
          AND unit = 'PC_IND'
          AND since_time_period = '2025'
    ),
    unpacked AS (
        SELECT
            it.code AS ind_type_code,
            i.code AS ind_code,
            g.code AS geo_code,
            tm.code AS period_str,
            element_at(r.val_map, CAST(((it.idx * r.n_ind + i.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS value,
            element_at(r.status_map, CAST(((it.idx * r.n_ind + i.idx) * r.n_geo + g.idx) * r.n_time + tm.idx AS varchar)) AS obs_status
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.it_idx)) AS it(code, idx)
        CROSS JOIN UNNEST(map_entries(r.ind_idx)) AS i(code, idx)
        CROSS JOIN UNNEST(map_entries(r.geo_idx)) AS g(code, idx)
        CROSS JOIN UNNEST(map_entries(r.time_idx)) AS tm(code, idx)
    )
    SELECT
        'eurostat' AS source_api,
        'isoc_ai_iaiu' AS dataset_code,
        CASE geo_code WHEN 'PL' THEN 'POL' WHEN 'DE' THEN 'DEU' WHEN 'FR' THEN 'FRA' WHEN 'CZ' THEN 'CZE' WHEN 'SE' THEN 'SWE' WHEN 'DK' THEN 'DNK' WHEN 'NL' THEN 'NLD' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_code,
        CASE geo_code WHEN 'PL' THEN 'Poland' WHEN 'DE' THEN 'Germany' WHEN 'FR' THEN 'France' WHEN 'CZ' THEN 'Czechia' WHEN 'SE' THEN 'Sweden' WHEN 'DK' THEN 'Denmark' WHEN 'NL' THEN 'Netherlands' WHEN 'EU27_2020' THEN 'EU27' ELSE geo_code END AS country_name,
        'ai' AS domain,
        CASE ind_code
            WHEN 'I_IUAI' THEN 'genai_users_total'
            WHEN 'I_IUAIWP' THEN 'genai_users_work'
            ELSE lower(ind_code)
        END AS indicator_code,
        CASE ind_code
            WHEN 'I_IUAI' THEN 'Individuals Using Generative AI'
            WHEN 'I_IUAIWP' THEN 'Individuals Using Generative AI at Work'
            ELSE ind_code
        END AS indicator_name,
        CASE WHEN ind_type_code = 'IND_TOTAL' THEN 'TOTAL' ELSE ind_type_code END AS sector_code,
        CASE WHEN ind_type_code = 'IND_TOTAL' THEN 'total' ELSE 'cohort' END AS sector_group,
        CASE ind_type_code
            WHEN 'IND_TOTAL' THEN 'All Individuals (16-74)'
            WHEN 'ISCO_ICT' THEN 'ICT Professionals'
            WHEN 'ISCO_ICTX' THEN 'Non-ICT Professionals'
            WHEN 'ISCO6_9' THEN 'Manual & Plant Workers'
            WHEN 'I5_8' THEN 'High Education'
            WHEN 'I3_4' THEN 'Medium Education'
            WHEN 'I0_2' THEN 'Low Education'
            WHEN 'Y16_24' THEN 'Youth (16-24)'
            WHEN 'Y25_34' THEN 'Young Adults (25-34)'
            WHEN 'M_Y25_34' THEN 'Men (25-34)'
            WHEN 'F_Y25_34' THEN 'Women (25-34)'
            ELSE ind_type_code
        END AS sector_name,
        'A' AS frequency,
        CAST(date_parse(period_str || '-01-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        true AS higher_is_better,
        obs_status,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}$')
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
