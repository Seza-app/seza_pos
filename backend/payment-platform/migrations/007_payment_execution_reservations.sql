-- R1-DEV-001: Durable execution reservation boundary.
-- Provider invocation is prohibited until reserve_payment_execution succeeds.
CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE payment_execution_reservations (
  id UUID PRIMARY KEY,
  transaction_id UUID NOT NULL UNIQUE REFERENCES payment_transactions(id),
  merchant_id UUID NOT NULL,
  idempotency_key TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('EXECUTION_RESERVED','PROVIDER_IN_FLIGHT','SUBMISSION_UNKNOWN','COMPLETED','FAILED','RECONCILIATION_REQUIRED')),
  execution_attempt_count INTEGER NOT NULL DEFAULT 0 CHECK (execution_attempt_count >= 0),
  provider_reference TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (merchant_id, idempotency_key)
);

CREATE TABLE payment_execution_events (
  id UUID PRIMARY KEY,
  reservation_id UUID NOT NULL REFERENCES payment_execution_reservations(id),
  transaction_id UUID NOT NULL REFERENCES payment_transactions(id),
  event_type TEXT NOT NULL CHECK (event_type IN ('EXECUTION_RESERVED','PROVIDER_IN_FLIGHT','PROVIDER_REJECTED','SUBMISSION_UNKNOWN','RESULT_PERSISTED','RECONCILIATION_REQUIRED')),
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  occurred_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TRIGGER execution_events_append_only BEFORE UPDATE OR DELETE ON payment_execution_events
FOR EACH ROW EXECUTE FUNCTION prohibit_append_only_changes();

CREATE OR REPLACE FUNCTION reserve_payment_execution(
  p_transaction_id UUID,
  p_merchant_id UUID,
  p_idempotency_key TEXT
) RETURNS payment_execution_reservations LANGUAGE plpgsql AS $$
DECLARE reserved payment_execution_reservations;
BEGIN
  PERFORM 1 FROM payment_transactions
    WHERE id = p_transaction_id AND merchant_id = p_merchant_id
    FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'payment transaction is not eligible for reservation'; END IF;
  INSERT INTO payment_execution_reservations (id, transaction_id, merchant_id, idempotency_key, status)
    VALUES (gen_random_uuid(), p_transaction_id, p_merchant_id, p_idempotency_key, 'EXECUTION_RESERVED')
    ON CONFLICT (transaction_id) DO NOTHING RETURNING * INTO reserved;
  IF reserved.id IS NULL THEN RAISE EXCEPTION 'execution reservation already exists for transaction %', p_transaction_id USING ERRCODE = 'unique_violation'; END IF;
  INSERT INTO payment_execution_events (id, reservation_id, transaction_id, event_type)
    VALUES (gen_random_uuid(), reserved.id, p_transaction_id, 'EXECUTION_RESERVED');
  RETURN reserved;
END;
$$;

CREATE OR REPLACE FUNCTION persist_payment_execution_result(
  p_reservation_id UUID,
  p_provider_reference TEXT,
  p_payment_status TEXT,
  p_result JSONB
) RETURNS payment_execution_reservations LANGUAGE plpgsql AS $$
DECLARE reserved payment_execution_reservations;
BEGIN
  SELECT * INTO reserved FROM payment_execution_reservations WHERE id = p_reservation_id FOR UPDATE;
  IF NOT FOUND OR reserved.status <> 'EXECUTION_RESERVED' THEN
    RAISE EXCEPTION 'reservation is not eligible for result persistence' USING ERRCODE = 'check_violation';
  END IF;
  IF p_payment_status NOT IN ('AUTHORIZED','DECLINED','FAILED') THEN
    RAISE EXCEPTION 'invalid payment result status' USING ERRCODE = 'check_violation';
  END IF;
  UPDATE payment_transactions
    SET status = p_payment_status,
        provider_transaction_id = p_provider_reference,
        updated_at = now()
    WHERE id = reserved.transaction_id AND status = 'AUTHORIZATION_PENDING';
  IF NOT FOUND THEN RAISE EXCEPTION 'payment is not in AUTHORIZATION_PENDING' USING ERRCODE = 'check_violation'; END IF;
  UPDATE payment_execution_reservations
    SET status = CASE WHEN p_payment_status = 'AUTHORIZED' THEN 'COMPLETED' ELSE 'FAILED' END,
        provider_reference = p_provider_reference,
        execution_attempt_count = execution_attempt_count + 1,
        updated_at = now()
    WHERE id = reserved.id
    RETURNING * INTO reserved;
  INSERT INTO payment_execution_events (id, reservation_id, transaction_id, event_type, metadata)
    VALUES (gen_random_uuid(), reserved.id, reserved.transaction_id, 'RESULT_PERSISTED', p_result || jsonb_build_object('paymentStatus', p_payment_status, 'providerReference', p_provider_reference));
  RETURN reserved;
END;
$$;
