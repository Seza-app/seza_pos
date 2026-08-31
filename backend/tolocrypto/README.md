# Tolocrypto Backend

V1 is buy Bitcoin only through a licensed on-ramp partner. Seza does not custody crypto, hold customer crypto, run an exchange, or handle KYC/AML.

## Run

```bash
cd backend/tolocrypto
npm install
npm start
```

The dev server stores pending transactions in `data/crypto_transactions.json`. Use `schema.sql` for the production `crypto_transactions` table.

## Endpoints

- `GET /health`
- `POST /api/tolocrypto/quote`
- `POST /api/tolocrypto/sessions`
- `GET /api/tolocrypto/transactions/:id`
- `POST /api/tolocrypto/webhooks/partner`

Partner KYC/on-ramp is opened through `partnerSessionUrl`. In production, replace the mock URL builder with Transak or MoonPay signed session creation.
