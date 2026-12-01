# KRIM P0 Notification, Event Processing and Delivery Reliability Audit — 2026-12-01

## Scope and method
Read-only production catalog audit of the canonical event table, in-app notification table, notification outbox/delivery/retry model, communication intents/routes/providers/preferences/suppressions, relevant database functions/triggers, cron schedules and deployed notification Edge Functions. No messages were sent, no worker was invoked, no records changed, and no deployment occurred.

## Executive decision
**Customer/partner/driver notification readiness is NO-GO.** KRIM has a useful notification architecture scaffold: shipment status triggers write versioned events, workflow runtime processes events, and notification outbox/delivery/retry tables and worker functions exist. But the actual canonical communication pipeline is not operationally wired end to end in production:
- all communication intents, routes, providers, recipient records, preferences, suppressions, outbox rows, delivery rows, retry events and delivery events are empty;
- no database function outside the internal notification primitives calls `krim_internal.enqueue_communication_intent` or starts a notification run from shipment events;
- the active five-minute `krim-notification-retry-worker` Edge Function does **not** process the canonical notification outbox; it only processes two founder Telegram retry queues;
- the separate provider-adapter Edge Function reports Resend sending disabled, and its Telegram test sends only a founder-authorized test message;
- the legacy in-app notifications table has five unread records, but those do not demonstrate complete journey notifications or external delivery.
Therefore the presence of tables/functions and a scheduled worker does not prove customers receive critical notifications.

## 1. Shipment event creation and workflow processing
- Canonical `krim_shipments` status-change trigger `krim_internal_emit_shipment_status_event` inserts a unique `shipment.status_changed` record into `krim_events`, with organization, shipment, previous/new status, actor and timestamp.
- `krim_events` currently contains 23 records, all marked `processed`; no pending records were returned in the snapshot.
- Active cron `krim-workflow-runtime-minute` runs every minute and calls `krim_internal_process_workflow_runtime_batch('krim-db-cron',25,50,25)`.
- This confirms event generation and workflow runtime activity, but not notification delivery. A processed event can be processed by a workflow action that is not an email/push/in-app notification.

## 2. Canonical communication pipeline is empty
Production row counts:
- `krim_communication_intents`: 0
- `krim_communication_routes`: 0
- `krim_communication_providers`: 0
- `krim_communication_recipients`: 0
- `krim_communication_suppressions`: 0
- `krim_notification_preferences`: 0
- `krim_notification_outbox`: 0
- `krim_notification_deliveries`: 0
- `krim_notification_retry_events`: 0
- `krim_communication_delivery_events`: 0
- Legacy `notifications`: 5 rows, all unread.

No active intent/route/provider means the canonical `enqueue_communication_intent` function would reject enqueueing because there is no active route. There are no recipient preferences or provider configurations to establish a valid delivery route.

## 3. No event-to-outbox wiring found
Catalog search across deployed PostgreSQL function bodies found the canonical `enqueue_communication_intent` implementation and notification worker primitives, but no other database function calls that enqueue a communication intent or start a notification run in response to shipment/customer/partner/driver events.
- `krim_internal_emit_shipment_status_event` writes to `krim_events`, not the notification outbox.
- Existing workflow runtime action executor supports customer/partner notifications as workflow action types in its broader design, but this audit did not establish a deployed path that materializes every required shipment event into canonical recipient-specific outbox deliveries.
- The canonical notification run table is empty by the same zero-row snapshot.

This is a material wiring gap: event creation and event processing are not equivalent to recipient notification creation.

## 4. Worker and Edge Function mismatch
Active scheduled job:
- `krim-notification-retry-worker`, every five minutes, calls the deployed Edge Function using a Vault-held cron secret.
- The Edge Function has `verify_jwt=false`, but implements a separate cron-secret check requiring a secret of at least 32 characters and constant-time digest comparison. If cron secret is not valid, it falls back to a verified user session plus `admin.platform` permission. This is a positive authentication design for that endpoint.
- However, its code processes only `krim_internal_claim_founder_telegram_retries` and `krim_internal_claim_founder_followup_telegram_retries`, then sends Telegram messages to the configured founder chat. It does not call `krim_internal.claim_notification_outbox`, `validate_notification_delivery`, `complete_notification_delivery` or the canonical provider resolver.
- Therefore the scheduled worker does not drain the canonical notification outbox.

The active `krim-notification-provider-adapter` Edge Function:
- Requires a verified user session and `admin.platform` permission.
- For Resend, it reports whether a credential exists but explicitly returns `sending_enabled:false`.
- Its Telegram test sends only a founder-authorized system test, not a customer/partner/driver notification.
- No active Resend delivery pipeline was established.

## 5. Retry and delivery-state correctness risks
The canonical SQL primitives have useful controls:
- Outbox claim uses row locking with `FOR UPDATE SKIP LOCKED`, sets processing status and worker lease metadata.
- Completion checks that the caller worker ID matches the claimed worker.
- Retry scheduling writes retry events and uses bounded retry seconds.
- Provider resolution requires an active provider and credential reference.

However:
1. `claim_notification_outbox` returns a single outbox ID, while the current scheduled Edge Function does not call it at all.
2. `validate_notification_delivery` creates a queued delivery record but no deployed worker path was found to perform provider delivery and call `complete_notification_delivery`.
3. `complete_notification_delivery` sets outbox `delivered_at` when the provider send succeeds. Provider API acceptance is not necessarily recipient delivery; keep separate states/timestamps for accepted/sent, provider-delivered, bounced/rejected and read.
4. `complete_notification_delivery` on failure sets delivery failed and outbox pending for retry, but retry attempt ceilings/dead-letter terminal handling must be verified in the full pipeline. `schedule_notification_retry` itself does not impose a maximum attempt count.
5. `mark_notification_delivery_result` is a second completion path with different worker-ownership semantics; it can update delivery/outbox without checking the worker lease. Avoid multiple competing completion APIs or enforce the same ownership contract.
6. No verified provider webhook path was found that consumes `krim_communication_delivery_events` and reconciles delivered/bounced/complaint events into delivery state.

## 6. Essential alerts versus preferences and consent
- A preferences table exists with user, organization, notification type, channel, enabled and quiet-hours fields, but it has zero rows.
- No evidence was found in the inspected enqueue primitive that it evaluates notification preferences, channel suppressions, quiet hours, mandatory-channel fallback, or consent before routing.
- The communication intent model has urgency, required/fallback channels and localization-required fields, but there are no configured intent records.
- KRIM's product rule must be enforced in code and database: essential service, safety, security, account and shipment lifecycle alerts cannot be disabled by marketing preferences; marketing must be separately consented and suppressible. Quiet hours must never delay urgent safety/security alerts. Email/push delivery failure must leave an in-app durable notification.
- Consent must be channel/purpose-specific and versioned; do not treat an empty preferences table as blanket consent.

## 7. In-app notification history
- Legacy `notifications` table has five rows, all unread.
- Canonical shipment status event trigger writes `krim_events`; it does not itself create a row in `notifications`.
- The canonical notification outbox is empty.
- Thus the inspected snapshot does not demonstrate a durable in-app notification for every shipment lifecycle event, nor per-recipient history, delivery state, retry, or replay.
- Booking-created, quote accepted/rejected, partner assignment, driver assignment, pickup/transit, POD verified, cancellation, exception and account-security events each need recipient-specific in-app records.

## 8. Required P0 remediation
1. Define the canonical event → notification intent → recipient resolution → outbox → delivery → provider callback → in-app history pipeline.
2. Wire required shipment/customer/partner/driver/security events to recipient-specific idempotent notification requests in the same transaction or via a transactional event consumer.
3. Seed and review mandatory operational intents, required/fallback channels, localized templates and provider routes. Do not activate customer sending until provider credentials, domain authentication, privacy and consent checks are ready.
4. Implement a dedicated canonical outbox worker that claims rows with leases, resolves providers, validates recipients, sends, records provider IDs, handles callback events, retries with exponential backoff/jitter, caps attempts, dead-letters exhausted records and alerts operators.
5. Keep `sent_at` distinct from `delivered_at`; only verified provider delivery callbacks may set delivered.
6. Unify completion functions and enforce worker lease ownership for every result/retry update.
7. Add durable in-app notifications for every essential event independent of email/push success; store recipient, event ID, source, created/read timestamps and delivery state.
8. Enforce mandatory service/security alerts outside user marketing preferences; marketing separately opt-in; localization and timezone per recipient; no quiet-hour suppression for urgent safety/security events.
9. Add recipient resolution validation to prevent cross-tenant or wrong-role notification leakage; do not rely on caller-supplied recipient references without checking shipment parties/assignment.
10. Verify provider webhook signatures, event deduplication, bounce/complaint suppression, unsubscribe scope and data minimization.
11. Test event idempotency, duplicate webhook, worker crash/lease expiry, provider timeout, rate limits, invalid address, retries, dead-letter replay, fallback channel and in-app history in staging.
12. Establish dashboards/alerts for queue age, pending/processing/failed/dead-letter counts, provider health, delivery latency, bounce rate and missed critical-event SLOs.

## Evidence limitations
Static production database and deployed Edge Function source inspection only. No notifications were sent, no worker or RPC was invoked, no provider credentials or Vault secret values were exposed, no webhook delivery was simulated, and no real recipient delivery was tested. A 23-event processed count does not establish customer notification delivery. This audit does not claim the five legacy notifications correspond to completed shipments.
