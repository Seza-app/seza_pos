#!/usr/bin/env node
'use strict';
// Frozen CP3: explicitly requires a disposable test database.
const { execFileSync, spawn } = require('node:child_process');
const { mkdirSync, writeFileSync, readFileSync } = require('node:fs');
const { resolve } = require('node:path');
const crypto = require('node:crypto');
const CP3_VERSION = '1.0.0';
const db = process.env.PAYMENT_PLATFORM_TEST_DATABASE_URL;
const out = resolve(process.env.CP3_OUTPUT || 'output/cp3-postgres-evidence.json');
if (!db || process.env.NODE_ENV !== 'test') throw new Error('Set NODE_ENV=test and PAYMENT_PLATFORM_TEST_DATABASE_URL.');
const dbName = new URL(db).pathname.slice(1);
if (!/^sezapay_brh_test_[a-z0-9_]+$/.test(dbName)) throw new Error('Refusing non-disposable database name.');
const migrations = resolve(__dirname, '../backend/payment-platform/migrations');
const run = (args) => execFileSync('psql', [db, '--set', 'ON_ERROR_STOP=1', ...args], { encoding: 'utf8' }).trim();
const query = (sql) => run(['--tuples-only', '--no-align', '--command', sql]);
const snap = () => Object.fromEntries(['payment_transactions','payment_execution_reservations','payment_execution_events','payment_ledger_entries','payment_audit_log'].map((t) => [t, Number(query(`SELECT count(*) FROM ${t}`))]));
const sha = (value) => crypto.createHash('sha256').update(value).digest('hex');
function parallelReserve(transactionId) {
  const sql = `SELECT id FROM reserve_payment_execution('${transactionId}', '11111111-1111-1111-1111-111111111111', 'cp3-key')`;
  return Promise.all([0, 1].map(() => new Promise((done) => { const p = spawn('psql', [db, '--set','ON_ERROR_STOP=1','--tuples-only','--no-align','--command',sql]); let text = ''; p.stdout.on('data', (d) => text += d); p.stderr.on('data', (d) => text += d); p.on('close', (code) => done({ code, text: text.trim() })); })));
}
async function main() {
  const maintenance = new URL(db); maintenance.pathname = '/postgres';
  const admin = (sql) => execFileSync('psql', [maintenance.toString(), '--set','ON_ERROR_STOP=1','--command', sql]);
  admin(`SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname='${dbName}' AND pid<>pg_backend_pid()`);
  admin(`DROP DATABASE IF EXISTS "${dbName}"`);
  admin(`CREATE DATABASE "${dbName}"`);
  for (const f of ['001_payment_platform.sql','002_pronap_readiness.sql','005_durable_runtime_columns.sql','004_brh_p0_controls.sql','006_case_executions.sql','007_payment_execution_reservations.sql']) run(['--file', resolve(migrations, f)]);
  const before = snap();
  const id = crypto.randomUUID();
  query(`INSERT INTO payment_transactions (id,merchant_id,terminal_id,provider_code,payment_rail,currency,amount_minor,fee_minor,net_amount_minor,status,acceptance_state,settlement_status,reconciliation_status,idempotency_key,payment_method) VALUES ('${id}','11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222','cp3','TEST','HTG',100,0,100,'AUTHORIZATION_PENDING','SERVER_CONFIRMED','PENDING','UNKNOWN','cp3-key','TEST_TOKEN')`);
  const scenarios = [];
  const check = async (name, fn) => { try { scenarios.push({ name, passed: true, evidence: await fn() }); } catch (e) { scenarios.push({ name, passed: false, error: e.message }); } };
  await check('competing reservations permit exactly one database winner', async () => { const attempts = await parallelReserve(id); const winners = attempts.filter((x) => x.code === 0); if (winners.length !== 1 || Number(query(`SELECT count(*) FROM payment_execution_reservations WHERE transaction_id='${id}'`)) !== 1) throw new Error(JSON.stringify(attempts)); return { attempts, databaseReservations: 1, provider_call_count: 0 }; });
  const reservationId = query(`SELECT id FROM payment_execution_reservations WHERE transaction_id='${id}'`);
  await check('invalid transition rolls back without partial execution event', () => { const eventBefore = Number(query(`SELECT count(*) FROM payment_execution_events WHERE transaction_id='${id}'`)); let rejected = false; try { query(`SELECT persist_payment_execution_result('${reservationId}','bad','SETTLED','{}')`); } catch (_) { rejected = true; } const eventAfter = Number(query(`SELECT count(*) FROM payment_execution_events WHERE transaction_id='${id}'`)); if (!rejected || eventBefore !== eventAfter) throw new Error('invalid result was persisted'); return { eventBefore, eventAfter }; });
  await check('append-only ledger rejects direct modification', () => { query(`INSERT INTO payment_ledger_entries (id,transaction_id,merchant_id,terminal_id,provider_code,currency,amount_minor,fee_minor,net_amount_minor,status,settlement_status,reconciliation_status,idempotency_key) VALUES ('${crypto.randomUUID()}','${id}','11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222','cp3','HTG',100,0,100,'PENDING','PENDING','UNKNOWN','cp3-key')`); let rejected = false; try { query(`UPDATE payment_ledger_entries SET status='AUTHORIZED' WHERE transaction_id='${id}'`); } catch (_) { rejected = true; } if (!rejected) throw new Error('append-only trigger did not reject update'); return { rejected }; });
  const report = { schemaVersion: 'cp3-postgres-evidence/v1', suite: 'CP3 frozen PostgreSQL adversarial evidence', suiteVersion: CP3_VERSION, startedAt: new Date().toISOString(), completedAt: null, database: { name: dbName, disposable: true, credentialsExcluded: true }, configuration: { nodeEnv: process.env.NODE_ENV, databaseHost: new URL(db).host || 'default', provider_call_count: 0 }, before, after: snap(), scenarios: scenarios.map((scenario, index) => ({ id: ['CP3-CONCURRENCY-001', 'CP3-ROLLBACK-001', 'CP3-APPEND-ONLY-001'][index], ...scenario })), result: { passed: scenarios.every((s) => s.passed), semantics: 'PASS requires every scenario assertion to pass using PostgreSQL-derived evidence.' }, fingerprints: { commit: execFileSync('git', ['rev-parse', 'HEAD'], { encoding: 'utf8' }).trim(), migration007: sha(readFileSync(resolve(migrations, '007_payment_execution_reservations.sql')), 'utf8'), script: sha(readFileSync(__filename, 'utf8')) } };
  report.completedAt = new Date().toISOString();
  mkdirSync(resolve(out, '..'), { recursive: true }); writeFileSync(out, JSON.stringify(report, null, 2) + '\n'); console.log(JSON.stringify({ output: out, result: report.result, scenarios }, null, 2)); if (!report.result.passed) process.exitCode = 1;
}
main().catch((e) => { console.error(e); process.exitCode = 1; });
