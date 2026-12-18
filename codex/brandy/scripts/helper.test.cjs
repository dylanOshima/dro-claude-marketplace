const assert = require('assert');
const fs = require('fs');
const path = require('path');

// Load helper.js in a minimal sandbox that stubs the browser globals it touches
// at load time, then capture window.brandy.
function loadHelper() {
  const code = fs.readFileSync(path.join(__dirname, 'helper.js'), 'utf-8');
  const window = { location: { host: 'localhost' } };
  const documentStub = { addEventListener() {}, getElementById() { return null; } };
  const WebSocketStub = function () { this.readyState = 0; this.send = () => {}; };
  WebSocketStub.OPEN = 1;
  const fn = new Function('window', 'document', 'WebSocket', 'setTimeout', code);
  fn(window, documentStub, WebSocketStub, () => {});
  return window.brandy;
}

const brandy = loadHelper();
const summary = brandy.computeSelectionSummary;

// empty
assert.strictEqual(summary([]), '');

// ungrouped legacy: single
assert.strictEqual(summary([{ group: null, label: 'Bold & Modern' }]), 'Bold & Modern selected');

// ungrouped legacy: multi
assert.strictEqual(
  summary([{ group: null, label: 'A' }, { group: null, label: 'B' }]),
  '2 selected'
);

// grouped composite, first-seen order, Title-Cased group names
assert.strictEqual(
  summary([{ group: 'palette', label: 'B' }, { group: 'type', label: 'A' }]),
  'Palette: B · Type: A'
);

// later pick in same group replaces the segment's label (last wins for that group)
assert.strictEqual(
  summary([{ group: 'palette', label: 'B' }, { group: 'palette', label: 'C' }]),
  'Palette: C'
);

console.log('helper.test.cjs: all assertions passed');
