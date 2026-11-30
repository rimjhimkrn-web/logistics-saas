# KRIM Global Data Architecture & Database Strategy — 1 December 2026

**Status:** Evidence-based target data architecture and audit decision register. Owner review required. This document authorizes no schema or data changes.

## 1. Executive decision

KRIM should retain PostgreSQL/Supabase as its canonical transactional data foundation for now, but it must not treat the current 392-table public schema as a finished, reconciled global data model.

The correct next step is **schema governance and evidence-led consolidation**, not creating another database, mass renaming tables, bulk adding columns, or deleting legacy structures.

Principles:
- One authoritative record per business concept and lifecycle.
- Explicit ownership, organisation membership and authorised cross-party access.
- Shipment and commercial records linked by stable IDs and immutable history.
- Jurisdiction-aware data handling.
- Controlled evolution through reviewed migrations.
- Data minimisation, retention and portability.
- Reconcile before consolidate; preserve historical records.
- Test every security boundary with synthetic identities.

## 2. What the live schema inspection found

Read-only Supabase metadata queries were run on 1 December 2026 against:
- Production project `ebltviniygljwwseplph`.
- Staging project `qrpcivhdxobiaofppbkl`.

| Metadata | Production | Staging |
|---|---:|---:|
| Public base tables | 392 | 392 |
| Public columns | 4,964 | 4,972 |
| Public foreign-key constraints | 547 | 563 |

This is a fresh snapshot and differs from earlier 391-table reports. Counts are metadata only, not a data quality or readiness score.

### Selected structures confirmed in both projects
- `krim_organizations` and `krim_organization_members`: organization and membership foundations.
- `krim_shipments`, `krim_shipment_legs`, `krim_shipment_parties`, `krim_operational_execution_events`: shipment, leg, participant and event concepts.
- `krim_booking_requests`, `krim_booking_request_legs`, `krim_booking_request_events`, `krim_booking_shipment_conversions`: booking lifecycle structures.
- `krim_quotes`, `krim_partner_quotes`, `krim_pricing_rate_cards`: quote and pricing foundations.
- `krim_countries`, `krim_currencies`, `krim_locations`, `krim_markets`: global reference data.
- `krim_partner_capabilities`: partner service/capability representation.
- `krim_documents`, `krim_document_records`, shipment document structures: document/evidence concepts.
- `krim_financial_transactions`, `krim_ledger_transactions`, `krim_ledger_entries`, `krim_financial_accounts`, `krim_ledger_accounts`: finance/accounting-related structures.
- `krim_audit_events`, `krim_events`, `krim_event_deduplication`, dead-letter and webhook event structures.
- `krim_notification_outbox`, `krim_notification_deliveries`, `krim_notification_preferences`, retry events: notification lifecycle foundations.

### Confirmed staging/production schema differences in selected event tables
- `krim_event_workflow_dispatches`: production inspection showed 19 columns; staging showed 22, including retry scheduling/attempt metadata in staging.
- `krim_events`: production inspection showed 17 columns; staging showed 18, including `next_attempt_at` in staging.
- Foreign-key totals differ: 547 production vs 563 staging.
- Public column totals differ by 8.

These examples confirm schema drift. They do not establish which side is correct. A complete object-by-object schema diff is still required.

### Design warnings to investigate, not automatic defects
1. `krim_documents` and `krim_document_records` both represent document-related records. Determine their distinct responsibilities, source-of-truth rules and usage before consolidating.
2. `krim_financial_accounts` and `krim_ledger_accounts`, plus multiple transaction/entry tables, may represent separate operational and accounting concepts—or overlapping legacy designs. Map every writer, reader, RPC, report and trigger before choosing a canonical model.
3. Legacy `shipment_requests` is referenced by `krim_shipments.legacy_shipment_request_id`. Preserve lineage and historical meaning; do not delete or bulk-convert.
4. `krim_organization_members` includes legacy customer and partner references. Treat these as migration bridges until evidence proves they are unused.
5. Some relationships are complex composite or multi-column constraints. Review their exact definitions before modifying them.

No data rows were modified or exported in this inspection.

## 3. Canonical global data domains

The following is the target conceptual model. It is not a proposed one-shot table-creation script. Existing tables should be mapped to these concepts first.

### A. Identity, organizations and access
- Person/auth identity.
- Legal entity and operating organisation.
- Organisation membership, role, permission and invitation.
- Organisation contacts and locations.
- Verification, compliance status, beneficial ownership or representative evidence where lawfully required.
- Tenant-scoped preferences and settings.

**Rule:** users may belong to multiple organisations. A record's owner, active organisation and authorised role must be explicit. Never infer access from email domain, user-supplied metadata or a frontend-selected organisation alone.

### B. Global reference and market data
- Country (ISO 3166), subdivisions and locality.
- Currency (ISO 4217), minor-unit precision and currency status.
- Time zone (IANA), locale and language.
- Units of measure and conversion provenance.
- Ports, airports, terminals, stations, depots and facilities.
- Market, corridor, service cell, route segment and regulatory jurisdiction.
- Reference source, version, last verified date and active state.

Reference data must distinguish a valid geographic location from an activated commercial service. Keep aliases and external provider IDs mapped without making them the canonical identity.

### C. Partner and network capability
- Partner organisation and verification case.
- Service capability, mode, equipment, cargo constraints and service level.
- Coverage by location/corridor/jurisdiction.
- Availability, capacity, effective period and evidence.
- Insurance/licence/permit and expiry/renewal.
- Contract, service terms, pricing authority and performance.

A partner profile alone is not proof of capability. Activation requires independent verification, valid documents, eligible service scope, current capacity, terms and review evidence.

### D. Customer demand and commercial commitment
- Customer organisation and requester.
- Enquiry and booking request.
- Cargo, handling and dangerous/restricted goods declarations.
- Quote, immutable quote version and line items.
- Price basis, currency, validity, surcharge and tax treatment reference.
- Customer acceptance and provider contract/acceptance.
- Commercial commitment and cancellation/amendment history.

The commercial record must state which parties contract with each other. Under KRIM's current India model, provider freight contracts and customer-to-provider payments remain separate from KRIM's own lawful service fees. Do not treat provider freight value as KRIM revenue.

### E. Shipment and multimodal execution
- Shipment as the overarching consignment/job.
- Shipment parties and role (shipper, consignee, payer, notify party, broker, carrier).
- Cargo/package/item and handling requirements.
- One or more ordered shipment legs.
- Origin/destination location and mode per leg.
- Partner assignment and capacity reservation per leg.
- Vehicle/driver association and custody transfer.
- Operational event, milestone, exception, delay and resolution.
- POD, delivery acceptance, claims and return/reverse logistics.

**Key rule:** a multimodal shipment is not a single flat route string. A shipment contains ordered legs, each with its own mode, provider, timing, custody and evidence. Preserve shipment-level and leg-level state distinctly.

### F. Documents and evidence
- Document metadata, category and jurisdiction.
- Owning organisation/person and related shipment/leg/partner.
- Private object-storage reference, checksum, media type and size.
- Issuer, issue/expiry dates and verification state.
- Access classification, consent/legal basis and retention category.
- Review history, version, revocation and audit.

Do not store public file URLs for confidential documents. Store private object references and enforce ownership/relationship checks at every access. Avoid copying the same file into several tables; use metadata links where appropriate.

### G. Finance and commercial accounting
Keep distinct subledgers/record types for:
1. Provider freight transaction (customer-provider).
2. KRIM SaaS subscription/service income.
3. KRIM referral income.
4. KRIM coordination income.
5. KRIM implementation/integration income.
6. Tax, withholding, refunds, credits, disputes and FX.
7. Cash receipt, provider statement and bank reconciliation.

For KRIM accounting, use a controlled double-entry journal with balanced postings, immutable posted entries, correction/reversal records, period close and maker-checker controls. Money is exact numeric/decimal, with explicit transaction currency, base/reporting currency, FX rate/source/time and rounding policy.

Do not assume existing similarly named finance tables are redundant. First map them to business events, accounting meaning, writers, readers and reporting consumers.

### H. Events, notifications and audit
- Domain event with stable ID, schema version, tenant/organisation context, actor, event time and correlation ID.
- Transactional outbox for reliable side effects.
- Delivery attempts per recipient/channel/provider.
- Idempotency/deduplication and bounded retry.
- Dead-letter queue and operator recovery.
- Immutable audit history for privileged and material actions.

Essential service, safety and security notifications must not be disabled by marketing preferences. Marketing consent must be separate, recorded and revocable. Preserve delivery state, retry history and failure reason.

### I. Analytics and AI data
- Tenant-safe facts and dimensions.
- Metric definitions and versioning.
- Source lineage and event time.
- Data quality and freshness indicators.
- Purpose, lawful basis, retention and aggregation controls.
- Model/version/evaluation and human approval records where AI is used.

Do not expose one customer's or partner's confidential data through another tenant's analytics. Do not sell or train on customer data without lawful rights and contractual permission.

## 4. Relationship model and data ownership

Conceptual high-level relationships:

```
Auth User
   | many-to-many
Organisation Membership ---- Organisation ---- Legal/Jurisdiction profile
                                  |
                 -------------------------------------
                 |                 |                 |
             Customer           Partner          Warehouse/Enterprise
                 |                 |
             Booking Request   Capability + Coverage + Capacity
                 |
             Quote / Commercial Acceptance
                 |
              Shipment
                 |
       Shipment Parties + Cargo
                 |
          Ordered Shipment Legs
                 |
       Assignment / Reservation
                 |
       Operational Events / Custody
                 |
          POD / Documents / Claims

Shipment / Contract / SaaS Product
                 |
         Finance Source Event
                 |
       KRIM Fee or Provider Obligation
                 |
      Journal / Ledger / Reconciliation
```

Rules:
- Every tenant-owned row must have an explicit tenant/organisation ownership path.
- Shared cross-party shipment access must be relationship-based and scoped to the relevant shipment/leg, role and time period.
- A partner must not gain access to all customer records because it is assigned to one shipment.
- Driver access is limited to their active assignment and necessary information.
- Warehouse access is limited to assigned facility, inventory and handling work.
- Admin access is privileged, reasoned and audited.
- Public tracking uses an unguessable, revocable token and a minimal public projection, never the underlying full shipment record.

## 5. Global data standards

### Identifiers
- Stable internal primary keys.
- Public references that do not expose sequential internal IDs where that creates enumeration risk.
- Explicit external-provider identifier mapping by provider and environment.
- Unique constraints for idempotency keys within a documented scope.
- Avoid using mutable names, phone numbers, email addresses or external references as primary keys.

### Time
- Store event instants as UTC `timestamptz`.
- Preserve relevant IANA timezone and source-local date/time for schedules and legal/business deadlines.
- Handle daylight-saving transitions and ambiguous/nonexistent local times.
- Distinguish planned, estimated, actual, recorded and provider-received timestamps.
- Do not silently convert a date-only legal expiry into a UTC instant without jurisdictional rules.

### Money and quantities
- Use `numeric`/decimal, never floating point for money.
- Store ISO currency code on every amount.
- Apply currency-specific minor-unit precision and explicit rounding rules.
- Preserve source amount, FX rate, rate source/time and reporting/base amount.
- Use dimensional units for weight, volume, distance, count and capacity; record unit with value.
- Validate conversions and avoid assuming all weight/volume units are interchangeable.

### Geography and addresses
- Store country and subdivision references separately from free-text address lines.
- Preserve original user/provider address and normalized representation with provenance.
- Latitude/longitude must include coordinate reference assumptions and validation.
- Store timezone for operational location; do not infer solely from server region.
- Support country-specific postal and address formats.

### Data quality
- Required/optional fields defined by workflow and jurisdiction.
- Controlled vocabularies for states and types, with compatibility mapping for legacy values.
- Referential integrity and scoped uniqueness.
- Detect orphaned, duplicate, stale and contradictory records.
- Preserve provenance and correction history.
- No invented transport mode, capacity, verification, quote, delivery or financial status.

## 6. Security, privacy and tenant isolation

- RLS enabled on exposed schemas, with policies designed per table and role.
- Authorization predicates must check actual membership, ownership and relationship—not merely signed-in status.
- UPDATE policies require safe old-row and new-row checks.
- Never use mutable user metadata for authorization.
- SECURITY DEFINER functions are privileged code; inspect grants, identity checks, safe search_path and bypass behavior.
- Views and RPCs must be checked for RLS bypass or data leakage.
- Private document buckets must be tested for cross-tenant read/write/delete isolation.
- Service-role and provider secrets remain server-side.
- Public API responses and logs must be data-minimised and redacted.
- Provide access export, correction, retention and deletion workflows subject to legal holds and applicable law.
- Cross-border data transfer, residency and processor terms require per-market legal review.

Previous audit snapshot found 24 public tables without policies in each project. Reclassify each table by exposure and intended role; do not blindly add a generic policy or expose it.

## 7. Schema governance and consolidation rules

### No mass rebuild
392 tables does not mean 392 features are production-ready, nor does it justify a new schema from scratch. Existing objects may include active foundations, legacy compatibility, experiments and internal control structures.

For every table/function/view/trigger:
1. Record purpose and domain owner.
2. Identify readers, writers, RPCs, triggers, edge functions, scheduled jobs and reports.
3. Identify foreign keys, policies, grants, indexes and storage dependencies.
4. Determine production/staging usage and data volume/quality.
5. Classify: canonical, supporting, legacy bridge, duplicate candidate, experimental, deprecated or unknown.
6. Define a migration/compatibility plan if change is justified.
7. Add tests and observability.
8. Deprecate only after usage is zero or safely migrated and owner approval is recorded.

### Migration governance
- Production/staging migration histories were previously found to be completely divergent: 561 vs 163 migration records, zero shared version identifiers in that snapshot.
- Current table/column/FK metadata also differs.
- Do not run a blind `db push`, reset, rebase, history rewrite or bulk migration.
- Produce a full schema-only diff, object dependency graph and migration ledger map.
- Back up and restore-test before any structural change.
- Rehearse on a controlled disposable environment; staging itself is not safe to overwrite until its role and data are understood.
- Use small, reversible, reviewed migrations; separate schema changes from data backfills.
- For large backfills use resumable batches, checkpoints, verification and rollback/forward-repair plan.
- Do not perform destructive changes without explicit owner approval.

## 8. Data lifecycle and retention

For each data class define:
- Purpose and lawful basis.
- Data owner/controller and processor roles.
- Collection source and consent/notice where required.
- Access roles and external recipients.
- Retention trigger and duration.
- Legal hold and dispute preservation.
- Deletion/anonymisation method and downstream propagation.
- Export format and fulfilment process.
- Backup expiry behavior.

Potential classes: public reference data, account identity, business verification, shipment/cargo, location/GPS, customs/trade documents, finance/tax, communications, support, analytics and AI traces.

Do not store precise driver location indefinitely by default. Collect location only when necessary, with clear purpose, consent/legal basis, access, retention and device controls.

## 9. Data reliability, backup and disaster recovery

A healthy database or enabled backup setting is not proof of recoverability.

Before live operational dependence:
1. Document backup and point-in-time recovery plan for each project.
2. Confirm retention, encryption and access.
3. Include storage objects, metadata, secrets/config references and edge-function source in recovery planning.
4. Restore into an isolated project.
5. Verify referential integrity, representative business journeys and file checksums.
6. Measure recovery time and data-loss window.
7. Define business-approved RPO and RTO.
8. Test incident communication and controlled failover/rollback.
9. Repeat periodically.

Never copy real production personal or commercial data into staging without a lawful, minimised, protected process. Prefer synthetic test data.

## 10. Data architecture acceptance tests

### Identity and tenant
- A user in two organisations sees only the active authorised organisation's data.
- Membership suspension/revocation removes access within the defined security window.
- A partner assigned to one shipment cannot query unrelated customer shipments.
- A driver sees only their current/authorised assignment details.
- Warehouse staff cannot cross facility boundaries.
- Admin actions require approved role/MFA and create audit evidence.

### Shipment and event consistency
- One booking conversion cannot create duplicate shipments under retries.
- Shipment legs are ordered, linked to one shipment and use valid locations/modes.
- Leg assignment and capacity reservation are atomic and cannot double-book.
- Duplicate/out-of-order provider events do not corrupt state.
- Custody transfer requires valid releasing/receiving parties and evidence.
- POD cannot be attached to a different shipment or leg.
- Corrections preserve history.

### Finance
- Every posted journal balances by currency/base-currency rules.
- Duplicate webhook/provider references do not duplicate financial postings.
- Provider freight, KRIM service fee and SaaS revenue remain distinct.
- Reversal/correction preserves the original posting.
- Reconciliation identifies missing, duplicate, mismatched and stale records.
- No freight collection or partner settlement is enabled under the current model.

### Globalisation
- Multiple currencies and precision behave correctly.
- Local schedule conversions survive daylight-saving changes.
- Country-specific required documents and fields are applied only to the relevant jurisdiction.
- Inactive market/corridor cannot be offered as live service.
- Locale changes do not change stored monetary or shipment facts.

### Documents and notifications
- Cross-tenant document access fails.
- Expired/revoked document state is respected.
- Essential notifications remain enabled.
- Marketing preference does not suppress operational/security notices.
- Delivery retry, dead-letter and manual replay are auditable.

## 11. Prioritised data backlog

| Priority | Work | Acceptance evidence |
|---|---|---|
| P0 | Full production/staging schema diff | Machine-readable table/column/constraint/index/policy/function/view diff |
| P0 | Migration history reconciliation plan | Version mapping, dependency map, backup/restore and owner-approved plan |
| P0 | Canonical ownership map | Table-by-table owner, tenant key, sensitivity, access path and lifecycle |
| P0 | Legacy and duplicate-candidate inventory | Usage map for documents, finance, shipment requests and membership bridges |
| P1 | Cross-tenant security test matrix | Synthetic customer/partner/driver/warehouse/admin identities pass negative tests |
| P1 | Shipment/booking event integrity | Idempotency, concurrency, sequence, recovery and custody tests |
| P1 | Finance source-to-ledger map | Provider vs KRIM revenue separation, balanced journals and reconciliation |
| P1 | Document data lifecycle | Private storage isolation, retention, expiry, export and audit |
| P2 | Reference-data quality | Country/currency/timezone/location source, freshness and uniqueness |
| P2 | Performance baseline | Slow query, FK index, row growth, connection and partitioning evidence |
| P2 | Data catalog and contracts | Versioned definitions and owners for critical tables/events |
| P2 | Analytics/AI governance | Tenant-safe data products, lineage, retention and evaluation |

## 12. Explicit no-change statement

This work was a read-only metadata inspection plus architecture documentation. No SQL writes, DDL, data backfills, RLS changes, function changes, auth/storage changes, secrets, payment settings or deployment actions were performed.

The counts and selected structures in this document are a 1 December 2026 audit snapshot. The full schema, all policies, all dependencies, all data quality, all storage objects and runtime access paths have not yet been exhaustively validated.

**Permanent data principle:** every important KRIM record must have a clear owner, purpose, source, lifecycle, access rule, history and recovery path. Global scale must not come at the expense of trust.
