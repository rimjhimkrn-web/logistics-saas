# KRIM P0 SECURITY DEFINER RPC Registry and Revocation Plan
**Date:** 2026-12-01  
**Source:** Live production PostgreSQL catalog; read-only inventory  
**Status:** Registry baseline established; no grants or functions changed.

## 1. Authoritative inventory baseline
The inventory query covers SECURITY DEFINER routines in `public`, `private`, and `krim_internal`. It counts overloads by signature, not just function names.

| Schema | SECURITY DEFINER routines | Authenticated EXECUTE | Anon EXECUTE | Service-role EXECUTE | Missing function-level config |
|---|---:|---:|---:|---:|---:|
| public | 333 | 151 | 0 | 332 | 0 |
| private | 53 | 23 | 0 | 4 | 0 |
| krim_internal | 82 | 0 | 0 | 80 | 0 |
| **Total** | **468** | **174** | **0** | **416** | **0** |

All reviewed SECURITY DEFINER functions have a function-level configuration (usually a fixed or empty search_path). This is positive hardening, not authorization proof. Some functions have different grants across roles; the counts are not mutually exclusive.

### Authenticated-executable function categories (name-based triage only)
| Schema | Privileged/lifecycle names | Business-data names | Helper/other names | Total |
|---|---:|---:|---:|---:|
| private | 11 | 9 | 3 | 23 |
| public | 79 | 64 | 8 | 151 |
| **Total** | **90** | **73** | **11** | **174** |

The category is a prioritization heuristic based on function names, not a security verdict. Every signature still requires body and caller review.

## 2. Complete private-schema authenticated EXECUTE list
These 23 signatures are directly inventoried from production:

| Function signature | Initial disposition |
|---|---|
| `krim_admin_update_driver_licence_expiry(p_profile_id uuid, p_licence_expiry_date date, p_reason text)` | Retain only through reviewed admin wrapper; verify AAL2/admin.platform and exact driver ownership |
| `krim_claim_add_evidence(p_claim_id bigint, p_evidence_type text, p_description text, p_storage_path text, p_mime_type text, p_file_size bigint)` | Retain only if claimant owns claim/shipment and uploaded object belongs to caller |
| `krim_claim_razorpay_refund_execution(p_refund_request_id uuid)` | High-risk; keep inaccessible to client unless tightly approved; refund feature remains disabled |
| `krim_claim_review(p_claim_id bigint, p_decision text, p_approved_amount numeric, p_note text, p_actor_organization_id bigint)` | AAL2/admin/finance permission, reviewer separation and exact claim ownership tests required |
| `krim_claim_submit(p_customer_organization_id bigint, p_shipment_id bigint, p_claim_type text, p_currency_code text, p_claimed_amount numeric, p_description text, p_exception_id bigint)` | Verify caller-derived customer org; do not trust supplied org ID |
| `krim_create_shipment_customs_case(p_shipment_id bigint, p_country_id bigint, p_customs_type text, p_declaration_reference text, p_declared_value numeric, p_currency_code text, p_notes text)` | Verify shipment customer ownership and jurisdiction binding |
| `krim_customs_broker_assign(p_customs_record_id bigint, p_broker_organization_id bigint, p_actor_organization_id bigint, p_note text)` | AAL2, actor org must be shipment customer or authorized operations/platform; verify broker licence |
| `krim_customs_broker_close(p_assignment_id bigint, p_action text, p_actor_organization_id bigint, p_note text)` | AAL2 and actor org bound to customer or authorized operations/platform |
| `krim_customs_broker_license_review(p_license_id bigint, p_decision text, p_note text)` | Verify AAL2, admin/platform role and independent reviewer |
| `krim_customs_broker_license_submit(p_organization_id bigint, p_country_id bigint, p_authority_name text, p_license_number text, p_license_type text, p_valid_from date, p_valid_until date, p_evidence_path text, p_evidence_mime text, p_evidence_size bigint)` | Caller org must derive from active membership; evidence path ownership |
| `krim_customs_broker_respond(p_assignment_id bigint, p_accept boolean, p_note text)` | Exact broker org membership and assignment identity |
| `krim_customs_document_review(p_submission_id bigint, p_decision text, p_note text, p_actor_organization_id bigint)` | AAL2 and authorized reviewer organization; submitter/reviewer separation |
| `krim_customs_document_submit(p_customs_record_id bigint, p_submitter_organization_id bigint, p_document_type text, p_document_reference text, p_issuing_country_id bigint, p_issued_at date, p_expires_at date, p_storage_path text, p_mime_type text, p_file_size bigint)` | Submitter org must be caller's active org and be entitled to customs case; verify storage object owner |
| `krim_customs_transition_case(p_customs_record_id bigint, p_actor_organization_id bigint, p_target_status text, p_note text)` | AAL2 and exact customer/broker actor-org binding; licence/current assignment |
| `krim_has_organization_access(p_user_id uuid, p_organization_id bigint)` | Shared authorization primitive; retain only if caller ID is bound to auth.uid() for authenticated calls |
| `krim_has_permission(p_user_id uuid, p_organization_id bigint, p_permission_code text)` | Shared authorization primitive; retain only if caller ID is bound to auth.uid() |
| `krim_market_country_operational(p_country_id bigint)` | **Revoke authenticated EXECUTE** or replace with narrow public market-read wrapper; arbitrary country boolean oracle |
| `krim_partner_capability_covers_shipment(p_organization_id bigint, p_shipment_id bigint)` | **Revoke authenticated EXECUTE** or replace with caller-org/authorized-shipment wrapper; cross-tenant boolean oracle |
| `krim_partner_compliance_is_current(p_organization_id bigint)` | **Revoke authenticated EXECUTE** or replace with self-org wrapper; cross-tenant compliance boolean oracle |
| `krim_refund_request_review(p_refund_request_id uuid, p_decision text, p_note text, p_finance_organization_id bigint)` | Keep behind reviewed finance wrapper; AAL2, finance.manage/admin.platform and reviewer separation |
| `krim_refund_request_submit(p_payment_order_id uuid, p_amount_paise bigint, p_reason text, p_idempotency_key uuid)` | Customer-owned paid order, full-refund-only; payment/refund gate remains disabled |
| `krim_user_has_active_partner_assignment(p_shipment_id bigint)` | **Review caller binding**; ensure shipment ID must be visible to caller and result cannot be used as cross-tenant oracle |
| `krim_warehouse_org_eligible(p_organization_id bigint)` | **Revoke authenticated EXECUTE** or replace with self-org wrapper; arbitrary organization eligibility oracle |

## 3. High-priority public-schema review queues
The 151 public authenticated-executable signatures were inventoried by catalog query. Name-based triage puts 79 in privileged/lifecycle, 64 in business-data, and 8 in helper/other categories.

Priority groups for body/caller review:
1. Administrative and trust-state mutations: `krim_admin_*`, partner verification/compliance review, vehicle/driver document review, market/corridor activation, country-pack approval.
2. Shipment/assignment/dispatch lifecycle: quote acceptance, partner assignment response, custody transfer, dispatch authorization/revocation, operational milestones, exception resolution, shipment return/quality review.
3. Finance/payment/refund: refund submission/review/execution, payment state transitions, accounting/ledger, claims approval, revenue allocation.
4. Documents/storage: claim evidence, vehicle document register/list/review, POD evidence, customs evidence, warehouse evidence, signed URL issuance.
5. Org-scoped partner/warehouse APIs: all functions taking `p_organization_id`, `p_actor_organization_id`, `p_driver_user_id`, `p_shipment_id`, `p_assignment_id`, `p_vehicle_id`, or `p_document_id`.

Do not interpret a public schema function as automatically exposed through PostgREST; actual exposed schemas must be verified in Supabase API settings. The production SQL session did not return `pgrst.db_schemas`.

## 4. Reproducible full registry query
Run this read-only query to obtain every exact function signature, owner, SECURITY DEFINER flag, function-level config, and effective EXECUTE grants:

```sql
select
  n.nspname as schema_name,
  p.proname as function_name,
  pg_get_function_identity_arguments(p.oid) as identity_arguments,
  pg_get_function_result(p.oid) as return_type,
  pg_get_userbyid(p.proowner) as owner,
  p.prosecdef as security_definer,
  coalesce(array_to_string(p.proconfig, ','), '') as function_config,
  has_function_privilege('anon', p.oid, 'EXECUTE') as anon_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_execute,
  has_function_privilege('service_role', p.oid, 'EXECUTE') as service_role_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname in ('public', 'private', 'krim_internal')
  and p.prosecdef
order by n.nspname, p.proname, pg_get_function_identity_arguments(p.oid);
```

For each row, complete: body hash; source file/migration; caller list (SQL, triggers, cron, Edge Functions, frontend); auth identity derivation; permission; organization binding; exact record ownership; AAL; reviewer separation; storage ownership; external side effects; test evidence; disposition.

## 5. Revocation plan — no changes applied
**Immediate candidates, subject to caller tracing:** the four private boolean helpers `krim_market_country_operational`, `krim_partner_capability_covers_shipment`, `krim_partner_compliance_is_current`, and `krim_warehouse_org_eligible`. Revoke authenticated EXECUTE only after confirming no legitimate direct client caller; internal SECURITY DEFINER owners can still invoke helpers as owner where permitted, but all call paths must be verified.

**Second wave:** all other private implementation routines. Replace legitimate client use with public wrappers that derive caller identity from `auth.uid()`, resolve organization membership internally, enforce permissions, and validate exact record ownership.

**Third wave:** review public admin and lifecycle functions for parameter spoofing and direct client reachability. Where a function is intentionally authenticated-callable, retain only after negative tests prove cross-tenant IDs, revoked membership, stale compliance, expired evidence, and spoofed actor IDs fail closed.

**Never do:** blanket revoke all authenticated EXECUTE; blanket grant/revoke across schema; alter RLS or SECURITY DEFINER functions based on names alone; remove functions without dependency tracing.

## 6. Required staging tests before any grant change
- Authenticated cannot execute the four helper oracles directly after revocation; approved public wrapper works only for own organization and authorized shipment.
- Caller cannot pass another user's UUID to `krim_has_organization_access` or `krim_has_permission` to test membership.
- Cross-tenant shipment, quote, assignment, vehicle, document, claim, customs and refund IDs fail.
- Caller-supplied organization/actor/reviewer IDs must match the authenticated user's active membership and permission.
- A revoked member, suspended org, expired compliance, expired licence or withdrawn capability fails on first call and idempotent retry.
- Admin actions require AAL2, correct permission and reviewer separation.
- No client role can write ledger/revenue/referral/trust state directly.
- Service-role-only workers continue to function after client EXECUTE revocations.
- Test trigger execution after revoking direct EXECUTE on trigger-only functions.
- Run application integration tests, E2E, PostgREST RPC discovery tests and rollback rehearsal.

## 7. Current disposition
- Registry baseline established: 468 SECURITY DEFINER functions across three schemas; 174 authenticated-executable.
- Four direct private boolean-oracle candidates identified for first remediation wave; one additional assignment helper requires caller-binding review.
- Full public 151 function body/caller review remains outstanding.
- No SQL grants, function definitions, RLS policies, Edge Functions, API settings, secrets or production data changed.
- P0 migration reconciliation remains NO-GO. Partner onboarding activation, dispatch, payments and payouts remain NO-GO pending remediation and verification.
