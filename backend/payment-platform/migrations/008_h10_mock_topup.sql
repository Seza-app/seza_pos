-- H10 is a TEST-only synthetic rail. It has no provider transport or settlement.
CREATE TABLE h10_mock_topup_results (
  transaction_id UUID PRIMARY KEY REFERENCES payment_transactions(id),
  scenario TEXT NOT NULL CHECK (scenario IN ('SUCCESS','SIMULATED_ERROR')),
  test_only BOOLEAN NOT NULL DEFAULT true CHECK (test_only),
  environment TEXT NOT NULL CHECK (environment = 'TEST'),
  provider TEXT NOT NULL CHECK (provider = 'H10_MOCK_TOPUP'),
  external_provider_called BOOLEAN NOT NULL DEFAULT false CHECK (NOT external_provider_called),
  settlement_reference TEXT NULL CHECK (settlement_reference IS NULL),
  simulated_execution_count INTEGER NOT NULL DEFAULT 1 CHECK (simulated_execution_count = 1),
  result JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- Same-key callers serialize here. The durable payment_idempotency_keys row is
-- the authority; no process-local lifecycle or idempotency state is used.
CREATE OR REPLACE FUNCTION execute_h10_mock_topup(
  p_merchant_id UUID, p_terminal_id UUID, p_customer_reference TEXT,
  p_idempotency_key TEXT, p_request_fingerprint TEXT, p_amount_minor BIGINT,
  p_scenario TEXT
) RETURNS JSONB LANGUAGE plpgsql AS $$
DECLARE
  v_transaction_id UUID; v_reservation_id UUID; v_existing_fingerprint TEXT;
  v_status TEXT; v_result JSONB; v_now TIMESTAMPTZ := now();
BEGIN
  IF p_idempotency_key IS NULL OR btrim(p_idempotency_key) = '' THEN RAISE EXCEPTION 'idempotency key is required' USING ERRCODE = 'check_violation'; END IF;
  IF p_amount_minor IS NULL OR p_amount_minor <= 0 THEN RAISE EXCEPTION 'positive HTG amount is required' USING ERRCODE = 'check_violation'; END IF;
  IF p_scenario NOT IN ('SUCCESS', 'SIMULATED_ERROR') THEN RAISE EXCEPTION 'unsupported H10 scenario' USING ERRCODE = 'check_violation'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(p_merchant_id::text || ':' || p_idempotency_key, 0));
  SELECT transaction_id, request_fingerprint INTO v_transaction_id, v_existing_fingerprint FROM payment_idempotency_keys WHERE merchant_id = p_merchant_id AND idempotency_key = p_idempotency_key;
  IF FOUND THEN
    IF v_existing_fingerprint <> p_request_fingerprint THEN RAISE EXCEPTION 'idempotency key was already used with different H10 data' USING ERRCODE = 'unique_violation'; END IF;
    SELECT result INTO v_result FROM h10_mock_topup_results WHERE transaction_id = v_transaction_id;
    IF v_result IS NULL THEN RAISE EXCEPTION 'H10 operation is incomplete; retry is required' USING ERRCODE = 'serialization_failure'; END IF;
    RETURN v_result || jsonb_build_object('replayed', true);
  END IF;
  v_transaction_id := gen_random_uuid(); v_reservation_id := gen_random_uuid();
  v_status := CASE WHEN p_scenario = 'SUCCESS' THEN 'SIMULATED_SUCCESS' ELSE 'SIMULATED_ERROR' END;
  v_result := jsonb_build_object('testOnly', true, 'environment', 'TEST', 'provider', 'H10_MOCK_TOPUP', 'external_provider_called', false, 'settlement_reference', NULL, 'transaction_id', v_transaction_id::text, 'reservation_id', v_reservation_id::text, 'scenario', p_scenario, 'final_status', v_status, 'execution_status', CASE WHEN p_scenario = 'SUCCESS' THEN 'COMPLETED' ELSE 'FAILED' END, 'replayed', false);
  INSERT INTO payment_transactions (id, merchant_id, terminal_id, customer_reference, provider_code, currency, amount_minor, fee_minor, net_amount_minor, status, acceptance_state, settlement_status, reconciliation_status, idempotency_key, payment_method, created_at, updated_at)
    VALUES (v_transaction_id, p_merchant_id, p_terminal_id, p_customer_reference, 'H10_MOCK_TOPUP', 'HTG', p_amount_minor, 0, p_amount_minor, 'AUTHORIZATION_PENDING', 'SERVER_CONFIRMED', 'NOT_STARTED', 'NOT_APPLICABLE', p_idempotency_key, 'H10_MOCK_TOPUP', v_now, v_now);
  INSERT INTO payment_idempotency_keys (merchant_id, idempotency_key, request_fingerprint, transaction_id) VALUES (p_merchant_id, p_idempotency_key, p_request_fingerprint, v_transaction_id);
  INSERT INTO payment_ledger_entries (id, transaction_id, merchant_id, terminal_id, provider_code, currency, amount_minor, fee_minor, net_amount_minor, status, settlement_status, reconciliation_status, idempotency_key, metadata, occurred_at)
    VALUES (gen_random_uuid(), v_transaction_id, p_merchant_id, p_terminal_id, 'H10_MOCK_TOPUP', 'HTG', p_amount_minor, 0, p_amount_minor, 'AUTHORIZATION_PENDING', 'NOT_STARTED', 'NOT_APPLICABLE', p_idempotency_key, '{"marker":"TEST_ONLY/H10_MOCK"}'::jsonb, v_now);
  INSERT INTO payment_execution_reservations (id, transaction_id, merchant_id, idempotency_key, status, execution_attempt_count) VALUES (v_reservation_id, v_transaction_id, p_merchant_id, p_idempotency_key, 'EXECUTION_RESERVED', 0);
  INSERT INTO payment_execution_events (id, reservation_id, transaction_id, event_type, metadata) VALUES (gen_random_uuid(), v_reservation_id, v_transaction_id, 'EXECUTION_RESERVED', '{"marker":"TEST_ONLY/H10_MOCK"}'::jsonb);
  -- Sole simulated execution: no adapter, provider, network, or settlement call.
  INSERT INTO h10_mock_topup_results (transaction_id, scenario, environment, provider, result) VALUES (v_transaction_id, p_scenario, 'TEST', 'H10_MOCK_TOPUP', v_result);
  UPDATE payment_execution_reservations SET status = CASE WHEN p_scenario = 'SUCCESS' THEN 'COMPLETED' ELSE 'FAILED' END, execution_attempt_count = 1, provider_reference = NULL, updated_at = v_now WHERE id = v_reservation_id;
  INSERT INTO payment_execution_events (id, reservation_id, transaction_id, event_type, metadata) VALUES (gen_random_uuid(), v_reservation_id, v_transaction_id, 'RESULT_PERSISTED', v_result);
  INSERT INTO payment_audit_log (id, transaction_id, action, actor, metadata, occurred_at) VALUES (gen_random_uuid(), v_transaction_id, CASE WHEN p_scenario = 'SUCCESS' THEN 'H10_MOCK_TOPUP_SUCCEEDED' ELSE 'H10_MOCK_TOPUP_SIMULATED_ERROR' END, 'h10-mock-topup', v_result, v_now);
  UPDATE payment_transactions SET status = v_status, final_status_at = v_now, updated_at = v_now WHERE id = v_transaction_id;
  INSERT INTO payment_ledger_entries (id, transaction_id, merchant_id, terminal_id, provider_code, currency, amount_minor, fee_minor, net_amount_minor, status, settlement_status, reconciliation_status, idempotency_key, metadata, occurred_at)
    VALUES (gen_random_uuid(), v_transaction_id, p_merchant_id, p_terminal_id, 'H10_MOCK_TOPUP', 'HTG', p_amount_minor, 0, p_amount_minor, v_status, 'NOT_STARTED', 'NOT_APPLICABLE', p_idempotency_key, v_result, v_now);
  RETURN v_result;
END;
$$;
