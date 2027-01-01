-- Pure Trino SQL sync of ECB policy interest rates (FM: Main Refinancing & Deposit Facility, aggregated monthly).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'ecb' AND dataset_code = 'FM'
    ),
    raw AS (
        SELECT
            data_sets[1].observations AS obs_map,
            structure.dimensions.observation AS dims,
            array_position(transform(structure.dimensions.observation, x -> x.id), 'PROVIDER_FM_ID') AS id_pos,
            array_position(transform(structure.dimensions.observation, x -> x.id), 'TIME_PERIOD') AS time_pos
        FROM ecb.default.data
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND dataflow = 'FM'
          AND series_key = 'B.U2.EUR.4F.KR.MRR_FR+DFR.LEV'
          AND start_period = '2014-01-01'
          AND dimension_at_observation = 'AllDimensions'
          AND format = 'jsondata'
    ),
    unpacked AS (
        SELECT
            element_at(element_at(r.dims, r.id_pos)."values", CAST(element_at(split(o.o_key, ':'), r.id_pos) AS integer) + 1).id AS rate_code,
            element_at(element_at(r.dims, r.time_pos)."values", CAST(element_at(split(o.o_key, ':'), r.time_pos) AS integer) + 1).id AS period_str,
            o.o_val[1] AS value
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.obs_map)) AS o(o_key, o_val)
    ),
    monthly AS (
        SELECT
            rate_code,
            CAST(date_trunc('month', date_parse(period_str, '%Y-%m-%d')) AS date) AS period_date,
            avg(value) AS value
        FROM unpacked
        WHERE value IS NOT NULL
          AND regexp_like(period_str, '^\d{4}-\d{2}-\d{2}$')
        GROUP BY 1, 2
    )
    SELECT
        'ecb' AS source_api,
        'FM' AS dataset_code,
        'EA' AS country_code,
        'Euro Area' AS country_name,
        'finance' AS domain,
        CASE rate_code WHEN 'DFR' THEN 'ecb_deposit_rate' ELSE 'ecb_mrr_rate' END AS indicator_code,
        CASE rate_code WHEN 'DFR' THEN 'ECB Deposit Facility Rate' ELSE 'ECB Main Refinancing Rate' END AS indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Monetary Policy' AS sector_name,
        'M' AS frequency,
        period_date,
        value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        false AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM monthly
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
