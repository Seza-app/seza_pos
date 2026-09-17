-- Fields already used by the payment domain object and required by the PostgreSQL store.
ALTER TABLE payment_transactions ADD COLUMN IF NOT EXISTS payment_method TEXT;
ALTER TABLE payment_transactions ADD COLUMN IF NOT EXISTS customer_session_reference TEXT;
