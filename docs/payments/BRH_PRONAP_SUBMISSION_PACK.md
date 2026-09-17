# SezaPay — BRH/PRONAP submission pack

**Purpose:** controlled cover sheet and sending checklist for a discussion with the Banque de la République d'Haïti (BRH), PRONAP, and, where required, a sponsoring financial institution.  
**Status:** ready for a preliminary information/technical-onboarding discussion. This is **not** a completed regulatory application, a request for production activation, or evidence of PRONAP participation.  
**Version:** 1.0 — update the date, sender, and legal-entity details before external distribution. The proposed research-dossier posture is Stanley Exime as individual project lead/researcher, pending authorized confirmation; do not silently convert it into a company or regulated-operator submission.

## Submission control

| Field | Complete before sending |
| --- | --- |
| Proposed sender/entity posture | `Stanley Exime — individual project lead/researcher (pending confirmation; no company/FSP/operator role implied)` |
| Sending legal entity | `[Insert legal entity name]` |
| Business address / jurisdiction | `[Insert]` |
| Authorized signatory | `[Insert name, title, email, phone]` |
| Technical contact | `[Insert name, title, email, phone]` |
| Compliance / regulatory contact | `[Insert name, title, email, phone]` |
| Intended participation model | `[Direct / sponsored / to be confirmed by BRH]` |
| Proposed meeting date | `[Insert]` |
| Package version and date | `[Insert]` |
| Approved for external release by | `[Insert owner and date]` |

Do not fill these fields with an assumption. The intended participation model, FSP eligibility, sponsoring relationship, and production authorization remain subject to BRH and/or sponsoring-institution confirmation.

## What SezaPay is requesting

1. Eligibility and regulatory guidance for its proposed merchant-acceptance role.
2. The applicable PRONAP participant/sponsoring model and current technical-onboarding package.
3. Sandbox/UAT, security, certification, merchant/POS, settlement, reconciliation, and operational requirements.
4. Named BRH/PRONAP and sponsoring-institution owners for next steps.

## Reading order

| Order | Document | Use |
| --- | --- | --- |
| 1 | [BRH/PRONAP Technical & Institutional Onboarding Dossier](BRH_PRONAP_ONBOARDING_DOSSIER.md) | Main meeting document, architecture, boundaries, evidence, and official BRH sources. |
| 2 | [BRH/PRONAP meeting checklist](BRH_PRONAP_QUESTIONS.md) | Record answers, owners, required documents, and follow-up during the meeting. |
| 3 | [BRH/PRONAP data-room index](BRH_PRONAP_DATA_ROOM_INDEX.md) | Assemble requested evidence through controlled, redacted sharing. |
| 4 | [PRONAP readiness](pronap.md) | Engineering boundary, unknowns, lifecycle, and activation gate. |
| 5 | [National payment infrastructure](../SEZAPAY_NATIONAL_PAYMENT_INFRASTRUCTURE.md) | Merchant acceptance architecture and security/compliance work. |
| 6 | [Product architecture](../PRODUCT_ARCHITECTURE.md) | SezaPay merchant/POS versus Sezarea consumer separation. |
| 7 | [SezaOS integration architecture](../SEZAOS_ARCHITECTURE.md) | Terminal/device trust boundaries and operations. |

## External-release checklist

- [ ] Confirm the legal entity, signatory, contacts, and sender authority above.
- [ ] Confirm every statement in the dossier remains accurate on the sending date.
- [ ] Include only the documents needed for the initial meeting; retain source code and sensitive evidence in the controlled data room.
- [ ] Redact customer data, merchant data, credentials, tokens, private keys, certificates, internal IP addresses, and security-sensitive implementation details.
- [ ] Review the data-room index and identify an owner and classification for each requested evidence item.
- [ ] Confirm all references to PRONAP are limited to BRH-confirmed public context or clearly labelled SezaPay internal implementation/requirements to be confirmed.
- [ ] Record BRH/PRONAP and sponsor responses in the meeting checklist; do not activate the `PronapRail` based on a meeting alone.
- [ ] Obtain legal, compliance, security, and executive approval before any formal application, UAT credential exchange, or production commitment.

## Readiness summary

| Area | Current status | Next evidence / decision |
| --- | --- | --- |
| Product boundaries | Documented: SezaPay is merchant/POS; Sezarea is consumer. | Confirm intended regulated role with BRH/sponsor. |
| PRONAP integration | Disabled engineering boundary only. | Obtain official specification, onboarding, security, and certification requirements. |
| Payment lifecycle | Internal canonical model and test evidence documented. | Map only to official rail states after BRH/PRONAP documentation is received. |
| Security / credentials | No production PRONAP material is in the repository or package. | Agree approved exchange and secret-management process. |
| Regulatory / FSP | Unconfirmed. | Obtain BRH and/or sponsoring-institution eligibility guidance. |
| UAT / pilot | Proposed only, subject to approval. | Obtain entry criteria, test plan, certification gates, and written approval. |

## Submission boundary

SezaPay does not represent itself as a PRONAP participant, direct connector, authorized FSP, acquiring institution, sponsoring financial institution, or production-ready PRONAP integrator. No endpoint, protocol, credential, certificate, message format, status mapping, fee, limit, settlement rule, or certification requirement is inferred or supplied in this pack.
