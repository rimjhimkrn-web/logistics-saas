# KRIM P0 Partner Eligibility Enforcement Across Commercial and Dispatch RPCs — 2026-12-01

## Scope and safety
Read-only inspection of live production PostgreSQL function definitions, execution grants and central eligibility helpers for quote award, assignment acceptance, capacity reservation, assignment activation and dispatch authorization. No RPC was invoked and no database state was changed. This is static definition analysis; no authenticated negative tests or concurrent execution tests were run.

## Executive decision
**NO-GO for partner commercial activation and production dispatch.** There is a meaningful central eligibility predicate and several critical RPCs invoke it. However, enforcement is inconsistent across the lifecycle. The clearest confirmed bypass-shaped gap is the idempotent retry branch in `krim_respond_to_partner_assignment`: an already accepted assignment can enter the retry path and call the privileged finalizer without rechecking current organization eligibility, compliance validity, capability validity or assignment-to-leg exactness. The finalizer itself checks a legacy capacity commitment and assignment/shipment status, but does not independently recheck partner compliance or current capability. This is a deployed logic weakness; no exploitation or real-world shipment was demonstrated.

## Enforcement map

### 1. Customer awards a leg-scoped partner quote — strong current checks, but idempotent return needs review
`public.krim_award_leg_partner_quote(bigint)` is SECURITY DEFINER, empty search_path, executable by authenticated and service_role, not anon. It checks customer organization access and quote/shipment permissions, opportunity and quote state/expiry, registered-business organization state, current compliance helper, exact-leg capability, shipment/customer identity, active route-plan identity and no competing assignment. It creates an offered assignment and audit event.
- Positive: current compliance and exact-leg capability are checked before the award.
- Gap to test/fix: if an assignment already exists for the quote, the function returns that row after earlier checks; verify it is still an eligible live offer and has not become invalid due to partner suspension or compliance expiry. Do not let a stale assignment be surfaced as actionable.

### 2. Partner accepts an assignment — main path checks, retry path does not
`public.krim_respond_to_partner_assignment(bigint,boolean,text)` is SECURITY DEFINER, empty search_path, authenticated/service_role, not anon.
- New acceptance path checks organization access, `shipment.update`, quote validity, exact quote/shipment/partner linkage, exact leg for multi-leg, capability coverage, active registered-business organization status, and `private.krim_partner_compliance_is_current`.
- It records acceptance and then calls `krim_internal_finalize_partner_assignment` when shipment is confirmed.
- **Confirmed gap:** the early idempotent branch for an assignment already in accepted/active state and `p_accept=true` loads the shipment and calls the finalizer for confirmed shipments (or returns an idempotent result for assigned shipments) before the new-acceptance checks. It does not recheck current compliance, organization state, capability validity, service-area status, assignment leg binding or canonical capacity reservation.
- The non-multileg new-acceptance path also falls back to the first shipment leg or creates a leg if assignment leg is null. This is inconsistent with exact-leg identity and must be retired for the canonical flow.

### 3. Capacity reservation — current checks on the main reservation path, but reuse branch needs identity hardening
`public.krim_partner_reserve_shipment_leg_capacity(bigint,timestamptz,timestamptz,text)` is SECURITY DEFINER, empty search_path, authenticated/service_role, not anon.
Earlier dedicated audit confirmed that the main reservation path derives the partner actor from auth.uid, checks active membership and permission, accepted/active assignment, exact shipment/leg/partner, compliance, capability, future time window, resource/availability and idempotency, and performs reservation/binding creation in one transaction.
- Existing-binding/idempotency reuse path was separately found to select a binding by shipment_leg_id and reuse it without fully validating every shipment, partner, reservation, availability, assignment and time-window identity. See the physical-capacity reservation audit in this PR.
- No live capacity resources, availability, reservations or bindings were present in the prior production snapshot. Therefore no real reservation journey was demonstrated.

### 4. Assignment finalizer — privileged downstream bypass risk
`public.krim_internal_finalize_partner_assignment(bigint)` is SECURITY DEFINER and service_role/postgres-only (not anon/authenticated).
- It verifies shipment confirmed, assignment accepted, quote present, and a committed legacy partner capacity commitment for the same partner.
- It activates the assignment and changes shipment status to assigned after those checks.
- **Confirmed gap:** it does not call `private.krim_partner_compliance_is_current`, does not check organization active/verified/compliant/lifecycle state, does not check current capability/service area, and does not require the canonical exact-leg reservation/binding. It consumes a legacy synthetic capacity commitment.
- Since the RPC is service-role-only, exploitability depends on every privileged caller correctly enforcing eligibility. The partner acceptance retry branch above is a concrete caller path that does not revalidate those checks.

### 5. Dispatch authorization currentness — stronger fail-closed gate for canonical multi-leg dispatch
`private.krim_leg_dispatch_authorization_is_current(shipment,leg,assignment,partner)` checks:
- exact shipment/leg/assignment/partner identity;
- active route plan and plan-item identity;
- accepted/active assignment;
- active registered-business organization with verified identity and acceptable compliance/lifecycle status;
- current, approved and unexpired compliance review through `private.krim_partner_compliance_is_current`;
- verified current capability for the exact leg;
- confirmed exact-leg capacity binding and partner-owned reservation;
- current warehouse handover; and
- accepted custody transfer for subsequent legs.
This is a strong revalidation predicate for the canonical multi-leg authorization record. However, it is not a complete global guard for every legacy dispatch/finalizer path, and it requires explicit runtime negative testing.

### 6. Capability helper does not equal full commercial eligibility
`private.krim_partner_capability_covers_shipment` and `..._covers_shipment_leg` validate active verified capability, country/mode/region and weight/date scope. They do not themselves prove current compliance, active service-area approval, lane approval, physical capacity or assignment authorization. Callers must combine them with the central compliance predicate and other route-specific controls. Do not treat a true capability helper result as permission to accept or dispatch a shipment.

### 7. Legacy privileged dispatch paths remain separate
`krim_dispatch_shipment` and `krim_internal_dispatch_assigned_shipment` are service_role-only legacy dispatch functions previously found to rely on legacy capacity commitments rather than the canonical exact-leg authorization and reservation contract. They must not be considered protected merely because the canonical multi-leg helper is strong. Keep legacy dispatch disabled/retired until callers are traced and the canonical authorization is enforced end-to-end.

## Priority findings

### P0-A — Accepted-assignment idempotent retry skips current eligibility
The retry branch in `krim_respond_to_partner_assignment` can call finalization without re-running the organization, compliance and capability gates used in the initial acceptance branch. If the partner becomes suspended/restricted or compliance expires after initial acceptance but before retry, this path can still attempt finalization.

**Required:** perform current eligibility, exact assignment/leg, active capability/service-area and canonical capacity checks before every return/finalization, including idempotent retries. A retry must be safe but never weaken authorization.

### P0-B — Finalizer trusts legacy capacity and stale assignment state
The service-role finalizer is not self-protecting and does not require current compliance/capability or canonical reservation. Its caller chain must be restricted to a single reviewed orchestration path or the function must revalidate all invariants itself.

**Required:** replace legacy commitment with canonical exact-leg reservation/binding and current eligibility checks inside the finalizer; ensure caller-supplied/service-role invocation cannot bypass them.

### P0-C — Null-leg fallback conflicts with canonical exact-leg model
The new acceptance path can select the first leg or create a new leg when an assignment lacks a leg. This weakens identity guarantees and is not acceptable for a global multimodal, multi-leg operating system.

**Required:** require immutable, pre-existing exact-leg identity for canonical assignments; reject missing or mismatched leg. Legacy repair must be a separate audited migration.

### P0-D — Eligibility gates are not uniform across legacy and canonical dispatch
Canonical multi-leg authorization revalidates compliance, capability, capacity and handover. Legacy dispatch functions use older capacity commitments and do not prove equivalent checks.

**Required:** no dispatch route may advance shipment/leg state unless a current canonical authorization is bound to the exact leg. Preserve mode-specific driver checks; air/sea/rail must not be forced through road-only requirements.

## Required tests before any activation
1. Expire compliance after assignment offer; acceptance must fail.
2. Suspend/restrict organization after initial acceptance; idempotent retry must fail closed and must not finalize.
3. Expire capability or service area after initial acceptance; retry and finalizer must fail.
4. Remove/release capacity reservation after initial acceptance; retry and finalizer must fail.
5. Call finalizer directly with service_role for suspended, restricted, expired and non-compliant partners; all must fail.
6. Replay idempotency key for a different partner, shipment, leg, binding or reservation; reject.
7. Null/mismatched assignment leg; reject, never select first leg or create a replacement implicitly.
8. Verify canonical dispatch revalidation immediately before dispatch, including suspension between authorization and dispatch.
9. Verify legacy dispatch functions cannot update dispatch/shipment state without canonical authorization.
10. Run concurrency, transaction rollback and audit-event tests in a disposable copy of the schema.

## Recommended remediation sequence
1. Keep partner activation, dispatch and payout NO-GO.
2. Finish migration-source reconciliation; do not deploy ad hoc production DDL.
3. Design one central `partner_operational_eligibility(organization, scope, action)` predicate or equivalent typed policy contract, with exact jurisdiction, service, mode, capability, service-area, compliance and validity checks.
4. Revalidate inside every privileged finalizer and every idempotent retry.
5. Require exact immutable leg identity and canonical capacity reservation/binding.
6. Retire or hard-block legacy dispatch/acceptance paths.
7. Build negative/integration/concurrency tests and run them against disposable PostgreSQL before staging.

## Production evidence and limitations
Previously audited production counts: 0 shipment-partner assignments, 0 canonical capacity bindings/reservations, 0 dispatch authorizations, 0 verified active capabilities, 0 service areas. Current partner dataset has 14 organizations, one open verification case, no compliance reviews and no compliance evidence. No actual partner commercial or dispatch journey is proven.
This is static SQL/catalog analysis. No function was invoked under authenticated/service_role identities, no test data was created, and no production rows or permissions were modified.
