'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { verifyBearer } = require('../src/auth');
const { requirePermission, Permissions } = require('../src/access');
function token(claims, secret = 'test-secret') { const payload = Buffer.from(JSON.stringify(claims)).toString('base64url'); return `Bearer ${payload}.${crypto.createHmac('sha256', secret).update(payload).digest('base64url')}`; }
test('server-verified identity accepts only signed allowed claims', () => {
  const identity = verifyBearer(token({ sub: 'user-1', roles: ['CUSTOMER'], merchantIds: ['merchant-1'] }), 'test-secret');
  assert.equal(identity.subject, 'user-1'); assert.deepEqual(identity.roles, ['CUSTOMER']);
});
test('identity scope prevents forged merchant and vertical permission escalation', () => {
  const customer = verifyBearer(token({ sub: 'customer-1', roles: ['CUSTOMER'], merchantIds: ['merchant-1'] }), 'test-secret');
  assert.doesNotThrow(() => requirePermission(customer, Permissions.PAYMENT_CREATE, { merchantId: 'merchant-1' }));
  assert.throws(() => requirePermission(customer, Permissions.PAYMENT_CREATE, { merchantId: 'merchant-2' }), /Forbidden/);
  assert.throws(() => requirePermission(customer, Permissions.REFUND_APPROVE, { merchantId: 'merchant-1' }), /Forbidden/);
});
test('missing malformed forged role and forged user tokens are denied', () => {
  assert.throws(() => verifyBearer('', 'test-secret'), /Authentication required/);
  assert.throws(() => verifyBearer('Bearer nope', 'test-secret'), /Authentication required/);
  assert.throws(() => verifyBearer(token({ sub: 'user-1', roles: ['ADMINISTRATOR'] }), 'test-secret'), /Invalid authentication claims/);
  assert.throws(() => verifyBearer(token({ sub: 'attacker', roles: ['ADMIN'] }, 'attacker-secret'), 'test-secret'), /Invalid authentication/);
});
