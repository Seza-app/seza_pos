'use strict';

const { PaymentDomainError } = require('./lifecycle');

/**
 * Payment rails isolate regulated networks from Seza merchant/POS business
 * logic. Rails must tokenise credentials and must never receive raw card data.
 */
class PaymentRail {
  constructor({ id, displayName, integrationStatus = 'PENDING_EXTERNAL_AUTHORIZATION', environment = null }) {
    this.id = id;
    this.displayName = displayName;
    this.integrationStatus = integrationStatus;
    this.environment = environment;
  }

  async authorize() { throw new Error('authorize() must be implemented by a provider adapter.'); }
  async capture() { throw new Error('capture() must be implemented by a provider adapter.'); }
  async verifyWebhook() { throw new Error('verifyWebhook() must be implemented by a provider adapter.'); }
}

// Backward-compatible name for existing integrations and callers.
class PaymentProviderAdapter extends PaymentRail {}

class PendingAuthorizationAdapter extends PaymentRail {
  constructor({ id, displayName }) {
    super({ id, displayName, integrationStatus: 'PENDING_EXTERNAL_AUTHORIZATION' });
  }

  async authorize() {
    throw new PaymentDomainError(
      'INTEGRATION_PENDING',
      `${this.displayName} integration is pending external authorization.`,
      503
    );
  }

  async capture() { return this.authorize(); }
  async verifyWebhook() { return this.authorize(); }
}

/**
 * Boundary only: no PRONAP endpoint, protocol, certificate, credentials, or
 * status format is assumed. It is deliberately disabled until official BRH /
 * PRONAP onboarding and technical specifications are provided.
 */
class PronapRail extends PaymentRail {
  constructor({ environment = 'sandbox' } = {}) {
    const normalizedEnvironment = String(environment).toLowerCase();
    if (!['sandbox', 'production'].includes(normalizedEnvironment)) {
      throw new PaymentDomainError('INVALID_PRONAP_ENV', 'PRONAP_ENV must be sandbox or production.');
    }
    super({
      id: 'pronap',
      displayName: 'PRONAP national payment rail',
      integrationStatus: 'REQUIRES_OFFICIAL_DOCUMENTATION',
      environment: normalizedEnvironment
    });
  }

  async authorize() { return this.#notOnboarded(); }
  async capture() { return this.#notOnboarded(); }
  async verifyWebhook() { return this.#notOnboarded(); }
  async reverse() { return this.#notOnboarded(); }
  async refund() { return this.#notOnboarded(); }
  async reconcile() { return this.#notOnboarded(); }

  mapOfficialStatus() {
    throw new PaymentDomainError(
      'PRONAP_STATUS_MAPPING_UNAVAILABLE',
      'PRONAP status mapping requires official technical documentation.',
      503
    );
  }

  #notOnboarded() {
    throw new PaymentDomainError(
      'PRONAP_NOT_ONBOARDED',
      'PRONAP is not activated. Official BRH/PRONAP onboarding and technical specifications are required.',
      503
    );
  }
}

class ProviderRegistry {
  constructor(adapters = []) {
    this.adapters = new Map(adapters.map((adapter) => [adapter.id, adapter]));
  }

  get(id) {
    const adapter = this.adapters.get(id);
    if (!adapter) throw new PaymentDomainError('UNKNOWN_PROVIDER', 'Payment provider is not configured.', 422);
    return adapter;
  }

  list() {
    return [...this.adapters.values()].map(({ id, displayName, integrationStatus, environment }) => ({ id, displayName, integrationStatus, environment }));
  }
}

module.exports = { PaymentRail, PaymentProviderAdapter, PendingAuthorizationAdapter, PronapRail, ProviderRegistry };
