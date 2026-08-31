-- PRONAP readiness is rail-neutral. This migration does not provision a PRONAP
-- connection, credentials, certificates, endpoint, or participant account.
ALTER TABLE payment_transactions
  ADD COLUMN IF NOT EXISTS payment_rail TEXT,
  ADD COLUMN IF NOT EXISTS external_rail_transaction_id TEXT,
  ADD COLUMN IF NOT EXISTS customer_session_reference TEXT,
  ADD COLUMN IF NOT EXISTS provider_evidence JSONB,
  ADD COLUMN IF NOT EXISTS authorization_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS settlement_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS final_status_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS reconciliation_at TIMESTAMPTZ;

UPDATE payment_transactions
SET payment_rail = provider_code
WHERE payment_rail IS NULL;

UPDATE payment_transactions
SET external_rail_transaction_id = provider_transaction_id
WHERE external_rail_transaction_id IS NULL
  AND provider_transaction_id IS NOT NULL;

ALTER TABLE payment_ledger_entries
  ADD COLUMN IF NOT EXISTS payment_rail TEXT,
  ADD COLUMN IF NOT EXISTS external_rail_transaction_id TEXT,
  ADD COLUMN IF NOT EXISTS customer_session_reference TEXT;

UPDATE payment_ledger_entries
SET payment_rail = provider_code
WHERE payment_rail IS NULL;

UPDATE payment_ledger_entries
SET external_rail_transaction_id = provider_transaction_id
WHERE external_rail_transaction_id IS NULL
  AND provider_transaction_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS payment_transactions_external_rail_transaction_id_idx
  ON payment_transactions (payment_rail, external_rail_transaction_id)
  WHERE external_rail_transaction_id IS NOT NULL;
