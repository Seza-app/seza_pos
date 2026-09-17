# SezaPay BRH Technical Evidence Index

**Evidence date:** 16 September 2026. “Verified” below is limited to local disposable PostgreSQL evidence; it is not production-infrastructure evidence or BRH approval.

**Source repository:** [Seza-app/seza_pos](https://github.com/Seza-app/seza_pos) — supporting technical evidence for the research/prototype only. Repository availability does not establish BRH authorization, PRONAP activation, certification, security approval, or production readiness.

## Operational gate sequence

Current status: **RUN 03 PASS / INTERNAL PROTOTYPE EVIDENCE COMPLETE / EXTERNAL SUBMISSION READINESS NOT YET DETERMINED**.

1. Failed physical Run 03 evidence is retained unchanged as remediation history in `output/h10-run03-physical-*`; it is not the passing determination.
2. Physical retry **PASSED** on the H10 test build: SUCCESS, SIMULATED_ERROR and exact-key replay all displayed durable operation evidence. SUCCESS transaction `2eec6201-a001-4516-828d-b07f0041ed12`; SIMULATED_ERROR transaction `3d6d9db4-2ca0-4ef8-9cac-5f2602caa54b`. Evidence is in `output/h10-run03-retry-*`.
3. PostgreSQL evidence for both retry operations records one transaction, one reservation, one simulated execution, one result, two immutable execution events and one audit record; `environment=TEST`, `provider=H10_MOCK_TOPUP`, `external_provider_called=false`, settlement reference is NULL, and PRONAP involvement is 0.
4. The controlled addendum and prototype capture register reconcile the five requested internal surfaces. The Admin PIN gate is retained as access-control evidence; deeper protected content remains available only through normal authorized access. Legal, authorization, production-security and other regulatory gates remain open.

A critical H10 failure or missing evidence blocks advancement. Neither local H10 nor the synthetic trace establishes production payment processing, BRH authorization, or production readiness.

| Requirement | Status | Implementation | Test | Runtime evidence | Document/policy | External dependency / remaining action |
| --- | --- | --- | --- | --- | --- | --- |
| Durable payment/audit/idempotency records | PASS — local/test and physical H10 verification | `PostgresPaymentStore`; migrations through `008` | payment-platform 19/19; Flutter 54/54 | Physical H10 retry with durable lifecycle, concurrent idempotency, restart replay, migration reversal and PostgreSQL evidence | `R1_EVIDENCE_FREEZE.md` | Production DB roles/encryption/restore evidence |
| Immutable audit history | PARTIAL | trigger in `001`; P0 audit tables in `004` | migration test verifies schema | Local DB restore retained 1 audit record | `BRH_DATA_SECURITY_AND_RETENTION.md` | Production privileged-access and immutable-retention evidence |
| Consumer complaint/dispute/fee records | PARTIAL | `src/consumer.js`; migration 004 tables | consumer lifecycle unit test | Local backup/restore retained 1 complaint | remediation report | Expose authenticated API/UI and support SLA |
| RBAC / separation of duties | PARTIAL | `src/access.js` | RBAC adversarial unit test passes | No authenticated service runtime exercised | data-security standard | Bind trusted IdP claims; prohibit client-supplied roles |
| Risk / hold foundation | PARTIAL | `src/risk.js`; `risk_events` | deterministic risk test passes | Local restore retained 1 risk event | remediation report | Invoke at payment boundary; approve rules and analyst flow |
| Reconciliation exceptions | PARTIAL | `src/reconciliation.js`; `reconciliation_exceptions` | reconciliation unit test passes | Local restore retained 1 reconciliation record | backup runbook | Persist results/exceptions from service and connect bank/provider feeds |
| Backup restoration | PARTIAL | PostgreSQL `pg_dump`/`pg_restore` exercise | count verification: payments/idempotency/audit/complaints/reconciliation/risk = `1|1|1|1|1|1` | 2 seconds on disposable local DB | `BRH_BACKUP_RECOVERY_RUNBOOK.md` | Production backup protection, approved RPO/RTO, exercise |
| Transport, storage encryption, secrets | PARTIAL | no app-only claim | source/security scan only | No production TLS/at-rest/secret-manager evidence | `BRH_DATA_SECURITY_AND_RETENTION.md` | Infrastructure evidence required |
| Incident response | PARTIAL | plan exists | document review | No exercise | `BRH_SECURITY_INCIDENT_RESPONSE_PLAN.md` | Exercise; BRH requirements/deadlines external |

## Product surfaces

## Prototype capture register

Build/commit: `cae2279`; date: 16 September 2026; environment: TEST/prototype. No production credentials, provider calls, or real funds were used.

| Slot | Capture | Demonstrates | Status |
| --- | --- | --- | --- |
| SezaPay Merchant Dashboard | `output/prototype-sezapay-merchant-dashboard-20260916.png` | Test/prototype merchant dashboard and service surface. | Captured |
| SezaPay Transaction Detail | `output/h10-run03-retry-04-success-result.png` | TEST-only durable transaction ID, idempotency key, final state and execution state. | Captured |
| Sezarea Consumer Interface | `output/prototype-sezarea-consumer-interface-20260916.png` | iPhone simulator TEST/prototype Sezarea consumer home, anonymous/unissued-card state and consumer navigation. | Captured |
| SezaKiosk Interface | `output/prototype-sezakiosk-web-20260916.png` | Browser-rendered SezaKiosk web landing page served from the local TEST/prototype artifact (`http://127.0.0.1:8899/`); no Android kiosk image used. | Captured |
| Admin / Security Evidence | `output/prototype-admin-security-evidence-20260916.png` | SezaOS Admin PIN gate protects the administrative surface. | Access-gated; protected detail pending authorized test access |

| Surface | Scope/evidence | Status | Remaining action |
| --- | --- | --- | --- |
| SezaPay Core | payment lifecycle, idempotency, ledger/audit, reconciliation foundations | PARTIAL | PostgreSQL runtime wiring, RBAC identity, risk invocation |
| SezaPay Merchant/POS | local acceptance and payment UX are separated from settlement in `src/orchestrator.js` | PARTIAL | authenticated APIs, receipts/consumer history and real terminal test |
| Sezarea | consumer product separation is tested in `test/product_separation_test.dart` | PARTIAL | add authenticated consumer complaint/history/disclosure UX only if financial functions activate |
| SezaKiosk | kiosk entry/receipt UI is tested in `test/airport_kiosk_entry_screen_test.dart` | PARTIAL | make financial controls/receipt/support flows available before payment activation |
