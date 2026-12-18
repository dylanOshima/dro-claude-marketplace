const assert = require('assert');
const fs = require('fs');
const path = require('path');

const dir = path.join(__dirname, '..');
const frame = fs.readFileSync(path.join(dir, 'frame-template.html'), 'utf-8');
const fragment = fs.readFileSync(path.join(__dirname, 'mix-and-match.html'), 'utf-8');

// mirror server.cjs wrapInFrame
const wrapped = frame.replace('<!-- CONTENT -->', fragment);
assert.ok(wrapped.includes('data-phase-marker'), 'marker present after wrap');
assert.ok(wrapped.includes('id="phase-stepper"'), 'stepper present');
assert.ok(wrapped.includes('data-group="palette"'), 'palette group present');
assert.ok(wrapped.includes('data-group="type"'), 'type group present');

// exercise the pure summary with the fixture's intended composite pick (palette B + type A)
const code = fs.readFileSync(path.join(dir, 'helper.js'), 'utf-8');
const window = { location: { host: 'localhost' } };
const documentStub = {
  addEventListener() {}, getElementById() { return null; }, querySelector() { return null; }
};
const fn = new Function('window', 'document', 'WebSocket', 'setTimeout', code);
fn(window, documentStub, function () { this.send = () => {}; }, () => {});
assert.strictEqual(
  window.brandy.computeSelectionSummary([{ group: 'palette', label: 'B' }, { group: 'type', label: 'A' }]),
  'Palette: B · Type: A'
);
console.log('check-fixture.cjs: OK');
