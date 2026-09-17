'use strict';

const crypto = require('crypto');
const { PaymentDomainError } = require('./lifecycle');
const { PostgresPaymentStore } = require('./store');

// This adapter deliberately has no provider registry entry, credentials, or
// network transport. PostgreSQL owns the complete synthetic lifecycle.
class H10MockTopupProvider {
  constructor({ store, environment = 'TEST' } = {}) {
    this.store = store;
    this.environment = environment;
    this.outboundProviderCallCount = 0;
  }

  execute(input = {}) {
    if (this.environment !== 'TEST') throw new PaymentDomainError('H10_TEST_ONLY', 'H10_MOCK_TOPUP is TEST-only.', 403);
    if (!(this.store instanceof PostgresPaymentStore)) throw new PaymentDomainError('DURABLE_STORAGE_REQUIRED', 'H10_MOCK_TOPUP requires PostgreSQL.', 503);
    if (input.provider !== undefined) throw new PaymentDomainError('H10_PROVIDER_FORBIDDEN', 'External provider selection is forbidden.', 400);
    const amountMinor = Number(input.amountMinor ?? input.amount);
    if (!Number.isInteger(amountMinor) || amountMinor <= 0 || String(input.currency || 'HTG').toUpperCase() !== 'HTG') throw new PaymentDomainError('INVALID_AMOUNT', 'A positive integer HTG test amount is required.', 400);
    const scenario = String(input.scenario || 'SUCCESS');
    if (!['SUCCESS', 'SIMULATED_ERROR'].includes(scenario)) throw new PaymentDomainError('INVALID_H10_SCENARIO', 'Unsupported H10 mock scenario.', 400);
    const idempotencyKey = String(input.idempotencyKey || '').trim();
    if (!idempotencyKey) throw new PaymentDomainError('VALIDATION_ERROR', 'idempotencyKey is required.', 400);
    const merchantId = String(input.merchantId || '11111111-1111-1111-1111-111111111111');
    const terminalId = String(input.terminalId || '22222222-2222-2222-2222-222222222222');
    const customerReference = String(input.customerReference || 'H10_TEST_CUSTOMER');
    const fingerprint = crypto.createHash('sha256').update(JSON.stringify({ merchantId, terminalId, customerReference, idempotencyKey, amountMinor, scenario, currency: 'HTG', provider: 'H10_MOCK_TOPUP' })).digest('hex');
    const result = this.store.executeH10MockTopup({ merchantId, terminalId, customerReference, idempotencyKey, fingerprint, amountMinor, scenario });
    return { ...result, external_provider_called: false };
  }
}

module.exports = { H10MockTopupProvider };
