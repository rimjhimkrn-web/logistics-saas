# KRIM Global Security, Privacy & Compliance Architecture — 1 December 2026

**Status:** Evidence-based security architecture and remediation register. Documentation only. Owner review required. No application, database, authentication, storage, secret, payment, deployment or account-security settings were changed.

## 1. Executive decision

KRIM must operate a security and privacy programme as a permanent operating capability, not as a one-time launch checklist. Security controls must cover the full logistics lifecycle: discovery, onboarding, identity, quotes, bookings, shipment execution, driver and warehouse evidence, customs documents, notifications, finance, support, integrations, analytics and AI.

Adopt a risk-based, layered approach:
- Governance and clear accountability.
- Least privilege and tenant isolation.
- Secure defaults and fail-closed controls.
- Encryption and key/secret lifecycle management.
- Data minimisation and purpose limitation.
- Evidence-based monitoring and incident response.
- Tested backups, recovery and continuity.
- Independent review and recurring improvement.

Use OWASP ASVS as an application verification baseline, OWASP Top 10 as a risk awareness aid, NIST Cybersecurity Framework 2.0 for governance/outcomes, and relevant ISO/IEC 27001 controls as a reference for an information security management system. These frameworks guide KRIM's control design; this document does not claim KRIM certification or compliance.

## 2. Scope and shared responsibility

KRIM uses GitHub, Cloudflare Pages/Workers and Supabase. Their security controls do not automatically secure KRIM's application, configuration, data access, workflows or legal compliance.

Provider infrastructure controls and KRIM's own responsibilities must be mapped separately:
- Cloud/provider: physical infrastructure, managed service controls and service availability as specified by contract.
- KRIM: application code, RLS/policies, tenant access, identity configuration, secrets, storage permissions, integrations, data lifecycle, secure release, monitoring, user support and legal obligations.
- Third parties: their own security and processing controls, which KRIM must assess contractually and technically.

Provider certifications or compliance reports are evidence about the provider's defined scope only. They do not make KRIM itself certified or automatically compliant. Obtain and review actual contracts, DPAs, security reports, subprocessors and regional terms before processing regulated or sensitive customer information.

## 3. Fresh security evidence inspected

### Supabase Security Advisor snapshot (1 December 2026)

Read-only advisor results were inspected for:
- Production project: `ebltviniygljwwseplph`.
- Staging project: `qrpcivhdxobiaofppbkl`.

| Finding | Production | Staging | Interpretation |
|---|---:|---:|---|
| RLS enabled but no policies (advisor count) | 29 | 31 | Includes private-schema and public-schema tables; classify each table and intended access before changing anything |
| Authenticated-executable SECURITY DEFINER functions | 151 | 55 | Review each callable function, its purpose, identity/tenant checks and grants; not all are necessarily exploitable |
| Leaked-password protection disabled | 1 | 1 | Auth setting needs owner decision and controlled test |

Health advisor returned no lints in this snapshot. This is not a security certification.

Prior read-only audit snapshots (late November/1 December) established:
- All 392 public base tables had RLS enabled in both projects in the most recent schema count; 24 public tables without policies in the prior classification snapshot. Advisor count 29/31 includes additional private-schema tables and reflects a later observation.
- No SECURITY DEFINER function was found executable by `anon` in either project in the earlier grant audit.
- Function-level search_path configuration was present on all functions in the earlier metadata query; actual safety of each configured path and function body remains to be reviewed.
- Selected privileged functions implement user identity checks and, for selected sensitive operations, MFA AAL2 checks. This does not prove every privileged function is safe.
- Production had anonymous SELECT grants on two reference tables (`krim_country_currency_references` and `krim_country_time_zones`); both had policies. Confirm policies reveal only intended public reference data.
- Earlier storage review found private buckets for partner, driver, warehouse and POD evidence; runtime cross-tenant read/upload/replace/delete testing remains outstanding.
- Previous Auth configuration inspection did not establish live password rules, email/phone confirmation, MFA enrolment, OTP expiry, SMTP, session limits or recovery configuration.

Advisor counts are snapshots and can change as schema changes. Re-run before each release.

### GitHub repository and deployment observations

Repository `rimjhimkrn-web/logistics-saas` is public. A public repository means any committed content must be treated as publicly readable; secrets, private customer data, internal access tokens and production exports must never be committed.

The inspected Pages deployment workflow requests:
- `contents: read`
- `pages: write`
- `id-token: write`

The inspected static smoke workflow requests `contents: read`. These are positive least-privilege signs for those workflows, but the full workflow set and all third-party actions still need a complete supply-chain audit. Pin third-party Actions to reviewed immutable commit SHAs where practicable, and review permissions/job token scope.

A repository rulesets API read returned an empty list. Branch-protection API read returned 403 (resource not accessible by integration), so branch protection status is **unknown**, not confirmed absent. GitHub secret-scanning, push protection, Dependabot alerts and code-scanning settings were not accessible through the inspected connection and remain unverified. Do not claim they are enabled.

The repository's existing privileged access boundary document describes server-side platform role checks and MFA AAL2 in the admin Edge Function, but explicitly says authenticated end-to-end acceptance tests and deployed route checks remain required.

## 4. Threat model and protected assets

### Assets
- Personal data: names, email, phone, addresses, identity and employment information.
- Business confidential data: customer lists, provider agreements, pricing, quotes, rates, capacity and contracts.
- Shipment data: cargo descriptions, routes, location, schedules, custody, proof of delivery.
- Sensitive evidence: identity, licences, insurance, customs, POD, signatures and facility documents.
- Financial records: invoices, fee records, ledger, bank references, provider statements and payment metadata.
- Credentials: passwords, MFA secrets, session tokens, API keys, signing keys, database credentials and webhook secrets.
- Operational controls: market activation, partner verification, driver eligibility, dispatch, admin approvals and notification routing.
- AI data: prompts, uploaded documents, model outputs, retrieval indexes, feedback and audit history.

### Threat actors and failure modes
- External attacker: credential stuffing, phishing, account takeover, API abuse, scraping, ransomware, malware, denial of service.
- Malicious or compromised partner/customer/driver account: cross-tenant access, forged capacity, altered evidence, shipment manipulation, fraudulent quote or delivery.
- Insider or overprivileged support/admin: unauthorised search, export, alteration or disclosure.
- Third-party compromise: compromised SDK, npm package, GitHub Action, webhook provider, maps/communications provider or AI service.
- Accidental exposure: public storage bucket, overly broad RLS, debug logs, public repository commit, misconfigured CDN cache, exposed source map or leaked backup.
- Operational failure: lost encryption key, expired certificate, failed backup, bad deployment, broken notification queue or unavailable provider.
- AI-specific risks: prompt injection in cargo documents/emails, sensitive-data leakage, unsafe tool invocation, incorrect compliance summary, model overreach and poisoned retrieval content.

## 5. Identity, authentication and privileged access

- One human identity mapped to immutable Auth user ID; separate organisation membership and role assignments.
- Enforce server-side organisation membership and resource relationship on every sensitive request. Never trust organisation IDs, roles or permissions supplied only by browser state, URL, user-editable metadata or unverified claims.
- Apply RBAC plus resource-level and contextual authorisation.
- Privileged actions require step-up MFA/AAL2; high-risk finance, identity, verification and key changes require maker-checker approval.
- Use short-lived sessions appropriate to risk, secure cookie/token handling, refresh-token rotation and session revocation.
- Verify email/phone ownership before relying on them.
- Harden recovery and invitation flows against takeover, replay and enumeration.
- Rate-limit login, OTP, password reset, public enquiry, quote submission, upload, tracking and sensitive RPC endpoints.
- Use bot controls where justified; do not lock out legitimate low-bandwidth or accessibility users.
- Maintain user-visible session/device review and revocation.
- Emergency access must be time-bound, reasoned, monitored, independently reviewed and revoked after use.

Never use user-editable `raw_user_meta_data` as an authorisation source. If claims are used, account for stale JWT claims and require server-side current membership checks for critical operations.

## 6. Database, API and tenant isolation

- RLS on all exposed tables; policies must express actual owner/organisation/resource relationship, not merely `authenticated`.
- Review SELECT, INSERT, UPDATE and DELETE independently. UPDATE needs both `USING` and `WITH CHECK`.
- Review views for RLS bypass; use invoker security where supported or keep sensitive views inaccessible to client roles.
- SECURITY DEFINER functions must have a documented purpose, minimal grants, fixed safe search_path, explicit caller identity and organisation/resource authorisation, input validation, audit trail and abuse limits.
- Do not grant broad EXECUTE to authenticated just because a function is used by the UI.
- Keep service-role and secret keys server-side only. Never put them in HTML, JavaScript bundles, public GitHub, logs or client environment variables.
- Use parameterised queries and strict validation; enforce object-level authorisation for every ID-based endpoint (BOLA/IDOR).
- Use idempotency keys for booking, assignment, financial and webhook operations.
- Protect against mass assignment, unsafe deserialisation, SQL injection, SSRF, path traversal, open redirects, request smuggling and insecure direct object references.
- Apply pagination and bounded filters to prevent data exfiltration and resource exhaustion.
- Public tracking must reveal only intentionally public fields through a high-entropy, revocable reference—not sequential shipment IDs or private customer data.
- Avoid logging raw tokens, full identity documents, passwords, payment credentials, full addresses or document contents.

### Required tenant-isolation tests
- Customer A cannot read or mutate Customer B's shipment, booking, quote or document.
- Partner A cannot read or mutate Partner B's compliance evidence, capacity, service areas or assignments.
- Driver A cannot access Driver B's assignment, identity evidence or POD.
- Warehouse and customs actors can access only assigned facilities, consignments and scopes.
- Support users cannot obtain unrestricted cross-tenant access by changing a URL or RPC parameter.
- A user in multiple organisations cannot silently switch ownership or write into a tenant they are not currently authorised for.
- Revoked membership and expired sessions lose privileges within a defined, tested security window.
- Admin actions require current server-side role and MFA assurance.

Use dedicated synthetic identities and data; never use real customer/partner documents for negative testing.

## 7. Document, object storage and evidence security

Documents are high-risk assets in a logistics platform. Treat identity documents, licences, insurance, customs papers, signatures, POD and shipment attachments as private by default.

- Private buckets; no public object URLs for sensitive evidence.
- Short-lived signed URLs with least privilege and minimal lifetime.
- Validate upload actor, organisation, shipment/assignment relationship, document type, file size and allowed content.
- Use server-side MIME/content inspection; do not trust extension or browser-supplied content type.
- Malware scanning and quarantine before a document becomes available to other users.
- Defend against archive bombs, polyglot files, oversized files, malicious PDFs and active content.
- Store object metadata separately from sensitive content; avoid personal data in paths and filenames.
- Verify object ownership and tenant boundaries on upload, read, replace, move and delete.
- Keep immutable audit metadata for evidence lifecycle and review decisions.
- Apply retention, legal hold, deletion and export rules by document class and jurisdiction.
- Do not put sensitive documents in email attachments or public preview pages without explicit lawful purpose and access controls.
- Test signed URL expiry, revocation, cache behaviour and unauthorised access.

## 8. Encryption, key management and secrets

- TLS for all application/API traffic; enforce secure database connections.
- Use provider-managed encryption at rest where contractually appropriate; apply application-level encryption to selected highly sensitive fields when threat model and key operations justify it.
- Classify keys: database credentials, service-role keys, API keys, OAuth secrets, webhook signing keys, encryption keys, JWT signing keys and backup encryption keys.
- Keep secrets in an approved secret manager or CI secret store; never source-control them.
- Separate production, staging and development secrets. Never reuse a production secret in staging.
- Give each integration a distinct credential and minimum required scopes.
- Rotate on schedule, on suspected compromise, staff departure or vendor change.
- Support overlapping key versions during rotation and document rollback.
- Audit secret access and prevent secrets from appearing in build logs, telemetry, exception traces and AI prompts.
- Use a documented key recovery and revocation process; backups must remain recoverable without a single person or device.

## 9. Web, edge and infrastructure hardening

- HTTPS only; HSTS after confirming all required subdomains are HTTPS-ready.
- Content Security Policy tailored to actual scripts/providers; avoid unsafe inline execution where feasible.
- Secure headers: frame protection, MIME sniffing protection, referrer policy, permissions policy and appropriate cache controls.
- Cookies: Secure, HttpOnly and appropriate SameSite attributes for session use.
- CORS allowlists by environment and exact origin; CORS is not authentication.
- CSRF protection for cookie-authenticated state-changing requests.
- Rate limits and abuse controls at edge and application layers.
- Restrict administrative/database network access where possible without breaking required operations.
- Prevent sensitive authenticated pages and documents from being cached by public CDNs.
- Keep error messages safe; do not reveal stack traces, SQL, keys, internal IDs or provider secrets.
- Monitor resource spend and configure budget/usage alerts to reduce abuse and surprise bills.

## 10. Secure development and software supply chain

- All changes on isolated feature branches and reviewed PRs; no direct production edits by agents.
- CI must run static validation, dependency audit, secret scanning, code analysis, test suites and build checks as appropriate.
- Pin dependencies and commit lockfiles; update in controlled batches.
- Pin third-party GitHub Actions to immutable commit SHAs where practicable; review action publisher, permissions and release history.
- Generate an SBOM for production release artifacts.
- Review transitive dependencies and abandonware; remove unused packages.
- Protect build provenance and release artifacts; only trusted workflow identities may deploy.
- Restrict GitHub token permissions per workflow/job; use OIDC/federated short-lived credentials where supported instead of long-lived cloud secrets.
- Separate build/test permissions from deployment permissions.
- Require review for workflow, permission, secret, auth, RLS, payment and deployment changes.
- Scan for accidentally committed credentials and rotate immediately if found; deleting the commit is not enough.
- Establish vulnerability intake, severity classification, remediation SLA and responsible disclosure process.

## 11. Privacy and global compliance operating model

KRIM must maintain a jurisdiction-by-jurisdiction privacy and compliance register. Do not assume one legal framework applies everywhere or that a hosting provider's certifications transfer to KRIM.

For each market and processing purpose, document:
- KRIM's controller/processor role and contractual allocation.
- Categories of personal and sensitive data.
- Purpose and applicable lawful basis; consent only where appropriate and required.
- Notice, transparency and user rights workflow.
- Data minimisation and retention schedule.
- Data subject access, correction, export and deletion handling.
- Legal hold and regulatory preservation exceptions.
- Cross-border transfers, transfer mechanisms and impact assessments where required.
- Data residency commitments and actual service regions.
- Vendor/subprocessor list, DPAs, security review and change notification.
- Breach notification responsibilities and deadlines.
- Children's data and prohibited/high-risk data handling.
- Employee, driver and contractor monitoring limitations.
- Customs, sanctions, export controls and restricted-goods obligations.

Initial markets to assess independently include India, UAE, Singapore, UK, Germany/EU and US. The actual applicability depends on where users, entities, data subjects, operations and service providers are located. Qualified counsel in relevant jurisdictions must validate interpretation and contracts.

### Privacy engineering principles
- Collect only what the workflow needs.
- Separate operational data from marketing consent.
- Essential shipment, safety, security and legal notices cannot be disabled where delivery is necessary; optional marketing must remain separate and consent-aware.
- Do not reuse location, identity, shipment or document data for unrelated analytics/advertising.
- Pseudonymise or aggregate data for analytics where possible.
- Avoid training external AI models on customer documents or personal data unless explicitly authorised, contractually covered and legally reviewed.
- Provide deletion/retention controls without destroying records that must legally be preserved; document the lawful exception and retention period.

## 12. AI and automation safety

AI may assist with document extraction, classification, translation drafts, support triage, route insights and anomaly detection, but it must not become an uncontrolled authority.

- Treat uploaded documents, emails, web pages and provider messages as untrusted input; defend against prompt injection.
- Separate system instructions from document content; never let extracted text change tool permissions.
- Use least-privilege tools and explicit allowlists.
- Require human approval for legal conclusions, customs release, partner/driver verification, dispatch overrides, refunds, payments, finance postings, account suspension and sensitive data export.
- AI outputs must be labelled as suggestions unless independently verified.
- Preserve source provenance and confidence; support human correction.
- Minimise prompts and redact secrets/personal data.
- Log model/provider/version, purpose, relevant source IDs and approval for consequential decisions.
- Test hallucination, bias, prompt injection, data leakage, tool abuse and model outage.
- Provide fallback to deterministic/manual operations when AI is unavailable or uncertain.

## 13. Logging, monitoring and detection

Create a central, access-controlled audit and security event model.

Monitor:
- Login failures, password reset and MFA anomalies.
- New devices, unusual sessions, privilege changes and membership revocation.
- Cross-tenant denials and repeated object-ID probing.
- Large exports, unusual document reads and signed URL creation.
- Admin access, role changes, market activation and verification approvals.
- Webhook signature failures, replay attempts and duplicate event rates.
- Rate-limit spikes, bot patterns, API errors and spend anomalies.
- Secret access/rotation, deployment identity and configuration changes.
- Data deletion, retention overrides and legal holds.
- AI tool invocations and sensitive-data access.

Requirements:
- Synchronised UTC timestamps with correlation/request IDs.
- Tamper-resistant or append-only audit storage for high-value events.
- Role-restricted log access and documented retention.
- Redact secrets and unnecessary personal data.
- Alert routing, severity, acknowledgement and escalation owner.
- Alert tests, not merely dashboards.
- Preserve forensic evidence and chain of custody for material incidents.

## 14. Incident response and business continuity

Maintain a written, exercised incident plan with:
1. Detect and report.
2. Triage and classify severity.
3. Contain compromised accounts, keys, integrations or services.
4. Preserve evidence and logs.
5. Assess scope, affected tenants, data and legal duties.
6. Eradicate cause and rotate/revoke credentials.
7. Recover from known-good systems.
8. Validate integrity and authorisation before reopening.
9. Notify customers, providers, regulators and affected individuals when legally required.
10. Complete post-incident review and tracked corrective actions.

Prepare playbooks for account takeover, data exposure, ransomware, lost device, compromised provider, leaked secret, malicious document, payment/webhook fraud, shipment tracking abuse and AI/tool misuse.

Business continuity:
- Document recovery time objective (RTO) and recovery point objective (RPO) by critical service.
- Back up database, object metadata, storage objects, configuration and critical documentation.
- Encrypt backups and separate backup credentials from production credentials.
- Maintain independent backup copies and retention policy.
- Test restore into an isolated environment on a schedule.
- Validate database/object consistency and application operation after restore.
- Document regional/provider outage procedures and manual operating fallback.
- Maintain owner succession and emergency access; do not make one founder device the only recovery route.

A backup is not proven until a restore has been completed and verified.

## 15. Third-party and integration risk

Maintain an inventory for every vendor/API/model/SDK:
- Business owner and technical owner.
- Data accessed and processing purpose.
- Required scopes and credential type.
- Hosting/data regions and subprocessors.
- DPA, terms, security report and incident contact.
- Availability, rate limits, cost and service-level commitments.
- Retention, deletion and data export.
- Webhook authentication and replay protection.
- Vendor exit and credential revocation plan.

Do not connect a provider just because a connector or SDK exists. Verify contract, security, privacy, support, cost and end-to-end test before production use.

## 16. Required verification and assurance

Use a layered assurance plan:
- Every PR: lint/static checks, unit tests, secret/dependency checks and relevant regression tests.
- Staging: Playwright user journeys using synthetic identities, cross-tenant negative tests, storage tests, notification tests and failure/retry tests.
- Before production: reviewed release checklist, security advisor review, migration diff, backup/restore evidence, change approval and rollback plan.
- Periodically: dependency review, access review, key rotation, incident exercise, restore test and external penetration test by a qualified provider.
- Before enterprise contracts: security questionnaire pack, architecture/data-flow diagrams, vendor inventory, incident plan, retention schedule, evidence of controls and independently scoped test report.

Use OWASP ASVS as a verification catalogue and map requirements to KRIM journeys and evidence. Do not claim an OWASP certification.

## 17. Prioritised security remediation backlog

| Priority | Work | Evidence required |
|---|---|---|
| P0 | Classify all 29 production / 31 staging RLS-no-policy advisor findings | Table owner, schema, access need, grants, intended policy and negative test |
| P0 | Review all 151 production / 55 staging authenticated SECURITY DEFINER functions | Function inventory, caller, grants, identity/org checks, safe search_path, tests |
| P0 | Enable and test leaked-password protection | Controlled Auth configuration review and sign-in tests |
| P0 | Create synthetic tenant-isolation test identities and datasets | Automated customer/partner/driver/admin negative tests |
| P0 | Runtime storage isolation testing | Cross-tenant upload/read/replace/delete and signed URL expiry tests |
| P0 | Protect public repository and deployment supply chain | Secret scanning/push protection status, workflow inventory, pinned actions and token scope |
| P1 | Verify Auth/MFA/session/recovery/SMTP settings | Dashboard evidence and controlled account tests |
| P1 | Review public grants, views and Edge Functions | Grant/policy/function inventory with threat analysis |
| P1 | Implement security event monitoring and alert exercises | Alert evidence, owner, escalation and audit retention |
| P1 | Confirm backup/restore and RTO/RPO | Successful isolated restore report |
| P1 | Implement data classification and retention register | Data inventory, legal basis/purpose, retention and deletion test |
| P1 | Establish vendor and subprocessor register | DPA, region, security evidence and offboarding |
| P2 | Add SBOM and release provenance | Build artifact and dependency inventory |
| P2 | External penetration test | Independent scoped report and retest |
| P2 | Incident response and disaster recovery exercises | Exercise report and corrective actions |

Do not bulk-add permissive policies, revoke every SECURITY DEFINER function, or change Auth settings without classifying the affected workflow and testing in staging first.

## 18. Release gate

A release involving personal data or privileged workflows cannot proceed to production until:
- No unresolved critical/high tenant-isolation defect.
- Required RLS and storage negative tests pass.
- Privileged functions have approved grants and authorization tests.
- No known secrets in repository/build artifacts.
- Auth/MFA and recovery settings are verified for the release scope.
- Security and privacy impact is reviewed.
- Backups and rollback are available.
- Monitoring and incident owners are ready.
- Data processors and legal terms are approved for the market.
- User-facing privacy notices and retention practices match actual behavior.

If any gate fails, block the affected feature/market and keep existing safe operations available where possible.

## 19. Immediate next actions

1. Create an owner-approved security findings register from the exact advisor output; identify each no-policy table and each SECURITY DEFINER function by business owner and access path.
2. Verify repository protections and secret scanning in GitHub settings (connection cannot currently read branch protection or secret-scanning settings).
3. Verify Supabase Auth security settings through dashboard/config review.
4. Create synthetic tenant test accounts and automated Playwright/API tests.
5. Complete private storage access tests.
6. Validate backups and perform an isolated restore.
7. Obtain legal review of privacy notices, processor terms, retention and international data transfers before market activation.

## 20. No-change statement

This package used read-only Supabase Security Advisor results, read-only GitHub repository/workflow/configuration inspection, and official security reference documentation.

No database rows, schema, RLS policies, grants, functions, Auth settings, MFA, storage buckets, secrets, repository settings, payment functions, production code or deployments were changed.

**Permanent KRIM trust principle:** customer trust is not a marketing statement. It is the result of access controls, privacy discipline, honest communication, tested recovery and accountable operations—continuously demonstrated.

## 21. Reference standards and official guidance

- Supabase product security and hardening: https://supabase.com/docs/guides/security/product-security
- Supabase production security checklist: https://supabase.com/docs/guides/security/production-checklist
- Supabase security testing guidance: https://supabase.com/docs/guides/security/security-testing
- Supabase shared responsibility and compliance: https://supabase.com/docs/guides/security
- OWASP Application Security Verification Standard (ASVS): https://owasp.org/www-project-application-security-verification-standard/
- OWASP Top 10: https://owasp.org/www-project-top-ten/
- NIST Cybersecurity Framework 2.0: https://www.nist.gov/cyberframework
- NIST Privacy Framework: https://www.nist.gov/privacy-framework
- GDPR official text: https://eur-lex.europa.eu/eli/reg/2016/679/oj
- India Digital Personal Data Protection Act, 2023 (official Gazette source): https://www.meity.gov.in/
- UAE data protection legislation and guidance: https://u.ae/en/about-the-uae/digital-uae/data/data-protection-laws
- Singapore PDPA guidance: https://www.pdpc.gov.sg/
- UK ICO guidance: https://ico.org.uk/for-organisations/
- US NIST Privacy Framework: https://www.nist.gov/privacy-framework

Reference links are starting points for legal/security review, not a determination of KRIM's legal obligations or compliance status.
