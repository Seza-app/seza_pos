'use strict';

// Runs against an explicitly supplied disposable PostgreSQL database only.
// Example: PAYMENT_PLATFORM_TEST_DATABASE_URL=postgres://... npm test
const test = require('node:test');
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { execFile } = require('node:child_process');
const { promisify } = require('node:util');
const path = require('node:path');
const { PostgresPaymentStore } = require('../src/store');
const { PaymentOrchestrator } = require('../src/orchestrator');
const { PaymentProviderAdapter, ProviderRegistry } = require('../src/providers');
const { H10MockTopupProvider } = require('../src/h10-mock-topup');
const execFileAsync = promisify(execFile);

const databaseUrl = process.env.PAYMENT_PLATFORM_TEST_DATABASE_URL;
const migrationDir = path.resolve(__dirname, '..', 'migrations');
function psql(file) { return execFileSync('psql', [databaseUrl, '--set', 'ON_ERROR_STOP=1', '--file', path.join(migrationDir, file)], { encoding: 'utf8' }); }
function databaseName(url) { return new URL(url).pathname.replace(/^\//, ''); }
function recreateDisposableDatabase() {
  if (process.env.NODE_ENV !== 'test') throw new Error('Destructive PostgreSQL test setup requires NODE_ENV=test.');
  const name = databaseName(databaseUrl);
  if (!/^sezapay_brh_test_[a-z0-9_]+$/.test(name)) throw new Error('Refusing to recreate a database without the sezapay_brh_test_ naming convention.');
  const maintenance = new URL(databaseUrl); maintenance.pathname = '/postgres';
  const command = (sql) => execFileSync('psql', [maintenance.toString(), '--set', 'ON_ERROR_STOP=1', '--command', sql], { encoding: 'utf8' });
  command(`SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='${name}' AND pid <> pg_backend_pid()`);
  command(`DROP DATABASE IF EXISTS \"${name}\"`);
  command(`CREATE DATABASE \"${name}\"`);
}

test('PostgreSQL migrations create P0 records and the 004 rollback removes them', { skip: !databaseUrl && 'set PAYMENT_PLATFORM_TEST_DATABASE_URL to run integration test' }, async () => {
  recreateDisposableDatabase();
  psql('001_payment_platform.sql');
  psql('002_pronap_readiness.sql');
  psql('005_durable_runtime_columns.sql');
  psql('004_brh_p0_controls.sql');
  psql('006_case_executions.sql');
  psql('007_payment_execution_reservations.sql');
  psql('008_h10_mock_topup.sql');
  const exists = execFileSync('psql', [databaseUrl, '--tuples-only', '--no-align', '--command', "SELECT to_regclass('public.consumer_cases') IS NOT NULL AND to_regclass('public.risk_events') IS NOT NULL"], { encoding: 'utf8' }).trim();
  assert.equal(exists, 't');
  psql('006_case_executions.rollback.sql');
  psql('004_brh_p0_controls.rollback.sql');
  const removed = execFileSync('psql', [databaseUrl, '--tuples-only', '--no-align', '--command', "SELECT to_regclass('public.consumer_cases') IS NULL AND to_regclass('public.risk_events') IS NULL"], { encoding: 'utf8' }).trim();
  assert.equal(removed, 't');
  psql('004_brh_p0_controls.sql');
  const provider = new class extends PaymentProviderAdapter {
    constructor() { super({ id: 'db-test', displayName: 'DB test' }); this.callCount = 0; }
    async authorize({ reservationId }) { this.callCount += 1; return { approved: true, providerTransactionId: `synthetic-${reservationId}` }; }
  }();
  const storeA = new PostgresPaymentStore({ databaseUrl });
  const serviceA = new PaymentOrchestrator({ store: storeA, providers: new ProviderRegistry([provider]) });
  const request = { merchantId: '11111111-1111-1111-1111-111111111111', terminalId: '22222222-2222-2222-2222-222222222222', provider: 'db-test', paymentMethod: 'TOKENIZED_CARD', amountMinor: 100, feeMinor: 2, currency: 'HTG', idempotencyKey: 'db-restart-key' };
  const first = serviceA.createPayment(request, { actor: 'db-test' });
  const serviceB = new PaymentOrchestrator({ store: new PostgresPaymentStore({ databaseUrl }), providers: new ProviderRegistry([provider]) });
  const replay = serviceB.createPayment(request, { actor: 'db-test' });
  assert.equal(replay.replayed, true);
  assert.equal(replay.transaction.id, first.transaction.id);
  const authorized = await serviceA.authorize(first.transaction.id);
  assert.equal(authorized.status, 'AUTHORIZED');
  assert.equal(provider.callCount, 1);
  const persisted = execFileSync('psql', [databaseUrl, '--tuples-only', '--no-align', '--command', `SELECT (SELECT status FROM payment_execution_reservations WHERE transaction_id='${first.transaction.id}'), (SELECT count(*) FROM payment_execution_events WHERE transaction_id='${first.transaction.id}')`], { encoding: 'utf8' }).trim();
  assert.equal(persisted, 'COMPLETED|2');

  const h10Input = { merchantId: request.merchantId, terminalId: request.terminalId, customerReference: 'H10_TEST_CUSTOMER', idempotencyKey: 'h10-sequential-key', amountMinor: 100, currency: 'HTG', scenario: 'SUCCESS' };
  const h10A = new H10MockTopupProvider({ store: new PostgresPaymentStore({ databaseUrl }), environment: 'TEST' });
  const h10First = h10A.execute(h10Input);
  const h10Replay = new H10MockTopupProvider({ store: new PostgresPaymentStore({ databaseUrl }), environment: 'TEST' }).execute(h10Input);
  assert.equal(h10Replay.replayed, true);
  assert.equal(h10Replay.transaction_id, h10First.transaction_id);
  assert.equal(h10A.outboundProviderCallCount, 0);
  const error = h10A.execute({ ...h10Input, idempotencyKey: 'h10-error-key', scenario: 'SIMULATED_ERROR' });
  assert.equal(error.final_status, 'SIMULATED_ERROR');
  const errorEvidence = execFileSync('psql', [databaseUrl, '--tuples-only', '--no-align', '--command', `SELECT (SELECT status FROM payment_transactions WHERE id='${error.transaction_id}'), (SELECT status || '|' || execution_attempt_count FROM payment_execution_reservations WHERE id='${error.reservation_id}'), (SELECT count(*) FROM payment_execution_events WHERE transaction_id='${error.transaction_id}'), (SELECT count(*) FROM payment_audit_log WHERE transaction_id='${error.transaction_id}'), (SELECT external_provider_called::text || '|' || coalesce(settlement_reference,'NULL') FROM h10_mock_topup_results WHERE transaction_id='${error.transaction_id}')`], { encoding: 'utf8' }).trim();
  assert.equal(errorEvidence, 'SIMULATED_ERROR|FAILED|1|2|1|false|NULL');

  // A hundred independent database clients model simultaneous identical-key requests.
  const concurrentKey = 'h10-concurrency-key';
  const concurrentFingerprint = require('crypto').createHash('sha256').update(JSON.stringify({ merchantId: request.merchantId, terminalId: request.terminalId, customerReference: 'H10_TEST_CUSTOMER', idempotencyKey: concurrentKey, amountMinor: 100, scenario: 'SUCCESS', currency: 'HTG', provider: 'H10_MOCK_TOPUP' })).digest('hex');
  const sql = `SELECT execute_h10_mock_topup('${request.merchantId}','${request.terminalId}','H10_TEST_CUSTOMER','${concurrentKey}','${concurrentFingerprint}',100,'SUCCESS')`;
  const responses = await Promise.all(Array.from({ length: 100 }, () => execFileAsync('psql', [databaseUrl, '--set', 'ON_ERROR_STOP=1', '--tuples-only', '--no-align', '--command', sql])));
  assert.equal(responses.length, 100);
  const concurrencyCounts = execFileSync('psql', [databaseUrl, '--tuples-only', '--no-align', '--command', `SELECT (SELECT count(*) FROM payment_transactions WHERE idempotency_key='${concurrentKey}'), (SELECT count(*) FROM payment_execution_reservations r JOIN payment_transactions t ON t.id=r.transaction_id WHERE t.idempotency_key='${concurrentKey}'), (SELECT coalesce(sum(simulated_execution_count),0) FROM h10_mock_topup_results r JOIN payment_transactions t ON t.id=r.transaction_id WHERE t.idempotency_key='${concurrentKey}'), (SELECT count(*) FROM h10_mock_topup_results r JOIN payment_transactions t ON t.id=r.transaction_id WHERE t.idempotency_key='${concurrentKey}')`], { encoding: 'utf8' }).trim();
  assert.equal(concurrencyCounts, '1|1|1|1');

  const h10Evidence = execFileSync('psql', [databaseUrl, '--tuples-only', '--no-align', '--command', `SELECT (SELECT status FROM payment_transactions WHERE id='${h10First.transaction_id}'), (SELECT execution_attempt_count FROM payment_execution_reservations WHERE id='${h10First.reservation_id}'), (SELECT count(*) FROM payment_execution_events e WHERE e.transaction_id='${h10First.transaction_id}'), (SELECT count(*) FROM payment_audit_log WHERE transaction_id='${h10First.transaction_id}'), (SELECT external_provider_called::text || '|' || provider || '|' || environment || '|' || coalesce(settlement_reference,'NULL') FROM h10_mock_topup_results WHERE transaction_id='${h10First.transaction_id}')`], { encoding: 'utf8' }).trim();
  assert.equal(h10Evidence, 'SIMULATED_SUCCESS|1|2|1|false|H10_MOCK_TOPUP|TEST|NULL');

  // Validate this migration independently after exercising it.
  psql('008_h10_mock_topup.rollback.sql');
  assert.equal(execFileSync('psql', [databaseUrl, '--tuples-only', '--no-align', '--command', "SELECT to_regclass('public.h10_mock_topup_results') IS NULL AND to_regprocedure('execute_h10_mock_topup(uuid,uuid,text,text,text,bigint,text)') IS NULL"], { encoding: 'utf8' }).trim(), 't');
  psql('008_h10_mock_topup.sql');
});
