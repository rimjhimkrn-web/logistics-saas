-- Synthetic PostgreSQL fixture for the exact driver -> partner assignment identity contract.
-- This does not connect to or modify KRIM Production/Staging.
CREATE TEMP TABLE partner_assignment_fixture (
  id bigint PRIMARY KEY,
  shipment_id bigint NOT NULL,
  shipment_leg_id bigint NOT NULL,
  partner_organization_id bigint NOT NULL
);

CREATE UNIQUE INDEX uq_fixture_partner_assignment_driver_link
  ON partner_assignment_fixture
  (id, shipment_id, shipment_leg_id, partner_organization_id);

CREATE TEMP TABLE driver_assignment_fixture (
  id bigint PRIMARY KEY,
  partner_assignment_id bigint,
  shipment_id bigint,
  shipment_leg_id bigint,
  organization_id bigint,
  CONSTRAINT driver_partner_link_complete
    CHECK (partner_assignment_id IS NULL OR
      (shipment_id IS NOT NULL AND shipment_leg_id IS NOT NULL)),
  CONSTRAINT driver_exact_partner_identity_fk
    FOREIGN KEY (partner_assignment_id, shipment_id, shipment_leg_id, organization_id)
    REFERENCES partner_assignment_fixture
      (id, shipment_id, shipment_leg_id, partner_organization_id)
);

INSERT INTO partner_assignment_fixture VALUES (10, 100, 1000, 500);

DO $$
BEGIN
  -- Exact four-column identity must be accepted.
  INSERT INTO driver_assignment_fixture
    VALUES (1, 10, 100, 1000, 500);

  -- Optional unlinked assignment remains valid.
  INSERT INTO driver_assignment_fixture
    VALUES (2, NULL, NULL, NULL, 500);

  BEGIN
    INSERT INTO driver_assignment_fixture VALUES (3, 10, 999, 1000, 500);
    RAISE EXCEPTION 'TEST FAILURE: cross-shipment identity was accepted';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;

  BEGIN
    INSERT INTO driver_assignment_fixture VALUES (4, 10, 100, 1001, 500);
    RAISE EXCEPTION 'TEST FAILURE: cross-leg identity was accepted';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;

  BEGIN
    INSERT INTO driver_assignment_fixture VALUES (5, 10, 100, 1000, 501);
    RAISE EXCEPTION 'TEST FAILURE: cross-partner identity was accepted';
  EXCEPTION WHEN foreign_key_violation THEN NULL;
  END;

  BEGIN
    INSERT INTO driver_assignment_fixture VALUES (6, 10, NULL, 1000, 500);
    RAISE EXCEPTION 'TEST FAILURE: incomplete linked identity was accepted';
  EXCEPTION WHEN check_violation THEN NULL;
  END;
END $$;

DO $$
DECLARE n integer;
BEGIN
  SELECT count(*) INTO n FROM driver_assignment_fixture;
  IF n <> 2 THEN
    RAISE EXCEPTION 'TEST FAILURE: expected 2 valid fixture rows, got %', n;
  END IF;
  RAISE NOTICE 'PASS: exact identity accepted; cross-shipment, cross-leg, cross-partner and incomplete links rejected; nullable unlinked row preserved.';
END $$;
