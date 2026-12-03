import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const sql = readFileSync(
  new URL('../../docs/proposals/KRIM-P0-DRIVER-TRIP-EVENT-EXACT-DRIVER-AUTHORIZATION-REMEDIATION-2026-12-03.sql', import.meta.url),
  'utf8'
);

const helperStart = sql.indexOf('CREATE OR REPLACE FUNCTION private.krim_driver_trip_event_authorization_is_current');
const rpcStart = sql.indexOf('CREATE OR REPLACE FUNCTION public.krim_driver_record_trip_event');
assert.notEqual(helperStart, -1, 'new exact-driver helper must be present');
assert.notEqual(rpcStart, -1, 'paired public RPC must be present');
const helper = sql.slice(helperStart, rpcStart);
const rpc = sql.slice(rpcStart);

test('proposal retains the shared generic helper and adds exact driver identity', () => {
  assert.match(helper, /private\.krim_leg_dispatch_authorization_is_current\(/);
  assert.match(helper, /da\.id\s*=\s*p_driver_assignment_id/);
  assert.match(helper, /da\.user_id\s*=\s*p_driver_user_id/);
  assert.match(helper, /da\.partner_assignment_id\s*=\s*p_partner_assignment_id/);
  assert.match(helper, /da\.shipment_id\s*=\s*p_shipment_id/);
  assert.match(helper, /da\.shipment_leg_id\s*=\s*p_shipment_leg_id/);
  assert.match(helper, /da\.organization_id\s*=\s*p_partner_organization_id/);
});

test('helper checks current driver, licence, identity evidence and vehicle', () => {
  for (const pattern of [
    /lower\(member\.role\)='driver'/,
    /lower\(member\.status\)='active'/,
    /dp\.verification_status IN \('verified','approved'\)/,
    /dp\.licence_expiry_date>current_date/,
    /document_type='licence_front'/,
    /document_type='licence_back'/,
    /document_type='identity_document'/,
    /doc\.user_id=dp\.user_id/,
    /doc\.organization_id=dp\.organization_id/,
    /vd\.organization_id=vehicle\.organization_id/,
    /vehicle\.verification_status='verified'/,
    /vehicle\.operational_status='active'/,
    /vb\.driver_profile_id=dp\.id/,
    /vb\.status='active'/,
    /req\.is_required/
  ]) assert.match(helper, pattern);
});

test('public RPC uses exact helper for pickup and transit', () => {
  assert.match(rpc, /private\.krim_driver_trip_event_authorization_is_current\(/);
  assert.match(rpc, /p_assignment_id,v_user/);
  assert.match(rpc, /v_transport_mode IS DISTINCT FROM 'ROAD'/);
});

test('idempotent returns occur after exact-driver currentness check', () => {
  const authCall = rpc.indexOf('private.krim_driver_trip_event_authorization_is_current(');
  const duplicateReturn = rpc.indexOf("e.event_type='pickup') THEN");
  assert.ok(authCall >= 0 && duplicateReturn > authCall);
  assert.match(rpc.slice(duplicateReturn - 1000, duplicateReturn), /current exact-leg dispatch authorization/i);
});

test('exceptions remain outside the dispatch gate and delivery remains prohibited', () => {
  assert.match(rpc, /p_event_type NOT IN \('pickup','in_transit','exception'\)/);
  assert.match(rpc, /Delivery completion is recorded only after authorized POD verification/);
  const eventGate = rpc.indexOf("IF p_event_type IN ('pickup','in_transit')");
  const exceptionBranch = rpc.indexOf("ELSE\n  IF length(v_event_notes)<3");
  assert.ok(eventGate >= 0 && exceptionBranch > eventGate);
});

test('transaction preserves security-definer and empty search_path declarations', () => {
  assert.match(helper, /LANGUAGE sql\s+STABLE\s+SECURITY DEFINER\s+SET search_path TO ''/);
  assert.match(rpc, /SECURITY DEFINER\s+SET search_path TO ''/);
  assert.match(sql, /BEGIN;/);
  assert.match(sql, /COMMIT;/);
});
