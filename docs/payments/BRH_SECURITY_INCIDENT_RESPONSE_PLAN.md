# SezaPay Security Incident Response Plan

**Status:** engineering-controlled baseline. This is not a statement of BRH notification deadlines or authorization.

## Detection and triage

Security, payment-integrity, fraud, availability, privacy, and supplier alerts are logged with an immutable incident identifier. The on-call Security lead validates the signal, preserves original logs/ledger/audit records, opens an incident record, and assigns a severity:

| Severity | Meaning | Initial action |
| --- | --- | --- |
| SEV-1 | Confirmed or likely compromise, loss/misrouting of funds, systemic payment integrity failure, or material personal-data exposure | Incident commander, immediate containment, executive/legal notification |
| SEV-2 | Suspected compromise, material service degradation, fraud pattern, or limited consumer impact | Contain, investigate, assess consumer impact |
| SEV-3 | Contained security defect or anomalous event without known consumer impact | Correct, preserve evidence, trend review |

## Containment, investigation and recovery

1. Freeze affected credentials, integration, account/payment capability or device only where authorized and proportionate.
2. Preserve append-only ledger/audit events, callback evidence, relevant access logs, infrastructure logs, configuration versions and hashes. Do not alter original evidence.
3. Determine affected transactions, customers, systems, funds state, data types, and whether reversal/reconciliation is required.
4. Recover through approved change control; verify transaction state from durable ledger and bank/provider records; run reconciliation before resuming processing.
5. Record timeline, root cause, consumer impact, corrective action, approver and closure evidence.

## Escalation and communications

Security owns containment; Payments Operations owns payment-state recovery; Compliance/Legal owns regulatory and consumer notification decisions; Customer Operations owns consumer support; Finance owns settlement/safeguarding impact. Material incidents are escalated to executive leadership and the board-designated risk owner.

Consumer impact assessment considers funds availability, erroneous/duplicate transactions, account access, confidential data, accessibility and support needs. Communications must be factual, accessible and approved by Legal/Compliance.

## Regulatory notification decision

**EXTERNAL_DEPENDENCY:** BRH notification triggers, format, recipient and deadlines must be verified against the applicable authorization, Circular 121/131 obligations and any BRH instruction. This plan deliberately does not invent a deadline. Compliance/Legal documents its decision, source, recipients and timestamps for every potentially reportable incident.

## Exercises and evidence

Run at least annual tabletop and restoration/payment-reconciliation exercises after production infrastructure exists. Retain exercise report, gaps, owners, remediation dates and closure evidence in the controlled compliance repository.
