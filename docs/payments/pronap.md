# PRONAP readiness

## Implementation status

- **CONFIRMED:** SezaPay has a rail-neutral `PaymentRail` boundary in `backend/payment-platform`.
- **CONFIRMED:** `PronapRail` is registered as `pronap`, reports `REQUIRES_OFFICIAL_DOCUMENTATION`, and rejects every authorization, capture, reversal, refund, reconciliation, and webhook operation with `PRONAP_NOT_ONBOARDED`.
- **CONFIRMED:** `PRONAP_ENV` accepts only `sandbox` or `production`; selecting either does **not** activate a connection.
- **UNKNOWN:** Any PRONAP API URL, message format, authentication mechanism, certificate requirement, key-exchange procedure, sandbox/UAT access, response code, callback model, and settlement-file format.
- **REQUIRES_OFFICIAL_DOCUMENTATION:** No real PRONAP connector will be implemented or enabled until the official material and onboarding approvals below are obtained.

## What PRONAP is

- **CONFIRMED:** The BRH describes PRONAP as an electronic payment-services platform it established within its payment-system promotion, regulation, and supervision role. Its stated objectives include lowering cash dependence and transaction cost, promoting electronic payments, improving security and execution times, and supporting clearing and settlement. [BRH: Processeur National de Paiement](https://www.brh.ht/procsseur-national-de-paiement/)
- **CONFIRMED:** BRH states that PRONAP supports interoperability, integration of local payment networks, payment cards issued by eligible financial institutions, and new participants in the payment-card ecosystem. [BRH: PRONAP](https://www.brh.ht/procsseur-national-de-paiement/)
- **CONFIRMED:** BRH has publicly discussed modernizing PRONAP to accommodate FinTech mobile payments through APIs, ACH, and CSD. This is not a published technical specification. [BRH chronology](https://www.brh.ht/category/chronologie-des-activites/page/2/)
- **CONFIRMED:** BRH describes Circular 121 as a framework for electronic-payment service providers / FinTech participation in the formal payment ecosystem. [BRH payment-system modernization](https://www.brh.ht/piloter-les-systemes-de-paiement-et-linnovation-pour-accelerer-la-modernisation-financiere-en-haiti/)

## Publicly documented vs. not publicly documented

| Topic | Status | Position |
| --- | --- | --- |
| PRONAP’s interoperability and payment-infrastructure purpose | **CONFIRMED** | BRH public material supports this purpose. |
| PRONAP interface/API/protocol | **UNKNOWN** | No endpoint, REST contract, ISO 8583 profile, schema, or message mapping is implemented or assumed. |
| Direct FinTech/FSP connectivity | **UNKNOWN** | Requires explicit BRH/PRONAP confirmation. |
| Sponsoring bank / participant model | **UNKNOWN** | Requires official participant and acquiring rules. |
| Sandbox/UAT and production access | **UNKNOWN** | Requires official onboarding documentation. |
| Auth, certificates, private keys, transport, cryptography | **UNKNOWN** | Must be supplied by the official integration package. |
| Authorizations, reversals, refunds, disputes, settlement and reconciliation semantics | **UNKNOWN** | Must be mapped only from official terms and contracts. |

## SezaPay integration hypothesis

**INFERRED:** Seza channels remain separate products while using the same payment core:

```text
Sezarea / SezaPay POS / Airport Kiosk
                ↓
         Seza Payment Core
                ↓
          Payment Router
       ┌────────┼────────┐
       ↓        ↓        ↓
  PronapRail MonCashRail Other rails
```

**CONFIRMED:** The repository implements the adapter boundary as `PaymentRail` / `PronapRail`; it does not connect the business layer directly to an imagined PRONAP API. Existing merchant, POS, idempotency, audit, ledger, receipt, transaction-history, settlement, and reconciliation responsibilities stay in Seza’s payment core.

**REQUIRES_OFFICIAL_DOCUMENTATION:** `PronapRail` may only map official PRONAP request/response/webhook semantics into Seza’s canonical lifecycle after those semantics are supplied and approved.

## Canonical internal transaction lifecycle

**CONFIRMED:** Seza’s internal, rail-neutral states are:

```text
CREATED → PAYMENT_INITIATED → ROUTING → AUTHORIZATION_PENDING
→ AUTHORIZED → CAPTURED → SETTLEMENT_PENDING → SETTLED → COMPLETED
```

It also supports `FAILED`, `CANCELLED`, `EXPIRED`, `REVERSED`, `REFUNDED`, `RECONCILIATION_PENDING`, and `RECONCILED` (plus existing decline/dispute/partial-refund states).

**CONFIRMED:** A local POS acceptance is distinct from server confirmation and settlement. A successful-looking POS response does not set a transaction to financially settled.

**REQUIRES_OFFICIAL_DOCUMENTATION:** PRONAP’s official statuses must be explicitly mapped to these canonical states; Seza must not assume they use the same names or that authorization/capture/settlement have these exact semantics.

## Idempotency, evidence, and reconciliation

**CONFIRMED:** Payment records include a Seza transaction ID, merchant ID, terminal ID, optional customer and customer-session references, rail, external rail transaction reference, idempotency key, amount/currency, created/authorization/settlement/final timestamps, and safe response evidence fields. Idempotency is scoped to merchant plus idempotency key and rejects changed financial input.

**CONFIRMED:** The append-only ledger/audit projection preserves the Seza transaction ↔ external rail reference ↔ authorization/settlement/reconciliation trail. Reconciliation compares independent Seza ledger, rail/provider, and bank/settlement records. Reconciliation does not create financial settlement.

**REQUIRES_OFFICIAL_DOCUMENTATION:** PRONAP settlement files/API records, cutoffs, finality rules, reference fields, balancing rules, exception reasons, and correction procedures must be mapped into the ledger only from official documentation.

## Security boundary

- **CONFIRMED:** No PRONAP secret, certificate, key, API URL, or protocol has been placed in source, Git, frontend, web build, or mobile binary.
- **CONFIRMED:** `PronapRail` is non-operational and cannot make a network request.
- **REQUIRES_OFFICIAL_DOCUMENTATION:** Future credentials/certificates must use approved server-side secret management, least-privilege access, rotation, audit logging, TLS/network controls, and any BRH/PRONAP certification requirements.
- **REQUIRES_OFFICIAL_DOCUMENTATION:** Only correlation-safe metadata may be logged. Raw payment credentials, private keys, certificates, and sensitive provider payloads must not be logged.

## Required official package from BRH / PRONAP

1. **REQUIRES_OFFICIAL_DOCUMENTATION:** Written confirmation of whether an authorized FinTech/FSP may connect directly, or whether Seza requires a sponsoring/settlement/acquiring financial institution.
2. **REQUIRES_OFFICIAL_DOCUMENTATION:** Participant eligibility, FSP authorization under Circular 121, merchant-acquiring and terminal-registration requirements, and applicable KYC/KYB, AML/CFT, transaction-monitoring, reporting, and audit-retention obligations.
3. **REQUIRES_OFFICIAL_DOCUMENTATION:** Official interface specification: protocol(s), message formats/schemas, REST availability, ISO 8583 or other profiles, API versioning, endpoints, request/response examples, error/status codes, and idempotency/retry semantics.
4. **REQUIRES_OFFICIAL_DOCUMENTATION:** Sandbox/UAT access procedure, test credentials, certification test plan, acceptance criteria, test cards/accounts if applicable, and production onboarding checklist.
5. **REQUIRES_OFFICIAL_DOCUMENTATION:** Authentication/authorization, mTLS/VPN/network requirements, certificates, key custody/rotation, cryptographic standards, callback/webhook signature/replay requirements, and security certification requirements.
6. **REQUIRES_OFFICIAL_DOCUMENTATION:** Official payment, authorization, capture, expiry, cancellation, reversal, refund, dispute/chargeback, and finality semantics; required mappings to Seza’s internal states.
7. **REQUIRES_OFFICIAL_DOCUMENTATION:** Settlement-account model, calendar/cutoffs, currencies, limits, fees, SLAs/availability, settlement records/files/API, reconciliation fields, exception handling, and correction timelines.
8. **REQUIRES_OFFICIAL_DOCUMENTATION:** Merchant onboarding, terminal/POS registration/certification, QR/payment-initiation rules, receipt/data requirements, fraud controls, and operational incident/escalation procedures.

## Activation gate

**CONFIRMED:** Production payment routing is not changed to PRONAP by this work.

**REQUIRES_OFFICIAL_DOCUMENTATION:** Enable a real `PronapRail` only after the official package is received, legal/regulatory eligibility is confirmed, required sponsoring relationships are executed, secrets are provisioned server-side, UAT/certification passes, reconciliation is proven, and a governed production change is approved.
