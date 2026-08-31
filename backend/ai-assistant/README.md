# SezaPay AI Assistant (MVP)

Node.js + Express backend that proxies requests to OpenAI and keeps the API key off the Flutter client.

## Setup

```bash
cd backend/ai-assistant
npm install
cp ../../.env.example ../../.env
```

Update the repo root `.env` with your `OPENAI_API_KEY` and allowed origins.

## Run

```bash
npm start
```

Server will listen on `AI_ASSISTANT_PORT` or `PORT` (default `8787`).

## Endpoint

`POST /ai/merchant-assistant`

**Request JSON**

```json
{
  "question": "How much did I sell today?",
  "resellerId": "SEZA-123",
  "merchantId": "MERCHANT-001",
  "language": "fr",
  "locale": "fr-HT",
  "previousResponseId": "resp_123"
}
```

**Response JSON**

```json
{
  "ok": true,
  "answer": "Vous avez vendu 0.00 HTG aujourd'hui sur 0 transactions.",
  "responseId": "resp_456",
  "structured": {
    "answer": "Vous avez vendu 0.00 HTG aujourd'hui sur 0 transactions."
  },
  "data": {
    "language": "fr",
    "salesSummary": {
      "totalSalesHTG": 0,
      "transactionsCount": 0,
      "currency": "HTG",
      "periodStart": "2026-03-17T00:00:00.000Z",
      "periodEnd": "2026-03-18T00:00:00.000Z",
      "source": "fallback"
    },
    "model": "gpt-5-mini"
  }
}
```

## Sales data source (MVP)

This sample uses `SALES_DATA_FILE` if provided. The file can be a JSON array or an object with `sales`, `transactions`, or `items` arrays. Each entry can include:

- `amountHTG` / `amount` / `total`
- `createdAt` / `created_at` / `timestamp`
- `resellerId` / `merchantId`

If `SALES_DATA_FILE` is not set, it tries `RECEIPTS_FILE` (defaults to `backend/receipts-api/data/electronic_receipts.json`). If that file is missing, it falls back to `SALES_TOTAL_TODAY` and `SALES_TX_COUNT` from `.env`.

Replace `loadMerchantSalesSummary()` in `server.js` with your real database query or internal API call.

## Language support

Supported: `ht`, `fr`, `en`. The backend picks `language`, then `locale`, then `Accept-Language` header.

## Structured outputs + conversation memory

By default the backend requests JSON outputs from the model and returns:

- `structured`: parsed JSON `{ "answer": "..." }`
- `responseId`: pass this as `previousResponseId` in the next call to keep conversation context

Set `AI_RESPONSE_FORMAT=json_object` to use JSON mode without schema enforcement, or `AI_RESPONSE_FORMAT=text` to disable structured output.

## Security notes

- Keep your OpenAI API key on the server only.
- Add authentication (JWT or API key) before production use.
- Consider rate limiting and request logging.
