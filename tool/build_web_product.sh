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
  airport-kiosk)
    flutter build web --release --dart-define=SEZA_ENTRY=airport_kiosk
    cp web/manifest.airport-kiosk.json build/web/manifest.json
    perl -0pi -e 's/SezaPay Merchant POS for merchant operations and payment acceptance\./Airport and travel self-service for Sezarea visitors./g; s/SezaPay Merchant POS/Sezarea Airport Kiosk/g' build/web/index.html
    ;;
  *)
    echo "Usage: $0 [sezapay|sezarea|airport-kiosk]" >&2
    exit 64
    ;;
esac
