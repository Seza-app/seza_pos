-- Rollback only before production data exists; preserve regulated records through retention policy instead.
DROP TABLE IF EXISTS administrative_access_audit;
DROP TABLE IF EXISTS fund_balance_snapshots;
DROP TABLE IF EXISTS reconciliation_exceptions;
DROP TABLE IF EXISTS risk_events;
DROP TABLE IF EXISTS payment_disclosures;
DROP TABLE IF EXISTS consumer_case_events;
DROP TABLE IF EXISTS consumer_cases;
DROP TABLE IF EXISTS provider_callbacks;
DROP TABLE IF EXISTS payment_idempotency_keys;
