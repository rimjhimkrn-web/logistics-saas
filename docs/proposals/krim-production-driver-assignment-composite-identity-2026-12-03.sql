-- PROPOSAL ONLY — do not run against KRIM Production or Staging.
-- Purpose: add exact partner-assignment identity support for the driver-assignment composite FK.
-- Source environment observed: Production, 2026-12-03.
-- Staging already contains the equivalent unique key, CHECK and composite FK.
--
-- This is deliberately split into phases. CREATE INDEX CONCURRENTLY must not run
-- inside a transaction block. Execute only after an approved change window,
-- fresh preflight, backup/restore readiness, and independent review.

-- PHASE 0 — READ-ONLY PREFLIGHT (run first; expect every count to be zero)
SELECT
  count(*) FILTER (
    WHERE d.partner_assignment_id IS NOT NULL
      AND (d.shipment_id IS NULL OR d.shipment_leg_id IS NULL)
  ) AS incomplete_linked_driver_rows,
  count(*) FILTER (
    WHERE d.partner_assignment_id IS NOT NULL
      AND p.id IS NULL
  ) AS missing_partner_assignment_rows,
  count(*) FILTER (
    WHERE d.partner_assignment_id IS NOT NULL
      AND p.id IS NOT NULL
      AND (p.shipment_id IS DISTINCT FROM d.shipment_id
        OR p.shipment_leg_id IS DISTINCT FROM d.shipment_leg_id
        OR p.partner_organization_id IS DISTINCT FROM d.organization_id)
  ) AS mismatched_partner_identity_rows
FROM public.krim_driver_assignments d
LEFT JOIN public.krim_shipment_partner_assignments p
  ON p.id = d.partner_assignment_id;

SELECT count(*) AS duplicate_parent_identity_tuples
FROM (
  SELECT id, shipment_id, shipment_leg_id, partner_organization_id
  FROM public.krim_shipment_partner_assignments
  GROUP BY id, shipment_id, shipment_leg_id, partner_organization_id
  HAVING count(*) > 1
) duplicates;

-- Confirm this unique index does not already exist before creation. If it exists but is invalid,
-- stop and reconcile/drop it in a separately approved step; do not rely on IF NOT EXISTS.
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename = 'krim_shipment_partner_assignments'
  AND indexname = 'uq_krim_partner_assignment_driver_link';

-- PHASE 1 — SUPPORTING UNIQUE INDEX (outside any transaction block)
-- The parent id is already a primary key, but PostgreSQL requires a unique
-- constraint/index matching the complete referenced tuple for this FK.
CREATE UNIQUE INDEX CONCURRENTLY
  uq_krim_partner_assignment_driver_link
ON public.krim_shipment_partner_assignments
  (id, shipment_id, shipment_leg_id, partner_organization_id);

-- Verify index validity before continuing.
SELECT i.indisvalid, i.indisready, pg_get_indexdef(i.indexrelid) AS index_definition
FROM pg_index i
JOIN pg_class c ON c.oid = i.indexrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relname = 'uq_krim_partner_assignment_driver_link';

-- PHASE 2 — ADD CONSTRAINTS WITHOUT SCANNING OLD ROWS (short DDL transaction)
BEGIN;

ALTER TABLE public.krim_driver_assignments
  ADD CONSTRAINT chk_krim_driver_assignment_partner_link_complete
  CHECK (
    partner_assignment_id IS NULL
    OR (shipment_id IS NOT NULL AND shipment_leg_id IS NOT NULL)
  ) NOT VALID;

ALTER TABLE public.krim_driver_assignments
  ADD CONSTRAINT fk_krim_driver_assignment_exact_partner_leg
  FOREIGN KEY (
    partner_assignment_id, shipment_id, shipment_leg_id, organization_id
  )
  REFERENCES public.krim_shipment_partner_assignments (
    id, shipment_id, shipment_leg_id, partner_organization_id
  )
  NOT VALID;

COMMIT;

-- PHASE 3 — VALIDATE (separate statements; monitor lock/latency)
ALTER TABLE public.krim_driver_assignments
  VALIDATE CONSTRAINT chk_krim_driver_assignment_partner_link_complete;

ALTER TABLE public.krim_driver_assignments
  VALIDATE CONSTRAINT fk_krim_driver_assignment_exact_partner_leg;

-- PHASE 4 — VERIFY
SELECT conname, convalidated, pg_get_constraintdef(oid) AS definition
FROM pg_constraint
WHERE conrelid = 'public.krim_driver_assignments'::regclass
  AND conname IN (
    'chk_krim_driver_assignment_partner_link_complete',
    'fk_krim_driver_assignment_exact_partner_leg'
  )
ORDER BY conname;

-- ROLLBACK PLAN (only after confirming no dependent application changes):
-- ALTER TABLE public.krim_driver_assignments
--   DROP CONSTRAINT IF EXISTS fk_krim_driver_assignment_exact_partner_leg;
-- ALTER TABLE public.krim_driver_assignments
--   DROP CONSTRAINT IF EXISTS chk_krim_driver_assignment_partner_link_complete;
-- DROP INDEX CONCURRENTLY IF EXISTS
--   public.uq_krim_partner_assignment_driver_link;
--
-- Never drop the pre-existing single-column FK or shipment/leg FK.
-- Never use CASCADE. Re-run preflight immediately before any approved execution.
