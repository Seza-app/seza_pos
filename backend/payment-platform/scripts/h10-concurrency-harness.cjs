'use strict';

// Usage: H10_BASE_URL=http://127.0.0.1:8799 node scripts/h10-concurrency-harness.cjs
// Sends exactly 100 identical POST requests and emits only aggregate counts.
const baseUrl = process.env.H10_BASE_URL || 'http://127.0.0.1:8799';
const idempotencyKey = process.env.H10_IDEMPOTENCY_KEY || `h10-concurrency-${Date.now()}`;
const payload = { idempotencyKey, amountMinor: 100, currency: 'HTG', scenario: 'SUCCESS' };

async function main() {
  const responses = await Promise.all(Array.from({ length: 100 }, async () => {
    const response = await fetch(`${baseUrl}/test/h10/mock-topup`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(payload) });
    const body = await response.json();
    if (!response.ok || !body.ok) throw new Error(`H10 request failed: ${response.status} ${body.error || ''}`);
    return body;
  }));
  const transactionIds = new Set(responses.map((r) => r.transaction_id));
  const reservationIds = new Set(responses.map((r) => r.reservation_id));
  const executions = responses.filter((r) => !r.replayed).length;
  const result = { requests: responses.length, logicalTransactions: transactionIds.size, executionReservations: reservationIds.size, simulatedExecutions: executions, replayed: responses.filter((r) => r.replayed).length, idempotencyKey };
  if (result.logicalTransactions !== 1 || result.executionReservations !== 1 || result.simulatedExecutions !== 1) throw new Error(JSON.stringify(result));
  process.stdout.write(`${JSON.stringify(result)}\n`);
}
main().catch((error) => { console.error(error.stack || error.message); process.exitCode = 1; });
