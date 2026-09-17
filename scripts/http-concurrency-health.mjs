#!/usr/bin/env node

import { writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const baseUrl = process.env.SEZA_CONCURRENCY_URL || 'http://127.0.0.1:8788/health';
const requestCount = Number.parseInt(process.env.SEZA_CONCURRENCY_REQUESTS || '100', 10);
const timeoutMs = Number.parseInt(process.env.SEZA_CONCURRENCY_TIMEOUT_MS || '10000', 10);
const outputPath = resolve(process.env.SEZA_CONCURRENCY_OUTPUT || 'output/http-concurrency-100-health.json');

if (!Number.isInteger(requestCount) || requestCount < 1) {
  throw new Error('SEZA_CONCURRENCY_REQUESTS must be a positive integer');
}

const startedAt = new Date().toISOString();
const suiteStart = performance.now();
const requests = Array.from({ length: requestCount }, async (_unused, index) => {
  const started = performance.now();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(baseUrl, {
      method: 'GET',
      headers: { accept: 'application/json' },
      signal: controller.signal,
    });
    const payload = await response.json().catch(() => null);
    return {
      index: index + 1,
      status: response.status,
      ok: response.ok && payload?.ok === true,
      durationMs: Number((performance.now() - started).toFixed(2)),
    };
  } catch (error) {
    return {
      index: index + 1,
      status: null,
      ok: false,
      durationMs: Number((performance.now() - started).toFixed(2)),
      error: error.name === 'AbortError' ? `timeout after ${timeoutMs}ms` : error.message,
    };
  } finally {
    clearTimeout(timer);
  }
});

const results = await Promise.all(requests);
const durations = results.map((result) => result.durationMs).sort((a, b) => a - b);
const percentile = (fraction) => durations[Math.min(durations.length - 1, Math.ceil(durations.length * fraction) - 1)];
const successful = results.filter((result) => result.ok).length;
const report = {
  test: '100-request HTTP concurrency health check',
  classification: 'read-only local HTTP health endpoint; not payment, settlement, or provider-transaction evidence',
  conditions: {
    url: baseUrl,
    method: 'GET',
    requestsStartedConcurrently: requestCount,
    timeoutPerRequestMs: timeoutMs,
    runtime: process.version,
    host: process.platform,
  },
  startedAt,
  completedAt: new Date().toISOString(),
  elapsedMs: Number((performance.now() - suiteStart).toFixed(2)),
  result: {
    expected: 'Every request returns HTTP 200 and JSON ok=true before the timeout.',
    passed: successful === requestCount,
    successful,
    failed: requestCount - successful,
    minMs: durations[0],
    p50Ms: percentile(0.5),
    p95Ms: percentile(0.95),
    maxMs: durations.at(-1),
  },
  requests: results,
};

await writeFile(outputPath, `${JSON.stringify(report, null, 2)}\n`);
console.log(JSON.stringify({ outputPath, ...report.result }, null, 2));
if (!report.result.passed) process.exitCode = 1;
