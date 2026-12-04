# KRIM P0 — External runtime recovery inventory and reconciliation plan
Date: 2026-12-01

## Evidence and scope
Read-only inspection of the Git tree at commit `61f1d0c60fe4b56da8a521c622e411faf02d6388` on the active audit branch, combined with the earlier staging runtime snapshot recorded in the P0 storage/Edge Function reconciliation report. No Supabase API calls, secrets access, deployment, storage changes, or function changes were performed in this step.

## Repository Edge Function source inventory
The repository tree contains 20 top-level directories under `supabase/functions/`:

1. `cashfree-payment-webhook`
2. `create-global-cashfree-order`
3. `create-global-razorpay-order`
4. `create-razorpay-order`
5. `execute-razorpay-refund`
6. `global-admin-control`
7. `krim-ai`
8. `krim-driver-gps-update`
9. `krim-driver-tracking-session`
10. `krim-global-payment-options`
11. `krim-notification-provider-adapter`
12. `krim-notification-retry-worker`
13. `krim-payment-capability-status`
14. `krim-payment-verification-status`
15. `krim-public-contact-inquiry`
16. `process-payment--`
17. `public-shipment-tracking`
18. `razorpay-webhook`
19. `verify-global-cashfree-payment`
20. `verify-razorpay-payment`

Earlier staging inventory recorded six deployed functions. The exact six-name set is not reproduced in the evidence available to this report, so no source-to-deployment parity claim is made. A fresh read-only staging deployment inventory must map each deployed function to an exact source directory, commit SHA, deployed version, JWT mode, and environment-variable *names only* (never values).

## Recovery classification

### Must be retained as source-controlled deployables
- All 20 repository function directories should be classified as active, intentionally retired, staging-only, or production-only.
- A directory in Git does not prove that a function is deployed or currently used.
- A deployed function does not prove its source in the current branch is the deployed version.

### Secrets and configuration
The database logical backup does not capture:
- Supabase Edge Function secret values;
- Auth provider credentials/configuration and redirect allowlists;
- project-level API settings, JWT settings, custom domains, CORS, network restrictions, or environment variables;
- Cloudflare Pages project settings, environment variables, domains, and deployment bindings;
- GitHub Actions secret values;
- external provider webhook secrets and callback registrations.

Recovery must preserve secret names and ownership metadata separately from secret values. Secret values must never be written to repository docs, workflow logs, manifests, or chat. Rotation/re-issuance is preferable to attempting to export secret values.

### Storage
The earlier read-only snapshot found five production private bucket definitions and two staging bucket definitions, with zero objects/bytes in both environments at that snapshot. Three production bucket definitions were absent from staging:
- `krim-driver-verification`
- `krim-warehouse-evidence`
- `pod-documents`

This is configuration drift, not proof that the missing buckets should be created in staging. First map each bucket to live code, policies, retention, MIME/size limits, and intended environment. A PostgreSQL dump does not include Storage object bytes. Even with zero objects in the earlier snapshot, recheck immediately before any recovery or migration.

## Required recovery manifest (metadata only)
Create a protected, non-secret manifest with:
- project reference and environment label;
- source repository commit and deployment commit per Edge Function;
- function name, deployed version, verify_jwt setting, deployment timestamp;
- environment variable names, purpose, owning team/person, rotation method (never values);
- bucket name, public/private flag, MIME allowlist, max size, policy inventory/hash, object count and byte count;
- Auth provider names, enabled/disabled state, redirect URL inventory and owner (no credentials);
- Cloudflare Pages project/branch/build configuration, domains, and variable names (no values);
- webhook provider, endpoint, signature verification mode, callback registration owner (no signing secrets);
- recovery priority, restore procedure, validation test, and last verified date.

## Recovery gates
1. Fresh read-only inventory from staging and production; compare each environment independently.
2. Classify all 20 repository function directories and reconcile with deployed function names/source SHAs.
3. Export or document bucket configuration and policies; recheck object counts/bytes immediately before any change.
4. Inventory Auth, Cloudflare, webhook and GitHub Actions configuration without secret values.
5. Build an isolated restore environment and rehearse database restore separately from external component recreation.
6. Re-deploy one non-critical test Edge Function to an isolated project, verify JWT/provider authentication and secret injection, then test rollback.
7. Test Storage bucket recreation and private policy behavior in an isolated project; do not create missing production/staging buckets automatically.
8. Document manual secret rotation and external callback re-registration.
9. Only then issue a recovery-readiness decision.

## Current decision
- Repository Edge Function directory inventory: completed (20 source directories).
- Staging deployed-function inventory: earlier count of six; exact current source/deployment crosswalk pending.
- Storage bucket drift: previously identified; current recheck pending.
- Secret/configuration inventory: pending (names/metadata only).
- Database encrypted backup and isolated restore: pending.
- Full Supabase project recovery: not certified.
- Live staging market migration: NO-GO.

## Safety
No database, Storage, Auth, Edge Function, GitHub secret, Cloudflare setting, payment, booking, market activation, or production resource was changed. This document is an inventory and recovery plan, not an executable deployment or migration.
