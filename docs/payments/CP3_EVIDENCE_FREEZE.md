# CP3 PostgreSQL Evidence Freeze v1.0.0

Frozen runner: `scripts/cp3-postgres-evidence.cjs`. No runner or migration change is permitted between its recorded SHA-256 and the formal reproducibility execution.

Required scenario IDs: `CP3-CONCURRENCY-001` (one database reservation winner, zero provider calls), `CP3-ROLLBACK-001` (invalid result has no partial event), and `CP3-APPEND-ONLY-001` (direct ledger update is rejected).

The formal run must use `NODE_ENV=test` and a newly named `sezapay_brh_test_*` PostgreSQL database. Preserve raw console output and the JSON report. Record SHA-256 hashes for both, report `schemaVersion`, timestamps, commit, runner/migration fingerprints, credential-free database identity, and before/after table-count snapshots. PASS means every scenario is PASS; otherwise CP3 is FAIL.
