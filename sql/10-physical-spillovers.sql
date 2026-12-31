-- Physical-Economy & Second-Order Spillover Reports:
-- 1) building_permits: 4Q rolling Office vs Warehouse vs Housing m2 permits (sts_cobp_q)
-- 2) freight_corridors: Baltic N-S vs German E-W unique trucks + per-road utilization slack with toll-expansion guard
-- 3) port_butterfly: Polish port-level import vs export kt asymmetry (raw_transtat_port_cargo)
-- 4) power_decoupling: 12M rolling SA electricity load vs industrial production, net power imports %, clean share %
-- 5) ua_migration: Ukrainian temporary-protection 12M cohort changes across PL, DE, CZ, EU27
WITH
sdmx AS (
    SELECT * FROM lakehouse.canary.raw_sdmx WHERE value IS NOT NULL
)

-- 1. Concrete vs. Code (4Q rolling building permits m2)
, bp_piv AS (
    SELECT
        country_code,
        country_name,
        period_date,
        max(CASE WHEN sector_code = 'CPA_F410023' THEN value END) AS office_v,
        max(CASE WHEN sector_code = 'CPA_F41002_X_410023' THEN value END) AS shed_v,
        max(CASE WHEN sector_code = 'CPA_F41001' THEN value END) AS home_v
    FROM sdmx
    WHERE dataset_code = 'sts_cobp_q'
    GROUP BY 1, 2, 3
)
, bp_4q AS (
    SELECT
        country_code,
        country_name,
        period_date,
        avg(office_v) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS office_4q,
        avg(shed_v) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS shed_4q,
        avg(home_v) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS home_4q,
        count(*) OVER (PARTITION BY country_code ORDER BY period_date ROWS BETWEEN 3 PRECEDING AND CURRENT ROW) AS n_q
    FROM bp_piv
    WHERE office_v IS NOT NULL AND shed_v IS NOT NULL AND home_v IS NOT NULL
)
, sec_permits AS (
    SELECT
        'building_permits' AS report_section,
        country_code AS entity_code,
        country_name AS entity_name,
        'permits_4q' AS category,
        format('%d-Q%d', year(period_date), quarter(period_date)) AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(office_4q, 1) AS metric_a,
        round(shed_4q, 1) AS metric_b,
        round(home_4q, 1) AS metric_c,
        round(office_4q / nullif(shed_4q, 0), 2) AS metric_d,
        '4Q rolling Office, Warehouse, Housing (2021=100), Desk-to-Shed ratio' AS note
    FROM bp_4q
    WHERE n_q = 4 AND period_date >= DATE '2020-01-01'
)

-- 2. Autobahn-to-Baltic freight re-wiring (corridor unique vehicles + per-road utilization slack)
, road_axes AS (
    SELECT
        period_date,
        sum(CASE WHEN road_code IN ('A1', 'S3', 'S7') THEN CAST(vehicles AS double) ELSE 0e0 END) AS baltic_ns,
        sum(CASE WHEN road_code IN ('A2', 'A4', 'A18', 'A6') THEN CAST(vehicles AS double) ELSE 0e0 END) AS german_ew
    FROM lakehouse.canary.raw_transtat_road_vehicles
    GROUP BY period_date
)
, road_base AS (
    SELECT
        avg(CASE WHEN year(period_date) = 2022 THEN baltic_ns END) AS base_ns,
        avg(CASE WHEN year(period_date) = 2022 THEN german_ew END) AS base_ew
    FROM road_axes
)
, sec_freight_axis AS (
    SELECT
        'freight_axis' AS report_section,
        'POL_CORRIDORS' AS entity_code,
        'Baltic N-S vs German E-W' AS entity_name,
        'axis_index' AS category,
        format_datetime(r.period_date, 'yyyy-MM') AS period_label,
        format_datetime(r.period_date, 'yyyy-MM-dd') AS period_date,
        round(100e0 * r.baltic_ns / nullif(b.base_ns, 0), 1) AS metric_a,
        round(100e0 * r.german_ew / nullif(b.base_ew, 0), 1) AS metric_b,
        round(100e0 * (r.baltic_ns / nullif(b.base_ns, 0) - r.german_ew / nullif(b.base_ew, 0)), 1) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'Baltic N-S (A1+S3+S7) idx, German E-W (A2+A4+A18+A6) idx (2022=100), spread' AS note
    FROM road_axes r
    CROSS JOIN road_base b
    WHERE r.period_date >= DATE '2022-01-01'
)
, road_tpv AS (
    SELECT
        v.road_code,
        v.period_date,
        CAST(v.vehicles AS double) AS veh,
        CAST(t.transactions AS double) / nullif(CAST(v.vehicles AS double), 0) AS tpv
    FROM lakehouse.canary.raw_transtat_road_vehicles v
    JOIN lakehouse.canary.raw_transtat_road_tx t
      ON t.road_code = v.road_code AND t.period_date = v.period_date
)
, road_jumps AS (
    SELECT
        road_code,
        period_date,
        veh,
        tpv,
        abs(ln(tpv / nullif(lag(tpv) OVER (PARTITION BY road_code ORDER BY period_date), 0))) > 0.20 AS is_jump
    FROM road_tpv
)
, road_jump_12m AS (
    SELECT
        road_code,
        period_date,
        veh,
        tpv,
        max(CASE WHEN is_jump THEN 1 ELSE 0 END) OVER (PARTITION BY road_code ORDER BY period_date ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS had_toll_expansion
    FROM road_jumps
)
, road_yoy AS (
    SELECT
        c.road_code,
        c.period_date,
        (c.veh - p.veh) * 100e0 / nullif(p.veh, 0) AS veh_yoy,
        (c.tpv - p.tpv) * 100e0 / nullif(p.tpv, 0) AS tpv_yoy,
        c.had_toll_expansion,
        row_number() OVER (PARTITION BY c.road_code ORDER BY c.period_date DESC) AS rn
    FROM road_jump_12m c
    JOIN road_jump_12m p ON p.road_code = c.road_code AND p.period_date = date_add('month', -12, c.period_date)
)
, sec_road_util AS (
    SELECT
        'freight_roads' AS report_section,
        road_code AS entity_code,
        road_code || CASE
            WHEN road_code IN ('A1', 'S3', 'S7') THEN ' (Baltic N-S)'
            WHEN road_code IN ('A2', 'A4', 'A18', 'A6') THEN ' (German E-W)'
            ELSE ' (Domestic/East)'
        END AS entity_name,
        CASE WHEN had_toll_expansion = 1 THEN 'toll_expanded' ELSE 'clean' END AS category,
        format_datetime(period_date, 'yyyy-MM') AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(veh_yoy, 1) AS metric_a,
        round(tpv_yoy, 1) AS metric_b,
        round(tpv_yoy - veh_yoy, 1) AS metric_c,
        CAST(had_toll_expansion AS double) AS metric_d,
        'Unique vehicles YoY %, Transactions/vehicle YoY %, Utilization slack pp, Toll-expansion flag' AS note
    FROM road_yoy
    WHERE rn = 1
)

-- 3. Polish port-level import vs export butterfly (trailing 12M kt)
, port_latest AS (
    SELECT max(period_date) AS max_d FROM lakehouse.canary.raw_transtat_port_cargo
)
, sec_port_butterfly AS (
    SELECT
        'port_butterfly' AS report_section,
        p.port_name AS entity_code,
        p.port_name AS entity_name,
        'trailing_12m' AS category,
        format_datetime(l.max_d, 'yyyy-MM') AS period_label,
        format_datetime(l.max_d, 'yyyy-MM-dd') AS period_date,
        round(sum(coalesce(p.import_kt, 0e0)) / 1000e0, 1) AS metric_a,
        round(sum(coalesce(p.export_kt, 0e0)) / 1000e0, 1) AS metric_b,
        round(sum(coalesce(p.import_kt, 0e0)) / nullif(sum(coalesce(p.export_kt, 0e0)), 0), 2) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        'Trailing 12M Imports (Mt), Exports (Mt), Import/Export ratio' AS note
    FROM lakehouse.canary.raw_transtat_port_cargo p
    CROSS JOIN port_latest l
    WHERE p.period_date > date_add('month', -12, l.max_d)
    GROUP BY p.port_name, l.max_d
)

-- 4. Kilowatt-to-Factory Decoupling (12M rolling electricity load vs industrial output, 2021=100)
, pwr_piv AS (
    SELECT
        country_code,
        country_name,
        period_date,
        max(CASE WHEN dataset_code = 'nrg_cb_em' AND sector_code = 'AIM' THEN value END) AS aim_gwh,
        max(CASE WHEN dataset_code = 'nrg_cb_em' AND sector_code = 'IMP' THEN value END) AS imp_gwh,
        max(CASE WHEN dataset_code = 'nrg_cb_em' AND sector_code = 'EXP' THEN value END) AS exp_gwh,
        max(CASE WHEN dataset_code = 'nrg_cb_pem' AND sector_code = 'TOTAL' THEN value END) AS gen_tot,
        sum(CASE WHEN dataset_code = 'nrg_cb_pem' AND sector_code IN ('RA100', 'RA300', 'RA400', 'N9000') THEN value ELSE 0e0 END) AS gen_clean,
        max(CASE WHEN dataset_code = 'sts_inpr_m' AND indicator_code = 'ind_prod' THEN value END) AS ind_val
    FROM sdmx
    WHERE dataset_code IN ('nrg_cb_em', 'nrg_cb_pem', 'sts_inpr_m')
      AND country_code IN ('POL', 'DEU', 'CZE', 'FRA', 'SWE', 'EU27')
    GROUP BY 1, 2, 3
)
, pwr_base AS (
    SELECT country_code, avg(aim_gwh) AS aim_2021
    FROM pwr_piv WHERE year(period_date) = 2021 AND aim_gwh IS NOT NULL
    GROUP BY 1
)
, pwr_12m AS (
    SELECT
        p.country_code,
        p.country_name,
        p.period_date,
        avg(100e0 * p.aim_gwh / nullif(b.aim_2021, 0)) OVER (PARTITION BY p.country_code ORDER BY p.period_date ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS load_12m_idx,
        avg(p.ind_val) OVER (PARTITION BY p.country_code ORDER BY p.period_date ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS ind_12m_idx,
        avg((coalesce(p.imp_gwh, 0e0) - coalesce(p.exp_gwh, 0e0)) * 100e0 / nullif(p.aim_gwh, 0)) OVER (PARTITION BY p.country_code ORDER BY p.period_date ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS net_imp_12m_pct,
        avg(p.gen_clean * 100e0 / nullif(p.gen_tot, 0)) OVER (PARTITION BY p.country_code ORDER BY p.period_date ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS clean_12m_pct,
        count(*) OVER (PARTITION BY p.country_code ORDER BY p.period_date ROWS BETWEEN 11 PRECEDING AND CURRENT ROW) AS n_m
    FROM pwr_piv p
    JOIN pwr_base b ON b.country_code = p.country_code
    WHERE p.aim_gwh IS NOT NULL AND p.ind_val IS NOT NULL
)
, sec_power_decoupling AS (
    SELECT
        'power_decoupling' AS report_section,
        country_code AS entity_code,
        country_name AS entity_name,
        'grid_vs_factory' AS category,
        format_datetime(period_date, 'yyyy-MM') AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(ind_12m_idx, 1) AS metric_a,
        round(load_12m_idx, 1) AS metric_b,
        round(net_imp_12m_pct, 1) AS metric_c,
        round(clean_12m_pct, 1) AS metric_d,
        'X=12M Industrial output (2021=100), Y=12M Grid load (2021=100), Net import %, Clean gen %' AS note
    FROM pwr_12m
    WHERE n_m = 12 AND period_date >= DATE '2021-12-01'
      AND month(period_date) IN (3, 6, 9, 12)
)

-- 5. Ukrainian temporary-protection 12M cohort changes across PL, DE, CZ, EU27
, ua_yoy AS (
    SELECT
        c.country_code,
        c.country_name,
        c.sector_code,
        c.sector_name,
        c.period_date,
        c.value AS latest_val,
        c.value - p.value AS delta_12m,
        (c.value - p.value) * 100e0 / nullif(p.value, 0) AS yoy_pct,
        row_number() OVER (PARTITION BY c.country_code, c.sector_code ORDER BY c.period_date DESC) AS rn
    FROM sdmx c
    JOIN sdmx p
      ON p.dataset_code = c.dataset_code AND p.country_code = c.country_code
     AND p.sector_code = c.sector_code AND p.period_date = date_add('month', -12, c.period_date)
    WHERE c.dataset_code = 'migr_asytpsm'
)
, sec_ua_migration AS (
    SELECT
        'ua_migration' AS report_section,
        country_code || ':' || sector_code AS entity_code,
        country_name AS entity_name,
        sector_name AS category,
        format_datetime(period_date, 'yyyy-MM') AS period_label,
        format_datetime(period_date, 'yyyy-MM-dd') AS period_date,
        round(delta_12m / 1000e0, 1) AS metric_a,
        round(latest_val / 1000e0, 1) AS metric_b,
        round(yoy_pct, 1) AS metric_c,
        CAST(NULL AS double) AS metric_d,
        '12M net change (k persons), Latest stock (k), YoY %' AS note
    FROM ua_yoy
    WHERE rn = 1
)

SELECT * FROM sec_permits
UNION ALL SELECT * FROM sec_freight_axis
UNION ALL SELECT * FROM sec_road_util
UNION ALL SELECT * FROM sec_port_butterfly
UNION ALL SELECT * FROM sec_power_decoupling
UNION ALL SELECT * FROM sec_ua_migration
ORDER BY report_section, entity_code, period_date
