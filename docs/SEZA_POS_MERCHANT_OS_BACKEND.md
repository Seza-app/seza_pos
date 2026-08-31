# Seza POS Merchant OS Backend Contract

Seza POS is the merchant operating system. MonCash and Natcash are external funding or payment rails only.

## MVP Scope

Vendors install three separate apps:

- MonCash
- Natcash
- Seza POS

Seza POS must not modify, embed, automate, or fake MonCash/Natcash. Those apps remain the real payment apps. Seza POS is the merchant monitoring, receipt, dashboard, fee tracking, and printer layer.

Primary MVP flow:

1. Vendor taps `Open MonCash App` or `Open Natcash App` in Seza POS.
2. Seza checks whether the real wallet app is installed and launches it.
3. Vendor completes the transaction inside MonCash or Natcash.
4. Vendor returns to Seza POS.
5. Vendor taps `Record MonCash Payment` or `Record Natcash Payment`.
6. Vendor enters amount, customer phone, reference ID, payment method, transaction type, and notes.
7. Seza calculates platform fee.
8. Seza saves the transaction to the backend ledger.
9. Seza generates the receipt.
10. Seza prints, shares, or saves the receipt.
11. Dashboard updates today sales, profit, fees, and history.

UX rule: Seza should feel like one smooth POS system even though MonCash and Natcash are separate wallet apps. Do not reduce Seza to an app launcher.

Android rule: use package-specific visibility in `AndroidManifest.xml` under `<queries>` before checking or launching MonCash/Natcash. Do not request `QUERY_ALL_PACKAGES` for this MVP.

## External Wallet Recording

`POST /api/pos/external-payments/record`

Fallback aliases currently called by the mobile app:

- `POST /api/reseller/external-payments`
- `POST /api/ledger/external-payment`

Request:

```json
{
  "resellerId": "vendor-id",
  "agentName": "Agent Name",
  "paymentMethod": "moncash",
  "amountHTG": 500,
  "customerPhone": "509XXXXXXXX",
  "referenceId": "EXTERNAL_REFERENCE",
  "saleType": "topup",
  "platformFeeHTG": 10,
  "feeRate": 0.02
}
```

Server responsibilities:

- Validate duplicate `referenceId` per `paymentMethod`.
- Write immutable transaction ledger rows.
- Deduct `platformFeeHTG` from the vendor wallet/internal balance.
- Record gross sale, platform fee, vendor net, method, customer, and reference.
- Generate or persist the receipt payload.
- Return updated wallet balance for dashboard refresh.
- Include the transaction in admin reconciliation reports.

Response:

```json
{
  "ok": true,
  "txnId": "seza-txn-id",
  "walletBalanceHTG": 2490,
  "platformFeeHTG": 10
}
```

## Seza-Controlled Sales

Topup and data sales remain Seza-controlled provider flows:

- POS collects or records payment.
- Backend routes provider transaction through Reloadly or Ding.
- Backend confirms provider success.
- Backend deducts vendor wallet/provider cost.
- Backend records commission and fee.
- POS prints/shares/saves the Seza receipt.

## Airalo Credentials

Seza POS must use the same backend Airalo credential already used by the Seza app. Keep the credential server-side only:

- Canonical env keys: `AIRALO_CLIENT_ID`, `AIRALO_CLIENT_SECRET`, `AIRALO_API_BASE`, `AIRALO_DEFAULT_LANG`.
- Optional aliases: `SEZA_APP_AIRALO_CLIENT_ID`, `SEZA_APP_AIRALO_CLIENT_SECRET`, `SEZA_POS_AIRALO_CLIENT_ID`, `SEZA_POS_AIRALO_CLIENT_SECRET`.
- Flutter must call Seza backend endpoints such as `/api/esim/airalo/packages` and `/api/esim/airalo/orders`.
- Do not ship Airalo client secrets in the APK, web app, or admin HTML.

## Reconciliation

Admin reporting should group by:

- Provider: Reloadly, Ding, Airalo.
- External rail: MonCash, Natcash.
- Transaction type: topup, data, eSIM, external payment, wallet funding.
- Ledger movement: vendor debit, vendor credit, platform fee, commission.
