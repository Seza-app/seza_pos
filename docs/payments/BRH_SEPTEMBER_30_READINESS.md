# SezaPay — 30 September 2026 BRH Readiness Plan

**Purpose:** a controlled release plan for a preliminary BRH/PRONAP information and technical-onboarding discussion on or before **30 September 2026**.

**Release claim:** the package is ready to request a meeting and present SezaPay's controlled architecture. It is **not** a PRONAP production launch, certification, regulatory approval, or authorization to process payments on PRONAP.

## Verified engineering baseline — 16 September 2026

| Gate | Result | Evidence |
| --- | --- | --- |
| Flutter dependencies | Passed | `flutter pub get` completed. |
| Static analysis | Passed with 19 non-blocking warnings/info items | `flutter analyze`; no errors. |
| Flutter automated tests | Passed | `flutter test`: 54 tests passed. |
| Payment-platform automated tests | Passed | `npm test --prefix backend/payment-platform`: 19 tests passed, including PostgreSQL H10 lifecycle/concurrency/replay coverage. |
| SezaPay web build | Passed | `./tool/build_web_product.sh sezapay` produced `build/web`. |
| Android H10 test build and terminal smoke test | Passed — TEST_ONLY | Physical H10 retry captured SUCCESS, SIMULATED_ERROR and exact-key replay with durable PostgreSQL proof; no provider, settlement or PRONAP call occurred. |

The web build emits a WebAssembly compatibility advisory from a transitive `image` package. It does not prevent the standard web build, but WebAssembly is not a release target until that dependency path is updated and retested.

## Critical path to 30 September

| By | Owner | Deliverable / decision | Completion rule |
| --- | --- | --- | --- |
| 12 Sep | Engineering | Complete Android debug/release build and terminal smoke test | Signed build process chosen; install, login, sale/receipt, offline/readiness, and recovery flows recorded. |
| 15 Sep | Product + legal | Complete submission-control fields | Legal entity, signatory, contacts, authority, and intended participation model are approved; no placeholders remain. |
| 17 Sep | Security + compliance | Curate initial controlled data room | Owners/classification/approval are assigned for each shared item; no secrets or personal data are included. |
| 20 Sep | Engineering + security | Architecture and operational evidence review | Payment lifecycle, reconciliation, secrets, terminal trust, incident and recovery evidence are accurate and redacted. |
| 23 Sep | Executive + legal + compliance | External-release approval | Approval is recorded for the exact version/date of the pack. |
| 25 Sep | BRH liaison | Send meeting request and controlled pack | Send [submission pack](BRH_PRONAP_SUBMISSION_PACK.md), dossier, and meeting checklist through an approved channel. |
| 26–30 Sep | BRH liaison + engineering | Record responses and create onboarding backlog | Answers, owners, required documents, and next gates are captured in the meeting checklist. No rail activation occurs. |

## Release-day checklist

- [ ] Latest Flutter and payment-platform tests are green and their command output is retained.
- [ ] Android build has completed and the designated device smoke test is signed off.
- [ ] The SezaPay build is explicitly selected with `SEZA_PRODUCT=sezapay`.
- [ ] No tracked or staged change contains credentials, private keys, tokens, customer data, or production rail configuration.
- [ ] The submission pack fields and date have been completed by authorized owners.
- [ ] Legal, compliance, security, and executive external-release approvals are recorded.
- [ ] Only approved, redacted documents are shared; the data-room evidence register is complete.
- [ ] PRONAP remains disabled until official documentation, eligibility, UAT/certification, and production authorization are all confirmed.

## BRH dependencies that cannot be closed internally

These are external gates, not engineering defects:

1. Confirmation of the applicable regulated role, eligibility, and direct versus sponsored participation model.
2. Official PRONAP technical, security, merchant/POS, settlement, reconciliation, certification, and operational documentation.
3. Sandbox/UAT entry requirements and approved credential-exchange procedure.
4. Written approval before a pilot or any production rail activation.

Use the [submission pack](BRH_PRONAP_SUBMISSION_PACK.md) for the external-release control and the [meeting checklist](BRH_PRONAP_QUESTIONS.md) to record BRH/PRONAP responses.

## BRH Circular 121 + Circular 131 Readiness

The 8 September 2026 re-audit is recorded in the [Circular 121 + 131 compliance matrix](BRH_CIRCULAR_121_131_COMPLIANCE_MATRIX.md). It distinguishes source-code controls from required legal, regulatory, operational and production evidence. Neither the matrix nor this plan confers authorization.

```text
CIRCULAR_121_TECHNICAL_READINESS = FALSE
CIRCULAR_131_CONSUMER_PROTECTION_READINESS = FALSE
SECURITY_READINESS = FALSE
DOCUMENTATION_READINESS = PARTIAL
LEGAL_ENTITY_READINESS = FALSE
BRH_AUTHORIZATION = NOT_YET_CONFIRMED
READY_FOR_BRH_SUBMISSION = FALSE
```

The gating P0 work is: establish legal/FSP eligibility and governance; implement customer-funds safeguarding, KYC/KYB/AML/fraud, consumer disclosures/complaints/disputes, privacy and support; deploy durable access-controlled storage, encryption, RBAC, monitoring, backup/recovery and incident response; and obtain BRH/sponsoring-institution/rail confirmation before any payment activation. A meeting-request package may be considered only as an exploratory onboarding discussion and only after the separate release approvals in this document are complete.

### P0 remediation progress

The engineering baseline and residual gates are recorded in [BRH P0 Remediation Report](BRH_P0_REMEDIATION_REPORT.md). Migration 004, authorization/consumer/risk foundations and incident/recovery/privacy runbooks are implemented as controlled foundations. Production PostgreSQL deployment/restoration, authenticated identity integration, accessible consumer channels, operational exercises, banking arrangements and BRH decisions remain open; the readiness values above are unchanged.
