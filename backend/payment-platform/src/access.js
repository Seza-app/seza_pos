'use strict';

const Roles = Object.freeze({ CUSTOMER: 'CUSTOMER', AGENT: 'AGENT', SUPPORT: 'SUPPORT', OPERATIONS: 'OPERATIONS', COMPLIANCE: 'COMPLIANCE', FINANCE: 'FINANCE', ADMIN: 'ADMIN', AUDITOR: 'AUDITOR' });
const Permissions = Object.freeze({
  PAYMENT_CREATE: 'payment:create', TRANSACTION_READ: 'transaction:read', REFUND_REQUEST: 'refund:request',
  REFUND_APPROVE: 'refund:approve', REVERSAL_EXECUTE: 'reversal:execute', RECONCILE_RUN: 'reconcile:run',
  RECONCILE_RESOLVE: 'reconcile:resolve', COMPLAINT_CREATE: 'complaint:create', COMPLAINT_MANAGE: 'complaint:manage',
  COMPLIANCE_REVIEW: 'compliance:review', RISK_HOLD: 'risk:hold', CONFIGURE: 'configuration:write', AUDIT_READ: 'audit:read'
});
const grants = Object.freeze({
  [Roles.CUSTOMER]: [Permissions.PAYMENT_CREATE, Permissions.TRANSACTION_READ, Permissions.REFUND_REQUEST, Permissions.COMPLAINT_CREATE],
  [Roles.AGENT]: [Permissions.PAYMENT_CREATE, Permissions.TRANSACTION_READ, Permissions.COMPLAINT_CREATE],
  [Roles.SUPPORT]: [Permissions.TRANSACTION_READ, Permissions.COMPLAINT_MANAGE],
  [Roles.OPERATIONS]: [Permissions.TRANSACTION_READ, Permissions.REVERSAL_EXECUTE, Permissions.RECONCILE_RUN, Permissions.RECONCILE_RESOLVE],
  [Roles.COMPLIANCE]: [Permissions.TRANSACTION_READ, Permissions.COMPLAINT_MANAGE, Permissions.COMPLIANCE_REVIEW, Permissions.RISK_HOLD, Permissions.AUDIT_READ],
  [Roles.FINANCE]: [Permissions.TRANSACTION_READ, Permissions.REFUND_APPROVE, Permissions.RECONCILE_RUN, Permissions.RECONCILE_RESOLVE, Permissions.AUDIT_READ],
  [Roles.ADMIN]: [Permissions.CONFIGURE, Permissions.AUDIT_READ],
  [Roles.AUDITOR]: [Permissions.TRANSACTION_READ, Permissions.AUDIT_READ]
});

function authorize(principal, permission, { merchantId } = {}) {
  if (!principal || !Array.isArray(principal.roles) || !principal.subject) return false;
  if (merchantId && principal.merchantIds && !principal.merchantIds.includes(merchantId) && !principal.roles.includes(Roles.ADMIN)) return false;
  return principal.roles.some((role) => (grants[role] || []).includes(permission));
}
function requirePermission(principal, permission, scope) {
  if (!authorize(principal, permission, scope)) {
    const error = new Error('Forbidden'); error.code = 'FORBIDDEN'; error.statusCode = 403; throw error;
  }
}
function requireDifferentApprover(requestedBy, approvedBy) {
  if (!requestedBy || requestedBy === approvedBy) { const error = new Error('Maker-checker separation required'); error.code = 'SEPARATION_OF_DUTIES'; error.statusCode = 409; throw error; }
}
module.exports = { Roles, Permissions, authorize, requirePermission, requireDifferentApprover };
