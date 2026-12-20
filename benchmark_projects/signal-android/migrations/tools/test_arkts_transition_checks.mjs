import test from 'node:test';
import assert from 'node:assert/strict';
import { subset } from './arkts_transition_checks.mjs';

test('canonical dotted keys resolve nested states and retain false/null values', () => {
  const actual = { payment: { showSpinner: false }, flow: { aci: null } };
  assert.equal(subset(actual, { 'payment.showSpinner': false, 'flow.aci': null }), true);
  assert.equal(subset(actual, { 'payment.showSpinner': true }), false);
  assert.equal(subset(actual, { 'missing.state': null }), false);
});

test('literal dotted keys take precedence and ordered observations remain exact', () => {
  assert.equal(subset({ 'payment.spinner': true, payment: { spinner: false } }, { 'payment.spinner': true }), true);
  assert.equal(subset([{ state: 1 }, { state: 2 }], [{ state: 2 }, { state: 1 }]), false);
  assert.equal(subset([{ state: 1 }, { state: 2 }], [{ state: 1 }]), false);
});
