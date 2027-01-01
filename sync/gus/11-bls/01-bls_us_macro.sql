-- Pure Trino SQL sync of US BLS Public API v1 whole-economy payrolls, JOLTS, wages, and CPI (keyless).
-- Enforces a 7-day staleness guard per series so scheduled runs stay well inside BLS v1's 25 req/day limit.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH wanted(series_id, domain, indicator_code, indicator_name, sector_code, sector_group, sector_name, unit, is_rate_or_pct, higher_is_better) AS (
        VALUES
            ('CES0000000001', 'labor_market', 'us_payroll_emp', 'US Nonfarm Payroll Employment (BLS)', 'TOTAL', 'total', 'Total Nonfarm', 'thousands', false, true),
            ('CES2000000001', 'labor_market', 'us_payroll_emp', 'US Nonfarm Payroll Employment (BLS)', 'F', 'physical_industrial', 'Construction', 'thousands', false, true),
            ('CES3000000001', 'labor_market', 'us_payroll_emp', 'US Nonfarm Payroll Employment (BLS)', 'C', 'physical_industrial', 'Manufacturing', 'thousands', false, true),
            ('CES6054150001', 'labor_market', 'us_payroll_emp', 'US Nonfarm Payroll Employment (BLS)', 'J62', 'knowledge_ai', 'Computer Systems Design', 'thousands', false, true),
            ('CES6562000001', 'labor_market', 'us_payroll_emp', 'US Nonfarm Payroll Employment (BLS)', 'Q', 'other', 'Health Care & Social Assistance', 'thousands', false, true),
            ('CES7000000001', 'labor_market', 'us_payroll_emp', 'US Nonfarm Payroll Employment (BLS)', 'I', 'trade_hospitality', 'Leisure & Hospitality', 'thousands', false, true),
            ('CES0500000003', 'wages', 'us_avg_hourly_earnings', 'US Average Hourly Earnings - Private (BLS)', 'TOTAL', 'total', 'Total Private', 'USD', false, true),
            ('JTS000000000000000JOL', 'labor_market', 'us_jolts_openings', 'US JOLTS Job Openings (BLS)', 'TOTAL', 'total', 'Total Nonfarm', 'thousands', false, true),
            ('JTS000000000000000HIL', 'labor_market', 'us_jolts_hires', 'US JOLTS Hires (BLS)', 'TOTAL', 'total', 'Total Nonfarm', 'thousands', false, true),
            ('JTS000000000000000QUL', 'labor_market', 'us_jolts_quits', 'US JOLTS Quits (BLS)', 'TOTAL', 'total', 'Total Nonfarm', 'thousands', false, true),
            ('JTS000000000000000LDL', 'labor_market', 'us_jolts_layoffs', 'US JOLTS Layoffs & Discharges (BLS)', 'TOTAL', 'total', 'Total Nonfarm', 'thousands', false, false),
            ('CUSR0000SA0', 'prices', 'us_cpi_index', 'US CPI-U All Items SA (BLS)', 'TOTAL', 'total', 'All Items', 'index', false, false),
            ('CUSR0000SA0L1E', 'prices', 'us_cpi_core_index', 'US Core CPI-U ex Food & Energy SA (BLS)', 'CORE', 'total', 'Core (ex Food & Energy)', 'index', false, false)
    ),
    last_synced AS (
        SELECT dataset_code AS series_id, max(synced_at) AS synced_at
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'bls'
        GROUP BY dataset_code
    ),
    due AS (
        SELECT w.*
        FROM wanted w
        LEFT JOIN last_synced ls ON ls.series_id = w.series_id
        WHERE ls.synced_at IS NULL
           OR ls.synced_at < CAST(current_timestamp - INTERVAL '7' DAY AS timestamp(6))
    )
    SELECT
        'bls' AS source_api,
        d.series_id AS dataset_code,
        'USA' AS country_code,
        'United States' AS country_name,
        d.domain,
        d.indicator_code,
        d.indicator_name,
        d.sector_code,
        d.sector_group,
        d.sector_name,
        'M' AS frequency,
        CAST(date_parse(obs.year || '-' || substr(obs.period, 2, 2) || '-01', '%Y-%m-%d') AS date) AS period_date,
        try_cast(obs.value AS double) AS value,
        d.unit,
        d.is_rate_or_pct,
        d.higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM bls.default.timeseries_data src
    JOIN due d ON d.series_id = src.series_id
    CROSS JOIN UNNEST(src.results.series) AS s(series_id, data)
    CROSS JOIN UNNEST(s.data) AS obs(year, period, period_name, value)
    WHERE src.series_id IN (SELECT series_id FROM due)
      AND regexp_like(obs.period, '^M(0[1-9]|1[0-2])$')
      AND try_cast(obs.value AS double) IS NOT NULL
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
