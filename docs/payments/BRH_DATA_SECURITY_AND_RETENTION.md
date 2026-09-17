# SezaPay Data Security, Retention and Deletion Standard

## Security boundary

Production transport must use TLS terminated by approved infrastructure; production data stores and backups must use infrastructure-verified encryption at rest. Application code alone does not prove either control. Secrets belong only in an approved server-side secret manager, with least privilege, rotation, access review and administrative audit logging; never in mobile/web builds, source control, receipts or application logs.

## Data classification and minimization

| Classification | Examples | Rule |
| --- | --- | --- |
| Restricted | access/session tokens, credentials, encryption keys | Never persist in payment/receipt/audit payloads; store only in secret management where necessary |
| Confidential | customer references, complaint narratives, device identifiers | Collect only when needed; role-restricted access and audited retrieval |
| Financial record | payment lifecycle, fee, settlement, reconciliation and risk event | Immutable controlled records; retention period approved by Legal/Compliance |
| Public | published fee schedule and terms | Version controlled and integrity protected |

## Retention and deletion

Legal/Compliance owns a data-retention schedule after confirming BRH, banking, tax and privacy requirements. On expiry, delete or irreversibly anonymize records through a logged, approved process, except immutable financial/audit evidence that must be retained. Backups expire according to the same approved schedule. Retention durations are intentionally not invented here.

## Access and audit

Access is deny-by-default under `backend/payment-platform/src/access.js`. Administrative reads and changes must be captured in `administrative_access_audit` from migration 004. Production deployment must additionally enforce database roles, identity-provider claims, network segmentation and periodic access recertification.
