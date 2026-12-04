# KRIM P0 — Exact Staging Market-Gate Contract Review

**Date:** 2026-12-01  
**Environment inspected:** KRIM Logistics Staging  
**Gate identity:** public.krim_internal_market_activation_gate(bigint)  
**Staging function definition MD5:** ca2eaa5e0d0e8555542442e5adab8f87  
**Production function definition MD5:** 98a7fdcca9c80696117a878f4f24c046

## Findings from the actual staging function

The live staging activation gate is SECURITY DEFINER with an empty configured search_path. It fails closed on the current empty market-evidence baseline. Its eligibility result requires all of the following:

1. Catalogue market is active and has status active.
2. At least one active service location exists in the market country.
3. At least one active, verified partner capability exists in the country, attached to an active organization and within its effective dates.
4. Every mandatory applicable readiness assessment is approved, has an evidence reference and reviewer note, and is not expired.
5. Every mandatory applicable requirement has a current reviewed regulatory source; high-risk legal/tax domains also require a separately qualified legal/tax opinion source with independent creator and reviewer.
6. A country operating pack exists and is approved.
7. Every mandatory country-pack control has approved applicability, evidence, reviewer note, a reviewer identity, current expiry, and a linked jurisdiction-matched reviewed source with independent source/control review identities.

The gate returns blockers for missing locations, capabilities, assessments, reviewed sources, country pack, or approved controls. With the current staging data (zero markets, zero locations/capabilities in the proposed new markets, zero regulatory sources, zero assessments, and pending packs/controls), the six proposed markets cannot pass.

## Activation state-machine checks

Static review of the live staging RPC bodies confirms:

- Request activation requires AAL2 and admin.platform permission, a rationale of at least 30 characters, and a passing live gate. It then changes the control to pending_second_approval and records the requester.
- Approve activation requires AAL2 and admin.platform permission, a rationale of at least 30 characters, an existing pending_second_approval request, a different administrator from the requester, and a fresh gate evaluation immediately before setting active.
- Suspend requires AAL2 and admin.platform permission, a rationale of at least 20 characters, and an existing activation-control row; it records the suspension and audit event.
- Country-pack approval requires every mandatory control to be approved with current evidence and a source, checks jurisdiction and source freshness/review status, enforces source creator/reviewer separation, and prevents the control reviewer from approving the complete pack they reviewed.

These are static function-body findings. No JWTs were created, no RPC was invoked, and no state transition was attempted.

## Important test-boundary distinction

A new isolated PostgreSQL test file was added with a manually adapted, behavior-oriented version of the staging gate. It is NOT a byte-for-byte copy of the live function. Live staging prosrc MD5 is 48cb3cd9a80d398eb8acfb2dc0dec70d (7,344 characters); full pg_get_functiondef MD5 is ca2eaa5e0d0e8555542442e5adab8f87. The fixture makes six catalogue markets active but deliberately leaves locations, capabilities, reviewed sources, assessments, and pack approvals absent; it asserts that the adapted gate rejects all six and returns blockers.

This is a behavior-oriented isolated contract test, not execution of the live KRIM database function and not an exact source replay. The test header was corrected to remove the earlier inaccurate exact-copy wording. A true exact-source test remains pending.

Test file: tests/market-baseline/staging-market-activation-gate-contract.sql

The workflow was updated to run this new test after the existing reconstructed baseline test. A workflow result for the latest commit has not yet been returned; therefore this new test is PENDING, not passed.

## Safety decision

NO-GO for staging or production migration at this point. The exact gate has been inspected and a copied-body test added, but the disposable fixture is not a full sanitized staging-schema replay. Do not grant market access, activate a market, approve a country pack, create readiness evidence, or change corridor/booking/payment/settlement state as part of baseline reconstruction.

No live data, schema, grants, RLS, policies, functions, sequences, or deployment settings were changed.