# KRIM P0 — Country Catalogue Field-Level Provenance Plan

**Date:** 2026-12-01

## Authoritative source check

The United Nations Statistics Division M49 overview publishes country/area names, M49 numeric codes, ISO alpha-2 and alpha-3 codes, and regional/subregional classifications in one authoritative table.

Verified rows:
- Germany: DE / DEU / 276; Europe (150), Western Europe (155).
- Singapore: SG / SGP / 702; Asia (142), South-eastern Asia (035).
- South Africa: ZA / ZAF / 710; Africa (002), Sub-Saharan Africa (202), Southern Africa (018).

Source: https://unstats.un.org/unsd/methodology/m49/overview/

## Safe minimum catalogue row

For any future staging seed, the UN-backed fields can be populated from this source: code, iso2_code, name, iso3_code, iso_numeric_code, m49_region_code, m49_subregion_code, region_name and subregion_name. Preserve the M49 numeric code as a three-character string (including leading zeroes where applicable).

Do not copy production country IDs. Do not fill optional phone code, currency, time zone, capital, official-language list, or internet domain solely from the old DataHub source label. These require their own source authority and version date. Where not yet verified, leave nullable fields NULL and use the schema default for official_languages; do not invent values.

Catalogue is not market availability: keep country is_active aligned with a separately reviewed country-catalogue decision; never use it to activate KRIM services, markets or corridors. South Africa is inactive in production and should remain inactive unless separately approved.

## Field-specific authority candidates

- Currency codes: ISO 4217 / ISO maintenance agency SIX; https://www.iso.org/iso-4217-currency-codes.html
- International calling codes: ITU National Numbering Plans; https://www.itu.int/ITU-T/inr/nnp/
- Country-code top-level domains: IANA Root Zone Database; https://www.iana.org/domains/root/db
- Time-zone identifiers: IANA Time Zone Database; https://www.iana.org/time-zones

These sources identify suitable authorities; field values still need to be checked against the current dataset/version at implementation time.

## Decision

Country metadata provenance is partially closed for ISO/M49 identity and regional fields, not for all optional metadata. A future staging-only baseline may use a sparse, source-backed country row rather than copying unverified optional fields, subject to a reviewed migration, exact-schema disposable replay and rollback plan. No live DB changes were made.