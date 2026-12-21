// Uniswap v4 background search: block ranges left to search. Run: node tests/v4-gaps.test.js
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const h = fs.readFileSync(path.join(__dirname, '..', 'LPTool.html'), 'utf8');
const { gapAdd, gapCut, gapLeft, gapNext } = new Function(h.split('// V4-GAPS-START')[1].split('\n').slice(1).join('\n').split('// V4-GAPS-END')[0] + '; return { gapAdd, gapCut, gapLeft, gapNext };')();
const saidSpan = new Function(h.match(/const saidSpan = [\s\S]*?\n};/)[0] + '; return saidSpan;')();
test('windows come newest first and stay inside the gaps', () => {
  assert.deepEqual(gapNext([[1, 10], [100, 124]], 10, 4), [[115, 124], [105, 114], [100, 104], [1, 10]]);
});
test('cutting a window out of order keeps the unread parts', () => {
  assert.deepEqual(gapCut([[1, 100]], 41, 60), [[1, 40], [61, 100]]);
  assert.deepEqual(gapCut([[1, 100]], 61, 100), [[1, 60]]);
});
test('new blocks join the gap they touch; an empty range adds nothing', () => {
  assert.deepEqual(gapAdd([[1, 10]], 11, 20), [[1, 20]]); assert.deepEqual(gapAdd([[1, 10]], 15, 20), [[1, 10], [15, 20]]); assert.deepEqual(gapAdd([[1, 10]], 5, 4), [[1, 10]]);
});
test('every block is searched exactly once, even with failed windows retried', () => {
  let g = [[1, 997], [2000, 3333]], n = 0, k = 0;
  while (g.length) for (const [a, b] of gapNext(g, 150, 2)) if (k++ % 3) { n += b - a + 1; const l = gapLeft(g); g = gapCut(g, a, b); assert.equal(l - gapLeft(g), b - a + 1); }
  assert.equal(n, 997 + 1334);
});
test("reads a node's stated limit, not the block numbers beside it", () => {
  assert.equal(saidSpan({ message: 'invalid params', rpc: { data: 'Block range too large: maximum 1500 blocks without an access key. Try [0x1965db4, 0x18f7fe4]' } }, 500000), 1500);
  assert.equal(saidSpan({ message: 'range 500000 exceeds limit of 10000' }, 500000), 10000);
  assert.equal(saidSpan({ message: 'too many results' }, 500000), null);
});
