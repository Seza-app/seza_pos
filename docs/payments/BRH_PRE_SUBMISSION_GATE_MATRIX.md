# BRH Pre-Submission Gate Matrix

**Review date:** 16 September 2026  
**Scope:** classifies the requirements still open after the internal technical-evidence phase. This is a controlled planning and ownership matrix, not a BRH interpretation, authorization request, legal opinion, or production-readiness determination.

## Fixed internal baseline

`INTERNAL TECHNICAL EVIDENCE = COMPLETE`  
`H10 / RUN 03 = CLOSED / PASS`  
`PROTOTYPE EVIDENCE = COMPLETE (ADMIN DETAIL ACCESS-GATED)`  
`INTERNAL RECONCILIATION = COMPLETE`  
`EXTERNAL / REGULATORY GATES = OPEN`  
`STAKEHOLDER REQUIREMENT REVIEW = NEXT`  
`RESEARCH SUBMISSION RELEASE CONTROLS = IN REVIEW`  
`SUBMISSION PACKAGE = INCOMPLETE`

The following does **not** reopen H10, Run 03, SezaPay POS, the Sezarea emulator, or the SezaKiosk web capture. No PRONAP, UAT, production-provider, settlement, certification, or real-fund evidence may be created without the responsible external party and its authorized process.

## Classification rule

| Gate class | Meaning |
| --- | --- |
| **Research-submission prerequisite** | Needed to send a controlled preliminary research/technical-discussion dossier. It does not by itself authorize a payment service. |
| **Research submission question / conditional** | May be sent as an explicitly open question or requested attachment; BRH or a sponsor must determine whether it is required for the intended model. |
| **Later operational / regulated-phase prerequisite** | Required before an approved sandbox/UAT, pilot, activation, or production phase—not evidence to fabricate before an initial research discussion. |

## Final gate matrix

| Remaining requirement | Required evidence or decision | Responsible party | Current status | Gate class | Exact closure action |
| --- | --- | --- | --- | --- | --- |
| Sending legal entity and authorized signatory | Verified legal entity name, signatory authority, contact details, and approval to send a controlled dossier | Legal/signatory | Missing | Research-submission prerequisite | Legal/Corporate Secretary supplies controlled records; executive authorizes the named sender and recipient scope. |
| Dossier release approval | Legal, compliance, security, and executive release approval; redaction and recipient review | Stanley/project documentation + legal/signatory + security/operations | Missing | Research-submission prerequisite | Produce a release checklist for the selected dossier version; each accountable owner signs off before transmission. |
| Purpose and non-claim statement | Clear request for research/eligibility/technical-onboarding guidance; no claim of authorization, PRONAP participation, or production readiness | Stanley/project documentation | Present in draft, needs owner approval | Research-submission prerequisite | Confirm the cover communication retains the controlled wording in `BRH_PRONAP_SUBMISSION_PACK.md`. |
| BRH role and participation-model determination | Written BRH and, if applicable, sponsor guidance on direct, sponsored, FSP, agent, or non-regulated role | BRH/authorized financial-rail counterpart | Unknown | Research submission question / conditional | Submit the documented questions; record the written response and named counterpart. |
| Applicable authorization / FSP path | BRH determination of eligibility, filing path, prerequisites, and sequencing | BRH/authorized financial-rail counterpart | Unknown | Research submission question / conditional | Obtain written eligibility/path guidance; Legal maps it to the project’s intended activities. |
| Corporate ownership, governance, capital, fit-and-proper and tax materials | Controlled corporate dossier to the extent BRH/sponsor identifies it as required | Legal/signatory | Not assembled in repository | Research submission question / conditional | Legal prepares only the requested, current, approved documents after role/path clarification. |
| Data-room ownership and secure transfer method | Named evidence owner, classification, approval, recipient, expiry, and secure transfer channel for each external artifact | Stanley/project documentation + security/operations | Index exists; owners/release approvals missing | Research-submission prerequisite | Complete the owner/release fields in `BRH_PRONAP_DATA_ROOM_INDEX.md`; send only approved redacted material. |
| Product and technical baseline | Architecture, H10/addendum, regression results, prototype register, clear TEST-only boundary | Stanley/project documentation | Complete | Research-submission prerequisite | Freeze versions/hashes and attach or reference only the approved evidence subset. |
| Privacy, terms, disclosures, complaint and support model | Approved customer terms, disclosures, privacy approach, complaint/SLA and support design for any activated financial service | Legal/signatory + Stanley/project documentation | Design/evidence incomplete | Later operational / regulated-phase prerequisite | Obtain applicable requirements from BRH/sponsor, then Legal/Product approve the customer-facing program before activation. |
| AML/CFT, KYC/KYB, fraud and risk controls | Approved regulatory obligations, risk appetite, screening/monitoring design, operations and evidence | Legal/signatory + BRH/authorized financial-rail counterpart | Not established | Later operational / regulated-phase prerequisite | Confirm obligations and sponsor responsibilities; implement and operate only after the approved model is known. |
| Merchant, agent and sub-agent model | Approved role hierarchy, due diligence, contracts, training, monitoring, cash/funds controls and reporting | Legal/signatory + BRH/authorized financial-rail counterpart | Not established | Later operational / regulated-phase prerequisite | Do not activate agents; obtain the permitted model and requirements first. |
| Production security architecture | Approved production threat model, identity/RBAC, secrets, encryption, network controls, vulnerability management and penetration-test scope | Security/operations | Not evidenced for production | Later operational / regulated-phase prerequisite | Build and independently assess the production control set against BRH/sponsor requirements after the model is confirmed. |
| Production operations and resilience | Monitoring, incident response, BCP/DR, backup/restore, RPO/RTO, change management, access review and operating exercises | Security/operations | Local/test foundations only | Later operational / regulated-phase prerequisite | Establish operated production controls and exercise them; retain approved evidence. |
| Settlement, safeguarding, acquiring and card-issuance model | Licensed-party roles, accounts/custody, reconciliation, daily controls, contracts, limits and approvals | BRH/authorized financial-rail counterpart + legal/signatory | No model or authority | Later operational / regulated-phase prerequisite | Obtain the authorized model and contractual/regulatory path; do not infer it from H10. |
| PRONAP technical specification and onboarding | Official interfaces, endpoints, credentials process, security requirements, sandbox/UAT entry criteria and named owners | BRH/authorized financial-rail counterpart | Not supplied | Later operational / regulated-phase prerequisite | Request official materials through the approved counterpart; keep `PronapRail` disabled until written authorization. |
| Authorized sandbox/UAT | Approved test plan, official credentials/test data, security process, test results and formal entry/exit approval | BRH/authorized financial-rail counterpart + security/operations | Not authorized | Later operational / regulated-phase prerequisite | Execute only after written authorization and authorized credentials; never simulate it as proof. |
| External certification, pilot and production activation | Certification criteria/results, approved pilot scope, monitoring/reconciliation records and written activation decision | BRH/authorized financial-rail counterpart + security/operations | Not authorized | Later operational / regulated-phase prerequisite | Complete only in the external party’s approved sequence; no production activation based on internal evidence. |
| Regulatory reporting and incident-notification obligations | BRH/sponsor-required reports, calendars, contact points, notification clocks and evidence-retention rules | BRH/authorized financial-rail counterpart + security/operations | Unknown | Later operational / regulated-phase prerequisite | Obtain requirements in writing; implement controlled reporting and notification procedures before the applicable phase. |

## Decision path

1. **Stanley/project documentation** freezes the approved internal evidence subset and proposes only a research/technical-discussion package.
2. **Legal/signatory** validates the sender, entity, release authority, confidentiality/redaction, and any required corporate attachments.
3. **Security/operations** approves safe external sharing and records that production control evidence is intentionally not represented as complete.
4. **BRH/authorized financial-rail counterpart** determines participation, eligibility, authorization, sponsorship, onboarding, and later operational requirements.
5. Only then can stakeholders decide whether the resulting package is suitable for an initial BRH research submission. UAT, PRONAP activation, and production readiness remain separate later gates.

## Cross-references

- `BRH_FINAL_COMPLETENESS_REVIEW.md`
- `BRH_TECHNICAL_EVIDENCE_INDEX.md`
- `BRH_PRONAP_SUBMISSION_PACK.md`
- `BRH_PRONAP_QUESTIONS.md`
- `BRH_PRONAP_DATA_ROOM_INDEX.md`
- `BRH_CIRCULAR_121_131_COMPLIANCE_MATRIX.md`
- `BRH_RESEARCH_SUBMISSION_RELEASE_AUDIT.md`
