// Players' own cloud statistics in the admin tool (C1): decoding and the summary line. G1 (owner,
// 7 Dec 2026): stored bot rows stay in the record but count in no summary figure.
//   cd firebase && node --test tools/test/player_stats.test.js
'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const zlib = require('node:zlib');
const { decodeStats, summarize } = require('../lib/player_stats');

const HASH = 'a'.repeat(32);

function doc(rec) {
  return { uid: 'u1', rev: 3, enc: 'gzip64', body: zlib.gzipSync(Buffer.from(JSON.stringify(rec))).toString('base64') };
}

const REC = {
  version: 2,
  duels: [
    { id: 'b1', mode: 'bot', won: true, turns: 3, ms: 900000, tms: 60000, tn: 2 },
    { id: 'b2', mode: 'bot', won: true, turns: 4, ms: 300000 },
    { id: 's1', mode: 'steam', won: false, turns: 8, ms: 600000, tms: 120000, tn: 4 },
    { id: 'l1', mode: 'lan', won: true, turns: 6, ms: 0 },
    { id: 'h1', mode: 'local', won: null, turns: 9, ms: 300000 },
  ],
  series: [{ id: 'x1', mode: 'bot', won: true }, { id: 'x2', mode: 'steam', won: false }],
  devices: {},
};

test('the decoded record keeps every stored row, bot rows included', () => {
  const rec = decodeStats(doc(REC));
  assert.equal(rec.duels.length, 5);
  assert.equal(rec.series.length, 2);
});

test('the summary leaves bot games out of every figure', () => {
  const d = doc(REC);
  const s = summarize(HASH, d, decodeStats(d));
  assert.equal(s.duels, 3);                       // steam, lan, hot-seat
  assert.equal(s.series, 1);
  assert.equal(s.wins, 1);                        // lan
  assert.equal(s.losses, 1);                      // steam
  assert.equal(s.win_rate, 0.5);
  assert.equal(s.avg_duel_ms, (600000 + 300000) / 2);
  assert.equal(s.avg_own_turn_ms, 120000 / 4);
});

test('a record of bot games only summarises as empty', () => {
  const d = doc({ version: 2, duels: [REC.duels[0]], series: [REC.series[0]], devices: {} });
  const s = summarize(HASH, d, decodeStats(d));
  assert.equal(s.duels, 0);
  assert.equal(s.series, 0);
  assert.equal(s.win_rate, null);
});
