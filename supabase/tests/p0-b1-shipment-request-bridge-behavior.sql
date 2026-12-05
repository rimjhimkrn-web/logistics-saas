insert into public.krim_customer_identity_links(user_id,customer_profile_id,organization_id,identity_status)
values ('11111111-1111-4111-8111-111111111111',1,10,'verified');
insert into public.krim_customer_workspace_profiles(customer_profile_id,organization_id,workspace_status,account_status)
values (1,10,'active','active');
insert into public.krim_organization_members(organization_id,user_id,status)
values (10,'11111111-1111-4111-8111-111111111111','active');

insert into public.krim_shipments(
  id,customer_organization_id,booking_request_id,origin_location_id,
  destination_location_id,requested_transport_mode,total_weight_kg
) values
  (100,10,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',11,12,'road',500),
  (101,99,'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',11,12,'road',500),
  (102,10,'cccccccc-cccc-4ccc-8ccc-cccccccccccc',11,12,'road',500);

insert into public.krim_security_roles(id,role_code) values (900,'platform_admin');
insert into public.krim_user_role_assignments(user_id,role_id,is_active)
values ('33333333-3333-4333-8333-333333333333',900,true);

set role authenticated;

do $$
declare
  v_first jsonb;
  v_retry jsonb;
begin
  perform set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);

  select public.krim_submit_customer_shipment_service_request(
    100,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',current_date + 5,'fixture test'
  ) into v_first;

  if v_first ->> 'status' <> 'submitted' then
    raise exception 'Expected first submission, got %',v_first;
  end if;

  select public.krim_submit_customer_shipment_service_request(
    100,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',current_date + 5,'fixture test'
  ) into v_retry;

  if v_retry ->> 'status' <> 'already_submitted'
     or (v_retry ->> 'request_id') <> (v_first ->> 'request_id') then
    raise exception 'Idempotent retry did not return the original request: %',v_retry;
  end if;

  begin
    perform public.krim_submit_customer_shipment_service_request(
      100,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',current_date + 6,'fixture test'
    );
    raise exception 'Expected conflicting retry to be rejected';
  exception when sqlstate '22023' then
    null;
  end;

  begin
    perform public.krim_submit_customer_shipment_service_request(
      101,'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',current_date + 5,'fixture test'
    );
    raise exception 'Expected cross-organization shipment to be rejected';
  exception when sqlstate '42501' then
    null;
  end;

  perform set_config('request.jwt.claim.sub','22222222-2222-4222-8222-222222222222',true);
  begin
    perform public.krim_submit_customer_shipment_service_request(
      100,'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',current_date + 5,'fixture test'
    );
    raise exception 'Expected user without verified identity to be rejected';
  exception when sqlstate '42501' then
    null;
  end;

  perform set_config('request.jwt.claim.sub','33333333-3333-4333-8333-333333333333',true);
  begin
    perform public.krim_submit_customer_shipment_service_request(
      102,'cccccccc-cccc-4ccc-8ccc-cccccccccccc',current_date + 5,'fixture test'
    );
    raise exception 'Expected platform administrator to be rejected';
  exception when sqlstate '42501' then
    null;
  end;
end;
$$;

reset role;

-- Set up ambiguous identity as the database owner, then exercise the RPC
-- as authenticated so the fixture respects table privileges.
insert into public.krim_customer_identity_links(user_id,customer_profile_id,organization_id,identity_status)
values ('11111111-1111-4111-8111-111111111111',2,20,'verified');

set role authenticated;
do $ambiguous_identity$
begin
  perform set_config('request.jwt.claim.sub','11111111-1111-4111-8111-111111111111',true);
  begin
    perform public.krim_submit_customer_shipment_service_request(
      103,'dddddddd-dddd-4ddd-8ddd-dddddddddddd',current_date + 5,'duplicate identity'
    );
    raise exception 'Expected multiple verified identities to be rejected';
  exception when sqlstate '42501' then
    null;
  end;
end;
$ambiguous_identity$;
reset role;

delete from public.krim_customer_identity_links
where user_id='11111111-1111-4111-8111-111111111111'
  and customer_profile_id=2;

do $final_assertions$
begin
  if (select count(*) from public.krim_customer_service_requests) <> 1 then
    raise exception 'Expected exactly one durable service request after retry and rejection tests';
  end if;
  if (select count(*) from public.krim_customer_qualification_cases) <> 1 then
    raise exception 'Expected exactly one qualification case after retry and rejection tests';
  end if;
  if not exists (
    select 1 from public.krim_customer_service_requests
    where shipment_id=100
      and booking_request_id='aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa'
      and request_type='shipment'
  ) then
    raise exception 'Shipment-to-service-request link was not persisted';
  end if;
end;
$final_assertions$;
