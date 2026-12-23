// play.js - Whole trips with a bot, headless: balance numbers and screenshots.
//   node tools/sim/play.js balance [TRIPS=10] [DIFFICULTY=2] [PLAYER]   every ship x every kind of player, or just one
//   node tools/sim/play.js shots DIR [SHIP 1-7] [SEED]     a trip with a picture of each screen
'use strict';
const path = require('path'), fs = require('fs'), { createGadget } = require('./rg.js'), { playTrip, LEVELS } = require('./bot.js');
const root = path.join(__dirname, '..', '..'), [what, x, y, z] = process.argv.slice(2);
if (what === 'balance' && y && !['1', '2', '3'].includes(y)) throw new Error('difficulty: 1 (Easy), 2 (Normal) or 3 (Hard)');
const { Worker, isMainThread, workerData, parentPort } = require('worker_threads'), os = require('os');

// Trips of one ship with one kind of player: the raw totals
function measure({ ship, level, seeds, difficulty }) {
  const m = { won: 0, time: 0, hull: 0, n: seeds.length, lost: {}, byFight: {} };
  for (const s of seeds) {
    const r = playTrip(createGadget({ root, seed: s * 7919 + ship, blind: true }), ship, level, undefined, undefined, difficulty); m.time += r.time;
    if (r.won) { m.won++; m.hull += r.hull; } else { const k = r.star + '.' + r.column; m.lost[k] = (m.lost[k] || 0) + 1; };
    for (const f of r.fights) for (const k of [f.star + (f.boss ? ' boss' : ' fights'), ...(f.boss ? [f.names] : [])]) { const b = m.byFight[k] = m.byFight[k] || { n: 0, t: 0, d: 0, lost: 0 }; b.n++; b.t += f.time; b.d += f.hull - f.left; if (f.left <= 0) b.lost++; }
  }
  return m;
}
function report(ship, level, parts) {
  const m = parts[0]; for (const p of parts.slice(1)) {
    for (const k of ['won', 'time', 'hull', 'n']) m[k] += p[k]; for (const k in p.lost) m.lost[k] = (m.lost[k] || 0) + p.lost[k];
    for (const k in p.byFight) { const b = m.byFight[k] = m.byFight[k] || { n: 0, t: 0, d: 0, lost: 0 }; for (const f in b) b[f] += p.byFight[k][f]; }
  }
  return `ship ${ship} ${level.padEnd(7)} wins ${String(Math.round(m.won / m.n * 100)).padStart(3)}%  ${(m.time / m.n / 60).toFixed(1)} min  hull at the end ${m.won ? (m.hull / m.won).toFixed(1) : '-'}  lost at planet ${JSON.stringify(m.lost)}\n    `
    + Object.entries(m.byFight).sort().map(([k, b]) => `${k}: ${(b.t / b.n).toFixed(0)}s, hull -${(b.d / b.n).toFixed(1)}${b.lost ? `, lost ${b.lost} of ${b.n}` : ''}`).join(' | ');
}
if (!isMainThread) parentPort.postMessage(measure(workerData));
else if (what === 'balance') {
  // Each case is split in groups of seeds, one worker per group, leaving four cores free
  const jobs = [], out = {}, GROUP = 1; for (const ship of [1, 2, 3, 4, 5, 6, 7]) for (const level of z ? [z] : Object.keys(LEVELS)) for (let s = 1; s <= (+x || 10); s += GROUP) jobs.push({ ship, level, difficulty: +y || 2, seeds: Array.from({ length: GROUP }, (_, k) => s + k) });
  let next = 0, left = jobs.length;
  const run = () => { const i = next++; if (i >= jobs.length) return; const w = new Worker(__filename, { workerData: jobs[i] }); w.on('message', m => { const { ship, level } = jobs[i], k = ship + level; (out[k] = out[k] || { ship, level, parts: [] }).parts.push(m); if (--left === 0) for (const c of Object.values(out).sort((a, b) => a.ship - b.ship)) console.log(report(c.ship, c.level, c.parts)); run(); }); w.on('error', e => { console.error(jobs[i], e.stack || e); process.exit(1); }); };
  for (let i = 0; i < Math.max(1, Math.min(jobs.length, os.cpus().length - 4)); i++) run();
} else {
  fs.mkdirSync(x, { recursive: true }); const g = createGadget({ root, seed: +z || 1 }); let i = 0;
  const r = playTrip(g, +y || 1, 'normal', name => { const k = String(++i).padStart(2, '0'); g.step(); g.shot(path.join(x, `${k}-${name}.png`)); if (name === 'battle') for (let j = 0; j < 3; j++) { g.wait(2.5); g.press('z'); g.wait(0.25); g.shot(path.join(x, `${k}-battle-${j}.png`)); } console.log(k, name, g.board()); });
  g.shot(path.join(x, '99-title.png')); console.log(JSON.stringify(r), 'max draw calls', g.maxCalls, 'missing', [...g.missing]);
}
