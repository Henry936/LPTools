// Monthly snapshots per wallet. Run: node tests/monthly-snapshots.test.js   (all figures are made up)
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const h = fs.readFileSync(path.join(__dirname, '..', 'LPTool.html'), 'utf8');
const { nmFirst, nmMerge, nmRows } = new Function(h.split('// NM-MATH-START')[1].split('// NM-MATH-END')[0] + '; return { nmFirst, nmMerge, nmRows };')();
const D = (d, avg, more) => ({ d, avg, ...more }), M = (d, v) => ({ d, v });

test('the average on the first day of each month with a reading is taken, with its split', () => {
  const m = nmFirst([D('2026-01-01', 110, { val: 999, lp: 60.004, idle: 50, cv: 0, aprAvg: 0.1, apr: 0.2 }), D('2026-01-31', 100), D('2026-02-03', 130), D('2026-02-20', 120)]);
  assert.deepEqual(m, { '2026-01': { d: '2026-01-01', v: 110, lp: 60, idle: 50, apr: 0.1 }, '2026-02': { d: '2026-02-03', v: 130 } });
});
test('days without a value are skipped', () => assert.deepEqual(nmFirst([D('2026-01-01', 0), D('2026-01-02', null), D('2026-01-03', 100)]), { '2026-01': M('2026-01-03', 100) }));
test('a snapshot is saved once its day is over', () => {
  const s = {}; assert.equal(nmMerge(s, { '2026-01': M('2026-01-01', 1), '2026-02': M('2026-02-01', 2) }, '2026-02-01'), 1);
  assert.deepEqual(Object.keys(s), ['2026-01']);
});
test('a saved month stays as it was, unless an earlier day of it turns up', () => {
  const s = { '2026-01': M('2026-01-05', 100) };
  assert.equal(nmMerge(s, { '2026-01': M('2026-01-05', 999) }, '2026-03-09'), 0);
  assert.equal(nmMerge(s, { '2026-01': M('2026-01-10', 999) }, '2026-03-09'), 0);
  assert.equal(nmMerge(s, {}, '2026-03-09'), 0); assert.equal(s['2026-01'].v, 100);
  assert.equal(nmMerge(s, { '2026-01': M('2026-01-01', 105) }, '2026-03-09'), 1); assert.equal(s['2026-01'].v, 105);
});
test('damaged backup entries are ignored', () => {
  const s = {}; assert.equal(nmMerge(s, { x: M('x', 1), '2026-01': null, '2026-02': M('2026-01-31', 5), '2026-03': { d: '2026-03-31' } }, '2026-06-09'), 0);
  assert.equal(nmMerge(s, undefined, '2026-06-09'), 0); assert.deepEqual(s, {});
});
test('newest first, each with its change against the month before, across a new year', () => {
  const [jan, dec] = nmRows({ '2025-12': M('2025-12-01', 50), '2026-01': M('2026-01-01', 40) });
  assert.equal(jan.k, '2026-01'); assert.equal(jan.v, 40); assert.deepEqual(jan.chg, { c: -10, p: -20 }); assert.equal(dec.chg, null);
});
test('no change is shown across a missing month', () => assert.equal(nmRows({ '2026-01': M('2026-01-01', 100), '2026-03': M('2026-03-01', 110) })[0].chg, null));
test('a wallet without snapshots has no rows', () => assert.deepEqual(nmRows({}), []));
