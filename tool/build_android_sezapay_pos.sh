#!/bin/sh
# The Android POS artifact must never use the default Sezarea consumer root.
set -eu

api_define=""
if [ -n "${SEZA_API_BASE_URL:-}" ]; then
  api_define="--dart-define=SEZA_API_BASE_URL=$SEZA_API_BASE_URL"
fi

exec flutter build apk --debug --dart-define=SEZA_PRODUCT=sezapay $api_define
