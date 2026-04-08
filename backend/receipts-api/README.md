# Electronic Receipts API

## Run locally

```bash
npm run receipts:api
```

Server defaults:
- `HOST=0.0.0.0`
- `PORT=8080`
- `PUBLIC_BASE_URL=http://localhost:8080`
- `RECEIPTS_FILE=backend/receipts-api/data/electronic_receipts.json`

## Endpoints

- `POST /api/electronic-receipts`
  - Body (JSON): `txnId` required, plus receipt fields.
- `GET /api/electronic-receipts/:txnId`
  - Returns stored receipt JSON.
- `GET /electronic-receipt?txnId=...`
  - Returns an HTML electronic receipt page.
- `GET /health`

## Deploy notes

Set `PUBLIC_BASE_URL` to your cloud URL, for example:
- `https://api.seza.cash`

In Flutter build, set:
- `--dart-define=RECEIPT_CLOUD_HOST=api.seza.cash`
