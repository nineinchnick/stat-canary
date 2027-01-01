-- Remove historical orphan metadata/data files older than 1 day left by earlier un-compacted runs.
-- split: statements
ALTER TABLE lakehouse.canary.observations EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_sdmx EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_dbw_data EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_dbw_measures EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_dbw_positions EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.dbw_sync_targets EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_bdl_wages EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_bdl_unemployment EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_transtat_vehicles EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_transtat_port_cargo EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_transtat_road_vehicles EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_transtat_road_tx EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_transtat_port_ships EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_transtat_port_co2 EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_transtat_vehicle_tx EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_nbp_fx EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_nbp_gold EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_pse_grid EXECUTE remove_orphan_files(retention_threshold => '1d');
ALTER TABLE lakehouse.canary.raw_pse_prices EXECUTE remove_orphan_files(retention_threshold => '1d');
