# KRIM P0 — Additional Shipment Lifecycle RPC Audit — 2026-12-01

## Decision

**Production dispatch and lifecycle activation remain NO-GO.** This is a read-only production inspection and repository caller-search addendum. No database, permission, application, deployment, or shipment record was changed.

## Newly confirmed privileged lifecycle functions

The production catalog contains these SECURITY DEFINER functions, each with configured empty search_path and effective EXECUTE limited to service_role (plus postgres):

| Function | Effective authenticated EXECUTE | Effective service_role EXECUTE | Key behaviour |
|---|---:|---:|---|
| krim_internal_start_shipment_transit(bigint) | No | Yes | Requires shipment status dispatched and active/accepted partner assignment, then selects the first shipment leg by sequence and sets shipment and that leg in_transit. |
| krim_internal_arrive_shipment(bigint) | No | Yes | Requires shipment in_transit and active/accepted assignment, then selects the first shipment leg by sequence and sets it arrived. |
| krim_internal_authorize_delivery(bigint,uuid) | No | Yes | Requires a verified POD, exact POD/assignment/shipment/leg/partner identity match, and in-transit lifecycle; then completes the leg and only closes the shipment when final-leg conditions are satisfied. |

The delivery authorizer is materially stronger: it requires a verified POD and exact assignment identity before changing delivery state. Its callers and the trustworthiness of the supplied verifier identity still need review, but the function itself is not a POD-free delivery shortcut in the inspected body.

## Newly confirmed driver single-leg gap

The live definition of public.krim_driver_record_trip_event(uuid,text,text) confirms that:
- it authenticates the assigned driver and binds the driver assignment to the exact partner assignment, shipment, organization and leg;
- it checks current exact-leg dispatch authorization only when the shipment has an active multi-leg plan;
- for a single-leg shipment, pickup and in_transit can proceed based on shipment-wide status dispatched/in_transit and leg status assigned/in_transit, without requiring an authorization record;
- the function explicitly rejects a delivered event, leaving delivery completion to the POD verification flow.

This is a direct authenticated API surface and a confirmed single-leg authorization enforcement gap. It is not evidence that the gap has been exploited.

## First-leg selection risk in service-role lifecycle RPCs

Both krim_internal_start_shipment_transit and krim_internal_arrive_shipment select the first leg using ORDER BY leg_sequence NULLS LAST, id LIMIT 1 rather than selecting the exact leg associated with the supplied partner assignment. This is not safe for a general multi-leg lifecycle:
- the supplied assignment is not proven to correspond to the selected first leg;
- the function updates shipment-wide state and the selected first leg;
- the arrival function can mark the first leg arrived even when the supplied active assignment refers to a different leg.

These functions are service_role-only, so the exploitability depends on backend callers and any service-role invocation path. Their logic should be retired or rewritten to accept an explicit exact-leg identity and enforce assignment/leg equality.

## Caller discovery and log evidence

- GitHub default-branch code search for the four names krim_internal_arrive_shipment, krim_internal_start_shipment_transit, krim_internal_authorize_delivery, and krim_driver_record_trip_event returned no indexed results.
- The connected production Supabase Edge Function inventory contains no dedicated dispatch Edge Function. The two inspected admin/growth Edge Functions do not call the legacy dispatch finalizers.
- Production Supabase logs were searched for the named dispatch RPCs and REST paths for shipment_dispatches and shipment_requests over the 24-hour UTC window 2026-11-30 04:40 to 2026-12-01 04:40. No matching calls were returned.
- This is a bounded log-window observation only. It does not prove the functions have never been called, nor does it rule out calls through external systems, unindexed source, older logs, or direct database connections.

## Required remediation

1. Make exact-leg authorization mandatory in krim_driver_record_trip_event for single-leg and multi-leg pickup/transit; validate the current authorization against exact assignment, leg, partner, capacity binding and reservation.
2. Retire or rewrite krim_internal_start_shipment_transit and krim_internal_arrive_shipment to accept explicit shipment_leg_id and partner_assignment_id, verify all identities match, and update only that leg. Do not select the first leg implicitly.
3. Ensure shipment-wide status is derived from leg plan progress; one leg's start or arrival must not mark all legs or the whole shipment as started/arrived.
4. Keep delivery completion behind the verified POD and independent AAL2 admin review path. Audit all service-role callers to krim_internal_authorize_delivery and verify that verifier_user_id is bound to the authenticated/approved reviewer, not accepted from an untrusted request.
5. Enumerate every service-role caller across source, Edge Functions, jobs, workflow workers, database functions and external services before revoking or replacing any RPC.
6. Add actual-schema disposable PostgreSQL tests for direct RPC execution ACLs, cross-assignment leg mismatch, multi-leg first-leg substitution, single-leg missing/revoked authorization, POD-free delivery attempts, and valid verified-POD completion.
7. Repeat production/staging data preflight and migration reconciliation before applying DDL.

## Test and evidence limits

- No runtime function was invoked against production.
- No live data was changed.
- No tests were run against the full KRIM schema.
- No matching request logs were found in the inspected 24-hour window; this is not proof of historical inactivity.
- The synthetic identity contract tests in this PR do not cover these privileged lifecycle functions or the real trigger/RLS behaviour.

## Release gate

Do not enable driver pickup/transit, dispatch, delivery completion, payment collection, or partner settlement until all dispatch-capable callers converge on exact-leg authorization, multi-leg state transitions are leg-specific, POD verification is mandatory, and the actual schema passes disposable-database negative tests.
