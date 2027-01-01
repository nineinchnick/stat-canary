-- Collapse per-commit add/delete Avro manifests so expire_snapshots can delete compacted Parquet files.
-- split: statements
ALTER TABLE lakehouse.canary.observations EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_sdmx EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_dbw_data EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_dbw_measures EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_dbw_positions EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.dbw_sync_targets EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_bdl_wages EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_bdl_unemployment EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_transtat_vehicles EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_transtat_port_cargo EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_transtat_road_vehicles EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_transtat_road_tx EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_transtat_port_ships EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_transtat_port_co2 EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_transtat_vehicle_tx EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_nbp_fx EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_nbp_gold EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_pse_grid EXECUTE optimize_manifests;
ALTER TABLE lakehouse.canary.raw_pse_prices EXECUTE optimize_manifests;
