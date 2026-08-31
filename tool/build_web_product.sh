#!/bin/sh
set -eu

product="${1:-sezarea}"

case "$product" in
  sezapay)
    flutter build web --release --dart-define=SEZA_PRODUCT=sezapay
    ;;
  sezarea)
    flutter build web --release --dart-define=SEZA_PRODUCT=sezarea
    cp web/manifest.sezarea.json build/web/manifest.json
    perl -0pi -e 's/SezaPay Merchant POS for merchant operations and payment acceptance\./Personal payments, wallet access, and transaction history for consumers./g; s/SezaPay Merchant POS/Sezarea/g' build/web/index.html
    ;;
  *)
    echo "Usage: $0 [sezapay|sezarea]" >&2
    exit 64
    ;;
esac
