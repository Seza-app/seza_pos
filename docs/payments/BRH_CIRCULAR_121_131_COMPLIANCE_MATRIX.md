# SezaPay — BRH Circular 121 + 131 Compliance Matrix

**Audit date:** 8 September 2026  
**Scope:** repository evidence only: SezaPay payment platform/POS, Seza Kiosk, and Sezarea. No production environment, corporate records, BRH correspondence, contracts, staff procedures, cloud configuration, or live provider integration was supplied for inspection.  
**Classification:** `PASS` means the stated technical control has direct repository and test evidence; it is not a legal conclusion. `PARTIAL` means a foundation exists but is not production-complete. `FAIL` means no sufficient implementation or operating evidence was found. `EXTERNAL_DEPENDENCY` means BRH, a sponsoring institution, or an authorized rail must decide/provide it. `NOT_APPLICABLE` is used only where the component does not provide a regulated payment service.

## Regulatory basis and important limitation

This matrix was re-audited against the official [Circular 121 PDF](https://www.brh.ht/wp-content/uploads/Circulaire-121-FSP.pdf), official [Circular 131 PDF](https://www.brh.ht/wp-content/uploads/Circulaire-CIR-.-BRH-IF-2026-131-Aux-Institutions-Financieres-6-fevrier-2026-Protection-des-consommateurs-de-produits-et-services-financiers_0001.pdf), and BRH's 8 September 2026 [consumer-trust guidance](https://www.brh.ht/la-confiance-au-coeur-de-lecosysteme-des-paiements-numeriques-la-vision-de-la-brh-pour-une-protection-renforcee-des-consommateurs/). Circular 131 expressly applies to electronic-payment service providers and their distribution agents/sub-agents when they distribute financial products/services.

The BRH page listing current FSPs does **not** list SezaPay. This repository also declares PRONAP and all provider rails unactivated. Therefore this audit must not be read as authorization, approval, certification, eligibility, or permission to process live regulated payments.

## Component applicability

| Component | Observed role | Circular 121 applicability | Circular 131 applicability | Result |
| --- | --- | --- | --- | --- |
| SezaPay / Payment Core | Merchant payment initiation, lifecycle, ledger, reconciliation and POS-facing controls; no active rail | Applies if Seza provides/operates electronic-payment services or an FSP/agent function | Applies to SezaPay and any agents/sub-agents when financial products/services are distributed | In scope; no live processing authorized |
| Seza Kiosk | Physical channel that may expose payments/receipts | Applies if it accepts, initiates, or distributes payment services as Seza/agent channel | Applies to customer treatment, disclosure, complaints, privacy and fraud protection for any financial flow | In scope conditional on payment activation |
| Sezarea | Consumer application kept separate from merchant POS | Applies only to any wallet, transfer, card, payment initiation, or agent functionality actually activated | Applies to consumer-facing financial functions; general non-financial content is out of scope | Conditional; product-separation test is evidence, not compliance |

## Circular 121 — payment-service-provider requirements

| Requirement | Status | Exact evidence | Remediation / owner / priority |
| --- | --- | --- | --- |
| Authorization and FSP/onboarding readiness | EXTERNAL_DEPENDENCY | `backend/payment-platform/src/providers.js:37-76` deliberately rejects PRONAP activity; `docs/payments/BRH_PRONAP_ONBOARDING_DOSSIER.md:141-152` records eligibility as unconfirmed. BRH’s published FSP list does not include SezaPay. | Obtain written BRH determination of role, FSP authorization path, direct vs sponsored model, then complete BRH/rail onboarding. Owner: Legal + BRH liaison. **P0** |
| Corporate/legal entity, fit-and-proper, capital and filing requirements | FAIL | No incorporation, ownership, directors, capital, signatory, tax, or fit-and-proper evidence in repository. | Build controlled legal-entity dossier and validate applicable Circular 121 authorization requirements with BRH. Owner: Legal/Corporate Secretary. **P0** |
| Governance, independent oversight and accountable management | FAIL | No board-approved payment governance charter, compliance officer designation, committee minutes, or control attestations found. | Approve governance/three-lines-of-defense charter, delegated authorities, compliance and risk owners. Owner: Board + Compliance. **P0** |
| Enterprise/payment risk-management framework | FAIL | No risk register, risk appetite, control testing, AML/CFT, vendor or business-continuity framework found. | Establish risk register, RCSA, KRIs, approval and periodic review. Owner: Risk + Compliance. **P0** |
| Secure transaction processing / controlled lifecycle | PARTIAL | Ordered transitions enforced in `src/lifecycle.js`; `src/orchestrator.js:76-114` handles authorization/capture failures; tests `payment-platform.test.js:46-77`. No production rail or end-to-end security certification. | Implement an authorized adapter and provider/UAT tests; certify with required party. Owner: Engineering + Security. **P0** |
| Electronic wallet/account architecture and customer identification | FAIL | Payment model only has optional `customerReference` (`src/orchestrator.js:33-34`); no wallet/account ledger, KYC, account opening, limits, or customer identity service. | Design approved wallet/account model; implement KYC/KYB, lifecycle, limits, customer registers and evidence. Owner: Product + Compliance + Engineering. **P0** |
| Safeguarding/customer-funds placement and segregation | FAIL | No trust/safeguarding account, liquidity, float, segregation, reserve, or bank custody evidence. | Define custody/safeguarding model with licensed institution; obtain legal/BRH approval and daily proof controls. Owner: Finance + Legal. **P0** |
| Settlement and reconciliation | PARTIAL | `src/reconciliation.js` and `payment-platform.test.js:154-184` reconcile ledger/provider/bank records; `src/orchestrator.js:117-138` separates settlement from reconciliation. No bank integration, daily operating procedure, exception queue, or evidence of live reconciliation. | Implement persistent reconciliation, approvals, discrepancy SLA, settlement-account feeds and daily sign-off. Owner: Finance Ops + Engineering. **P0** |
| Operational resilience, continuity and change controls | FAIL | No deployed architecture, monitoring, DR plan, RTO/RPO, backup-restore test, release/change approvals or vendor SLAs supplied. | Implement BCP/DR, monitoring/alerting, change control and exercised recovery evidence. Owner: SRE/Operations. **P0** |
| Auditability, retention and tamper resistance | PARTIAL | Append-only SQL triggers in `migrations/001_payment_platform.sql:60-62`; transaction/audit ledger events in `src/orchestrator.js:194-211`; test at `payment-platform.test.js:28-38`. Runtime currently uses in-memory store (`src/server.js:12`; `src/store.js:5-35`), so no durable, independently immutable retention. | Deploy transactional PostgreSQL, least-privilege DB roles, immutable/WORM export, retention schedule and audit retrieval procedure. Owner: Platform Security + Engineering. **P0** |
| Incident management and BRH/regulator notification | FAIL | Error handling exists (`src/server.js:100-102`), but no incident runbook, severity matrix, notification clock, postmortems, or regulator procedure. | Approve incident-response plan including customer/BRH communication and exercise it. Owner: Security + Compliance. **P0** |
| BRH supervision, prudential/operational reporting and record delivery | FAIL | No regulatory reporting data model, report calendar, submissions, or designated officer found. | Map each required report, automate controlled extracts, approve retention and submit test reports when BRH directs. Owner: Compliance + Finance Ops. **P0** |
| Distribution agent/sub-agent architecture | FAIL | `AuthSession` calls a user an “agent” (`lib/session/auth_session_store.dart:5-35`), but no agent due diligence, contract, training, monitoring, hierarchy, cash/funds controls, or reporting exists. | Do not activate agents/sub-agents until legal role is confirmed; implement registration, contract, KYC/KYB, training, supervision and audit trail. Owner: Agent Operations + Compliance. **P0** |

## Circular 131 — consumer protection requirements

| Requirement | Status | Exact evidence | Remediation / owner / priority |
| --- | --- | --- | --- |
| Fair and equitable treatment / consumer-protection governance | FAIL | No approved consumer-protection policy, training, product review, vulnerable-customer controls or outcome monitoring found. | Adopt Circular 131 consumer-protection program and assign accountable executive. Owner: Compliance + Product. **P0** |
| Clear pricing, fees, limits and pre-transaction disclosures | PARTIAL | The core validates/stores `feeMinor` and net value (`src/orchestrator.js:41-43, 221-224`); no customer-facing fee schedule, tax/FX disclosure, limits, or pre-confirmation evidence. | Implement versioned fee/limit/FX disclosures and acceptance capture in every channel. Owner: Product + Legal. **P0** |
| Terms, conditions, consent and change notice visibility | FAIL | No customer T&Cs, consent capture, acceptance version, language/accessibility strategy or notice process found. | Publish approved Creole/French terms and privacy notice; capture/version consent and material-change notification. Owner: Legal + Product. **P0** |
| Transaction confirmation and receipt | PARTIAL | Lifecycle records external refs and timestamps (`src/orchestrator.js:29-55, 194-211`); separate receipt API exists. No evidence that every payment produces a durable, consumer-accessible receipt with status/fee/dispute contacts. | Specify receipt minimum fields, delivery/reprint/retention, and test per activated channel. Owner: Payments Product + Engineering. **P1** |
| Privacy, confidentiality, collection limitation and data-subject rights | FAIL | Session tokens and access code are persisted in SharedPreferences (`lib/session/auth_session_store.dart:26-35, 70-73`); no privacy program, data inventory, retention/deletion, access controls, DPIA or breach process supplied. | Replace with platform secure storage; implement privacy governance, retention, access/deletion workflow, encryption and breach response. Owner: Privacy + Mobile + Security. **P0** |
| Fraud/scam prevention and consumer education | FAIL | No fraud rules, transaction limits, warnings, scam reporting or consumer-education materials found. | Implement risk signals, limits, customer warnings, case handling and measurements. Owner: Fraud Operations + Product. **P0** |
| Complaint submission in accessible channels | FAIL | No complaint endpoint, form, hotline, email process, multilingual/accessibility commitments or acknowledgment found. | Provide free/accessible complaint intake at app, kiosk, web and human-support channels. Owner: Customer Operations. **P0** |
| Complaint tracking, SLA and reporting | FAIL | No case ID, status, owner, time limits, escalation, root cause or reporting implementation found. | Implement immutable complaint case system and management/BRH reporting. Owner: Customer Operations + Compliance. **P0** |
| Dispute, error, reversal and refund resolution | PARTIAL | Internal states include `DISPUTED`, `REFUNDED`, `REVERSED` in `src/lifecycle.js`; no public API/workflow, evidence rules, timelines, approval controls, or customer status notifications. | Implement case-driven error/dispute/refund workflow with SLAs, maker-checker control, notices and reconciliation. Owner: Payments Ops + Engineering. **P0** |
| Customer support and escalation | FAIL | No support operating model, hours, contact details, accessibility, QA, escalation tree or regulator escalation found. | Publish and staff support/escalation framework; test contact routes and measure resolution. Owner: Customer Operations. **P1** |
| Consumer records and audit trail | PARTIAL | Payment audit events identify actor/action/time (`src/orchestrator.js:194-211`) and SQL audit table has the same fields (`migration:42-49`). No durable deployment, consumer consent/disclosure record, receipt record, complaint record or retention policy. | Persist encrypted records with access control, legal retention schedule and export capability. Owner: Data Governance + Engineering. **P0** |

## Security review

| Control | Status | Exact evidence | Remediation / owner / priority |
| --- | --- | --- | --- |
| Authentication | PARTIAL | Production requires bearer token and compares with `timingSafeEqual` (`src/server.js:37-42,80`). It is a single service token, absent in non-production, with no identity provider/session lifecycle. | Integrate managed identity/OIDC, MFA as appropriate, expiry, revocation and service-to-service credentials. Owner: Security + Platform. **P0** |
| Authorization / RBAC | FAIL | Request actor comes from caller-controlled `X-SezaPay-Actor` (`src/server.js:81`); IDs are accepted from body (`:82-96`); no role/merchant/terminal authorization. | Enforce server-side tenant, merchant, terminal and role policies; remove trusted caller headers. Owner: Backend. **P0** |
| Encryption in transit and at rest | FAIL | Documentation requires TLS but server uses `http.createServer` (`src/server.js:60`) and deployment proof is absent; no storage encryption evidence. | Terminate TLS with strong configuration; encrypt DB/backups and verify certificates/transport in CI. Owner: SRE + Security. **P0** |
| Secrets management | PARTIAL | `.env.example:86-90` prohibits PRONAP secrets in builds/Git; `git grep` found no common private-key/token signature. No secret manager, rotation, access review or CI scan. | Use managed secret vault, rotation, least privilege, secret scanning and incident revocation runbook. Owner: Platform Security. **P0** |
| Immutable payment audit records | PARTIAL | SQL update/delete triggers (`migration:60-62`) and append-only in-memory records (`src/store.js:32-33`). No deployed durable store/role separation/WORM retention. | Deploy and test durable controls; prevent privileged tampering and export signed evidence. Owner: Data Platform. **P0** |
| Idempotency / duplicate payment prevention | PASS | Merchant-scoped fingerprint/idempotency conflict in `src/orchestrator.js:16-25`; unique SQL constraint `migration:17-20`; tests `payment-platform.test.js:28-44`. | Maintain test coverage when persistent repository is added. Owner: Backend. **P1** |
| Rate limiting / abuse resistance | FAIL | Body size cap exists (`src/server.js:44-52`) but no rate limiter, WAF, lockout or quota. | Add gateway/app rate limits keyed by actor/IP/merchant/device and alerting. Owner: Platform Security. **P0** |
| Suspicious-transaction detection | FAIL | No rules, velocity checks, AML/sanctions screening, case management or monitoring found. | Implement risk engine and analyst workflow after legal/rail requirements confirmed. Owner: Compliance + Fraud Ops. **P0** |
| Account/device protections | PARTIAL | SezaOS readiness tests cover device registration/certification gates (`test/sezaos_readiness_test.dart`); session secrets are insecurely persisted in SharedPreferences (`auth_session_store.dart:70-73`). | Enforce device binding, attestation, session secure storage, expiry/revocation and failed-login protection. Owner: Mobile + Security. **P0** |
| Webhook verification and replay protection | PARTIAL | Adapter must verify signature before callback event is consumed (`src/orchestrator.js:181-192`); callback IDs are one-time (`:170-178`); tests `payment-platform.test.js:79-117`. All real adapters are pending and no timestamp/nonce/persistent replay store is implemented. | Implement provider-specific HMAC/mTLS/signature, timestamp/nonce, durable dedupe and tests under authorized specs. Owner: Payments Engineering. **P0** |
| Fail-closed behavior | PARTIAL | Pending rails reject authorization/capture/webhooks (`src/providers.js:37-76`); invalid transitions reject. Non-production API permits missing token (`src/server.js:39`) and mutable in-memory store is used. | Make secure defaults environment-independent; deployment policy must prevent unsafe mode. Owner: Backend + DevOps. **P0** |
| Backup / recovery | FAIL | No backup configuration, restore test, RPO/RTO or DR evidence. | Implement encrypted backups, cross-zone/offsite recovery as appropriate, documented RPO/RTO and restore exercises. Owner: SRE. **P0** |
| Incident-response capability | FAIL | No operational playbook/exercise/contact tree; application errors alone are insufficient. | Establish IR program, tabletop and technical exercise, notification templates and postmortems. Owner: Security + Compliance. **P0** |

## Evidence and test record

| Check | Result | Limitation |
| --- | --- | --- |
| `npm test --prefix backend/payment-platform` | PASS — 19/19 | Includes disposable PostgreSQL H10 lifecycle, migration reversal, idempotency concurrency and restart replay; not deployed-control evidence. |
| `flutter test` | PASS — 54/54 | Includes test-build H10 SUCCESS, SIMULATED_ERROR and idempotent-replay presentation tests; UI/unit coverage does not prove operational compliance. |
| `flutter analyze` | PARTIAL — no errors; 19 warnings/info | Warnings are mostly unused/deprecated code; resolve before release baseline. |
| `npm audit --omit=dev --prefix backend/payment-platform --audit-level=high` | NOT_RUN | Command cannot audit because this package has no lockfile (`ENOLOCK`). Create/commit a lockfile and rerun. |
| Repository common-secret signature scan | PASS | No matches for private-key, AWS access-key, GitHub token, or Stripe live/test-key patterns; this is not a substitute for secret-manager or history scanning. |

## P0 remediation implementation update — 8 September 2026

| Remediation | Status | Concrete evidence | Remaining condition |
| --- | --- | --- | --- |
| Durable payment/consumer/risk/reconciliation control records | PARTIAL | Migrations through `008_h10_mock_topup.sql`; physical H10 retry persisted TEST-only transaction, reservation, result, immutable execution events and audit records in PostgreSQL. | Production PostgreSQL deployment, restore evidence, access controls and real authorized-rail integration remain open. |
| Deny-by-default RBAC and separation of duties | PARTIAL | `backend/payment-platform/src/access.js`; `payment-platform.test.js` test “deny-by-default RBAC…” passes. | Bind authenticated identity claims and tenant/merchant scope in the production API; administer/review roles. |
| Consumer disclosure, complaint and dispute state model | PARTIAL | `src/consumer.js`; durable `consumer_cases`, `consumer_case_events`, `payment_disclosures` migration objects; passing consumer workflow test. | Expose accessible channel APIs/UI, support SLAs, terms/privacy approval and production persistence. |
| Fraud/risk controls | PARTIAL | `src/risk.js`; durable `risk_events`; passing deterministic risk-decision test. | Approve rules/thresholds, connect transaction/device data, provide analyst case operations and lawful-hold policy. |
| Funds separation and reconciliation exception records | PARTIAL | `fund_balance_snapshots` and `reconciliation_exceptions` in migration 004; existing reconciliation tests. | Banking/trust/safeguarding and settlement arrangements are `EXTERNAL_DEPENDENCY`; no safeguarding compliance is claimed. |
| Privacy/security/retention | PARTIAL | `BRH_DATA_SECURITY_AND_RETENTION.md`; `administrative_access_audit` schema. | Infrastructure TLS/encryption, secret vault, access reviews and deletion execution evidence are still required. |
| Incident response | PARTIAL | `BRH_SECURITY_INCIDENT_RESPONSE_PLAN.md`. | Production exercise and BRH notification requirements are open; notification timing remains `EXTERNAL_DEPENDENCY`. |
| Backup/recovery | PARTIAL | `BRH_BACKUP_RECOVERY_RUNBOOK.md`. | No completed production backup restoration is in repository. |
| Supply chain | PASS | `backend/payment-platform/package-lock.json`; `npm audit --omit=dev --prefix backend/payment-platform --audit-level=high` returned “found 0 vulnerabilities” on 8 September 2026. | Re-run in CI on dependency changes. |

## Decision

```text
CIRCULAR_121_TECHNICAL_READINESS = FALSE
CIRCULAR_131_CONSUMER_PROTECTION_READINESS = FALSE
SECURITY_READINESS = FALSE
DOCUMENTATION_READINESS = PARTIAL
LEGAL_ENTITY_READINESS = FALSE
BRH_AUTHORIZATION = NOT_YET_CONFIRMED
READY_FOR_BRH_SUBMISSION = FALSE
```

The existing dossier is suitable only to request a controlled exploratory/onboarding discussion after Legal, Compliance and executive approval. It is not sufficient for an authorization application or a live pilot submission because P0 legal, governance, safeguarding, consumer-protection, security, reporting, and operational evidence is absent.
