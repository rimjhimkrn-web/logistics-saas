# KRIM P0 — Market Governance UI, RPC Authorization and Environment-Binding Audit
Date: 2026-12-01
Status: Read-only static-source and live-catalogue comparison. No RPCs invoked and no data changed.

## Executive summary

The country/market governance screens split into two distinct groups:

1. `app/admin/staging/page-08` through `page-11` are static read-only previews. They contain no Supabase RPC calls and no Supabase project URL. They cannot verify live market data, admin authorization, or save/review workflows.
2. The operational pages under `app/platform-admin/` are live privileged consoles. The reviewed pages hardcode the **production** Supabase project URL and use a publishable key. They require a signed-in administrator session, AAL2 and server-side RPC permission checks. Their actions therefore target production, not staging.

This is a material environment-separation issue for anyone treating the staging preview pages as a working staging test environment. Do not use the live production-bound pages for experimentation or test records.

## 1. UI-to-RPC dependency inventory

| Live page | Read calls | Write calls |
|---|---|---|
| `global-country-market-management.html` | `krim_admin_global_country_foundation_overview` | None |
| `market-readiness.html` | `krim_admin_list_market_readiness` | `krim_admin_set_market_readiness_assessment` |
| `market-activation.html` | `krim_admin_list_market_activation` | `krim_admin_request_market_activation`, `krim_admin_approve_market_activation`, `krim_admin_suspend_market` (selected dynamically) |
| `country-packs.html` | `krim_admin_list_country_packs`, `krim_admin_list_regulatory_sources`, `krim_admin_get_country_pack` | `krim_admin_review_country_pack_control`, `krim_admin_set_country_pack_status` |
| `regulatory-sources.html` | `krim_admin_list_market_readiness`, `krim_admin_list_regulatory_sources` | `krim_admin_register_regulatory_source`, `krim_admin_review_regulatory_source` |

The live pages use `https://ebltviniygljwwseplph.supabase.co` directly. No staging project URL or environment-selection abstraction was found in these page scripts.

The staging Admin OS pages 08–11 are static content-only previews. Their absence of RPC calls is consistent with the visible read-only/staging-preview labels; they are useful for visual review, not runtime verification.

## 2. Server-side authorization controls

Reviewed production RPC definitions use SECURITY DEFINER with an empty/fixed search_path and enforce server-side identity checks. Relevant controls include:
- authenticated user required;
- AAL2 required for market/country governance;
- `private.krim_has_permission(auth.uid(), 1, 'admin.platform')`;
- source submitter cannot review their own source;
- country-pack approvals require resolved applicability, evidence, rationale and a jurisdiction-matched current source;
- legal domains require a qualified legal/tax opinion with legal review;
- a country-pack reviewer cannot approve the complete pack they reviewed;
- market activation request and approval require a passing live gate, and the second approver must differ from the requester;
- activation approval re-evaluates the gate immediately before setting operational status active.

No live JWT or RPC invocation was performed, so these are static function-body findings, not runtime test results.

## 3. Production/staging RPC grant drift

The function definitions and their hashes match between production and staging for the following selected functions, but authenticated EXECUTE grants differ:

| RPC | Production authenticated EXECUTE | Staging authenticated EXECUTE |
|---|---:|---:|
| `krim_admin_global_country_foundation_overview` | Yes | No |
| `krim_admin_list_market_readiness` | Yes | No |
| `krim_admin_set_market_readiness_assessment` | Yes | No |
| `krim_admin_list_market_activation` | Yes | No |
| `krim_admin_request_market_activation` | Yes | No |
| `krim_admin_approve_market_activation` | Yes | No |
| `krim_admin_suspend_market` | Yes | No |
| `krim_admin_register_regulatory_source` | Yes | No |
| `krim_admin_list_country_packs` | Yes | Yes |
| `krim_admin_get_country_pack` | Yes | Yes |
| `krim_admin_review_country_pack_control` | Yes | Yes |
| `krim_admin_set_country_pack_status` | Yes | Yes |
| `krim_admin_list_regulatory_sources` | Yes | Yes |

Anon EXECUTE is false for all these reviewed RPCs in both environments.

This appears to be partial staging lockdown rather than complete parity. It may be intentional, but it means the staging environment cannot exercise several of the live market governance read/write paths with an authenticated JWT. Do not grant access wholesale; first define the intended staging test roles and require synthetic evidence/data.

## 4. One RPC definition divergence affects governance display

`krim_admin_list_country_packs()` differs between environments:
- Production's approved-control count checks approval state, applicability, source presence, evidence, rationale and expiry.
- Staging additionally verifies that the linked source exists, matches the jurisdiction, is currently effective and reviewed, has distinct creator/reviewer identities, and that the control reviewer differs from both source actors.

The actual country-pack status-setting RPC in production already performs stricter source and reviewer-independence checks before approving a pack. The weaker production list function can therefore overstate the number of controls that are truly approval-ready. Current data has zero approved controls, so no present count inflation was observed, but the display logic should be aligned with the stricter gate.

## 5. Market-readiness assessment traceability gap

`krim_admin_set_market_readiness_assessment` checks AAL2, platform-admin permission, market/requirement applicability, a reason of at least 20 characters, and a non-empty evidence reference for approved/not-applicable decisions. It records the reviewer identity and event history.

However, the assessment itself does not bind to a specific regulatory-source record, does not require the assessment reviewer to differ from the source creator/reviewer, and does not validate that the cited evidence reference is a retrievable or verified artifact. The separate market gate checks that each mandatory requirement has an independently registered/reviewed source, but it does not tie the assessment's evidence reference to that source.

Treat this as a governance traceability improvement, not proof that an unauthorized user can approve an assessment: the RPC remains AAL2/platform-admin guarded. Prefer adding a source/evidence relationship and independent assessment review controls before real regulatory sign-off.

## 6. Regulatory-source UI issue

The live `regulatory-sources.html` page renders every source review-status selector with `source_checked` as the first/default option rather than selecting the record's current `review_status`. An existing `legal_reviewed`, `rejected` or `retired` record can therefore be displayed with a misleading selected status. The RPC has some status-specific checks, but the UI should reflect the actual current state and present only valid transitions.

## 7. Current data and test status

Production and staging each have zero regulatory-source records, zero source-review events, zero readiness-assessment events and zero country-pack events in the inspected snapshot. No user-generated governance evidence was found.

No real admin session was used. No RPC was invoked. No assessment, source, country pack or market status was changed. No permission was granted or revoked.

## 8. Remediation proposal (not applied)

1. Keep all live `app/platform-admin/` screens explicitly production-bound until a deliberate environment-safe configuration is implemented. Add a conspicuous environment identity indicator and fail closed if project ref does not match expected environment.
2. Build a true staging admin workflow using staging Supabase project, synthetic data only, staging-only admin permissions and isolated AAL2 test identities. Keep all market activation endpoints disabled in staging unless explicitly required for tests.
3. Reconcile the nine selected RPC grant differences individually; document intended staging allowlist. Do not mass grant.
4. Align production `krim_admin_list_country_packs` with the stricter source/evidence/reviewer checks used by staging and by pack approval.
5. Add a source/evidence FK or evidence registry relationship to readiness assessments; require independent reviewer/provenance for high-risk categories.
6. Fix regulatory-source selector state and enforce explicit allowed status transitions in the RPC as well as the UI.
7. Add static CI checks that fail when staging preview files embed production project refs, or production-bound admin pages are copied into staging without environment safeguards.
8. Add automated contract tests for RPC grant allowlists, AAL2, permission checks, requester/reviewer separation, stale/expired sources and gate re-evaluation.

## Safety decision

Market activation remains NO-GO. The six production catalogue records are not evidence of operating readiness. Country packs, reviewed sources, mandatory assessments, verified active partner capabilities and active corridors remain incomplete. Booking remains paused; payments, refunds and partner settlement remain disabled.
