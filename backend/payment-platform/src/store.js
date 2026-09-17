'use strict';

const crypto = require('crypto');
const { execFileSync } = require('child_process');
const { PaymentDomainError } = require('./lifecycle');

/** In-memory store for local development and tests. Replace with the included SQL migration in production. */
class InMemoryPaymentStore {
  constructor({ clock = () => new Date(), idFactory = defaultIdFactory } = {}) {
    this.clock = clock;
    this.idFactory = idFactory;
    this.transactions = new Map();
    this.idempotency = new Map();
    this.ledger = [];
    this.audit = [];
    this.callbackKeys = new Set();
  }

  now() { return this.clock().toISOString(); }
  newId(prefix) { return this.idFactory(prefix); }

  getTransaction(id) { return this.transactions.get(id) || null; }
  saveTransaction(transaction) { this.transactions.set(transaction.id, Object.freeze({ ...transaction })); }

  getIdempotency(key) { return this.idempotency.get(key) || null; }
  saveIdempotency(key, value) { this.idempotency.set(key, Object.freeze({ ...value })); }

  markCallbackOnce(key) {
    if (this.callbackKeys.has(key)) return false;
    this.callbackKeys.add(key);
    return true;
  }

  appendLedger(entry) { this.ledger.push(Object.freeze({ ...entry })); }
  appendAudit(entry) { this.audit.push(Object.freeze({ ...entry })); }
  ledgerFor(transactionId) { return this.ledger.filter((entry) => entry.transactionId === transactionId); }
  auditFor(transactionId) { return this.audit.filter((entry) => entry.transactionId === transactionId); }
}

function defaultIdFactory(prefix) {
  // UUIDs are required by the durable PostgreSQL schema. Prefixes are kept
  // out of persisted identifiers; callers must treat identifiers as opaque.
  return crypto.randomUUID();
}

/**
 * Deliberately small PostgreSQL adapter using the system psql client. It is
 * synchronous because the existing domain service is synchronous. Production
 * deployments must provide DATABASE_URL and an allowlisted psql binary; the
 * server refuses the in-memory adapter in production.
 */
class PostgresPaymentStore {
  constructor({ databaseUrl, psqlPath = 'psql' } = {}) {
    if (!databaseUrl) throw new Error('DATABASE_URL is required for PostgreSQL persistence.');
    this.databaseUrl = databaseUrl;
    this.psqlPath = psqlPath;
    // Fail during startup rather than accepting traffic that cannot be durably
    // recorded. There is intentionally no in-memory fallback.
    this.query('SELECT 1');
  }
  newId() { return crypto.randomUUID(); }
  query(sql) { return execFileSync(this.psqlPath, [this.databaseUrl, '--set', 'ON_ERROR_STOP=1', '--tuples-only', '--no-align', '--command', sql], { encoding: 'utf8' }).trim(); }
  getTransaction(id) { const out = this.query(`SELECT row_to_json(t)::text FROM (SELECT id::text AS "id", merchant_id::text AS "merchantId", terminal_id::text AS "terminalId", customer_reference AS "customerReference", customer_session_reference AS "customerSessionReference", provider_code AS "provider", payment_rail AS "paymentRail", provider_transaction_id AS "providerTransactionId", external_rail_transaction_id AS "externalRailTransactionId", provider_evidence AS "providerEvidence", currency, amount_minor AS "amountMinor", fee_minor AS "feeMinor", net_amount_minor AS "netAmountMinor", status, acceptance_state AS "acceptanceState", settlement_status AS "settlementStatus", reconciliation_status AS "reconciliationStatus", idempotency_key AS "idempotencyKey", payment_method AS "paymentMethod", created_at AS "createdAt", authorization_at AS "authorizationAt", settlement_at AS "settlementAt", final_status_at AS "finalStatusAt", reconciliation_at AS "reconciliationAt", updated_at AS "updatedAt" FROM payment_transactions WHERE id=${q(id)} ) t`); return out ? JSON.parse(out) : null; }
  saveTransaction(t) { this.query(`INSERT INTO payment_transactions (id,merchant_id,terminal_id,customer_reference,customer_session_reference,provider_code,payment_rail,provider_transaction_id,external_rail_transaction_id,provider_evidence,currency,amount_minor,fee_minor,net_amount_minor,status,acceptance_state,settlement_status,reconciliation_status,idempotency_key,payment_method,created_at,authorization_at,settlement_at,final_status_at,reconciliation_at,updated_at) VALUES (${q(t.id)},${q(t.merchantId)},${q(t.terminalId)},${q(t.customerReference)},${q(t.customerSessionReference)},${q(t.provider)},${q(t.paymentRail)},${q(t.providerTransactionId)},${q(t.externalRailTransactionId)},${json(t.providerEvidence)},${q(t.currency)},${n(t.amountMinor)},${n(t.feeMinor)},${n(t.netAmountMinor)},${q(t.status)},${q(t.acceptanceState)},${q(t.settlementStatus)},${q(t.reconciliationStatus)},${q(t.idempotencyKey)},${q(t.paymentMethod)},${q(t.createdAt)},${q(t.authorizationAt)},${q(t.settlementAt)},${q(t.finalStatusAt)},${q(t.reconciliationAt)},${q(t.updatedAt)}) ON CONFLICT (id) DO UPDATE SET provider_transaction_id=EXCLUDED.provider_transaction_id,external_rail_transaction_id=EXCLUDED.external_rail_transaction_id,provider_evidence=EXCLUDED.provider_evidence,status=EXCLUDED.status,acceptance_state=EXCLUDED.acceptance_state,settlement_status=EXCLUDED.settlement_status,reconciliation_status=EXCLUDED.reconciliation_status,authorization_at=EXCLUDED.authorization_at,settlement_at=EXCLUDED.settlement_at,final_status_at=EXCLUDED.final_status_at,reconciliation_at=EXCLUDED.reconciliation_at,updated_at=EXCLUDED.updated_at`); }
  getIdempotency(key) { const [transactionId, fingerprint] = (this.query(`SELECT transaction_id::text || '|' || request_fingerprint FROM payment_idempotency_keys WHERE merchant_id=${q(key.split(':')[0])} AND idempotency_key=${q(key.slice(key.indexOf(':') + 1))}`) || '').split('|'); return transactionId ? { transactionId, fingerprint } : null; }
  saveIdempotency(key, value) { const merchantId = key.split(':')[0]; const idempotencyKey = key.slice(key.indexOf(':') + 1); this.query(`INSERT INTO payment_idempotency_keys (merchant_id,idempotency_key,request_fingerprint,transaction_id) VALUES (${q(merchantId)},${q(idempotencyKey)},${q(value.fingerprint)},${q(value.transactionId)}) ON CONFLICT (merchant_id,idempotency_key) DO NOTHING`); }
  markCallbackOnce(key, transactionId) { const [provider, callbackId] = key.split(':', 2); const inserted = this.query(`INSERT INTO provider_callbacks (provider_code,callback_id,transaction_id) VALUES (${q(provider)},${q(callbackId)},${q(transactionId)}) ON CONFLICT DO NOTHING RETURNING callback_id`); return Boolean(inserted); }
  appendLedger(e) { this.query(`INSERT INTO payment_ledger_entries (id,transaction_id,merchant_id,terminal_id,provider_code,payment_rail,provider_transaction_id,external_rail_transaction_id,customer_session_reference,currency,amount_minor,fee_minor,net_amount_minor,status,settlement_status,reconciliation_status,idempotency_key,metadata,occurred_at) VALUES (${q(e.id)},${q(e.transactionId)},${q(e.merchantId)},${q(e.terminalId)},${q(e.provider)},${q(e.paymentRail)},${q(e.providerTransactionId)},${q(e.externalRailTransactionId)},${q(e.customerSessionReference)},${q(e.currency)},${n(e.amountMinor)},${n(e.feeMinor)},${n(e.netAmountMinor)},${q(e.status)},${q(e.settlementStatus)},${q(e.reconciliationStatus)},${q(e.idempotencyKey)},${json(e.metadata)},${q(e.occurredAt)})`); }
  createPaymentAtomically(transaction, ledger, fingerprint) {
    const existing = this.getIdempotency(`${transaction.merchantId}:${transaction.idempotencyKey}`);
    if (existing) return { transaction: this.getTransaction(existing.transactionId), replayed: true, fingerprint: existing.fingerprint };
    const sql = `BEGIN; INSERT INTO payment_transactions (id,merchant_id,terminal_id,customer_reference,customer_session_reference,provider_code,payment_rail,currency,amount_minor,fee_minor,net_amount_minor,status,acceptance_state,settlement_status,reconciliation_status,idempotency_key,payment_method,created_at,updated_at) VALUES (${q(transaction.id)},${q(transaction.merchantId)},${q(transaction.terminalId)},${q(transaction.customerReference)},${q(transaction.customerSessionReference)},${q(transaction.provider)},${q(transaction.paymentRail)},${q(transaction.currency)},${n(transaction.amountMinor)},${n(transaction.feeMinor)},${n(transaction.netAmountMinor)},${q(transaction.status)},${q(transaction.acceptanceState)},${q(transaction.settlementStatus)},${q(transaction.reconciliationStatus)},${q(transaction.idempotencyKey)},${q(transaction.paymentMethod)},${q(transaction.createdAt)},${q(transaction.updatedAt)}) ON CONFLICT (merchant_id,idempotency_key) DO NOTHING RETURNING id; INSERT INTO payment_idempotency_keys (merchant_id,idempotency_key,request_fingerprint,transaction_id) SELECT ${q(transaction.merchantId)},${q(transaction.idempotencyKey)},${q(fingerprint)},${q(transaction.id)} WHERE EXISTS (SELECT 1 FROM payment_transactions WHERE id=${q(transaction.id)}) ON CONFLICT DO NOTHING; INSERT INTO payment_ledger_entries (id,transaction_id,merchant_id,terminal_id,provider_code,payment_rail,currency,amount_minor,fee_minor,net_amount_minor,status,settlement_status,reconciliation_status,idempotency_key,metadata,occurred_at) SELECT ${q(ledger.id)},${q(ledger.transactionId)},${q(ledger.merchantId)},${q(ledger.terminalId)},${q(ledger.provider)},${q(ledger.paymentRail)},${q(ledger.currency)},${n(ledger.amountMinor)},${n(ledger.feeMinor)},${n(ledger.netAmountMinor)},${q(ledger.status)},${q(ledger.settlementStatus)},${q(ledger.reconciliationStatus)},${q(ledger.idempotencyKey)},${json(ledger.metadata)},${q(ledger.occurredAt)} WHERE EXISTS (SELECT 1 FROM payment_transactions WHERE id=${q(transaction.id)}); COMMIT;`;
    this.query(sql); const saved = this.getIdempotency(`${transaction.merchantId}:${transaction.idempotencyKey}`); return { transaction: this.getTransaction(saved.transactionId), replayed: saved.transactionId !== transaction.id, fingerprint: saved.fingerprint };
  }
  reservePaymentExecution(transaction) {
    const out = this.query(`SELECT row_to_json(r)::text FROM reserve_payment_execution(${q(transaction.id)},${q(transaction.merchantId)},${q(transaction.idempotencyKey)}) r`);
    if (!out) throw new PaymentDomainError('RESERVATION_FAILED', 'Payment execution reservation was not committed.', 409);
    return JSON.parse(out);
  }
  persistPaymentExecutionResult({ reservationId, providerReference, paymentStatus, result }) {
    const out = this.query(`SELECT row_to_json(r)::text FROM persist_payment_execution_result(${q(reservationId)},${q(providerReference)},${q(paymentStatus)},${json(result)}) r`);
    if (!out) throw new PaymentDomainError('RESULT_PERSISTENCE_FAILED', 'Payment result was not committed.', 409);
    return JSON.parse(out);
  }
  executeH10MockTopup({ merchantId, terminalId, customerReference, idempotencyKey, fingerprint, amountMinor, scenario }) {
    const out = this.query(`SELECT execute_h10_mock_topup(${q(merchantId)},${q(terminalId)},${q(customerReference)},${q(idempotencyKey)},${q(fingerprint)},${n(amountMinor)},${q(scenario)})::text`);
    if (!out) throw new PaymentDomainError('H10_RESULT_PERSISTENCE_FAILED', 'H10 result was not committed.', 409);
    return JSON.parse(out);
  }
  appendAudit(e) { this.query(`INSERT INTO payment_audit_log (id,transaction_id,action,actor,metadata,occurred_at) VALUES (${q(e.id)},${q(e.transactionId)},${q(e.action)},${q(e.actor)},${json(e.metadata)},${q(e.occurredAt)})`); }
  ledgerFor(id) { return rows(this.query(`SELECT row_to_json(x)::text FROM (SELECT status FROM payment_ledger_entries WHERE transaction_id=${q(id)} ORDER BY occurred_at) x`)); }
  auditFor(id) { return rows(this.query(`SELECT row_to_json(x)::text FROM (SELECT action FROM payment_audit_log WHERE transaction_id=${q(id)} ORDER BY occurred_at) x`)); }
  saveCase(c) { this.query(`INSERT INTO consumer_cases (id,reference,case_kind,customer_reference,transaction_id,status,summary,created_at,updated_at) VALUES (${q(c.id)},${q(c.reference)},${q(c.kind)},${q(c.customerReference)},${q(c.transactionId)},${q(c.status)},${q(c.summary)},${q(c.createdAt)},${q(c.updatedAt)}) ON CONFLICT (id) DO UPDATE SET status=EXCLUDED.status,updated_at=EXCLUDED.updated_at`); for (const event of c.events || []) this.query(`INSERT INTO consumer_case_events (id,case_id,action,actor,note,occurred_at) VALUES (${q(crypto.randomUUID())},${q(c.id)},${q(event.action)},${q(event.actor)},${q(event.note)},${q(event.occurredAt)})`); }
  getCase(id) { const out = this.query(`SELECT row_to_json(x)::text FROM (SELECT id::text AS id,reference,case_kind AS kind,customer_reference AS "customerReference",transaction_id::text AS "transactionId",status,summary,created_at AS "createdAt",updated_at AS "updatedAt" FROM consumer_cases WHERE id=${q(id)}) x`); return out ? JSON.parse(out) : null; }
  listCases(customerReference) { return rows(this.query(`SELECT row_to_json(x)::text FROM (SELECT id::text AS id,reference,case_kind AS kind,status,summary,created_at AS "createdAt" FROM consumer_cases WHERE customer_reference=${q(customerReference)} ORDER BY created_at DESC) x`)); }
  appendCaseEvent(caseId, event) { this.query(`INSERT INTO consumer_case_events (id,case_id,action,actor,note,occurred_at) VALUES (${q(crypto.randomUUID())},${q(caseId)},${q(event.action)},${q(event.actor)},${q(event.note)},${q(event.occurredAt)})`); this.query(`UPDATE consumer_cases SET status=${q(event.action)},updated_at=${q(event.occurredAt)} WHERE id=${q(caseId)}`); }
  transitionCaseAtomic(caseId, expectedStatus, event) { const output = this.query(`BEGIN; WITH locked AS (SELECT id FROM consumer_cases WHERE id=${q(caseId)} AND status=${q(expectedStatus)} FOR UPDATE), changed AS (UPDATE consumer_cases SET status=${q(event.action)},updated_at=${q(event.occurredAt)} WHERE id IN (SELECT id FROM locked) RETURNING id) INSERT INTO consumer_case_events (id,case_id,action,actor,note,occurred_at) SELECT ${q(crypto.randomUUID())},id,${q(event.action)},${q(event.actor)},${q(event.note)},${q(event.occurredAt)} FROM changed RETURNING case_id; COMMIT;`); if (!output) throw new PaymentDomainError('INVALID_CASE_TRANSITION', 'Case transition is invalid or stale.', 409); }
  reserveCaseExecution(caseId, actor) { const id = crypto.randomUUID(); const now = new Date().toISOString(); const out = this.query(`BEGIN; WITH locked AS (SELECT id FROM consumer_cases WHERE id=${q(caseId)} AND status='APPROVED' AND case_kind IN ('REFUND','REVERSAL') FOR UPDATE), reserved AS (INSERT INTO case_executions (id,case_id,status,requested_by) SELECT ${q(id)},id,'EXECUTION_PENDING',${q(actor)} FROM locked ON CONFLICT (case_id) DO NOTHING RETURNING case_id), changed AS (UPDATE consumer_cases SET status='EXECUTION_PENDING',updated_at=${q(now)} WHERE id IN (SELECT case_id FROM reserved) RETURNING id) INSERT INTO consumer_case_events (id,case_id,action,actor,note,occurred_at) SELECT ${q(crypto.randomUUID())},id,'EXECUTION_PENDING',${q(actor)},'',${q(now)} FROM changed RETURNING case_id; COMMIT;`); return out ? id : null; }
  completeCaseExecution(id, result, failed = false) { const now = new Date().toISOString(); const status = failed ? 'FAILED' : 'COMPLETED'; this.query(`BEGIN; WITH locked AS (SELECT case_id FROM case_executions WHERE id=${q(id)} AND status='EXECUTION_PENDING' FOR UPDATE), updated_execution AS (UPDATE case_executions SET status=${q(status)},executor_reference=${q(result.reference)},result=${json(result)},completed_at=${q(now)} WHERE id=${q(id)} AND EXISTS (SELECT 1 FROM locked) RETURNING case_id), changed AS (UPDATE consumer_cases SET status=${q(status)},updated_at=${q(now)} WHERE id IN (SELECT case_id FROM updated_execution) RETURNING id) INSERT INTO consumer_case_events (id,case_id,action,actor,note,occurred_at) SELECT ${q(crypto.randomUUID())},id,${q(status)},'executor',${q(result.reference || result.error || '')},${q(now)} FROM changed; COMMIT;`); }
}
function q(value) { return value == null || value === '' ? 'NULL' : `'${String(value).replace(/'/g, "''")}'`; }
function n(value) { return Number.isFinite(Number(value)) ? String(Number(value)) : 'NULL'; }
function json(value) { return `'${JSON.stringify(value || {}).replace(/'/g, "''")}'::jsonb`; }
function rows(value) { return value ? value.split('\n').filter(Boolean).map(JSON.parse) : []; }

function requireTransaction(store, id) {
  const transaction = store.getTransaction(id);
  if (!transaction) throw new PaymentDomainError('NOT_FOUND', 'Transaction not found.', 404);
  return transaction;
}

module.exports = { InMemoryPaymentStore, PostgresPaymentStore, requireTransaction };
