'use strict';

const { PaymentDomainError } = require('./lifecycle');

/**
 * Provider-neutral boundary for a future authorized card programme.
 * This module intentionally has no issuer URL, network transport, credential,
 * PAN, CVV, or card-secret handling. Those belong to an approved issuer or
 * tokenization provider after legal, programme, and security onboarding.
 */
class CardProgramAdapter {
  constructor({ id, displayName, integrationStatus = 'PENDING_EXTERNAL_AUTHORIZATION' }) {
    this.id = id;
    this.displayName = displayName;
    this.integrationStatus = integrationStatus;
  }

  async createCard() { throw new Error('createCard() must be implemented by an authorized card-program adapter.'); }
  async tokenize() { throw new Error('tokenize() must be implemented by an authorized tokenization adapter.'); }
  async updateControls() { throw new Error('updateControls() must be implemented by an authorized card-program adapter.'); }
  async authorize() { throw new Error('authorize() must be implemented by an authorized card-program adapter.'); }
  async verifyWebhook() { throw new Error('verifyWebhook() must be implemented by an authorized card-program adapter.'); }
}

class PendingCardProgramAdapter extends CardProgramAdapter {
  constructor({ id = 'future-card-program', displayName = 'Future authorized digital-card program' } = {}) {
    super({ id, displayName, integrationStatus: 'PENDING_EXTERNAL_AUTHORIZATION' });
  }

  async createCard() { return this.#notConnected(); }
  async tokenize() { return this.#notConnected(); }
  async updateControls() { return this.#notConnected(); }
  async authorize() { return this.#notConnected(); }
  async verifyWebhook() { return this.#notConnected(); }

  #notConnected() {
    throw new PaymentDomainError(
      'CARD_PROGRAM_NOT_ONBOARDED',
      'A card issuer, program manager, tokenization provider, and required authorization must be approved before digital-card operations are available.',
      503
    );
  }
}

class CardProgramRegistry {
  constructor(adapters = []) {
    this.adapters = new Map(adapters.map((adapter) => [adapter.id, adapter]));
  }

  get(id) {
    const adapter = this.adapters.get(id);
    if (!adapter) throw new PaymentDomainError('UNKNOWN_CARD_PROGRAM', 'Card program is not configured.', 422);
    return adapter;
  }

  list() {
    return [...this.adapters.values()].map(({ id, displayName, integrationStatus }) => ({ id, displayName, integrationStatus }));
  }
}

module.exports = { CardProgramAdapter, PendingCardProgramAdapter, CardProgramRegistry };
