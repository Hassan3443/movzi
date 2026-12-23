# Recovering a demo database

Stop writes. Preserve the original database, its WAL and SHM sidecars and the matching uploads together. Never run a destructive seed to repair a partial database. From backend, use a known good SQLite backup and a new private path.

    npm run demo:copy -- "E:/backup/demo.db" "E:/recovery/demo-new.db"

The command checks the SQLite file, foreign keys and core demo data before and after copying. It does not reconstruct missing data. Restore matching uploads to a separate private folder. Set MOVZI_DB and MOVZI_UPLOADS to these new paths in a demo-only environment, start with --if-empty and verify jobs, evidence and balances before switching traffic. Keep the original paths for rollback. With no verified backup, create a separate blank demo at a new path. Keep the damaged files for investigation.
