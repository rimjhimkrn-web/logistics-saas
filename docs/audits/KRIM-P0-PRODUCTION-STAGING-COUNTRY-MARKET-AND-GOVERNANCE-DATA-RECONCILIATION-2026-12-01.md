# KRIM P0 — Production/Staging Country, Market and Governance-Data Reconciliation
Date: 2026-12-01
Status: Read-only reconciliation; deployment remains NO-GO.

## 1. Country catalogue difference resolved

A cross-environment code-set comparison (separate queries, compared in the audit runner) confirms:
- Production: 249 country rows.
- Staging: 246 country rows.
- Production-only country codes: `DE` Germany, `SG` Singapore, `ZA` South Africa.
- Staging-only country codes: none.

Production country records show Germany and Singapore active, South Africa inactive. Staging contains no records for those three countries. Earlier country code/ISO2 consistency check remains valid for records present in each environment: all populated pairs matched.

The country-pack totals track this difference exactly:
- Production: 249 country operating packs.
- Staging: 246 country operating packs.
- All packs in both environments are `research_pending`; none approved or active.

Country-pack controls:
- Production: 4,482 pending controls.
- Staging: 4,428 pending controls.
- Difference: 54, exactly 18 controls per missing country pack.

This is a concrete catalogue/pack seed drift, not merely three harmless metadata rows. Do not copy or seed these rows automatically: verify the intended environment baseline and country-pack source/version provenance first.

## 2. Market registry difference is larger

Production has six active markets:
- AE — United Arab Emirates
- DE — Germany
- GB — United Kingdom
- IN — India
- SG — Singapore
- US — United States

Staging has zero rows in `krim_markets` in the inspected snapshot. The staging `krim_countries` table contains India but it is inactive; staging has no market row for India.

This is material production/staging data drift. It means staging cannot currently be treated as a faithful operational market baseline, and staging market-gate tests cannot rely on market seed parity.

Production active market catalogue status is not market activation approval: earlier audit found no approved country packs, no approved mandatory readiness assessments, no verified partner capability, and no active corridors.

## 3. Governance evidence completeness comparison

Read-only table aggregates:

| Dataset | Production | Staging |
|---|---:|---:|
| Regulatory-source records | 0 | 0 |
| Readiness requirements | 22 draft | 22 draft |
| Country-pack controls | 4,482 pending | 4,428 pending |
| Readiness assessments | 82 pending | 0 |
| Approved readiness assessments | 0 | 0 |
| Country packs | 249 research_pending | 246 research_pending |

Additional field completeness:
- All 22 readiness requirements in both environments have no source reference, URL, issuer, publication date, effective-from/until dates, or creator identity.
- No regulatory-source records exist in either environment.
- Every country-pack control in both environments is pending, has no linked source_id, no reviewer identity, no reviewed_at timestamp, and no expiry.
- Production's 82 readiness assessments are all pending and have no evidence reference, reviewer identity, reviewed_at or expiry. Staging has none.
- No country pack is approved or active in either environment.

This means the stricter staging reviewer/source-freshness predicates currently fail closed for all these records, as they should. Production's weaker gate must not be treated as permission to activate markets: its underlying evidence is also absent.

## 4. Market-gate function decision

The live production and staging gate function definitions remain materially different. The stricter staging function's exact original migration is still not recovered.

The schema columns needed by the stricter checks exist in both environments, so a basic missing-column blocker is not present. But do not copy the staging function or deploy a reconstructed migration until:
1. duplicate-name staging migration ledger entries are reconciled;
2. country/market seed drift is traced to exact source migrations or seed commits;
3. approved governance policy confirms the required evidence/reviewer rules;
4. source, control and assessment data models are validated;
5. real-schema disposable tests prove positive and negative cases.

## 5. Safety

All work was read-only. No RPC was invoked. No records, migrations, functions, grants, RLS, policies, triggers, country packs, market activation flags or corridor states were changed.

Customer booking remains paused. Payments, refunds and partner settlement remain disabled.
