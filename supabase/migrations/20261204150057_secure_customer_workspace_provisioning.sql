-- Secure customer provisioning through a verified-auth Edge Function.
-- The browser must never receive permission to call this service-only primitive.
CREATE OR REPLACE FUNCTION public.krim_provision_customer_organization_for_user(
  p_user_id uuid,
  p_legal_name text
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_organization_id bigint;
  v_owner_role_id bigint;
  v_legal_name text := nullif(pg_catalog.btrim(p_legal_name), '');
  v_customer_count integer;
  v_other_count integer;
  v_owner_assignment_exists boolean;
BEGIN
  IF p_user_id IS NULL THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'User identifier is required';
  END IF;
  IF v_legal_name IS NULL OR pg_catalog.char_length(v_legal_name) < 2 OR pg_catalog.char_length(v_legal_name) > 200 THEN
    RAISE EXCEPTION USING errcode = '22023', message = 'Organization name must be between 2 and 200 characters';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('krim-customer:' || p_user_id::text)::bigint
  );

  SELECT
    pg_catalog.count(*) FILTER (
      WHERE o.organization_type IN ('customer', 'enterprise')
    )::integer,
    pg_catalog.count(*) FILTER (
      WHERE o.organization_type NOT IN ('customer', 'enterprise')
         OR o.organization_type IS NULL
    )::integer
  INTO v_customer_count, v_other_count
  FROM public.krim_organization_members m
  JOIN public.krim_organizations o ON o.id = m.organization_id
  WHERE m.user_id = p_user_id
    AND m.status = 'active'
    AND o.status = 'active';

  IF v_other_count > 0 THEN
    RAISE EXCEPTION USING errcode = '42501',
      message = 'This account already has a different active KRIM workspace. Contact support before creating a customer workspace.';
  END IF;

  IF v_customer_count > 1 THEN
    RAISE EXCEPTION USING errcode = '23505',
      message = 'Multiple active customer workspaces are linked to this account. Contact KRIM support.';
  END IF;

  SELECT r.id INTO v_owner_role_id
  FROM public.krim_security_roles r
  WHERE r.role_code = 'organization_owner'
  LIMIT 1;

  IF v_owner_role_id IS NULL THEN
    RAISE EXCEPTION USING errcode = '55000',
      message = 'Required organization_owner role is not configured';
  END IF;

  IF v_customer_count = 1 THEN
    SELECT o.id INTO v_organization_id
    FROM public.krim_organization_members m
    JOIN public.krim_organizations o ON o.id = m.organization_id
    WHERE m.user_id = p_user_id
      AND m.status = 'active'
      AND m.role = 'owner'
      AND o.status = 'active'
      AND o.organization_type IN ('customer', 'enterprise')
    LIMIT 1;

    IF v_organization_id IS NULL THEN
      RAISE EXCEPTION USING errcode = '42501',
        message = 'Existing customer workspace membership is not an active owner membership';
    END IF;

    SELECT EXISTS (
      SELECT 1
      FROM public.krim_user_role_assignments ura
      WHERE ura.user_id = p_user_id
        AND ura.organization_id = v_organization_id
        AND ura.role_id = v_owner_role_id
        AND ura.is_active = true
    ) INTO v_owner_assignment_exists;

    IF NOT v_owner_assignment_exists THEN
      RAISE EXCEPTION USING errcode = '42501',
        message = 'Existing customer workspace is missing its active organization_owner role assignment';
    END IF;

    RETURN v_organization_id;
  END IF;

  INSERT INTO public.krim_organizations (
    organization_type, legal_name, display_name, status
  ) VALUES (
    'customer', v_legal_name, v_legal_name, 'active'
  )
  RETURNING id INTO v_organization_id;

  INSERT INTO public.krim_organization_members (
    organization_id, user_id, role, status
  ) VALUES (
    v_organization_id, p_user_id, 'owner', 'active'
  );

  INSERT INTO public.krim_user_role_assignments (
    user_id, organization_id, role_id, is_active, assigned_by
  ) VALUES (
    p_user_id, v_organization_id, v_owner_role_id, true, p_user_id
  )
  ON CONFLICT (user_id, organization_id, role_id) DO NOTHING;

  INSERT INTO public.krim_audit_events (
    actor_user_id, organization_id, event_type, entity_type, entity_id, source, metadata
  ) VALUES (
    p_user_id, v_organization_id, 'customer.organization.provisioned',
    'organization', v_organization_id::text, 'customer_onboarding',
    pg_catalog.jsonb_build_object('organization_type', 'customer', 'provisioning_method', 'verified_edge_function')
  );

  RETURN v_organization_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.krim_provision_customer_organization_for_user(uuid, text) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.krim_provision_customer_organization_for_user(uuid, text) FROM anon;
REVOKE ALL ON FUNCTION public.krim_provision_customer_organization_for_user(uuid, text) FROM authenticated;
GRANT EXECUTE ON FUNCTION public.krim_provision_customer_organization_for_user(uuid, text) TO service_role;
