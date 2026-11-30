# KRIM Global Identity, Authentication & Access Management Architecture — 1 December 2026

**Status:** Proposed target identity and access architecture for owner review. Documentation only. No auth settings, users, roles, sessions, RLS, secrets or production systems were changed.

## 1. Executive decision

Keep Supabase Auth as KRIM's current authentication foundation and build a consistent KRIM identity, organisation-membership and authorization layer around it. Do not create separate user accounts for every ecosystem, and do not replace the identity provider without evidence.

The permanent model is:

- One human identity per person, with verified login methods.
- One or more organisation memberships per person.
- Roles and permissions scoped to the organisation and operational context.
- Separate platform-level privileged access.
- Resource-level authorization enforced server-side and in PostgreSQL RLS.
- Authentication strength (including MFA) appropriate to action risk.
- Secure account recovery, session/device management and audit.
- Federation/SSO for enterprise customers when justified and configured.

Authentication proves who is signing in. It does not by itself prove what the person may access.

## 2. Fresh read-only implementation inspection

Read-only metadata inspection was run on 1 December 2026 against:
- Production: `ebltviniygljwwseplph`.
- Staging: `qrpcivhdxobiaofppbkl`.

The following selected identity/access structures were found in both projects:

| Structure | Confirmed purpose from columns |
|---|---|
| `krim_organizations` | Organisation identity, type, legal/display name, country/market, currency, timezone and lifecycle/verification fields |
| `krim_organization_members` | User-to-organisation membership, role/status and legacy customer/partner references |
| `krim_security_roles` | Role codes/names and system-role marker |
| `krim_security_permissions` | Permission code, resource type, action and system-permission marker |
| `krim_role_permissions` | Role-to-permission mapping |
| `krim_user_role_assignments` | User, organisation, role, active state and assigning actor |
| `krim_user_security_profiles` | MFA requirement/enforcement status and privileged access level |
| `krim_user_devices` | Device fingerprint hash, platform, last-seen/trust/status metadata |
| `krim_auth_sessions` | User, Auth session ID, organisation context, expiry and revocation metadata |
| `admin_users` | Platform admin user mapping |
| `krim_audit_events` | Actor, organisation, event/entity, request ID and state metadata |
| `krim_network_memberships` | Organisation's network membership and role/status |

These tables exist in both environments with matching selected column lists in the inspection. This does not prove their policies, data consistency, constraints, active usage or runtime behavior.

Earlier project audit identified 11 roles, 23 permissions and 154 mappings in a previous snapshot. Those counts are historical, not revalidated in this package.

### Important implementation caveat
The inspection did not verify current enabled Auth providers, password rules, email/phone verification settings, MFA enrolment population, session limits, SSO connections, production redirect allowlists, SMTP delivery, OAuth provider secrets or user account recovery. These require controlled dashboard/configuration review and test accounts. No claim is made that those settings are currently ready.

## 3. Identity model

### Person identity
A person has a stable internal user identity linked to the Auth provider's immutable user ID. Login identifiers (email/phone) are verified attributes and may change; they are not primary identity keys.

A person can:
- Join multiple companies/organisations.
- Hold different roles in each organisation.
- Use multiple verified login methods where configured.
- Have separate personal preferences and notification consent.
- Be suspended or removed from one organisation without automatically deleting their global identity or other memberships.

### Organisation identity
An organisation is a business/legal entity or operational tenant. It has:
- Legal/display identity and jurisdiction.
- Organisation type and lifecycle.
- Memberships and role assignments.
- Verification/compliance state where applicable.
- Service/market entitlements and operational settings.

Do not treat a business email domain as proof of organisation membership or ownership.

### Membership lifecycle
`invited → accepted → active → suspended / revoked / expired`

- Invitation must be scoped to an organisation, intended email/identity and role.
- Acceptance must verify the intended identity and invitation state.
- Role assignment must be authorised by a designated organisation administrator.
- Membership changes must be audited.
- Revocation must block new requests immediately at the authorization layer.
- Existing tokens and cached context must not preserve privileges after revocation beyond a documented, tested security window.
- Ownership transfer requires stronger verification and dual control for sensitive organisations.

### Multiple organisation context
Users explicitly choose or enter an authorised active organisation. Every server/database operation resolves membership and permission for the requested organisation. Never trust an organisation ID merely because it came from browser state, URL, request body or JWT user metadata.

## 4. Authentication methods and account lifecycle

Use methods appropriate to audience, risk, accessibility and provider availability:

1. Email/password with verified email and secure password reset.
2. Email one-time code or magic link where deliverability and abuse controls are proven.
3. Phone OTP only after provider, consent, cost and anti-abuse controls are validated.
4. Social login as an optional convenience, not the only recovery method.
5. Enterprise SAML/OIDC SSO for organisations that require it and where supported by the selected plan/configuration.
6. Passkeys/WebAuthn as a future high-value option after compatibility and recovery design are tested.

Do not enable every method on day one. Select the minimum reliable set for the first validated user journeys.

### Registration and onboarding
- Collect minimum required information.
- Verify the chosen contact method.
- Separate person account creation from organisation creation/joining.
- Require organisation invitation/approval for restricted workspaces.
- Capture privacy notice and required consents separately from marketing consent.
- Avoid collecting sensitive identity documents until a defined lawful need, retention and secure workflow exist.
- Use risk-based verification for business, driver, financial and regulated roles.

### Account recovery
- Secure, expiring, single-use reset/recovery tokens.
- Rate limits and abuse detection.
- Re-authentication for changing login identifiers or security factors.
- Notifications on important security changes.
- Recovery process for lost MFA/device with identity proofing and audit.
- Never allow support staff to bypass MFA solely based on an email or phone request.

### Account closure
- Revoke active sessions and credentials.
- Remove or revoke organisation memberships as required.
- Preserve records required for legal, finance, safety or dispute obligations.
- Delete/anonymise personal data only under approved retention and legal rules.
- Ensure account closure does not corrupt shipment, audit or financial history.

## 5. Authorization architecture

Authorization is layered:

1. Authentication: verified user/session.
2. Platform access: whether the user is a platform operator/admin.
3. Organisation membership: active membership in the tenant.
4. Role and permission: allowed action in that organisation.
5. Resource relationship: access to this shipment, quote, document, facility, assignment or finance record.
6. Contextual controls: status, verification, market, time, risk, MFA and approval requirements.

A signed-in user is not automatically an authorised customer, partner, driver, warehouse user or administrator.

### Role-based access control
Use roles as bundles of permissions, scoped to organisation and effective period. Example role families (proposed names, not a command to insert roles):

- Organisation Owner
- Organisation Administrator
- Operations Manager
- Dispatcher
- Customer Requester
- Customer Finance
- Partner Administrator
- Partner Operations
- Partner Finance
- Driver
- Warehouse Manager
- Warehouse Operator
- Customs/Trade Specialist
- Support Agent
- Auditor / Read-only Reviewer
- KRIM Platform Support
- KRIM Security Administrator
- KRIM Finance Administrator
- KRIM Super Administrator (break-glass only)

Do not give broad roles to make onboarding easier. Create job-specific least-privilege permissions.

### Permission design
Use stable permission codes and explicit resource/action pairs, for example:
- `shipment.read`, `shipment.create`, `shipment.assign`
- `quote.read`, `quote.issue`, `quote.accept`
- `document.read_sensitive`, `document.upload`, `document.verify`
- `driver.assignment.read_own`, `driver.pod.submit`
- `warehouse.inventory.move`
- `finance.invoice.read`, `finance.journal.approve`
- `organization.member.invite`, `organization.member.revoke`
- `platform.market.activate`, `platform.security.review`

Permission examples are conceptual. Align to the existing permission catalogue; do not create duplicates without a full inventory.

### Resource and relationship authorization
- Customer access is limited to own organisation's data and explicitly shared shipment records.
- Partner access is limited to assigned/contracted shipment legs and its own capability/compliance records.
- Driver access is limited to active/authorised assignments and minimum necessary instructions.
- Warehouse access is limited to assigned facility, inventory and handling operations.
- Customs specialists see only authorised trade records and documents.
- Finance users see only approved finance scopes; operational roles do not inherit payment/ledger access.
- Support agents receive time-limited, reasoned, audited access with masking and customer-visible controls where appropriate.
- Platform admins do not receive unrestricted access by default; use just-in-time privilege for sensitive support tasks.

## 6. MFA, privileged access and step-up verification

Require stronger authentication for:
- KRIM platform administrators and security/finance operators.
- Organisation owners/admins managing users or legal/business settings.
- Finance approvals, refunds, payouts or ledger operations (when legally enabled).
- Partner/driver verification approvals and sensitive compliance decisions.
- Export of sensitive data and access to high-risk documents.
- Credential, payment or integration-secret management.

Use MFA and verify assurance level server-side for privileged actions. A frontend badge or user-editable profile field is not proof of MFA.

Use step-up authentication for high-risk actions even when a user already has an ordinary session. Keep break-glass access time-limited, reason-coded, alerted and reviewed.

Prior security audit found selected partner/driver approval functions checking MFA AAL2. Preserve these controls and test them; do not weaken MFA to simplify owner previews.

## 7. Session and device security

- Use short-lived access tokens and refresh-token rotation/reuse detection according to current provider guidance.
- Keep token expiry within provider-recommended bounds; do not choose very short lifetimes that cause reliability issues without threat analysis.
- Maintain session/device inventory with last activity, platform, approximate metadata and revocation state.
- Allow users to view and revoke their sessions/devices.
- Require reauthentication for sensitive account changes.
- Detect suspicious sign-in patterns and notify users appropriately.
- Enforce inactivity/max lifetime policies where plan and product support allow; verify actual configuration.
- On membership/role revocation, ensure authorization checks consult current state or a reliable invalidation mechanism.
- For particularly sensitive operations, validate session revocation/assurance rather than relying only on a still-unexpired JWT.
- Never log access tokens, refresh tokens, OTPs, passwords or recovery secrets.

The presence of `krim_auth_sessions` and `krim_user_devices` is not proof that they are synchronized with provider sessions or that revocation is enforced. This must be tested.

## 8. RLS and secure backend rules

- Enable RLS for exposed tables and define policies by actual tenant/resource relationship.
- Use `auth.uid()` as the authenticated identity anchor, then verify active membership and resource relationship.
- Do not authorize with user-editable `user_metadata` claims.
- Do not rely on frontend role state or `TO authenticated` alone.
- For UPDATE policies, validate both old-row access and new-row ownership using `USING` and `WITH CHECK`.
- Review views for RLS bypass; use security-invoker semantics where supported/appropriate or restrict access.
- Treat SECURITY DEFINER functions as privileged APIs; narrow grants, explicit identity and permission checks, safe search_path, input validation, audit and tests.
- Do not expose service-role/secret keys to browser/mobile code.
- Protect public endpoints with rate limits, verification and abuse controls.
- Use server-side checks for sensitive operations even where RLS exists.

Prior audit found 24 public tables without policies in each project in its then-current snapshot. Classify exposure and intended access table by table. Never add one generic policy across all tables.

## 9. Global user experience and account separation

- Localise login, verification, recovery, errors and security notices.
- Support multiple country phone formats and localised date/time.
- Keep a single account across approved markets while applying local legal/privacy controls.
- Separate personal profile, organisation membership and role assignment.
- Make active organisation and workspace context visible.
- Do not assume one person is one business, or one account belongs to one ecosystem.
- Support accessible recovery for users with limited connectivity and varied devices.
- Do not expose whether a sensitive email/phone account exists in public recovery flows.

## 10. Enterprise federation and developer identity

Later enterprise capabilities may include:
- SAML 2.0 / OIDC federation.
- Multiple identity providers for separate enterprise tenants.
- Domain verification and controlled invitation.
- Attribute mapping with allowlisted claims.
- SCIM provisioning/deprovisioning if provider support and demand justify it.
- OAuth authorization for third-party applications.
- Scoped API credentials with rotation, expiry, audit and revocation.
- Service identities for backend automation, distinct from human accounts.

Never accept an IdP-supplied role or group without validating its mapping to KRIM's organisation, role and permission catalogue. Federation authenticates identity; KRIM still owns authorization.

## 11. Platform administration and support access

- Separate platform roles from tenant roles.
- Use just-in-time privileged access for production support.
- Require MFA, reason/ticket reference, duration and audit.
- Mask sensitive customer/driver data by default.
- Require approval by a second authorised person for high-risk access or changes.
- Log who accessed what, when, why, and which fields/actions were performed.
- Alert on break-glass and unusual privilege escalation.
- Provide emergency access revocation and incident response.

No universal admin account, shared passwords or permanent unrestricted support impersonation.

## 12. Identity threat model and abuse controls

Address:
- Credential stuffing and brute force.
- OTP bombing and SMS toll fraud.
- Phishing and malicious redirects.
- Session theft and refresh-token leakage.
- Account takeover and insecure recovery.
- Invitation theft and organisation takeover.
- Privilege escalation and role tampering.
- Cross-tenant IDOR/BOLA.
- Malicious insiders and support abuse.
- Compromised OAuth/SSO provider.
- Device loss and shared terminals.
- Stale access after employee departure.
- API key leakage and over-scoped integrations.

Controls include rate limits, anomaly alerts, verified redirects, PKCE where applicable, secure secret storage, session revocation, least privilege, dual control, tenant tests and incident playbooks.

## 13. Mandatory identity acceptance tests

Use synthetic accounts across separate test organisations. Never test with real customer/partner personal data.

### Account and membership
1. One person can join two organisations without duplicating identity.
2. A user cannot switch to an organisation without active membership.
3. An invitation cannot be accepted by the wrong identity or twice.
4. Revoked/suspended membership blocks access promptly.
5. Leaving one organisation does not delete access to another valid membership.
6. User-editable metadata cannot grant a role or permission.

### Roles and permissions
7. A customer cannot invoke partner or driver actions.
8. A partner cannot view another partner's organisation data.
9. A driver cannot access another driver's assignment or evidence.
10. Warehouse staff cannot cross facility boundaries.
11. Finance approval requires designated permission and step-up authentication.
12. A tenant administrator cannot grant platform administrator privileges.
13. Role downgrade/revocation is enforced for existing sessions.

### Authentication and sessions
14. Unverified contact methods cannot be used where verification is required.
15. Recovery tokens expire and cannot be reused.
16. MFA-required users cannot perform privileged operations at insufficient assurance.
17. Revoked session cannot perform sensitive action after the defined revocation window.
18. Device/session revocation works and is audited.
19. Login, OTP and recovery abuse controls resist repeated attempts.
20. Redirect/callback allowlists reject unapproved origins.

### Platform and enterprise
21. Staging owner preview cannot grant production access.
22. Support access is time-limited, approved and audited.
23. SSO claims cannot directly create privileged KRIM roles.
24. API keys are scoped, revocable and never expose tenant-wide access unintentionally.

## 14. Prioritised implementation backlog

| Priority | Action | Acceptance evidence |
|---|---|---|
| P0 | Inventory all Auth configuration and enabled providers in both projects | Exported/recorded config review; redirects, email/phone, password, MFA and session settings |
| P0 | Map all identity/role tables, policies, triggers and RPCs | Complete data-flow and dependency register |
| P0 | Reconcile organisation membership and role assignment sources | One canonical effective-membership/permission resolution path |
| P0 | Cross-tenant authorization regression tests | Synthetic multi-organisation negative tests pass |
| P0 | Privileged access and MFA audit | All sensitive actions have server-side assurance checks and audit |
| P1 | Session/device revocation verification | Provider session and KRIM session state tested end-to-end |
| P1 | Secure account recovery and invitation journeys | Expiry, replay, wrong identity and abuse tests pass |
| P1 | Admin/support just-in-time access | Approval, expiry, masking, audit and alert evidence |
| P2 | Enterprise SSO discovery | Buyer demand, plan/cost, IdP and lifecycle requirements validated |
| P2 | Passkeys and SCIM assessment | Compatibility, recovery and unit economics justified |
| P2 | Identity threat monitoring | Alerts, response owner and incident playbook verified |

## 15. Rollout sequence

1. **Discover:** inspect Auth settings, identity tables, functions, RLS and redirect configuration.
2. **Model:** map one canonical person/organisation/membership/role path; identify legacy bridges.
3. **Test:** build synthetic customer, partner, driver, warehouse, finance and admin identities.
4. **Harden:** fix only confirmed issues through reviewed isolated PRs/migrations.
5. **Pilot:** test one low-risk customer and partner onboarding journey in staging.
6. **Expand:** add driver, warehouse, enterprise and support journeys after their tests pass.
7. **Federate:** enable enterprise SSO only when a real customer requires it and legal/provider costs are understood.
8. **Operate:** continuously review privileged access, sessions, alerts, membership and recovery.

## 16. Explicit no-change statement

This package consisted of current Supabase documentation review and read-only metadata inspection of selected identity-related tables in production and staging, plus this architecture document.

No users, sessions, roles, permissions, Auth providers, MFA settings, RLS policies, functions, secrets, redirects, storage, payment settings, database schema or deployments were changed.

**Permanent identity principle:** one person, one trustworthy identity, many explicitly authorised organisational relationships, least privilege at every resource, and auditable control over every privileged action.
