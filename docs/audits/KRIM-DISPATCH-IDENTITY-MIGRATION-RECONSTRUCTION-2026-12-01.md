# KRIM Dispatch Identity Migration Reconstruction

**Date:** 2026-12-01  
**Status:** Review proposal only — not executable migration SQL  
**Scope:** Production/staging dispatch identity parity and canonical dispatch enforcement

## Executive decision

Production dispatch remains **NO-GO**. This document records the staging PostgreSQL catalog definitions recovered through read-only inspection and the implementation sequence required before any migration is prepared.

No production or staging database changes are authorised or performed by this document.

## Evidence boundaries

The staging migration ledger contains logical migration records for:

- `phase00_enforce_pod_partner_assignment_identity`
- `phase00_enforce_dispatch_capacity_identity`
- `phase00_support_single_leg_dispatch_authorization`
- `phase00_require_dispatch_authorization_for_all_driver_trip_events`
- `phase00_freeze_partner_assignment_identity`
- `phase00_recheck_live_driver_readiness_for_dispatch_authorization`
- `phase00_revalidate_dispatch_before_exception_recovery`
- `phase00_keep_dispatch_currentness_through_driver_trip_states`

The exact historical SQL files were not recovered from the expected GitHub paths. Therefore, ledger names are not treated as source-code evidence. The definitions below were read from the live staging PostgreSQL catalog; they are not a substitute for original migration files or a complete migration history.

## Recovered staging unique indexes

The following unique indexes exist in staging:

```sql
CREATE UNIQUE INDEX uq_krim_capacity_binding_dispatch_identity
ON public.krim_capacity_leg_bindings
USING btree (id, reservation_id, shipment_id, shipment_leg_id);

CREATE UNIQUE INDEX uq_krim_capacity_reservation_dispatch_identity
ON public.krim_capacity_reservations
USING btree (id, shipment_id, shipment_leg_id, organization_id);

CREATE UNIQUE INDEX uq_krim_partner_assignment_dispatch_identity
ON public.krim_shipment_partner_assignments
USING btree (id, shipment_id, shipment_leg_id, partner_organization_id, capacity_binding_id);

CREATE UNIQUE INDEX uq_krim_partner_assignment_driver_link
ON public.krim_shipment_partner_assignments
USING btree (id, shipment_id, shipment_leg_id, partner_organization_id);
```

Other supporting unique keys also exist and must be retained, including:

- `krim_shipment_legs(id, shipment_id)`
- `krim_capacity_leg_bindings(id, shipment_id, shipment_leg_id)`
- `krim_capacity_reservations(id, shipment_id, shipment_leg_id)`
- `krim_shipment_partner_assignments(id, capacity_binding_id, shipment_id, shipment_leg_id)`

Do not remove or replace existing unique indexes without a separate dependency and query-plan review.

## Recovered staging foreign keys

The following validated relationships were read from `pg_constraint` in staging:

```sql
ALTER TABLE public.krim_capacity_leg_bindings
ADD CONSTRAINT fk_krim_capacity_binding_leg_shipment
FOREIGN KEY (shipment_leg_id, shipment_id)
REFERENCES public.krim_shipment_legs(id, shipment_id);

ALTER TABLE public.krim_capacity_leg_bindings
ADD CONSTRAINT fk_krim_capacity_binding_reservation_identity
FOREIGN KEY (reservation_id, shipment_id, shipment_leg_id)
REFERENCES public.krim_capacity_reservations(id, shipment_id, shipment_leg_id);

ALTER TABLE public.krim_capacity_reservations
ADD CONSTRAINT fk_krim_capacity_reservation_leg_shipment
FOREIGN KEY (shipment_leg_id, shipment_id)
REFERENCES public.krim_shipment_legs(id, shipment_id);

ALTER TABLE public.krim_capacity_reservations
ADD CONSTRAINT fk_krim_reservation_capacity_org
FOREIGN KEY (capacity_availability_id, organization_id)
REFERENCES public.krim_partner_capacity_availability(id, organization_id);

ALTER TABLE public.krim_shipment_partner_assignments
ADD CONSTRAINT fk_krim_assignment_capacity_identity
FOREIGN KEY (capacity_binding_id, shipment_id, shipment_leg_id)
REFERENCES public.krim_capacity_leg_bindings(id, shipment_id, shipment_leg_id);

ALTER TABLE public.krim_shipment_partner_assignments
ADD CONSTRAINT fk_krim_assignment_leg_shipment
FOREIGN KEY (shipment_leg_id, shipment_id)
REFERENCES public.krim_shipment_legs(id, shipment_id);

ALTER TABLE public.krim_pod_records
ADD CONSTRAINT fk_krim_pod_exact_partner_assignment
FOREIGN KEY (assignment_id, shipment_id, shipment_leg_id, partner_organization_id)
REFERENCES public.krim_shipment_partner_assignments(id, shipment_id, shipment_leg_id, partner_organization_id);

ALTER TABLE public.krim_shipment_leg_dispatch_authorizations
ADD CONSTRAINT fk_krim_dispatch_exact_capacity_binding
FOREIGN KEY (capacity_binding_id, reservation_id, shipment_id, shipment_leg_id)
REFERENCES public.krim_capacity_leg_bindings(id, reservation_id, shipment_id, shipment_leg_id);

ALTER TABLE public.krim_shipment_leg_dispatch_authorizations
ADD CONSTRAINT fk_krim_dispatch_exact_partner_assignment
FOREIGN KEY (partner_assignment_id, shipment_id, shipment_leg_id, partner_organization_id, capacity_binding_id)
REFERENCES public.krim_shipment_partner_assignments(id, shipment_id, shipment_leg_id, partner_organization_id, capacity_binding_id);

ALTER TABLE public.krim_shipment_leg_dispatch_authorizations
ADD CONSTRAINT fk_krim_dispatch_exact_reservation
FOREIGN KEY (reservation_id, shipment_id, shipment_leg_id, partner_organization_id)
REFERENCES public.krim_capacity_reservations(id, shipment_id, shipment_leg_id, organization_id);
```

**Important:** This is a catalog reconstruction, not a ready-to-run migration. Some constraints already exist in staging; replaying these statements there would fail. The production preflight must check every referenced unique key, column type, nullability, existing constraint name, duplicate/conflicting rows, and deletion semantics before generating idempotent migration SQL.

## Production/staging findings

Read-only comparison found:

- The four named composite unique indexes above exist in staging and were absent in production at the time of inspection.
- The nine composite foreign-key relationships above exist and are validated in staging.
- Production dispatch/capacity tables inspected for this work had no capacity bindings, reservations, partner assignments or dispatch authorizations. This means no rows were available for those specific relationship checks; it does not establish correctness for future records.
- Production and staging dispatch finalizer/readiness function definitions were identical in the comparison performed earlier. Staging therefore does not yet provide a fully corrected finalizer implementation.
- The production legacy dispatch pathways remain a separate concern and must not be considered fixed by adding composite constraints.

## Required migration sequence

1. Re-query live production and staging catalogs immediately before implementation.
2. Confirm every unique referenced key and exact column order/type.
3. Run data-quality checks for nulls, orphans and mismatched shipment/leg/partner/reservation identity.
4. Add supporting unique indexes using an operationally safe strategy. If using `CREATE INDEX CONCURRENTLY`, run it outside a transaction block and handle invalid-index cleanup explicitly.
5. Add foreign keys in dependency order. Consider `NOT VALID` followed by explicit `VALIDATE CONSTRAINT` only after data checks and operational impact review.
6. Preserve existing single-column foreign keys, triggers, grants, RLS and deletion behaviour unless independently justified.
7. Update canonical readiness and both privileged dispatch finalizers so all shipment legs require current exact-leg authorization and matching confirmed capacity/reservation.
8. Revalidate authorization immediately before dispatch; preserve idempotency and append-only execution history.
9. Keep legacy dispatch APIs blocked or safely adapted; do not permit them to bypass canonical authorization.
10. Run positive and negative tests in a disposable database before staging.

## Required test gates

- Missing authorization rejects dispatch.
- Revoked, expired or replayed authorization rejects dispatch.
- Reservation from another shipment, leg or partner rejects dispatch.
- Capacity binding mismatch rejects dispatch.
- Single-leg and multi-leg shipments both require the same exact-leg authorization contract.
- Road dispatch requires current driver membership, identity, licence, vehicle and required documents.
- Subsequent legs require valid custody handover.
- Duplicate requests are idempotent.
- One leg dispatching does not mark unrelated legs dispatched.
- No legacy dispatch path can mark a shipment delivered without verified canonical POD.
- POD submission and review remain tied to the exact assignment, shipment, leg and partner.

## Rollback and deployment safeguards

- No production deployment before isolated replay and full regression results are reviewed.
- Do not drop existing constraints or indexes as part of the initial parity migration.
- Prefer additive changes with an explicit rollback script for newly introduced objects.
- Do not roll back by deleting operational records.
- If function changes are required, keep prior function definitions and a tested rollback migration.
- Schedule index creation and constraint validation with lock duration and traffic impact understood.
- Verify RLS, grants, function ACLs, trigger attachments and Edge Function callers after deployment.
- Keep customer freight collection, partner settlement and payment activation disabled; this dispatch audit does not approve financial activation.

## Acceptance status

| Gate | Status |
|---|---|
| Staging catalog definitions captured | Complete |
| Staging migration ledger names identified | Complete |
| Exact historical SQL files recovered | Pending |
| Production index/constraint parity migration authored | Pending |
| Disposable database replay | Pending |
| Negative and positive tests | Pending |
| Staging deployment | Not approved |
| Production deployment | NO-GO |

**No database, permission, deployment or application changes were made as part of this reconstruction.**


## Isolated contract test harness (added 2026-12-01)

A GitHub Actions workflow and disposable PostgreSQL 16 test script have been added:

- `.github/workflows/krim-dispatch-identity-contract-tests.yml`
- `tests/dispatch-identity/contract.sql`

The workflow starts a fresh PostgreSQL service container and runs a synthetic relational contract model. It verifies a valid shipment/leg/partner/capacity/reservation/assignment/dispatch-authorization/POD chain and asserts that selected cross-assignment, cross-partner and cross-shipment references are rejected by composite foreign keys.

**Scope limitation:** this is a model-level contract test. It does not replay the complete KRIM production or staging schema, execute the original historical migrations, test RLS or function authorization, or prove dispatch finalizer behaviour. A passing run is necessary but not sufficient for migration approval. The full schema replay and end-to-end negative tests remain mandatory.
