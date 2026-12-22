import test from 'node:test';
import assert from 'node:assert/strict';

import { serviceIdForEmergencyCategory } from '../src/services/dispatch_service.js';

test('maps supported emergency categories and legacy labels', () => {
  assert.equal(serviceIdForEmergencyCategory('Pipe Repair'), 'plumbing');
  assert.equal(serviceIdForEmergencyCategory('Burst Pipe / Flooding'), 'plumbing');
  assert.equal(serviceIdForEmergencyCategory('Electrical Repair'), 'electrical');
  assert.equal(serviceIdForEmergencyCategory('AC Repair'), 'heating_ac');
  assert.equal(serviceIdForEmergencyCategory('Heating & AC'), 'heating_ac');
  assert.equal(serviceIdForEmergencyCategory('heating_ac'), 'heating_ac');
});

test('maps every canonical emergency service id', () => {
  for (const id of [
    'plumbing',
    'electrical',
    'heating_ac',
    'appliances',
    'carpentry',
    'painting',
  ]) {
    assert.equal(serviceIdForEmergencyCategory(id), id);
  }
});

test('rejects unsupported emergency category', () => {
  assert.equal(serviceIdForEmergencyCategory('Pet Grooming'), null);
});
