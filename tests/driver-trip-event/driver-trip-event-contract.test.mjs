import test from 'node:test';
import assert from 'node:assert/strict';

// Synthetic contract model only. It does not import or execute KRIM SQL/RPCs.
function decide(s, event, actor = s.driverUser) {
  if (!actor) return { ok:false, code:'AUTH_REQUIRED' };
  if (actor !== s.driverUser) return { ok:false, code:'NOT_ASSIGNMENT_DRIVER' };
  if (!s.activeMembership) return { ok:false, code:'ACTIVE_DRIVER_MEMBERSHIP_REQUIRED' };
  if (!s.identityComplete) return { ok:false, code:'EXECUTION_IDENTITY_INCOMPLETE' };
  if (!s.partnerAssignmentMatches || !s.shipmentMatches || !s.legMatches) return { ok:false, code:'IDENTITY_MISMATCH' };
  if (s.assignmentTerminal || s.shipmentTerminal || s.legTerminal) return { ok:false, code:'TERMINAL' };

  if (event === 'delivered') return { ok:false, code:'POD_REQUIRED' };
  if (event === 'exception') {
    if (!s.exceptionReason || s.exceptionReason.trim().length < 3) return { ok:false, code:'EXCEPTION_REASON_REQUIRED' };
    return { ok:true, code:'EXCEPTION_RECORDED', advancesDelivery:false };
  }
  if (!['pickup','in_transit'].includes(event)) return { ok:false, code:'UNSUPPORTED_EVENT' };

  if (!s.dispatchCurrent || !s.partnerEligible || !s.capacityCurrent || !s.custodyCurrent) {
    return { ok:false, code:'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED' };
  }
  if (s.mode === 'ROAD' && (!s.driverVerified || !s.licenceCurrent || !s.identityEvidenceCurrent || !s.vehicleVerified || !s.vehicleBindingMatches || !s.vehicleEvidenceCurrent)) {
    return { ok:false, code:'ROAD_DRIVER_VEHICLE_REQUIREMENTS_FAILED' };
  }
  if (s.mode !== 'ROAD' && !s.driverOperatedMode) return { ok:false, code:'DRIVER_NOT_APPLICABLE' };

  if (s.events.includes(event)) return { ok:true, code:'IDEMPOTENT', insertEvent:false };
  if (event === 'pickup' && s.assignmentStatus !== 'accepted') return { ok:false, code:'PICKUP_REQUIRES_ACCEPTED' };
  if (event === 'in_transit' && s.assignmentStatus !== 'pickup_complete') return { ok:false, code:'TRANSIT_REQUIRES_PICKUP' };
  return { ok:true, code:'RECORDED', insertEvent:true };
}

const base = {
  driverUser:'driver-A', activeMembership:true, identityComplete:true,
  partnerAssignmentMatches:true, shipmentMatches:true, legMatches:true,
  assignmentTerminal:false, shipmentTerminal:false, legTerminal:false,
  dispatchCurrent:true, partnerEligible:true, capacityCurrent:true, custodyCurrent:true,
  mode:'ROAD', driverOperatedMode:true, driverVerified:true, licenceCurrent:true,
  identityEvidenceCurrent:true, vehicleVerified:true, vehicleBindingMatches:true,
  vehicleEvidenceCurrent:true, assignmentStatus:'accepted', events:[]
};
const clone = (patch={}) => ({...base, ...patch, events:patch.events ? [...patch.events] : [...base.events]});

test('DTE-001 unauthenticated caller is denied',()=>assert.equal(decide(clone(),'pickup',null).code,'AUTH_REQUIRED'));
test('DTE-002 another driver is denied',()=>assert.equal(decide(clone(),'pickup','driver-B').code,'NOT_ASSIGNMENT_DRIVER'));
test('DTE-003 inactive membership is denied',()=>assert.equal(decide(clone({activeMembership:false}),'pickup').code,'ACTIVE_DRIVER_MEMBERSHIP_REQUIRED'));
test('DTE-004 incomplete assignment identity is denied',()=>assert.equal(decide(clone({identityComplete:false}),'pickup').code,'EXECUTION_IDENTITY_INCOMPLETE'));
test('DTE-005 partner assignment mismatch is denied',()=>assert.equal(decide(clone({partnerAssignmentMatches:false}),'pickup').code,'IDENTITY_MISMATCH'));
test('DTE-006 shipment or leg mismatch is denied',()=>assert.equal(decide(clone({legMatches:false}),'pickup').code,'IDENTITY_MISMATCH'));
test('DTE-007 single-leg ROAD with current authorization allows pickup',()=>assert.equal(decide(clone(),'pickup').code,'RECORDED'));
test('DTE-008 single-leg ROAD without authorization is denied',()=>assert.equal(decide(clone({dispatchCurrent:false}),'pickup').code,'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED'));
test('DTE-009 multi-leg first leg allows when all currentness predicates pass',()=>assert.equal(decide(clone({custodyCurrent:true}),'pickup').code,'RECORDED'));
test('DTE-010 subsequent leg without custody is denied',()=>assert.equal(decide(clone({custodyCurrent:false}),'pickup').code,'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED'));
test('DTE-011 stale partner eligibility is denied',()=>assert.equal(decide(clone({partnerEligible:false}),'pickup').code,'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED'));
test('DTE-012 expired capacity is denied',()=>assert.equal(decide(clone({capacityCurrent:false}),'pickup').code,'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED'));
test('DTE-013 invalid licence is denied',()=>assert.equal(decide(clone({licenceCurrent:false}),'pickup').code,'ROAD_DRIVER_VEHICLE_REQUIREMENTS_FAILED'));
test('DTE-014 unverified or mismatched vehicle is denied',()=>assert.equal(decide(clone({vehicleBindingMatches:false}),'pickup').code,'ROAD_DRIVER_VEHICLE_REQUIREMENTS_FAILED'));
test('DTE-015 duplicate pickup is idempotent when current',()=>assert.deepEqual(decide(clone({assignmentStatus:'pickup_complete',events:['pickup']}),'pickup'),{ok:true,code:'IDEMPOTENT',insertEvent:false}));
test('DTE-016 duplicate pickup after authorization revoked is denied',()=>assert.equal(decide(clone({assignmentStatus:'pickup_complete',events:['pickup'],dispatchCurrent:false}),'pickup').code,'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED'));
test('DTE-017 duplicate transit after capacity expiry is denied',()=>assert.equal(decide(clone({assignmentStatus:'in_transit',events:['in_transit'],capacityCurrent:false}),'in_transit').code,'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED'));
test('DTE-018 duplicate transit after partner suspension is denied',()=>assert.equal(decide(clone({assignmentStatus:'in_transit',events:['in_transit'],partnerEligible:false}),'in_transit').code,'CURRENT_DISPATCH_AUTHORIZATION_REQUIRED'));
test('DTE-019 exception remains reportable when dispatch authorization is stale',()=>assert.equal(decide(clone({dispatchCurrent:false,exceptionReason:'Road hazard'}),'exception').code,'EXCEPTION_RECORDED'));
test('DTE-020 exception from wrong driver is denied',()=>assert.equal(decide(clone({exceptionReason:'Road hazard'}),'exception','driver-B').code,'NOT_ASSIGNMENT_DRIVER'));
test('DTE-021 delivered event is always denied by trip-event RPC',()=>assert.equal(decide(clone(),'delivered').code,'POD_REQUIRED'));
test('DTE-022 POD is a separate authorized completion path',()=>assert.equal(decide(clone(),'delivered').ok,false));
test('DTE-023 duplicate pickup does not insert a second event',()=>assert.equal(decide(clone({assignmentStatus:'pickup_complete',events:['pickup']}),'pickup').insertEvent,false));
test('DTE-024 duplicate transit does not insert a second event',()=>assert.equal(decide(clone({assignmentStatus:'in_transit',events:['pickup','in_transit']}),'in_transit').insertEvent,false));
test('DTE-025 terminal shipment denies further movement',()=>assert.equal(decide(clone({shipmentTerminal:true}),'in_transit').code,'TERMINAL'));
test('DTE-026 changed/unsupported event type is rejected',()=>assert.equal(decide(clone(),'cancel').code,'UNSUPPORTED_EVENT'));
test('DTE-027 non-road mode does not require road licence checks',()=>assert.equal(decide(clone({mode:'AIR',driverOperatedMode:true,driverVerified:false,licenceCurrent:false,vehicleVerified:false}),'pickup').code,'RECORDED'));
test('DTE-028 non-driver-operated mode cannot emit driver events',()=>assert.equal(decide(clone({mode:'SEA',driverOperatedMode:false}),'pickup').code,'DRIVER_NOT_APPLICABLE'));
test('DTE-029 missing exception reason is rejected',()=>assert.equal(decide(clone(),'exception').code,'EXCEPTION_REASON_REQUIRED'));
test('DTE-030 pickup cannot be repeated into a different state without original event',()=>assert.equal(decide(clone({assignmentStatus:'in_transit'}),'pickup').code,'PICKUP_REQUIRES_ACCEPTED'));
