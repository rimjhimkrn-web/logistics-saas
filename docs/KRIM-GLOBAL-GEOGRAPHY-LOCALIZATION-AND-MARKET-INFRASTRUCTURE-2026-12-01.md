# KRIM Global Geography, Localisation & Market Infrastructure — 1 December 2026

**Status:** Evidence-based architecture and market-readiness decision register. Documentation only; owner review required. No reference data, market status, activation control, route, locale or production setting was changed.

## 1. Executive decision

KRIM must be global in its data model and user experience from Day One, but it must activate commercial operations country by country, service by service and corridor by corridor only after evidence-based approval.

Keep the existing geography/localisation/market-control structures. The priority is to validate their source data, close staging parity gaps, and connect UI/API behavior to one fail-closed activation decision. Do not bulk-activate markets because country, locale or corridor records exist.

**Two independent states must never be confused:**
- **Global design coverage:** KRIM can represent a country, language, currency, timezone, location, route or jurisdiction.
- **Operational activation:** KRIM is legally, commercially and operationally approved to offer a named service in a defined market/corridor.

A country listed in a reference table is not a service promise.

## 2. Fresh read-only data inspection (1 December 2026)

Read-only counts and selected records were inspected in:
- Production: `ebltviniygljwwseplph`.
- Staging: `qrpcivhdxobiaofppbkl`.

| Geography/localisation object | Production rows | Staging rows |
|---|---:|---:|
| `krim_markets` | 6 | 0 |
| `krim_languages` | 184 | 0 |
| `krim_locales` | 257 | 0 |
| `krim_locations` | 32 | 0 |
| `krim_country_localization` | 6 | 0 |
| `krim_country_time_zones` | 423 | 0 |
| `krim_country_currency_references` | 253 | 0 |
| `krim_country_operating_packs` | 249 | 246 |
| `krim_unit_systems` | 2 | 0 |
| `krim_network_corridors` | 7 | 0 |

These are row counts only. They do not prove correctness, freshness, coverage, translation completeness or runtime use.

### Current market records
Production contains six market records:
- IN — India (INR, Asia/Kolkata)
- AE — United Arab Emirates (AED, Asia/Dubai)
- SG — Singapore (SGD, Asia/Singapore)
- GB — United Kingdom (GBP, Europe/London)
- DE — Germany (EUR, Europe/Berlin)
- US — United States (USD, America/New_York)

The market rows have `is_active=true` and `status=active`. However, the separate `krim_market_activation_controls` records show **operational_status=blocked for all six**, with fail-closed notes stating that no operational activation evidence has been approved. All inspected readiness assessments are pending (22 for market 1, 12 for each of markets 2–6).

**Interpretation:** these six rows are market configuration/reference records, not permission to transact or advertise service availability. The activation control is the operational gate and must be enforced server-side. Do not change it without approved evidence.

### Language and locale state
- `krim_languages` contains 184 rows; only English (`en`) and Hindi (`hi`) were returned as active.
- `krim_locales` contains 257 rows; seven active locales were returned: `en-AE`, `en-DE`, `en-GB`, `en-IN`, `en-SG`, `en-US`, and `hi-IN`.
- Two unit systems exist in production: Metric (km/kg/m³/°C) and US customary (mi/lb/ft³/°F).
- Production has 32 locations and 7 network corridor records.

The number of rows does not prove translated UI coverage. Locale records may be metadata without complete, reviewed translations.

### Staging parity finding
Most of the geography/localisation reference tables above are empty in staging, although production has populated data. The country operating pack counts also differ (249 vs 246). This is a significant staging-readiness and reproducibility gap.

Do not copy production data wholesale to staging. Build an approved, sanitised, versioned reference-data seed process, identify authoritative sources, and test it in a disposable environment before staging import.

## 3. Canonical global reference architecture

Use stable reference datasets and versioned provenance for:

### Country, territory and subdivision
- ISO 3166-1 alpha-2/alpha-3 country and territory codes.
- ISO 3166-2 subdivisions where applicable.
- Explicit jurisdiction classification and operational eligibility.
- Historical aliases and code changes with effective dates.
- Distinguish sovereign country, territory, customs territory and service market where necessary.

Do not assume one country equals one customs, tax, payment or regulatory jurisdiction.

### Language and locale
- BCP 47 language/locale tags.
- IANA language/locale conventions and directionality (LTR/RTL).
- Translation keys independent of page routes.
- Versioned translation catalogues with source, reviewer and completeness.
- Locale-specific date, time, number, decimal/group separator, pluralisation, address and phone presentation.
- Fallback chain: user preference → organisation preference → market default → platform default.
- Never silently overwrite user choice when changing market.

Language and locale are distinct: one language can have many regional locales, and one country can use multiple languages.

### Currency and money
- ISO 4217 currency codes and currency-specific minor-unit precision.
- Separate transaction currency, invoice currency, settlement currency and reporting currency.
- Preserve original amounts and FX provenance (source, timestamp, rate type, precision and rounding).
- Version FX rates; never overwrite historical rates used in quotes or accounting.
- Use exact decimal/numeric arithmetic for money.
- A country default currency is a display/input default, not a restriction on all legitimate cross-border transactions.

### Time and calendars
- IANA timezone identifiers, not fixed UTC offsets.
- Store event instants as UTC `timestamptz`.
- Preserve local timezone and source-local time for appointments, cutoffs and legal deadlines.
- Use explicit daylight-saving-aware conversion.
- Distinguish date-only values (e.g. legal expiry date) from instants.
- Model business calendars, public holidays, working days and cutoff times by jurisdiction/provider.
- Avoid assuming a country has one timezone or one business calendar.

### Units and measurements
- Support metric and US customary/imperial as required.
- Persist value plus unit code; never store a unitless weight/distance/volume.
- Preserve original submitted value and normalized calculation value where conversion matters.
- Define rounding/tolerance per cargo and operational use case.
- Support temperature, dimensions, volume, mass, distance, capacity and count.
- Keep dangerous-goods and regulated cargo classifications distinct from measurement units.

### Address and geospatial data
- Structured country/subdivision/postal/locality/address components with country-specific validation.
- Preserve the original entered/provider address and a normalized form with provenance.
- Support addresses without postal codes and countries with nonstandard addressing.
- Geospatial coordinates with explicit coordinate reference system (normally WGS 84) and validation.
- Store timezone at the actual facility/location level, not solely at country or database region.
- Separate customer address, legal registered address, pickup/delivery point, facility, port, airport and customs border point.
- Treat geocoding/routing results as provider data with licence, accuracy and timestamp.

## 4. Geography hierarchy and logistics network

Conceptual hierarchy:

```
World
  └─ Country / Territory / Customs or Regulatory Jurisdiction
       └─ State / Province / Subdivision
            └─ City / Locality / Postal Area
                 └─ Operational Location / Facility / Port / Airport
                      └─ Service Area / Corridor / Route Segment
                           └─ Shipment Leg (mode + provider + schedule)
```

This is not always a strict parent-child tree. A logistics facility may serve multiple cities; a customs territory may span borders; a route may traverse multiple countries and modes. Use explicit relationship records and effective dates rather than overloading a single parent ID.

### Corridor definition
A corridor must identify:
- Origin and destination locations/countries.
- Ordered route segments and border crossings where relevant.
- Transport mode per leg (road, rail, air, ocean, inland waterway or multimodal).
- Required providers and verified service capabilities.
- Customs, permits, sanctions and restricted-cargo controls.
- Capacity, operating calendars and cutoff times.
- Pricing validity, service terms, insurance and exception handling.
- Evidence source, reviewer, review date and expiry.

A corridor record is not proof of capacity or service availability.

## 5. Market activation model

Use explicit lifecycle states, with fail-closed behavior:
1. Researching
2. Preparing
3. Pilot-ready
4. Active
5. Paused / Suspended
6. Retired

Each market/service/corridor activation must have a versioned evidence pack. Required gates include:

### A. Legal and entity
- Legal entity and authority to operate.
- Local registrations, tax status and required licences.
- Contracting model and consumer/business terms.
- Privacy, data transfer and record-retention obligations.
- Customs, trade, sanctions and restricted-goods requirements.
- Local legal/tax review and named accountable owner.

### B. Commercial and finance
- Approved service scope and price version.
- Currency, invoicing, tax and FX treatment.
- Bank/payment-provider eligibility and permitted funds flow.
- Clear separation of provider freight and KRIM fees.
- Insurance and liability allocation.
- Refund, dispute, claims and reconciliation process.

For India's current initial model, customer and provider contract and pay each other directly; KRIM does not collect/hold/settle freight funds. Any separate KRIM referral, coordination or SaaS fee needs specific CA/legal approval. Do not activate freight collection or partner settlement through KRIM.

### C. Network and operations
- Independently verified partners and licences.
- Named operational owner and support coverage.
- Actual service capacity and coverage.
- Tested quote/booking/assignment/execution workflow.
- Shipment exception, claims and emergency procedures.
- Verified documents, service levels and customer communication.
- Tested notifications and incident escalation.

### D. Technology and security
- Market/locale configuration and translations.
- Data protection and access controls.
- Payment and provider integrations approved for that market.
- Monitoring, logs and incident response.
- Tested route/service availability enforcement.
- Data residency and cross-border transfer review where required.

### E. Approval and monitoring
- Evidence attached to specific requirement and service scope.
- Reviewer identity and approval timestamp.
- Effective/expiry dates and next review.
- Two-person approval for high-risk changes.
- Auditable activation event and immutable gate snapshot.
- Automatic pause or manual suspension when critical evidence expires or a provider becomes unavailable.

A global market must never activate merely because a country pack, market row, currency or locale exists.

## 6. Translation and international content operations

- Maintain source strings in a central catalogue; do not translate text ad hoc in every page.
- Assign translation keys and stable IDs; avoid using displayed English copy as the key.
- Use professional review for legal, customs, safety, financial and contract language.
- Machine translation may draft low-risk content but must be reviewed before release.
- Track translation status: missing → draft → reviewed → approved → published → retired.
- Test layout expansion, text wrapping, fonts, numerals, RTL and mixed-script addresses.
- Include locale in support content and notifications.
- Keep legally controlling contract language explicitly identified for each market.

No translation should imply a service is available or a legal statement is approved when it is not.

## 7. Currency, FX and pricing controls

- Quotes are immutable versions with currency and validity period.
- Price components and surcharges retain source and approval.
- FX conversion for display is indicative unless contractually fixed.
- Contractual currency and invoice currency must be explicit.
- Preserve FX rate source/time and rounding.
- Never convert historical booked values using today's rate.
- Avoid dynamic pricing commitments without approved cost, provider capacity and market/legal rules.
- Report provider freight, KRIM service fee, taxes, and accounting revenue separately.

## 8. Global routing and service availability

- Route planning is an adapter-based capability; no single maps provider should become the canonical logistics record.
- Keep provider route estimates separate from booked/contracted route and actual movement.
- Store route provider, query time, map/routing version where available, distance, duration, toll/permit assumptions and confidence.
- Support multimodal legs and transfer nodes.
- Validate border/customs requirements for each leg and cargo class.
- Show estimated vs confirmed capacity distinctly.
- Show planned, estimated and actual arrival separately.
- Do not display “available”, “bookable”, “verified” or “live tracking” unless the relevant source and workflow have passed tests.

## 9. Global privacy and regulatory boundaries

For each jurisdiction and data category define:
- Controller/processor roles and legal basis.
- Personal data categories and purpose.
- Consent/notice where required.
- Data residency and cross-border transfer requirements.
- Retention, deletion, export and legal hold.
- Local identity, customs, tax and trade requirements.
- Sanctions/export-control screening obligations.
- Security incident and breach-notification process.
- Vendor contracts, subprocessors and audit rights.

Do not assume the same privacy or trade rules apply across India, UAE, Singapore, UK, EU, US or any other market. The market pack needs source references, effective dates, reviewer and expiry. Legal professionals in the relevant jurisdiction must validate legal interpretation.

## 10. Global readiness testing

### Reference data
- Country codes and aliases are valid and versioned.
- Every active currency code is ISO 4217 and uses correct precision.
- Locale tags are valid BCP 47 tags.
- Timezone names are valid IANA identifiers.
- Address validation is country-aware.
- Units preserve value and unit through quote, shipment, warehouse and invoice.
- Source updates do not silently rewrite historic transactions.

### User experience
- Switch language/locale without losing workflow state.
- Date/time/number/currency display correctly for locale.
- RTL and long translated text render correctly.
- Local address and phone formats validate appropriately.
- Accessible language selector and fallback behavior.
- Notification templates use recipient locale and required legal language.

### Logistics and market
- Multi-country, multi-timezone, multi-currency shipment legs.
- Border crossing and customs compliance checks.
- Provider capability and capacity verified per leg.
- Inactive market/corridor/service cannot be quoted or booked as live.
- Expired licence, insurance or country requirement blocks affected service.
- Pausing a market prevents new commitments without corrupting existing shipments.
- Existing shipments retain historical locale, currency, quote and route facts.

### Activation and resilience
- Missing evidence fails closed.
- Expired approval triggers review/hold according to policy.
- Concurrent activation requests cannot bypass dual approval.
- Audit event captures actor, rationale, evidence snapshot and effective date.
- Staging preview never changes production market status.

## 11. Priority implementation backlog

| Priority | Work | Acceptance evidence |
|---|---|---|
| P0 | Explain and enforce market state precedence | Server-side test proves blocked control overrides active-looking market row |
| P0 | Restore staging reference-data parity safely | Versioned synthetic/reference seed; no production PII; counts and checksums reconciled |
| P0 | Audit country/jurisdiction master source | Source, code, territory/jurisdiction semantics, revision and owner |
| P0 | Audit all six market readiness assessments | Evidence, reviewer, expiry and missing-gate report |
| P1 | Verify country/timezone/currency mappings | Referential integrity, IANA/ISO validation, no conflicting defaults |
| P1 | Audit translation completeness | Key coverage by locale, reviewed/legal translation status and visual tests |
| P1 | Structured address and facility model | Country-specific validation and timezone accuracy |
| P1 | Corridor/service activation evidence | Per-leg provider, capacity, pricing, legal, insurance and operations approval |
| P2 | Business calendars and cutoffs | Holidays, DST, provider operating windows and test cases |
| P2 | Routing/map provider adapter | Licence, cost, quality, fallback and test evidence |
| P2 | FX source and historical pricing | Versioned rates, source/time, precision and accounting tests |
| P2 | Global privacy/data residency register | Jurisdiction review and vendor/transfer evidence |

## 12. Immediate recommendation

Do not add more country or market records yet. First:
1. Confirm the canonical country/jurisdiction master and reference sources.
2. Reconcile production/staging schema and reference-data seeding strategy.
3. Review the six existing market records and their pending readiness assessments.
4. Verify that all public discovery, quote and booking journeys consult the fail-closed activation control server-side.
5. Build and test one India pilot service/corridor only after provider, legal, commercial and operational evidence is approved.

This is safer and faster than pretending all 249 country operating packs are launch-ready.

## 13. Explicit no-change statement

This package used read-only SQL metadata/counts and selected reference/market records from production and staging, plus architecture documentation.

No reference data, rows, market statuses, activation controls, readiness assessments, corridors, routes, locales, translations, secrets, payments, database schema or deployments were changed.

**Permanent global principle:** every country can be represented, every language can be supported, every currency can be understood and every corridor can be modelled—but only evidence-approved services can be offered.
