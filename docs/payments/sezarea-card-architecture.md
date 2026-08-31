# Sezarea digital-card architecture

## Status

**Implemented:** provider-neutral card-program boundary, additive readiness schema, consumer card-control UI in a not-issued state, and tests proving the boundary cannot create or tokenize a card.  
**Not implemented or claimed:** issuer/program-manager connectivity, network connectivity, card issuance, tokenization, Apple Pay/Google Pay, an active card, a card number, CVV, cardholder enrollment, banking/FSP authorization, or production card processing.

## Logical design

```text
Sezarea consumer UI
       │ masked state and authorized controls only
       ▼
Seza consumer account/card API (future, authenticated)
       │
       ├── CardProgramAdapter ── authorized issuer/program manager
       ├── Tokenization adapter ─ authorized tokenization/network service
       └── Network adapter ────── authorized payment network/rail
       │
       ▼
Seza Payment Core → Payment Router → authorized rail
```

The `CardProgramAdapter` is the mandatory isolation boundary. It owns issuer/program requests, provider callback verification, status mapping, tokenization references, and card-control commands. Merchant/POS UI and business logic do not call an issuer or network directly.

## Data model

`backend/payment-platform/migrations/003_card_program_readiness.sql` adds additive PostgreSQL readiness records:

| Entity | Responsibility | Sensitive-data rule |
| --- | --- | --- |
| `card_programs` | Authorized program configuration/status and adapter references. | No endpoint, secret, certificate, or credential. |
| `cardholders` | Internal customer reference and lifecycle status. | No unneeded card credentials or raw identity documents. |
| `card_accounts` | Program/cardholder relationship to a payment-account reference and currency. | No balance ledger duplicated here. |
| `cards` | Masked display value, last four, status, safe controls. | Never full PAN or CVV. |
| `card_tokens` | Opaque provider token reference and lifecycle. | Never raw device/network token or secret. |
| `card_spending_limits` | Program-authorized per-transaction/daily/monthly limits. | Controls enforced server-side. |
| `card_authorizations` | Authorization attempt with optional canonical payment transaction link. | Safe evidence only. |
| `card_transactions` | Card payment/refund/reversal/settlement/reconciliation projection. | Links to existing canonical transaction when applicable. |
| `card_audit_log` | Append-only lifecycle/control audit trail. | No PAN, CVV, secrets, or raw payloads. |

## Lifecycle and controls

The prepared card lifecycle is `PENDING_PROGRAM → ACTIVE → FROZEN / REPLACED / EXPIRED / CLOSED`, with suspension available for risk or compliance action. Only a future authenticated server-side command, authorized by the card program and audited, may change lifecycle, online/offline controls, or spending limits.

Card payments use the existing canonical financial lifecycle. Card authorization and card transaction records retain references to the Seza transaction, external provider reference, amount, currency, status, timestamp, reconciliation evidence, and audit events. Idempotency belongs on the payment/command boundary; retries must not create a duplicate financial result.

## Security and regulatory boundary

- Full PAN, CVV, raw network/device token, private key, API secret, and issuer credential must never be in Flutter code, a mobile binary, public config, Git, logs, analytics, or this schema.
- Display only data that the authorized program permits, normally a masked number and limited expiry/status information.
- Tokenization, issuer/network authorization, webhook verification, device-wallet support, fraud controls, KYC/AML, disputes, settlement, and certification are external-provider/regulatory dependencies.
- PRONAP remains a separate disabled rail and is not a card-program integration. See [PRONAP readiness](pronap.md).
- Sezarea's banking-style experience is not a legal claim that Seza is a bank, issuer, FSP, or PRONAP participant.
