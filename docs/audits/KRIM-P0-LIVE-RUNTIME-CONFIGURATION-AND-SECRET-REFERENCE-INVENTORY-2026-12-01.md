# KRIM P0 — Live runtime configuration and secret-reference inventory

Date: 2026-12-01

## Scope

Read-only inventory of deployed Supabase Edge Function metadata and source in Production project `ebltviniygljwwseplph` and Staging project `qrpcivhdxobiaofppbkl`. Scanned direct `Deno.env.get("NAME")` and `process.env.NAME` references. Scanned GitHub Actions YAML on `main` for literal `secrets.NAME` references.

No secret values, JWTs, database URLs, tokens, API keys, customer data or tracking data were read or recorded.

## Live deployments

| Environment | Active functions | JWT verification disabled |
|---|---:|---:|
| Production | 22 | 5 |
| Staging | 6 | 2 |

Production functions with JWT verification disabled: `razorpay-webhook`, `public-shipment-tracking`, `cashfree-payment-webhook`, `krim-notification-retry-worker`, `krim-public-contact-inquiry`. Staging: `krim-resend-email-worker`, `krim-public-contact-inquiry`. Each must retain its own provider-signature, tracking-token, or cron authorization.

## Production deployed source environment references

| Function (deployed version) | Referenced environment-variable names |
|---|---|
| `create-global-razorpay-order` (25) | `KRIM_FREIGHT_COLLECTION_APPROVAL_VERSION`, `KRIM_FREIGHT_COLLECTION_ENABLED`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-driver-gps-update` (9) | `KRIM_GPS_TRACKING_ENABLED`, `KRIM_GPS_TRACKING_LEGAL_APPROVAL_VERSION`, `SUPABASE_ANON_KEY`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-auth-workspace-route` (1) | `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-payment-verification-status` (14) | `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `create-razorpay-order` (15) | No direct environment reads detected |
| `razorpay-webhook` (28) | `RAZORPAY_WEBHOOK_SECRET`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-notification-provider-adapter` (18) | `RESEND_API_KEY`, `SUPABASE_ANON_KEY`, `SUPABASE_URL`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` |
| `public-shipment-tracking` (23) | `KRIM_GPS_TRACKING_ENABLED`, `KRIM_GPS_TRACKING_LEGAL_APPROVAL_VERSION`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `cashfree-payment-webhook` (14) | No direct environment reads detected |
| `process-payment--` (15) | No direct environment reads detected |
| `krim-payment-capability-status` (12) | `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-ai` (28) | `OPENAI_API_KEY`, `SUPABASE_ANON_KEY`, `SUPABASE_URL` |
| `krim-notification-retry-worker` (14) | `KRIM_NOTIFICATION_CRON_SECRET`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` |
| `verify-razorpay-payment` (25) | `KRIM_FREIGHT_COLLECTION_APPROVAL_VERSION`, `KRIM_FREIGHT_COLLECTION_ENABLED`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-global-payment-options` (11) | `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `create-global-cashfree-order` (13) | No direct environment reads detected |
| `global-admin-control` (28) | `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-driver-tracking-session` (7) | `KRIM_GPS_TRACKING_ENABLED`, `KRIM_GPS_TRACKING_LEGAL_APPROVAL_VERSION`, `SUPABASE_ANON_KEY`, `SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `execute-razorpay-refund` (7) | `KRIM_LEGACY_REFUND_APPROVAL_VERSION`, `KRIM_LEGACY_REFUND_EXECUTION_ENABLED`, `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `SUPABASE_ANON_KEY`, `SUPABASE_URL` |
| `verify-global-cashfree-payment` (15) | No direct environment reads detected |
| `krim-global-growth-operations` (15) | `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-public-contact-inquiry` (20) | `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` |

## Staging deployed source environment references

| Function (deployed version) | Referenced environment-variable names |
|---|---|
| `krim-phase00-provision-test-organizations` (3) | `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `global-admin-control` (3) | `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-resend-email-worker` (2) | `KRIM_APP_BASE_URL`, `KRIM_NOTIFICATION_CRON_SECRET`, `RESEND_API_KEY`, `RESEND_FROM_EMAIL`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `owner-testing-authorize` (6) | `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |
| `krim-public-contact-inquiry` (1) | `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` |
| `krim-phase00-test-user-invites` (4) | `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SUPABASE_URL` |

The staging provisioning, invitation and admin functions include a shared
`krim-staging-project-guard.ts` dependency. Preserve it; do not promote
staging-only functions to Production.

## GitHub Actions secret-name references on main

| Workflow | Literal references |
|---|---|
| `krim-private-schema-review.yml` | `KRIM_SCHEMA_EXPORT_PASSPHRASE` |
| `krim-schema-export.yml` | `KRIM_PRODUCTION_DB_URL`, `KRIM_SCHEMA_EXPORT_PASSPHRASE` |
| `krim-schema-manifest.yml` | `KRIM_SCHEMA_EXPORT_PASSPHRASE` |
| `krim-staging-schema-bootstrap.yml` | `KRIM_STAGING_DB_URL`, `KRIM_SCHEMA_EXPORT_PASSPHRASE`, `GITHUB_TOKEN` |
| `krim-android-internal-apk.yml`, `krim-expo-eas-builds.yml` | `EXPO_TOKEN` |
| `krim-global-brand-rollout.yml` | `GITHUB_TOKEN` |

Other inspected workflows had no literal `secrets.NAME` references. These
are source references only; they do not prove the secrets are configured.

## Findings and limitations

- Production references Resend and Telegram in a general provider adapter;
  Staging has a separate Resend worker and staging app-base URL. Do not copy
  functions across environments to force superficial parity.
- Production GPS functions reference legal approval environment variables,
  but source retains a hard false consent approval constant. Keep GPS disabled.
- Production Razorpay order/verification code references explicit freight
  collection approval variables. Payment collection/refunds/settlement remain
  NO-GO; do not set flags or rotate payment credentials as part of this audit.
- Several legacy Cashfree/order functions showed no direct environment reads.
  This does not prove absence of embedded values, imported configuration, or
  safe activation.
- Supabase connected actions exposed deployed source and function metadata,
  but no safe read-only action for configured Edge Function secret names or
  values. The report therefore cannot confirm actual secret presence.
- GitHub secret values, repository/environment scopes and last-rotation dates
  were not queried. Cloudflare Pages variables, branch bindings and deployment
  settings were not accessible through available connected actions.
- Pattern scanning may miss dynamic env names, imported wrappers, remote
  configuration, or embedded constants. Function entrypoint retrieval does
  not prove complete lockfile/dependency-bundle parity.

## Required operator verification

1. Export a name-only configured-secret inventory separately from Production
   and Staging Supabase dashboards/CLI. Never copy secret values into chat,
   GitHub issues or reports.
2. Confirm environment-specific Supabase URLs/keys; Production credentials
   must never be reused in Staging.
3. Record each secret's owner, purpose, consumers, last-rotated date,
   rotation procedure and rollback plan in a restricted operator register.
4. Verify GitHub repository/environment secret scopes and Cloudflare Pages
   build/runtime variables without disclosing values.
5. Verify Resend, Telegram, OpenAI, webhook and cron credentials by
   environment. Do not activate payments, refunds or GPS.

## Decision

**PARTIAL PASS:** live function metadata, deployed source environment-variable
references and GitHub workflow secret-name references were inventoried.

**UNKNOWN:** configured secret presence, Cloudflare variables, Auth/Storage
settings, secret ownership and rotation status.

No functions, databases, secrets, Auth, Storage, Cloudflare or GitHub settings
were changed. No deployment, invocation, or secret rotation was performed.
