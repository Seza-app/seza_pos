-- PostgreSQL foundation. Ledger and audit tables are append-only by policy and trigger.
CREATE TABLE payment_transactions (
  id UUID PRIMARY KEY,
  merchant_id UUID NOT NULL,
  terminal_id UUID NOT NULL,
  customer_reference TEXT,
  provider_code TEXT NOT NULL,
  provider_transaction_id TEXT,
  currency CHAR(3) NOT NULL CHECK (currency IN ('HTG', 'USD')),
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  fee_minor BIGINT NOT NULL DEFAULT 0 CHECK (fee_minor >= 0 AND fee_minor <= amount_minor),
  net_amount_minor BIGINT NOT NULL,
  status TEXT NOT NULL,
  acceptance_state TEXT NOT NULL CHECK (acceptance_state IN ('LOCAL_ACCEPTED', 'SERVER_CONFIRMED', 'SETTLED')),
  settlement_status TEXT NOT NULL,
  reconciliation_status TEXT NOT NULL DEFAULT 'UNKNOWN',
  idempotency_key TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (merchant_id, idempotency_key)
);

CREATE TABLE payment_ledger_entries (
  id UUID PRIMARY KEY,
  transaction_id UUID NOT NULL REFERENCES payment_transactions(id),
  merchant_id UUID NOT NULL,
  terminal_id UUID NOT NULL,
  provider_code TEXT NOT NULL,
  provider_transaction_id TEXT,
  currency CHAR(3) NOT NULL,
  amount_minor BIGINT NOT NULL,
  fee_minor BIGINT NOT NULL,
  net_amount_minor BIGINT NOT NULL,
  status TEXT NOT NULL,
  settlement_status TEXT NOT NULL,
  reconciliation_status TEXT NOT NULL,
  idempotency_key TEXT NOT NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE payment_audit_log (
  id UUID PRIMARY KEY,
  transaction_id UUID REFERENCES payment_transactions(id),
  action TEXT NOT NULL,
  actor TEXT NOT NULL,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE reconciliation_results (
  id UUID PRIMARY KEY,
  transaction_id UUID REFERENCES payment_transactions(id),
  provider_transaction_id TEXT,
  status TEXT NOT NULL CHECK (status IN ('MATCHED', 'MISSING_PROVIDER', 'MISSING_LEDGER', 'AMOUNT_MISMATCH', 'DUPLICATE', 'UNKNOWN', 'MANUAL_REVIEW')),
  trace JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE FUNCTION prohibit_append_only_changes() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'append-only table'; END; $$;
CREATE TRIGGER ledger_append_only BEFORE UPDATE OR DELETE ON payment_ledger_entries FOR EACH ROW EXECUTE FUNCTION prohibit_append_only_changes();
CREATE TRIGGER audit_append_only BEFORE UPDATE OR DELETE ON payment_audit_log FOR EACH ROW EXECUTE FUNCTION prohibit_append_only_changes();
