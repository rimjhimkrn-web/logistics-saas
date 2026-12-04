\set ON_ERROR_STOP on

CREATE TABLE public.krim_shipment_legs (
  id uuid PRIMARY KEY,
  shipment_id uuid NOT NULL,
  UNIQUE (id, shipment_id)
);

CREATE TABLE public.krim_partner_capacity_availability (
  id uuid PRIMARY KEY,
  organization_id uuid NOT NULL,
  UNIQUE (id, organization_id)
);

CREATE TABLE public.krim_capacity_reservations (
  id uuid PRIMARY KEY,
  shipment_id uuid NOT NULL,
  shipment_leg_id uuid NOT NULL,
  organization_id uuid NOT NULL,
  capacity_availability_id uuid NOT NULL,
  UNIQUE (id, shipment_id, shipment_leg_id),
  UNIQUE (id, shipment_id, shipment_leg_id, organization_id),
  CONSTRAINT fk_krim_capacity_reservation_leg_shipment
    FOREIGN KEY (shipment_leg_id, shipment_id)
    REFERENCES public.krim_shipment_legs(id, shipment_id),
  CONSTRAINT fk_krim_reservation_capacity_org
    FOREIGN KEY (capacity_availability_id, organization_id)
    REFERENCES public.krim_partner_capacity_availability(id, organization_id)
);

CREATE TABLE public.krim_capacity_leg_bindings (
  id uuid PRIMARY KEY,
  reservation_id uuid NOT NULL,
  shipment_id uuid NOT NULL,
  shipment_leg_id uuid NOT NULL,
  UNIQUE (id, shipment_id, shipment_leg_id),
  UNIQUE (id, reservation_id, shipment_id, shipment_leg_id),
  CONSTRAINT fk_krim_capacity_binding_leg_shipment
    FOREIGN KEY (shipment_leg_id, shipment_id)
    REFERENCES public.krim_shipment_legs(id, shipment_id),
  CONSTRAINT fk_krim_capacity_binding_reservation_identity
    FOREIGN KEY (reservation_id, shipment_id, shipment_leg_id)
    REFERENCES public.krim_capacity_reservations(id, shipment_id, shipment_leg_id)
);

CREATE TABLE public.krim_shipment_partner_assignments (
  id uuid PRIMARY KEY,
  capacity_binding_id uuid NOT NULL,
  shipment_id uuid NOT NULL,
  shipment_leg_id uuid NOT NULL,
  partner_organization_id uuid NOT NULL,
  UNIQUE (id, capacity_binding_id, shipment_id, shipment_leg_id),
  UNIQUE (id, shipment_id, shipment_leg_id, partner_organization_id, capacity_binding_id),
  UNIQUE (id, shipment_id, shipment_leg_id, partner_organization_id),
  CONSTRAINT fk_krim_assignment_capacity_identity
    FOREIGN KEY (capacity_binding_id, shipment_id, shipment_leg_id)
    REFERENCES public.krim_capacity_leg_bindings(id, shipment_id, shipment_leg_id),
  CONSTRAINT fk_krim_assignment_leg_shipment
    FOREIGN KEY (shipment_leg_id, shipment_id)
    REFERENCES public.krim_shipment_legs(id, shipment_id)
);

CREATE TABLE public.krim_shipment_leg_dispatch_authorizations (
  id uuid PRIMARY KEY,
  capacity_binding_id uuid NOT NULL,
  reservation_id uuid NOT NULL,
  partner_assignment_id uuid NOT NULL,
  shipment_id uuid NOT NULL,
  shipment_leg_id uuid NOT NULL,
  partner_organization_id uuid NOT NULL,
  CONSTRAINT fk_krim_dispatch_exact_capacity_binding
    FOREIGN KEY (capacity_binding_id, reservation_id, shipment_id, shipment_leg_id)
    REFERENCES public.krim_capacity_leg_bindings(id, reservation_id, shipment_id, shipment_leg_id),
  CONSTRAINT fk_krim_dispatch_exact_partner_assignment
    FOREIGN KEY (partner_assignment_id, shipment_id, shipment_leg_id, partner_organization_id, capacity_binding_id)
    REFERENCES public.krim_shipment_partner_assignments(id, shipment_id, shipment_leg_id, partner_organization_id, capacity_binding_id),
  CONSTRAINT fk_krim_dispatch_exact_reservation
    FOREIGN KEY (reservation_id, shipment_id, shipment_leg_id, partner_organization_id)
    REFERENCES public.krim_capacity_reservations(id, shipment_id, shipment_leg_id, organization_id)
);

CREATE TABLE public.krim_pod_records (
  id uuid PRIMARY KEY,
  assignment_id uuid NOT NULL,
  shipment_id uuid NOT NULL,
  shipment_leg_id uuid NOT NULL,
  partner_organization_id uuid NOT NULL,
  CONSTRAINT fk_krim_pod_exact_partner_assignment
    FOREIGN KEY (assignment_id, shipment_id, shipment_leg_id, partner_organization_id)
    REFERENCES public.krim_shipment_partner_assignments(id, shipment_id, shipment_leg_id, partner_organization_id)
);

-- Deterministic fixtures: one valid shipment/leg/partner/capacity chain.
INSERT INTO krim_shipment_legs VALUES
('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001'),
('10000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002');
INSERT INTO krim_partner_capacity_availability VALUES
('30000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001'),
('30000000-0000-0000-0000-000000000002','40000000-0000-0000-0000-000000000002');
INSERT INTO krim_capacity_reservations VALUES
('50000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001'),
('50000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002','40000000-0000-0000-0000-000000000002','30000000-0000-0000-0000-000000000002');
INSERT INTO krim_capacity_leg_bindings VALUES
('60000000-0000-0000-0000-000000000001','50000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001'),
('60000000-0000-0000-0000-000000000002','50000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002');
INSERT INTO krim_shipment_partner_assignments VALUES
('70000000-0000-0000-0000-000000000001','60000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001'),
('70000000-0000-0000-0000-000000000002','60000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002','40000000-0000-0000-0000-000000000002');

-- Positive path: the exact shipment/leg/partner/reservation chain is accepted.
INSERT INTO krim_shipment_leg_dispatch_authorizations VALUES
('80000000-0000-0000-0000-000000000001','60000000-0000-0000-0000-000000000001','50000000-0000-0000-0000-000000000001','70000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');
INSERT INTO krim_pod_records VALUES
('90000000-0000-0000-0000-000000000001','70000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');

-- Negative paths: cross-shipment, cross-leg, cross-partner and mismatched binding must fail.
DO $$
BEGIN
  BEGIN
    INSERT INTO krim_shipment_leg_dispatch_authorizations VALUES
    ('80000000-0000-0000-0000-000000000002','60000000-0000-0000-0000-000000000001','50000000-0000-0000-0000-000000000001','70000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','40000000-0000-0000-0000-000000000001');
    RAISE EXCEPTION 'FAIL: cross-assignment authorization was accepted';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;

  BEGIN
    INSERT INTO krim_shipment_leg_dispatch_authorizations VALUES
    ('80000000-0000-0000-0000-000000000003','60000000-0000-0000-0000-000000000002','50000000-0000-0000-0000-000000000002','70000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002','40000000-0000-0000-0000-000000000001');
    RAISE EXCEPTION 'FAIL: cross-partner authorization was accepted';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;

  BEGIN
    INSERT INTO krim_pod_records VALUES
    ('90000000-0000-0000-0000-000000000002','70000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002','40000000-0000-0000-0000-000000000002');
    RAISE EXCEPTION 'FAIL: cross-shipment POD assignment was accepted';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;
END $$;

DO $$
DECLARE invalid_count integer;
BEGIN
  SELECT count(*) INTO invalid_count
  FROM pg_constraint
  WHERE connamespace='public'::regnamespace
    AND conname IN (
      'fk_krim_capacity_binding_leg_shipment',
      'fk_krim_capacity_binding_reservation_identity',
      'fk_krim_capacity_reservation_leg_shipment',
      'fk_krim_reservation_capacity_org',
      'fk_krim_assignment_capacity_identity',
      'fk_krim_assignment_leg_shipment',
      'fk_krim_dispatch_exact_capacity_binding',
      'fk_krim_dispatch_exact_partner_assignment',
      'fk_krim_dispatch_exact_reservation',
      'fk_krim_pod_exact_partner_assignment'
    )
    AND NOT convalidated;
  IF invalid_count <> 0 THEN
    RAISE EXCEPTION 'FAIL: % identity constraints are not validated', invalid_count;
  END IF;
END $$;

SELECT 'PASS: composite dispatch identity contract model tests completed' AS result;


-- Further negative path: binding and reservation must be the same exact identity.
DO $$
BEGIN
  BEGIN
    INSERT INTO krim_shipment_leg_dispatch_authorizations VALUES
    ('80000000-0000-0000-0000-000000000004',
     '60000000-0000-0000-0000-000000000001',
     '50000000-0000-0000-0000-000000000002',
     '70000000-0000-0000-0000-000000000001',
     '20000000-0000-0000-0000-000000000001',
     '10000000-0000-0000-0000-000000000001',
     '40000000-0000-0000-0000-000000000001');
    RAISE EXCEPTION 'FAIL: capacity binding accepted a different reservation';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;

  BEGIN
    INSERT INTO krim_capacity_reservations VALUES
    ('50000000-0000-0000-0000-000000000003',
     '20000000-0000-0000-0000-000000000001',
     '10000000-0000-0000-0000-000000000001',
     '40000000-0000-0000-0000-000000000002',
     '30000000-0000-0000-0000-000000000001');
    RAISE EXCEPTION 'FAIL: reservation accepted capacity owned by another partner';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;
END $$;
