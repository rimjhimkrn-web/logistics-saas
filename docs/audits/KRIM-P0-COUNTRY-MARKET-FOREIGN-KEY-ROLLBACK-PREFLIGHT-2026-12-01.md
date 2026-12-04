# KRIM P0 — Country and Market Foreign-Key Rollback Preflight

**Date:** 2026-12-01  
**Environment:** KRIM staging, read-only.

## Foreign-key inventory

Catalog inspection found 23 foreign-key constraints referencing public.krim_countries and 12 referencing public.krim_markets. The relationships include locations, organizations, partner capabilities/service areas, customs records, pricing, shipments/cargo/documents, corridor compliance, analytics, integrations, market settings, activation controls/events, readiness assessments/events and country-pack controls/events.

Delete behavior is mixed: several relationships are ON DELETE RESTRICT or default NO ACTION; some analytics and shipment metadata relationships use SET NULL; market settings uses CASCADE. This makes broad parent deletion unsafe as a general rollback strategy.

## Target-row preflight

Staging currently lacks DE, SG and ZA country rows and has zero market rows. Read-only joins against all 23 country FK columns returned zero dependent rows for country codes DE/SG/ZA. This is expected while the referenced country rows do not exist, but it confirms no orphan-like target association exists through those FK paths today.

Because the staging market catalogue is empty, there are currently no market IDs to which any of the 12 market foreign-key relationships can refer. The market-side baseline tables and dependent event tables were separately confirmed empty.

## Rollback order for a future isolated seed

If, and only if, a reviewed staging-only seed is later applied, rollback must first prove that every inserted row is still attributable to that migration and no new operational activity has attached to it. The conceptual deletion order is:

1. Any new activation/readiness events (expected zero in a pure seed).
2. New readiness assessments.
3. New activation controls.
4. New market rows, only after checking all market FK dependents and settings.
5. New country-pack controls and any events (expected zero events in a pure seed).
6. New country operating packs.
7. New country rows, only after checking every country FK dependent.

Do not reset identity sequences. Do not cascade-delete pre-existing rows. Stop rollback if any seeded market has a location, organization, integration, service area, capability, shipment, settings row, analytics record or event attached.

## Decision

This closes the current-state FK inventory and target-row preflight, but not the full staging migration rehearsal. The seed still requires a full-schema disposable replay, backup, exact target row manifest, reviewed migration SQL and tested rollback on a staging clone. No live staging or production changes were made.