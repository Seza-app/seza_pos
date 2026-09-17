'use strict';

const http = require('http');
const crypto = require('crypto');
const { InMemoryPaymentStore, PostgresPaymentStore } = require('./store');
const { PaymentOrchestrator } = require('./orchestrator');
const { ProviderRegistry, PendingAuthorizationAdapter, PronapRail } = require('./providers');
const { CardProgramRegistry, PendingCardProgramAdapter } = require('./cards');
const { PaymentDomainError } = require('./lifecycle');
const { reconcile } = require('./reconciliation');
const { assess } = require('./risk');
const { verifyBearer } = require('./auth');
const { requirePermission, Permissions } = require('./access');
const { createCase } = require('./consumer');
const { transitionCase } = require('./consumer');
const { requireDifferentApprover } = require('./access');
const { TestCaseExecutor } = require('./case-executor');
const { H10MockTopupProvider } = require('./h10-mock-topup');

const isProduction = process.env.NODE_ENV === 'production';
const persistence = String(process.env.PAYMENT_PLATFORM_PERSISTENCE || (isProduction ? 'postgres' : 'memory')).toLowerCase();
if (isProduction && persistence !== 'postgres') throw new Error('Production requires PAYMENT_PLATFORM_PERSISTENCE=postgres.');
if (isProduction && !process.env.DATABASE_URL) throw new Error('Production requires DATABASE_URL; in-memory payment state is forbidden.');
const store = persistence === 'postgres' ? new PostgresPaymentStore({ databaseUrl: process.env.DATABASE_URL }) : new InMemoryPaymentStore();
const providers = new ProviderRegistry([
  // Boundary only. This rail has no transport or credentials until official
  // PRONAP documentation and onboarding have been received.
  new PronapRail({ environment: process.env.PRONAP_ENV || 'sandbox' }),
  new PendingAuthorizationAdapter({ id: 'authorized-bank', displayName: 'Authorized Haitian bank' }),
  new PendingAuthorizationAdapter({ id: 'authorized-psp', displayName: 'Authorized payment service provider' }),
  new PendingAuthorizationAdapter({ id: 'card-network', displayName: 'Card network' }),
  new PendingAuthorizationAdapter({ id: 'qr-rail', displayName: 'QR payment rail' }),
  new PendingAuthorizationAdapter({ id: 'future-national-rail', displayName: 'Future authorized national payment rail' })
]);
const payments = new PaymentOrchestrator({ store, providers });
const cardPrograms = new CardProgramRegistry([
  // A UI/backend boundary only. No issuer, program manager, or network is
  // connected until external authorization and technical onboarding complete.
  new PendingCardProgramAdapter()
]);
const h10MockTopup = new H10MockTopupProvider({ store, environment: process.env.H10_MOCK_TOPUP_ENV || 'DISABLED' });
const port = Number(process.env.PAYMENT_PLATFORM_PORT || 8788);
const host = process.env.PAYMENT_PLATFORM_HOST || '0.0.0.0';
// This is deliberately opt-in and unavailable in production. It exists only
// to let the local POS shell exercise its authenticated navigation and admin
// UI without creating a real merchant or payment credential.
const localDevAuthEnabled = !isProduction && process.env.SEZAPAY_ENABLE_LOCAL_DEV_AUTH === 'true';
const localDevAccessCode = process.env.SEZAPAY_DEV_ACCESS_CODE || 'SEZA-LOCAL-ADMIN';
const localDevPin = process.env.SEZAPAY_DEV_PIN || '1234';

function json(response, statusCode, body) {
  response.writeHead(statusCode, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  response.end(JSON.stringify(body));
}

function identityOf(request) { return verifyBearer(request.headers.authorization, process.env.PAYMENT_PLATFORM_AUTH_SECRET); }

async function rawBodyOf(request) {
  const chunks = [];
  let size = 0;
  for await (const chunk of request) {
    chunks.push(chunk);
    size += chunk.length;
    if (size > 1_000_000) throw new PaymentDomainError('REQUEST_TOO_LARGE', 'Request body is too large.', 413);
  }
  return Buffer.concat(chunks);
}

function parseJson(rawBody) {
  try { return JSON.parse(rawBody.toString('utf8') || '{}'); }
  catch { throw new PaymentDomainError('INVALID_JSON', 'Request body must be valid JSON.'); }
}

const server = http.createServer(async (request, response) => {
  if (request.method === 'OPTIONS') return json(response, 204, {});
  if (request.url === '/' && request.method === 'GET') {
    return json(response, 200, {
      ok: true,
      service: 'sezapay-payment-platform',
      health: '/health',
      apiVersion: 'v1'
    });
  }
  if (request.url === '/health' && request.method === 'GET') return json(response, 200, { ok: true, service: 'sezapay-payment-platform', providers: providers.list(), cardPrograms: cardPrograms.list() });
  if (request.url === '/test/h10/mock-topup' && request.method === 'POST') {
    if (isProduction || process.env.SEZAPAY_ENABLE_H10_MOCK_TOPUP !== 'true' || process.env.H10_MOCK_TOPUP_ENV !== 'TEST') return json(response, 404, { ok: false, error: 'H10 mock top-up is unavailable.' });
    const result = h10MockTopup.execute(parseJson(await rawBodyOf(request)));
    return json(response, result.replayed ? 200 : 201, { ok: true, ...result });
  }
    if (request.url === '/api/auth/login' && request.method === 'POST') {
    if (!localDevAuthEnabled) return json(response, 404, { ok: false, error: 'Local development authentication is disabled.' });
    const payload = parseJson(await rawBodyOf(request));
    // POS keyboards may normalize alphabetic input to lowercase.  This is a
    // local-development-only identity, so normalize its non-secret access code
    // while keeping the PIN comparison exact.
    const submittedAccessCode = String(payload.accessCode || '').trim().toUpperCase();
    const expectedAccessCode = localDevAccessCode.toUpperCase();
    if (process.env.SEZAPAY_LOCAL_AUTH_TRACE === 'true') {
      console.info('[local-auth-trace]', JSON.stringify({
        remoteAddress: request.socket.remoteAddress,
        accessCodeMatches: submittedAccessCode === expectedAccessCode,
        submittedPinLength: String(payload.pin || '').trim().length,
        expectedPinLength: localDevPin.length,
        hasDeviceInfo: Boolean(payload.deviceInfo),
        platform: String(payload.platform || ''),
      }));
    }
    if (submittedAccessCode !== expectedAccessCode || String(payload.pin || '').trim() !== localDevPin) {
      return json(response, 401, { ok: false, error: 'Invalid local development credentials.' });
    }
    const sessionToken = crypto.randomBytes(24).toString('base64url');
    return json(response, 200, {
      ok: true,
      developmentOnly: true,
      resellerId: 'SEZA-LOCAL-ADMIN',
      agentName: 'Local Development Admin',
      token: sessionToken,
      sessionToken,
      canTransfer: false,
      services: {
        sezapay: true,
        unibank: true,
        sogebank: true,
        esim: true,
        moncash: true,
        natcash: true,
        topup: true,
        boutik: true,
        wooliber: true,
        ria: true,
        transfert: false,
      },
      balanceHTG: 0,
    });
  }
  try {
    const webhook = request.url.match(/^\/v1\/providers\/([^/]+)\/webhooks$/);
    if (webhook && request.method === 'POST') {
      const rawBody = await rawBodyOf(request);
      const payload = parseJson(rawBody);
      const result = await payments.receiveProviderCallback({
        provider: decodeURIComponent(webhook[1]),
        callbackId: String(request.headers['x-provider-event-id'] || payload.callbackId || ''),
        transactionId: payload.transactionId,
        event: payload.event,
        payload,
        signature: String(request.headers['x-provider-signature'] || ''),
        rawBody,
        headers: request.headers
      }, { actor: `provider:${decodeURIComponent(webhook[1])}` });
      return json(response, result.replayed ? 200 : 202, { ok: true, replayed: result.replayed, transaction: result.transaction });
    }
    const identity = identityOf(request);
    const actor = identity.subject;
    const caseAction = request.url.match(/^\/v1\/cases\/([^/]+)\/(approve|reject|execute|review|decision)$/);
    if (caseAction && request.method === 'POST') {
      if (!(store instanceof PostgresPaymentStore)) throw new PaymentDomainError('DURABLE_STORAGE_REQUIRED', 'Case actions require durable PostgreSQL storage.', 503);
      const [, caseId, action] = caseAction; const current = store.getCase(decodeURIComponent(caseId));
      if (!current) throw new PaymentDomainError('NOT_FOUND', 'Case not found.', 404);
      const payload = parseJson(await rawBodyOf(request)); const privileged = identity.roles.includes('SUPPORT') || identity.roles.includes('COMPLIANCE') || identity.roles.includes('FINANCE') || identity.roles.includes('OPERATIONS');
      if (!privileged) throw new PaymentDomainError('FORBIDDEN', 'Privileged case action required.', 403);
      if ((action === 'approve' || action === 'reject' || action === 'execute') && !['REFUND', 'REVERSAL'].includes(current.kind)) throw new PaymentDomainError('INVALID_CASE', 'Refund or reversal case required.', 409);
      if (action === 'approve') { requireDifferentApprover(current.customerReference, actor); if (current.status !== 'OPEN') throw new PaymentDomainError('INVALID_CASE_TRANSITION', 'Approval requires open request.', 409); store.transitionCaseAtomic(current.id, current.status, { action: 'APPROVED', actor, note: String(payload.reason || ''), occurredAt: new Date().toISOString() }); return json(response, 200, { ok: true, status: 'APPROVED' }); }
      if (action === 'reject') { requireDifferentApprover(current.customerReference, actor); if (current.status !== 'OPEN') throw new PaymentDomainError('INVALID_CASE_TRANSITION', 'Rejection requires open request.', 409); store.transitionCaseAtomic(current.id, current.status, { action: 'REJECTED', actor, note: String(payload.reason || ''), occurredAt: new Date().toISOString() }); return json(response, 200, { ok: true, status: 'REJECTED' }); }
      if (action === 'execute') { if (current.status !== 'APPROVED') throw new PaymentDomainError('INVALID_CASE_TRANSITION', 'Execution requires approval.', 409); const executionId = store.reserveCaseExecution(current.id, actor); if (!executionId) throw new PaymentDomainError('DUPLICATE_EXECUTION', 'Execution already reserved.', 409); try { const result = await new TestCaseExecutor().execute({ caseId: current.id }); store.completeCaseExecution(executionId, result); return json(response, 200, { ok: true, status: 'COMPLETED' }); } catch (error) { store.completeCaseExecution(executionId, { error: error.message }, true); throw error; } }
      if (!['DISPUTE'].includes(current.kind)) throw new PaymentDomainError('INVALID_CASE', 'Dispute case required.', 409);
      const next = action === 'review' ? 'INVESTIGATING' : payload.outcome;
      const updated = transitionCase({ ...current, events: [] }, next, { actor, note: payload.reason }); store.transitionCaseAtomic(current.id, current.status, updated.events.at(-1)); return json(response, 200, { ok: true, status: next });
    }
    const caseTransition = request.url.match(/^\/v1\/cases\/([^/]+)\/transitions$/);
    if (caseTransition && request.method === 'POST') {
      if (!(store instanceof PostgresPaymentStore)) throw new PaymentDomainError('DURABLE_STORAGE_REQUIRED', 'Consumer cases require durable PostgreSQL storage.', 503);
      const current = store.getCase(decodeURIComponent(caseTransition[1]));
      if (!current) throw new PaymentDomainError('NOT_FOUND', 'Case not found.', 404);
      const payload = parseJson(await rawBodyOf(request));
      const privileged = identity.roles.includes('SUPPORT') || identity.roles.includes('COMPLIANCE');
      if (!privileged) throw new PaymentDomainError('FORBIDDEN', 'Only support or compliance may transition cases.', 403);
      if (current.kind === 'DISPUTE' && !['ACKNOWLEDGED', 'INVESTIGATING', 'ESCALATED', 'RESOLVED'].includes(payload.status)) throw new PaymentDomainError('INVALID_CASE_TRANSITION', 'Dispute outcome is not allowed.', 409);
      const updated = transitionCase({ ...current, events: [] }, payload.status, { actor, note: payload.reason });
      const event = updated.events[updated.events.length - 1];
      store.transitionCaseAtomic(current.id, current.status, event);
      return json(response, 200, { ok: true, case: { ...updated, events: undefined } });
    }
    const caseRead = request.url.match(/^\/v1\/cases\/([^/]+)$/);
    if (caseRead && request.method === 'GET') {
      if (!(store instanceof PostgresPaymentStore)) throw new PaymentDomainError('DURABLE_STORAGE_REQUIRED', 'Consumer cases require durable PostgreSQL storage.', 503);
      const record = store.getCase(decodeURIComponent(caseRead[1]));
      if (!record) throw new PaymentDomainError('NOT_FOUND', 'Case not found.', 404);
      const privileged = identity.roles.includes('SUPPORT') || identity.roles.includes('COMPLIANCE');
      if (!privileged && record.customerReference !== identity.subject) throw new PaymentDomainError('FORBIDDEN', 'Case access denied.', 403);
      return json(response, 200, { ok: true, case: record });
    }
    if (request.url === '/v1/cases' && request.method === 'GET') {
      if (!(store instanceof PostgresPaymentStore)) throw new PaymentDomainError('DURABLE_STORAGE_REQUIRED', 'Consumer cases require durable PostgreSQL storage.', 503);
      return json(response, 200, { ok: true, cases: store.listCases(identity.subject) });
    }
    if (request.url === '/v1/cases' && request.method === 'POST') {
      const payload = parseJson(await rawBodyOf(request));
      requirePermission(identity, Permissions.COMPLAINT_CREATE);
      if (!(store instanceof PostgresPaymentStore)) throw new PaymentDomainError('DURABLE_STORAGE_REQUIRED', 'Consumer cases require durable PostgreSQL storage.', 503);
      const kind = payload.kind || 'COMPLAINT';
      if (['DISPUTE', 'REFUND', 'REVERSAL'].includes(kind)) {
        const payment = store.getTransaction(payload.transactionId);
        if (!payment) throw new PaymentDomainError('NOT_FOUND', 'Payment not found.', 404);
        if (payment.customerReference !== identity.subject) throw new PaymentDomainError('FORBIDDEN', 'Payment ownership required.', 403);
      }
      const record = createCase({ id: store.newId('case'), kind, customerReference: identity.subject, transactionId: payload.transactionId, summary: payload.summary, actor });
      store.saveCase(record);
      return json(response, 201, { ok: true, case: record });
    }
    if (request.url === '/v1/payments' && request.method === 'POST') {
      const payload = parseJson(await rawBodyOf(request));
      requirePermission(identity, Permissions.PAYMENT_CREATE, { merchantId: payload.merchantId });
      const idempotencyKey = String(request.headers['idempotency-key'] || payload.idempotencyKey || '');
      // The risk decision is made before any payment intent is persisted or a
      // provider can be invoked. Future authorised rails must preserve this
      // boundary rather than exposing a bypass endpoint.
      const risk = assess({ transaction: payload, recent: [], limits: { perTransactionMinor: Number(process.env.PAYMENT_PLATFORM_MAX_TRANSACTION_MINOR || 0) || undefined } });
      if (risk.decision === 'DECLINE') return json(response, 403, { ok: false, error: 'Payment declined by risk control.', risk: risk.rationale });
      const result = payments.createPayment({ ...payload, idempotencyKey }, { actor });
      store.appendAudit({ id: store.newId('audit'), transactionId: result.transaction.id, action: 'RISK_DECISION', actor: 'risk-engine', occurredAt: new Date().toISOString(), metadata: risk });
      return json(response, result.replayed ? 200 : 201, { ok: true, replayed: result.replayed, transaction: result.transaction, risk: risk.decision });
    }
    if (request.url === '/v1/pos/local-acceptances' && request.method === 'POST') {
      return json(response, 201, { ok: true, localAcceptance: payments.recordLocalAcceptance(parseJson(await rawBodyOf(request)), { actor }) });
    }
    const match = request.url.match(/^\/v1\/payments\/([^/]+)\/(authorize|capture|settle)$/);
    if (match && request.method === 'POST') {
      const [, transactionId, action] = match;
      const payload = parseJson(await rawBodyOf(request));
      const transaction = action === 'authorize' ? await payments.authorize(transactionId, { actor, paymentToken: payload.paymentToken }) : action === 'capture' ? await payments.capture(transactionId, { actor }) : payments.markSettled(transactionId, { actor, settlementReference: payload.settlementReference });
      return json(response, 200, { ok: true, transaction });
    }
    if (request.url === '/v1/reconciliation/run' && request.method === 'POST') return json(response, 200, { ok: true, results: reconcile(parseJson(await rawBodyOf(request))) });
    return json(response, 404, { ok: false, error: 'Not found.' });
  } catch (error) {
    const isDomain = error instanceof PaymentDomainError;
    return json(response, isDomain ? error.statusCode : 500, { ok: false, error: isDomain ? error.message : 'Internal server error.', code: isDomain ? error.code : 'INTERNAL_ERROR' });
  }
});

server.listen(port, host, () => console.log(`SezaPay payment platform listening on http://${host}:${port}`));
