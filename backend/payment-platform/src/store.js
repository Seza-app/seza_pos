'use strict';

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
  return `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
}

function requireTransaction(store, id) {
  const transaction = store.getTransaction(id);
  if (!transaction) throw new PaymentDomainError('NOT_FOUND', 'Transaction not found.', 404);
  return transaction;
}

module.exports = { InMemoryPaymentStore, requireTransaction };
