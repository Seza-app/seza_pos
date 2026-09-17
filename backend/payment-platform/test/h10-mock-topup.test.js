'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { H10MockTopupProvider } = require('../src/h10-mock-topup');

test('H10 is TEST-only and refuses non-durable storage', () => {
  assert.throws(() => new H10MockTopupProvider({ environment: 'PRODUCTION' }).execute({}), { message: /TEST-only/ });
  assert.throws(() => new H10MockTopupProvider({ environment: 'TEST' }).execute({ idempotencyKey: 'x', amount: 1 }), { message: /PostgreSQL/ });
});
