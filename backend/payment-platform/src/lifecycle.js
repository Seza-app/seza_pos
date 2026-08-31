'use strict';

const PaymentStatus = Object.freeze({
  CREATED: 'CREATED',
  PAYMENT_INITIATED: 'PAYMENT_INITIATED',
  ROUTING: 'ROUTING',
  AUTHORIZATION_PENDING: 'AUTHORIZATION_PENDING',
  AUTHORIZED: 'AUTHORIZED',
  CAPTURE_PENDING: 'CAPTURE_PENDING',
  CAPTURED: 'CAPTURED',
  SETTLEMENT_PENDING: 'SETTLEMENT_PENDING',
  SETTLED: 'SETTLED',
  COMPLETED: 'COMPLETED',
  FAILED: 'FAILED',
  DECLINED: 'DECLINED',
  CANCELLED: 'CANCELLED',
  EXPIRED: 'EXPIRED',
  REVERSED: 'REVERSED',
  REFUNDED: 'REFUNDED',
  PARTIALLY_REFUNDED: 'PARTIALLY_REFUNDED',
  DISPUTED: 'DISPUTED',
  RECONCILIATION_PENDING: 'RECONCILIATION_PENDING',
  RECONCILED: 'RECONCILED'
});

const AcceptanceState = Object.freeze({
  LOCAL_ACCEPTED: 'LOCAL_ACCEPTED',
  SERVER_CONFIRMED: 'SERVER_CONFIRMED',
  SETTLED: 'SETTLED'
});

const transitions = Object.freeze({
  [PaymentStatus.CREATED]: [PaymentStatus.PAYMENT_INITIATED, PaymentStatus.CANCELLED, PaymentStatus.EXPIRED],
  [PaymentStatus.PAYMENT_INITIATED]: [PaymentStatus.ROUTING, PaymentStatus.CANCELLED, PaymentStatus.EXPIRED, PaymentStatus.FAILED],
  [PaymentStatus.ROUTING]: [PaymentStatus.AUTHORIZATION_PENDING, PaymentStatus.CANCELLED, PaymentStatus.EXPIRED, PaymentStatus.FAILED],
  [PaymentStatus.AUTHORIZATION_PENDING]: [PaymentStatus.AUTHORIZED, PaymentStatus.DECLINED, PaymentStatus.FAILED, PaymentStatus.CANCELLED, PaymentStatus.EXPIRED],
  [PaymentStatus.AUTHORIZED]: [PaymentStatus.CAPTURE_PENDING, PaymentStatus.CANCELLED, PaymentStatus.EXPIRED],
  [PaymentStatus.CAPTURE_PENDING]: [PaymentStatus.CAPTURED, PaymentStatus.FAILED],
  [PaymentStatus.CAPTURED]: [PaymentStatus.SETTLEMENT_PENDING, PaymentStatus.RECONCILIATION_PENDING, PaymentStatus.REVERSED, PaymentStatus.REFUNDED, PaymentStatus.PARTIALLY_REFUNDED, PaymentStatus.DISPUTED],
  [PaymentStatus.SETTLEMENT_PENDING]: [PaymentStatus.SETTLED, PaymentStatus.RECONCILIATION_PENDING, PaymentStatus.FAILED, PaymentStatus.DISPUTED],
  [PaymentStatus.SETTLED]: [PaymentStatus.COMPLETED, PaymentStatus.RECONCILIATION_PENDING, PaymentStatus.REVERSED, PaymentStatus.REFUNDED, PaymentStatus.PARTIALLY_REFUNDED, PaymentStatus.DISPUTED],
  [PaymentStatus.COMPLETED]: [PaymentStatus.RECONCILIATION_PENDING, PaymentStatus.REVERSED, PaymentStatus.REFUNDED, PaymentStatus.PARTIALLY_REFUNDED, PaymentStatus.DISPUTED],
  [PaymentStatus.PARTIALLY_REFUNDED]: [PaymentStatus.PARTIALLY_REFUNDED, PaymentStatus.REFUNDED, PaymentStatus.DISPUTED],
  [PaymentStatus.RECONCILIATION_PENDING]: [PaymentStatus.RECONCILED, PaymentStatus.COMPLETED, PaymentStatus.FAILED],
  [PaymentStatus.RECONCILED]: [PaymentStatus.REVERSED, PaymentStatus.REFUNDED, PaymentStatus.PARTIALLY_REFUNDED, PaymentStatus.DISPUTED],
  [PaymentStatus.FAILED]: [],
  [PaymentStatus.DECLINED]: [],
  [PaymentStatus.CANCELLED]: [],
  [PaymentStatus.EXPIRED]: [],
  [PaymentStatus.REVERSED]: [],
  [PaymentStatus.REFUNDED]: [],
  [PaymentStatus.DISPUTED]: []
});

function canTransition(from, to) {
  return Boolean(transitions[from] && transitions[from].includes(to));
}

function assertTransition(from, to) {
  if (!canTransition(from, to)) {
    throw new PaymentDomainError('INVALID_TRANSITION', `Cannot transition ${from} to ${to}.`);
  }
}

class PaymentDomainError extends Error {
  constructor(code, message, statusCode = 400) {
    super(message);
    this.name = 'PaymentDomainError';
    this.code = code;
    this.statusCode = statusCode;
  }
}

module.exports = { PaymentStatus, AcceptanceState, PaymentDomainError, canTransition, assertTransition };
