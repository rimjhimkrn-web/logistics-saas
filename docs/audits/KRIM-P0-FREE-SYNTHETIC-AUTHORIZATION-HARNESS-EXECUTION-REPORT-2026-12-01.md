# KRIM P0 Free Synthetic Authorization Harness Execution Report — 2026-12-01

## Result

The free GitHub Actions synthetic PostgreSQL authorization harness completed successfully on the audit branch.

- Commit: `aab3ecbf5e0621e024c1d8422f9fbb4d4ad940b2`
- Workflow: `KRIM Free Tenant-Isolation Harness`
- Run ID: `46582937857`
- Run number: 7
- Job: `synthetic-postgres-rls`
- Job conclusion: `success`
- PostgreSQL service container initialization: success
- Checkout: success
- Synthetic test command: success
- Container cleanup: success

The workflow invokes three synthetic SQL suites in sequence:
1. `tests/security/tenant-isolation-harness.sql`
2. `tests/security/partner-driver-admin-authorization-harness.sql`
3. `tests/security/dispatch-payment-capacity-negative-harness.sql`

## Covered synthetic contracts

- Customer A/B shipment row isolation.
- Partner assignment row isolation and denial of direct assignment status mutation.
- Driver assignment and evidence owner scoping.
- Independent reviewer separation, including self-review denial and independent-review positive control.
- Authenticated actor ID binding and rejection of spoofed actor identity.
- Partner dispatch insertion constrained to the partner's own assignment.
- Delivered dispatch denied unless independently verified POD exists.
- No direct payment-order INSERT privilege for the tested partner role.
- Capacity exclusion constraint rejects overlapping reservations for one resource and permits adjacent non-overlapping reservations.

## Related CI runs on the same commit

- `KRIM dispatch identity contract tests`: run `46582937829`; job `postgres-contract` completed successfully.
- `KRIM static link audit`: run `46582937793`; completed successfully.
- `KRIM RPC and Endpoint Source Dependency Scan`: run `46582937732`; completed successfully.
- `KRIM production smoke checks`: run `46582937742`; completed successfully.

These are independent CI results; the production smoke check does not authorize or perform a production release.

## Scope and limitations

This harness creates a deliberately small synthetic PostgreSQL schema, synthetic roles and synthetic records. It tests PostgreSQL mechanics and the stated security contract examples. It does **not** load KRIM's production schema, production RLS policies, live SECURITY DEFINER functions, Supabase Auth JWT configuration, Edge Functions, triggers, storage policies or actual application caller paths.

Accordingly:
- This is a successful synthetic test harness run, not proof that live KRIM authorization passes.
- It does not resolve the previously documented production false-delivery pathways.
- It does not authorize changes to production or existing staging.
- It does not authorize freight payment collection, refunds, partner settlements, dispatch or launch.
- Runtime testing against a fully reconciled disposable copy of the KRIM schema remains a P0 requirement.

## Safety and cost

- No Supabase branch was created.
- No Supabase production or existing staging database was modified.
- No real user or partner data was used.
- The workflow used GitHub Actions with an ephemeral PostgreSQL service container.
- No new paid infrastructure was provisioned.

## Decision

**Synthetic CI gate: PASS. Live KRIM authorization gate: NOT YET TESTED / NO-GO.**
