# KRIM Global Warehouse, Inventory, Fulfilment & Customs Operations
**Package V — 1 December 2026**

Status: global architecture and implementation proposal. This document does not assert that KRIM currently operates warehouses, owns inventory, acts as a customs broker, has customs-system integrations, or has active fulfilment facilities.

## 1. Purpose and operating model

Package V defines how KRIM can coordinate warehouse, inventory, cargo handling, fulfilment, trade documentation and customs-related workflows across countries and transport modes.

KRIM is designed as a global logistics operating system, marketplace and partner network—not automatically as a warehouse operator, inventory owner, freight carrier, customs broker, importer of record, exporter of record or licensed trade representative. The legal and contractual role must be explicit for every service and jurisdiction.

The operating model is partner-led:
- A warehouse, fulfilment provider, customs broker or other qualified provider performs the regulated/physical service under its own approved scope and contract.
- The customer and provider contract directly where that is the approved model.
- KRIM supplies software, discovery, coordination and permitted referral/technology services.
- KRIM does not take custody, title, customs representation or responsibility for cargo merely because a workflow appears in the platform.
- Any future KRIM-operated or principal service requires separate legal, insurance, tax, licensing, operational and financial approval.

Global product architecture is required from Day One. Country, facility, commodity and service activation must remain gated by local evidence.

## 2. Core principles

1. **Custody is explicit:** record who physically holds cargo, when custody changes and what evidence supports it.
2. **Inventory ownership is explicit:** distinguish owner, depositor, warehouse operator, consignee and system custodian.
3. **No phantom stock:** every quantity has a source, unit, location, status and reconciliation history.
4. **No silent adjustment:** inventory changes require authorised reason codes and audit.
5. **Lot/serial/expiry discipline:** track only the dimensions required by product, law, customer contract and risk.
6. **Document provenance:** identify issuer, signer, version, status, source and verification result.
7. **Customs authority:** only authorised parties and sources may submit, amend or confirm declarations and releases.
8. **No compliance guarantees:** KRIM software can organise evidence and workflow but cannot promise customs clearance or legal compliance.
9. **Separation of roles:** software provider, marketplace, warehouse operator, customs broker, carrier and importer/exporter roles are not interchangeable.
10. **Global localism:** local law, language, time, currency, units, tax, data residency and document requirements are configured per jurisdiction.
11. **Security and privacy:** cargo, commercial, identity, facility and customs records are confidential and access-scoped.
12. **Human control:** high-risk inventory, customs, dangerous goods and release decisions require authorised human action.

## 3. Warehouse and fulfilment service taxonomy

Model providers and facilities with structured capabilities rather than a generic warehouse label.

### Facility types
- General storage warehouse.
- Distribution centre.
- Fulfilment centre.
- Cross-dock and consolidation/deconsolidation facility.
- Bonded warehouse or customs-controlled facility, only where appropriately licensed.
- Cold chain / temperature-controlled facility.
- Hazardous goods facility, only for authorised classes and permits.
- Container freight station, inland container depot or terminal.
- E-commerce returns and reverse-logistics centre.
- Secure/high-value cargo facility.
- Project cargo, oversized or heavy-lift staging area.

### Capability dimensions
- Country, jurisdiction, address, geospatial point and facility timezone.
- Facility legal operator and ownership/lease authority.
- Facility type, operating hours, holiday calendar and appointment rules.
- Storage modes, temperature/humidity bands and monitoring evidence.
- Cargo classes, prohibited goods and conditional acceptance.
- Handling equipment, dock/door dimensions, floor loading and lift capacity.
- Pallet, carton, container, bulk, loose cargo and unitisation support.
- Inbound, put-away, storage, picking, packing, labelling, kitting, cross-dock and outbound services.
- Returns, inspection, quarantine, rework and disposal capabilities.
- Security, access control, CCTV policy and incident response.
- Certifications, licences, fire/safety evidence and insurance.
- Capacity by zone, slot, handling unit, time window and service.
- WMS/ERP/API/EDI support and event quality.
- Labour/operating constraints and service-level commitments.

A facility capability is not verified merely because a partner checks a box. Require evidence, expiry dates, scope, issuing authority and revalidation.

## 4. Facility and provider lifecycle

Recommended lifecycle:
Discovered → Contacted → Application → Legal entity review → Facility authority review → Capability evidence → Safety/security review → Insurance review → Data/privacy review → Commercial review → Technical validation → Conditional pilot → Verified → Contracted → Active → Restricted/Suspended → Expired/Offboarded.

Facility-level approval is distinct from organisation-level approval. One provider may operate multiple facilities with different capabilities, licences, capacity and risk status.

Controls:
- Verify legal operator and authority to provide the service.
- Validate facility address and existence using appropriate evidence.
- Review licences, fire/safety, insurance and any regulated facility status.
- Verify temperature monitoring/calibration where applicable.
- Validate cargo acceptance matrix and prohibited/conditional categories.
- Inspect operating procedures and emergency contacts.
- Confirm subcontractors and third-party access.
- Define audit rights, service levels, liability, claims and dispute process.
- Reverify evidence at expiry and after material changes.
- Suspend affected capability/facility, not necessarily the whole provider, where appropriate.

## 5. Inventory model and ownership boundaries

Inventory is not equivalent to shipment quantity or warehouse capacity.

### Core concepts
- **Inventory owner:** party with title or contractual ownership.
- **Depositor/customer:** party placing goods into storage.
- **Warehouse operator:** party physically storing/handling goods.
- **Consignee/beneficiary:** intended recipient.
- **System custodian:** party responsible for maintaining the inventory record.
- **Handling unit:** pallet, carton, tote, container, bundle or other traceable unit.
- **SKU/product:** customer-defined item identity.
- **Lot/batch:** traceable production or supplier grouping.
- **Serial number:** individually identified unit.
- **Inventory status:** available, allocated, reserved, picked, packed, in transit, quarantine, damaged, expired, blocked, returned or disposed.

### Quantity dimensions
- Physical on-hand.
- Available-to-promise.
- Reserved/allocated.
- Picked/packed.
- Inbound expected.
- In-transit.
- Quarantined/blocked.
- Damaged/expired.
- Consigned/third-party-owned.
- Counted vs system quantity.

Never merge physical stock, available stock, expected inbound and in-transit quantities into one number.

### Inventory ledger
Use an auditable movement ledger:
- Receipt.
- Put-away / bin transfer.
- Reservation / allocation.
- Pick.
- Pack / unitise.
- Dispatch.
- Transfer / custody handoff.
- Count adjustment.
- Damage / quarantine.
- Return / restock.
- Expiry / disposal.
- Ownership or consignment change where contractually valid.

Each movement has unique ID, item/lot/serial, quantity and unit, from/to location, source document, reason, actor/system, event time, received time, authorisation and reversal/correction reference.

Do not mutate posted movements in place. Corrections use compensating/reversal records with audit trail.

## 6. Warehouse execution workflows

### Inbound receiving
1. Appointment/advance shipment notice (ASN) or expected receipt created.
2. Supplier/shipper, PO/order, shipment and reference reconciled.
3. Vehicle/driver and arrival appointment checked.
4. Seal/container condition recorded where applicable.
5. Unloading and count/scan performed.
6. Damage, shortage, overage, temperature or seal exception recorded with evidence.
7. Product identity, lot/serial, expiry and unit of measure validated.
8. Goods assigned to receiving/quarantine/put-away status.
9. Receiving party confirms quantity and discrepancy.
10. Receipt posted to inventory ledger only after required controls.

### Put-away and storage
- Recommend bin/zone only within facility rules and compatibility.
- Respect temperature, hazardous segregation, food/pharma rules and security.
- Record movement from receiving to storage location.
- Enforce capacity and slot constraints.
- Monitor dwell, environmental excursion and access.
- Prevent unapproved commingling or ownership mixing.

### Order fulfilment
1. Order and customer authority validated.
2. Stock availability calculated from eligible inventory only.
3. Allocation/reservation made atomically.
4. Pick wave/task generated.
5. Picker scans item/location and confirms quantity.
6. Exceptions route to review; substitutions require customer approval.
7. Pack, weigh, measure and label.
8. Generate packing list and required shipping documents from verified data.
9. Dispatch manifest and handover evidence recorded.
10. Shipment execution continues through Package T; tracking through Package U.

### Returns and reverse logistics
- Return authorisation and reason.
- Identity and order match.
- Receipt and condition assessment.
- Quarantine pending inspection where required.
- Restock, refurbish, return to supplier, recycle or dispose under approved instruction.
- Refund/credit decisions remain with authorised merchant/provider systems and finance controls.
- Preserve chain of custody and evidence.

### Cross-dock and consolidation
- Link inbound handling units to outbound consignments.
- Record sort, consolidation, deconsolidation and relabelling.
- Preserve original item/lot provenance and owner.
- Reconcile counts at each transfer.
- Avoid implying storage when cargo remains in transit/temporary custody.

## 7. Capacity, slots and warehouse planning

Capacity must be time- and unit-specific:
- Facility nominal capacity.
- Usable capacity by zone and storage type.
- Available capacity by date/time.
- Slot/appointment capacity.
- Labour/equipment capacity.
- Receiving and dispatch throughput.
- Temperature-controlled capacity.
- Hazardous/special cargo capacity.

States: indicative → declared → checked → held → committed → consumed → released/expired/cancelled.

Rules:
- Capacity belongs to the facility operator.
- Do not double-count capacity across marketplaces or subcontractors.
- A quote is not a capacity reservation.
- A reservation expires unless confirmed under agreed rules.
- Recheck capacity before booking/dispatch.
- Capacity data must include timestamp, unit, source and confidence.
- Customer-facing availability should distinguish indicative from confirmed.

## 8. Warehouse management system (WMS) architecture

KRIM should initially integrate with existing provider WMS platforms rather than recreate every warehouse function.

### Integration domains
- Facility and zone master data.
- SKU/product and unit-of-measure mapping.
- ASN/inbound appointment.
- Receipt and discrepancy.
- Inventory availability and reservation.
- Pick/pack/ship status.
- Handling-unit and barcode/label identifiers.
- Stock movement and cycle count.
- Returns and disposition.
- POD/custody handoff.
- Billing/service activity where authorised.

### Integration methods
- Versioned REST APIs and webhooks.
- EDI standards where provider/customer requires them.
- Secure file exchange only as controlled fallback.
- Barcode/QR/RFID and mobile scan adapters.
- Event polling with cursor/checkpoint when webhooks unavailable.

Controls: authentication, tenant mapping, source identity, schema version, idempotency, replay defence, retries, reconciliation, dead-letter recovery, rate limits and audit. A failed WMS integration must not silently mark goods received or dispatched.

## 9. Warehouse safety, quality and regulated goods

Maintain facility and cargo acceptance matrix:
- General cargo.
- Food and perishables.
- Pharmaceuticals/medical products.
- Temperature-controlled products.
- Dangerous goods/hazardous materials.
- Batteries and regulated electronics.
- High-value/secure cargo.
- Oversized/project cargo.
- Live animals or other specially regulated goods only if legal, qualified and insured.

For regulated cargo, require relevant licences, trained staff, packaging, segregation, labelling, emergency plans, environmental controls and route/facility permissions. If evidence is absent or expired, block the capability.

Do not let AI classify a regulated cargo as safe for storage or transport without authoritative data and human validation. Prohibited goods remain prohibited even if a provider accepts a booking request.

## 10. Customs and cross-border trade operations

KRIM should coordinate documentation and status, not represent itself as a customs authority or broker unless it separately obtains all required licences and approvals.

### Parties and roles
- Exporter / seller.
- Importer / buyer.
- Exporter of record and importer of record where applicable.
- Declarant.
- Licensed customs broker/agent.
- Freight forwarder and carrier.
- Customs authority.
- Bonded facility/terminal.
- Consignee and notify party.

The actual legal roles differ by jurisdiction and transaction. Record the party's declared role, authority evidence and jurisdiction. Do not infer importer/exporter-of-record status from a customer profile.

### Trade and customs workflow
1. Identify origin, destination, transit countries and applicable customs territory.
2. Identify parties, roles, registration identifiers and broker authority.
3. Capture goods description, composition, intended use and country of origin.
4. Capture HS classification supplied/validated by competent party.
5. Capture customs value, currency, valuation basis and supporting evidence.
6. Capture quantity, unit, weights, package count and marks.
7. Record Incoterms® rule and named place/version when agreed by parties.
8. Gather commercial invoice, packing list, transport document, origin evidence, licences/permits and other required documents.
9. Validate completeness against a jurisdiction-specific checklist.
10. Route to authorised exporter/importer/broker for review and submission.
11. Record declaration reference and authorised submission acknowledgement.
12. Track customs query, examination, hold, duty/tax assessment and release only from authorised source.
13. Record payment evidence only through the responsible authorised party/system.
14. Reconcile release status with terminal/carrier release and onward transport.
15. Archive documents, amendments, decisions and audit evidence under retention rules.

KRIM's checklist is an administrative aid, not legal advice or a customs classification ruling.

## 11. Trade documentation and document control

Document types may include:
- Commercial invoice.
- Packing list.
- Purchase order and sales order.
- Bill of lading / sea waybill.
- Air waybill.
- Road consignment note / CMR where applicable.
- Rail consignment note.
- Certificate/proof of origin.
- Export/import declaration and customs reference.
- Licence, permit or inspection certificate.
- Insurance certificate.
- Dangerous goods declaration and safety data sheet.
- Phytosanitary, health, veterinary or other regulated certificate.
- Delivery order, warehouse receipt and POD.
- Preferential trade agreement evidence where applicable.

Document controls:
- Issuer and issuing authority.
- Document type, jurisdiction and applicable transaction.
- Version, issue date, expiry date and superseded status.
- Signer and signature validation where supported.
- Original vs copy and certified status.
- Hash/integrity metadata and secure storage.
- Access classification and authorised recipients.
- Amendment/cancellation history.
- Retention and legal hold rules.
- Translation and language metadata.

Do not label a document “verified” merely because it was uploaded. Verification must identify what was checked, by whom/system, against which authority/source and when.

## 12. HS classification, origin, valuation and trade rules

These fields are high-impact and must not be guessed:
- HS code and jurisdictional tariff schedule/version.
- Product description and classification rationale.
- Country of origin vs country of dispatch.
- Customs valuation method and declared value.
- Currency and FX source/date where conversion applies.
- Duties, taxes, exemptions and preference claims.
- Export controls, sanctions, restricted-party screening and licensing.
- Rules of origin and supporting evidence.
- Trade remedy, quota and product-specific restrictions.

KRIM may capture customer/provider declarations and surface missing information. Any automated suggestion must be labelled as a suggestion, cite its data source/version internally, state uncertainty and require qualified review before filing or relying on it. No autonomous tariff classification, duty determination, sanctions clearance or customs filing.

## 13. Incoterms, taxes and commercial responsibility

Incoterms® rules allocate certain delivery costs, risks and obligations between seller and buyer; they do not alone determine title transfer, payment terms, tax registration or every customs responsibility.

Record:
- Exact rule and edition (for example, Incoterms® 2020).
- Named place/port precisely.
- Seller/buyer roles and agreed responsibilities.
- Freight, insurance, export/import clearance responsibilities.
- Supporting contract reference.

Do not infer the full commercial or legal position from an Incoterm field. Tax and duty estimates must be jurisdiction-specific, sourced, timestamped and clearly labelled estimates until confirmed by the responsible party/authority.

## 14. Bonded storage, customs holds and release controls

Bonded storage and customs-controlled operations require facility-specific authorisation and local legal review.

- Store licence/authorisation, scope and expiry.
- Identify customs regime and declaration reference.
- Track goods admitted, moved, processed, withdrawn or re-exported.
- Reconcile inventory and customs records.
- Restrict access and movement to authorised personnel.
- Record customs inspection/seal/hold/release evidence.
- Do not allow warehouse dispatch solely because a customer asks for release.
- Require all applicable customs, facility, payment and carrier release conditions to be satisfied by authorised parties.
- Escalate discrepancy, missing seal, unauthorised movement and expired authorisation.

A KRIM workflow status cannot itself release cargo from customs control.

## 15. Cross-border data, privacy and security

- Data minimisation by role, country and purpose.
- Tenant isolation for customer, warehouse, broker, carrier and enterprise data.
- Separate commercial documents, identity evidence, customs data and warehouse operational records.
- Private storage and short-lived authorised document links.
- Encryption, key rotation, audit and incident response.
- Data residency and international transfer assessment by jurisdiction.
- Contractual processor/controller roles and subprocessors documented.
- Retention schedules by record type, law and contract.
- Redact unrelated customer information from shared trade documents.
- Prevent one provider from seeing another provider's confidential rates or customer documents.
- Log document downloads, amendments, exports and privileged access.

## 16. Commercial and liability architecture

For every service, explicitly define:
- Service provider and contracting parties.
- Whether KRIM is software provider, marketplace/referral coordinator or separately authorised principal.
- Custody/title and risk transfer.
- Warehouse receipt and bailment terms where applicable.
- Cargo insurance and liability limits.
- Handling, storage, demurrage/detention and ancillary charges.
- Customs broker appointment and authority.
- Duty/tax responsibility and payment party.
- Claims, loss, damage, shortage and dispute workflow.
- Service-level measurement and exclusions.
- Subcontracting and facility access.
- Data ownership, permitted use and retention.

Do not collect warehouse storage, freight, customs duty or broker funds through KRIM merely because a payment field exists. Under the current India no-GST operating model, preserve direct customer-to-provider contracting and payments; KRIM fees must be separately described and only enabled after CA/legal review. No partner freight collection, escrow-like handling or settlement.

## 17. Existing KRIM architecture and audit requirements

Earlier Package J inventory identified shipment, leg, booking, quote, partner capability, document and financial/ledger table families. These do not prove a functioning WMS, inventory ledger, customs engine, facility network, customs integration or document-verification workflow.

Before implementation, inspect:
- Existing warehouse/facility/provider/capability/inventory tables and relationships.
- Current schema, constraints, indexes, triggers, RLS and grants in both environments.
- Storage buckets, policies, upload/download flows and evidence retention.
- Partner and warehouse onboarding screens and actual API wiring.
- Existing document registry, versioning and verification state.
- Shipment/leg/booking integration and event provenance.
- Inventory adjustment/ledger semantics, if any.
- WMS/ERP/EDI/API adapters and credentials.
- Customs forms, country checklists and external integrations.
- Finance/invoice/payment flows to ensure no unauthorised funds handling.
- Migration history differences and backup/restore evidence.

Earlier audits found divergent production/staging migration histories, staging reference-data gaps and security findings. Revalidate current state. Do not blindly copy production records, execute destructive DDL or alter production inventory.

## 18. Implementation strategy

### Phase 1 — Capability and legal-role audit
Map existing pages, tables, APIs, storage, providers and workflows. For each feature identify operator, legal role, owner, data classification, source of truth and test evidence.

### Phase 2 — Facility directory and capability verification
Start with facility/provider master data, evidence expiry, cargo acceptance matrix and operational status. Do not claim capacity or activate unverified facilities.

### Phase 3 — Partner WMS integration pilot
Select one willing, verified provider and one non-regulated, low-risk service scope. Use synthetic staging events first; then a controlled real pilot after contract, insurance, data rights and legal approvals.

### Phase 4 — Inventory visibility
Begin read-only inventory visibility from the provider's authoritative WMS. Reconcile item, lot, unit, location, owner and available quantity. Do not make KRIM the stock ledger until there is a clear need and approved operating model.

### Phase 5 — Warehouse execution and fulfilment
Add receiving, discrepancy, put-away, reservation, picking, packing, dispatch and returns only where KRIM is authorised and the provider can validate execution.

### Phase 6 — Trade-document workspace
Build secure document collection, completeness checklist, versioning and broker/customer handoff. Avoid autonomous classification, filing, duty calculations or clearance decisions.

### Phase 7 — Customs status integrations
Integrate only authorised customs/broker/terminal sources in specific jurisdictions after data rights, technical validation and legal review. Keep manual status clearly attributed when no integration exists.

### Phase 8 — Global scaling
Activate facility, service, commodity and country combinations independently. Expand only after service quality, liability, data security, support and unit economics are proven.

## 19. Mandatory acceptance tests

1. Customer, warehouse, broker and carrier tenant boundaries are enforced.
2. Warehouse operator sees only facilities and inventory within its authority.
3. Inventory owner is distinct from physical custodian.
4. Inventory quantity has explicit unit, location, owner and status.
5. On-hand, available, reserved, expected and in-transit quantities remain distinct.
6. Duplicate receipt message does not double-count inventory.
7. Duplicate movement event is idempotent.
8. Posted inventory movement cannot be silently edited or deleted.
9. Adjustment requires permission, reason, evidence and audit.
10. Negative stock and over-allocation are blocked or routed to controlled exception.
11. Lot, serial and expiry controls apply where configured.
12. Receiving discrepancy prevents false receipt confirmation.
13. Put-away respects facility, temperature and cargo compatibility.
14. Reservation is atomic under concurrent orders.
15. Picking/packing scan mismatch is detected.
16. Substitution requires authorised customer approval.
17. Dispatch requires required documents and handoff evidence.
18. Returns enter inspection/quarantine before eligible restock.
19. Capacity is time-bound, unit-specific and not double-counted.
20. Expired facility licence blocks affected capability.
21. Prohibited cargo cannot be accepted through a normal workflow.
22. Regulated cargo requires current facility/provider evidence and human approval.
23. Document upload is not equivalent to document verification.
24. Document version and superseded state are preserved.
25. Restricted document download requires current permission and is audited.
26. Customs party roles are explicit and jurisdiction-scoped.
27. Importer/exporter-of-record status is never inferred.
28. HS code/classification suggestion cannot be submitted without qualified approval.
29. Customs release requires an authorised source/evidence.
30. GPS or warehouse status cannot independently create customs release.
31. Bonded facility movement checks current authorisation and customs conditions.
32. Customs hold blocks unauthorised dispatch/release.
33. Incoterm rule, edition and named place are preserved.
34. Tax/duty estimate shows source, timestamp and non-final status.
35. Cross-border document access respects data-transfer and privacy controls.
36. WMS webhook signature, replay protection and idempotency are enforced.
37. Integration outage creates visible degraded status and reconciliation task.
38. Manual update identifies actor, source, time and reason.
39. Essential service notifications are durable; marketing consent is separate.
40. No KRIM freight, storage or customs funds are collected outside approved legal/payment scope.
41. Customer-facing listing does not claim a facility/service is verified without current evidence.
42. Audit logs preserve who accessed, changed or exported inventory/customs data.
43. Synthetic staging data cannot affect production stock, declarations or customer notifications.
44. Reconciliation detects mismatch between WMS, KRIM projection and physical count.
45. Offboarding revokes API credentials, facility access and document links.
46. A warehouse or customs workflow cannot imply KRIM owns cargo, operates the facility or is the licensed broker unless separately authorised.

## 20. Immediate next actions

1. Audit current warehouse, facility, inventory, document and customs implementation.
2. Establish the legal-role and custody map for each service.
3. Identify existing schema and frontend capability before adding new tables.
4. Select one verified partner and a low-risk pilot only after evidence and approvals.
5. Prefer read-only WMS integration before KRIM-owned inventory ledger.
6. Build secure trade-document collection and broker handoff before customs automation.
7. Keep customs classification, filing, duty decisions and release under authorised human/official control.
8. Preserve direct provider contracts/payments and existing no-freight-collection guardrails.
9. Keep all facilities, commodities and markets blocked until their individual gates pass.

## 21. Change record

Documentation-only proposal. No application code, database schema/data, Auth, Storage, secrets, facility/provider verification, inventory, warehouse capacity, customs declaration, customs integration, payment, shipment, market activation, deployment or production setting was changed.
