#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   ./ding_ht_test.sh 50936603711
#   ./ding_ht_test.sh 50936603711 HT_NM_TopUp 1.00 false   # (msisdn, sku, sendValue, validateOnly)

MSISDN="${1:-}"
SKU="${2:-HT_NM_TopUp}"          # Natcom Haiti top-up (from your portal screenshot/table)
SEND_VALUE="${3:-1.00}"          # USD value to send (many Ding products are USD-based)
VALIDATE_ONLY="${4:-true}"       # true = test/validate; false = real topup

if [[ -z "$MSISDN" ]]; then
  echo "❌ Missing MSISDN. Example: ./ding_ht_test.sh 50936603711"
  exit 1
fi

# Load from env (.env or exported)
: "${DING_CLIENT_ID:?Missing DING_CLIENT_ID}"
: "${DING_CLIENT_SECRET:?Missing DING_CLIENT_SECRET}"
: "${DING_IDP_URL:=https://idp.ding.com/connect/token}"
: "${DING_API_BASE:=https://api.dingconnect.com/api/V1}"

echo "== Config =="
echo "DING_IDP_URL=$DING_IDP_URL"
echo "DING_API_BASE=$DING_API_BASE"
echo "MSISDN=$MSISDN"
echo "SKU=$SKU"
echo "SEND_VALUE=$SEND_VALUE"
echo "VALIDATE_ONLY=$VALIDATE_ONLY"
echo

echo "== Get OAuth token =="
TOKEN_JSON="$(curl -sS "$DING_IDP_URL" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode "grant_type=client_credentials" \
  --data-urlencode "client_id=$DING_CLIENT_ID" \
  --data-urlencode "client_secret=$DING_CLIENT_SECRET"
)"
ACCESS_TOKEN="$(echo "$TOKEN_JSON" | jq -r '.access_token // empty')"
if [[ -z "$ACCESS_TOKEN" ]]; then
  echo "❌ Token failed:"
  echo "$TOKEN_JSON" | jq
  exit 1
fi
echo "✅ token ok"
echo

auth_hdr=(-H "Authorization: Bearer $ACCESS_TOKEN" -H "Accept: application/json")

echo "== GetProducts?countryIsos=HT =="
PROD_JSON="$(curl -sS "$DING_API_BASE/GetProducts?countryIsos=HT" "${auth_hdr[@]}")"
echo "$PROD_JSON" | jq '{ResultCode, ProductsCount, ErrorCodes}'
echo

echo "== If ProductsCount=0, try GetProducts (no filter) and grep HT_ =="
ALL_JSON="$(curl -sS "$DING_API_BASE/GetProducts" "${auth_hdr[@]}")"
echo "$ALL_JSON" | jq '{ResultCode, ProductsCount, ErrorCodes}'
echo

echo "== Sample: find products whose SkuCode contains HT (safe fields) =="
echo "$ALL_JSON" | jq -r '
  (.Products // [])
  | map(select((.SkuCode // "") | test("^HT_")))
  | .[0:20]
  | map({SkuCode, Name, CountryIso, MinSendValue, MaxSendValue, SendCurrencyIso, OperatorName})
'
echo

echo "== GetAccountLookup on number (Digicel/Natcom detection) =="
LOOKUP_JSON="$(curl -sS "$DING_API_BASE/GetAccountLookup?accountNumber=$MSISDN" "${auth_hdr[@]}")"
echo "$LOOKUP_JSON" | jq
echo

echo "== (Optional) SendTransfer using SkuCode =="
REQ_BODY="$(jq -n \
  --arg sku "$SKU" \
  --arg acc "$MSISDN" \
  --arg ref "SEZA-$(date +%s)" \
  --argjson validate "$VALIDATE_ONLY" \
  --arg sendValue "$SEND_VALUE" \
  '{
    SkuCode: $sku,
    AccountNumber: $acc,
    DistributorRef: $ref,
    SendValue: ($sendValue|tonumber),
    ValidateOnly: $validate
  }'
)"

echo "$REQ_BODY" | jq
echo

SEND_JSON="$(curl -sS "$DING_API_BASE/SendTransfer" \
  -H "Content-Type: application/json" \
  "${auth_hdr[@]}" \
  -d "$REQ_BODY"
)"
echo "$SEND_JSON" | jq
echo

echo "✅ done"
