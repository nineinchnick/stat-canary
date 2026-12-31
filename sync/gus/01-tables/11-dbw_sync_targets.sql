CREATE TABLE IF NOT EXISTS lakehouse.canary.dbw_sync_targets (
    id_zmienna       integer,
    id_przekroj      integer,
    id_rok           integer,
    id_okres         integer,
    priority         integer,
    last_attempt_at  timestamp(6)
);
