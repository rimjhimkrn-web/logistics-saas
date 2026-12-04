# KRIM P0 — Staging Country/Market Effective Privilege and Dependency Addendum

**Date:** 2026-12-01  
**Environment:** KRIM Logistics Staging  
**Method:** Read-only PostgreSQL catalog and effective-privilege inspection.

## Effective privileges

Effective table-privilege checks were run for anon, authenticated, and service_role across all eight country/market governance tables.

- anon: no SELECT, INSERT, UPDATE, or DELETE on any of the eight tables.
- authenticated: no SELECT, INSERT, UPDATE, or DELETE on any of the eight tables.
- service_role: SELECT and INSERT are effective on all eight tables; broader service_role privileges were present in the explicit grants inventory.

Important correction: the existence of an authenticated SELECT RLS policy on krim_countries and krim_markets does not make those tables readable when the role has no effective SELECT privilege. RLS policy and table privilege are separate gates. The live staging effective privilege test returned authenticated SELECT=false for both catalogue tables.

This matches the previously observed staging grant lockdown, but means staging client pages cannot directly read these catalogue tables under the authenticated role unless they use an authorized RPC or a separately reviewed grant. Do not grant access broadly as part of the seed reconstruction.

## Dependency inventory

- 23 foreign-key constraints reference public.krim_countries.
- 12 foreign-key constraints reference public.krim_markets.
- krim_countries.id uses public.krim_countries_id_seq.
- krim_markets.id uses public.krim_markets_id_seq.
- Country and market IDs must never be copied from production. Use target-environment identity generation and ISO-code joins.
- Most country references use ON DELETE RESTRICT or default NO ACTION; do not remove or rewrite existing country rows during reconstruction.
- Market references include activation/readiness/event/settings records, partner service areas, locations, organizations, integrations, and analytics. Any rollback must delete only newly inserted rows and only after verifying no dependent rows were created.

## Updated safety decision

The synthetic PostgreSQL contract harness passed, and the live staging schema/privilege/dependency snapshot is now available. This is still not a full sanitized staging schema export. A full replay remains blocked until the exact migration bodies, all relevant function definitions and gate dependencies, and a complete schema-only fixture are available.

No grants, policies, RLS settings, sequences, rows, or migrations were changed. No live RPCs were invoked. Production was not changed. Market activation, corridor activation, booking, payments, refunds, and partner settlement remain disabled.