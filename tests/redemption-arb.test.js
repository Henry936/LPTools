// Unit test for the Redemption Arb maths. Run:  node redemption-arb.test.js
// It runs the real code: the block between RA-MATH-START and RA-MATH-END in ..\LPTool.html.
const fs = require('fs'), path = require('path'), test = require('node:test'), assert = require('node:assert/strict');
const page = fs.readFileSync(path.join(__dirname, '..', 'LPTool.html'), 'utf8');
const src = page.slice(page.indexOf('// RA-MATH-START'), page.indexOf('// RA-MATH-END'));
const { raCalc, raBreakEven, raNextWindow, raDaysBetween } = new Function(src + '; return { raCalc, raBreakEven, raNextWindow, raDaysBetween };')();
const near = (a, b, tol, what) => assert.ok(Math.abs(a - b) <= tol, `${what}: ${a}, expected ${b} ± ${tol}`);

// reUSDe, 3 Dec 2026: 25,000 USDC → 17,703.99 reUSDe, NAV $1.4542, 11.9% APY, redeemed 15 Jan 2027, all filled, kept as sUSDe
const RE = { input: 25000, tokens: 17703.99, nav: 1.4542, pu: 1, apy: 0.119, accrues: true, days: raDaysBetween('2026-12-03', '2027-01-15'), feeFrac: 0, exitFrac: 0, gas: 3.28, fill: 1 };

test('reUSDe worked example', () => {
  const c = raCalc(RE);
  assert.equal(RE.days, 43);
  near(c.entry, 1.4121, 0.00005, 'entry price');
  near(c.navThen, 1.4736, 0.00005, 'projected NAV');
  near(c.value, 26088, 1, 'redeemed value');
  near(c.profit, 1085, 1, 'net profit');
  near(c.ret, 0.0434, 0.00005, 'return');
  near(c.apr, 0.368, 0.0005, 'APR');
  near(c.apy, 0.43, 0.005, 'APY');
  near(c.discount, 0.029, 0.0005, 'discount to NAV');
});

test('partly filled, the rest sold back', () => {
  const c = raCalc({ ...RE, fill: 0.3, unfilled: 'sell', sellOut: 17300 });
  near(c.value, 26088.2 * 0.3 + 17300, 1, 'value');
  assert.equal(c.days, 43);
  near(raCalc({ ...RE, fill: 0, unfilled: 'sell', sellOut: 24900 }).profit, -103.28, 0.001, 'nothing filled');
});

test('partly filled, the rest held to the next window', () => {
  const c = raCalc({ ...RE, fill: 0.5, unfilled: 'hold', extraDays: raDaysBetween('2027-01-15', '2027-04-15') });
  near(c.navNext, 1.4542 * 1.119 ** (133 / 365), 1e-9, 'NAV at the next window');
  near(c.value, 17703.99 * 0.5 * (c.navThen + c.navNext), 1e-6, 'value');
  assert.equal(c.days, 88); // half the tokens wait 43 days, half 133
  assert.ok(c.apr < raCalc(RE).apr);
});

test('fees, the exit swap and gas come off once', () => {
  const c = raCalc({ ...RE, feeFrac: 0.0006, exitFrac: 0.001 });
  near(c.fee, c.redeemed * 0.0006, 1e-9, 'fee');
  near(c.exitCost, c.redeemed * 0.9994 * 0.001, 1e-9, 'exit cost');
  near(c.profit, c.redeemed * 0.9994 * 0.999 - 3.28 - 25000, 1e-6, 'profit');
});

test('no growth when the issuer fixes the payout at the request', () => {
  const c = raCalc({ input: 10, tokens: 9, nav: 1.12, pu: 1, accrues: false, apy: 0.03, days: 14, gas: 0.001 });
  assert.equal(c.navThen, 1.12);
  near(c.profit, 0.079, 1e-9, 'profit');
});

test('instant exits are not annualised', () => {
  const c = raCalc({ ...RE, days: 0 });
  assert.equal(c.apr, null); assert.equal(c.apy, null); assert.ok(c.ret > 0);
});

test('missing inputs throw instead of being filled in', () => {
  for (const k of ['input', 'tokens', 'nav', 'pu', 'days', 'gas']) for (const v of [null, undefined, NaN]) assert.throws(() => raCalc({ ...RE, [k]: v }), new RegExp('missing ' + k));
  assert.throws(() => raCalc({ ...RE, apy: null }), /missing NAV growth/);
  assert.throws(() => raCalc({ ...RE, fill: 0.5, unfilled: 'sell' }), /sell-back/);
  assert.throws(() => raCalc({ ...RE, fill: 0.5, unfilled: 'hold' }), /next window/);
});

test('break-even wait', () => {
  const d = raBreakEven(RE, 0.2);
  assert.ok(d > 43); near(raCalc({ ...RE, days: d }).apr, 0.2, 1e-6, 'APR at break-even');
  assert.equal(raBreakEven(RE, 0.5), 0);           // already below
  assert.equal(raBreakEven(RE, 0.05), Infinity);   // its own growth beats the hurdle
});

test('next reUSDe date', () => {
  assert.equal(raNextWindow('2026-12-03'), '2027-01-15');
  assert.equal(raNextWindow('2027-01-14'), '2027-01-15');
  assert.equal(raNextWindow('2027-01-15'), '2027-04-15');
  assert.equal(raNextWindow('2027-10-15'), '2028-01-15');
});
