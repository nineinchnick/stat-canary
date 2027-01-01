-- Delete superseded Iceberg metadata JSON files on commit across all warehouse tables.
-- split: statements
ALTER TABLE lakehouse.canary.observations SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_sdmx SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_dbw_data SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_dbw_measures SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_dbw_positions SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.dbw_sync_targets SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_bdl_wages SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_bdl_unemployment SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_transtat_vehicles SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_transtat_port_cargo SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_transtat_road_vehicles SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_transtat_road_tx SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_transtat_port_ships SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_transtat_port_co2 SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_transtat_vehicle_tx SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_nbp_fx SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_nbp_gold SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_pse_grid SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
ALTER TABLE lakehouse.canary.raw_pse_prices SET PROPERTIES delete_after_commit_enabled = true, max_previous_versions = 1;
