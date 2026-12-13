// Portfolio update schedule. Run: node tests/update-schedule.test.js (reads updSlot straight from LPTool.html)
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const h = fs.readFileSync(path.join(__dirname, '..', 'LPTool.html'), 'utf8');
const updSlot = new Function(h.split('// UPD-SLOT-START')[1].split('// UPD-SLOT-END')[0] + '; return updSlot;')();
const at = (d, hh, mm = 0, ss = 0) => new Date(2026, 11, d, hh, mm, ss).getTime();
const due = (now, last, every, time) => last < updSlot(now, every, time);
test('hourly: due on the hour, not before', () => {
  assert.equal(due(at(3, 14, 59, 59), at(3, 14, 0, 4), '1'), false);
  assert.equal(due(at(3, 15, 0, 0), at(3, 14, 0, 4), '1'), true);
  assert.equal(due(at(3, 15, 0, 9), at(3, 15, 0, 4), '1'), false);
});
test('hourly: PC off overnight sends once on return, then on the hour', () => {
  assert.equal(due(at(4, 9, 23), at(3, 22, 0, 3), '1'), true);
  assert.equal(due(at(4, 9, 40), at(4, 9, 24), '1'), false);
  assert.equal(due(at(4, 10, 0, 1), at(4, 9, 24), '1'), true);
});
test('hourly: a late send does not shift the schedule', () => assert.equal(due(at(3, 16), at(3, 15, 12), '1'), true));
test('every 6 hours lands on 00, 06, 12, 18', () => {
  assert.equal(updSlot(at(3, 17, 59), '6'), at(3, 12)); assert.equal(updSlot(at(3, 18), '6'), at(3, 18)); assert.equal(updSlot(at(3, 5), '6'), at(3, 0));
});
test('daily at a time', () => {
  assert.equal(updSlot(at(3, 7, 59), 'daily', '08:00'), at(2, 8)); assert.equal(updSlot(at(3, 8), 'daily', '08:00'), at(3, 8));
});