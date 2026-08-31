-- Digital-card programme readiness. This is additive and stores no full PAN,
-- CVV, private key, authentication secret, or raw token. It does not onboard
-- an issuer, program manager, network, tokenization provider, or wallet rail.

CREATE TABLE IF NOT EXISTS card_programs (
  id UUID PRIMARY KEY,
  program_code TEXT NOT NULL UNIQUE,
  display_name TEXT NOT NULL,
  integration_status TEXT NOT NULL CHECK (integration_status IN ('PENDING_EXTERNAL_AUTHORIZATION', 'UAT', 'ACTIVE', 'SUSPENDED', 'RETIRED')),
  issuer_adapter_code TEXT,
  tokenization_adapter_code TEXT,
  network_adapter_code TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS cardholders (
  id UUID PRIMARY KEY,
  customer_reference TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL CHECK (status IN ('PENDING_VERIFICATION', 'ACTIVE', 'SUSPENDED', 'CLOSED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS card_accounts (
  id UUID PRIMARY KEY,
  card_program_id UUID NOT NULL REFERENCES card_programs(id),
  cardholder_id UUID NOT NULL REFERENCES cardholders(id),
  payment_account_reference TEXT NOT NULL,
  currency CHAR(3) NOT NULL CHECK (currency IN ('HTG', 'USD')),
  status TEXT NOT NULL CHECK (status IN ('PENDING', 'ACTIVE', 'SUSPENDED', 'CLOSED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (card_program_id, cardholder_id, payment_account_reference, currency)
);

CREATE TABLE IF NOT EXISTS cards (
  id UUID PRIMARY KEY,
  card_account_id UUID NOT NULL REFERENCES card_accounts(id),
  external_card_reference TEXT,
  -- Masked display value only (for example, •••• •••• •••• 1234); never full PAN/CVV.
  masked_pan TEXT,
  last_four CHAR(4),
  expiration_month SMALLINT CHECK (expiration_month BETWEEN 1 AND 12),
  expiration_year SMALLINT CHECK (expiration_year BETWEEN 2000 AND 9999),
  status TEXT NOT NULL CHECK (status IN ('PENDING_PROGRAM', 'ACTIVE', 'FROZEN', 'REPLACED', 'EXPIRED', 'CLOSED')),
  online_payments_enabled BOOLEAN NOT NULL DEFAULT false,
  offline_payments_enabled BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (external_card_reference)
);

CREATE TABLE IF NOT EXISTS card_tokens (
  id UUID PRIMARY KEY,
  card_id UUID NOT NULL REFERENCES cards(id),
  token_provider_reference TEXT NOT NULL,
  token_type TEXT NOT NULL CHECK (token_type IN ('NETWORK', 'DEVICE', 'MERCHANT')),
  status TEXT NOT NULL CHECK (status IN ('PENDING', 'ACTIVE', 'SUSPENDED', 'DELETED')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (token_provider_reference)
);

CREATE TABLE IF NOT EXISTS card_spending_limits (
  id UUID PRIMARY KEY,
  card_id UUID NOT NULL REFERENCES cards(id),
  limit_type TEXT NOT NULL CHECK (limit_type IN ('PER_TRANSACTION', 'DAILY', 'MONTHLY')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor >= 0),
  currency CHAR(3) NOT NULL CHECK (currency IN ('HTG', 'USD')),
  enabled BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (card_id, limit_type, currency)
);

CREATE TABLE IF NOT EXISTS card_authorizations (
  id UUID PRIMARY KEY,
  card_id UUID NOT NULL REFERENCES cards(id),
  payment_transaction_id UUID REFERENCES payment_transactions(id),
  external_authorization_reference TEXT,
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  currency CHAR(3) NOT NULL CHECK (currency IN ('HTG', 'USD')),
  status TEXT NOT NULL CHECK (status IN ('PENDING', 'APPROVED', 'DECLINED', 'REVERSED', 'EXPIRED')),
  evidence JSONB NOT NULL DEFAULT '{}'::jsonb,
  authorized_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (external_authorization_reference)
);

CREATE TABLE IF NOT EXISTS card_transactions (
  id UUID PRIMARY KEY,
  card_id UUID NOT NULL REFERENCES cards(id),
  card_authorization_id UUID REFERENCES card_authorizations(id),
  payment_transaction_id UUID REFERENCES payment_transactions(id),
  external_transaction_reference TEXT,
  transaction_type TEXT NOT NULL CHECK (transaction_type IN ('AUTHORIZATION', 'PAYMENT', 'REFUND', 'REVERSAL', 'SETTLEMENT', 'RECONCILIATION')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  currency CHAR(3) NOT NULL CHECK (currency IN ('HTG', 'USD')),
  status TEXT NOT NULL,
  evidence JSONB NOT NULL DEFAULT '{}'::jsonb,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (external_transaction_reference)
);

CREATE TABLE IF NOT EXISTS card_audit_log (
  id UUID PRIMARY KEY,
  card_id UUID REFERENCES cards(id),
  action TEXT NOT NULL,
  actor TEXT NOT NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS card_accounts_cardholder_idx ON card_accounts (cardholder_id);
CREATE INDEX IF NOT EXISTS cards_account_status_idx ON cards (card_account_id, status);
CREATE INDEX IF NOT EXISTS card_authorizations_card_status_idx ON card_authorizations (card_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS card_transactions_card_occurred_idx ON card_transactions (card_id, occurred_at DESC);
CREATE TRIGGER card_audit_append_only BEFORE UPDATE OR DELETE ON card_audit_log FOR EACH ROW EXECUTE FUNCTION prohibit_append_only_changes();
