// bot.js - A player that only presses buttons, like a person. Used by play.js and check.js.
'use strict';
// delay: s between actions. smart: chooses targets and purchases with some sense.
// lazy: does not use the ship system until it is in trouble. guns: breaks the enemy weapons before the hull.
// beginner: the first time with the game. Slow, one gun at a time (with Q W E), aims at what is marked and buys just repairs and one gun.
const LEVELS = { beginner: { delay: 2.6, smart: false, lazy: true, single: true }, novice: { delay: 2.5, smart: false, lazy: true }, normal: { delay: 0.8, smart: true }, expert: { delay: 0.25, smart: true, guns: true } };

// Lua: true if the current target is a good one: the weakest enemy (or the one that launches the others), and with guns = true its working weapons first
const AIMED = guns => `(function()
  local t, low = b.target, nil if not t then return true end
  for _, e in ipairs(b.enemies) do if e.alive and (not low or not low.def.summon and (e.def.summon or e.hull < low.hull)) then low = e end end
  if t.enemy ~= low then return false end
  local gun = false for _, w in ipairs(low.weapons) do gun = gun or not w.broken end
  if ${guns} and gun and low.hull > 6 then return t.part.kind == "weapon" and not b:TargetDevice(t).broken end
  return t.part.kind == "hull" end)()`;

// Plays a whole trip. Returns the result; onScreen(name, g) is called at each new screen.
// language: "en" or "es", chosen with the button of the title.
function playTrip(g, shipIndex, levelName, onScreen = () => { }, dt = 1 / 20, difficulty = 2, language = 'en') {
  const L = { ...LEVELS[levelName], level: levelName }, look = `local Game = require("/Scripts/Core/Game.lua") local BD = require("/Scripts/Core/BD.lua") local run, b = Game.run, Game.battle local ship = run and run.ship `;
  const q = e => g.lua(look + 'OUT = ' + e), fights = []; let screen = '', since = 0, fight = null, guard = 0;
  const tap = n => { g.step([n], dt); g.step([], dt); };
  const power = () => {                             // weapons first, then the system
    for (const [i, k] of [[1, 'a'], [2, 's'], [3, 'd']]) if (q(`ship.weapons[${i}] ~= nil and not ship.weapons[${i}].on and ship.weapons[${i}].def.energy <= ship:Free()`)) tap(k);
    if (L.lazy && q('ship.hull > ship.hullMax * 0.5')) return;
    if (q('ship.system ~= nil and not ship.system.on and ship.system.def.energy <= ship:Free()')) tap('g');
  };
  const need = () => q('(function() local n = 0 for _, d in ipairs(ship:Devices()) do n = n + d.def.energy end return n end)()');
  // The hold: fits the best spare weapons (smart), sells the rest and spends the tech points. Opened from the shop or the map
  const cargo = () => {
    const SYSTEM = 4, back = q('Game.name'), go = i => { while (q('Game.screen.index') !== i) tap((q('Game.screen.index') - 1) % 4 !== (i - 1) % 4 ? 'right' : 'down'); };
    if (L.level === 'beginner' || !(q('run.tech') > 0 || q('#ship.cargo') > 0)) return;
    tap('c');
    for (let n = 0; n < 20; n++) {
      let done = true;
      for (let i = 1; i <= q('#ship.cargo') && done; i++) if (q(`ship.cargo[${i}].kind`) === 'weapon') {
        const p = `run:Def(ship.cargo[${i}])`; let worst = 0;
        for (let k = 1; k <= q('#ship.weapons'); k++) if (!worst || q(`ship.weapons[${k}].def.price < ship.weapons[${worst}].def.price`)) worst = k;
        if (q('#ship.weapons') < 3) { go(SYSTEM + i); tap('qwe'[q('#ship.weapons')]); done = false; }
        else if (L.smart && q(`${p}.price > ship.weapons[${worst}].def.price`) && need() - q(`ship.weapons[${worst}].def.energy`) + q(`${p}.energy`) <= q('ship.energyMax')) { go(SYSTEM + i); tap('qwe'[worst - 1]); done = false; }
      }
      if (done) break;
    }
    while (back === 'shop' && q('#ship.cargo') > 0) { go(SYSTEM + 1); tap('z'); const count = q('#Game.screen.menu'); for (let k = 1; k < count - 1; k++) tap('down'); tap('z'); }
    if (q('run.tech') > 0) {
      tap('c');
      for (let n = 0; n < 12; n++) {                // the cheapest level first; between equals, in the order of the list
        const best = q('(function() local best, cost for i, u in ipairs(BD.UPGRADES) do local l = ship:Level(u.key) if l < BD.UPGRADE_MAX and l < run.tech and (not cost or l < cost) then best, cost = i, l end end return best end)()');
        if (!best) break;
        while (q('Game.screen.index') !== best) tap('down'); tap('z');
      }
      tap('x');
    }
    power(); tap('x');
  };
  const shop = () => {
    const go = i => { while (q('Game.screen.index') !== i) tap((q('Game.screen.index') - 1) % 4 !== (i - 1) % 4 ? 'right' : 'down'); };
    const buy = i => { go(i); tap('z'); };
    if (L.smart) cargo();                           // first sells what is left over
    for (let n = 0; n < 12; n++) {
      const cr = q('run.credits'), hull = q('ship.hull / ship.hullMax'), weapons = q('#ship.weapons');
      if (hull < 0.75 && cr >= 20) { buy(1); continue; }
      const price = q('Game.screen:Price(Game.screen.items[2])');
      if (L.smart && need() > q('ship.energyMax') && cr >= price && q('ship.energyMax') < 8) { buy(2); continue; }
      const cheap = q('(function() local n = 999 for _, w in ipairs(ship.weapons) do n = math.min(n, w.def.price) end return n end)()'), full = q('ship:HoldFull()');
      if (!full && (weapons < 3 || L.smart)) {
        let best = 0; for (let i = 3; i <= 6; i++) if (q(`not Game.screen.items[${i}].sold and Game.screen:Price(Game.screen.items[${i}]) <= run.credits`) && (weapons < 3 || q(`run:Def(Game.screen.items[${i}]).price`) > cheap && need() - 1 + q(`run:Def(Game.screen.items[${i}]).energy`) <= q('ship.energyMax')) && (!best || q(`Game.screen:Price(Game.screen.items[${i}]) > Game.screen:Price(Game.screen.items[${best}])`))) best = i;
        if (best) { buy(best); if (weapons >= 3) cargo(); continue; }
      }
      if (hull < 1 && cr >= 20) { buy(1); continue; }
      if (L.smart && cr >= price && q('ship.energyMax') < 8) { buy(2); continue; }
      break;
    }
    cargo(); power(); tap('x');
  };
  g.step([], dt); g.lua(`require("/Scripts/Core/Save.lua").difficulty = ${difficulty}`);
  while (guard++ < 400000) {
    const name = q('Game.name'); if (name !== screen) { screen = name; onScreen(name, g); }
    if (name === 'title') { while (q('require("/Scripts/Core/Lang.lua").code') !== language) tap('c'); tap('z'); }
    else if (name === 'slots') { while (q('Game.screen.runs[Game.screen.index] ~= nil')) tap('down'); tap('z'); }
    else if (name === 'hangar') { while (q('Game.screen.index') !== shipIndex) tap('right'); tap('z'); }
    else if (name === 'message') { g.wait(1.2, dt); if (L.smart ? false : q('Game.screen.data.options ~= nil and Game.screen.data.back == nil and math.random() < 0.5')) tap('down'); tap('z'); if (q('Game.name') === 'message') tap('z'); }
    else if (name === 'shop') shop();
    else if (name === 'map') { if (q('run.tech > 0 or #ship.cargo > 0 and #ship.weapons < 3')) cargo(); power(); for (let n = q('math.random(0, 2)'); n > 0; n--) tap('down'); tap('z'); g.wait(1.6, dt); }
    else if (name === 'battle') {
      if (!fight) { fight = { names: q('(function() local t = {} for i, e in ipairs(b.enemies) do t[i] = e.name end return table.concat(t, "+") end)()'), hull: q('ship.hull'), star: q('run.starNumber'), boss: q('run:IsLastPlanet()') }; since = 0; }
      g.step([], dt); since += dt; 
      const now = q('b == nil and -1 or b.state == "fight" and b.time or -2'); if (now > 0) fight.time = now;
      if (since >= L.delay && now >= 0) {
        since = 0; power();
        if (L.smart) for (let n = 0; n < 12 && !q(AIMED(!!L.guns)); n++) tap('c');
        if (L.single) { const i = q('(function() local best, n = nil, 0 for i, w in ipairs(ship.weapons) do if w:Works() and w.ammo > 0 and w.ammo / w.def.ammoMax >= n then best, n = i, w.ammo / w.def.ammoMax end end return best end)()'); if (i) tap('qwe'[i - 1]); } else tap('z');
      }
      if (now === -1 || q('Game.name') !== 'battle') { fight.left = q('ship.hull'); fights.push(fight); fight = null; }
    } else if (name === 'ending') {
      const r = { won: q('Game.screen.won'), hull: q('ship.hull'), points: q('run.points'), time: q('run.time'), credits: q('run.credits'), column: q('run.column'), star: q('run.starNumber'), fights };
      g.wait(1, dt); tap('z'); return r;
    }
  }
  throw new Error('trip never ends on ' + screen);
}
module.exports = { playTrip, LEVELS };
