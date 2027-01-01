-- Expire superseded snapshots immediately after serialized sync + compaction (no concurrent readers).
-- split: statements
ALTER TABLE lakehouse.canary.observations EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_sdmx EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_dbw_data EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_dbw_measures EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_dbw_positions EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.dbw_sync_targets EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_bdl_wages EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_bdl_unemployment EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_transtat_vehicles EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_transtat_port_cargo EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_transtat_road_vehicles EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_transtat_road_tx EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_transtat_port_ships EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_transtat_port_co2 EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_transtat_vehicle_tx EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_nbp_fx EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_nbp_gold EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_pse_grid EXECUTE expire_snapshots(retention_threshold => '0s');
ALTER TABLE lakehouse.canary.raw_pse_prices EXECUTE expire_snapshots(retention_threshold => '0s');
