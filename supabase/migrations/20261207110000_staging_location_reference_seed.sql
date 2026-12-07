-- Staging bootstrap reference locations for the first controlled customer journey.
-- This is a small, explicitly non-exhaustive city catalogue, not a claim of global coverage.
-- Idempotent by stable location_code; uses the existing country reference master.
WITH seed(location_code, country_iso2, city, state_region, timezone_name, latitude, longitude) AS (
  VALUES
    ('STG-IN-RANCHI', 'IN', 'Ranchi', 'Jharkhand', 'Asia/Kolkata', 23.3441::numeric, 85.3096::numeric),
    ('STG-IN-MUMBAI', 'IN', 'Mumbai', 'Maharashtra', 'Asia/Kolkata', 19.0760::numeric, 72.8777::numeric),
    ('STG-IN-DELHI', 'IN', 'New Delhi', 'Delhi', 'Asia/Kolkata', 28.6139::numeric, 77.2090::numeric),
    ('STG-AE-DUBAI', 'AE', 'Dubai', 'Dubai', 'Asia/Dubai', 25.2048::numeric, 55.2708::numeric),
    ('STG-GB-LONDON', 'GB', 'London', 'England', 'Europe/London', 51.5072::numeric, -0.1276::numeric),
    ('STG-US-NEW-YORK', 'US', 'New York', 'New York', 'America/New_York', 40.7128::numeric, -74.0060::numeric)
)
INSERT INTO public.krim_locations (
  id, country_id, city, state_region, timezone, latitude, longitude,
  location_code, location_type, is_active, created_at, updated_at
)
SELECT
  nextval('public.krim_locations_id_seq'::regclass),
  c.id, s.city, s.state_region, s.timezone_name, s.latitude, s.longitude,
  s.location_code, 'city', true, pg_catalog.now(), pg_catalog.now()
FROM seed s
JOIN public.krim_countries c ON c.iso2_code = s.country_iso2 AND c.is_active IS TRUE
WHERE NOT EXISTS (
  SELECT 1 FROM public.krim_locations existing
  WHERE existing.location_code = s.location_code
);
