'use strict';

const http = require('http');
const crypto = require('crypto');
const { InMemoryPaymentStore } = require('./store');
const { PaymentOrchestrator } = require('./orchestrator');
const { ProviderRegistry, PendingAuthorizationAdapter, PronapRail } = require('./providers');
const { CardProgramRegistry, PendingCardProgramAdapter } = require('./cards');
const { PaymentDomainError } = require('./lifecycle');
const { reconcile } = require('./reconciliation');

const store = new InMemoryPaymentStore();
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
const port = Number(process.env.PAYMENT_PLATFORM_PORT || 8788);
const host = process.env.PAYMENT_PLATFORM_HOST || '0.0.0.0';

function json(response, statusCode, body) {
  response.writeHead(statusCode, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  response.end(JSON.stringify(body));
}

function allowRequest(request) {
  const configuredToken = String(process.env.PAYMENT_PLATFORM_API_TOKEN || '');
  if (!configuredToken) return process.env.NODE_ENV !== 'production';
  const supplied = String(request.headers.authorization || '').replace(/^Bearer\s+/i, '');
  return supplied.length === configuredToken.length && crypto.timingSafeEqual(Buffer.from(supplied), Buffer.from(configuredToken));
}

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
  if (request.url === '/health' && request.method === 'GET') return json(response, 200, { ok: true, service: 'sezapay-payment-platform', providers: providers.list(), cardPrograms: cardPrograms.list() });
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
    if (!allowRequest(request)) return json(response, 401, { ok: false, error: 'Authentication required.' });
    const actor = String(request.headers['x-sezapay-actor'] || 'authenticated-api-client');
    if (request.url === '/v1/payments' && request.method === 'POST') {
      const payload = parseJson(await rawBodyOf(request));
      const idempotencyKey = String(request.headers['idempotency-key'] || payload.idempotencyKey || '');
      const result = payments.createPayment({ ...payload, idempotencyKey }, { actor });
      return json(response, result.replayed ? 200 : 201, { ok: true, replayed: result.replayed, transaction: result.transaction });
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
