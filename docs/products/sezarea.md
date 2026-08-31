# Sezarea consumer financial product

## Purpose and boundary

Sezarea is Seza's consumer-facing financial experience. It is the consumer entry point for a future authorized wallet/payment account, consumer transaction history, payment requests, transfers, support, and an eventual digital-card experience.

Sezarea is not SezaPay Merchant POS. It contains no merchant wallet, merchant compliance, settlement, terminal, reseller, merchant-management, or POS controls. Seza Kiosk remains a separate airport/tourist physical channel; Nseza remains a separate AI/execution intelligence layer.

Sezarea is not represented as a bank, card issuer, regulated FSP, PRONAP participant, or active card program. Those roles require verified external authorization and agreements.

## Current consumer experience

The Flutter entry point is `lib/screens/sezarea_consumer_screen.dart` and is
selected by default:

```bash
flutter run
```

The separate SezaPay POS requires
`--dart-define=SEZA_PRODUCT=sezapay`.

It preserves one Sezarea application and five consumer destinations: Home, Card, Send, Activity, and Profile. The home screen is a banking-style account dashboard with HTG/USD balance positions, Accumulation, Withdraw, Send, Pay, card, and other consumer service areas.

The current visual implementation also incorporates the supplied Sezarea reference screens: a light mobile-first layout, blue welcome/account panels, a consumer action grid, Activity, Profile, and a safety centre. The consumer navigation is presented in French as **Accueil**, **Carte**, **Envoyer**, **Activité**, and **Profil**. Search remains consumer-focused through the Activity transaction search field, while security remains available from Profile. These are presentation changes within the existing entry point, not a separate application or backend.

No balance, transaction, recipient, card, issuer, network, or credential is fabricated. Until an authenticated consumer account and authorized provider are connected, the UI is intentionally an unconnected/not-issued state with zero display values and unavailable actions.

## Accumulation flow

The Home **Accumulation** action opens a consumer-only add-money flow while retaining the Sezarea bottom navigation and visual system. It presents the authoritative USD/HTG balance positions, target-currency selection, supported funding-method choices, an amount field, and an explicit quote summary for exchange rate, fees, and net amount.

Funding choices shown in the interface are Bank/Card, MonCash, NatCash, Cash/Agent, and transfer from another Sezarea user. They are provider-selection options, not active merchant/POS integrations. Until an authorized consumer funding provider supplies a quote, the interface leaves the rate, fees, and amount received unconfirmed and cannot update a balance.

The intended server-controlled lifecycle is:

```text
Accumulation → payment method → authorization → canonical transaction
             → ledger balance update → receipt → Activity
```

Only a successful, verified provider result recorded through the account/ledger service may change a balance. The client amount field and provider callback alone are never authoritative. Merchant settlement, terminal, merchant wallet, and other SezaPay POS controls remain outside this flow.

## Wallet and transaction architecture

Wallet/account balances must be server-side, derived from a controlled ledger/account service, and displayed only after authenticated, authorized retrieval. The Flutter client must never treat locally stored or user-entered values as authoritative balances.

Consumer payment/transfer activity reuses the canonical Seza Payment Core transaction model where applicable: a transaction ID, idempotency key, external reference, amount/currency, canonical state, timestamps, and safe audit/evidence references. The card-program schema links card authorizations and transactions to an optional existing `payment_transactions` record rather than creating a second financial ledger.

The existing build-time backend base configuration remains product-neutral. No consumer-specific production endpoint, credential, or API key was added by this work.

## Digital-card architecture

The Card destination is a safe card-control centre, prepared for an eventual authorized issued digital card. It can display only provider-approved, masked card data and program-controlled status/controls. CVV, full PAN, raw tokens, issuer credentials, private keys, and raw provider payloads are never stored in the Flutter application or the card-readiness schema.

The payment platform provides a provider-neutral `CardProgramAdapter` boundary in `backend/payment-platform/src/cards.js` and an explicit pending adapter. It has no external transport and rejects create-card, tokenization, controls, authorization, and webhook operations until authorized integration is completed. See [card architecture](../payments/sezarea-card-architecture.md).

## Payment Core and external rails

```text
Sezarea wallet / transfers / digital card
                    ↓
            Seza Payment Core
                    ↓
              Payment Router
        ┌───────────┼────────────┐
        ↓           ↓            ↓
   PRONAP rail   Other rails  Authorized card program
```

This is an architecture boundary, not an active payment path. `PronapRail` remains disabled and requires official BRH/PRONAP onboarding. Other rails and the future card program remain `PENDING_EXTERNAL_AUTHORIZATION`; the existing production routing was not changed.

## Required external work before activation

1. Confirm consumer-account/wallet legal and regulatory model and the authorization/sponsor relationship required for the intended service.
2. Contract with and onboard an authorized issuer/program manager, tokenization provider, and network as applicable.
3. Complete security review, key/credential custody, data protection, fraud/risk controls, KYC/AML obligations, disputes, support, limits, reconciliation, UAT, certification, and production approvals.
4. Implement authenticated server-side account/card APIs, role checks, rate limits, idempotent transfer/payment commands, callback verification, reconciliation, and audit controls.
5. Map external rail/card-program semantics into Seza's canonical transaction lifecycle only from official provider documentation.
