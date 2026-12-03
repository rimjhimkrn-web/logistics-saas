# KRIM P0 — Production driver-assignment composite identity proposal

Date: 2026-12-03  
Status: **PROPOSAL ONLY — NOT A MIGRATION; NOT EXECUTED**

## Objective

Bring the Production driver-assignment identity constraints into parity with the reviewed Staging contract, without changing data or unrelated relationships.

## Live evidence

Read-only Production inspection on 2026-12-03 found:
- `krim_driver_assignments`: 0 rows.
- Driver assignments with `partner_assignment_id`: 0.
- Incomplete linked identity rows: 0.
- Missing partner assignment rows: 0.
- Composite shipment/leg/partner mismatches: 0.
- `krim_driver_trip_events`: 0 rows.

Production currently has a single-column FK from `partner_assignment_id` to partner assignment `id`, plus a separate shipment/leg FK. It does not enforce the four-column relationship as one identity tuple.

Staging has:
- `chk_krim_driver_assignment_partner_link_complete`.
- `fk_krim_driver_assignment_exact_partner_leg`.
- Supporting unique index `uq_krim_partner_assignment_driver_link` on partner assignment `(id, shipment_id, shipment_leg_id, partner_organization_id)`.

The Production `organization_id` is NOT NULL. The other three driver-assignment identity columns are nullable, so the CHECK is necessary to prevent a partially populated linked tuple from bypassing composite-FK MATCH SIMPLE semantics.

## Proposal

SQL companion: `docs/proposals/krim-production-driver-assignment-composite-identity-2026-12-03.sql`.

The proposal is split into:
1. Read-only duplicate/orphan/mismatch preflight.
2. Supporting unique index with `CREATE UNIQUE INDEX CONCURRENTLY` outside a transaction.
3. Add CHECK and composite FK as `NOT VALID` in a short transaction.
4. Validate each constraint separately.
5. Verify exact definitions and validation flags.

The proposal preserves the existing single-column partner-assignment FK and shipment/leg FK. It does not use CASCADE, rewrite rows, change RLS/grants, or modify any function.

## Important execution requirements

- Re-run preflight immediately before execution; the zero-row snapshot can change.
- Confirm the supporting index does not already exist and is valid.
- Ensure the migration runner is not wrapping the concurrent index phase in a transaction.
- Schedule a maintenance/change window and monitor locks/latency.
- Validate constraints before any driver dispatch release.
- Obtain independent review and explicit owner approval before applying to Production.
- The SQL file is not placed in `supabase/migrations/` because migration source lineage remains unreconciled and this proposal is not yet approved.

## Test coverage

The disposable PostgreSQL 17 fixture `tests/driver-trip-event/assignment-identity-composite-fk.sql` passed. It verifies exact identity acceptance, optional unlinked assignment preservation, and rejection of cross-shipment, cross-leg, cross-partner and incomplete linked identities.

This fixture is a synthetic schema contract, not a complete KRIM schema clone. It does not test live RLS, JWT, RPCs, concurrent writes, or the actual Production migration execution path.

## Rollback

The SQL companion includes a scoped rollback plan that drops only the two newly proposed constraints and the supporting unique index. Existing single-column and shipment/leg FKs remain intact. Rollback must not be run automatically; first verify no dependent changes or records require the constraints.

## Release decision

**NO-GO for driver pickup/transit and operational release.** This schema proposal addresses one integrity gap only. The helper/RPC currentness remediation, exact source/migration reconciliation, full schema replay, JWT authorization tests, and actual browser confirmation of Staging project selection remain outstanding.

No live Production or Staging database changes were made.
