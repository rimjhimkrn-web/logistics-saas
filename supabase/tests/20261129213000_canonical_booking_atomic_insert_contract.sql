-- Contract test for canonical atomic booking creation.
-- This is a definition-level test, not a behavioural test.
-- Run only after the implementation migration exists in a disposable DB.
BEGIN;
DO $$
DECLARE
  v_core text;
  v_six text;
  v_seven text;
  v_idempotent text;
BEGIN
  IF to_regprocedure('private.krim_create_global_shipment_core(bigint,bigint,bigint,text,numeric,text,text,text,text,text,text,numeric,numeric,numeric,numeric,uuid)') IS NULL THEN
    RAISE EXCEPTION 'Missing private canonical booking core with complete request snapshot';
  END IF;

  SELECT pg_get_functiondef('private.krim_create_global_shipment_core(bigint,bigint,bigint,text,numeric,text,text,text,text,text,text,numeric,numeric,numeric,numeric,uuid)'::regprocedure)
    INTO v_core;
  SELECT pg_get_functiondef('public.krim_create_global_shipment_from_places(bigint,jsonb,jsonb,text,numeric,text)'::regprocedure)
    INTO v_six;
  SELECT pg_get_functiondef('public.krim_create_global_shipment_from_places(bigint,jsonb,jsonb,text,numeric,text,text)'::regprocedure)
    INTO v_seven;
  SELECT pg_get_functiondef('public.krim_create_global_shipment_idempotent(bigint,jsonb,jsonb,text,numeric,text,text,uuid)'::regprocedure)
    INTO v_idempotent;

  IF position('requested_transport_mode' IN v_core)=0
     OR position('requested_route_type' IN v_core)=0
     OR position('booking_request_id' IN v_core)=0
     OR position('origin_place_label' IN v_core)=0
     OR position('destination_place_label' IN v_core)=0
     OR position('origin_latitude' IN v_core)=0
     OR position('destination_latitude' IN v_core)=0 THEN
    RAISE EXCEPTION 'Core INSERT must persist complete booking request snapshot';
  END IF;

  IF position('private.krim_create_global_shipment_core' IN v_six)=0
     OR position('public.krim_create_global_shipment(' IN v_six)>0 THEN
    RAISE EXCEPTION 'Six-argument wrapper must call core, not legacy mode-less RPC';
  END IF;

  IF position('private.krim_create_global_shipment_core' IN v_seven)=0
     OR position('public.krim_create_global_shipment_from_places(' IN v_seven)>0 THEN
    RAISE EXCEPTION 'Seven-argument wrapper must call core directly';
  END IF;

  IF position('private.krim_create_global_shipment_core' IN v_idempotent)=0
     OR position('booking_request_id' IN v_idempotent)=0 THEN
    RAISE EXCEPTION 'Idempotent entry point must pass request UUID into atomic core';
  END IF;
END $$;
ROLLBACK;

-- Behavioural and ACL tests are specified in the paired remediation document.
