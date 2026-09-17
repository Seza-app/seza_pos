# Seza products

This repository contains:
- A Flutter Sezarea consumer app (the default build)
- A separate SezaPay merchant/reseller POS selected explicitly with
  `SEZA_PRODUCT=sezapay`
- A Node.js electronic receipts API
- Standalone web utility pages

## Folder Structure

```text
seza_pos/
  android/ ios/ linux/ macos/ windows/ web/ test/   # Flutter platform/app folders
  lib/                                               # Flutter Dart source
  assets/                                            # Flutter assets
  backend/
    payment-platform/                                  # National payment orchestration foundation
    receipts-api/                                    # Node receipts API
    legacy/                                          # Legacy PHP page(s)
  scripts/                                           # Utility shell scripts
  web/pages/                                         # Standalone HTML utility pages
  bind.html                                          # Backward-compatible redirect stub
  reseller_sat.html                                  # Backward-compatible redirect stub
```

## Run

Flutter app:

```bash
flutter pub get
flutter run
```

SezaPay merchant POS:

```bash
flutter run --dart-define=SEZA_PRODUCT=sezapay
./tool/build_android_sezapay_pos.sh
```

Web/PWA product builds:

```bash
./tool/build_web_product.sh sezapay
./tool/build_web_product.sh sezarea
./tool/build_web_product.sh airport-kiosk
```

Receipts API:

```bash
npm install
npm run receipts:api
```

API details:
- `backend/receipts-api/README.md`
- `docs/SEZAPAY_NATIONAL_PAYMENT_INFRASTRUCTURE.md`
- `docs/PRODUCT_ARCHITECTURE.md`
