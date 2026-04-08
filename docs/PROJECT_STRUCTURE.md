# Project Structure

This repo is organized into functional areas:

- `lib/`, `assets/`, `android/`, `ios/`, `linux/`, `macos/`, `windows/`, `web/`, `test/`
  - Flutter app and platform targets.
- `backend/receipts-api/`
  - Node.js Electronic Receipts API (`npm run receipts:api`).
- `backend/legacy/`
  - Legacy backend pages (PHP).
- `scripts/`
  - Operational/test shell scripts.
- `web/pages/`
  - Standalone static HTML pages.

Compatibility entry files kept at repo root:

- `bind.html` -> redirects to `web/pages/bind.html`
- `reseller_sat.html` -> redirects to `web/pages/reseller_sat.html`
