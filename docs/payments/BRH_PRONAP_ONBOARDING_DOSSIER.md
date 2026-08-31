# SezaPay — BRH/PRONAP Technical & Institutional Onboarding Dossier

**Purpose:** request official eligibility guidance, technical documentation, sandbox/UAT access, certification requirements, and onboarding information from BRH/PRONAP.  
**Status:** discussion draft — not an application approval, technical specification, or claim of PRONAP connectivity.

**Controlled distribution:** use the [BRH/PRONAP submission pack](BRH_PRONAP_SUBMISSION_PACK.md) as the cover sheet and external-release checklist. Supporting evidence belongs in the [data-room index](BRH_PRONAP_DATA_ROOM_INDEX.md); do not include secrets or unredacted sensitive data in this dossier.

## 1. Executive summary

SezaPay is developing a merchant-facing payment acceptance and POS platform intended to support electronic-payment acceptance, merchant operations, receipts, transaction management, reconciliation, and reporting across Haiti. Its architecture is deliberately interoperable and payment-rail-neutral.

```text
SezaPay → Seza Payment Core → Payment Router → authorized payment rail(s)
                                                       ↓
                                  PRONAP / participating financial institutions
```

SezaPay does not intend to replace PRONAP or any BRH payment infrastructure. It proposes a merchant acceptance and orchestration layer that can connect merchants and customers to payment infrastructure only where authorized.

**Current position:** PRONAP integration is disabled. The repository contains only a `PronapRail` adapter boundary, which rejects all operations until BRH/PRONAP provides official onboarding and technical specifications and the applicable authorizations are confirmed.

## 2. Company and product overview

| Product | Role | Payment boundary |
| --- | --- | --- |
| **SezaPay** | Merchant-facing payment/POS platform: transaction management, payment acceptance, receipts, reconciliation, reporting, and merchant operations. | Merchant/POS channel; not a rail. |
| **Sezarea** | Consumer-facing application, kept distinct from SezaPay. | Consumer channel; not merchant POS. |
| **Seza Kiosk** | Physical airport/tourist access channel. | Uses the same Seza Payment Core; does not create a separate payment system. |
| **Nseza** | Separate AI/execution intelligence layer. | Not a payment rail and not a PRONAP connector. |

The airport flight-status service remains separate from financial processing. It may share operational identity/platform infrastructure, but flight information must not enter the payment ledger.

## 3. Opportunity and proposed SezaPay role

BRH has publicly identified PRONAP as electronic-payment infrastructure intended to promote interoperability, strengthen security, reduce cash reliance and transaction costs, improve execution/collection times, and support clearing and settlement. BRH’s public information also describes integration of local payment networks, eligible financial-institution card issuance, and new payment participants as intended benefits. [BRH — Processeur National de Paiement](https://www.brh.ht/procsseur-national-de-paiement/)

BRH’s payment-system information describes the continuing predominance of cash and the development of payment cards, mobile wallets, online banking, and electronic payments in Haiti. [BRH — Le système de paiement en Haïti (August 2024)](https://www.brh.ht/wp-content/uploads/Le-systeIme-de-Paiment-en-Haiti-02.pdf)

**Proposed SezaPay role:** a merchant acceptance and payment-orchestration layer capable of connecting merchants and customers to authorized infrastructure, subject to BRH/PRONAP, participating-institution, and applicable regulatory approval.

SezaPay does **not** claim to be a current PRONAP participant, direct PRONAP connector, authorized FSP, acquiring institution, or sponsoring financial institution.

## 4. Proposed architecture

```text
                         SEZA ECOSYSTEM

          ┌──────────────┬──────────────┬──────────────┐
          │              │              │              │
       Sezarea        SezaPay       Seza Kiosk      Other
          │              │              │              │
          └──────────────┴──────────────┴──────────────┘
                                 │
                                 ▼
                        SEZA PAYMENT CORE
                                 │
                                 ▼
                           PAYMENT ROUTER
                                 │
                    ┌────────────┼────────────┐
                    │            │            │
                    ▼            ▼            ▼
              PRONAP Rail    Other Rails   Bank/Card Rail
                    │
                    ▼
            Participating Financial Institutions
```

`PronapRail` is currently a disabled adapter boundary. No PRONAP endpoint, API URL, credentials, certificate, authentication mechanism, message format, ISO profile, status code, settlement rule, fee, limit, or certification process is assumed in code.

## 5. Current implementation status

### Internal SezaPay implementation

- Rail-neutral `PaymentRail` interface and provider registry.
- Disabled `PronapRail`, reporting `REQUIRES_OFFICIAL_DOCUMENTATION` and rejecting all payment, callback, reversal, refund, and reconciliation operations.
- `PRONAP_ENV=sandbox|production` configuration placeholder; choosing an environment does not activate a connection.
- Canonical internal payment states, idempotent payment creation, callback replay protection, append-only audit/ledger projections, external rail references, safe evidence fields, and reconciliation states.
- `backend/payment-platform/migrations/002_pronap_readiness.sql` adds rail, external-reference, customer-session-reference, evidence/timestamp, and reconciliation support to the database model.
- [PRONAP readiness record](pronap.md), grounded in official BRH sources.
- Existing payment routing preserved: no production transaction is routed to PRONAP.

### Verified test results

| Test | Result |
| --- | --- |
| Payment platform | **10/10 passed** |
| Flutter tests | **40 passed** |
| Expected product-variant skip | **1 expected skip** |

No assertion beyond these results is made by this dossier.

## 6. Canonical Seza payment model

The following are **internal Seza states**, not claimed PRONAP states:

```text
CREATED → PAYMENT_INITIATED → ROUTING → AUTHORIZATION_PENDING
→ AUTHORIZED → CAPTURE_PENDING → CAPTURED → SETTLEMENT_PENDING
→ SETTLED → COMPLETED
```

Other supported internal states include `FAILED`, `DECLINED`, `CANCELLED`, `EXPIRED`, `REVERSED`, `REFUNDED`, `PARTIALLY_REFUNDED`, `DISPUTED`, `RECONCILIATION_PENDING`, and `RECONCILED`.

Each payment model supports:

- Seza transaction ID;
- merchant ID;
- terminal/device ID;
- optional customer and customer-session reference;
- idempotency key;
- payment rail and external rail transaction ID;
- amount and currency;
- authorization, settlement, reconciliation, and final-status timestamps;
- reconciliation status; and
- audit/evidence references that exclude secrets and raw credentials.

Official PRONAP statuses, events, authorization semantics, capture semantics, and finality rules must later be mapped into these states only after BRH/PRONAP supplies the real specification.

## 7. Reconciliation and settlement model

```text
Seza transaction
  ↔ external rail reference
  ↔ authorization
  ↔ settlement
  ↔ merchant ledger
  ↔ reconciliation record
```

Seza treats POS local acceptance, server confirmation, settlement, and reconciliation as distinct conditions. A successful-looking POS response does not establish financial settlement. Reconciliation does not itself create settlement.

**Requested from BRH/PRONAP:** settlement cycles, settlement account requirements, settlement files/API, transaction reports, reconciliation layout/fields, finality definition, reversals, refunds, failures, duplicate treatment, discrepancy workflow, disputes, currencies, and record-retention requirements.

## 8. Security boundary

Production credentials, certificates, private keys, encryption material, and production secrets must be held only in approved server-side secret-management infrastructure. They must never be embedded in source code, Git, frontend code, web builds, mobile binaries, logs, receipts, or client-side configuration.

**Requested from BRH/PRONAP:** authentication mechanism; certificate and key-management requirements; encryption/signing standards; network controls; IP allowlisting; VPN/private connectivity; webhook/callback security; audit requirements; and penetration/security-testing requirements. These requirements are **UNKNOWN / REQUIRES BRH-PRONAP CONFIRMATION** until received officially.

## 9. Regulatory and Authorization Dependencies

BRH publicly identifies Circular 121 as relating to electronic-payment service providers/FSPs and its payment-system modernization material describes a framework for FinTech/FSP actors. [BRH — Circular 121 listing](https://www.brh.ht/notes-de-presse/?act=circulaires) · [BRH — payment-system modernization](https://www.brh.ht/piloter-les-systemes-de-paiement-et-linnovation-pour-accelerer-la-modernisation-financiere-en-haiti/) · [BRH notice to electronic-payment service providers](https://www.brh.ht/wp-content/uploads/Avis-121-aux-fournisseurs-de-services-de-paiement-electr-mai2024-surveillance-sous-agents.pdf)

> **SezaPay’s eligibility to provide regulated payment services and/or participate directly or indirectly in PRONAP must be confirmed with the BRH and/or the appropriate sponsoring financial institution.**

The following require BRH and/or sponsoring-institution confirmation; this dossier makes no legal conclusion and does not claim SezaPay satisfies them:

- FSP authorization and participant eligibility;
- KYC/KYB, AML/CFT, consumer-protection, data/security, reporting, operational-control, audit, and any capital/financial requirements;
- direct versus sponsored participation; and
- merchant acquiring, terminal/POS, card, settlement-account, and certification obligations.

## 10. Requested from BRH/PRONAP

1. Participant eligibility and sponsoring-bank/financial-institution requirements.
2. Current PRONAP technical and FSP integration specifications.
3. Sandbox/UAT access process, authentication/certificate requirements, and test data/credentials procedure.
4. API/message/protocol specifications and official status/error mappings.
5. Certification/UAT test plan and production onboarding procedure.
6. Settlement, reconciliation, exception, reversal, refund, dispute, and reporting specifications.
7. Fee schedule, SLA, operational/support, incident, resilience, and security requirements.
8. Regulatory requirements that specifically apply to SezaPay’s intended role.

## 11. Formal onboarding questions

### Eligibility and FSP

1. Can an authorized FinTech/FSP connect directly to PRONAP?
2. What legal/regulatory status must Seza have before technical onboarding?
3. Is BRH FSP authorization required before onboarding?
4. Is a sponsoring bank or financial institution required; what is its role?
5. Can a technology company participate directly, or only through an authorized financial institution?

### Technical and lifecycle

1. What is the current PRONAP integration specification? Is a REST API available for FinTech/FSP initiation?
2. What other interfaces/protocols are supported? Is ISO 8583, ACH, CSD, or another mechanism involved?
3. What schemas, authentication, certificate, encryption, signing, callback, and error/status definitions apply?
4. How are payment initiation, authorization, confirmation, timeout, duplicate, reversal, refund, and finality handled?
5. Is sandbox/UAT available? How is UAT performed and what production certification tests are required?

### Settlement, merchant/POS, commercial, and operations

1. What settlement cycles, accounts, currencies, reports, files/API, discrepancy/dispute handling, and finality rules apply?
2. How are merchants, merchant identifiers, terminals, POS software, mobile applications, QR/payment identifiers, and receipts registered/certified?
3. What participant, transaction, certification, and other fees; volume requirements; and transaction limits apply?
4. What uptime/SLA, monitoring, incident reporting, disaster recovery, RTO/RPO, and production-support requirements apply?

The detailed meeting checklist is maintained in [BRH_PRONAP_QUESTIONS.md](BRH_PRONAP_QUESTIONS.md).

## 12. Proposed meeting agenda (one page)

1. SezaPay introduction and product boundaries.
2. Haiti payment/merchant-acceptance problem and BRH public objectives.
3. SezaPay architecture and the disabled PRONAP adapter boundary.
4. Proposed PRONAP relationship and participant/sponsoring model.
5. Regulatory eligibility and Circular 121/FSP dependencies.
6. Technical integration specification and security requirements.
7. Sandbox/UAT, certification, terminal/POS, and merchant onboarding.
8. Settlement, reconciliation, disputes, and operating model.
9. Proposed pilot and controls.
10. Owners, documents, next steps, and approval gates.

## 13. Pilot concept

**PROPOSED — SUBJECT TO BRH/PRONAP APPROVAL**

1. Confirm eligibility and sponsoring/participant model.
2. Receive and review official technical/security/onboarding documents.
3. Complete sandbox/UAT first with a controlled number of merchants and POS terminals.
4. Validate authorization, idempotency, reversal/refund, settlement, reconciliation, monitoring, and incident workflows.
5. Conduct limited production pilot only after required certification and approvals.
6. Monitor transactions, reconciliation, incidents, merchant feedback, and operational controls.
7. Complete formal evaluation before any expansion.

No transaction-volume target, fee, limit, or production commitment is proposed here.

## 14. Evidence table

| Category | Evidence / claim |
| --- | --- |
| **CONFIRMED BY BRH** | PRONAP is BRH electronic-payment infrastructure with stated interoperability, electronic-payment, security, cost, clearing, and settlement objectives. |
| **CONFIRMED BY BRH** | BRH public material identifies Circular 121/FSP regulation as relevant to electronic payment/FinTech participation. |
| **INTERNAL SEZAPAY IMPLEMENTED** | Rail-neutral `PaymentRail`, disabled `PronapRail`, canonical internal lifecycle, idempotency, append-only audit/ledger, external-reference and reconciliation fields, migration `002_pronap_readiness.sql`, and passing tests stated above. |
| **REQUIRES BRH CONFIRMATION** | Direct participation, sponsoring model, FSP eligibility, technical interfaces, endpoints, protocol/messages, credentials/certificates, sandbox/UAT, status mapping, certification, settlement/reconciliation, fees/limits, SLAs, merchant/POS requirements, and production onboarding. |

## 15. Official source list

Only BRH sources are used for PRONAP/regulatory context in this dossier:

1. [BRH — Processeur National de Paiement](https://www.brh.ht/procsseur-national-de-paiement/)
2. [BRH — Le système de paiement en Haïti (August 2024)](https://www.brh.ht/wp-content/uploads/Le-systeIme-de-Paiment-en-Haiti-02.pdf)
3. [BRH — Circular 121 listing](https://www.brh.ht/notes-de-presse/?act=circulaires)
4. [BRH — payment-system modernization and Circular 121/FSP context](https://www.brh.ht/piloter-les-systemes-de-paiement-et-linnovation-pour-accelerer-la-modernisation-financiere-en-haiti/)
5. [BRH — notice to electronic-payment service providers](https://www.brh.ht/wp-content/uploads/Avis-121-aux-fournisseurs-de-services-de-paiement-electr-mai2024-surveillance-sous-agents.pdf)

None of these sources is treated as a PRONAP technical API specification.
