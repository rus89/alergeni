// ABOUTME: Verifies the Play autocomplete response adapter offline.
// ABOUTME: Distinguishes an empty suggestion list from upstream failures.
'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const normalize = require('../lib/stores/normalize-suggestions');

function response(data) {
  const rpc = [['wrb.fr', 'IJ4APc', JSON.stringify(data)]];
  return { body: ")]}'\n" + JSON.stringify(rpc) };
}

test('normalizes only a null text list and preserves the rest of the response', () => {
  const empty = response([[null, ['token']]]);
  assert.deepEqual(normalize(empty), response([[[], ['token']]]));

  for (const data of [null, [[[['weather']]]], [[[]]], { unexpected: true }]) {
    const original = response(data);
    assert.deepEqual(normalize(original), response(data));
  }
});

test('invalid payloads remain errors', () => {
  assert.throws(() => normalize({ body: 'unavailable' }), SyntaxError);
});
