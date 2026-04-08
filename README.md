# Seza POS

This repository contains:
- A Flutter POS app
- A Node.js electronic receipts API
- Standalone web utility pages

## Folder Structure

```text
seza_pos/
  android/ ios/ linux/ macos/ windows/ web/ test/   # Flutter platform/app folders
  lib/                                               # Flutter Dart source
  assets/                                            # Flutter assets
  backend/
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

Receipts API:

```bash
npm install
npm run receipts:api
```

API details:
- `backend/receipts-api/README.md`
