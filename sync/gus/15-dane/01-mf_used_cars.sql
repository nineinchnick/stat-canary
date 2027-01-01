-- Pure Trino SQL sync of Poland Ministry of Finance monthly imported used passenger cars (dane.gov.pl dataset 3140).
-- Dynamically resolves the latest resource of dataset 3140 via /1.4/datasets/3140/resources.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'dane' AND dataset_code = 'mf_3140_used_cars'
    ),
    latest_res AS (
        SELECT id AS resource_id
        FROM dane.default.datasets_resources
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND dataset_id = '3140'
          AND sort = '-modified'
          AND per_page = 1
        LIMIT 1
    ),
    parsed AS (
        SELECT
            CAST(try_cast(r.attributes.col1.val AS double) AS integer) AS yr,
            CASE lower(trim(coalesce(r.attributes.col2.repr, r.attributes.col2.val)))
                WHEN 'styczeń' THEN 1
                WHEN 'luty' THEN 2
                WHEN 'marzec' THEN 3
                WHEN 'kwiecień' THEN 4
                WHEN 'maj' THEN 5
                WHEN 'czerwiec' THEN 6
                WHEN 'lipiec' THEN 7
                WHEN 'sierpień' THEN 8
                WHEN 'wrzesień' THEN 9
                WHEN 'październik' THEN 10
                WHEN 'listopad' THEN 11
                WHEN 'grudzień' THEN 12
                ELSE NULL
            END AS mo,
            try_cast(r.attributes.col9.val AS double) AS total_cars,
            try_cast(r.attributes.col10.val AS double) AS total_value_kpln,
            try_cast(r.attributes.col11.val AS double) AS excise_tax_kpln
        FROM dane.default.resources_data r
        WHERE r.resource_id IN (SELECT resource_id FROM latest_res)
          AND r.page = 1
          AND r.per_page = 100
    ),
    dated AS (
        SELECT
            CAST(date_parse(CAST(yr AS varchar) || '-' || lpad(CAST(mo AS varchar), 2, '0') || '-01', '%Y-%m-%d') AS date) AS period_date,
            total_cars,
            total_value_kpln,
            excise_tax_kpln
        FROM parsed
        WHERE yr BETWEEN 2015 AND 2040
          AND mo BETWEEN 1 AND 12
    )
    SELECT
        'dane' AS source_api,
        'mf_3140_used_cars' AS dataset_code,
        'POL' AS country_code,
        'Poland' AS country_name,
        'trade' AS domain,
        m.indicator_code,
        m.indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Consumer Durables (Auto Imports)' AS sector_name,
        'M' AS frequency,
        d.period_date,
        m.val AS value,
        m.unit,
        false AS is_rate_or_pct,
        true AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM dated d
    CROSS JOIN UNNEST(ARRAY[
        ROW('pl_used_car_imports', 'Used Passenger Cars Imported to Poland (MF / dane.gov.pl)', d.total_cars, 'count'),
        ROW('pl_used_car_import_value', 'Imported Used Passenger Cars Value (k PLN, MF / dane.gov.pl)', d.total_value_kpln, 'k_PLN')
    ]) AS m(indicator_code, indicator_name, val, unit)
    WHERE m.val IS NOT NULL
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
