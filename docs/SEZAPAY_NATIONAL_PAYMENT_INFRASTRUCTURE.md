# SezaPay — National Digital Payment Acceptance Infrastructure for Haiti

## BRH/PRONAP review context

The [BRH/PRONAP submission pack](payments/BRH_PRONAP_SUBMISSION_PACK.md) is the controlled entry point for external review. The [onboarding dossier](payments/BRH_PRONAP_ONBOARDING_DOSSIER.md) records SezaPay's proposed role, confirmed public context, and unresolved requirements; it does not represent an authorization or active integration.

## Positioning

SezaPay is designed as a nationwide Haitian merchant payment-acceptance and merchant-technology platform. It can serve restaurants, retail, hotels, pharmacies, gas stations, transportation, airports, government/service payments, small businesses, and enterprise merchants.

It is designed for interoperability with authorized Haitian payment infrastructure. The architecture is prepared for integration with national payment rails and regulated financial institutions.

SezaPay does not seek to replace BRH infrastructure, a national payment processor, or future central-bank digital-money infrastructure. It provides the merchant, POS, API and digital acceptance layer that can connect businesses and consumers to authorized payment rails.

No BRH, PRONAP, bank, PSP, card-network, or national-rail integration is represented as active by this repository. Each supplied provider placeholder reports `PENDING_EXTERNAL_AUTHORIZATION`.

## Product domains

| Product | Scope |
| --- | --- |
| SezaPay POS | Merchant/staff and terminal authentication, payment initiation, status, QR, receipts, safe retries, and recovery after connectivity returns. |
| SezaPay Merchant | Transactions, settlement/reconciliation, refunds, receipts, locations, staff, terminals, and analytics. |
| SezaPay Payment Gateway | API, hosted checkout, payment links/requests, webhooks, idempotency, and verification. |
| SezaPay QR | Merchant QR, customer payment requests, dynamic QR where an authorized rail supports it, confirmation, and receipts. |
| SezaPay Airport | Airport merchant POS, kiosks, parking, shops, restaurants, and airport-service payments. |
| Airport Digital Platform | A separate information domain: airport, terminal, gate, airline, flight, arrival, departure, status, and announcements. |
| SezaPay Platform / Admin | Merchant onboarding, KYB/KYC hooks, organizations, users, roles, devices, providers, risk, audit, settlement, reconciliation, and health. |

Airport flight information must never enter the payment ledger. The existing `backend/airport-connect` service remains a separate aviation-data integration and must consume authorized airport/aviation sources; it is not a payment provider.

## Backend foundation

`backend/payment-platform` is a standalone Node 20 service with no unreviewed third-party runtime dependency. It includes:

- `PaymentOrchestrator`: validates payment requests and owns lifecycle transitions.
- `ProviderRegistry` / `PaymentRail`: rail adapters keep regulated rails out of POS and merchant business logic. `PronapRail` is an explicitly disabled boundary pending official BRH/PRONAP onboarding and specifications; see [PRONAP readiness](payments/pronap.md).
- `InMemoryPaymentStore`: development/test-only repository. Production deployment must use the supplied PostgreSQL migration and a transactional SQL repository.
- append-only ledger and audit events for every lifecycle state transition;
- idempotency protection for payment creation and provider callback events;
- reconciliation comparison between ledger, provider, and bank/settlement input records.

### Provider adapter contract

Each adapter owns `authorize`, `capture`, and `verifyWebhook`. The POS sends only a provider token or hosted-flow reference; raw card data must not be stored or passed through SezaPay unless a separately approved compliance architecture requires it.

The configured adapters deliberately return `INTEGRATION_PENDING` or, for PRONAP, `REQUIRES_OFFICIAL_DOCUMENTATION`:

- `pronap` — no endpoint, protocol, credential, certificate, or status mapping is assumed
- `authorized-bank`
- `authorized-psp`
- `card-network`
- `qr-rail`
- `future-national-rail`

Adding an authorized rail means implementing an adapter, configuring its credentials in a secret manager, completing bank/PSP/rail onboarding, and enabling it through a governed provider configuration. It does not require a POS rewrite.

## Lifecycle and POS states

Financial lifecycle:

```text
CREATED → PAYMENT_INITIATED → ROUTING → AUTHORIZATION_PENDING
→ AUTHORIZED → CAPTURE_PENDING → CAPTURED → SETTLEMENT_PENDING
→ SETTLED → COMPLETED
```

Failure/end states are `FAILED`, `DECLINED`, `CANCELLED`, `EXPIRED`, `REVERSED`, `REFUNDED`, `PARTIALLY_REFUNDED`, and `DISPUTED`. `RECONCILIATION_PENDING` and `RECONCILED` are explicit post-processing states and do not establish financial settlement. The orchestrator rejects invalid transitions and appends both a ledger record and audit record for every accepted transition.

POS connectivity states are separate from financial status:

- `LOCAL_ACCEPTED`: a terminal recorded a local, recoverable acceptance event. This is never settlement confirmation.
- `SERVER_CONFIRMED`: the central platform created/confirmed the transaction.
- `SETTLED`: settlement was confirmed by the settlement process.

HTG is primary. HTG and USD are explicitly supported by the current model; conversion is never implicit.

## API contracts

All endpoints require `Authorization: Bearer <PAYMENT_PLATFORM_API_TOKEN>` when the token is configured. Production refuses requests if the token is absent. A trusted gateway must supply verified user/merchant/terminal identity and scoped authorization before forwarding payment requests.

### `POST /v1/payments`

Send an `Idempotency-Key` header. Reusing a key with identical data returns the original transaction; changing amount or other payment material returns `409 IDEMPOTENCY_CONFLICT`.

```json
{
  "merchantId": "merchant-uuid",
  "terminalId": "terminal-uuid",
  "provider": "authorized-psp",
  "paymentMethod": "TOKENIZED_WALLET",
  "amountMinor": 12500,
  "feeMinor": 250,
  "currency": "HTG",
  "customerReference": "optional-customer-reference"
}
```

### `POST /v1/payments/{id}/authorize`, `/capture`, `/settle`

Advance a transaction only through the defined lifecycle. Real providers must verify their own signed callback payload before an adapter asks the orchestrator to transition a payment.

### `POST /v1/pos/local-acceptances`

Records a local terminal event as `LOCAL_ACCEPTED`. It has no settlement status and must be synchronized/reconciled after connectivity returns.

### `POST /v1/providers/{provider}/webhooks`

This endpoint is intentionally separate from merchant API authentication. It accepts the provider's signed payload, `X-Provider-Event-Id`, and `X-Provider-Signature`; the selected adapter must return `true` from `verifyWebhook` before the event can be recorded or transition a payment. The raw request bytes and headers are passed to the adapter so each authorized provider can implement its own canonical signature, timestamp, and nonce rules. The pending adapters reject every callback.

### `POST /v1/reconciliation/run`

Accepts `ledgerRecords`, `providerRecords`, and `bankRecords` and returns traceable results: `MATCHED`, `MISSING_PROVIDER`, `MISSING_LEDGER`, `AMOUNT_MISMATCH`, `DUPLICATE`, `UNKNOWN`, or `MANUAL_REVIEW`.

## Database migration

`backend/payment-platform/migrations/001_payment_platform.sql` supplies PostgreSQL tables for payment projections, ledger entries, audit logs, and reconciliation results. It gives every transaction the required merchant, terminal, customer reference, provider IDs, currency, amount, fee, net amount, statuses, idempotency key, timestamps, and audit metadata.

The migration blocks `UPDATE` and `DELETE` on ledger and audit tables. Production must additionally restrict direct database roles so only the service can append financial entries, apply backups/retention, and add an operational transaction-state projection update mechanism.

## Security model and open compliance work

Implemented in the foundation:

- server-side API authentication in production;
- idempotency, adapter-verified callbacks, and callback replay protection;
- append-only ledger/audit data model;
- TLS-only deployment requirement; response no-store and MIME-sniffing protection;
- tokenized/provider-hosted flows by contract; no raw card fields;
- explicit provider authorization gate and audit actor fields.

Required before production processing:

1. Connect the service to the existing authenticated merchant/terminal identity service; do not trust caller-controlled IDs or the illustrative `X-SezaPay-Actor` header.
2. Implement adapter-specific webhook signature verification, callback timestamp tolerance, nonce storage, and rate limiting at the gateway.
3. Deploy PostgreSQL with row/role authorization, encryption at rest, backups, monitoring, alerting, and immutable audit retention.
4. Implement KYB/KYC, role policies, device registration, transaction limits, sanctions/AML/fraud rules, disputes, refund controls, and operational reconciliation review.
5. Complete applicable BRH/regulatory, bank/PSP, data-protection, PCI, and terminal-security assessments before processing any live card or regulated payment data.

## Proposed collaboration with the Banque de la République d’Haïti

This is a proposed partnership/integration opportunity. SezaPay seeks to explore collaboration around payment-system modernization, merchant digitization, interoperability, payment acceptance, financial inclusion, POS infrastructure, digital payment adoption, technical integration with authorized payment infrastructure, and nationwide merchant enablement.

The proposed next implementation step is to replace the in-memory repository with a PostgreSQL transactional repository, integrate existing SezaOS terminal/session assertions, and complete a single authorized provider adapter through its formal approval and security process.
