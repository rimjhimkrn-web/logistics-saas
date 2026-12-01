# KRIM P0 Partner Suspension, Restriction, Reactivation and Offboarding Audit — 2026-12-01

## Scope and method
Read-only static audit of the production Supabase catalog for partner organization lifecycle, verification, compliance, capability/service-area state, function grants, RLS and scheduled jobs. No rows or personal data were exported. No database changes, simulated state transitions, or migrations were run. Findings describe deployed definitions and catalog state, not proof of exploitation or runtime behaviour.

## Executive decision
**Partner commercial activation remains NO-GO.** The system has useful hard gates: the compliance-current helper requires an active registered-business organization, verified identity, compliant status, approved/active lifecycle, and a latest approved unexpired compliance review. Compliance rejection changes the organization to restricted/non-compliant; verification rejection also restricts it. However, the inspected catalog does not expose a dedicated partner organization suspension/reactivation/offboarding RPC or a compliance-expiry scheduler. A time-expired review causes the helper to return false, but the organization, capability and service-area records are not automatically transitioned by the inspected mechanism. This is a fail-closed eligibility check, not a complete operational suspension workflow.

## Controls confirmed

### 1. Compliance review and state transitions
- `public.krim_admin_review_partner_compliance(bigint,text,jsonb,text,timestamptz)` is SECURITY DEFINER with empty search_path. It requires authenticated AAL2 and `admin.platform`, a 20–2000 character rationale, exactly four baseline checks (business registration, tax registration, operating authority, insurance liability), and a future approval validity not exceeding 365 days.
- Approval requires every check to be verified or explicitly not-applicable with a rationale; verified evidence must match the current evidence row, storage owner, MIME type and file size.
- Approval sets organization compliance to compliant and lifecycle to approved. Rejection sets non-compliant/restricted and records restricted/review metadata. On-hold sets compliance pending while lifecycle remains approved; downstream eligibility must therefore consistently check compliance status and latest review, not lifecycle alone.
- `public.krim_admin_review_partner_verification` is SECURITY DEFINER with empty search_path, requires AAL2 and `admin.platform`, checks active registered-business organization details and private evidence ownership. Approval marks identity verified but compliance pending; rejection marks lifecycle restricted, identity rejected, compliance non-compliant and onboarding blocked.
- Compliance evidence submission derives the actor from `auth.uid()`, requires organization access via `partner.manage`, requires a verified registered-business organization, and checks private object owner, MIME type and size. It supersedes prior current evidence rows.
- Authenticated users have no direct UPDATE or DELETE privilege on organizations, capabilities, service areas, verification cases, compliance evidence or compliance reviews. Authenticated RLS is read-scoped; writes are mediated through privileged RPCs. This is a positive control.

### 2. Compliance-current eligibility gate
`private.krim_partner_compliance_is_current(organization_id)` returns true only when:
- organization status is active;
- account mode is registered_business;
- identity is verified;
- compliance status is compliant;
- lifecycle is approved or active; and
- the latest compliance review is approved, has a non-null valid_until, and valid_until is in the future.

This helper fails closed on an expired review. It does not itself update lifecycle, capability or service-area rows, cancel reservations, revoke assignments, or notify affected customers/partners.

### 3. Reviewer independence
- Compliance review has a BEFORE INSERT trigger calling `private.krim_guard_partner_compliance_independent_review()`.
- Verification case has a BEFORE UPDATE trigger calling `private.krim_guard_partner_verification_independent_review()`.
- Earlier partner onboarding audit found the verification review path and independent-review guard consult different submitter records (`krim_partner_verification_cases.submitted_by` versus organization metadata). That discrepancy remains a separate remediation item and should be resolved using the immutable case submitter as the canonical source.
- The compliance review RPC stores `reviewed_by=auth.uid()`; the trigger is intended to enforce separation. A controlled negative test is still required to prove the guard rejects the original submitter and concurrent duplicate reviews.

## Gaps and risks

### P0 — no complete suspension/reactivation/offboarding command path found
The organization table has lifecycle timestamps including restricted, suspended and closed, but the inspected public/private function inventory returned no dedicated organization suspension, restriction override, reactivation, or offboarding operation. No organization UPDATE trigger was found in the relevant trigger inventory; the organization triggers observed were creation audit only. Authenticated direct updates are revoked, while service_role retains UPDATE. This creates a privileged operational dependency without a documented, narrowly scoped, auditable state-transition API in the inspected surface.

**Required:** introduce a reviewed admin-only lifecycle RPC with AAL2, permission and reason checks; independent reviewer or dual control for reactivation; state-transition matrix; actor/time/reason audit; and atomic invalidation of eligible capabilities, service areas, unpublished capacity, future reservations and pending offers. Do not implement until migration history is reconciled and disposable-database tests pass.

### P0 — compliance expiry does not automatically suspend operations
No active cron job matching partner/compliance/verification expiry was found. The only matching job was `krim-partner-assignment-expiry` every five minutes. Expired approval is rejected by the helper at call time, but no inspected job updates the organization state or alerts an operator.

**Required:** scheduled expiry scan with bounded batches, row locking/idempotency, event and alert creation, and tests for the exact expiry boundary/timezone. Recheck eligibility at every sensitive action, including quote award/acceptance, capacity publication/reservation, assignment activation and dispatch authorization. Do not rely solely on a background job.

### P0 — downstream records may remain visibly active after eligibility loss
A helper returning false is not equivalent to revoking already active capability/service-area records or cancelling held/confirmed capacity. The inspected schema has separate capability and service-area records; there is no demonstrated cascade from expiry/restriction to those records or to capacity reservations, assignments and dispatch authorizations.

**Required:** establish a single eligibility predicate used by every consumer; invalidate or mark downstream records unusable transactionally on restriction, suspension, closure, verification revocation or expiry; preserve historical records rather than deleting them; and prevent dispatch/recovery paths from bypassing the check.

### P1 — approval validity is a generic review deadline, not proven document-derived
The review RPC requires a reviewer-supplied valid_until within 365 days. The baseline check payload and evidence records do not, in this function, enforce issuer, registration reference, document issue/expiry dates, asset linkage, or that review validity is no later than the earliest underlying mandatory document expiry.

**Required:** typed evidence metadata, independent authenticity checks, jurisdiction-specific rules, and a computed effective eligibility expiry equal to the earliest required document/approval expiry.

### P1 — on-hold leaves lifecycle approved
The on_hold branch sets compliance pending but leaves partner_lifecycle_status approved. The current compliance helper still returns false because it also requires compliant status and a latest approved review, which is positive fail-closed behaviour. Other consumers must not treat lifecycle approved as sufficient.

**Required:** either introduce an explicit compliance_hold/restricted lifecycle state, or formally enforce the central eligibility predicate everywhere and test all public/internal paths.

### P1 — no live lifecycle evidence
Production snapshot:
- Organizations: 14 total; lifecycle status not_applicable: 13, verification_pending: 1.
- Verification cases: 1 open.
- Compliance reviews: 0.
- Compliance evidence: 0.
- Partner capabilities: 1 record (previous audit identified it as pending; no active/verified capability).
- Partner service areas: 0.
No verified/compliant partner, approved compliance review, or operational suspension/reactivation journey is demonstrated by production records.

## Required negative and lifecycle tests
1. Expired compliance review blocks capability publication, quote award, capacity reservation, assignment activation, dispatch authorization and exception recovery.
2. Rejected, on-hold, suspended, restricted, closed, inactive organization blocks every sensitive operation.
3. Organization suspension atomically disables new capacity and invalidates future availability; historical shipments remain auditable.
4. Expiry worker is idempotent, bounded, observable, retryable and safe under concurrent execution.
5. Reactivation requires current identity and all jurisdiction-specific compliance evidence, fresh review, AAL2 and independent approval; it must not revive old reservations or dispatch authorizations.
6. Partner cannot self-approve or self-reactivate; case submitter identity is immutable and canonical.
7. Revoked/expired documents immediately fail at sensitive action time even if a scheduler is delayed.
8. Multi-leg shipment and already-in-transit cases receive explicit safety handling; do not silently strand freight or mark delivery complete.
9. Customer, partner, driver and operations notifications are recorded with delivery state, retries and escalation.
10. No direct authenticated table write, stale JWT, service-role endpoint, workflow action or legacy RPC bypasses the lifecycle gate.

## Recommended implementation order
1. Complete migration source reconciliation and define canonical lifecycle state machine.
2. Inventory every eligibility consumer and route all sensitive actions through one current predicate.
3. Design and test admin lifecycle RPC and append-only audit events.
4. Add expiry scheduler, alerts, retries and operational runbook.
5. Add atomic downstream invalidation and in-transit exception handling.
6. Run negative/integration/concurrency tests on disposable PostgreSQL before staging deployment.
7. Only then consider controlled partner pilot, with legal/compliance approval.

## Evidence limitations
This is a catalog/function/policy/cron static audit. No authenticated role impersonation, RPC invocation, expiry-time simulation, concurrent review, storage access test, Edge Function caller-chain review, or real partner operation was performed. Absence from the name-filtered function/job inventory is not proof that no external process exists; it means no such control was demonstrated in the inspected Supabase catalog.
