-- Additional isolated data for concurrent duplicate-pickup test.
INSERT INTO public.test_dispatch_authorization VALUES(101,1001,11,500,true);
INSERT INTO public.krim_shipment_partner_assignments VALUES(11,101,500,1001,'accepted');
INSERT INTO public.krim_shipment_legs VALUES(1001,101,'assigned',1,NULL,now());
INSERT INTO public.krim_shipments VALUES(101,'dispatched',now());
INSERT INTO public.krim_driver_assignments
(id,user_id,organization_id,shipment_id,shipment_leg_id,partner_assignment_id,vehicle_id,status,accepted_by,accepted_at)
VALUES
('00000000-0000-0000-0000-000000000303','00000000-0000-0000-0000-000000000001',500,101,1001,11,
 '00000000-0000-0000-0000-000000000201','accepted',
 '00000000-0000-0000-0000-000000000001',now());

CREATE FUNCTION public.fixture_delay_trip_event_insert()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.assignment_id='00000000-0000-0000-0000-000000000303'::uuid
     AND NEW.event_type='pickup' THEN
    PERFORM pg_catalog.pg_sleep(2);
    -- Simulate authorization revocation while the first event transaction
    -- still owns the assignment lock. The competing request must re-check it.
    UPDATE public.test_dispatch_authorization SET allowed=false
    WHERE shipment_id=101 AND leg_id=1001 AND partner_assignment_id=11 AND partner_org_id=500;
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER fixture_delay_trip_event_insert
BEFORE INSERT ON public.krim_driver_trip_events
FOR EACH ROW EXECUTE FUNCTION public.fixture_delay_trip_event_insert();
