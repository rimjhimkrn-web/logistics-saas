-- Harden the two customer intake SECURITY DEFINER functions.
-- Empty search_path prevents object shadowing; all application objects are schema-qualified.
-- Built-in functions and types resolve through implicit pg_catalog lookup.
CREATE OR REPLACE FUNCTION public.krim_internal_qualify_customer_request(
  p_customer_profile_id bigint,
  p_request_id bigint
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  r public.krim_customer_service_requests%ROWTYPE;
  v_case_id bigint;
  v_missing jsonb := '[]'::jsonb;
  v_reasons jsonb := '[]'::jsonb;
  v_status text := 'qualified';
  v_result text := 'qualified';
BEGIN
  IF p_customer_profile_id IS NULL OR p_request_id IS NULL THEN
    RAISE EXCEPTION 'Customer profile and request are required';
  END IF;

  SELECT * INTO r
  FROM public.krim_customer_service_requests
  WHERE id = p_request_id
    AND customer_profile_id = p_customer_profile_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Service request not found';
  END IF;

  IF r.status IN ('cancelled', 'rejected') THEN
    RAISE EXCEPTION 'Service request cannot be qualified in its current status';
  END IF;

  IF r.request_type NOT IN ('quote', 'shipment', 'general') THEN
    RAISE EXCEPTION 'Unsupported request type';
  END IF;

  IF r.origin_location_id IS NULL THEN
    v_missing := v_missing || pg_catalog.jsonb_build_array('origin_location_id');
  END IF;

  IF r.destination_location_id IS NULL THEN
    v_missing := v_missing || pg_catalog.jsonb_build_array('destination_location_id');
  END IF;

  IF r.transport_mode_code IS NULL OR pg_catalog.nullif(pg_catalog.btrim(r.transport_mode_code), '') IS NULL THEN
    v_missing := v_missing || pg_catalog.jsonb_build_array('transport_mode_code');
  END IF;

  IF r.cargo_weight IS NULL OR r.cargo_weight <= 0 THEN
    v_missing := v_missing || pg_catalog.jsonb_build_array('cargo_weight');
  END IF;

  IF r.cargo_weight_unit IS NULL OR pg_catalog.nullif(pg_catalog.btrim(r.cargo_weight_unit), '') IS NULL THEN
    v_missing := v_missing || pg_catalog.jsonb_build_array('cargo_weight_unit');
  END IF;

  IF r.requested_service_date IS NULL THEN
    v_missing := v_missing || pg_catalog.jsonb_build_array('requested_service_date');
  END IF;

  IF pg_catalog.jsonb_array_length(v_missing) > 0 THEN
    v_status := 'needs_information';
    v_result := 'needs_information';
  ELSE
    v_reasons := v_reasons || pg_catalog.jsonb_build_array('required shipment information is present');
  END IF;

  INSERT INTO public.krim_customer_qualification_cases(
    customer_profile_id, qualification_level, status, demand_type,
    transport_mode_code, estimated_volume, volume_unit, required_service_date,
    qualification_reasons, missing_information, automated_result, created_at, updated_at
  )
  VALUES (
    p_customer_profile_id, 'standard', v_status, r.request_type,
    r.transport_mode_code, r.cargo_weight, r.cargo_weight_unit, r.requested_service_date,
    v_reasons, v_missing, v_result, pg_catalog.now(), pg_catalog.now()
  )
  RETURNING id INTO v_case_id;

  UPDATE public.krim_customer_service_requests
  SET qualification_case_id = v_case_id,
      status = CASE WHEN v_status = 'qualified' THEN 'qualified' ELSE 'qualifying' END,
      updated_at = pg_catalog.now()
  WHERE id = p_request_id;

  UPDATE public.krim_customer_acquisition_profiles
  SET qualification_status = CASE WHEN v_status = 'qualified' THEN 'qualified' ELSE 'needs_information' END,
      updated_at = pg_catalog.now()
  WHERE customer_profile_id = p_customer_profile_id;

  RETURN pg_catalog.jsonb_build_object(
    'status', v_status,
    'qualification_result', v_result,
    'request_id', p_request_id,
    'qualification_case_id', v_case_id,
    'missing_information', v_missing
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.krim_submit_customer_service_request(
  p_request_type text,
  p_origin_location_id bigint DEFAULT NULL,
  p_destination_location_id bigint DEFAULT NULL,
  p_transport_mode_code text DEFAULT NULL,
  p_cargo_weight numeric DEFAULT NULL,
  p_cargo_weight_unit text DEFAULT NULL,
  p_requested_service_date date DEFAULT NULL,
  p_notes text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_profile_id bigint;
  v_workspace_status text;
  v_account_status text;
  v_request_id bigint;
  v_reference text;
  v_qualification jsonb;
  v_request_type text := pg_catalog.lower(pg_catalog.btrim(pg_catalog.coalesce(p_request_type, '')));
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION USING errcode = '28000', message = 'Authentication required';
  END IF;

  IF v_request_type NOT IN ('quote', 'shipment', 'general') THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'Unsupported request type';
  END IF;

  SELECT cil.customer_profile_id INTO v_profile_id
  FROM public.krim_customer_identity_links cil
  WHERE cil.user_id = v_user_id AND cil.identity_status = 'verified'
  LIMIT 1;

  IF v_profile_id IS NULL THEN
    RAISE EXCEPTION USING errcode = '42501', message = 'Active customer identity not found';
  END IF;

  SELECT cwp.workspace_status, cwp.account_status
  INTO v_workspace_status, v_account_status
  FROM public.krim_customer_workspace_profiles cwp
  WHERE cwp.customer_profile_id = v_profile_id;

  IF v_workspace_status IS DISTINCT FROM 'active'
     OR v_account_status IS DISTINCT FROM 'active' THEN
    RAISE EXCEPTION USING errcode = '42501', message = 'Customer workspace is not active';
  END IF;

  IF p_cargo_weight IS NOT NULL AND p_cargo_weight <= 0 THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'Cargo weight must be greater than zero';
  END IF;

  IF p_requested_service_date IS NOT NULL AND p_requested_service_date < pg_catalog.current_date THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'Requested service date cannot be in the past';
  END IF;

  IF pg_catalog.length(pg_catalog.coalesce(p_notes, '')) > 2000 THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'Notes must be 2000 characters or fewer';
  END IF;

  IF p_origin_location_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.krim_locations l
    WHERE l.id = p_origin_location_id AND pg_catalog.coalesce(l.is_active, true)
  ) THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'Origin location is not active or does not exist';
  END IF;

  IF p_destination_location_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.krim_locations l
    WHERE l.id = p_destination_location_id AND pg_catalog.coalesce(l.is_active, true)
  ) THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'Destination location is not active or does not exist';
  END IF;

  v_reference := 'SR-' || pg_catalog.to_char(pg_catalog.clock_timestamp(), 'YYYYMMDDHH24MISSMS') || '-' ||
    pg_catalog.upper(pg_catalog.substr(pg_catalog.md5(v_user_id::text || pg_catalog.clock_timestamp()::text), 1, 8));

  INSERT INTO public.krim_customer_service_requests(
    customer_profile_id, request_type, request_reference, status,
    origin_location_id, destination_location_id, transport_mode_code,
    cargo_weight, cargo_weight_unit, requested_service_date, notes, metadata,
    created_at, updated_at
  )
  VALUES (
    v_profile_id, v_request_type, v_reference, 'qualifying',
    p_origin_location_id, p_destination_location_id,
    pg_catalog.nullif(pg_catalog.upper(pg_catalog.btrim(p_transport_mode_code)), ''),
    p_cargo_weight, pg_catalog.nullif(pg_catalog.lower(pg_catalog.btrim(p_cargo_weight_unit)), ''),
    p_requested_service_date, pg_catalog.nullif(pg_catalog.btrim(p_notes), ''),
    pg_catalog.jsonb_build_object('submitted_by_user_id', v_user_id, 'request_channel', 'customer_workspace'),
    pg_catalog.now(), pg_catalog.now()
  )
  RETURNING id INTO v_request_id;

  v_qualification := public.krim_internal_qualify_customer_request(v_profile_id, v_request_id);

  IF v_request_type = 'quote' THEN
    INSERT INTO public.krim_customer_acquisition_events(
      customer_profile_id, event_type, source_type, source_reference, occurred_at, metadata
    ) VALUES (
      v_profile_id, 'quote_requested', 'direct', v_reference, pg_catalog.now(),
      pg_catalog.jsonb_build_object('request_id', v_request_id, 'request_type', v_request_type)
    );
  ELSIF v_request_type = 'shipment' THEN
    INSERT INTO public.krim_customer_acquisition_events(
      customer_profile_id, event_type, source_type, source_reference, occurred_at, metadata
    ) VALUES (
      v_profile_id, 'shipment_requested', 'direct', v_reference, pg_catalog.now(),
      pg_catalog.jsonb_build_object('request_id', v_request_id, 'request_type', v_request_type)
    );
  END IF;

  INSERT INTO public.krim_audit_events(
    actor_user_id, organization_id, event_type, entity_type, entity_id, source, metadata, created_at
  )
  SELECT v_user_id, cwp.organization_id, 'customer.service_request.submitted',
    'customer_service_request', v_request_id, 'customer_workspace',
    pg_catalog.jsonb_build_object(
      'request_reference', v_reference, 'request_type', v_request_type, 'qualification', v_qualification
    ),
    pg_catalog.now()
  FROM public.krim_customer_workspace_profiles cwp
  WHERE cwp.customer_profile_id = v_profile_id;

  RETURN pg_catalog.jsonb_build_object(
    'status', 'submitted',
    'request_id', v_request_id,
    'request_reference', v_reference,
    'qualification', v_qualification
  );
END;
$function$;
