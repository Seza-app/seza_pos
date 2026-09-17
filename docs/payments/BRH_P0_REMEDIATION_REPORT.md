# SezaPay BRH P0 Remediation Report

**Date:** 8 September 2026  
**Scope:** engineering controls implemented in this repository. Legal, corporate, banking, provider and BRH outcomes are not inferred from code.

## Delivered engineering foundations

| Program item | Evidence | Status |
| --- | --- | --- |
| Durable payment-control schema + rollback | `backend/payment-platform/migrations/004_brh_p0_controls.sql`; `004_brh_p0_controls.rollback.sql` | PARTIAL — schema is ready; production PostgreSQL deployment/restore evidence remains required |
| RBAC / separation of duties | `src/access.js`; adversarial test in `test/payment-platform.test.js` | PARTIAL — policy foundation; trusted identity integration and production role administration remain required |
| Consumer complaints/disputes/disclosures | `src/consumer.js`; durable tables in migration 004; tests | PARTIAL — API/UI and production operations/support evidence remain required |
| Risk / fraud decision foundation | `src/risk.js`; `risk_events` migration table; tests | PARTIAL — approved thresholds, data feeds and analyst operations remain required |
| Reconciliation exceptions / fund separation model | `reconciliation_exceptions` and `fund_balance_snapshots` migration tables | PARTIAL — banking/trust accounts and live feeds are external dependencies |
| Incident response | `BRH_SECURITY_INCIDENT_RESPONSE_PLAN.md` | PARTIAL — exercises and BRH notification requirements remain open |
| Backup/recovery | `BRH_BACKUP_RECOVERY_RUNBOOK.md` | PARTIAL — requires infrastructure and a successful restoration test |

## Test evidence

| Command | Result |
| --- | --- |
| `PAYMENT_PLATFORM_TEST_DATABASE_URL=postgresql:///sezapay_brh_p0_test npm test --prefix backend/payment-platform` | PASS — 15/15; no skipped tests; migration up, schema verification and rollback exercised |
| `npm audit --omit=dev --prefix backend/payment-platform --audit-level=high` | PASS — `package-lock.json` generated without dependency changes; 0 vulnerabilities |
| `flutter test` | PASS — 51 passed |
| `flutter analyze` | PARTIAL — no errors; 19 existing warnings/info |
| Common secret signature scan | PASS — no common private-key, AWS key, GitHub-token or Stripe-key signatures found |
| Disposable DB backup/restore | PASS — `pg_dump` → reset database → `pg_restore`; 2 seconds measured locally; payment/idempotency/audit/complaint/reconciliation/risk counts restored as `1|1|1|1|1|1` |

The local database proof does **not** turn TLS, encryption-at-rest, secret management, authenticated RBAC, consumer APIs, risk-boundary execution, or operational controls into production PASS results. `src/server.js` now selects `PostgresPaymentStore` in production and fails closed without `DATABASE_URL`; the in-memory adapter is the development/test default. This is local runtime evidence only, not production infrastructure evidence.

## Phase 2 final evidence run

| Check | Result |
| --- | --- |
| payment tests | PASS — 14 unit tests passed |
| PostgreSQL integration | PASS — 1 migration integration test passed, no skip, using disposable local PostgreSQL 16 |
| migration / rollback / re-apply | PASS — completed in the same integration run |
| restart persistence | PASS (local runtime) — production-configured service on port 8789 created payment `06659fe1-de95-4b2b-be28-1a68b193e8af` and replayed the same persisted idempotency key from PostgreSQL |
| H10 physical terminal evidence | PASS — TEST_ONLY. Fresh H10 retry recorded visible SUCCESS, SIMULATED_ERROR and exact-key replay results with PostgreSQL records: one transaction/reservation/execution/result, two events and one audit per operation; no external provider, settlement reference or PRONAP involvement. |
| backup / restore | PASS (local evidence only) — 2 seconds; six persisted record categories restored and counted |
| RBAC adversarial | PARTIAL — unit adversarial test passes; no actual authenticated runtime identity path exists |
| consumer protection | PARTIAL — models/migration tested; no authenticated consumer API/UI flow |
| risk engine | PARTIAL — deterministic foundation test passes; payment execution does not invoke it |
| reconciliation | PARTIAL — unit matching test and durable schema exist; service does not persist results/exceptions |
| Flutter tests | PASS — 51 passed |
| Flutter analyze | PARTIAL — no errors; 19 warnings/info |
| dependency audit | PASS — 0 vulnerabilities |
| secret scan | PASS — no common credential signatures detected |

The source of truth therefore remains the conservative readiness conclusion below.

## Phase 3 runtime enforcement increment

- `PostgresPaymentStore` now verifies `SELECT 1` during construction; production startup with a non-existent database was refused locally. No memory fallback occurred.
- `server.js` invokes the risk foundation before payment-intent creation and writes a `RISK_DECISION` audit event after intent creation. This is only a first runtime hook: authenticated identity, recent-activity inputs, durable `risk_events`, consumer APIs, and reconciliation exception persistence are not yet complete and remain `PARTIAL`.
- PostgreSQL integration remained **15/15 passed with no skipped critical test** using `PAYMENT_PLATFORM_TEST_DATABASE_URL=postgresql:///sezapay_brh_p0_test`.

## Residual external regulatory gates

```text
EXTERNAL_REGULATORY_GATES = [
  BRH FSP/legal eligibility and authorization,
  corporate entity, capital, governance and signatory evidence,
  sponsored/direct participation decision,
  safeguarding/trust/settlement-bank arrangements,
  official PRONAP/provider specifications, UAT and certification,
  BRH reporting and incident-notification requirements
]
```

```text
CIRCULAR_121_TECHNICAL_READINESS = FALSE
CIRCULAR_131_CONSUMER_PROTECTION_READINESS = FALSE
SECURITY_READINESS = FALSE
DOCUMENTATION_READINESS = PARTIAL
LEGAL_ENTITY_READINESS = FALSE
BRH_AUTHORIZATION = NOT_YET_CONFIRMED
READY_FOR_BRH_SUBMISSION = FALSE
```
