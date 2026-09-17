#!/usr/bin/env node
'use strict';
const { execFileSync, spawnSync } = require('node:child_process');
const { mkdirSync, readFileSync, writeFileSync } = require('node:fs');
const { resolve } = require('node:path'); const crypto = require('node:crypto');
const runId = process.env.R1_RUN_ID || `r1_${new Date().toISOString().slice(0,10).replaceAll('-','')}`;
if (!/^r1_[a-z0-9_]+$/.test(runId)) throw new Error('Invalid R1_RUN_ID');
const root = resolve(__dirname, '..'); const evidence = resolve(root, `output/r1-${runId}`); mkdirSync(evidence,{recursive:true});
const hash = (p) => crypto.createHash('sha256').update(readFileSync(p)).digest('hex');
const execute = (name, command, args, env) => { const r=spawnSync(command,args,{cwd:root,env:{...process.env,NODE_ENV:'test',...env},encoding:'utf8'}); const p=resolve(evidence,`${name}.raw.log`); writeFileSync(p,`${r.stdout||''}${r.stderr||''}`); if(r.status!==0) throw new Error(`${name} failed; see ${p}`); return p; };
const cp2Db=`postgresql:///sezapay_brh_test_${runId}_cp2?host=/tmp`; const cp3Db=`postgresql:///sezapay_brh_test_${runId}_cp3?host=/tmp`;
const startedAt=new Date().toISOString(); const cp2=execute('cp2',['npm'][0],['test','--prefix','backend/payment-platform'],{PAYMENT_PLATFORM_TEST_DATABASE_URL:cp2Db});
const cp3Json=resolve(evidence,'cp3.json'); const cp3=execute('cp3','node',['scripts/cp3-postgres-evidence.cjs'],{PAYMENT_PLATFORM_TEST_DATABASE_URL:cp3Db,CP3_OUTPUT:cp3Json});
const snapshot=execFileSync('psql',[cp3Db,'--tuples-only','--no-align','--command',"SELECT 'transactions='||count(*) FROM payment_transactions UNION ALL SELECT 'reservations='||count(*) FROM payment_execution_reservations UNION ALL SELECT 'events='||count(*) FROM payment_execution_events UNION ALL SELECT 'ledger='||count(*) FROM payment_ledger_entries"],{encoding:'utf8'}).trim().split('\n');
const files={cp2,cp3,cp3Json}; const manifest={schemaVersion:'r1-formal-evidence/v1',runId,startedAt,completedAt:new Date().toISOString(),result:'PASS',commit:execFileSync('git',['rev-parse','HEAD'],{cwd:root,encoding:'utf8'}).trim(),configuration:{nodeEnv:'test',credentialsExcluded:true,databases:[`sezapay_brh_test_${runId}_cp2`,`sezapay_brh_test_${runId}_cp3`]},fingerprints:{r1Runner:hash(__filename),cp3Runner:hash(resolve(root,'scripts/cp3-postgres-evidence.cjs')),migration007:hash(resolve(root,'backend/payment-platform/migrations/007_payment_execution_reservations.sql'))},artifacts:Object.fromEntries(Object.entries(files).map(([k,p])=>[k,{path:p,sha256:hash(p)}])),cp3FinalSnapshot:snapshot};
const mp=resolve(evidence,'manifest.json'); writeFileSync(mp,JSON.stringify(manifest,null,2)+'\n');
const manifestHash=hash(mp); writeFileSync(resolve(evidence,'manifest.sha256'),`${manifestHash}  manifest.json\n`);
console.log(JSON.stringify({...manifest, manifestSha256:manifestHash},null,2));
