# KRIM P0 — Market Activation Gate Production/Staging Definition Drift
Date: 2026-12-01
Status: Confirmed read-only catalog comparison; no changes made.

## Finding

The shipment BEFORE-trigger helpers are identical between production and staging by function-definition hash:
- `private.krim_enforce_corridor_compliance_on_shipment_write()`
- `private.krim_enforce_market_activation_on_shipment_write()`
- `private.krim_market_country_operational(bigint)`
- `public.krim_ensure_initial_shipment_leg()`

The market activation gate called by `private.krim_market_country_operational` is NOT identical:
- Production `public.krim_internal_market_activation_gate(bigint)`: MD5 `98a7fdcca9c80696117a878f4f24c046`
- Staging same signature: MD5 `ca2eaa5e0d0e8555542442e5adab8f87`

## Material differences observed

1. Country code lookup:
   - Production uses `krim_countries.code`.
   - Staging uses `krim_countries.iso2_code`.

2. Country operating pack selection:
   - Production selects a pack by jurisdiction code without explicit ordering or version selection.
   - Staging selects the highest `pack_version` for the country.

3. Country-pack control approval:
   - Staging additionally requires `reviewed_by`, valid current regulatory-source jurisdiction, effective dates, source creator/reviewer separation, and control reviewer independence from source creator/reviewer.
   - Production does not enforce these same reviewer-independence/current-source predicates in this gate.

4. Mandatory regulatory-source qualification:
   - Staging requires current effective dates and non-null source creator/reviewer with separation.
   - Production checks source review status but omits these freshness and reviewer-separation conditions in the corresponding market-source gate.

5. Other review evidence:
   - Both versions count market locations and verified active partner capabilities, and require mandatory readiness assessments and reviewed sources.
   - The staging implementation is materially stricter on source provenance and independent review.

## Why this matters

The market gate is a SECURITY DEFINER function used by the production and staging shipment market trigger helper. A production/staging mismatch in this decision function means the same market dossier may be accepted or rejected differently between environments. It is a governance and market-activation control drift, not merely formatting.

The production country-pack lookup may also select an arbitrary matching pack when multiple versions exist. Staging explicitly selects the latest version. This must be reconciled with the country-pack versioning contract before any deployment.

## Required action

- Recover the migration source that introduced the stricter staging implementation and identify the intended canonical version.
- Confirm country-code columns and pack-version semantics against actual constraints, data and all dependent functions before proposing changes.
- Add tests for multiple pack versions, missing/duplicate country codes, expired source, future source effective date, same-person source review, same-person control review, and missing reviewer identity.
- Reconcile the production and staging gate in a disposable real-schema replay.
- Do not copy staging definition blindly; validate schema-column compatibility and caller dependencies first.

## Safety

Read-only catalog inspection only. No market gate was invoked for mutation, no RPC booking attempt was made, and no function, grant, policy, trigger, market record or country pack was changed. Shipment booking remains paused. This finding does not authorize market activation.
