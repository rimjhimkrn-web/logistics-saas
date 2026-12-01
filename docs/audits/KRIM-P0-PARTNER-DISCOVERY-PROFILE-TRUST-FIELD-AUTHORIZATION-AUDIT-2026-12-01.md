# KRIM P0 Partner Discovery Profile Trust-Field Authorization Audit — 2026-12-01

## Scope and safety

Read-only inspection of the live production table `public.krim_partner_discovery_profiles`, its columns, grants, RLS policy, constraints, triggers, stored-function references and row counts. No RPC was invoked. No table rows, policies, grants, functions, schema or deployment were changed.

## Finding: authenticated users can directly write trust and publication state

**Severity: P0 authorization design defect; no exploitation observed.**

The table grants `authenticated` SELECT, INSERT, UPDATE and DELETE. Its sole RLS policy, `org_isolation_all`, permits all operations when the caller has active access to the row's `organization_id` or `admin.platform` permission. RLS scopes rows by organization but does not restrict which columns an organization member may change.

Columns exposed to this broad write path include:

- `onboarding_status` — includes `approved`, `activated`, `suspended`, and other lifecycle states.
- `verification_status` — includes `verified`, `rejected`, and `expired`.
- `visibility_status` — includes `public` and `reviewable`.
- `self_registration_enabled` — controls self-registration.
- `source_opportunity_id` — discovery provenance linkage.
- `metadata` — may contain review, source and outreach-control metadata.

No non-internal trigger exists on the table. The table has no column-level privilege restrictions or transition guard. Thus an authenticated member with access to a profile row can attempt to change review-controlled trust/publication fields directly, subject only to RLS and basic CHECK constraints. The constraints validate allowed strings, not whether the actor is authorized to make a transition.

Important precision: the table currently contains **zero rows**, so no live record was found to have been self-verified or self-published. This is a design vulnerability, not evidence of an actual exploit or unauthorized public listing.

## Current table controls

- RLS enabled; authenticated policy `org_isolation_all` uses `private.krim_has_organization_access(auth.uid(), organization_id)` OR `admin.platform` permission.
- Authenticated has SELECT/INSERT/UPDATE/DELETE table privileges.
- `anon` has no table grant in the inspected effective-grant list.
- `service_role` has full table privileges.
- No user-defined triggers on the table.
- Constraints enforce valid enumerated values, unique discovery slug, primary key and optional source-opportunity foreign key; they do not enforce reviewer authority or legal state transitions.
- Table currently has 0 rows; public visibility 0; verified profiles 0.

## Data creation path observed

The only stored function whose definition directly references this table in the production catalog scan was `public.krim_internal_process_growth_signals(integer)`. It is SECURITY DEFINER, not executable by anon or authenticated, and creates intake profiles in a private/discovered/not_started state with verification and human review required and outreach disabled. This is an appropriate server-side intake pattern, but it does not justify broad authenticated direct-write privileges.

No table trigger was found to enforce trust-state transitions. The current catalog scan did not establish a complete frontend or external-client call-site inventory; therefore, do not claim there are no external callers.

## Required remediation design (not applied)

1. Revoke authenticated INSERT, UPDATE and DELETE on `public.krim_partner_discovery_profiles`; preserve only the minimum read privilege required by confirmed UI use cases.
2. Keep trust/lifecycle/publication fields (`onboarding_status`, `verification_status`, `visibility_status`, `self_registration_enabled`, `source_opportunity_id`, reviewer metadata) writable only through narrow privileged server-side operations.
3. If partner self-service editing is required, add an authenticated SECURITY DEFINER RPC that binds the actor through `auth.uid()`, active membership, exact organization/profile ownership and an explicit editable-column allowlist. It must never accept or update trust/lifecycle/publication fields from the caller.
4. Add a database transition guard for trust-controlled fields so accidental future grants or privileged application mistakes cannot bypass reviewer authority, independent-review requirements and audit history.
5. Record every invite, registration, verification, rejection, publication, suspension and reactivation transition in an append-only audit record with actor, role, reason, prior state, new state and timestamp.
6. Review whether `organization_id` may legitimately be null after registration; discovery intake may remain unlinked/private, but linking to an organization must be a separate verified operation.
7. Trace actual UI, Edge Function, workflow and external callers before revoking grants; replace any legitimate direct write with the narrow RPC first.
8. Test anon denial, partner own-profile safe edits, partner trust-field escalation denial, cross-organization IDOR, suspended membership, admin AAL2 reviewer flow, independent reviewer, service-role intake, and audit immutability in a disposable schema.

## Rollout blockers

- Migration ledger reconciliation remains NO-GO.
- Production/staging function and migration definitions are divergent.
- No complete browser/Edge Function call-site proof for this table yet.
- No actual-KRIM negative authorization runtime tests have been run for this table.

Do not revoke grants or add a trigger in production until caller dependencies are traced and a disposable integration test passes. Do not use a broad `REVOKE ALL` without preserving confirmed read access and service-role intake.

## Decision

**Finding reconfirmed: YES.**
**Rows affected: 0 at inspection time.**
**Remediation design: READY FOR IMPLEMENTATION AFTER CALLER TRACE.**
**Database changes: NONE.**
**Production release: NO-GO.**