# Production tracking Edge Function source recovery archive

Captured read-only from the live Production Supabase project on 2026-12-01.
This directory is a provenance archive, **not a deployable source directory**.
Do not deploy these files directly or copy them into `supabase/functions/`
until dependencies, environment configuration, full behavior, tests, and a
reviewed promotion plan have been completed.

| Function | Deployed version | verify_jwt | Source length |
|---|---:|---|---:|
| krim-driver-gps-update | 9 | true | 12,319 chars |
| krim-driver-tracking-session | 7 | true | 10,485 chars |
| public-shipment-tracking | 23 | false (public token endpoint) | 10,766 chars |

The live GPS upload and session-start handlers both retain a code-level
`CONSENT_NOTICE_APPROVED = false` gate and require the matching deployment
environment approval values. Public tracking requires a 32-character
hexadecimal tracking token and independently suppresses GPS positions unless
the server-side legal gate and session authorization checks pass.

These are source-level observations, not live invocation tests. No secrets,
environment variable values, tracking tokens, customer data, or driver data
are included in this archive.

The historical `main` and `staging/phase00-env-isolation` versions were
byte-identical to each other for these three files and did not match the
deployed source. This archive preserves the deployed source snapshot without
changing either environment.
