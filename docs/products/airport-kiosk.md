# Sezarea Kiosk

## Product boundary

The Airport Kiosk is a web-only Sezarea tourism and airport self-service channel. It is separate from the Sezarea consumer application and does not add mobile card-provisioning controls to Sezarea. Flight Status remains an aviation-information integration, while eSIM and Top Up retain their existing kiosk checkout routes. SezaPay remains the merchant POS and is not used as kiosk branding.

The home header follows the airport-runway reference layout with responsive live Flutter text, Port-au-Prince weather, local time/date panels, and an airport-location control over a text-free photographic background. Current weather is retrieved from the Open-Meteo forecast API; failure leaves an explicit unavailable state rather than retaining stale or fabricated conditions. The header displays Open-Meteo attribution. Browser location is requested only when the traveler taps the control, unless permission was already granted; the coordinates are used in memory only to identify the nearest supported Haitian airport.

Below the header, three large photographic service cards preserve the existing Flight Status, eSIM, and Top Up routes. A responsive Discover Haiti banner and help/security/receipt utility row complete the kiosk travel-hub layout.

Flight Status opens a Sezarea Kiosk flight board backed by the existing
`backend/airport-connect` service. The board defaults to Port-au-Prince and
supports Haitian airport selection, arrivals/departures, date and flight-number
filters, manual refresh, one-minute refresh, route, airline, scheduled/actual
time, terminal, gate, and normalized status. Provider or mock state is shown
transparently. Merchant sales-mode controls and SezaPay branding are not part of
the kiosk flight board.

## Idle screen saver

The kiosk starts in a full-screen SEZAREA KIOSK tourism presentation. Touching or pressing a key opens the existing kiosk home immediately. After 45 seconds without pointer or keyboard activity on the home screen, it returns to the presentation and restarts the playlist cleanly.

Screen-saver content is configured in `lib/kiosk/sezarea_kiosk_screensaver_content.dart`, separately from the generic renderer. Each scene supplies an asset, destination, message, alignment, and motion direction. The renderer preloads the current and next images, uses cross-fades and low-cost transform animation, and disables cinematic motion when reduced motion is enabled.

## Apple Pay and Google Pay

Apple Pay and Google Pay remain eligible checkout methods, but they are not advertised as actions on the kiosk home because no service, amount, or authorized checkout session exists at that point.

The required lifecycle is:

```text
eSIM / Top Up selection → service details and amount
                        → server-created checkout transaction
                        → provider/browser eligibility check
                        → Apple Pay or Google Pay wallet sheet / secure QR handoff
                        → provider-confirmed payment
                        → service fulfillment and receipt
```

On a shared kiosk, wallet credentials must never be entered, stored, logged, or cached. When direct browser wallet eligibility is unavailable, the authorized provider should hand the checkout to the traveler’s personal device through a short-lived secure QR/session. The kiosk must not mark payment successful until the backend verifies the provider result.

Wallet controls must appear only after the corresponding checkout provider and merchant-domain requirements are active and a transaction has been created. The kiosk does not fabricate a wallet session or alter the existing Flight Status, eSIM, or Top Up integrations.
