# KRIM P0 Privileged Assignment and Dispatch RPC Caller-Chain Audit — 2026-12-01

## Scope and method
Read-only production catalog scan, PostgreSQL function-body caller search, trigger and cron inspection, Edge Function inventory and source inspection of the potentially relevant deployed Edge Functions. GitHub default-branch code search was attempted for five RPC names but returned no indexed matches. No database changes, function invocations, deployment, or live shipment actions were performed.

## Executive decision
**Production assignment finalization and dispatch remain NO-GO.** Two direct SQL callers of `krim_internal_finalize_partner_assignment` were found: `krim_respond_to_partner_assignment` and `krim_accept_global_quote`. The latter has a materially weaker eligibility check than the former and does not call the central current-compliance predicate before finalization. The privileged finalizer is service_role-only, so ordinary authenticated clients cannot invoke it directly; however, authenticated callers can reach it through SECURITY DEFINER wrappers.

## 1. Database caller graph

### Confirmed direct callers of `krim_internal_finalize_partner_assignment(bigint)`
1. `public.krim_respond_to_partner_assignment(bigint,boolean,text)`
   - SECURITY DEFINER, empty search_path.
   - EXECUTE: authenticated and service_role; not anon.
   - On first acceptance, validates organization active/registered-business/verified/current lifecycle and calls `private.krim_partner_compliance_is_current`, then checks route capability.
   - On idempotent retry of an already accepted/active assignment, it checks organization access and `shipment.update`, but skips the current compliance/capability checks before calling the privileged finalizer when shipment is confirmed.
   - This confirms the previously identified retry-path eligibility bypass risk.

2. `public.krim_accept_global_quote(bigint)`
   - SECURITY DEFINER, empty search_path.
   - EXECUTE: authenticated and service_role; not anon.
   - It checks customer organization access and `shipment.update`, locks quote/shipment, and on an already accepted quote finds the accepted assignment and calls the privileged finalizer.
   - On first acceptance, it checks partner organization status using a permissive legacy status list (`verified/approved`, lifecycle `active/verified`, compliance `clear/compliant/approved/verified/not_required/not_applicable`) and an active verified capability row, plus shipment capability coverage.
   - It does **not** call `private.krim_partner_compliance_is_current` and does not require the latest approved unexpired compliance review. Thus its eligibility semantics are weaker than the partner acceptance RPC and can be stale/inconsistent with the central gate.
   - The accepted-quote idempotent path is especially weak: it calls the finalizer without repeating any partner eligibility test.

### Privileged finalizer
- `krim_internal_finalize_partner_assignment` is SECURITY DEFINER with empty search_path and EXECUTE restricted to service_role (not anon/authenticated).
- It uses the legacy `krim_partner_shipment_capacity_commitments` table as capacity proof and does not independently enforce canonical confirmed `krim_capacity_reservations` + `krim_capacity_leg_bindings` identity.
- The caller wrappers therefore matter: a SECURITY DEFINER wrapper can reach this service-role-only function within the database.

## 2. Dispatch RPC exposure and direct caller evidence
- `krim_authorize_leg_dispatch`: SECURITY DEFINER, empty search_path; EXECUTE authenticated/service_role, not anon. This is the canonical exact-leg authorization RPC and performs currentness checks for reused authorization plus exact assignment/leg, confirmed binding/reservation, road driver/vehicle readiness and prior-leg custody.
- `krim_dispatch_shipment`: SECURITY DEFINER; EXECUTE authenticated/service_role, not anon. It accepts shipment ID rather than exact leg ID, chooses the first assigned leg, and creates/updates a legacy `shipment_dispatches` row. It checks compliance/capability and legacy capacity commitment but does not require a canonical dispatch authorization or canonical physical reservation. This is a legacy bypass path.
- `krim_internal_dispatch_assigned_shipment`: SECURITY DEFINER, service_role-only; earlier function audit established it uses legacy capacity commitments and lacks canonical exact-leg authorization revalidation.
- The production PostgreSQL function-body scan found no additional function whose body directly references the finalizer, legacy dispatch RPC, or canonical authorization RPC beyond the two finalizer callers above. This is bounded catalog evidence, not proof no dynamic SQL or external caller exists.

## 3. Trigger and scheduler caller-chain results
- No non-internal database trigger function body was found directly invoking the privileged finalizer or the inspected dispatch RPCs.
- The only active cron job matching assignment/dispatch was `krim-partner-assignment-expiry`, every five minutes, calling `private.krim_internal_expire_partner_assignment_offers(100)`.
- No cron command directly invokes the privileged finalizer or dispatch RPCs.
- This does not rule out external schedulers or application-level callers.

## 4. Deployed Edge Function inventory
The production project has active Edge Functions including:
- `global-admin-control`
- `krim-global-growth-operations`
- `public-shipment-tracking`
- `krim-driver-tracking-session`
- `krim-driver-gps-update`
- payment, notification, public inquiry and AI functions.

Source inspection of the four most relevant functions found:
- `global-admin-control`: no references to the finalizer or dispatch RPCs.
- `krim-global-growth-operations`: calls growth-signal processing RPC only; no direct dispatch/finalizer call.
- `public-shipment-tracking`: reads assignment identity/status for tracking; no dispatch/finalizer call found.
- `krim-driver-tracking-session`: reads assignment identity to establish a tracking session; no dispatch/finalizer call found.

This is not a full audit of every Edge Function's transitive dependencies, every frontend caller, or external service. No indexed GitHub source matches were returned for the exact RPC names, so application source tracing remains incomplete.

## 5. P0 findings
1. **Global quote acceptance bypasses central compliance currentness.** Replace legacy status-list checks with the canonical current eligibility predicate and exact partner capability/leg coverage. Apply the same gate to the accepted-quote idempotent branch.
2. **Partner acceptance retry bypasses fresh eligibility.** Revalidate current organization, compliance, capability, exact leg and capacity before calling the finalizer, including idempotent retry.
3. **Privileged finalizer trusts synthetic/legacy capacity.** It must require a current exact assignment–leg–binding–reservation chain, with exact partner and organization identity.
4. **Legacy dispatch RPC remains callable by authenticated users.** It should be retired or converted into a thin wrapper that requires a fresh canonical dispatch authorization and records a leg-specific dispatch event. No transition to dispatched may occur from a shipment-wide first-leg lookup.
5. **Application/external caller inventory is incomplete.** GitHub code search was not indexed for these symbols; inspect local repository source and deployed frontend bundles, workflow definitions, logs and external integrations before changing grants or retiring endpoints.

## 6. Required negative tests
- Partner compliance expires after acceptance; retry must fail and not finalize.
- Organization becomes restricted/suspended; customer quote acceptance must fail.
- Latest compliance review is rejected, on-hold or expired while old organization status fields still say compliant; all paths must fail.
- Accepted quote retry must not call finalizer for an ineligible partner.
- Capacity commitment exists but canonical reservation/binding is absent or belongs to another partner, shipment or leg; finalizer must fail.
- Multi-leg assignment has null/wrong leg; acceptance must fail without selecting/creating an arbitrary first leg.
- Legacy dispatch call without canonical authorization must fail.
- Authorization revoked/stale between readiness and dispatch must fail.
- Cross-tenant attempts, duplicate idempotency keys and concurrent retries must fail safely.
- Verify audit events and customer/partner notifications are idempotent and traceable.

## 7. Recommended remediation sequence
1. Freeze production partner activation and dispatch.
2. Finish migration history/source reconciliation; do not apply reconstructed SQL blindly.
3. Define one canonical partner eligibility function and use it in quote acceptance, assignment acceptance/retry, finalization, capacity publication/reservation, dispatch and recovery.
4. Make finalizer revalidate exact leg and physical capacity chain independently.
5. Remove first-leg fallback and stop creating shipment legs during acceptance.
6. Retire legacy dispatch RPC only after full caller discovery; otherwise make it enforce canonical authorization.
7. Implement negative tests on a disposable PostgreSQL environment, then staging.
8. Run controlled pilot only after legal, partner verification and operational gates are approved.

## Evidence limitations
Static catalog and source inspection only. No RPC calls were executed, no role impersonation was performed, no frontend code search result was available, and no full Edge Function transitive-call graph or external scheduler inventory was obtained. Findings are deployed-definition risks; they do not establish that an unauthorized dispatch or shipment occurred.
