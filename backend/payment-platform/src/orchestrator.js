'use strict';

const crypto = require('crypto');
const { PaymentStatus, AcceptanceState, PaymentDomainError, assertTransition } = require('./lifecycle');
const { requireTransaction } = require('./store');

const allowedCurrencies = new Set(['HTG', 'USD']);

class PaymentOrchestrator {
  constructor({ store, providers, clock = () => new Date() }) {
    this.store = store;
    this.providers = providers;
    this.clock = clock;
  }

  createPayment(request, { actor = 'system' } = {}) {
    const normalized = normalizePaymentRequest(request);
    const scope = `${normalized.merchantId}:${normalized.idempotencyKey}`;
    const fingerprint = stableHash(normalized);
    const prior = this.store.getIdempotency(scope);
    if (prior) {
      if (prior.fingerprint !== fingerprint) {
        throw new PaymentDomainError('IDEMPOTENCY_CONFLICT', 'Idempotency key was already used with different payment data.', 409);
      }
      return { transaction: requireTransaction(this.store, prior.transactionId), replayed: true };
    }
    const provider = this.providers.get(normalized.provider);
    const now = this.clock().toISOString();
    const transaction = {
      id: this.store.newId('pay'),
      merchantId: normalized.merchantId,
      terminalId: normalized.terminalId,
      customerReference: normalized.customerReference,
      customerSessionReference: normalized.customerSessionReference,
      provider: provider.id,
      paymentRail: provider.id,
      providerTransactionId: null,
      externalRailTransactionId: null,
      providerEvidence: null,
      currency: normalized.currency,
      amountMinor: normalized.amountMinor,
      feeMinor: normalized.feeMinor,
      netAmountMinor: normalized.amountMinor - normalized.feeMinor,
      status: PaymentStatus.CREATED,
      acceptanceState: AcceptanceState.SERVER_CONFIRMED,
      settlementStatus: 'NOT_STARTED',
      reconciliationStatus: 'UNKNOWN',
      idempotencyKey: normalized.idempotencyKey,
      paymentMethod: normalized.paymentMethod,
      createdAt: now,
      authorizationAt: null,
      settlementAt: null,
      finalStatusAt: null,
      reconciliationAt: null,
      updatedAt: now
    };
    if (typeof this.store.createPaymentAtomically === 'function') {
      const occurredAt = this.clock().toISOString();
      const atomic = this.store.createPaymentAtomically(transaction, { id: this.store.newId('ledger'), transactionId: transaction.id, merchantId: transaction.merchantId, terminalId: transaction.terminalId, customerSessionReference: transaction.customerSessionReference, provider: transaction.provider, paymentRail: transaction.paymentRail, currency: transaction.currency, amountMinor: transaction.amountMinor, feeMinor: transaction.feeMinor, netAmountMinor: transaction.netAmountMinor, status: PaymentStatus.CREATED, settlementStatus: transaction.settlementStatus, reconciliationStatus: transaction.reconciliationStatus, idempotencyKey: transaction.idempotencyKey, occurredAt, metadata: { from: null, source: normalized.source } }, fingerprint);
      if (atomic.fingerprint !== fingerprint) throw new PaymentDomainError('IDEMPOTENCY_CONFLICT', 'Idempotency key was already used with different payment data.', 409);
      if (atomic.replayed) return { transaction: atomic.transaction, replayed: true };
    } else {
      this.store.saveTransaction(transaction);
      this.store.saveIdempotency(scope, { transactionId: transaction.id, fingerprint });
    }
    if (typeof this.store.createPaymentAtomically !== 'function') this.#recordTransition({ transaction, from: null, to: PaymentStatus.CREATED, actor, metadata: { source: normalized.source } });
    return { transaction, replayed: false };
  }

  /** A terminal may record local acceptance but must not claim server confirmation or settlement offline. */
  recordLocalAcceptance({ merchantId, terminalId, localReference, amountMinor, currency = 'HTG' }, { actor = 'terminal' } = {}) {
    assertNonEmpty(merchantId, 'merchantId');
    assertNonEmpty(terminalId, 'terminalId');
    assertNonEmpty(localReference, 'localReference');
    assertAmount(amountMinor);
    assertCurrency(currency);
    const now = this.clock().toISOString();
    const record = { id: this.store.newId('local'), merchantId, terminalId, localReference, amountMinor, currency, acceptanceState: AcceptanceState.LOCAL_ACCEPTED, createdAt: now };
    this.store.appendAudit({ id: this.store.newId('audit'), transactionId: record.id, action: 'LOCAL_ACCEPTED', actor, occurredAt: now, metadata: { terminalId, localReference } });
    return record;
  }

  async authorize(transactionId, { actor = 'system', paymentToken } = {}) {
    let transaction = requireTransaction(this.store, transactionId);
    // Durable stores alone decide whether an execution attempt may proceed.
    // A reservation conflict or database rollback throws before any provider call.
    const reservation = typeof this.store.reservePaymentExecution === 'function'
      ? this.store.reservePaymentExecution(transaction)
      : null;
    if (transaction.status === PaymentStatus.CREATED) {
      transaction = this.transition(transaction, PaymentStatus.PAYMENT_INITIATED, { actor });
    }
    if (transaction.status === PaymentStatus.PAYMENT_INITIATED) {
      transaction = this.transition(transaction, PaymentStatus.ROUTING, { actor: 'payment-router' });
    }
    transaction = this.transition(transaction, PaymentStatus.AUTHORIZATION_PENDING, { actor });
    try {
      const result = await this.providers.get(transaction.provider).authorize({ transaction, paymentToken, reservationId: reservation?.id || null });
      const next = result.approved ? PaymentStatus.AUTHORIZED : PaymentStatus.DECLINED;
      if (reservation && typeof this.store.persistPaymentExecutionResult === 'function') {
        this.store.persistPaymentExecutionResult({
          reservationId: reservation.id,
          providerReference: result.providerTransactionId || null,
          paymentStatus: next,
          result: providerEvidenceFrom(result) || {}
        });
        return requireTransaction(this.store, transaction.id);
      }
      return this.transition(transaction, next, {
        actor: `provider:${transaction.provider}`,
        providerTransactionId: result.providerTransactionId,
        providerEvidence: providerEvidenceFrom(result),
        metadata: { reason: result.reason, reservationId: reservation?.id || null }
      });
    } catch (error) {
      if (error instanceof PaymentDomainError) throw error;
      return this.transition(transaction, PaymentStatus.FAILED, { actor: `provider:${transaction.provider}`, metadata: { error: 'provider_authorization_error' } });
    }
  }

  async capture(transactionId, { actor = 'system' } = {}) {
    let transaction = requireTransaction(this.store, transactionId);
    transaction = this.transition(transaction, PaymentStatus.CAPTURE_PENDING, { actor });
    try {
      const result = await this.providers.get(transaction.provider).capture({ transaction });
      if (!result.captured) return this.transition(transaction, PaymentStatus.FAILED, { actor: `provider:${transaction.provider}`, metadata: { reason: result.reason } });
      transaction = this.transition(transaction, PaymentStatus.CAPTURED, {
        actor: `provider:${transaction.provider}`,
        providerTransactionId: result.providerTransactionId,
        providerEvidence: providerEvidenceFrom(result)
      });
      return this.transition(transaction, PaymentStatus.SETTLEMENT_PENDING, { actor: 'settlement-service', settlementStatus: 'PENDING' });
    } catch (_) {
      return this.transition(transaction, PaymentStatus.FAILED, { actor: `provider:${transaction.provider}`, metadata: { error: 'provider_capture_error' } });
    }
  }

  markSettled(transactionId, { actor = 'settlement-service', settlementReference } = {}) {
    const transaction = requireTransaction(this.store, transactionId);
    return this.transition(transaction, PaymentStatus.SETTLED, { actor, settlementStatus: 'SETTLED', metadata: { settlementReference } });
  }

  complete(transactionId, { actor = 'settlement-service' } = {}) {
    return this.transition(requireTransaction(this.store, transactionId), PaymentStatus.COMPLETED, { actor });
  }

  beginReconciliation(transactionId, { actor = 'reconciliation-service' } = {}) {
    return this.transition(requireTransaction(this.store, transactionId), PaymentStatus.RECONCILIATION_PENDING, {
      actor,
      reconciliationStatus: 'PENDING'
    });
  }

  markReconciled(transactionId, { actor = 'reconciliation-service', reconciliationReference } = {}) {
    return this.transition(requireTransaction(this.store, transactionId), PaymentStatus.RECONCILED, {
      actor,
      reconciliationStatus: 'RECONCILED',
      metadata: { reconciliationReference }
    });
  }

  transition(transaction, to, { actor, providerTransactionId, settlementStatus, reconciliationStatus, providerEvidence, metadata = {} } = {}) {
    assertTransition(transaction.status, to);
    const now = this.clock().toISOString();
    const externalRailTransactionId = providerTransactionId || transaction.externalRailTransactionId;
    const finalStatuses = new Set([
      PaymentStatus.FAILED, PaymentStatus.DECLINED, PaymentStatus.CANCELLED,
      PaymentStatus.EXPIRED, PaymentStatus.REVERSED, PaymentStatus.REFUNDED,
      PaymentStatus.COMPLETED, PaymentStatus.RECONCILED
    ]);
    const updated = {
      ...transaction,
      status: to,
      providerTransactionId: externalRailTransactionId,
      externalRailTransactionId,
      providerEvidence: providerEvidence || transaction.providerEvidence,
      settlementStatus: settlementStatus || transaction.settlementStatus,
      reconciliationStatus: reconciliationStatus || transaction.reconciliationStatus,
      acceptanceState: to === PaymentStatus.SETTLED || to === PaymentStatus.COMPLETED || to === PaymentStatus.RECONCILED ? AcceptanceState.SETTLED : transaction.acceptanceState,
      authorizationAt: to === PaymentStatus.AUTHORIZED ? now : transaction.authorizationAt,
      settlementAt: to === PaymentStatus.SETTLED ? now : transaction.settlementAt,
      reconciliationAt: to === PaymentStatus.RECONCILED ? now : transaction.reconciliationAt,
      finalStatusAt: finalStatuses.has(to) ? now : transaction.finalStatusAt,
      updatedAt: now
    };
    this.store.saveTransaction(updated);
    this.#recordTransition({ transaction: updated, from: transaction.status, to, actor: actor || 'system', metadata });
    return updated;
  }

  handleProviderCallback({ provider, callbackId, transactionId, event, payload }, { actor = 'webhook-service' } = {}) {
    assertNonEmpty(callbackId, 'callbackId');
    const callbackKey = `${provider}:${callbackId}`;
    const transaction = requireTransaction(this.store, transactionId);
    if (!this.store.markCallbackOnce(callbackKey, transactionId)) return { transaction, replayed: true };
    if (transaction.provider !== provider) throw new PaymentDomainError('PROVIDER_MISMATCH', 'Provider does not own this transaction.', 422);
    const target = callbackEventStatus(event);
    const updated = this.transition(transaction, target, { actor, providerTransactionId: payload?.providerTransactionId, metadata: { callbackId } });
    return { transaction: updated, replayed: false };
  }

  /**
   * Provider callbacks are authenticated by the adapter before their event ID
   * is recorded for replay protection or allowed to affect a payment.
   */
  async receiveProviderCallback({ provider, callbackId, transactionId, event, payload, signature, rawBody, headers }, { actor = 'webhook-service' } = {}) {
    const adapter = this.providers.get(provider);
    const verified = await adapter.verifyWebhook({ callbackId, transactionId, event, payload, signature, rawBody, headers });
    if (verified !== true) {
      throw new PaymentDomainError('WEBHOOK_VERIFICATION_FAILED', 'Provider callback signature could not be verified.', 401);
    }
    return this.handleProviderCallback({ provider, callbackId, transactionId, event, payload }, { actor });
  }

  #recordTransition({ transaction, from, to, actor, metadata }) {
    const occurredAt = this.clock().toISOString();
    this.store.appendLedger({
      id: this.store.newId('ledger'), transactionId: transaction.id,
      merchantId: transaction.merchantId, terminalId: transaction.terminalId,
      customerReference: transaction.customerReference,
      customerSessionReference: transaction.customerSessionReference,
      provider: transaction.provider, paymentRail: transaction.paymentRail,
      providerTransactionId: transaction.providerTransactionId,
      externalRailTransactionId: transaction.externalRailTransactionId,
      currency: transaction.currency, amountMinor: transaction.amountMinor,
      feeMinor: transaction.feeMinor, netAmountMinor: transaction.netAmountMinor,
      status: to, settlementStatus: transaction.settlementStatus,
      reconciliationStatus: transaction.reconciliationStatus,
      idempotencyKey: transaction.idempotencyKey, occurredAt,
      metadata: { from, ...metadata }
    });
    this.store.appendAudit({ id: this.store.newId('audit'), transactionId: transaction.id, action: 'PAYMENT_STATE_TRANSITION', actor, occurredAt, metadata: { from, to, ...metadata } });
  }
}

function normalizePaymentRequest(request = {}) {
  const merchantId = assertNonEmpty(request.merchantId, 'merchantId');
  const terminalId = assertNonEmpty(request.terminalId, 'terminalId');
  const provider = assertNonEmpty(request.provider, 'provider');
  const idempotencyKey = assertNonEmpty(request.idempotencyKey, 'idempotencyKey');
  const paymentMethod = assertNonEmpty(request.paymentMethod, 'paymentMethod');
  const amountMinor = Number(request.amountMinor);
  const feeMinor = Number(request.feeMinor || 0);
  assertAmount(amountMinor);
  if (!Number.isInteger(feeMinor) || feeMinor < 0 || feeMinor > amountMinor) throw new PaymentDomainError('INVALID_FEE', 'feeMinor must be a non-negative integer no greater than amountMinor.');
  const currency = String(request.currency || 'HTG').toUpperCase();
  assertCurrency(currency);
  return {
    merchantId, terminalId, provider, idempotencyKey, paymentMethod, amountMinor,
    feeMinor, currency, customerReference: clean(request.customerReference),
    customerSessionReference: clean(request.customerSessionReference),
    source: clean(request.source) || 'api'
  };
}

function callbackEventStatus(event) {
  const map = { authorized: PaymentStatus.AUTHORIZED, declined: PaymentStatus.DECLINED, captured: PaymentStatus.CAPTURED, settled: PaymentStatus.SETTLED, failed: PaymentStatus.FAILED, disputed: PaymentStatus.DISPUTED };
  const status = map[String(event || '').toLowerCase()];
  if (!status) throw new PaymentDomainError('UNSUPPORTED_CALLBACK_EVENT', 'Unsupported provider callback event.', 422);
  return status;
}
function clean(value) { return String(value || '').trim(); }
function assertNonEmpty(value, name) { const result = clean(value); if (!result) throw new PaymentDomainError('VALIDATION_ERROR', `${name} is required.`); return result; }
function assertAmount(value) { if (!Number.isInteger(value) || value <= 0) throw new PaymentDomainError('INVALID_AMOUNT', 'amountMinor must be a positive integer.'); }
function assertCurrency(value) { if (!allowedCurrencies.has(value)) throw new PaymentDomainError('UNSUPPORTED_CURRENCY', 'Only HTG and USD are supported; currency conversion is never implicit.'); }
function stableHash(value) { return crypto.createHash('sha256').update(JSON.stringify(value)).digest('hex'); }
function providerEvidenceFrom(result = {}) {
  // Only correlation-safe metadata belongs in Seza records. Never retain raw
  // credential material, payloads, certificate details, or provider secrets.
  const evidence = {
    responseCode: clean(result.responseCode),
    correlationId: clean(result.correlationId),
    reference: clean(result.providerTransactionId),
    reason: clean(result.reason)
  };
  return Object.values(evidence).some(Boolean) ? evidence : null;
}

module.exports = { PaymentOrchestrator, normalizePaymentRequest, callbackEventStatus };
