// rg.js - Minimal stand-in for the Retro Gadgets hardware this gadget uses.
// Strict on purpose: what is not in the documented API throws, and so do bad colours, cells, channels, LED indexes...
// Adapted from Ant-Colony/tools/sim.
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const { createRuntime, T, V2 } = require('./luajs.js');

// ----------------------------------------------------------------- PNG
function readPng(file) {
  const d = fs.readFileSync(file); let p = 8, w, h, bd, ct, plte, trns; const idat = [];
  while (p < d.length) {
    const n = d.readUInt32BE(p), t = d.toString('latin1', p + 4, p + 8), b = d.subarray(p + 8, p + 8 + n); p += 12 + n;
    if (t === 'IHDR') { w = b.readUInt32BE(0); h = b.readUInt32BE(4); bd = b[8]; ct = b[9]; } else if (t === 'PLTE') plte = b; else if (t === 'tRNS') trns = b; else if (t === 'IDAT') idat.push(b);
  }
  const ch = { 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 }[ct], bpp = Math.max(1, ch * bd >> 3), st = Math.ceil(w * ch * bd / 8);
  const raw = zlib.inflateSync(Buffer.concat(idat)), px = new Uint8Array(w * h * 4); let prev = new Uint8Array(st);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (st + 1)], r = Uint8Array.from(raw.subarray(y * (st + 1) + 1, (y + 1) * (st + 1)));
    for (let i = 0; i < st; i++) {
      const a = i >= bpp ? r[i - bpp] : 0, b = prev[i], c = i >= bpp ? prev[i - bpp] : 0; let v = 0;
      if (f === 1) v = a; else if (f === 2) v = b; else if (f === 3) v = (a + b) >> 1; else if (f === 4) { const q = a + b - c, pa = Math.abs(q - a), pb = Math.abs(q - b), pc = Math.abs(q - c); v = pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
      r[i] = r[i] + v;
    }
    for (let x = 0; x < w; x++) {
      const o = (y * w + x) * 4;
      if (ct === 3) { const k = r[(x * bd) >> 3] >> (8 - bd - (x * bd) % 8) & ((1 << bd) - 1); px[o] = plte[k * 3]; px[o + 1] = plte[k * 3 + 1]; px[o + 2] = plte[k * 3 + 2]; px[o + 3] = trns && k < trns.length ? trns[k] : 255; }
      else if (ct === 6) px.set(r.subarray(x * 4, x * 4 + 4), o); else if (ct === 2) { px.set(r.subarray(x * 3, x * 3 + 3), o); px[o + 3] = 255; }
      else throw new Error('png type ' + ct);
    }
    prev = r;
  }
  return { w, h, px };
}
const CRC = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xEDB88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
function writePng(file, w, h, px, scale = 1) {
  const W = w * scale, H = h * scale, raw = Buffer.alloc(H * (W * 3 + 1));
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const s = ((y / scale | 0) * w + (x / scale | 0)) * 4, o = y * (W * 3 + 1) + 1 + x * 3; raw[o] = px[s]; raw[o + 1] = px[s + 1]; raw[o + 2] = px[s + 2]; }
  const chunk = (t, b) => { const o = Buffer.alloc(12 + b.length); o.writeUInt32BE(b.length, 0); o.write(t, 4, 'latin1'); b.copy(o, 8); let c = 0xFFFFFFFF; for (let i = 4; i < 8 + b.length; i++) c = CRC[(c ^ o[i]) & 255] ^ (c >>> 8); o.writeUInt32BE((c ^ 0xFFFFFFFF) >>> 0, 8 + b.length); return o; };
  const ih = Buffer.alloc(13); ih.writeUInt32BE(W, 0); ih.writeUInt32BE(H, 4); ih[8] = 8; ih[9] = 2;
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
}

// ------------------------------------------------------------ hardware
class RGColor { constructor(r, g, b, a = 255) { for (const v of [r, g, b, a]) if (typeof v !== 'number' || v < 0 || v > 255) throw new Error('bad colour ' + [r, g, b, a]); this.R = r; this.G = g; this.B = b; this.A = a; } }
class Buf { constructor(w, h) { this.Width = w; this.Height = h; this.px = new Uint8Array(w * h * 4); } }
const V = v => { if (!(v instanceof V2)) throw new Error('vec2 expected'); return v; };
const C = c => { if (!(c instanceof RGColor)) throw new Error('color expected'); return c; };

class VideoChip {
  constructor(w, h) { this.Width = w; this.Height = h; this.RenderBuffers = new T(); this.scr = new Buf(w, h); this.t = this.scr; this.calls = 0; this.dry = false; }
  put(x, y, c, a) { const t = this.t; x = Math.floor(x); y = Math.floor(y); if (x < 0 || y < 0 || x >= t.Width || y >= t.Height || c.A === 0) return; const o = (y * t.Width + x) * 4; t.px[o] = c.R; t.px[o + 1] = c.G; t.px[o + 2] = c.B; t.px[o + 3] = 255; }
  RenderOnScreen() { this.t = this.scr; }
  RenderOnBuffer(i) { const b = this.RenderBuffers.get(i); if (!b) throw new Error('no render buffer ' + i); this.t = b; }
  SetRenderBufferSize(i, w, h) { this.RenderBuffers.set(i, new Buf(w, h)); }
  Clear(c) { C(c); this.calls++; if (this.dry) return; for (let y = 0; y < this.t.Height; y++) for (let x = 0; x < this.t.Width; x++) this.put(x, y, c); }
  SetPixel(p, c) { V(p); C(c); this.calls++; this.put(p.X, p.Y, c); }
  FillRect(a, b, c) { V(a); V(b); C(c); this.calls++; if (this.dry) return; for (let y = Math.floor(Math.min(a.Y, b.Y)); y <= Math.max(a.Y, b.Y); y++) for (let x = Math.floor(Math.min(a.X, b.X)); x <= Math.max(a.X, b.X); x++) this.put(x, y, c); }
  DrawRect(a, b, c) { this.DrawLine(a, new V2(b.X, a.Y), c); this.DrawLine(new V2(b.X, a.Y), b, c); this.DrawLine(b, new V2(a.X, b.Y), c); this.DrawLine(new V2(a.X, b.Y), a, c); }
  DrawLine(a, b, c) { V(a); V(b); C(c); this.calls++; const n = Math.max(Math.abs(b.X - a.X), Math.abs(b.Y - a.Y), 1); for (let i = 0; i <= n; i++) this.put(Math.round(a.X + (b.X - a.X) * i / n), Math.round(a.Y + (b.Y - a.Y) * i / n), c); }
  FillCircle(p, r, c) { V(p); C(c); this.calls++; for (let y = -r; y <= r; y++) for (let x = -r; x <= r; x++) if (x * x + y * y <= r * r + r * 0.5) this.put(p.X + x, p.Y + y, c); }
  DrawCircle(p, r, c) { V(p); C(c); this.calls++; for (let i = 0; i < 64; i++) this.put(Math.round(p.X + r * Math.cos(i / 32 * Math.PI)), Math.round(p.Y + r * Math.sin(i / 32 * Math.PI)), c); }
  DrawSprite(p, s, sx, sy, tint, bg) {
    V(p); C(tint); C(bg); this.calls++; if (!(s instanceof Sheet)) throw new Error('sprite sheet expected');
    if (!Number.isInteger(sx) || !Number.isInteger(sy)) throw new Error(`sprite cell must be an integer: ${sx},${sy}`);
    const { cw, ch, img } = s; if ((sx + 1) * cw > 256 || (sy + 1) * ch > 64 || sx < 0 || sy < 0) throw new Error(`cell ${sx},${sy} outside ${s.name}`);
    if (this.dry) return;
    for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) {
      const ix = sx * cw + x, iy = sy * ch + y; if (ix >= img.w || iy >= img.h) continue; const o = (iy * img.w + ix) * 4; if (img.px[o + 3] < 128) { if (bg.A) this.put(p.X + x, p.Y + y, bg); continue; }
      this.put(Math.floor(p.X) + x, Math.floor(p.Y) + y, { R: img.px[o] * tint.R / 255, G: img.px[o + 1] * tint.G / 255, B: img.px[o + 2] * tint.B / 255, A: 255 });
    }
  }
  // Any piece of a sheet, in pixels
  DrawCustomSprite(p, s, off, size, tint, bg) {
    V(p); V(off); V(size); C(tint); C(bg); this.calls++; if (!(s instanceof Sheet)) throw new Error('sprite sheet expected');
    if (![off.X, off.Y, size.X, size.Y].every(Number.isInteger)) throw new Error('custom sprite: whole pixels expected');
    if (off.X < 0 || off.Y < 0 || size.X < 1 || size.Y < 1 || off.X + size.X > 256 || off.Y + size.Y > 64) throw new Error('custom sprite outside ' + s.name);
    if (this.dry) return;
    const { img } = s; for (let y = 0; y < size.Y; y++) for (let x = 0; x < size.X; x++) {
      const ix = off.X + x, iy = off.Y + y, o = (iy * img.w + ix) * 4; if (ix >= img.w || iy >= img.h || img.px[o + 3] < 128) { if (bg.A) this.put(p.X + x, p.Y + y, bg); continue; }
      this.put(Math.floor(p.X) + x, Math.floor(p.Y) + y, { R: img.px[o] * tint.R / 255, G: img.px[o + 1] * tint.G / 255, B: img.px[o + 2] * tint.B / 255, A: 255 });
    }
  }
  DrawRenderBuffer(p, b, w, h) { V(p); this.calls++; if (!(b instanceof Buf)) throw new Error('render buffer expected'); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const o = (Math.floor(y * b.Height / h) * b.Width + Math.floor(x * b.Width / w)) * 4; if (b.px[o + 3]) this.put(p.X + x, p.Y + y, { R: b.px[o], G: b.px[o + 1], B: b.px[o + 2], A: 255 }); } }
}
class Sheet { constructor(name, img, cw, ch) { this.name = name; this.img = img; this.cw = cw; this.ch = ch; } }
// Hardware objects are sealed: writing a property that does not exist throws, as reading one does (luajs)
const seal = Object.seal, list = (n, v) => { const t = new T(); for (let i = 1; i <= n; i++) t.set(i, typeof v === 'function' ? v(i) : v); return t; };
const WHITE = () => new RGColor(255, 255, 255);
const LedButton = () => seal({ InputSource: undefined, ButtonState: false, ButtonDown: false, ButtonUp: false, LedState: false, LedColor: WHITE() });
const Led = () => seal({ State: false, Color: WHITE() });
const LedStrip = n => seal({ States: list(n, false), Colors: list(n, WHITE), $n: n });
const Screen = (x, y, w, h) => seal({ Offset: new V2(x, y), Width: w, Height: h });
const ScreenButton = (x, y) => seal({ Offset: new V2(x, y), Width: 16, Height: 16, InputSource: undefined, ButtonState: false, ButtonDown: false, ButtonUp: false });
class SegmentDisplay {
  constructor(groups) { this.States = list(groups, () => list(8, false)); this.Colors = list(groups, () => list(8, WHITE)); this.$groups = groups; this.$digits = Array(groups + 1).fill(''); seal(this); }
  check(i) { if (!Number.isInteger(i) || i < 1 || i > this.$groups) throw new Error('segment group ' + i); }
  ShowDigit(i, d) { this.check(i); if (!Number.isInteger(d) || d < 0 || d > 9) throw new Error('digit ' + d); this.$digits[i] = d; for (let s = 1; s <= 7; s++) this.States.get(i).set(s, !!('1111110 0110000 1101101 1111001 0110011 1011011 1011111 1110000 1111111 1111011'.split(' ')[d][s - 1] | 0)); }
  SetDigitColor(i, c) { this.check(i); C(c); for (let s = 1; s <= 8; s++) this.Colors.get(i).set(s, c); }
}
const Keypad = () => seal({ ButtonsDown: list(4, () => list(4, false)), ButtonsState: list(4, () => list(4, false)) });
const Lcd = () => seal({ Text: '', BgColor: new RGColor(0, 0, 0), TextColor: WHITE() });
class AudioChip {
  constructor() { this.ChannelsCount = 16; this.Volume = 100; this.$played = {}; this.$busy = {}; seal(this); }
  ch(c) { if (!Number.isInteger(c) || c < 0 || c >= this.ChannelsCount) throw new Error('bad channel ' + c); return c; }
  Play(s, c) { if (!s || !s.name) throw new Error('no sample'); this.$busy[this.ch(c)] = 20; this.$played[s.name] = (this.$played[s.name] || 0) + 1; }
  PlayLoop(s, c) { this.Play(s, c); this.$busy[c] = Infinity; }
  Stop(c) { this.$busy[this.ch(c)] = 0; } IsPlaying(c) { return (this.$busy[this.ch(c)] || 0) > 0; }
  SetChannelVolume(v, c) { this.ch(c); if (typeof v !== 'number' || !(v >= 0 && v <= 100)) throw new Error('bad volume ' + v); }
}
// Like the real chip: a text that looks like a number comes back as a number,
// and the size is that of its binary format (checked with a real save).
const looksNumeric = s => /\d/.test(s) && /^\s*[-+]?[\d,]*\.?\d*(e[-+]?\d+)?\s*$/i.test(s);
function flashBytes(v) { if (typeof v === 'string') return 8 + Buffer.byteLength(v); if (typeof v === 'number') return 12; if (typeof v === 'boolean') return 5; if (!v) return 4; return 8 + v.a.reduce((n, x) => n + 12 + flashBytes(x), 0) + v.h.reduce((n, [k, x]) => n + flashBytes(k) + flashBytes(x), 0); }
class FlashMemory {
  constructor(size) { this.Size = size; this.Usage = 0; this.data = null; }
  Save(t) { const dump = v => { if (v instanceof T) { if (v.mt) throw new Error('flash: metatable'); return { a: v.a.slice(1).map(dump), h: [...v.h].map(([k, x]) => [k, dump(x)]) }; } if (typeof v === 'function' || (typeof v === 'object' && v)) throw new Error('flash: bad value'); return typeof v === 'string' && looksNumeric(v) ? Number(v.replace(/,/g, '')) : v; }; const d = dump(t), size = flashBytes(d); if (size > this.Size) return false; this.Usage = size; this.data = JSON.stringify(d); return true; }
  Load() { const un = v => { if (v && typeof v === 'object') { const t = new T(); t.a = [undefined, ...v.a.map(un)]; v.h.forEach(([k, x]) => t.h.set(k, un(x))); return t; } return v; }; return this.data ? un(JSON.parse(this.data)) : new T(); }
}

function mulberry(a) { return () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }

const BUTTONS = { z: 'LedButton0', x: 'LedButton1', c: 'LedButton2', options: 'LedButton3', pause: 'LedButton4', a: 'LedButton5', s: 'LedButton6', d: 'LedButton7',
  up: 'LedButton8', right: 'LedButton9', down: 'LedButton10', left: 'LedButton11', q: 'ScreenButton0', w: 'ScreenButton1', e: 'ScreenButton2', g: 'ScreenButton4' };
const ROOT_SAMPLES = ['intro.mp3', 'winner.mp3', 'theme.mp3', 'destroyed.mp3', 'laserHit.mp3', 'gameTheme.mp3', 'explosionHit.mp3', 'button.mp3'];
const W = 192, H = 226;

// opts: root, seed, flash (bytes), flashData (carries a save to a new session), noAudio (no samples), blind blind (draws and verifies nothing: faster, for the balance), dry (every drawing call is checked and counted, but no pixel is painted: for whole trips without pictures), bare (no debug board)
function createGadget(opts) {
  const root = opts.root, rt = createRuntime({ random: mulberry(opts.seed || 1) }), G = rt.G;
  const grids = JSON.parse(fs.readFileSync(path.join(root, 'grids.json'), 'utf8'));
  const missing = new Set(), sheets = {}, lua = o => { o.$lenient = true; return o; };
  const sheetProxy = new Proxy({}, { has: () => true, get(_, k) {
    if (k === '$lenient') return true; if (typeof k !== 'string') return undefined; if (sheets[k]) return sheets[k];
    const f = path.join(root, k); if (!fs.existsSync(f)) { missing.add(k); return undefined; }
    const g = grids[path.basename(k)]; if (!g) throw new Error('no grid for ' + k); const [cw, ch] = g.split('x').map(Number); return (sheets[k] = new Sheet(k, readPng(f), cw, ch)); } });
  const audioProxy = new Proxy({}, { has: () => true, get: (_, k) => {
    if (k === '$lenient') return true; if (typeof k !== 'string') return undefined;
    // As in the gadget: the original samples in the root and the effects in Audio/Sfx. The worst case is assumed: any other name is an error
    const there = !opts.noAudio && (k.startsWith('Audio/Sfx/') ? fs.existsSync(path.join(root, 'mp3/sfx', path.basename(k))) : ROOT_SAMPLES.includes(k)); if (!there) throw new Error('no sample ' + k); return { name: k }; } });
  const video = new VideoChip(W, H);
  const gdt = lua({ ROM: { User: { SpriteSheets: sheetProxy, AudioSamples: audioProxy }, System: lua({}) }, CPU0: { DeltaTime: 1 / 60, Time: 0 }, VideoChip0: video,
    AudioChip0: new AudioChip(), FlashMemory0: new FlashMemory(opts.flash || 32768), Knob0: seal({ Value: 0, DeltaValue: 0 }), Keypad0: opts.bare ? undefined : Keypad(),
    Screen0: Screen(0, 0, 64, 64), Screen1: Screen(64, 0, 64, 64), Screen2: Screen(128, 0, 64, 64), Screen3: Screen(14, 183, 16, 16),
    ScreenButton0: ScreenButton(37, 82), ScreenButton1: ScreenButton(81, 82), ScreenButton2: ScreenButton(125, 82), ScreenButton4: ScreenButton(14, 210) });
  if (opts.flashData) gdt.FlashMemory0.data = opts.flashData;
  for (let i = 0; i < 12; i++) gdt['LedButton' + i] = LedButton();
  for (let i = 0; i < 36; i++) if (i !== 34) gdt['Led' + i] = Led();
  if (!opts.bare) for (let i = 0; i < 4; i++) gdt['Lcd' + i] = Lcd();
  [8, 4, 5, 4, 4, 5, 5, 5, 5, 5, 5, 5].forEach((n, i) => gdt['LedStrip' + i] = LedStrip(n));
  [5, 1, 1, 1, 4].forEach((n, i) => gdt['SegmentDisplay' + i] = new SegmentDisplay(n));
  G.gdt = gdt; let colorOk = false;
  G.Color = (r, g, b) => { if (!colorOk) throw new Error('Color() used at load time'); return new RGColor(r, g, b); }; G.ColorRGBA = (r, g, b, a) => new RGColor(r, g, b, a);
  G.color = { white: WHITE(), black: new RGColor(0, 0, 0), clear: new RGColor(0, 0, 0, 0) };
  // The sources are read byte by byte (latin1): in Lua, an accent in UTF-8 is two characters
  const mods = {}; G.require = p => { if (p in mods) { if (mods[p] === '...') throw new Error('circular require of ' + p); return mods[p]; } mods[p] = '...'; const f = path.join(root, p); return (mods[p] = rt.env.$1(rt.load(fs.readFileSync(f, 'latin1'), p)())); };
  rt.load(fs.readFileSync(path.join(root, 'GameController.lua'), 'latin1'), '/GameController.lua')();
  colorOk = true; if (typeof G.update !== 'function') throw new Error('no update()');
  video.dry = !!opts.dry;
  if (opts.blind) { for (const m of ['Clear', 'FillRect', 'DrawSprite', 'DrawCustomSprite', 'DrawLine', 'FillCircle', 'DrawCircle']) video[m] = () => { }; }
  if (opts.blind) rt.load('local S = require("/Scripts/Core/Game.lua").screens for _, s in pairs(S) do s.Draw = function() end end', 'blind')();
  const chunks = new Map(), bool = (v, what) => { if (typeof v !== 'boolean') throw new Error(what + ' is not a boolean: ' + v); };
  const g = {
    rt, G, gdt, video, missing, mods, ticks: 0, maxCalls: 0,
    // One tick with these buttons held (names of BUTTONS) and these debug keys ([column, row])
    step(held = [], dt = 1 / 60, key = null) {
      rt.resetTicks(); gdt.CPU0.DeltaTime = dt; gdt.CPU0.Time += dt; video.calls = 0;
      for (const n in BUTTONS) { const b = gdt[BUTTONS[n]], on = held.includes(n); b.ButtonDown = on && !b.ButtonState; b.ButtonUp = !on && b.ButtonState; b.ButtonState = on; }
      if (gdt.Keypad0) for (let c = 1; c <= 4; c++) for (let r = 1; r <= 4; r++) gdt.Keypad0.ButtonsDown.get(c).set(r, !!key && key[0] === c && key[1] === r);
      const busy = gdt.AudioChip0.$busy; for (const c in busy) busy[c]--;
      G.update(); this.ticks++; if (opts.blind) return this; this.maxCalls = Math.max(this.maxCalls, video.calls); this.verify(); return this;
    },
    press(...names) { this.step(names); return this.step(); },
    pad(column, row) { this.step([], 1 / 60, [column, row]); return this.step(); },
    wait(s, dt = 1 / 30) { for (let t = 0; t < s; t += dt) this.step([], dt); return this; },
    lua(src) { rt.resetTicks(); if (!chunks.has(src)) chunks.set(src, rt.load('OUT = nil ' + src, 'test')); chunks.get(src)(); return G.OUT; },
    get(e) { return this.lua('OUT = ' + e); },
    verify() {
      for (let i = 0; i < 12; i++) { const s = gdt['LedStrip' + i]; if (s.States.a.length > s.$n + 1 || s.States.h.size) throw new Error(`LedStrip${i}: index outside 1-${s.$n}`); for (let k = 1; k <= s.$n; k++) { bool(s.States.get(k), `LedStrip${i}`); C(s.Colors.get(k)); } }
      for (let i = 0; i < 36; i++) if (i !== 34) { bool(gdt['Led' + i].State, 'Led' + i); C(gdt['Led' + i].Color); }
      for (const n in BUTTONS) if (BUTTONS[n].startsWith('Led')) { bool(gdt[BUTTONS[n]].LedState, n); C(gdt[BUTTONS[n]].LedColor); }
      if (gdt.Lcd0) for (let i = 0; i < 4; i++) { const t = gdt['Lcd' + i].Text; if (typeof t !== 'string' || t.length > 32) throw new Error('LCD text: ' + t); }
    },
    strip(i) { const s = gdt['LedStrip' + i]; let o = ''; for (let k = 1; k <= s.$n; k++) { const c = s.Colors.get(k); o += !s.States.get(k) ? '.' : c.R > 200 && c.G > 150 ? 'Y' : c.R > c.G ? 'R' : c.G > 200 && c.B > 200 ? 'B' : 'G'; } return o; },
    digits(i) { return gdt['SegmentDisplay' + i].$digits.join(''); },
    lcd() { return [0, 1, 2, 3].map(i => `[${gdt['Lcd' + i].Text}]`).join(' '); },
    board() { return `energy ${this.strip(0)} system ${this.strip(1)} hull ${[2, 5, 6, 7, 8].map(i => this.strip(i)).join('')} planet ${this.strip(3)} star ${this.strip(4)} load ${[9, 10, 11].map(i => this.strip(i)).join('|')} ammo ${[1, 2, 3].map(i => this.digits(i)).join('/')} credits ${this.digits(4)}`; },
    shot(f, s = 4) { writePng(f, W, H, video.scr.px, s); return this; },
  };
  return g;
}
module.exports = { createGadget, readPng, writePng, BUTTONS, T, V2 };
