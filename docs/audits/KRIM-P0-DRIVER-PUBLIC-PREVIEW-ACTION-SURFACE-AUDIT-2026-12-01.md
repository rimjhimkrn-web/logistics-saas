# KRIM P0 — Driver public-preview action-surface audit

Date: 2026-12-01  
Branch: `fix/driver-staging-supabase-isolation-2026-12-01`

## Scope and method

Static review of all 18 Driver OS staging HTML pages after adding the synthetic preview layer. Inspected links, inline action anchors, forms, buttons and the staging-only guard's disabled-control selector. This is source-level review, not a browser interaction or backend authorization test.

## Results

- 18 Driver OS pages reviewed.
- 6 forms found across pickup, milestone, incident, failed-delivery and support pages. The guard intercepts every form submit in capture phase and disables controls inside forms.
- No `javascript:` action links or anchor-level `onclick` handlers were found. The only hash link outside navigation is the standard skip-to-main accessibility link.
- Operational buttons are disabled inside `main`.
- Read-only search inputs and explicitly identified local filter controls are preserved: `#filter`, `#statusFilter`, `#clearFilters`, `#clear`, `#previous`, `#next`, and `#refresh`.
- Navigation links and the header menu remain available.
- The synthetic fixture adds no forms, buttons, links or other interactive controls.

## Selector refinement

The first guard selector disabled every `select` element, which also disabled two local list-filter selectors. The guard was refined to preserve only `select#filter` and `select#statusFilter`, plus the local clear/pagination/refresh controls. Other selects, inputs and textareas remain disabled. Contract tests assert the explicit allowlist.

These exceptions are limited to local view controls; they do not reopen acceptance, dispatch, pickup, milestone, incident, POD, return, profile, support submission, tracking, payment or settlement actions.

## Safety boundary

This guard is a staging-only frontend review aid. It is not an authorization control. Backend RLS, grants and RPC checks remain authoritative. No real JWT, database, storage, GPS, notification, payment, or shipment workflow was exercised or changed.

## Verification status

The selector refinement and its test are committed on the draft PR branch. GitHub Actions must complete successfully for the newest commit before this refinement is reported as verified. Cloudflare must also deploy the newest branch head before browser review. Owner-side project identity confirmation remains outstanding: the diagnostic must show environment `preview`, project ref `qrpcivhdxobiaofppbkl`, and result `PASS`.
