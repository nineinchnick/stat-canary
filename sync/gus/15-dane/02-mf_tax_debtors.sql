-- Pure Trino SQL sync of Poland Ministry of Finance semi-annual tax debtors & overdue liabilities (dane.gov.pl dataset 1072).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'dane' AND dataset_code = 'mf_1072_tax_debtors'
    ),
    latest_res AS (
        SELECT id AS resource_id
        FROM dane.default.datasets_resources
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND dataset_id = '1072'
          AND sort = '-modified'
          AND per_page = 1
        LIMIT 1
    ),
    parsed AS (
        SELECT
            trim(coalesce(r.attributes.col1.repr, r.attributes.col1.val)) AS period_txt,
            try_cast(r.attributes.col2.val AS double) AS debtor_count,
            try_cast(r.attributes.col3.val AS double) AS overdue_kpln,
            try_cast(r.attributes.col4.val AS double) AS interest_kpln
        FROM dane.default.resources_data r
        WHERE r.resource_id IN (SELECT resource_id FROM latest_res)
          AND r.page = 1
          AND r.per_page = 100
    ),
    dated AS (
        SELECT
            CASE
                WHEN regexp_like(period_txt, '^I półrocze \d{4}')
                THEN CAST(date_parse(regexp_extract(period_txt, '(\d{4})', 1) || '-06-01', '%Y-%m-%d') AS date)
                WHEN regexp_like(period_txt, '^\d{4}\s*r\.?$')
                THEN CAST(date_parse(regexp_extract(period_txt, '(\d{4})', 1) || '-12-01', '%Y-%m-%d') AS date)
                ELSE NULL
            END AS period_date,
            debtor_count,
            overdue_kpln
        FROM parsed
    )
    SELECT
        'dane' AS source_api,
        'mf_1072_tax_debtors' AS dataset_code,
        'POL' AS country_code,
        'Poland' AS country_name,
        'finance' AS domain,
        m.indicator_code,
        m.indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Tax Administration (MF)' AS sector_name,
        'S' AS frequency,
        d.period_date,
        m.val AS value,
        m.unit,
        false AS is_rate_or_pct,
        false AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM dated d
    CROSS JOIN UNNEST(ARRAY[
        ROW('pl_tax_debtors', 'Polish Tax Debtors Count (MF / dane.gov.pl)', d.debtor_count, 'count'),
        ROW('pl_tax_arrears_kpln', 'Polish Overdue Tax Liabilities (k PLN, MF / dane.gov.pl)', d.overdue_kpln, 'k_PLN')
    ]) AS m(indicator_code, indicator_name, val, unit)
    WHERE d.period_date IS NOT NULL
      AND m.val IS NOT NULL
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
