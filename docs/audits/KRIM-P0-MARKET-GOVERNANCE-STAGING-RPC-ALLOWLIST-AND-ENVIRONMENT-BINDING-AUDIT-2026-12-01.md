# KRIM P0 — Market Governance Staging RPC Allowlist and Environment-Binding Audit

**Date:** 2026-12-01  
**Scope:** five production-bound governance pages, 16 relevant RPC signatures, staging/production EXECUTE privileges and function-definition parity. Read-only.

## 1. Environment binding finding

The live governance pages under app/platform-admin/ use the production Supabase project URL `https://ebltviniygljwwseplph.supabase.co` directly. They do not select a project from a validated environment configuration. These pages therefore call production regardless of which static preview branch or hostname serves the HTML, unless the code is changed.

The five pages are:
- global-country-market-management.html
- market-readiness.html
- market-activation.html
- country-packs.html
- regulatory-sources.html

Each page locally verifies a signed-in session, calls auth.getUser(), and requires current AAL2 before its RPC workflows. This client-side check is useful UX, but the database RPC must remain the actual authorization boundary.

Staging Admin OS pages 08–11 were previously confirmed to be static content-only previews and do not exercise these live RPCs. Consequently, current staging EXECUTE ACL differences do not presently block those static preview pages; they matter before a staging-bound live admin console is introduced.

## 2. Staging vs production RPC EXECUTE matrix

All 16 reviewed functions are SECURITY DEFINER, owned by postgres, and deny anon EXECUTE in both environments. Static function-body inspection found auth.uid(), AAL2 and admin.platform checks in each reviewed body. This is a preliminary code check, not runtime JWT testing.

| RPC signature | Production authenticated EXECUTE | Staging authenticated EXECUTE |
|---|---:|---:|
| krim_admin_global_country_foundation_overview() | Yes | No |
| krim_admin_list_market_readiness() | Yes | No |
| krim_admin_set_market_readiness_assessment(bigint,bigint,text,text,text,timestamptz) | Yes | No |
| krim_admin_list_market_activation() | Yes | No |
| krim_admin_request_market_activation(bigint,text) | Yes | No |
| krim_admin_approve_market_activation(bigint,text) | Yes | No |
| krim_admin_suspend_market(bigint,text) | Yes | No |
| krim_admin_register_regulatory_source(bigint,text,text,text,text,text,text,date,date,date,text,text,text) | Yes | No |
| krim_admin_review_regulatory_source(bigint,text,text,text) | Yes | No |
| krim_admin_list_country_packs() | Yes | Yes |
| krim_admin_get_country_pack(bigint) | Yes | Yes |
| krim_admin_list_regulatory_sources(bigint) | Yes | Yes |
| krim_admin_review_country_pack_control(bigint,text,text,bigint,text,text,timestamptz) | Yes | Yes |
| krim_admin_set_country_pack_status(bigint,text,text) | Yes | Yes |
| krim_admin_list_market_readiness_requirements() | Yes | Yes |
| krim_admin_list_regulatory_requirements() | Yes | No |

All 16 deny anon EXECUTE. service_role has EXECUTE in both. Staging currently exposes authenticated execution for six of the listed functions, not five: the two list-requirements functions are also present in the ACL inventory; list_market_readiness_requirements is Yes in staging and production, while list_regulatory_requirements is No in staging and Yes in production. The matrix reflects the observed ACL query.

## 3. Definition parity

Fifteen of the sixteen reviewed function definitions have matching MD5 hashes across production and staging. The exception is `krim_admin_list_country_packs()`.

- Production definition hash: `d1cd832ed266b69b6997f8687f1f6e89` (1,391 characters).
- Staging definition hash: `704097ef6a139d9be713b13a63445e6e` (2,188 characters).

The staging version contains additional source provenance, source freshness/jurisdiction and reviewer-independence checks when reporting approved-control counts. The production version is less strict in its summary count. The production country-pack status-setting RPC itself has separate approval checks; this difference is a reporting parity issue, not evidence of an approval bypass. No approved packs currently exist in either inspected environment.

## 4. Table access and RLS

The eleven country/market governance tables previously inspected all have RLS enabled; country packs and pack controls use FORCE RLS. Effective direct SELECT/INSERT/UPDATE/DELETE privileges are absent for anon and authenticated in staging. Service role has the privileged access required by backend administration. The admin RPCs are SECURITY DEFINER, so their explicit authorization checks are critical.

Do not grant authenticated direct table access as a workaround. Do not grant EXECUTE to all admin RPCs as a group. Keep anon denied and maintain a per-signature allowlist.

## 5. Staging allowlist recommendation

Before a staging-bound live admin console is built, prepare an individually reviewed allowlist based on the actual staging page callsites and test identities. Candidate read operations include foundation overview, readiness list, activation list, country-pack list/detail and source list. Candidate write operations include readiness assessment, market activation request/second approval/suspension, regulatory source registration/review, country-pack control review and pack approval. Grant only the signatures required by that staging console, after runtime tests prove AAL2/admin.platform enforcement, reviewer separation, immutable audit history and fail-closed gate behavior.

Do not enable market activation or readiness writes merely to make a page render. The staging catalogue currently has no market rows and no evidence records; all future seeded markets must remain blocked.

## 6. Additional UI note

The regulatory source registry's review-status selector has been observed defaulting to `source_checked` rather than binding the select value to each source's actual review_status. This is a misleading UI state and should be corrected before the page is used for operational reviews. The production pages also need a validated environment configuration instead of hard-coded production project identifiers.

## 7. Decision

**No ACL or environment-binding changes made.** The production-bound pages must not be treated as staging consoles. Staging grants remain a partial, function-specific set. A staging-only live console requires environment isolation, a reviewed RPC allowlist, current admin identity tests, and a separate market baseline migration review.

No live database changes, RPC invocations, grants, RLS changes, market activation, corridor activation, bookings, payments, refunds or settlements were performed.