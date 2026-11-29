# Partner capability workspace — ambiguous organisation guard

**Date:** 2026-11-29  
**Branch:** `fix/partner-capability-org-selection-2026-11-29`

## Defect

`public/partner/services-capabilities.html` previously selected the first matching partner organisation returned by the membership query:

`(orgs || []).find(...partner types...)`

A user with more than one active partner organisation could therefore enter the capability workspace with an implicit, unordered organisation choice. Capability evidence uploads and submission could be attached to the wrong legal entity context. This contradicted the explicit ambiguity guard already used by the onboarding and partner gateway flows.

## Change

All four pages now resolve the organisation context explicitly and require exactly one:

- Zero matches: show a clear partner-organisation eligibility error and stop.
- More than one active/recognized partner organisation: show an organisation-selection-required error and stop before uploads or operational access.
- Exactly one match: select that organisation and continue to the existing server-authoritative workflow.
- In the shipment-document workflow, the single organisation must also pass identity, lifecycle and compliance eligibility checks.
- A non-active organisation remains blocked.

The change does not create or choose an organisation, change membership, grant permissions, alter RPCs, upload evidence, or change commercial status.

## Source-level checks performed

- Confirmed the previous first-match organization selection is absent in all four organization-resolution blocks.
- Confirmed each page collects the matching organizations before selecting one.
- Confirmed multiple-organization paths are fail-closed before evidence upload, capacity changes or shipment-document loading.
- Confirmed only the exactly-one path assigns the organization.
- Confirmed each page uses its existing gate/status helper.

## Not yet tested

- Authenticated browser run with one partner organisation on all four pages.
- Authenticated browser run with two partner organisations on all four pages.
- Cross-tenant evidence upload and RPC authorization tests.
- CI workflow execution and staging deployment.

## Release boundary

This is a frontend ambiguity guard, not a replacement for server-side organization scoping. The capability submission RPC remains authoritative. No production/staging database or storage changes were made. Do not infer that any partner has been verified, approved, commercially eligible or bookable from this fix.
