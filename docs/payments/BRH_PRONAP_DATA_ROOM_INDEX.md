# BRH/PRONAP data-room index

**Purpose:** controlled index for evidence that may be requested during eligibility, technical, UAT, certification, and production onboarding.  
**Security rule:** do not place API secrets, passwords, private keys, certificates, raw payment credentials, production tokens, or unredacted sensitive customer data in this data room.

**External release gate:** this index is not a document-delivery authorization. Each evidence item must have a named owner, classification, approval, recipient, and approved transfer method before it is shared. Start with the [BRH/PRONAP submission pack](BRH_PRONAP_SUBMISSION_PACK.md).

| Area | Evidence to assemble | Status / owner |
| --- | --- | --- |
| SezaPay architecture | Payment-core, payment-router, rail-boundary, channel/product, and deployment diagrams; [PRONAP readiness](pronap.md). | To assign |
| Company / legal | Legal entity documents, ownership/authority evidence, business description, authorized signatories, and sponsor relationship documents if applicable. | To assign |
| FSP / regulatory | BRH correspondence, FSP eligibility/authorization materials, legal analysis, compliance mapping, and all regulatory approvals received. | To assign |
| Security architecture | Threat model, data flows, secrets-management design, access control, encryption, logging/redaction, network controls, vulnerability management, and penetration-test evidence. | To assign |
| Payment flows | Payment initiation, authorization, capture, reversal, refund, timeout, duplicate, webhook, exception, and failure-recovery flow diagrams. | To assign |
| Transaction-state model | Canonical states, official rail-status mapping (only after received), finality rules, and transition/audit evidence. | To assign |
| Database / payment schema | Transaction, ledger, audit, idempotency, external-reference, settlement, and reconciliation schemas; migration history. | To assign |
| API documentation | Authenticated Seza API contract, idempotency behavior, webhook handling, error model, versioning, and access-control model. | To assign |
| POS / kiosk documentation | Terminal/device registration, SezaOS readiness, POS/kiosk architecture, secure update process, receipt behavior, offline behavior, and device inventory controls. | To assign |
| Merchant onboarding | Merchant application, KYB, risk assessment, approval, merchant ID issuance, terminal assignment, training, and support process. | To assign |
| KYC/KYB process | Customer/merchant identification requirements, data minimization, screening, review, retention, and escalation procedures as applicable. | To assign |
| AML/CFT controls | Risk assessment, monitoring rules/governance, alerts, investigation, escalation, reporting, and staff training. | To assign |
| Fraud / risk controls | Limits, velocity controls, device risk, transaction monitoring, case management, reversal/refund/dispute controls, and audit evidence. | To assign |
| Reconciliation design | Seza ↔ rail ↔ settlement ↔ merchant-ledger model, matching fields, exception queues, manual review, controls, and reporting. | To assign |
| Disaster recovery | Business-continuity plan, disaster-recovery plan, backup/restore evidence, resilience architecture, RTO/RPO targets, and exercises. | To assign |
| Incident response | Incident classification, reporting, escalation/contact tree, communications, forensics, post-incident review, and regulatory notification process. | To assign |
| Testing results | Payment-platform test results, Flutter test results, security tests, integration tests, performance tests, and remediation tracking. | To assign |
| UAT evidence | BRH/PRONAP/sponsor UAT plan, test cases, official test credentials handling, results, defects, approvals, and certification sign-off. | To assign |
| Pilot results | Approved pilot plan, merchant/terminal scope, monitoring, reconciliation reports, incidents, merchant feedback, evaluation, and expansion decision. | To assign |

## Source-control and access rules

- Keep implementation source code and technical documents versioned with access controls.
- Store sensitive evidence in an access-controlled repository with an owner, classification, and retention policy.
- Share only redacted/minimum-necessary information externally until BRH/PRONAP and applicable legal/security owners confirm the required package and transfer method.
- Maintain an evidence register: item, version, owner, approval, issue date, expiry date, recipient, and follow-up.

## Evidence register template

Use one row per actual file or evidence collection before an external share.

| Item | Version / date | Owner | Classification | Approved by | Recipient | Transfer method | Expiry / review date | Status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `[Insert evidence item]` | `[Insert]` | `[Insert]` | `[Public / Internal / Confidential / Restricted]` | `[Insert]` | `[Insert]` | `[Insert]` | `[Insert]` | `[Draft / Approved / Shared / Superseded]` |
