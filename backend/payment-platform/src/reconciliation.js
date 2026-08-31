'use strict';

const ReconciliationStatus = Object.freeze({
  MATCHED: 'MATCHED',
  MISSING_PROVIDER: 'MISSING_PROVIDER',
  MISSING_LEDGER: 'MISSING_LEDGER',
  AMOUNT_MISMATCH: 'AMOUNT_MISMATCH',
  DUPLICATE: 'DUPLICATE',
  UNKNOWN: 'UNKNOWN',
  MANUAL_REVIEW: 'MANUAL_REVIEW'
});

/**
 * Compares immutable ledger projections independently with provider and bank
 * settlement records. Provider and bank rows for the same reference are
 * expected; they are not duplicates of one another.
 */
function reconcile({ ledgerRecords = [], providerRecords = [], bankRecords = [] }) {
  const providerByReference = groupBy(providerRecords, referenceFor);
  const bankByReference = groupBy(bankRecords, referenceFor);
  const requireBankMatch = bankRecords.length > 0;
  const results = [];
  const seenLedgerRefs = new Set();
  for (const ledger of ledgerRecords) {
    const ref = ledger.providerTransactionId;
    seenLedgerRefs.add(ref);
    const providerRows = providerByReference.get(ref) || [];
    const bankRows = bankByReference.get(ref) || [];
    const status = statusFor(ledger, providerRows, bankRows, requireBankMatch);
    results.push(resultFor(status, ledger, providerRows, bankRows));
  }
  for (const [reference, rows] of providerByReference.entries()) {
    if (!seenLedgerRefs.has(reference)) {
      results.push(resultFor(rows.length > 1 ? ReconciliationStatus.DUPLICATE : ReconciliationStatus.MISSING_LEDGER, null, rows, bankByReference.get(reference) || []));
    }
  }
  for (const [reference, rows] of bankByReference.entries()) {
    if (!seenLedgerRefs.has(reference) && !providerByReference.has(reference)) {
      results.push(resultFor(rows.length > 1 ? ReconciliationStatus.DUPLICATE : ReconciliationStatus.MISSING_LEDGER, null, [], rows));
    }
  }
  return results;
}

function statusFor(ledger, providerRows, bankRows, requireBankMatch) {
  if (!ledger.providerTransactionId) return ReconciliationStatus.MANUAL_REVIEW;
  if (providerRows.length === 0) return ReconciliationStatus.MISSING_PROVIDER;
  if (providerRows.length > 1 || bankRows.length > 1) return ReconciliationStatus.DUPLICATE;
  if (Number(providerRows[0].amountMinor) !== Number(ledger.amountMinor)) return ReconciliationStatus.AMOUNT_MISMATCH;
  if (requireBankMatch && bankRows.length === 0) return ReconciliationStatus.MANUAL_REVIEW;
  if (bankRows.length === 1 && Number(bankRows[0].amountMinor) !== Number(ledger.amountMinor)) return ReconciliationStatus.AMOUNT_MISMATCH;
  return ReconciliationStatus.MATCHED;
}

function resultFor(status, ledger, providerRows, bankRows) {
  const externalRows = [...providerRows, ...bankRows];
  return {
    id: `recon_${ledger?.transactionId || referenceFor(externalRows[0]) || 'unknown'}`,
    status,
    transactionId: ledger?.transactionId || null,
    providerTransactionId: ledger?.providerTransactionId || referenceFor(externalRows[0]) || null,
    ledgerAmountMinor: ledger?.amountMinor || null,
    providerAmountMinor: providerRows.length === 1 ? providerRows[0]?.amountMinor : null,
    bankAmountMinor: bankRows.length === 1 ? bankRows[0]?.amountMinor : null,
    sources: { provider: providerRows.length, bank: bankRows.length },
    trace: {
      ledgerEntryId: ledger?.id || null,
      providerRecordIds: providerRows.map(recordIdFor),
      bankRecordIds: bankRows.map(recordIdFor)
    }
  };
}

function referenceFor(row) { return row?.providerTransactionId || row?.reference || null; }
function recordIdFor(row) { return row.id || row.reference || row.providerTransactionId; }

function groupBy(rows, keyFor) {
  return rows.reduce((map, row) => {
    const key = keyFor(row);
    if (!key) return map;
    const current = map.get(key) || [];
    current.push(row);
    map.set(key, current);
    return map;
  }, new Map());
}

module.exports = { ReconciliationStatus, reconcile };
