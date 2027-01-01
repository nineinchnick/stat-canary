-- Pure Trino SQL sync of OECD Business Confidence (BCICP) and Consumer Confidence (CCICP) via SDMX-JSON.
MERGE INTO lakehouse.canary.raw_sdmx t
USING (
    WITH raw AS (
        SELECT
            data.dataSets[1].observations AS obs_map,
            data.structure.dimensions.observation AS dims,
            array_position(transform(data.structure.dimensions.observation, x -> x.id), 'REF_AREA') AS area_pos,
            array_position(transform(data.structure.dimensions.observation, x -> x.id), 'MEASURE') AS meas_pos,
            array_position(transform(data.structure.dimensions.observation, x -> x.id), 'TIME_PERIOD') AS time_pos
        FROM oecd.default.data
        WHERE dataflow = 'OECD.SDD.STES,DSD_STES@DF_CLI,4.1'
          AND series_key = 'POL+USA+DEU+GBR+JPN+OECD.M.BCICP+CCICP...AA...H'
          AND start_period = '2014-01'
          AND dimension_at_observation = 'AllDimensions'
          AND format = 'jsondata'
    ),
    unpacked AS (
        SELECT
            element_at(element_at(r.dims, r.area_pos)."values", CAST(element_at(split(o.o_key, ':'), r.area_pos) AS integer) + 1).id AS country_code,
            element_at(element_at(r.dims, r.area_pos)."values", CAST(element_at(split(o.o_key, ':'), r.area_pos) AS integer) + 1).name AS country_name,
            element_at(element_at(r.dims, r.meas_pos)."values", CAST(element_at(split(o.o_key, ':'), r.meas_pos) AS integer) + 1).id AS meas_code,
            element_at(element_at(r.dims, r.time_pos)."values", CAST(element_at(split(o.o_key, ':'), r.time_pos) AS integer) + 1).id AS period_str,
            o.o_val[1] AS value
        FROM raw r
        CROSS JOIN UNNEST(map_entries(r.obs_map)) AS o(o_key, o_val)
    )
    SELECT
        'oecd' AS source_api,
        'DSD_STES@DF_CLI' AS dataset_code,
        country_code,
        CASE country_code WHEN 'OECD' THEN 'OECD' ELSE country_name END AS country_name,
        'macro' AS domain,
        CASE meas_code WHEN 'BCICP' THEN 'oecd_bci' ELSE 'oecd_cci' END AS indicator_code,
        CASE meas_code WHEN 'BCICP' THEN 'OECD Business Confidence Index (BCI)' ELSE 'OECD Consumer Confidence Index (CCI)' END AS indicator_name,
        'TOTAL' AS sector_code,
        'total' AS sector_group,
        'Total Economy' AS sector_name,
        'M' AS frequency,
        CAST(date_parse(period_str || '-01', '%Y-%m-%d') AS date) AS period_date,
        value,
        'index_100' AS unit,
        true AS is_rate_or_pct,
        true AS higher_is_better,
        CAST(current_timestamp AS timestamp(6)) AS synced_at
    FROM unpacked
    WHERE value IS NOT NULL
      AND regexp_like(period_str, '^\d{4}-\d{2}$')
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
