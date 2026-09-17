'use strict';

const Decision = Object.freeze({ ALLOW: 'ALLOW', HOLD: 'HOLD', REVIEW: 'REVIEW', DECLINE: 'DECLINE' });
function assess({ transaction, recent = [], deviceKnown = true, limits = {} }) {
  const events = [];
  if (limits.perTransactionMinor && transaction.amountMinor > limits.perTransactionMinor) events.push('PER_TRANSACTION_LIMIT');
  const sameCustomer = recent.filter((x) => x.customerReference && x.customerReference === transaction.customerReference);
  if (limits.velocityCount && sameCustomer.length >= limits.velocityCount) events.push('VELOCITY_LIMIT');
  if (!deviceKnown) events.push('UNKNOWN_DEVICE');
  if (recent.filter((x) => x.status === 'FAILED' || x.status === 'DECLINED').length >= (limits.failureCount || Infinity)) events.push('REPEATED_FAILURES');
  const decision = events.includes('PER_TRANSACTION_LIMIT') ? Decision.DECLINE : events.length ? Decision.REVIEW : Decision.ALLOW;
  return Object.freeze({ decision, events, rationale: events.length ? events.join(',') : 'NO_RULE_TRIGGERED' });
}
module.exports = { Decision, assess };
