CREATE TABLE IF NOT EXISTS crypto_transactions (
  id TEXT PRIMARY KEY,
  vendor_id TEXT NOT NULL,
  customer_phone TEXT,
  crypto_type TEXT NOT NULL DEFAULT 'BTC',
  fiat_amount NUMERIC NOT NULL,
  fiat_currency TEXT NOT NULL DEFAULT 'USD',
  btc_estimate NUMERIC NOT NULL,
  wallet_address TEXT NOT NULL,
  partner_name TEXT NOT NULL,
  partner_transaction_id TEXT,
  fee_seza NUMERIC NOT NULL DEFAULT 0,
  fee_partner NUMERIC NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'pending',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_crypto_transactions_vendor_id
  ON crypto_transactions (vendor_id);

CREATE INDEX IF NOT EXISTS idx_crypto_transactions_status
  ON crypto_transactions (status);
