'use strict';

const { PaymentDomainError } = require('./lifecycle');
const CaseStatus = Object.freeze({ OPEN: 'OPEN', ACKNOWLEDGED: 'ACKNOWLEDGED', INVESTIGATING: 'INVESTIGATING', ESCALATED: 'ESCALATED', RESOLVED: 'RESOLVED', CLOSED: 'CLOSED' });
const allowed = Object.freeze({ OPEN: ['ACKNOWLEDGED', 'ESCALATED'], ACKNOWLEDGED: ['INVESTIGATING', 'ESCALATED'], INVESTIGATING: ['ESCALATED', 'RESOLVED'], ESCALATED: ['INVESTIGATING', 'RESOLVED'], RESOLVED: ['CLOSED'], CLOSED: [] });
function disclosure({ amountMinor, feeMinor = 0, currency, termsVersion }) {
  if (!Number.isInteger(amountMinor) || !Number.isInteger(feeMinor) || feeMinor < 0 || !currency || !termsVersion) throw new PaymentDomainError('INVALID_DISCLOSURE', 'Amount, fee, currency and terms version are required for disclosure.');
  return Object.freeze({ amountMinor, feeMinor, totalMinor: amountMinor + feeMinor, currency, termsVersion, disclosedAt: new Date().toISOString() });
}
function createCase({ id, kind, customerReference, transactionId, summary, actor, now = new Date().toISOString() }) {
  if (!id || !['COMPLAINT', 'DISPUTE', 'REFUND', 'REVERSAL'].includes(kind) || !customerReference || !summary || !actor) throw new PaymentDomainError('INVALID_CASE', 'Case identity, kind, customer, summary and actor are required.');
  return { id, reference: `SZ-${kind.slice(0, 3)}-${id}`, kind, customerReference, transactionId: transactionId || null, summary, status: CaseStatus.OPEN, createdAt: now, updatedAt: now, events: [{ action: 'OPENED', actor, occurredAt: now }] };
}
function transitionCase(caseRecord, to, { actor, note, now = new Date().toISOString() } = {}) {
  if (!actor || !(allowed[caseRecord.status] || []).includes(to)) throw new PaymentDomainError('INVALID_CASE_TRANSITION', 'Case transition is not allowed.', 409);
  return { ...caseRecord, status: to, updatedAt: now, events: [...caseRecord.events, { action: to, actor, note: String(note || ''), occurredAt: now }] };
}
module.exports = { CaseStatus, disclosure, createCase, transitionCase };
