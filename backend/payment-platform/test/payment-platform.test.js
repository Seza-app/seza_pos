'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { PaymentOrchestrator } = require('../src/orchestrator');
const { PaymentStatus, AcceptanceState, PaymentDomainError } = require('../src/lifecycle');
const { InMemoryPaymentStore } = require('../src/store');
const { PaymentRail, PaymentProviderAdapter, PronapRail, ProviderRegistry } = require('../src/providers');
const { CardProgramAdapter, PendingCardProgramAdapter, CardProgramRegistry } = require('../src/cards');
const { reconcile, ReconciliationStatus } = require('../src/reconciliation');
const { Roles, Permissions, authorize, requirePermission, requireDifferentApprover } = require('../src/access');
const { CaseStatus, disclosure, createCase, transitionCase } = require('../src/consumer');
const { Decision, assess } = require('../src/risk');

class TestProvider extends PaymentProviderAdapter {
  constructor() { super({ id: 'test-authorized-provider', displayName: 'Test authorized provider', integrationStatus: 'TEST_ONLY' }); }
  async authorize() { return { approved: true, providerTransactionId: 'provider-auth-1' }; }
  async capture() { return { captured: true, providerTransactionId: 'provider-cap-1' }; }
  async verifyWebhook({ signature }) { return signature === 'valid'; }
}

function setup() {
  let tick = 0;
  const clock = () => new Date(`2026-01-01T00:00:${String(tick++).padStart(2, '0')}.000Z`);
  const store = new InMemoryPaymentStore({ clock, idFactory: (prefix) => `${prefix}-${++tick}` });
  return { store, service: new PaymentOrchestrator({ store, providers: new ProviderRegistry([new TestProvider()]), clock }) };
}

const request = { merchantId: 'merchant-1', terminalId: 'terminal-1', provider: 'test-authorized-provider', paymentMethod: 'TOKENIZED_CARD', amountMinor: 12500, feeMinor: 250, currency: 'HTG', idempotencyKey: 'idem-1' };

test('idempotent payment creation writes one transaction and one immutable ledger event', () => {
  const { service, store } = setup();
  const first = service.createPayment(request, { actor: 'merchant-user' });
  const retry = service.createPayment(request, { actor: 'merchant-user' });
  assert.equal(first.replayed, false);
  assert.equal(retry.replayed, true);
  assert.equal(retry.transaction.id, first.transaction.id);
  assert.equal(store.ledgerFor(first.transaction.id).length, 1);
  assert.equal(first.transaction.netAmountMinor, 12250);
  assert.equal(first.transaction.acceptanceState, AcceptanceState.SERVER_CONFIRMED);
});

test('same idempotency key with different financial data is rejected', () => {
  const { service } = setup();
  service.createPayment(request);
  assert.throws(() => service.createPayment({ ...request, amountMinor: 13000 }), (error) => error instanceof PaymentDomainError && error.code === 'IDEMPOTENCY_CONFLICT');
});

test('authorized payment follows audited authorization, capture, and settlement lifecycle', async () => {
  const { service, store } = setup();
  const payment = service.createPayment(request).transaction;
  const authorized = await service.authorize(payment.id);
  assert.equal(authorized.status, PaymentStatus.AUTHORIZED);
  const settling = await service.capture(payment.id);
  assert.equal(settling.status, PaymentStatus.SETTLEMENT_PENDING);
  const settled = service.markSettled(payment.id, { settlementReference: 'bank-settlement-1' });
  assert.equal(settled.status, PaymentStatus.SETTLED);
  assert.equal(settled.acceptanceState, AcceptanceState.SETTLED);
  const completed = service.complete(payment.id);
  assert.equal(completed.status, PaymentStatus.COMPLETED);
  assert.ok(completed.authorizationAt);
  assert.ok(completed.settlementAt);
  assert.ok(completed.finalStatusAt);
  assert.deepEqual(store.ledgerFor(payment.id).map((entry) => entry.status), ['CREATED', 'PAYMENT_INITIATED', 'ROUTING', 'AUTHORIZATION_PENDING', 'AUTHORIZED', 'CAPTURE_PENDING', 'CAPTURED', 'SETTLEMENT_PENDING', 'SETTLED', 'COMPLETED']);
  assert.equal(store.auditFor(payment.id).length, 10);
});

test('impossible transitions and duplicate provider callbacks do not create duplicate financial changes', () => {
  const { service, store } = setup();
  const payment = service.createPayment(request).transaction;
  assert.throws(() => service.markSettled(payment.id), /Cannot transition CREATED to SETTLED/);
  service.transition(payment, PaymentStatus.PAYMENT_INITIATED, { actor: 'test' });
  service.transition(store.getTransaction(payment.id), PaymentStatus.ROUTING, { actor: 'test' });
  service.transition(store.getTransaction(payment.id), PaymentStatus.AUTHORIZATION_PENDING, { actor: 'test' });
  const first = service.handleProviderCallback({ provider: request.provider, callbackId: 'event-1', transactionId: payment.id, event: 'authorized', payload: { providerTransactionId: 'p1' } });
  const second = service.handleProviderCallback({ provider: request.provider, callbackId: 'event-1', transactionId: payment.id, event: 'authorized', payload: { providerTransactionId: 'p1' } });
  assert.equal(first.replayed, false);
  assert.equal(second.replayed, true);
  assert.equal(store.ledgerFor(payment.id).length, 5);
});

test('only adapter-verified provider callbacks can change a payment, and verified callbacks remain idempotent', async () => {
  const { service, store } = setup();
  const payment = service.createPayment(request).transaction;
  service.transition(payment, PaymentStatus.PAYMENT_INITIATED, { actor: 'test' });
  service.transition(store.getTransaction(payment.id), PaymentStatus.ROUTING, { actor: 'test' });
  service.transition(store.getTransaction(payment.id), PaymentStatus.AUTHORIZATION_PENDING, { actor: 'test' });
  const first = await service.receiveProviderCallback({
    provider: request.provider, callbackId: 'signed-event-1', transactionId: payment.id,
    event: 'authorized', payload: { providerTransactionId: 'signed-provider-1' }, signature: 'valid'
  });
  const retry = await service.receiveProviderCallback({
    provider: request.provider, callbackId: 'signed-event-1', transactionId: payment.id,
    event: 'authorized', payload: { providerTransactionId: 'signed-provider-1' }, signature: 'valid'
  });
  assert.equal(first.transaction.status, PaymentStatus.AUTHORIZED);
  assert.equal(retry.replayed, true);
  assert.equal(store.ledgerFor(payment.id).length, 5);
});

test('an unverified callback is rejected before it consumes a callback ID or changes the ledger', async () => {
  const { service, store } = setup();
  const payment = service.createPayment(request).transaction;
  service.transition(payment, PaymentStatus.PAYMENT_INITIATED, { actor: 'test' });
  service.transition(store.getTransaction(payment.id), PaymentStatus.ROUTING, { actor: 'test' });
  service.transition(store.getTransaction(payment.id), PaymentStatus.AUTHORIZATION_PENDING, { actor: 'test' });
  await assert.rejects(
    service.receiveProviderCallback({
      provider: request.provider, callbackId: 'forged-event', transactionId: payment.id,
      event: 'authorized', payload: {}, signature: 'forged'
    }),
    (error) => error instanceof PaymentDomainError && error.code === 'WEBHOOK_VERIFICATION_FAILED'
  );
  const accepted = await service.receiveProviderCallback({
    provider: request.provider, callbackId: 'forged-event', transactionId: payment.id,
    event: 'authorized', payload: {}, signature: 'valid'
  });
  assert.equal(accepted.replayed, false);
  assert.equal(store.ledgerFor(payment.id).length, 5);
});

test('PRONAP is an unactivated rail boundary with no invented protocol or transport', async () => {
  const rail = new PronapRail({ environment: 'sandbox' });
  assert.ok(rail instanceof PaymentRail);
  assert.equal(rail.id, 'pronap');
  assert.equal(rail.integrationStatus, 'REQUIRES_OFFICIAL_DOCUMENTATION');
  await assert.rejects(
    rail.authorize({}),
    (error) => error instanceof PaymentDomainError && error.code === 'PRONAP_NOT_ONBOARDED'
  );
  assert.throws(
    () => rail.mapOfficialStatus('APPROVED'),
    (error) => error instanceof PaymentDomainError && error.code === 'PRONAP_STATUS_MAPPING_UNAVAILABLE'
  );
});

test('digital-card program is an unactivated provider-neutral boundary with no card secrets', async () => {
  const adapter = new PendingCardProgramAdapter();
  const registry = new CardProgramRegistry([adapter]);
  assert.ok(adapter instanceof CardProgramAdapter);
  assert.equal(registry.get('future-card-program').integrationStatus, 'PENDING_EXTERNAL_AUTHORIZATION');
  assert.deepEqual(registry.list(), [{
    id: 'future-card-program',
    displayName: 'Future authorized digital-card program',
    integrationStatus: 'PENDING_EXTERNAL_AUTHORIZATION'
  }]);
  await assert.rejects(
    adapter.createCard({}),
    (error) => error instanceof PaymentDomainError && error.code === 'CARD_PROGRAM_NOT_ONBOARDED'
  );
  await assert.rejects(
    adapter.tokenize({}),
    (error) => error instanceof PaymentDomainError && error.code === 'CARD_PROGRAM_NOT_ONBOARDED'
  );
});

test('reconciliation is explicit and does not create a financial settlement', async () => {
  const { service } = setup();
  const payment = service.createPayment(request).transaction;
  await service.authorize(payment.id);
  await service.capture(payment.id);
  const pending = service.beginReconciliation(payment.id);
  assert.equal(pending.status, PaymentStatus.RECONCILIATION_PENDING);
  assert.equal(pending.settlementStatus, 'PENDING');
  const reconciled = service.markReconciled(payment.id, { reconciliationReference: 'recon-1' });
  assert.equal(reconciled.status, PaymentStatus.RECONCILED);
  assert.equal(reconciled.settlementStatus, 'PENDING');
  assert.ok(reconciled.reconciliationAt);
});

test('local POS acceptance is explicit and never represented as settlement', () => {
  const { service } = setup();
  const local = service.recordLocalAcceptance({ merchantId: 'merchant-1', terminalId: 'terminal-1', localReference: 'offline-123', amountMinor: 100, currency: 'HTG' });
  assert.equal(local.acceptanceState, AcceptanceState.LOCAL_ACCEPTED);
  assert.equal('settlementStatus' in local, false);
});

test('reconciliation compares ledger, provider, and bank records independently with traceability', () => {
  const results = reconcile({
    ledgerRecords: [{ id: 'l1', transactionId: 't1', providerTransactionId: 'p1', amountMinor: 500 }, { id: 'l2', transactionId: 't2', providerTransactionId: 'p2', amountMinor: 100 }, { id: 'l3', transactionId: 't3', providerTransactionId: 'p3', amountMinor: 100 }, { id: 'l4', transactionId: 't4', providerTransactionId: 'p4', amountMinor: 50 }],
    providerRecords: [{ id: 'pr1', providerTransactionId: 'p1', amountMinor: 500 }, { id: 'pr2', providerTransactionId: 'p2', amountMinor: 90 }, { id: 'pr3', providerTransactionId: 'orphan', amountMinor: 30 }, { id: 'pr4', providerTransactionId: 'p3', amountMinor: 100 }, { id: 'pr5', providerTransactionId: 'p3', amountMinor: 100 }, { id: 'pr6', providerTransactionId: 'p4', amountMinor: 50 }],
    bankRecords: [{ id: 'bk1', providerTransactionId: 'p1', amountMinor: 500 }, { id: 'bk2', providerTransactionId: 'p2', amountMinor: 100 }, { id: 'bk3', providerTransactionId: 'p3', amountMinor: 100 }]
  });
  assert.deepEqual(results.map((row) => row.status), [ReconciliationStatus.MATCHED, ReconciliationStatus.AMOUNT_MISMATCH, ReconciliationStatus.DUPLICATE, ReconciliationStatus.MANUAL_REVIEW, ReconciliationStatus.MISSING_LEDGER]);
  assert.equal(results[1].trace.ledgerEntryId, 'l2');
  assert.deepEqual(results[0].trace.bankRecordIds, ['bk1']);
});

test('deny-by-default RBAC prevents privilege escalation and enforces maker-checker approval', () => {
  const customer = { subject: 'customer-1', roles: [Roles.CUSTOMER], merchantIds: ['merchant-1'] };
  assert.equal(authorize(customer, Permissions.PAYMENT_CREATE, { merchantId: 'merchant-1' }), true);
  assert.equal(authorize(customer, Permissions.REFUND_APPROVE, { merchantId: 'merchant-1' }), false);
  assert.equal(authorize(customer, Permissions.PAYMENT_CREATE, { merchantId: 'merchant-2' }), false);
  assert.throws(() => requirePermission(customer, Permissions.CONFIGURE), /Forbidden/);
  assert.throws(() => requireDifferentApprover('ops-1', 'ops-1'), /Maker-checker/);
  assert.doesNotThrow(() => requireDifferentApprover('ops-1', 'finance-1'));
});

test('consumer disclosures and complaint/dispute cases are referenceable and retain ordered events', () => {
  const shown = disclosure({ amountMinor: 1000, feeMinor: 25, currency: 'HTG', termsVersion: '2026-09-08' });
  assert.equal(shown.totalMinor, 1025);
  const opened = createCase({ id: 'case-1', kind: 'COMPLAINT', customerReference: 'customer-1', transactionId: 'pay-1', summary: 'Duplicate debit', actor: 'customer-1', now: '2026-09-08T00:00:00Z' });
  assert.match(opened.reference, /^SZ-COM-case-1$/);
  const acknowledged = transitionCase(opened, CaseStatus.ACKNOWLEDGED, { actor: 'support-1', now: '2026-09-08T00:01:00Z' });
  const investigating = transitionCase(acknowledged, CaseStatus.INVESTIGATING, { actor: 'support-1' });
  assert.equal(investigating.events.length, 3);
  assert.throws(() => transitionCase(opened, CaseStatus.RESOLVED, { actor: 'support-1' }), /Case transition/);
});

test('risk decisions are deterministic and produce auditable reasons', () => {
  const result = assess({ transaction: { amountMinor: 2000, customerReference: 'customer-1' }, recent: [{ customerReference: 'customer-1', status: 'FAILED' }], deviceKnown: false, limits: { perTransactionMinor: 5000, velocityCount: 2, failureCount: 1 } });
  assert.equal(result.decision, Decision.REVIEW);
  assert.deepEqual(result.events, ['UNKNOWN_DEVICE', 'REPEATED_FAILURES']);
  assert.equal(assess({ transaction: { amountMinor: 6000 }, limits: { perTransactionMinor: 5000 } }).decision, Decision.DECLINE);
});
