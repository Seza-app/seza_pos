# SezaOS integration architecture

SezaOS is embedded in the SezaPay POS application (`com.sezapay.pos`). The
deprecated standalone shell is not part of the production runtime.

## Runtime flow

1. The reseller signs in through `POST /api/auth/login` and receives a scoped
   reseller session token.
2. The app binds SezaOS to that authenticated session with
   `POST /api/sezaos/bootstrap`. A stable terminal ID is generated once and
   stored in secure storage.
3. The backend verifies the session/reseller boundary, registers the terminal,
   and returns merchant status, device status, compliance expiry, minimum app
   version, trusted time, offline grace, and policy version.
4. Those policy facts are stored in secure storage. SezaOS evaluates them with
   the local encrypted-journal, hardware, permission, and app-version checks.
5. Payment entry points call `requireSezaOsPaymentReady` before creating a
   transaction. The login page is never covered by the readiness blocker.
6. Payment state transitions are appended to the SQLCipher journal as a
   tamper-evident hash chain.
7. The outbox posts unsynchronized events to `POST /api/sezaos/events` after
   each transition and every minute. The backend validates session ownership,
   terminal ownership, sequence uniqueness, chain ancestry, field limits, and
   entry-hash idempotency before acknowledging hashes.
8. Logout stops the outbox and removes the in-memory authenticated binding.

## Trust boundaries

- The reseller session token is required for bootstrap and journal upload.
- A terminal cannot move between reseller accounts.
- Journal batches are all-or-nothing and accept at most 100 events.
- Duplicate entry hashes are accepted only when every immutable event field
  matches the stored record.
- PINs, admin keys, session tokens, and the local SQLCipher key are never
  included in journal events.
- `authenticated-terminal-v1` is an application enrollment policy. It does not
  claim PCI PTS or hardware-vendor certification; hardware and permission
  checks remain separate local readiness controls.

## Operations

Read-only administration endpoints:

- `GET /api/admin/sezaos/terminals`
- `GET /api/admin/sezaos/events`

Policy defaults can be overridden with `SEZAOS_MINIMUM_APP_VERSION`,
`SEZAOS_OFFLINE_GRACE_HOURS`, `SEZAOS_COMPLIANCE_DAYS`, and
`SEZAOS_POLICY_VERSION`.
