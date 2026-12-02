// ABOUTME: Checks how the CLI passes the requested package and country to the scorer.
// ABOUTME: Uses an isolated client so the test runs without contacting Google Play.
'use strict';

const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const test = require('node:test');

test('passes a scalar package ID and the requested country', (t) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'score-app-test-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const cli = path.join(dir, 'score-app.js');
  fs.copyFileSync(require.resolve('../score-app.js'), cli);
  fs.writeFileSync(path.join(dir, 'index.js'), `
    module.exports = (store, { country }) => ({
      visibility: async (id) => ({ store, country, id })
    });
  `);
  const output = execFileSync(process.execPath, [cli, 'org.example.app', 'rs']);
  assert.deepEqual(JSON.parse(output), { store: 'gplay', country: 'rs', id: 'org.example.app' });
});
