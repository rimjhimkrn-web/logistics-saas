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

-- The internal qualification helper's service_role-only ACL is already established
-- by its owning migration; do not guess its overloaded signature here.
