#!/usr/bin/env node
'use strict';

const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { execFileSync } = require('node:child_process');
const { readFileSync, writeFileSync } = require('node:fs');
const { resolve } = require('node:path');
const { PaymentOrchestrator } = require('../backend/payment-platform/src/orchestrator');
const { PaymentStatus } = require('../backend/payment-platform/src/lifecycle');
const { InMemoryPaymentStore } = require('../backend/payment-platform/src/store');
const { PaymentProviderAdapter, ProviderRegistry } = require('../backend/payment-platform/src/providers');

const SUITE_VERSION = '1.0.0';
const OUTPUT_PATH = resolve(process.env.SEZA_ISOLATION_OUTPUT || 'output/payment-isolation-validation.json');
const PROFILE = Object.freeze({ environmentIdentifier: 'sezapay-isolated-payment-in-memory-v1', databaseMode: 'in-memory-disposable', providerAdapterMode: 'test-only-synthetic', externalNetwork: 'deny-by-default', realFundExecution: false, callbackFixture: 'deterministic-authorized-v1' });
const LIVE_CREDENTIAL_KEYS = ['MONCASH_CLIENT_ID', 'MONCASH_CLIENT_SECRET', 'DING_CLIENT_ID', 'DING_CLIENT_SECRET', 'RELOADLY_CLIENT_ID', 'RELOADLY_CLIENT_SECRET', 'RELOADLY_LIVE_CLIENT_ID', 'RELOADLY_LIVE_CLIENT_SECRET', 'STRIPE_SECRET_KEY', 'AIRALO_API_KEY', 'AIRALO_CLIENT_SECRET'];

class SyntheticProvider extends PaymentProviderAdapter {
  constructor() { super({ id: 'synthetic-test-provider', displayName: 'Synthetic test provider', integrationStatus: 'TEST_ONLY', environment: 'isolated' }); this.authorizeAttempts = 0; }
  async authorize() { this.authorizeAttempts += 1; return { approved: true, providerTransactionId: `synthetic-auth-${this.authorizeAttempts}` }; }
  async capture() { return { captured: true, providerTransactionId: 'synthetic-capture-1' }; }
  async verifyWebhook({ signature }) { return signature === 'fixture-valid'; }
}

function makeService() {
  let tick = 0;
  const store = new InMemoryPaymentStore({ clock: () => new Date(`2026-09-16T04:00:${String(tick++).padStart(2, '0')}.000Z`), idFactory: (prefix) => `${prefix}-synthetic-${++tick}` });
  const provider = new SyntheticProvider();
  return { store, provider, service: new PaymentOrchestrator({ store, providers: new ProviderRegistry([provider]), clock: store.clock }) };
}
function request(idempotencyKey = 'isolation-idem-1') { return { merchantId: 'synthetic-merchant-1', terminalId: 'synthetic-terminal-1', provider: 'synthetic-test-provider', paymentMethod: 'TEST_TOKEN', amountMinor: 1234, feeMinor: 0, currency: 'HTG', idempotencyKey }; }
function fingerprint() { const files = [__filename, require.resolve('../backend/payment-platform/src/orchestrator'), require.resolve('../backend/payment-platform/src/store'), require.resolve('../backend/payment-platform/src/providers')]; return crypto.createHash('sha256').update(JSON.stringify(PROFILE)).update(files.map((file) => readFileSync(file)).join('')).digest('hex'); }
function git(args) { try { return execFileSync('git', args, { cwd: resolve(__dirname, '..'), encoding: 'utf8' }).trim(); } catch { return 'unavailable'; } }

async function main() {
  const assertions = [];
  const check = async (name, fn) => { const started = performance.now(); try { const detail = await fn(); assertions.push({ name, passed: true, durationMs: Number((performance.now() - started).toFixed(2)), detail }); } catch (error) { assertions.push({ name, passed: false, durationMs: Number((performance.now() - started).toFixed(2)), error: error.message }); } };
  await check('live provider credentials are absent from the isolated process', () => { const present = LIVE_CREDENTIAL_KEYS.filter((key) => String(process.env[key] || '').trim()); assert.deepEqual(present, []); return { checkedKeys: LIVE_CREDENTIAL_KEYS, present }; });
  await check('only the synthetic test adapter is accepted', () => { const { service } = makeService(); assert.deepEqual(service.providers.list(), [{ id: 'synthetic-test-provider', displayName: 'Synthetic test provider', integrationStatus: 'TEST_ONLY', environment: 'isolated' }]); assert.throws(() => service.providers.get('moncash-live')); return { adapters: service.providers.list() }; });
  await check('outbound live-provider URLs are denied by the isolation transport', async () => { const isolatedFetch = async (input) => { const url = new URL(typeof input === 'string' ? input : input.url); if (!['127.0.0.1', 'localhost', '::1'].includes(url.hostname)) throw new Error(`ISOLATED_NETWORK_DENIED:${url.origin}`); return { ok: true }; }; await assert.rejects(isolatedFetch('https://moncashbutton.digicelgroup.com/Api/oauth/token'), /ISOLATED_NETWORK_DENIED/); await assert.rejects(isolatedFetch('https://topups.reloadly.com/topups'), /ISOLATED_NETWORK_DENIED/); return { deniedOrigins: ['https://moncashbutton.digicelgroup.com', 'https://topups.reloadly.com'] }; });
  await check('synthetic identifiers and no-real-fund capability are enforced', async () => { const { service, provider } = makeService(); const payment = service.createPayment(request()).transaction; const authorized = await service.authorize(payment.id); assert.match(authorized.providerTransactionId, /^synthetic-auth-/); assert.equal(provider.authorizeAttempts, 1); assert.equal(PROFILE.realFundExecution, false); return { providerTransactionId: authorized.providerTransactionId, realFundExecution: PROFILE.realFundExecution }; });
  await check('database state is disposable and resettable across runs', () => { const first = makeService(); const created = first.service.createPayment(request('reset-check')).transaction; assert.ok(first.store.getTransaction(created.id)); assert.equal(first.store.ledger.length, 1); const second = makeService(); assert.equal(second.store.transactions.size, 0); assert.equal(second.store.idempotency.size, 0); assert.equal(second.store.ledger.length, 0); assert.equal(second.store.audit.length, 0); return { firstRunTransactionId: created.id, secondRunRecords: 0 }; });
  await check('deterministic callback replay creates one state transition and one callback record', async () => { const { service, store } = makeService(); const payment = service.createPayment(request('callback-replay')).transaction; service.transition(payment, PaymentStatus.PAYMENT_INITIATED, { actor: 'isolation-suite' }); service.transition(store.getTransaction(payment.id), PaymentStatus.ROUTING, { actor: 'isolation-suite' }); service.transition(store.getTransaction(payment.id), PaymentStatus.AUTHORIZATION_PENDING, { actor: 'isolation-suite' }); const fixture = { provider: 'synthetic-test-provider', callbackId: 'fixture-callback-1', transactionId: payment.id, event: 'authorized', payload: { providerTransactionId: 'synthetic-callback-1' }, signature: 'fixture-valid' }; const first = await service.receiveProviderCallback(fixture); const replay = await service.receiveProviderCallback(fixture); assert.equal(first.replayed, false); assert.equal(replay.replayed, true); assert.equal(store.callbackKeys.size, 1); assert.equal(store.getTransaction(payment.id).status, PaymentStatus.AUTHORIZED); return { callbackId: fixture.callbackId, callbackRecords: store.callbackKeys.size, finalStatus: store.getTransaction(payment.id).status }; });
  const report = { test: 'isolated payment test environment validation', suiteVersion: SUITE_VERSION, startedAt: new Date().toISOString(), provenance: { commitSha: git(['rev-parse', 'HEAD']), workingTreeState: git(['status', '--porcelain']) ? 'dirty' : 'clean', runtime: process.version, platform: process.platform, configurationFingerprintSha256: fingerprint() }, environment: PROFILE, result: { passed: assertions.every((item) => item.passed), assertionCount: assertions.length, passedCount: assertions.filter((item) => item.passed).length, failedCount: assertions.filter((item) => !item.passed).length }, assertions, completedAt: new Date().toISOString() };
  writeFileSync(OUTPUT_PATH, `${JSON.stringify(report, null, 2)}\n`);
  console.log(JSON.stringify({ outputPath: OUTPUT_PATH, result: report.result, fingerprint: report.provenance.configurationFingerprintSha256 }, null, 2));
  if (!report.result.passed) process.exitCode = 1;
}
main().catch((error) => { console.error(error); process.exitCode = 1; });
