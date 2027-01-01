-- Pure Trino SQL sync of World Bank Data360 WDI whole-economy structural indicators across 10 major economies.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'worldbank'
    ),
    indicators(wb_id, domain, indicator_code, indicator_name, unit, is_rate_or_pct, higher_is_better) AS (
        VALUES
            ('WB_WDI_NY_GDP_MKTP_KD_ZG', 'macro', 'wb_gdp_growth', 'Real GDP Growth (World Bank WDI)', 'pct', true, true),
            ('WB_WDI_NY_GDP_PCAP_PP_KD', 'macro', 'wb_gdp_per_capita_ppp', 'GDP per Capita PPP Constant 2021 USD (World Bank)', 'USD', false, true),
            ('WB_WDI_NE_GDI_TOTL_ZS', 'macro', 'wb_gross_cap_form_gdp', 'Gross Capital Formation % GDP (World Bank)', 'pct', true, true),
            ('WB_WDI_NV_IND_MANF_ZS', 'industry', 'wb_manufacturing_gdp', 'Manufacturing Value Added % GDP (World Bank)', 'pct', true, true),
            ('WB_WDI_NE_EXP_GNFS_ZS', 'trade', 'wb_exports_gdp', 'Exports of Goods & Services % GDP (World Bank)', 'pct', true, true),
            ('WB_WDI_BX_GSR_CCIS_ZS', 'trade', 'wb_ict_service_exports_pct', 'ICT Service Exports % Service Exports (World Bank)', 'pct', true, true),
            ('WB_WDI_GB_XPD_RSDV_GD_ZS', 'macro', 'wb_rd_expenditure_gdp', 'R&D Expenditure % GDP (World Bank)', 'pct', true, true),
            ('WB_WDI_SL_TLF_ACTI_ZS', 'labor_market', 'wb_labor_participation', 'Labor Force Participation Rate 15-64 (World Bank)', 'pct', true, true)
    ),
    countries(iso3, country_name) AS (
        VALUES
            ('POL', 'Poland'), ('DEU', 'Germany'), ('FRA', 'France'), ('CZE', 'Czechia'), ('SWE', 'Sweden'),
            ('GBR', 'United Kingdom'), ('USA', 'United States'), ('CAN', 'Canada'), ('JPN', 'Japan'), ('CHN', 'China')
    ),
    raw AS (
        SELECT
            i.wb_id,
            i.domain,
            i.indicator_code,
            i.indicator_name,
            i.unit,
            i.is_rate_or_pct,
            i.higher_is_better,
            c.iso3 AS country_code,
            c.country_name,
            src.t_i_m_e__p_e_r_i_o_d AS period_str,
            try_cast(src.o_b_s__v_a_l_u_e AS double) AS value
        FROM indicators i
        CROSS JOIN countries c
        CROSS JOIN freshness f
        JOIN worldbank.default.data src
          ON src.d_a_t_a_b_a_s_e__i_d = 'WB_WDI'
         AND src.i_n_d_i_c_a_t_o_r = i.wb_id
         AND src.r_e_f__a_r_e_a = c.iso3
         AND src.time_period_from = '2010'
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '7' DAY AS timestamp(6))
    )
    SELECT
        'worldbank' AS source_api,
        wb_id AS dataset_code,
        country_code,
        country_name,
        domain,
        indicator_code,
        indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Total Economy' AS sector_name,
        'A' AS frequency,
        CAST(date_parse(period_str || '-01-01', '%Y-%m-%d') AS date) AS period_date,
        avg(value) AS value,
        unit,
        is_rate_or_pct,
        higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM raw
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}$')
    GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 15, 16, 17
) s
ON t.source_api = s.source_api
   AND t.dataset_code = s.dataset_code
   AND t.country_code = s.country_code
   AND t.indicator_code = s.indicator_code
   AND t.sector_code = s.sector_code
   AND t.frequency = s.frequency
   AND t.period_date = s.period_date
WHEN MATCHED AND t.value IS DISTINCT FROM s.value THEN UPDATE SET
    value = s.value,
    synced_at = s.synced_at
WHEN NOT MATCHED THEN INSERT (
    source_api, dataset_code, country_code, country_name, domain, indicator_code, indicator_name,
    sector_code, sector_group, sector_name, frequency, period_date, value, unit, is_rate_or_pct, higher_is_better, synced_at
) VALUES (
    s.source_api, s.dataset_code, s.country_code, s.country_name, s.domain, s.indicator_code, s.indicator_name,
    s.sector_code, s.sector_group, s.sector_name, s.frequency, s.period_date, s.value, s.unit, s.is_rate_or_pct, s.higher_is_better, s.synced_at
);
