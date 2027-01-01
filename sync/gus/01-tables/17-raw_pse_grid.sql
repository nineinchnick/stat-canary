CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_pse_grid (
    business_date date,
    demand_mw     double,
    thermal_mw    double,
    pv_mw         double,
    wind_mw       double,
    net_import_mw double,
    synced_at     timestamp(6)
);
