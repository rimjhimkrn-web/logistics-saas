# KRIM database migration-ledger reconciliation — 2026-11-29

## Result

Read-only migration ledger snapshots returned:

- Production: 561 migration ledger rows.
- Staging: 163 migration ledger rows.
- Shared migration version identifiers: 0.
- Production-only identifiers: 561.
- Staging-only identifiers: 163.

This is not a normal incremental drift report. The ledgers appear to have been initialized from different migration histories or independently checkpointed. The counts alone do not identify which repository SQL files were applied, nor prove that one environment is a strict superset of the other.

## Concrete runtime difference found

The production definition of public.krim_internal_finalize_partner_assignment(bigint) does not lock or validate the modern physical capacity binding and reservation before finalization.

The staging definition does require:
- a non-null assignment capacity_binding_id;
- a confirmed binding for the exact shipment and shipment leg;
- a linked confirmed reservation for the exact shipment, leg, partner and capacity availability;
- a shipment leg linked to the same shipment and partner.

The draft PR #249 migration has now been amended to preserve these physical reservation gates while adding quote/opportunity, commitment and exact-leg capability checks.

## Safety decision

Do not replay either environment's migration ledger wholesale into the other. Do not run db push or apply the draft migration to production/staging until ledger provenance is understood.

## Required reconciliation work

1. Export both complete migration ledgers and map each version/name to repository SQL file and commit SHA where available.
2. Inspect repository migration directory and identify missing, renamed, duplicated, squashed or environment-specific migrations.
3. Compare definitions and ACLs for all affected functions, triggers, constraints, indexes and RLS policies—not only the finalizer.
4. Determine the intended canonical baseline and prepare an explicit forward-only reconciliation plan.
5. Test the finalizer migration in an isolated database built from the exact intended baseline.
6. Run positive and negative behavioural tests for single-leg, multi-leg, expired/released capacity, quote mismatch, capability mismatch, concurrency and idempotent retry.
7. Only then apply a reviewed migration to staging, run browser and RPC E2E, and schedule production promotion.

## No changes made

This audit used read-only catalog and migration-ledger queries. No production or staging DDL/DML was executed.
