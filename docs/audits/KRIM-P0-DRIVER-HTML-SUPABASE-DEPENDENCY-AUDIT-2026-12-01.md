# KRIM P0 — Driver HTML Supabase dependency audit results

Date: 2026-12-01

## Scope and method

A read-only GitHub Actions scanner reviewed driver-related HTML entrypoints and the locally referenced JavaScript files it could resolve. It ran against the driver staging remediation branch. It records project references and client initialization markers without printing source lines or credentials.

Workflow run: `46626310275`
Artifact: `krim-driver-supabase-dependency-audit`
Artifact ID: `15475292087`
Scanned commit: `a041cfbb72ebe0456e4fcb1919254ac7a67b12b5`

## Results

| Measure | Result |
|---|---:|
| Driver-related HTML pages scanned | 77 |
| Pages with Supabase project references in their resolved dependency graph | 20 |
| Pages loading scripts with Supabase client markers | 20 |
| Production-only client script occurrences | 0 |
| Staging project reference occurrences | 20 |
| External/unresolved script references | 25 |

The scanner found both the Production and Staging project references in the 20 driver-related dependency graphs. The shared root configuration intentionally contains both environments and chooses between them at runtime; therefore the presence of the Production project reference alone is not a staging leak. The scan found zero loaded client scripts that referenced Production without also referencing the Staging project.

## Important limits

- The scan resolves local script tags, but does not recursively parse JavaScript import graphs, dynamic imports, service workers, inline dynamically constructed script URLs, or remote/CDN script contents.
- There are 25 external or unresolved script references across the scanned pages. They require a separate allowlist and source review; this result does not establish that they are all safe.
- The scanner is static source analysis. It does not prove the deployed browser runtime actually selected Staging.
- No authenticated browser session, Supabase write, database RPC, Auth, Storage, or live business operation was executed.

## Decision

**Static dependency scan: PASS within stated scope. Full staging isolation certification: PENDING.**

Before allowing authenticated driver testing, verify the actual Supabase project ref used by the deployed Cloudflare preview using browser developer tools or a safe read-only diagnostic. Also review unresolved/external scripts and dynamic imports.

No Production or Staging data was changed.
