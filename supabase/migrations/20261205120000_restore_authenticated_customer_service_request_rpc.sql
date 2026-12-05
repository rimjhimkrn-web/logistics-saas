-- Restore the intended authenticated-customer entry point for service requests.
-- The RPC is SECURITY DEFINER and performs its own auth.uid(), verified identity,
-- active workspace, field validation, qualification, and audit checks.
-- Keep the internal qualification helper service-role-only.
REVOKE ALL ON FUNCTION public.krim_submit_customer_service_request(
  text, bigint, bigint, text, numeric, text, date, text
) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.krim_submit_customer_service_request(
  text, bigint, bigint, text, numeric, text, date, text
) FROM anon;

GRANT EXECUTE ON FUNCTION public.krim_submit_customer_service_request(
  text, bigint, bigint, text, numeric, text, date, text
) TO authenticated;

REVOKE ALL ON FUNCTION public.krim_internal_qualify_customer_request(
  bigint, bigint
) FROM PUBLIC;

REVOKE ALL ON FUNCTION public.krim_internal_qualify_customer_request(
  bigint, bigint
) FROM anon;

REVOKE ALL ON FUNCTION public.krim_internal_qualify_customer_request(
  bigint, bigint
) FROM authenticated;
