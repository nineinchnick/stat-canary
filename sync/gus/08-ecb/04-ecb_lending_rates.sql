-- Pure Trino SQL sync of ECB MFI bank lending rates (MIR: new NFC corporate loans in Poland & Euro Area).
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH freshness AS (
        SELECT coalesce(max(synced_at), TIMESTAMP '2000-01-01 00:00:00') AS last_sync
        FROM lakehouse.canary.raw_sdmx
        WHERE source_api = 'ecb' AND dataset_code = 'MIR'
    ),
    raw AS (
        SELECT
            data_sets[1].observations AS obs_map,
            structure.dimensions.observation AS dims,
            array_position(transform(structure.dimensions.observation, x -> x.id), 'REF_AREA') AS area_pos,
            array_position(transform(structure.dimensions.observation, x -> x.id), 'BS_ITEM') AS item_pos,
            array_position(transform(structure.dimensions.observation, x -> x.id), 'TIME_PERIOD') AS time_pos
        FROM ecb.default.data
        CROSS JOIN freshness f
        WHERE f.last_sync < CAST(current_timestamp - INTERVAL '1' DAY AS timestamp(6))
          AND dataflow = 'MIR'
          AND series_key = 'M.PL+U2.B.A2A+A2C.A.R.A.2240+2250.PLN+EUR.N'
          AND start_period = '2014-01'
          AND dimension_at_observation = 'AllDimensions'
          AND format = 'jsondata'
    ),
    unpacked AS (
        SELECT
            element_at(element_at(r.dims, r.area_pos)."values", CAST(element_at(split(o.o_key, ':'), r.area_pos) AS integer) + 1).id AS area_code,
            element_at(element_at(r.dims, r.item_pos)."values", CAST(element_at(split(o.o_key, ':'), r.item_pos) AS integer) + 1).id AS item_code,
            element_at(element_at(r.dims, r.time_pos)."values", CAST(element_at(split(o.o_key, ':'), r.time_pos) AS integer) + 1).id AS period_str,
            o.o_val[1] AS value
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.obs_map)) AS o(o_key, o_val)
    ),
    deduped AS (
        SELECT area_code, item_code, period_str, avg(value) AS value
        FROM unpacked
        WHERE value IS NOT NULL
          AND regexp_like(period_str, '^\d{4}-\d{2}$')
        GROUP BY 1, 2, 3
    )
    SELECT
        'ecb' AS source_api,
        'MIR' AS dataset_code,
        CASE area_code WHEN 'PL' THEN 'POL' WHEN 'U2' THEN 'EA' ELSE area_code END AS country_code,
        CASE area_code WHEN 'PL' THEN 'Poland' WHEN 'U2' THEN 'Euro Area' ELSE area_code END AS country_name,
        'finance' AS domain,
        'bank_lending_rate' AS indicator_code,
        'Bank Lending Interest Rate - New Business (ECB MIR)' AS indicator_name,
        CASE item_code WHEN 'A2A' THEN 'NFC' ELSE 'MORTGAGE' END AS sector_code,
        'total' AS sector_group,
        CASE item_code WHEN 'A2A' THEN 'Corporate Loans (NFC)' ELSE 'House Purchase Loans' END AS sector_name,
        'M' AS frequency,
        CAST(date_parse(period_str || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'pct' AS unit,
        true AS is_rate_or_pct,
        false AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM deduped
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
