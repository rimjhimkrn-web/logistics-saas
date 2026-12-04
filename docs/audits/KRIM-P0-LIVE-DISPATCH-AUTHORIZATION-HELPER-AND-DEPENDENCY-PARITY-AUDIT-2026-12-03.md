# KRIM P0 — Live Dispatch Authorization Helper and Dependency Parity Audit
Date: 2026-12-03

## Scope and safety
Read-only inspection of the live KRIM Production project (`ebltviniygljwwseplph`) and Staging project (`qrpcivhdxobiaofppbkl`). Compared the actual PostgreSQL definitions and execution metadata for the canonical private dispatch-authorization helper and its three direct private dependencies. Invoked the helper in both environments with an impossible negative identity tuple; both returned `false`.

No rows, schema, grants, functions, migrations, project settings, or deployments were changed. The impossible-identity invocation is a negative-path smoke test only; it does not exercise a valid dispatch authorization.

## Direct helper parity

| Function | Production definition MD5 | Staging definition MD5 | Result |
|---|---|---|---|
| `private.krim_leg_dispatch_authorization_is_current(bigint,bigint,bigint,bigint)` | `c7db4ab595ecb0f1100a7b94a8892617` | `924e95457628c02929718e44ba370c9d` | Materially different |
| `private.krim_partner_compliance_is_current(bigint)` | `dcf88326872fbb71d4769e0600a57506` | `dcf88326872fbb71d4769e0600a57506` | Identical |
| `private.krim_dispatch_handover_is_current(bigint,bigint,bigint)` | `9671d943290b7c66dfd36d0f3fcfd9c4` | `9671d943290b7c66dfd36d0f3fcfd9c4` | Identical |
| `private.krim_partner_capability_covers_shipment_leg(bigint,bigint)` | `ba91279d18c133a011fb594a481f47a9` | `554c1ba8fba639cc26898f74093a11be` | Materially different |

Both versions of the dispatch helper and all three direct dependencies are SQL, STABLE, SECURITY DEFINER, and configured with an empty `search_path`.

## Actual dispatch helper behavior

### Production
The Production helper only recognizes an active multi-leg plan with more than one leg. It requires:
- Exact shipment/leg/partner-assignment/partner-organization identity.
- Exact active route-plan item identity and route/mode endpoints.
- Accepted or active partner assignment and active/verified/compliant registered-business organization.
- Confirmed exact-leg capacity binding and matching partner-owned reservation.
- Current partner compliance, route capability, completed warehouse dispatch handover, and accepted custody from the immediately preceding leg where applicable.

It has no single-leg/no-active-plan branch and does not itself validate the ROAD driver, driver licence, vehicle, vehicle-driver binding, or required vehicle documents. The Production trip-event RPC also calls this helper only when an active multi-leg plan exists. Therefore, this helper alone does not establish equivalent single-leg or ROAD driver eligibility in Production.

### Staging
The Staging helper supports both:
- An exact active multi-leg plan item, with total active-leg count consistency; and
- A constrained single-leg path with no active plan, exactly one non-cancelled leg, sequence 1, no plan-item link, and exact shipment origin/destination/transport mode.

For ROAD legs it additionally requires an accepted driver assignment bound to the exact partner assignment, shipment, leg and partner organization; active driver membership; verified driver profile; current licence; accepted front/back/identity evidence; verified active vehicle; active vehicle-driver binding; and current required vehicle documents.

Important residual limitation: the Staging helper's ROAD branch proves that a qualifying driver assignment exists for the partner assignment and leg, but it does not bind that qualifying driver to the exact driver-assignment UUID and authenticated user making the trip-event call. The paired exact-driver remediation proposal addresses this by adding a separate exact-driver check in the trip-event RPC. It remains proposal-only.

## Dependency parity findings

- Partner compliance helper: identical definitions in both environments. It requires an active registered-business organization, verified partner state, compliant partner status/lifecycle, and a latest approved compliance review with a future validity date.
- Dispatch handover helper: identical definitions. It requires a completed dispatch-handover warehouse task, picked allocation, no remaining reserved allocation, and valid owner-matched evidence in the warehouse evidence bucket with an allowed MIME type and bounded size.
- Partner capability helper: materially different. Both versions require active origin/destination locations and countries, active transport mode, positive shipment weight, and verified active capabilities for both endpoint countries with effective dates and weight limits. Staging additionally requires active partner service-area coverage at both origin and destination through `private.krim_partner_has_active_service_area_for_location`; Production does not. This is a separate route-coverage parity gap that should not be silently lost when reconciling the helper pair.

The compliance and handover helpers have the same SECURITY DEFINER and fixed-search-path posture in both environments. The capability helper also has that posture in both. Execute grants differ between environments; the direct dispatch helper is executable by postgres only in Production, versus postgres and service_role in Staging. Keep private-schema exposure and grants under explicit review; do not broaden privileges as a shortcut.

## Production data availability
Fresh read-only Production counts:
- `krim_shipment_partner_assignments`: 0
- `krim_capacity_leg_bindings`: 0
- `krim_capacity_reservations`: 0
- `krim_shipment_leg_dispatch_authorizations`: 0
- `krim_driver_assignments`: 0
- `krim_shipment_leg_custody_transfers`: 0
- `krim_warehouse_tasks`: 0
- `krim_partner_capabilities`: 1

The helper returned `false` for an impossible identity tuple in both live environments. With no Production assignments, capacity bindings/reservations, dispatch authorizations, custody transfers, or warehouse tasks, there is no legitimate populated Production path to use for a positive-path live test. Do not seed synthetic operational records in Production to force a test.

## Required next work
1. Keep Production dispatch blocked until the migration/source reconciliation determines the intended helper and dependency versions.
2. Build a disposable PostgreSQL fixture from the actual Staging helper and actual three dependency definitions, not a table-backed authorization stub. Include the capability helper's service-area dependency and warehouse evidence/storage-object checks.
3. Add positive and negative matrix tests for single-leg and multi-leg, wrong shipment/leg/partner, unconfirmed or mismatched capacity reservation, expired compliance, missing endpoint capability/service area, incomplete handover/evidence, missing custody, non-ROAD mode, and ROAD driver/vehicle evidence.
4. Separately test the exact-driver wrapper against the real helper pair, including a second verified driver on the same partner assignment attempting to substitute for the caller.
5. Test transaction races for revocation of capacity, partner assignment, compliance, service area, handover and custody while a trip event is being recorded.
6. Reconcile the Production-only missing service-area enforcement deliberately; do not simply copy Staging SQL without checking downstream callers and data constraints.

## Verification status
- Live helper impossible-identity smoke test: `false` in Production and Staging (expected).
- Production positive-path helper test: NOT RUN; no real dispatch records exist.
- Full actual-helper disposable fixture: NOT YET BUILT.
- Supabase JWT/RLS certification: NOT RUN.
- Production/Staging writes: NONE.
- PR #283 remains draft and unmerged.

## Current PR checks
At PR head `26156f8d199912409d55395fe8358624c9c657a5`, all seven returned pull-request workflow runs completed successfully:
- Driver HTML Supabase dependency audit — `47097835149`
- Driver trip-event contract harness — `47097835237`
- Trip-event SQL proposal structure — `47097835218`
- Driver staging Supabase isolation contract — `47097835150`
- Exact-driver disposable PostgreSQL fixture — `47097835299`
- Driver assignment identity PostgreSQL fixture — `47097835189`
- Static link audit — `47097835168`

These checks do not cover the full live-helper dependency graph described above.
