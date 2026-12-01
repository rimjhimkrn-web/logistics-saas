# KRIM P0 Literal RPC Call-Site and Live Catalog Crosswalk — 2026-12-01

## Source inventory execution

- Workflow: KRIM RPC and Endpoint Source Dependency Scan
- Run ID: 46583255568 (run #12)
- Commit: 02e42f901aa799fbd2f7ad549746686434d5f03f
- Result: success; scan and literal-name inventory steps completed.
- Artifact: 15456465206
- Artifact digest: sha256:c648ba450dbff22df937663ab148e80b494141e52ce74cc41bf1666fbb90954c
- Source files scanned by call-site inventory: 1,133
- Literal RPC call sites: 270
- Unique literal RPC names: 126
- Unique literal Edge Function names: 8
- Dynamic/nonliteral call sites: 18

The 18 dynamic/nonliteral sites are explicit unresolved items; they must be mapped manually or by safe instrumentation before the call-site inventory is complete.

## Live production catalog cross-check

A read-only production catalog query matched the private/public versions of 13 RPC names found in the source inventory:

- krim_admin_update_driver_licence_expiry
- krim_claim_review
- krim_customs_broker_assign
- krim_customs_broker_close
- krim_customs_broker_license_review
- krim_customs_broker_license_submit
- krim_customs_broker_respond
- krim_customs_document_review
- krim_customs_document_submit
- krim_refund_request_review
- krim_refund_request_submit
- krim_has_organization_access
- krim_has_permission

For these 13 names:
- A private SECURITY DEFINER implementation exists.
- The paired public wrapper is SECURITY INVOKER (not SECURITY DEFINER).
- Both private and public versions have authenticated EXECUTE in the catalog.
- None of these paired functions is executable by anon.
- Public wrappers use fixed search_path settings and delegate to the private implementation.

This is a deliberate public-wrapper/private-implementation pattern. Client-side .rpc('function_name') calls normally resolve against the configured public schema; this scan did not identify literal client .schema('private') calls.

### Remaining schema-exposure uncertainty

- Authenticated has USAGE on schema private.
- The SQL session returned NULL for current_setting('pgrst.db_schemas', true); this does not reveal the active PostgREST exposed-schema configuration.
- Therefore, private-schema API exposure remains unverified. Schema USAGE and function EXECUTE alone do not prove PostgREST exposure.
- Keep private-schema exposure verification and selective revocation open. Do not revoke broad function grants without tracing database-side dependencies.

## Relevant source inventory findings

The 126 RPC names include customer, partner, driver, admin, customs, finance, operations, and warehouse operations. Most public SECURITY DEFINER RPCs are authenticated-executable, so their function-body authorization checks remain essential. Catalog grants do not prove those checks are correct.

Highest-priority call-site families for the next focused review:
1. Driver lifecycle: krim_driver_accept_assignment, krim_driver_record_trip_event, krim_list_dispatchable_drivers.
2. Partner assignment/capacity: krim_accept_global_quote, krim_respond_to_partner_assignment, krim_partner_reserve_shipment_leg_capacity.
3. Dispatch readiness and operations snapshots: krim_operations_dispatch_readiness, krim_operations_list_shipment_snapshots.
4. POD review: krim_admin_list_delivery_pods, krim_admin_review_delivery_pod.
5. Finance/refunds: krim_finance_list_payment_webhook_events, krim_refund_request_submit, krim_refund_request_review.
6. Warehouse: task, inventory, transfer and evidence RPC families.

## CI status on commit

- Free synthetic authorization harness run 46583255561: success.
- Dispatch identity contract run 46583255522: success.
- Static link audit run 46583255504: success.
- Production smoke checks run 46583255499: success.
- RPC/endpoint source scan and call-site inventory run 46583255568: success.

These are repository CI results. The synthetic authorization suite is not a replay of KRIM's production schema, and the production smoke check is not a live shipment or payment transaction.

## Decision

**Literal source inventory: PASS.**
**Live function-name/grant cross-check: PARTIAL.**
**Private schema API exposure: UNVERIFIED.**
**Full RPC body authorization testing: OPEN.**
**Production release, dispatch, payment collection and partner settlement: NO-GO.**

No production or existing staging data, schema, grants, or deployment was changed.