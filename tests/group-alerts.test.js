// Smart Wallets group move alerts: who entered what, and when that makes an alert. Run: node tests/group-alerts.test.js
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const h = fs.readFileSync(path.join(__dirname, '..', 'LPTool.html'), 'utf8');
const { gaEntries, gaFind } = new Function(h.split('// SW-GROUP-START')[1].split('\n').slice(1).join('\n').split('// SW-GROUP-END')[0] + '; return { gaEntries, gaFind };')();
const D = 86400e3, NOW = 100 * D, O = { n: 3, days: 2, min: 1000 };
const P = (id, v, more) => ({ id, v, k: 'Loop', pr: 'Morpho', ch: 'base', nm: id, apr: 5, ...more });
const S = (ago, pos, more) => ({ t: NOW - ago * D, pos, ...more });
const ids = (snaps, o = O) => gaEntries(snaps, o, NOW).map(e => e.id);
const entered = (v = 5000, ago = 0.5) => [S(ago + 2, []), S(ago + 1, []), S(ago, [P('x', v)])];
const find = (snaps, moves = [], now = NOW, o = O) => gaFind(Object.keys(snaps).map(a => ({ a })), snaps, moves, o, now);

test('a position not in earlier scans is an entry; one already held is not', () => {
  assert.deepEqual(ids(entered()), ['x']);
  assert.deepEqual(ids([S(2, [P('x', 5000)]), S(1, [P('x', 5000)]), S(0, [P('x', 9000)])]), []);
});
test('two earlier scans are needed, and failed or cut-short ones do not count', () => {
  assert.deepEqual(ids([S(1, []), S(0, [P('x', 5000)])]), []);
  assert.deepEqual(ids([S(2, [], { err: 'x' }), S(1, []), S(0, [P('x', 5000)])]), []);
  assert.deepEqual(ids([S(2, []), S(1, [], { cut: true }), S(0, [P('x', 5000)])]), []);
});
test('a position missing from one scan does not look new when it comes back', () => {
  assert.deepEqual(ids([S(3, [P('x', 5000)]), S(2, []), S(1, [P('x', 5000)]), S(0, [P('x', 5000)])]), []);
  assert.deepEqual(ids([S(5, [P('x', 5000)]), S(3, []), S(2, []), S(1, []), S(0, [P('x', 5000)])]), []);
});
test('coming back after more than a week is an entry', () => assert.deepEqual(ids([S(9, [P('x', 5000)]), S(2, []), S(1, []), S(0, [P('x', 5000)])]), ['x']));
test('size: below the minimum is ignored, drifting over it is not an entry, topping up dust is', () => {
  assert.deepEqual(ids(entered(900)), []);
  assert.deepEqual(ids([S(2, [P('x', 950)]), S(1, [P('x', 980)]), S(0, [P('x', 1050)])]), []);
  assert.deepEqual(ids([S(2, [P('x', 5)]), S(1, [P('x', 5)]), S(0, [P('x', 1050)])]), ['x']);
  assert.deepEqual(ids([S(2, []), S(1, []), S(0, [P('x', 600), P('x', 600)])]), ['x']); // two ranges in one pool
});
test('a wallet that already left is not counted; a cut-short last scan does not mean it left', () => {
  assert.deepEqual(ids([...entered(5000, 1), S(0, [])]), []);
  assert.deepEqual(ids([...entered(5000, 1), S(0, [], { cut: true })]), ['x']);
});
test('entries older than the window are left out', () => assert.deepEqual(ids(entered(5000, 2.5)), []));
test('v4 positions found late by the background search are not entries', () => {
  const v4 = [P('x', 5000, { k: 'LP', pr: 'Uniswap v4' })], late = 'Still searching for older Uniswap v4 positions; it carries on at the next scan.';
  assert.deepEqual(ids([S(2, []), S(1, [], { hunt: true }), S(0, v4)]), []);
  assert.deepEqual(ids([S(2, []), S(1, [], { notes: [late] }), S(0, v4)]), []);
  assert.deepEqual(ids([S(2, []), S(1, []), S(0, v4)]), ['x']);
});
test('a protocol the page has just learned to read does not make old positions look new', () => {
  assert.deepEqual(ids([S(2, []), S(1, [], { cv: 1 }), S(0, [P('x', 5000)], { cv: 2 })]), []);
  assert.deepEqual(ids([S(2, []), S(1, [], { cv: 1 }), S(0, [P('x', 5000)], { cv: 1 })]), ['x']); // scans saved before cv count as 1
});
test('three wallets make one move, two do not', () => {
  assert.equal(find({ a: entered(), b: entered() }).fresh.length, 0);
  const { fresh } = find({ a: entered(2000), b: entered(9000), c: entered(4000) });
  assert.equal(fresh.length, 1); assert.deepEqual(fresh[0].ws.map(w => w.a), ['b', 'c', 'a']); assert.equal(fresh[0].x.nm, 'x');
});
test('the same move never alerts twice; later wallets join it', () => {
  const s = { a: entered(), b: entered(), c: entered() }, m = find(s).fresh;
  let r = find(s, m); assert.equal(r.fresh.length + r.joined.length, 0);
  s.d = entered(); r = find(s, m); assert.equal(r.fresh.length, 0); assert.deepEqual(r.joined[0][1].map(w => w.a), ['d']);
  m[0].ws.push(...r.joined[0][1]); r = find(s, m); assert.equal(r.fresh.length + r.joined.length, 0);
  r = find(s, m, NOW, { ...O, days: 7 }); assert.equal(r.fresh.length + r.joined.length, 0); // a longer window doesn't repeat it
});
test('three different wallets after the window make a new move', () => {
  const s = { d: entered(), e: entered(), f: entered() }, old = [{ id: 'x', t: NOW - 3 * D, ws: [{ a: 'a', t: 1 }, { a: 'b', t: 1 }, { a: 'c', t: 1 }], x: {} }];
  assert.equal(find(s, old).fresh.length, 1);
});
test('the wallet links stay out of a rolled-up row when only the wallet has a page', () => {
  const e = [S(2, []), S(1, []), S(0, [P('x', 5000, { u: 'https://a/0xme', pu: '' })])];
  assert.equal(find({ a: e, b: e, c: e }).fresh[0].x.pu, '');
});
