# SezaPay Backup and Recovery Runbook

**Status:** required production operating procedure. No production backup/restore evidence was available during this repository audit.

## Required design

- Encrypt database backups and keep keys in approved infrastructure-managed secret/key systems.
- Perform automated backups and point-in-time recovery according to an approved retention schedule.
- Store copies separately from the primary failure domain; restrict restoration rights and audit administrative access.
- Define RPO and RTO through approved business-impact analysis. They remain **TBD / owner: Operations + Risk** until approved; no target is claimed here.

## Restoration test procedure

1. Select an isolated restoration environment and a timestamped backup.
2. Restore database schema and data; validate migration version, access control and encryption configuration.
3. Verify immutable payment/audit/consumer-case records, idempotency keys, callback dedupe, risk events and reconciliation exceptions.
4. Reconcile restored payment lifecycle state against independent provider and bank/settlement records; create exceptions for all differences.
5. Execute a controlled payment-state recovery test without activating a live rail.
6. Record backup ID, restore time, RPO measured, RTO measured, test owner, discrepancies and approver.

## Evidence gate

A configured backup is insufficient. Mark backup/recovery readiness `PASS` only after a successful, dated restoration and reconciliation report exists. Banking/trust/safeguarding recovery requirements remain **EXTERNAL_DEPENDENCY** until arrangements are contracted and confirmed.
