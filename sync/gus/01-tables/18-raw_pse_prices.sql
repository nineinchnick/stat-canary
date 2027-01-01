CREATE TABLE IF NOT EXISTS lakehouse.canary.raw_pse_prices (
    business_date date,
    avg_rce_pln   double,
    min_rce_pln   double,
    max_rce_pln   double,
    synced_at     timestamp(6)
);
