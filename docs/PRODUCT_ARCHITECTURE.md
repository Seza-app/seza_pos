# Seza product architecture

## BRH/PRONAP review context

For BRH/PRONAP discussion materials, start with the [controlled submission pack](payments/BRH_PRONAP_SUBMISSION_PACK.md). This architecture is product-boundary evidence only: it does not claim regulatory authorization, PRONAP connectivity, or production readiness.

## Canonical rule

- **SezaPay** is the merchant-facing product: merchant wallet, POS,
  transactions, compliance, settlement, merchant activity, support, recovery,
  and reseller operations.
- **Sezarea** is the public, consumer-facing product: customer payment,
  personal wallet, transaction history, payment requests, and consumer
  support.

Shared services, APIs, provider adapters, and payment infrastructure remain
product-neutral. Product identity must not be inferred from shared endpoint,
package, or database names.

## Flutter builds

The default Flutter build launches the public Sezarea consumer app:

```bash
flutter run
```

The SezaPay merchant POS is selected explicitly and is never the fallback:

```bash
flutter run --dart-define=SEZA_PRODUCT=sezapay
```

The Sezarea entry does not start SezaOS merchant services and does not expose
merchant login, POS, settlement, compliance, terminal, or reseller screens.

For production web/PWA artifacts, use the product build wrapper so the static
HTML and manifest match the selected app:

```bash
./tool/build_web_product.sh sezapay
./tool/build_web_product.sh sezarea
```
