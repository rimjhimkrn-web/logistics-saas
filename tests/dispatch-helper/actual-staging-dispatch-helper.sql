\set ON_ERROR_STOP on
BEGIN;
CREATE SCHEMA IF NOT EXISTS public;
CREATE SCHEMA IF NOT EXISTS private;
CREATE SCHEMA IF NOT EXISTS storage;
CREATE TABLE public.krim_shipments(id bigint primary key, origin_location_id bigint, destination_location_id bigint, requested_transport_mode text, total_weight_kg numeric);
CREATE TABLE public.krim_shipment_legs(id bigint primary key, shipment_id bigint, status text, leg_sequence integer, leg_plan_item_id bigint, origin_location_id bigint, destination_location_id bigint, transport_mode_id bigint);
CREATE TABLE public.krim_shipment_partner_assignments(id bigint primary key, shipment_id bigint, shipment_leg_id bigint, partner_organization_id bigint, status text);
CREATE TABLE public.krim_organizations(id bigint primary key, status text, partner_account_mode text, partner_verification_status text, partner_lifecycle_status text, partner_compliance_status text);
CREATE TABLE public.krim_capacity_leg_bindings(id bigint primary key, shipment_id bigint, shipment_leg_id bigint, status text, reservation_id bigint);
CREATE TABLE public.krim_capacity_reservations(id bigint primary key, shipment_id bigint, shipment_leg_id bigint, organization_id bigint, status text);
CREATE TABLE public.krim_shipment_leg_dispatch_authorizations(id bigint primary key, shipment_id bigint, shipment_leg_id bigint, partner_assignment_id bigint, partner_organization_id bigint, capacity_binding_id bigint, reservation_id bigint, status text);
CREATE TABLE public.krim_transport_modes(id bigint primary key, code text, is_active boolean);
CREATE TABLE public.krim_shipment_leg_plans(id bigint primary key, shipment_id bigint, status text, total_legs integer);
CREATE TABLE public.krim_shipment_leg_plan_items(id bigint primary key, plan_id bigint, leg_sequence integer, origin_location_id bigint, destination_location_id bigint, transport_mode_id bigint, partner_organization_id bigint, assignment_id bigint);
CREATE TABLE public.krim_shipment_leg_custody_transfers(id bigint primary key, shipment_id bigint, from_leg_id bigint, to_leg_id bigint, status text, receiving_organization_id bigint);
CREATE TABLE public.krim_partner_compliance_reviews(id bigint primary key, organization_id bigint, status text, valid_until timestamptz, reviewed_at timestamptz);
CREATE TABLE public.krim_locations(id bigint primary key, country_id bigint, market_id bigint, is_active boolean, state_region text, region text);
CREATE TABLE public.krim_countries(id bigint primary key, is_active boolean, name text, iso2_code text);
CREATE TABLE public.krim_partner_capabilities(id bigint primary key, organization_id bigint, transport_mode_id bigint, coverage_country_id bigint, active boolean, verification_status text, effective_from timestamptz, effective_until timestamptz, max_weight_kg numeric, coverage_region text, service_type text);
CREATE TABLE public.krim_country_operating_packs(jurisdiction_code text, pack_status text, next_review_at timestamptz);
CREATE TABLE public.krim_markets(id bigint primary key, country_id bigint, is_active boolean, status text);
CREATE TABLE public.krim_partner_service_areas(id bigint primary key, organization_id bigint, country_id bigint, status text, metadata jsonb, transport_mode_id bigint, effective_from timestamptz, effective_until timestamptz, coverage_type text, market_id bigint, location_id bigint, service_type text);
CREATE TABLE public.krim_warehouse_tasks(id bigint primary key, task_type text, status text, organization_id bigint, shipment_id bigint, shipment_leg_id bigint, facility_id bigint);
CREATE TABLE public.krim_warehouse_shipment_allocations(id bigint primary key, organization_id bigint, facility_id bigint, shipment_id bigint, shipment_leg_id bigint, status text);
CREATE TABLE public.krim_warehouse_evidence(id bigint primary key, task_id bigint, organization_id bigint, facility_id bigint, evidence_type text, bucket_id text, storage_path text, created_by uuid);
CREATE TABLE storage.objects(bucket_id text, name text, owner uuid, metadata jsonb);
CREATE TABLE public.krim_driver_assignments(id bigint, partner_assignment_id bigint, shipment_id bigint, shipment_leg_id bigint, organization_id bigint, user_id uuid, vehicle_id bigint, status text, accepted_by uuid, accepted_at timestamptz);
CREATE TABLE public.krim_driver_profiles(id bigint, user_id uuid, organization_id bigint, verification_status text, licence_number text, licence_expiry_date date);
CREATE TABLE public.krim_vehicles(id bigint, organization_id bigint, verification_status text, operational_status text, registration_country_code text, vehicle_category text);
CREATE TABLE public.krim_vehicle_driver_bindings(driver_user_id uuid, vehicle_id bigint, organization_id bigint, status text);
CREATE TABLE public.krim_organization_members(user_id uuid, organization_id bigint, role text, status text);
CREATE TABLE public.krim_driver_verification_documents(profile_id bigint, document_type text, review_status text);
CREATE TABLE public.krim_vehicle_document_requirements(registration_country_code text, vehicle_category text, is_required boolean, document_type text);
CREATE TABLE public.krim_vehicle_documents(vehicle_id bigint, document_type text, review_status text, expires_at date);

CREATE OR REPLACE FUNCTION private.krim_partner_compliance_is_current(p_organization_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
 select exists (select 1 from public.krim_organizations o
 join lateral (select r.status,r.valid_until from public.krim_partner_compliance_reviews r
 where r.organization_id=o.id order by r.reviewed_at desc,r.id desc limit 1) latest on true
 where o.id=p_organization_id and o.status='active' and o.partner_account_mode='registered_business'
 and o.partner_verification_status='verified' and o.partner_compliance_status='compliant'
 and o.partner_lifecycle_status in ('approved','active')
 and latest.status='approved' and latest.valid_until is not null and latest.valid_until>now());
$function$;

CREATE OR REPLACE FUNCTION private.krim_dispatch_handover_is_current(p_shipment_id bigint,p_shipment_leg_id bigint,p_partner_organization_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
 SELECT EXISTS (SELECT 1 FROM public.krim_warehouse_tasks ht
 WHERE ht.task_type='dispatch_handover' AND ht.status='completed'
 AND ht.organization_id=p_partner_organization_id AND ht.shipment_id=p_shipment_id AND ht.shipment_leg_id=p_shipment_leg_id
 AND EXISTS (SELECT 1 FROM public.krim_warehouse_shipment_allocations a
 WHERE a.organization_id=ht.organization_id AND a.facility_id=ht.facility_id AND a.shipment_id=ht.shipment_id AND a.shipment_leg_id=ht.shipment_leg_id AND a.status='picked')
 AND NOT EXISTS (SELECT 1 FROM public.krim_warehouse_shipment_allocations a
 WHERE a.organization_id=ht.organization_id AND a.facility_id=ht.facility_id AND a.shipment_id=ht.shipment_id AND a.shipment_leg_id=ht.shipment_leg_id AND a.status='reserved')
 AND EXISTS (SELECT 1 FROM public.krim_warehouse_evidence e
 JOIN storage.objects o ON o.bucket_id=e.bucket_id AND o.name=e.storage_path AND o.owner=e.created_by
 WHERE e.task_id=ht.id AND e.organization_id=ht.organization_id AND e.facility_id=ht.facility_id
 AND e.evidence_type='dispatch_proof' AND e.bucket_id='krim-warehouse-evidence'
 AND split_part(e.storage_path,'/',1)=e.organization_id::text AND split_part(e.storage_path,'/',2)=e.created_by::text
 AND cardinality(string_to_array(e.storage_path,'/'))=3
 AND coalesce(o.metadata->>'mimetype','') IN ('image/jpeg','image/png','application/pdf')
 AND pg_catalog.pg_input_is_valid(o.metadata->>'size','bigint')
 AND (o.metadata->>'size')::bigint BETWEEN 1 AND 10485760));
$function$;

CREATE OR REPLACE FUNCTION private.krim_partner_has_active_service_area_for_location(p_organization_id bigint,p_location_id bigint,p_transport_mode_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
 select coalesce(exists(select 1 from public.krim_locations l
 join public.krim_countries c on c.id=l.country_id and c.is_active is true
 join public.krim_country_operating_packs cp on cp.jurisdiction_code=c.iso2_code and cp.pack_status='approved' and (cp.next_review_at is null or cp.next_review_at>pg_catalog.now())
 join public.krim_partner_service_areas sa on sa.organization_id=p_organization_id and sa.country_id=l.country_id and sa.status='active'
 and sa.metadata->>'workflow_status'='approved' and sa.transport_mode_id=p_transport_mode_id
 and sa.effective_from<=pg_catalog.now() and (sa.effective_until is null or sa.effective_until>pg_catalog.now())
 and ((sa.coverage_type='country' and sa.market_id is null and sa.location_id is null)
 or (sa.coverage_type='market' and sa.market_id=l.market_id and sa.location_id is null
 and exists(select 1 from public.krim_markets m where m.id=sa.market_id and m.country_id=l.country_id and m.is_active is true and lower(coalesce(m.status,'active'))='active'))
 or (sa.coverage_type='location' and sa.location_id=l.id and (sa.market_id is null or sa.market_id=l.market_id)))
 join public.krim_partner_capabilities pc on pc.organization_id=sa.organization_id and pc.service_type=sa.service_type
 and pc.coverage_country_id=sa.country_id and pc.transport_mode_id=p_transport_mode_id and pc.active is true
 and pc.verification_status='verified' and (pc.effective_from is null or pc.effective_from<=pg_catalog.now())
 and (pc.effective_until is null or pc.effective_until>pg_catalog.now())
 where l.id=p_location_id and l.is_active is true),false);
$function$;

CREATE OR REPLACE FUNCTION private.krim_partner_capability_covers_shipment_leg(p_organization_id bigint,p_shipment_leg_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
 select exists(select 1 from public.krim_shipment_legs l
 join public.krim_shipments s on s.id=l.shipment_id
 join public.krim_locations origin on origin.id=l.origin_location_id and origin.is_active is true
 join public.krim_locations destination on destination.id=l.destination_location_id and destination.is_active is true
 join public.krim_countries origin_country on origin_country.id=origin.country_id and origin_country.is_active is true
 join public.krim_countries destination_country on destination_country.id=destination.country_id and destination_country.is_active is true
 join public.krim_transport_modes mode on mode.id=l.transport_mode_id and mode.is_active is true
 where l.id=p_shipment_leg_id and p_organization_id is not null and s.total_weight_kg is not null and s.total_weight_kg>0
 and exists(select 1 from public.krim_partner_capabilities pc where pc.organization_id=p_organization_id and pc.transport_mode_id=mode.id and pc.coverage_country_id=origin.country_id
 and pc.active is true and pc.verification_status='verified' and (pc.effective_from is null or pc.effective_from<=pg_catalog.now()) and (pc.effective_until is null or pc.effective_until>pg_catalog.now())
 and (pc.max_weight_kg is null or pc.max_weight_kg>=s.total_weight_kg) and (nullif(pg_catalog.btrim(pc.coverage_region),'') is null or pg_catalog.lower(pg_catalog.btrim(pc.coverage_region)) in (pg_catalog.lower(origin_country.name),pg_catalog.lower(coalesce(origin.state_region,'')),pg_catalog.lower(coalesce(origin.region,'')))))
 and exists(select 1 from public.krim_partner_capabilities pc where pc.organization_id=p_organization_id and pc.transport_mode_id=mode.id and pc.coverage_country_id=destination.country_id
 and pc.active is true and pc.verification_status='verified' and (pc.effective_from is null or pc.effective_from<=pg_catalog.now()) and (pc.effective_until is null or pc.effective_until>pg_catalog.now())
 and (pc.max_weight_kg is null or pc.max_weight_kg>=s.total_weight_kg) and (nullif(pg_catalog.btrim(pc.coverage_region),'') is null or pg_catalog.lower(pg_catalog.btrim(pc.coverage_region)) in (pg_catalog.lower(destination_country.name),pg_catalog.lower(coalesce(destination.state_region,'')),pg_catalog.lower(coalesce(destination.region,'')))))
 and private.krim_partner_has_active_service_area_for_location(p_organization_id,origin.id,mode.id)
 and private.krim_partner_has_active_service_area_for_location(p_organization_id,destination.id,mode.id));
$function$;

CREATE OR REPLACE FUNCTION private.krim_leg_dispatch_authorization_is_current(p_shipment_id bigint,p_shipment_leg_id bigint,p_partner_assignment_id bigint,p_partner_organization_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
 SELECT EXISTS(SELECT 1 FROM public.krim_shipment_leg_dispatch_authorizations da
 JOIN public.krim_shipments s ON s.id=da.shipment_id
 JOIN public.krim_shipment_legs l ON l.id=da.shipment_leg_id AND l.shipment_id=da.shipment_id
 JOIN public.krim_shipment_partner_assignments pa ON pa.id=da.partner_assignment_id AND pa.shipment_id=da.shipment_id
 AND pa.shipment_leg_id=da.shipment_leg_id AND pa.partner_organization_id=da.partner_organization_id AND pa.status IN ('accepted','active')
 JOIN public.krim_organizations o ON o.id=da.partner_organization_id AND o.status='active' AND o.partner_account_mode='registered_business'
 AND o.partner_verification_status IN ('verified','approved') AND o.partner_lifecycle_status IN ('active','verified')
 AND o.partner_compliance_status IN ('clear','compliant','approved','verified','not_required','not_applicable')
 JOIN public.krim_capacity_leg_bindings cb ON cb.id=da.capacity_binding_id AND cb.shipment_id=da.shipment_id AND cb.shipment_leg_id=da.shipment_leg_id AND cb.status='confirmed'
 JOIN public.krim_capacity_reservations cr ON cr.id=da.reservation_id AND cr.id=cb.reservation_id AND cr.shipment_id=da.shipment_id
 AND cr.shipment_leg_id=da.shipment_leg_id AND cr.organization_id=da.partner_organization_id AND cr.status='confirmed'
 JOIN public.krim_transport_modes tm ON tm.id=l.transport_mode_id
 WHERE da.shipment_id=p_shipment_id AND da.shipment_leg_id=p_shipment_leg_id AND da.partner_assignment_id=p_partner_assignment_id
 AND da.partner_organization_id=p_partner_organization_id AND da.status='authorized' AND l.status IN ('assigned','in_transit','completed','delivered')
 AND private.krim_partner_compliance_is_current(o.id) IS TRUE
 AND private.krim_partner_capability_covers_shipment_leg(o.id,l.id) IS TRUE
 AND private.krim_dispatch_handover_is_current(da.shipment_id,da.shipment_leg_id,da.partner_organization_id) IS TRUE
 AND ((EXISTS(SELECT 1 FROM public.krim_shipment_leg_plans p JOIN public.krim_shipment_leg_plan_items i ON i.plan_id=p.id AND i.id=l.leg_plan_item_id
 AND i.leg_sequence=l.leg_sequence AND i.origin_location_id=l.origin_location_id AND i.destination_location_id=l.destination_location_id
 AND i.transport_mode_id=l.transport_mode_id AND i.partner_organization_id=da.partner_organization_id AND i.assignment_id=da.partner_assignment_id
 WHERE p.shipment_id=da.shipment_id AND p.status='active' AND p.total_legs>1 AND p.total_legs=(SELECT count(*)::integer FROM public.krim_shipment_legs al
 WHERE al.shipment_id=da.shipment_id AND al.status<>'cancelled')))
 OR (NOT EXISTS(SELECT 1 FROM public.krim_shipment_leg_plans p WHERE p.shipment_id=da.shipment_id AND p.status='active')
 AND l.leg_sequence=1 AND l.leg_plan_item_id IS NULL AND (SELECT count(*)::integer FROM public.krim_shipment_legs al
 WHERE al.shipment_id=da.shipment_id AND al.status<>'cancelled')=1 AND l.origin_location_id=s.origin_location_id
 AND l.destination_location_id=s.destination_location_id AND upper(tm.code)=upper(coalesce(s.requested_transport_mode,''))))
 AND (l.leg_sequence=1 OR EXISTS(SELECT 1 FROM public.krim_shipment_leg_custody_transfers ct
 JOIN public.krim_shipment_legs prev ON prev.id=ct.from_leg_id WHERE ct.shipment_id=l.shipment_id AND ct.to_leg_id=l.id
 AND ct.status='accepted' AND prev.leg_sequence=l.leg_sequence-1 AND ct.receiving_organization_id=da.partner_organization_id))
 AND (upper(tm.code)<>'ROAD' OR EXISTS(SELECT 1 FROM public.krim_driver_assignments d
 JOIN public.krim_driver_profiles dp ON dp.user_id=d.user_id AND dp.organization_id=d.organization_id
 JOIN public.krim_vehicles v ON v.id=d.vehicle_id AND v.organization_id=d.organization_id
 JOIN public.krim_vehicle_driver_bindings vb ON vb.driver_user_id=d.user_id AND vb.vehicle_id=d.vehicle_id AND vb.organization_id=d.organization_id AND vb.status='active'
 JOIN public.krim_organization_members m ON m.user_id=d.user_id AND m.organization_id=d.organization_id AND lower(m.role)='driver' AND lower(m.status)='active'
 WHERE d.partner_assignment_id=da.partner_assignment_id AND d.shipment_id=da.shipment_id AND d.shipment_leg_id=da.shipment_leg_id
 AND d.organization_id=da.partner_organization_id AND d.status IN ('accepted','pickup_complete','in_transit','exception')
 AND d.accepted_by=d.user_id AND d.accepted_at IS NOT NULL AND dp.verification_status IN ('verified','approved')
 AND nullif(btrim(dp.licence_number),'') IS NOT NULL AND dp.licence_expiry_date>current_date AND v.verification_status='verified'
 AND v.operational_status='active'
 AND EXISTS(SELECT 1 FROM public.krim_driver_verification_documents doc WHERE doc.profile_id=dp.id AND doc.document_type='licence_front' AND doc.review_status='accepted')
 AND EXISTS(SELECT 1 FROM public.krim_driver_verification_documents doc WHERE doc.profile_id=dp.id AND doc.document_type='licence_back' AND doc.review_status='accepted')
 AND EXISTS(SELECT 1 FROM public.krim_driver_verification_documents doc WHERE doc.profile_id=dp.id AND doc.document_type='identity_document' AND doc.review_status='accepted')
 AND NOT EXISTS(SELECT 1 FROM public.krim_vehicle_document_requirements req WHERE req.registration_country_code=v.registration_country_code
 AND lower(req.vehicle_category)=lower(v.vehicle_category) AND req.is_required AND NOT EXISTS(SELECT 1 FROM public.krim_vehicle_documents vd
 WHERE vd.vehicle_id=v.id AND vd.document_type=req.document_type AND vd.review_status='approved' AND (vd.expires_at IS NULL OR vd.expires_at>=current_date))))));
$function$;

INSERT INTO public.krim_countries VALUES (1,true,'Testland','TL');
INSERT INTO public.krim_locations VALUES (10,1,NULL,true,'North','North'),(11,1,NULL,true,'South','South');
INSERT INTO public.krim_transport_modes VALUES (2,'AIR',true);
INSERT INTO public.krim_shipments VALUES (100,10,11,'AIR',500);
INSERT INTO public.krim_shipment_legs VALUES (200,100,'assigned',1,NULL,10,11,2);
INSERT INTO public.krim_organizations VALUES (300,'active','registered_business','verified','active','compliant');
INSERT INTO public.krim_shipment_partner_assignments VALUES (400,100,200,300,'accepted');
INSERT INTO public.krim_capacity_reservations VALUES (500,100,200,300,'confirmed');
INSERT INTO public.krim_capacity_leg_bindings VALUES (600,100,200,'confirmed',500);
INSERT INTO public.krim_shipment_leg_dispatch_authorizations VALUES (700,100,200,400,300,600,500,'authorized');
INSERT INTO public.krim_partner_compliance_reviews VALUES (800,300,'approved',now()+interval '30 days',now());
INSERT INTO public.krim_partner_capabilities VALUES
 (900,300,2,1,true,'verified',now()-interval '1 day',now()+interval '30 days',1000,NULL,'freight'),
 (901,300,2,1,true,'verified',now()-interval '1 day',now()+interval '30 days',1000,NULL,'freight');
INSERT INTO public.krim_country_operating_packs VALUES ('TL','approved',now()+interval '30 days');
INSERT INTO public.krim_partner_service_areas VALUES
 (1000,300,1,'active','{"workflow_status":"approved"}',2,now()-interval '1 day',now()+interval '30 days','country',NULL,NULL,'freight');
INSERT INTO public.krim_warehouse_tasks VALUES (1100,'dispatch_handover','completed',300,100,200,1200);
INSERT INTO public.krim_warehouse_shipment_allocations VALUES (1300,300,1200,100,200,'picked');
INSERT INTO public.krim_warehouse_evidence VALUES (1400,1100,300,1200,'dispatch_proof','krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000001/proof.pdf','00000000-0000-0000-0000-000000000001');
INSERT INTO storage.objects VALUES ('krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000001/proof.pdf','00000000-0000-0000-0000-000000000001','{"mimetype":"application/pdf","size":"1024"}');

-- ROAD positive-path fixture: exact shipment/leg/partner assignment, active driver membership,
-- verified profile and licence documents, active vehicle binding and required vehicle documents.
INSERT INTO public.krim_transport_modes VALUES (3,'ROAD',true);
INSERT INTO public.krim_shipments VALUES (101,10,11,'ROAD',500);
INSERT INTO public.krim_shipment_legs VALUES (201,101,'assigned',1,NULL,10,11,3);
INSERT INTO public.krim_shipment_partner_assignments VALUES (401,101,201,300,'accepted');
INSERT INTO public.krim_capacity_reservations VALUES (501,101,201,300,'confirmed');
INSERT INTO public.krim_capacity_leg_bindings VALUES (601,101,201,'confirmed',501);
INSERT INTO public.krim_shipment_leg_dispatch_authorizations VALUES (701,101,201,401,300,601,501,'authorized');
INSERT INTO public.krim_partner_capabilities VALUES
 (902,300,3,1,true,'verified',now()-interval '1 day',now()+interval '30 days',1000,NULL,'freight'),
 (903,300,3,1,true,'verified',now()-interval '1 day',now()+interval '30 days',1000,NULL,'freight');
INSERT INTO public.krim_partner_service_areas VALUES
 (1001,300,1,'active','{"workflow_status":"approved"}',3,now()-interval '1 day',now()+interval '30 days','country',NULL,NULL,'freight');
INSERT INTO public.krim_warehouse_tasks VALUES (1101,'dispatch_handover','completed',300,101,201,1201);
INSERT INTO public.krim_warehouse_shipment_allocations VALUES (1302,300,1201,101,201,'picked');
INSERT INTO public.krim_warehouse_evidence VALUES (1401,1101,300,1201,'dispatch_proof','krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000002/road-proof.pdf','00000000-0000-0000-0000-000000000002');
INSERT INTO storage.objects VALUES ('krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000002/road-proof.pdf','00000000-0000-0000-0000-000000000002','{"mimetype":"application/pdf","size":"2048"}');
INSERT INTO public.krim_driver_assignments VALUES
 (1500,401,101,201,300,'00000000-0000-0000-0000-000000000002',1502,'accepted','00000000-0000-0000-0000-000000000002',now());
INSERT INTO public.krim_driver_profiles VALUES
 (1501,'00000000-0000-0000-0000-000000000002',300,'verified','TL-DRIVER-001',current_date+30);
INSERT INTO public.krim_vehicles VALUES (1502,300,'verified','active','TL','van');
INSERT INTO public.krim_vehicle_driver_bindings VALUES ('00000000-0000-0000-0000-000000000002',1502,300,'active');
INSERT INTO public.krim_organization_members VALUES ('00000000-0000-0000-0000-000000000002',300,'driver','active');
INSERT INTO public.krim_driver_verification_documents VALUES
 (1501,'licence_front','accepted'),(1501,'licence_back','accepted'),(1501,'identity_document','accepted');
INSERT INTO public.krim_vehicle_document_requirements VALUES ('TL','van',true,'registration');
INSERT INTO public.krim_vehicle_documents VALUES (1502,'registration','approved',current_date+30);

-- Multi-leg AIR plan fixture: first leg may dispatch; second leg is gated on accepted custody.
INSERT INTO public.krim_shipments VALUES (102,10,11,'AIR',400);
INSERT INTO public.krim_shipment_leg_plans VALUES (1600,102,'active',2);
INSERT INTO public.krim_shipment_legs VALUES
 (202,102,'assigned',1,1601,10,11,2),
 (203,102,'assigned',2,1602,10,11,2);
INSERT INTO public.krim_shipment_leg_plan_items VALUES
 (1601,1600,1,10,11,2,300,402),
 (1602,1600,2,10,11,2,300,403);
INSERT INTO public.krim_shipment_partner_assignments VALUES
 (402,102,202,300,'accepted'),
 (403,102,203,300,'accepted');
INSERT INTO public.krim_capacity_reservations VALUES
 (502,102,202,300,'confirmed'),
 (503,102,203,300,'confirmed');
INSERT INTO public.krim_capacity_leg_bindings VALUES
 (602,102,202,'confirmed',502),
 (603,102,203,'confirmed',503);
INSERT INTO public.krim_shipment_leg_dispatch_authorizations VALUES
 (702,102,202,402,300,602,502,'authorized'),
 (703,102,203,403,300,603,503,'authorized');
INSERT INTO public.krim_warehouse_tasks VALUES
 (1102,'dispatch_handover','completed',300,102,202,1202),
 (1103,'dispatch_handover','completed',300,102,203,1203);
INSERT INTO public.krim_warehouse_shipment_allocations VALUES
 (1303,300,1202,102,202,'picked'),
 (1304,300,1203,102,203,'picked');
INSERT INTO public.krim_warehouse_evidence VALUES
 (1402,1102,300,1202,'dispatch_proof','krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000003/leg-one.pdf','00000000-0000-0000-0000-000000000003'),
 (1403,1103,300,1203,'dispatch_proof','krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000004/leg-two.pdf','00000000-0000-0000-0000-000000000004');
INSERT INTO storage.objects VALUES
 ('krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000003/leg-one.pdf','00000000-0000-0000-0000-000000000003','{"mimetype":"application/pdf","size":"1024"}'),
 ('krim-warehouse-evidence','300/00000000-0000-0000-0000-000000000004/leg-two.pdf','00000000-0000-0000-0000-000000000004','{"mimetype":"application/pdf","size":"1024"}');

DO $test$
BEGIN
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT TRUE THEN RAISE EXCEPTION 'positive single-leg AIR authorization should pass'; END IF;
 UPDATE public.krim_partner_capabilities SET active=false WHERE id IN (900,901);
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'inactive partner capability must block dispatch'; END IF;
 UPDATE public.krim_partner_capabilities SET active=true WHERE id IN (900,901);
 UPDATE public.krim_country_operating_packs SET pack_status='suspended' WHERE jurisdiction_code='TL';
 IF private.krim_leg_dispatch_authorization_is_current(101,201,401,300) IS NOT FALSE THEN RAISE EXCEPTION 'unapproved country operating pack must block ROAD dispatch'; END IF;
 UPDATE public.krim_country_operating_packs SET pack_status='approved' WHERE jurisdiction_code='TL';
 IF private.krim_leg_dispatch_authorization_is_current(102,202,402,300) IS NOT TRUE THEN RAISE EXCEPTION 'first leg in active two-leg plan should pass'; END IF;
 IF private.krim_leg_dispatch_authorization_is_current(102,203,403,300) IS NOT FALSE THEN RAISE EXCEPTION 'subsequent leg without accepted custody must fail'; END IF;
 INSERT INTO public.krim_shipment_leg_custody_transfers VALUES (1700,102,202,203,'accepted',300);
 IF private.krim_leg_dispatch_authorization_is_current(102,203,403,300) IS NOT TRUE THEN RAISE EXCEPTION 'subsequent leg with accepted custody should pass'; END IF;
 UPDATE public.krim_shipment_leg_custody_transfers SET status='revoked' WHERE id=1700;
 IF private.krim_leg_dispatch_authorization_is_current(102,203,403,300) IS NOT FALSE THEN RAISE EXCEPTION 'revoked custody transfer must block subsequent leg'; END IF;
 UPDATE public.krim_shipment_leg_custody_transfers SET status='accepted' WHERE id=1700;
 UPDATE public.krim_shipment_partner_assignments SET status='cancelled' WHERE id=403;
 IF private.krim_leg_dispatch_authorization_is_current(102,203,403,300) IS NOT FALSE THEN RAISE EXCEPTION 'cancelled receiving partner assignment must block subsequent leg'; END IF;
 UPDATE public.krim_shipment_partner_assignments SET status='accepted' WHERE id=403;
 UPDATE public.krim_shipment_leg_custody_transfers SET receiving_organization_id=999 WHERE id=1700;
 IF private.krim_leg_dispatch_authorization_is_current(102,203,403,300) IS NOT FALSE THEN RAISE EXCEPTION 'custody accepted by wrong receiving partner must fail'; END IF;
 UPDATE public.krim_shipment_leg_custody_transfers SET receiving_organization_id=300 WHERE id=1700;

 IF private.krim_leg_dispatch_authorization_is_current(101,201,401,300) IS NOT TRUE THEN RAISE EXCEPTION 'valid ROAD dispatch with verified assigned driver and vehicle should pass'; END IF;
 DELETE FROM public.krim_driver_verification_documents WHERE profile_id=1501 AND document_type='licence_back';
 IF private.krim_leg_dispatch_authorization_is_current(101,201,401,300) IS NOT FALSE THEN RAISE EXCEPTION 'ROAD dispatch without accepted licence back must fail'; END IF;
 INSERT INTO public.krim_driver_verification_documents VALUES (1501,'licence_back','accepted');
 DELETE FROM public.krim_vehicle_documents WHERE vehicle_id=1502 AND document_type='registration';
 IF private.krim_leg_dispatch_authorization_is_current(101,201,401,300) IS NOT FALSE THEN RAISE EXCEPTION 'ROAD dispatch without required approved vehicle document must fail'; END IF;
 INSERT INTO public.krim_vehicle_documents VALUES (1502,'registration','approved',current_date+30);

 UPDATE public.krim_partner_service_areas SET status='inactive' WHERE id=1000;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'missing service-area coverage should fail'; END IF;
 UPDATE public.krim_partner_service_areas SET status='active' WHERE id=1000;
 UPDATE public.krim_warehouse_evidence SET storage_path='wrong/path' WHERE id=1400;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'invalid warehouse evidence path should fail'; END IF;
 UPDATE public.krim_warehouse_evidence SET storage_path='300/00000000-0000-0000-0000-000000000001/proof.pdf' WHERE id=1400;
 UPDATE public.krim_capacity_reservations SET status='cancelled' WHERE id=500;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'unconfirmed reservation should fail'; END IF;
 UPDATE public.krim_capacity_reservations SET status='confirmed' WHERE id=500;
 UPDATE public.krim_partner_compliance_reviews SET valid_until=now()-interval '1 day' WHERE id=800;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'expired compliance should fail'; END IF;
 -- Identity tuple must bind to the exact shipment, leg, assignment and partner.
 IF private.krim_leg_dispatch_authorization_is_current(999,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'wrong shipment identity must fail'; END IF;
 IF private.krim_leg_dispatch_authorization_is_current(100,999,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'wrong leg identity must fail'; END IF;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,999,300) IS NOT FALSE THEN RAISE EXCEPTION 'wrong partner assignment must fail'; END IF;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,999) IS NOT FALSE THEN RAISE EXCEPTION 'wrong partner organization must fail'; END IF;
 -- Endpoint coverage must cover both route endpoints, not merely the country.
 UPDATE public.krim_partner_service_areas SET coverage_type='location',location_id=10 WHERE id=1000;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'origin-only location coverage must fail destination check'; END IF;
 UPDATE public.krim_partner_service_areas SET coverage_type='country',location_id=NULL WHERE id=1000;
 -- Market-level coverage must resolve an active market belonging to the route country.
 INSERT INTO public.krim_markets VALUES (77,1,false,'inactive');
 UPDATE public.krim_locations SET market_id=77 WHERE id IN (10,11);
 UPDATE public.krim_partner_service_areas SET coverage_type='market',market_id=77,location_id=NULL WHERE id=1000;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'inactive market must block partner coverage'; END IF;
 UPDATE public.krim_markets SET is_active=true,status='active' WHERE id=77;
 IF private.krim_partner_has_active_service_area_for_location(300,10,2) IS NOT TRUE OR private.krim_partner_has_active_service_area_for_location(300,11,2) IS NOT TRUE THEN RAISE EXCEPTION 'active market coverage must cover both route endpoints'; END IF;
 UPDATE public.krim_partner_service_areas SET coverage_type='country',market_id=NULL,location_id=NULL WHERE id=1000;
 UPDATE public.krim_locations SET market_id=NULL WHERE id IN (10,11);
 -- Warehouse handover requires picked stock and forbids remaining reserved stock.
 INSERT INTO public.krim_warehouse_shipment_allocations VALUES (1301,300,1200,100,200,'reserved');
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'remaining reserved allocation must fail handover'; END IF;
 DELETE FROM public.krim_warehouse_shipment_allocations WHERE id=1301;
 UPDATE public.krim_warehouse_shipment_allocations SET status='reserved' WHERE id=1300;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'absence of picked allocation must fail handover'; END IF;
 UPDATE public.krim_warehouse_shipment_allocations SET status='picked' WHERE id=1300;
 -- Evidence ownership must match both the path owner and the Storage object owner.
 UPDATE public.krim_warehouse_evidence SET created_by='00000000-0000-0000-0000-000000000099' WHERE id=1400;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'evidence created by a different owner must fail'; END IF;
 UPDATE public.krim_warehouse_evidence SET created_by='00000000-0000-0000-0000-000000000001' WHERE id=1400;
 UPDATE storage.objects SET owner='00000000-0000-0000-0000-000000000099' WHERE name='300/00000000-0000-0000-0000-000000000001/proof.pdf';
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'Storage object owned by a different user must fail'; END IF;
 UPDATE storage.objects SET owner='00000000-0000-0000-0000-000000000001' WHERE name='300/00000000-0000-0000-0000-000000000001/proof.pdf';
 -- Storage object must match the evidence record and use an allowed MIME and bounded size.
 UPDATE storage.objects SET metadata='{"mimetype":"text/plain","size":"1024"}' WHERE name='300/00000000-0000-0000-0000-000000000001/proof.pdf';
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'unsupported evidence MIME must fail'; END IF;
 UPDATE storage.objects SET metadata='{"mimetype":"application/pdf","size":"10485761"}' WHERE name='300/00000000-0000-0000-0000-000000000001/proof.pdf';
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'oversized evidence object must fail'; END IF;
 UPDATE storage.objects SET metadata='{"mimetype":"application/pdf","size":"1024"}' WHERE name='300/00000000-0000-0000-0000-000000000001/proof.pdf';
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'missing evidence object must fail'; END IF;
 UPDATE storage.objects SET metadata='{"mimetype":"application/pdf","size":"1024"}' WHERE name='300/00000000-0000-0000-0000-000000000001/proof.pdf';
 -- Effective-date, service-type, weight and region boundaries for capability/service-area eligibility.
 UPDATE public.krim_partner_capabilities SET effective_from=now()+interval '1 day' WHERE id IN (900,901);
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'future-dated partner capability must fail'; END IF;
 UPDATE public.krim_partner_capabilities SET effective_from=now()-interval '1 day',effective_until=now()-interval '1 second' WHERE id IN (900,901);
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'expired partner capability must fail'; END IF;
 UPDATE public.krim_partner_capabilities SET effective_until=now()+interval '30 days',max_weight_kg=499 WHERE id IN (900,901);
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'capability weight limit below shipment weight must fail'; END IF;
 UPDATE public.krim_partner_capabilities SET max_weight_kg=1000,coverage_region='West' WHERE id IN (900,901);
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'capability region mismatch must fail'; END IF;
 UPDATE public.krim_partner_capabilities SET coverage_region=NULL WHERE id IN (900,901);
 UPDATE public.krim_partner_capabilities SET service_type='specialist' WHERE id IN (900,901);
 IF private.krim_partner_has_active_service_area_for_location(300,10,2) IS NOT FALSE THEN RAISE EXCEPTION 'service-area service type without matching capability must fail'; END IF;
 UPDATE public.krim_partner_capabilities SET service_type='freight' WHERE id IN (900,901);
 UPDATE public.krim_partner_service_areas SET effective_from=now()+interval '1 day' WHERE id=1000;
 IF private.krim_partner_has_active_service_area_for_location(300,10,2) IS NOT FALSE THEN RAISE EXCEPTION 'future-dated service area must fail'; END IF;
 UPDATE public.krim_partner_service_areas SET effective_from=now()-interval '1 day',effective_until=now()-interval '1 second' WHERE id=1000;
 IF private.krim_partner_has_active_service_area_for_location(300,10,2) IS NOT FALSE THEN RAISE EXCEPTION 'expired service area must fail'; END IF;
 UPDATE public.krim_partner_service_areas SET effective_until=now()+interval '30 days' WHERE id=1000;
 UPDATE public.krim_country_operating_packs SET next_review_at=now()-interval '1 second' WHERE jurisdiction_code='TL';
 IF private.krim_partner_has_active_service_area_for_location(300,10,2) IS NOT FALSE THEN RAISE EXCEPTION 'operating pack past review deadline must fail'; END IF;
 UPDATE public.krim_country_operating_packs SET next_review_at=now()+interval '30 days' WHERE jurisdiction_code='TL';
 -- Dispatch-time revalidation after capacity or reservation state changes.
 UPDATE public.krim_capacity_leg_bindings SET status='released' WHERE id=600;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'released capacity binding must block dispatch on revalidation'; END IF;
 UPDATE public.krim_capacity_leg_bindings SET status='confirmed' WHERE id=600;
 UPDATE public.krim_capacity_reservations SET organization_id=999 WHERE id=500;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'reservation owned by another organization must block dispatch'; END IF;
 UPDATE public.krim_capacity_reservations SET organization_id=300 WHERE id=500;
 UPDATE public.krim_capacity_leg_bindings SET reservation_id=999 WHERE id=600;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'capacity binding linked to a different reservation must block dispatch'; END IF;
 UPDATE public.krim_capacity_leg_bindings SET reservation_id=500 WHERE id=600;
 UPDATE public.krim_capacity_reservations SET shipment_leg_id=201 WHERE id=500;
 IF private.krim_leg_dispatch_authorization_is_current(100,200,400,300) IS NOT FALSE THEN RAISE EXCEPTION 'reservation reassigned to another leg must block dispatch'; END IF;
 UPDATE public.krim_capacity_reservations SET shipment_leg_id=200 WHERE id=500;
 -- Reject malformed capability prerequisites and inactive route reference data.
 UPDATE public.krim_shipments SET total_weight_kg=NULL WHERE id=100;
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'null shipment weight must fail capability validation'; END IF;
 UPDATE public.krim_shipments SET total_weight_kg=0 WHERE id=100;
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'zero shipment weight must fail capability validation'; END IF;
 UPDATE public.krim_shipments SET total_weight_kg=500 WHERE id=100;
 UPDATE public.krim_transport_modes SET is_active=false WHERE id=2;
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'inactive transport mode must fail capability validation'; END IF;
 UPDATE public.krim_transport_modes SET is_active=true WHERE id=2;
 UPDATE public.krim_locations SET is_active=false WHERE id=11;
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'inactive destination location must fail capability validation'; END IF;
 UPDATE public.krim_locations SET is_active=true WHERE id=11;
 UPDATE public.krim_countries SET is_active=false WHERE id=1;
 IF private.krim_partner_capability_covers_shipment_leg(300,200) IS NOT FALSE THEN RAISE EXCEPTION 'inactive route country must fail capability validation'; END IF;
 UPDATE public.krim_countries SET is_active=true WHERE id=1;
 RAISE NOTICE 'PASS: actual Staging function bodies; valid single-leg AIR and ROAD; valid multi-leg first leg and subsequent leg only after accepted custody; wrong custody receiver rejected; revoked custody and cancelled assignment revalidation rejected; ROAD missing licence and required vehicle document rejected; inactive partner capability, suspended/overdue operating pack, future/expired capability and service-area dates, weight/region/service-type boundaries rejected; null/zero shipment weight, inactive mode/location/country and changed capacity/reservation identity rejected; inactive market rejected and active market covers both route endpoints; evidence record/object owner mismatches rejected; missing service area; invalid evidence path; cancelled reservation; expired compliance; wrong identity tuples; endpoint-only coverage; warehouse picked/reserved state; MIME/size/object existence';
END
$test$;
ROLLBACK;
