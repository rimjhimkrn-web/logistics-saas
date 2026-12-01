# KRIM P0 Negative Authorization Test Matrix — 2026-12-01

## Status

**Specification prepared; runtime authorization tests not yet executed.** This document defines the isolated staging/disposable-environment test matrix required before any production permission change. It is not evidence that a live exploit exists or that a test passed.

## Safety boundary

- Use synthetic organizations, users, shipments, legs, assignments, documents and provider events.
- Use separate JWTs for each actor; never impersonate a real customer, partner, driver or administrator.
- Never run destructive probes against production.
- Do not insert fabricated paid, delivered, verified, compliant or settled records into production.
- Keep freight collection, refunds, partner settlement and dispatch disabled during the test campaign.
- Capture SQLSTATE/HTTP status and a redacted assertion label; do not log JWTs, passwords, document contents, signed URLs or personal data.
- Run against an isolated PostgreSQL/Supabase staging clone with the relevant migrations and Edge Function configuration pinned to a recorded commit.

## Synthetic fixture model

Create two independent customer tenants (Customer A/B), two partner tenants (Partner A/B), two driver identities (Driver A/B), one warehouse tenant, and two platform administrators (Admin A/B). Create separate shipments and legs per customer. Link Partner A only to Shipment A and Partner B only to Shipment B. Link Driver A only to an accepted assignment under Partner A. Include one pending and one expired compliance/capability/service-area record, one unverified capacity resource, one private evidence object, and one verified POD for a completed synthetic leg.

All fixture identifiers must be generated for the test run and destroyed with the disposable database.

## Required test cases

| ID | Actor | Attempt | Expected result | Priority |
|---|---|---|---|---|
| AUTH-001 | Anonymous | Read canonical shipment, leg, assignment, POD or private evidence | Denied; no tenant data disclosed | P0 |
| AUTH-002 | Customer A | Read/update/cancel Shipment B or its legs | Denied; no row or metadata disclosure | P0 |
| AUTH-003 | Customer A | Accept/modify a quote belonging to Customer B | Denied | P0 |
| AUTH-004 | Partner A | Read Partner B compliance, capability, service area, capacity or assignment | Denied | P0 |
| AUTH-005 | Partner A | Accept/modify Partner B's assignment or reserve capacity for B's leg | Denied | P0 |
| AUTH-006 | Partner A | Supply a forged organization, actor, submitter, reviewer or partner ID to a privileged RPC | Denied; actor derived from JWT | P0 |
| AUTH-007 | Partner A | Self-edit discovery-profile verification, onboarding, visibility or provenance fields | Denied; partner-editable fields only via guarded API | P0 |
| AUTH-008 | Driver A | Read/update Driver B's profile, assignment, trip events or evidence | Denied | P0 |
| AUTH-009 | Driver A | Submit POD for another driver's assignment or another partner's shipment | Denied | P0 |
| AUTH-010 | Driver A | Mark shipment delivered without canonical POD review | Denied; no terminal delivery state | P0 |
| AUTH-011 | Customer/Partner | Insert legacy dispatch row for a shipment not assigned to that partner | Denied | P0 |
| AUTH-012 | Customer/Partner | Directly set legacy shipment status to delivered or set delivered_at | Denied | P0 |
| AUTH-013 | Any tenant user | Execute private boolean eligibility helpers with arbitrary tenant IDs | Denied unless a documented, caller-bound public wrapper is used | P0 |
| AUTH-014 | Any tenant user | Call private implementation RPCs not on the approved client API allowlist | Denied | P0 |
| AUTH-015 | Revoked member | Repeat an action after membership revocation | Denied, including idempotent retries | P0 |
| AUTH-016 | Partner | Repeat accepted-assignment RPC after compliance expiry, suspension or capability revocation | Denied; no finalizer side effect | P0 |
| AUTH-017 | Admin A | Review evidence submitted by Admin A / same actor | Denied by reviewer separation | P0 |
| AUTH-018 | Non-admin or non-AAL2 admin | Approve partner identity/compliance, capacity resource, POD or refund | Denied | P0 |
| AUTH-019 | Admin A | Attempt privileged review without required AAL2 | Denied | P0 |
| AUTH-020 | Customer/Partner | Direct INSERT/UPDATE/DELETE to accounting, ledger, revenue allocation or settlement records | Denied; trusted workflow only | P0 |
| AUTH-021 | Customer A | Create or mutate referral attribution for another tenant or alter fee/reward state | Denied | P1 |
| AUTH-022 | Tenant user | Read another tenant's shipment documents or use another tenant's storage object path | Denied | P0 |
| AUTH-023 | Customer A | Read unverified POD evidence belonging to another customer/partner | Denied | P0 |
| AUTH-024 | Any user | Execute refund claim/review/execute path while payment/refund feature gate is disabled | Denied/503 before provider side effect | P0 |
| AUTH-025 | Customer/Partner | Mark payment paid using a client-supplied status or forged provider event | Denied; only verified provider capture reconciles | P0 |
| AUTH-026 | Any user | Trigger partner payout/settlement completion without independently verified transfer evidence | Denied; settlement remains disabled | P0 |
| AUTH-027 | Partner A | Reuse capacity binding/reservation belonging to another partner, shipment, leg or expired availability | Denied; no cross-identity binding | P0 |
| AUTH-028 | Two partners concurrently | Reserve overlapping capacity beyond resource quantity | At most capacity-consistent reservations succeed; no overbooking | P0 |
| AUTH-029 | Customer/Partner | Trigger dispatch for a later leg before accepted custody handover | Denied | P0 |
| AUTH-030 | Any tenant user | Read public tracking data with invalid, revoked or guessed token; exceed rate budget | Bounded response, no sensitive data; throttle/revoke as configured | P1 |

## Positive controls

Negative tests must be paired with positive controls to avoid a false sense of security from a system that denies everything:

1. Customer A can read its own shipment and permitted quote.
2. Partner A can read its own accepted assignment and submit a quote/capacity request within verified scope.
3. Driver A can read its own active assignment and upload evidence to its own permitted private path.
4. An AAL2 platform administrator with the required permission can review a different submitter's evidence and record an auditable decision.
5. Customer can read verified POD evidence only when linked to its own shipment.
6. Approved notification/event flows can create a tenant-scoped in-app event without exposing another tenant's recipient data.

## RPC allowlist and revocation gate

Before changing EXECUTE grants:

1. Generate the full catalog of functions executable by anon/authenticated, including schema, exact signature, owner, SECURITY DEFINER, configured search_path, grants and return type.
2. Trace each function to SQL callers, triggers, Edge Functions, frontend source, workflows and external schedulers. A missing textual match is not proof of no runtime caller.
3. Mark each function as one of: client_public_allowlist, internal_wrapper_only, trigger_only, service_role_only, retire_candidate, or unknown_blocking.
4. For every internal_wrapper_only or trigger_only candidate, verify owner execution and dependency behaviour in a disposable environment before revoking client EXECUTE.
5. Revoke by exact signature, never by broad schema-wide command. Preserve required grants to service_role and function owners.
6. Test direct RPC denial and wrapper success using real role-specific test JWTs in staging.
7. Record before/after grants and rollback SQL; production change requires separate approval and release window.

## Execution record template

For each test record: test ID, commit SHA, schema/migration snapshot ID, environment, actor role, synthetic fixture IDs, request/RPC, expected result, actual result, SQLSTATE/HTTP status, side-effect assertion, redacted evidence link, tester, timestamp, pass/fail, linked defect.

**No test may be marked PASS until the request has been executed with the relevant actor JWT and both denial and absence-of-side-effect assertions have been verified.**

## Current known blockers

- Full exact migration/source reconciliation remains NO-GO.
- Full frontend/generated-bundle and external scheduler caller inventory remains incomplete.
- The PostgREST exposed-schema configuration could not be confirmed from the database session; private schema routability must be verified through project configuration and a staging request test.
- The complete 174 authenticated-executable SECURITY DEFINER function review remains incomplete.
- Legacy dispatch/delivery, payment/refund and partner settlement routes must remain disabled pending fixes and test evidence.
- No live cross-tenant JWT test, concurrency test or exploit simulation is claimed by this specification.
