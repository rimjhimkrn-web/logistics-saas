# KRIM P0 — Market Governance Event/Audit Dependencies and Staging RPC Privilege Reconciliation

**Date:** 2026-12-01  
**Environment:** KRIM Logistics Staging  
**Method:** Read-only PostgreSQL catalog, effective-privilege and function-ACL inspection. No rows or database objects were modified.

## 1. Governance event and activation-control tables

Five additional tables were inspected in staging:

| Table | Rows | RLS | FORCE RLS |
|---|---:|---|---|
| krim_country_pack_control_events | 0 | Yes | Yes |
| krim_market_readiness_events | 0 | Yes | Yes |
| krim_market_activation_events | 0 | Yes | Yes |
| krim_market_activation_controls | 0 | Yes | Yes |
| krim_audit_events | 2 | Yes | No |

All five tables deny direct anon and authenticated SELECT/INSERT/UPDATE/DELETE through effective table privileges. service_role has effective read/write privileges. This matches the intended service/admin RPC boundary; no broad grants are recommended.

### Foreign keys and indexes

- Country-pack control events reference country-pack controls with ON DELETE RESTRICT.
- Market-readiness events reference both readiness assessments and markets with ON DELETE RESTRICT.
- Market-activation events reference markets with ON DELETE RESTRICT.
- Market activation controls use market_id as both primary key and FK to markets, ON DELETE RESTRICT.
- krim_audit_events references auth.users and krim_organizations with ON DELETE SET NULL.
- Event tables have their expected primary keys and lookup indexes. Four event tables use generated bigint identity sequences; activation controls use market_id and have no sequence.
- No foreign keys from other tables reference these five event/control tables in the live staging snapshot.

### Existing audit records

krim_audit_events contains two pre-existing system events: organization_created and organization_member_added. They are unrelated to market baseline seeding. They must be preserved; a disposable fixture should model only the table structure and must not copy these live user/organization audit records.

## 2. Important staging RPC ACL discrepancy

Current staging function ACLs were inspected directly (SECURITY DEFINER, empty search_path for all listed functions):

| RPC | authenticated EXECUTE | service_role EXECUTE |
|---|---|---|
| krim_admin_request_market_activation(bigint,text) | No | Yes |
| krim_admin_approve_market_activation(bigint,text) | No | Yes |
| krim_admin_suspend_market(bigint,text) | No | Yes |
| krim_admin_set_market_readiness_assessment(bigint,bigint,text,text,text,timestamptz) | No | Yes |
| krim_admin_review_country_pack_control(bigint,text,text,bigint,text,text,timestamptz) | Yes | Yes |
| krim_admin_set_country_pack_status(bigint,text,text) | Yes | Yes |

This is a privilege snapshot, not proof of whether a frontend call succeeds through another wrapper. It confirms that the first four functions are not directly executable by authenticated in staging, while the latter two are. Do not blanket-grant the missing functions: reconcile intended staging admin allowlist, production/staging drift, UI callers, wrapper functions, and function-body authorization before changing any ACL.

All six functions are SECURITY DEFINER with fixed empty search_path. The functions with authenticated EXECUTE still require separate body-level authorization review and live JWT negative tests.

## 3. Market gate source-copy correction

Live staging gate metrics:
- Full pg_get_functiondef MD5: ca2eaa5e0d0e8555542442e5adab8f87
- prosrc MD5: 48cb3cd9a80d398eb8acfb2dc0dec70d
- prosrc length: 7,344 characters

The existing test file `tests/market-baseline/staging-market-activation-gate-contract.sql` is a manually adapted behavior-oriented copy, not a byte-for-byte source copy. Its header and comments have now been corrected so it no longer claims exact-body equivalence. The test still exercises the captured gate's key rejection conditions in a disposable fixture, but it must not be described as an exact replay of the live function.

A future exact source test should store the captured prosrc as a separate immutable fixture, compare its SHA-256/MD5 against a recorded live snapshot, and only then compile it with the required dependency schema. The function's PL/pgSQL references are not fully represented in pg_depend, so dependencies must be derived from the function source and validated against catalog objects.

## 4. Updated decision

**NO-GO for live staging migration remains.** The additional event/control table schema and ACLs are now documented. Staging RPC privileges are not fully aligned with the desired admin workflow, and no change should be made until the intended allowlist is confirmed and tested. The live audit-event rows must be preserved.

No grants, RLS, policies, functions, sequences, rows, markets, corridors, bookings, payments, refunds or settlements were changed.