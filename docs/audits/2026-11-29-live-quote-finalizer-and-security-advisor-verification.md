# 2026-11-29 live security and quote-finalization verification

## Scope
Read-only inspection of production project `ebltviniygljwwseplph` and staging project `qrpcivhdxobiaofppbkl`. No SQL writes, grants, policy changes, Auth settings, shipment data, or deployments were performed.

## Quote acceptance: exact production defects reconfirmed
- `public.krim_accept_global_quote(bigint)` is SECURITY DEFINER with empty search_path.
- Both the accepted-quote retry and fresh acceptance paths select assignment by shipment + partner_quote and use `ORDER BY created_at DESC LIMIT 1 FOR UPDATE`. This is unnecessary/arbitrary because the partner_quote_id unique index is the intended cardinality guard; replace with an exact locked lookup and fail closed if cardinality/integrity is not as expected.
- The fresh path checks partner org state and verified active capability rows, but calls shipment-level `private.krim_partner_capability_covers_shipment`; it does not revalidate exact leg capability or active plan item correspondence at customer acceptance.
- It does not validate the logical capacity commitment before confirming the quote/shipment; the finalizer checks only partner match and status='committed', not kg unit, positive shipment weight, sufficient quantity, or expiry.
- It does not verify opportunity award partner/leg correspondence in this acceptance boundary.

## Finalizer: exact production defects reconfirmed
- `public.krim_internal_finalize_partner_assignment(bigint)` is SECURITY DEFINER with empty search_path.
- Its idempotent assigned/active return occurs before validating quote/partner/leg/commitment state.
- Commitment selection filters by assignment_id and status='committed'; the subsequent check compares only partner organization.
- Multi-leg readiness aggregation counts committed rows without checking kg unit, sufficient quantity against current shipment weight, or expiry.
- The finalizer updates the single-leg opportunity to awarded for the assignment partner without first proving the selected opportunity was awarded through the matching quote/leg path. This must be reconciled with the canonical opportunity-award lifecycle before altering.

## Exact live schema facts
- Production and staging both expose commitment columns: assignment_id, partner_organization_id, committed_quantity, capacity_unit, status, valid_until, plus audit metadata/timestamps.
- Both environments expose shipment leg columns including shipment_id, leg_plan_item_id, origin_location_id, destination_location_id, transport_mode_id, partner_organization_id and status.
- Production and staging have matching column shapes for these two inspected tables. This does not prove the functions, triggers, constraints, indexes or migration baselines are equivalent.

## Fresh Supabase Security Advisor snapshot (2026-11-29)
| Finding | Production | Staging |
|---|---:|---:|
| RLS enabled, no policies (INFO) | 29 | 31 |
| Authenticated can execute SECURITY DEFINER functions (WARN) | 151 | 55 |
| Leaked-password protection not enabled (WARN) | 1 | 1 |

The RLS finding includes private/internal tables and public operational tables. Do not mass-add policies: RPC-only/private tables may intentionally have no direct row access. Review schema exposure, grants, intended access path and each table before remediation.

The SECURITY DEFINER finding is not automatically a vulnerability: many public RPCs intentionally require authenticated execution and enforce tenant/role checks internally. Review each function's body, caller, ACL and exposure before revoking access. Do not blanket-revoke or change SECURITY DEFINER to INVOKER.

Leaked-password protection is an Auth configuration item and should be enabled after checking impact on sign-up/password reset; no Auth settings were changed in this inspection.

## Immediate release decision
Customer quote acceptance and finalization remain blocked pending a tested replacement and regression coverage. Booking remains separately blocked by the mode-aware canonical insert/corridor activation blockers. Do not enable freight payment collection, bypass compliance triggers, or activate markets to make a happy-path test pass.

## Required next implementation sequence
1. Build a schema-faithful isolated test fixture and rollback/concurrency suite.
2. Implement the quote acceptance + finalizer replacement preserving auth/org/permission checks, SECURITY DEFINER ownership/search_path, transaction atomicity and event idempotency.
3. Verify exact plan-item/leg/mode/endpoints, opportunity award and current partner compliance/capability.
4. Reconcile migration baseline/checkpoint history before generating/publishing a deployable migration.
5. Review the 180 production/staging security advisor function warnings individually by intended API exposure; separately classify no-policy tables as RPC-only/private vs direct-API-required.
6. Enable leaked-password protection through Auth settings only after testing signup/reset UX in staging.

## Verification boundary
This is a verified source/catalog/advisor inspection, not a browser end-to-end test. No fix is claimed as deployed. Production and staging remain unchanged.
