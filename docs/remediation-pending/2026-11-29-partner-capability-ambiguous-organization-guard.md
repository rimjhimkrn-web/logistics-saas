# Partner capability workspace — ambiguous organisation guard

**Date:** 2026-11-29  
**Branch:** `fix/partner-capability-org-selection-2026-11-29`

## Defect

`public/partner/services-capabilities.html` previously selected the first matching partner organisation returned by the membership query:

`(orgs || []).find(...partner types...)`

A user with more than one active partner organisation could therefore enter the capability workspace with an implicit, unordered organisation choice. Capability evidence uploads and submission could be attached to the wrong legal entity context. This contradicted the explicit ambiguity guard already used by the onboarding and partner gateway flows.

## Change

The page now filters all recognised partner organisations and requires exactly one:

- Zero matches: show a clear partner-organisation eligibility error and stop.
- More than one match: show an organisation-selection-required error, explain that capability evidence is paused to prevent wrong-entity attachment, and stop.
- Exactly one match: select that organisation and continue to the existing server-authoritative capability workflow.
- A non-active organisation remains blocked.

The change does not create or choose an organisation, change membership, grant permissions, alter RPCs, upload evidence, or change commercial status.

## Source-level checks performed

- Confirmed the previous `.find()` first-match selection is absent.
- Confirmed the new `.filter()` collects all recognised partner organisations.
- Confirmed the multiple-organisation path is fail-closed.
- Confirmed the error explains why evidence submission is paused.
- Confirmed only the exactly-one path assigns `org=partnerOrgs[0]`.
- Confirmed the existing `fail()` helper hides the workspace and shows the access gate.

## Not yet tested

- Authenticated browser run with one partner organisation.
- Authenticated browser run with two partner organisations.
- Cross-tenant evidence upload and RPC authorization tests.
- CI workflow execution and staging deployment.

## Release boundary

This is a frontend ambiguity guard, not a replacement for server-side organization scoping. The capability submission RPC remains authoritative. No production/staging database or storage changes were made. Do not infer that any partner has been verified, approved, commercially eligible or bookable from this fix.
