// P&L of the deposit open now, and which Merkl rewards are its own. Run: node tests/current-deposit.test.js
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const h = fs.readFileSync(path.join(__dirname, '..', 'LPTool.html'), 'utf8');
const { lpRunOf, lpMerklNft, lpMerklShare } = new Function(h.split('// LP-RUN-START')[1].split('\n').slice(1).join('\n').split('// LP-RUN-END')[0] + '; return { lpRunOf, lpMerklNft, lpMerklShare };')();
const c = (t, amt, tok = 'C') => ({ t, tok, side: 'c', amt }), d = (t, amt, tok = 'D') => ({ t, tok, side: 'd', amt });
const px = () => 1, run = (flows, C, D = 0, now = 100, p = px) => lpRunOf(flows, { c: { C }, d: D ? { D } : {} }, p, now);

test('one deposit, topped up and partly withdrawn, is counted whole', () => {
  const f = [c(1, 1000), d(1, 800), c(5, 500), c(9, -300), d(9, -100)], r = run(f, 1200, 700);
  assert.deepEqual(r.flows, f); assert.equal(r.earlier, false); assert.equal(r.share, 1);
});
test('closed and reopened: only the deposit since reopening', () => {
  const r = run([c(1, 1000), d(1, 800), d(20, -810), c(20, -1000), c(60, 2000), d(60, 1500)], 2000, 1501);
  assert.deepEqual(r.flows.map(f => f.t), [60, 60]); assert.equal(r.earlier, true);
});
test('interest withdrawn on closing does not hide the close, nor offset the next deposit', () => {
  const r = run([c(1, 1000), c(20, -1050), c(60, 30)], 30);
  assert.deepEqual(r.flows, [c(60, 30)]);
});
test('closed several times: the last reopening', () => assert.deepEqual(run([c(1, 10), c(2, -10), c(3, 20), c(4, -20), c(5, 30)], 30).flows, [c(5, 30)]));
test('dust under $1 left behind still counts as closed; more does not', () => {
  assert.equal(run([c(1, 1000), c(2, -999.5), c(5, 500)], 500.5).flows.length, 1);
  assert.equal(run([c(1, 1000), c(2, -900), c(5, 500)], 600).flows.length, 3);
});
test('withdrawing the original amount with the interest left in is not a close', () => {
  const f = [c(1, 1000), c(50, -1000), c(60, 10)]; // 60 of interest is still there
  assert.equal(run(f, 70).flows.length, 3);
});
test('a close and reopen in one transaction is not a new deposit', () => assert.equal(run([c(1, 1000), c(5, -1000), c(5, 1000)], 1000).earlier, false));
test('a repaid loan with the collateral still in is not a close', () => assert.equal(run([c(1, 1000), d(1, 500), d(5, -500), d(9, 400)], 1000, 400).earlier, false));
test('no history stays empty', () => assert.deepEqual(run(undefined, 5).flows, []));
test("the share of size x time: 10 days at 1000, then 30 days at 1000 is three quarters", () => assert.equal(run([c(1, 1000), c(11, -1000), c(70, 1000)], 1000, 0, 100).share, 0.75));

test("reads the Fluid NFT from Merkl's reasons", () => {
  assert.equal(lpMerklNft('FluidVaultBorrow_0x767Dd0DeC9f68Bb85028708066337A758e06ad7b_12345'), '12345');
  assert.equal(lpMerklNft('67890'), '67890');
  assert.equal(lpMerklNft('FluidVaultBorrow_0x767Dd0DeC9f68Bb85028708066337A7580060078'), null); // no NFT, address ends in digits
  assert.equal(lpMerklNft(undefined), null);
});
const F = (nft, size) => ({ proto: 'Fluid', nft, size }), size = p => p.size;
test('Fluid: a reward goes to its own NFT, all of it', () => {
  const a = F('1', 10), b = F(2, 30); assert.deepEqual(lpMerklShare({ nft: '2' }, [a, b], size), [[b, 1, 1]]);
});
test("Fluid: a closed NFT's reward is nobody's earnings, but stays claimable once", () => {
  const a = F('1', 10), b = F('2', 30), r = lpMerklShare({ nft: '9' }, [a, b], size);
  assert.deepEqual(r.map(x => x[1]), [0, 0]); assert.equal(r[0][2] + r[1][2], 1);
  assert.deepEqual(lpMerklShare({ nft: null }, [a], size), [[a, 0, 1]]);
});
test('Morpho: split by size, and by the current deposit when it was closed before', () => {
  const a = { proto: 'Morpho', size: 10, runShare: 0.5 }; assert.deepEqual(lpMerklShare({ nft: null }, [a], size), [[a, 0.5, 1]]);
});
