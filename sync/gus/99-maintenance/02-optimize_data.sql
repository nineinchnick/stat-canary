-- Compact small Parquet data files into one file per table before S3 sync.
-- split: statements
ALTER TABLE lakehouse.canary.observations EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_sdmx EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_dbw_data EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_dbw_measures EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_dbw_positions EXECUTE optimize;
ALTER TABLE lakehouse.canary.dbw_sync_targets EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_bdl_wages EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_bdl_unemployment EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_transtat_vehicles EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_transtat_port_cargo EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_transtat_road_vehicles EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_transtat_road_tx EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_transtat_port_ships EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_transtat_port_co2 EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_transtat_vehicle_tx EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_nbp_fx EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_nbp_gold EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_pse_grid EXECUTE optimize;
ALTER TABLE lakehouse.canary.raw_pse_prices EXECUTE optimize;
