-- Complete the three ISO 3166-1 alpha-2 entries missing from Staging.
-- Catalogue-only: country rows remain inactive; no market, location, currency,
-- payment, route, partner capability, or operational availability is activated.
-- The 18-control country packs are copied from the existing canonical template
-- and remain research_pending / pending / unknown with no evidence or approvals.

insert into public.krim_countries (code, name, iso3_code, iso2_code, is_active)
values
  ('DE', 'Germany', 'DEU', 'DE', false),
  ('SG', 'Singapore', 'SGP', 'SG', false),
  ('ZA', 'South Africa', 'ZAF', 'ZA', false)
on conflict (code) do nothing;

insert into public.krim_country_operating_packs (jurisdiction_code, country_name)
values
  ('DE', 'Germany'),
  ('SG', 'Singapore'),
  ('ZA', 'South Africa')
on conflict (jurisdiction_code) do nothing;

do $$
begin
  if not exists (
    select 1 from public.krim_country_operating_packs
    where jurisdiction_code = 'IN'
  ) or not exists (
    select 1 from public.krim_country_pack_controls c
    join public.krim_country_operating_packs p on p.id = c.pack_id
    where p.jurisdiction_code = 'IN'
  ) then
    raise exception 'Canonical country-pack template (IN) is missing; refusing partial catalogue seed';
  end if;
end
$$;

insert into public.krim_country_pack_controls
  (pack_id, control_code, domain, title, service_scopes, mandatory)
select
  target.id,
  template.control_code,
  template.domain,
  template.title,
  template.service_scopes,
  template.mandatory
from public.krim_country_operating_packs target
cross join public.krim_country_operating_packs source_pack
join public.krim_country_pack_controls template
  on template.pack_id = source_pack.id
where target.jurisdiction_code in ('DE', 'SG', 'ZA')
  and source_pack.jurisdiction_code = 'IN'
on conflict (pack_id, control_code) do nothing;

-- Assert the new catalogue entries remain non-operational.
do $$
begin
  if exists (
    select 1 from public.krim_countries
    where code in ('DE', 'SG', 'ZA') and is_active is distinct from false
  ) then
    raise exception 'Country catalogue seed unexpectedly activated a country';
  end if;

  if exists (
    select 1 from public.krim_country_operating_packs
    where jurisdiction_code in ('DE', 'SG', 'ZA')
      and pack_status <> 'research_pending'
  ) then
    raise exception 'Country catalogue seed unexpectedly approved a country pack';
  end if;

  if exists (
    select 1
    from public.krim_country_pack_controls c
    join public.krim_country_operating_packs p on p.id = c.pack_id
    where p.jurisdiction_code in ('DE', 'SG', 'ZA')
      and (c.review_status <> 'pending' or c.applicability <> 'unknown'
        or c.source_id is not null or c.evidence_reference is not null
        or c.reviewed_by is not null or c.reviewed_at is not null)
  ) then
    raise exception 'Country catalogue seed unexpectedly approved a control';
  end if;
end
$$;
