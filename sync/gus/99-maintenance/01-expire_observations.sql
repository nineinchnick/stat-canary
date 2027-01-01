ALTER TABLE lakehouse.canary.observations EXECUTE expire_snapshots(retention_threshold => '7d');
