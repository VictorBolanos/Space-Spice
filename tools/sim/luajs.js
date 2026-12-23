// luajs.js - Small Lua/Luau -> JavaScript compiler and runtime, used to run
// the gadget's code outside Retro Gadgets. Covers what this project uses:
// no goto, no coroutines, no metamethods except __index.
// JS line numbers match the Lua ones, so stack traces are readable.
'use strict';
const vm = require('vm');

// --------------------------------------------------------------- lexer
const KW = new Set(['and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'if', 'in',
  'local', 'nil', 'not', 'or', 'repeat', 'return', 'then', 'true', 'until', 'while']);
const OPS = ['...', '..=', '==', '~=', '<=', '>=', '..', '+=', '-=', '*=', '/=', '//', '+', '-', '*', '/', '%', '^', '#',
  '<', '>', '=', '(', ')', '{', '}', '[', ']', ';', ':', ',', '.'];

function lex(src, file) {
  const out = []; let i = 0, line = 1;
  const err = m => { throw new SyntaxError(`${file}:${line}: ${m}`); };
  while (i < src.length) {
    const c = src[i];
    if (c === '\n') { line++; i++; continue; }
    if (c === ' ' || c === '\t' || c === '\r') { i++; continue; }
    if (src.startsWith('--', i)) {
      const m = /^--\[(=*)\[/.exec(src.substr(i, 40));
      if (m) {
        const e = src.indexOf(']' + m[1] + ']', i); if (e < 0) err('unfinished comment');
        for (let j = i; j < e; j++) if (src[j] === '\n') line++;
        i = e + 2 + m[1].length;
      } else { while (i < src.length && src[i] !== '\n') i++; }
      continue;
    }
    if (/[A-Za-z_]/.test(c)) {
      let j = i; while (j < src.length && /[A-Za-z0-9_]/.test(src[j])) j++;
      const w = src.slice(i, j); out.push({ t: KW.has(w) ? w : 'name', v: w, line }); i = j; continue;
    }
    if (/[0-9]/.test(c) || (c === '.' && /[0-9]/.test(src[i + 1] || ''))) {
      const m = /^(0[xX][0-9a-fA-F]+|[0-9]*\.?[0-9]*([eE][+-]?[0-9]+)?)/.exec(src.slice(i, i + 40));
      out.push({ t: 'num', v: Number(m[0]), line }); i += m[0].length; continue;
    }
    if (c === '"' || c === "'") {
      let j = i + 1, s = '';
      while (src[j] !== c) {
        if (j >= src.length || src[j] === '\n') err('unfinished string');
        if (src[j] === '\\') {
          const n = src[j + 1]; const map = { n: '\n', t: '\t', r: '\r', '\\': '\\', '"': '"', "'": "'" };
          if (map[n] !== undefined) { s += map[n]; j += 2; }
          else { const m = /^\d{1,3}/.exec(src.substr(j + 1, 3)); if (!m) err('bad escape'); s += String.fromCharCode(+m[0]); j += 1 + m[0].length; }
        } else s += src[j++];
      }
      out.push({ t: 'str', v: s, line }); i = j + 1; continue;
    }
    const lb = /^\[(=*)\[/.exec(src.substr(i, 20));
    if (lb) {
      const e = src.indexOf(']' + lb[1] + ']', i); const s = src.slice(i + lb[0].length, e);
      out.push({ t: 'str', v: s.replace(/^\r?\n/, ''), line }); for (const ch of src.slice(i, e)) if (ch === '\n') line++;
      i = e + 2 + lb[1].length; continue;
    }
    const op = OPS.find(o => src.startsWith(o, i)); if (!op) err('unexpected ' + JSON.stringify(c));
    out.push({ t: op, v: op, line }); i += op.length;
  }
  out.push({ t: 'eof', v: 'eof', line });
  return out;
}

// ------------------------------------------------------------ compiler
const BIN = { or: 1, and: 2, '<': 3, '>': 3, '<=': 3, '>=': 3, '~=': 3, '==': 3, '..': 5, '+': 6, '-': 6, '*': 7, '/': 7, '//': 7, '%': 7, '^': 10 };
const RIGHT = new Set(['..', '^']); const UNARY = 8;
let uid = 0;

function compile(src, file) {
  const tk = lex(src, file); let p = 0, scope = null;
  const locals = [];   // for the unused-local report
  const cur = () => tk[p], is = t => tk[p].t === t;
  const err = m => { throw new SyntaxError(`${file}:${cur().line}: ${m} near '${cur().v}'`); };
  const need = t => { if (!is(t)) err(`expected '${t}'`); return tk[p++]; };
  const opt = t => is(t) && (p++, true);
  const open = () => { scope = { up: scope, v: new Map() }; }, close = () => { scope = scope.up; };
  const declare = n => { const id = '$' + n + '_' + (++uid); const d = { id, n, line: cur().line, used: false }; scope.v.set(n, d); locals.push(d); return id; };
  const lookup = n => { for (let s = scope; s; s = s.up) if (s.v.has(n)) { const d = s.v.get(n); d.used = true; return d.id; } return null; };
  const mark = line => `\u0001${line}\u0002`;

  // expressions: {c: code, k: 'call'|'va'|'bool'|'var'|...}
  const one = e => e.k === 'call' ? `$1(${e.c})` : e.k === 'va' ? `$va[0]` : e.c;
  const cond = e => e.k === 'bool' ? e.c : `$t(${one(e)})`;
  const list = es => es.map((e, i) => i === es.length - 1 && e.k === 'call' ? `...$x(${e.c})` : i === es.length - 1 && e.k === 'va' ? '...$va' : one(e)).join(',');

  function primary() {
    let e; const t = cur();
    if (t.t === 'name') {
      p++; const id = lookup(t.v);
      e = id ? { c: id, k: 'var', set: v => `${id}=${v}` } : { c: `$g(${JSON.stringify(t.v)})`, k: 'glob', set: v => `$G[${JSON.stringify(t.v)}]=${v}` };
    } else if (opt('(')) { const x = expr(); need(')'); e = { c: `(${one(x)})`, k: x.k === 'bool' ? 'bool' : 'par' }; }
    else err('unexpected symbol');
    for (;;) {
      if (opt('.')) { const k = JSON.stringify(need('name').v), o = one(e); e = { c: `$i(${o},${k})`, k: 'idx', set: v => `$s(${o},${k},${v})` }; }
      else if (opt('[')) { const k = one(expr()), o = one(e); need(']'); e = { c: `$i(${o},${k})`, k: 'idx', set: v => `$s(${o},${k},${v})` }; }
      else if (is(':')) { p++; const n = JSON.stringify(need('name').v), o = one(e), a = args(); e = { c: `$m(${o},${n}${a ? ',' + a : ''})`, k: 'call' }; }
      else if (is('(') || is('str') || is('{')) { const o = one(e), a = args(); e = { c: `$c(${o},${JSON.stringify(o.slice(0, 60))}${a ? ',' + a : ''})`, k: 'call' }; }
      else return e;
    }
  }
  function args() {
    if (is('str')) return JSON.stringify(tk[p++].v);
    if (is('{')) return table().c;
    need('('); if (opt(')')) return ''; const a = exprs(); need(')'); return list(a);
  }
  function exprs() { const a = [expr()]; while (opt(',')) a.push(expr()); return a; }
  function table() {
    need('{'); const arr = [], kv = [];
    while (!is('}')) {
      if (opt('[')) { const k = one(expr()); need(']'); need('='); kv.push(`[${k},${one(expr())}]`); }
      else if (is('name') && tk[p + 1].t === '=') { const k = JSON.stringify(tk[p].v); p += 2; kv.push(`[${k},${one(expr())}]`); }
      else arr.push(expr());
      if (!opt(',') && !opt(';')) break;
    }
    need('}'); return { c: `$T([${list(arr)}],[${kv.join(',')}])`, k: 'tab' };
  }
  function simple() {
    const t = cur();
    switch (t.t) {
      case 'num': p++; return { c: String(t.v), k: 'num' };
      case 'str': p++; return { c: JSON.stringify(t.v), k: 'str' };
      case 'nil': p++; return { c: 'undefined', k: 'nil' };
      case 'true': case 'false': p++; return { c: t.t, k: 'bool' };
      case '...': p++; return { c: '$va', k: 'va' };
      case '{': return table();
      case 'function': p++; return func(false);
      default: return primary();
    }
  }
  function expr(lim = 0) {
    let l;
    if (opt('not')) l = { c: `!${cond(expr(UNARY))}`, k: 'bool' };
    else if (opt('-')) { const e = expr(UNARY); l = e.k === 'num' ? { c: `(-${e.c})`, k: 'num' } : { c: `$neg(${one(e)})`, k: 'x' }; }
    else if (opt('#')) l = { c: `$len(${one(expr(UNARY))})`, k: 'x' };
    else l = simple();
    for (;;) {
      const op = cur().t, pr = BIN[op]; if (!pr || pr <= lim) return l;
      p++; const r = expr(RIGHT.has(op) ? pr - 1 : pr); const a = one(l), b = one(r);
      if (op === 'and') l = l.k === 'bool' && r.k === 'bool' ? { c: `(${a}&&${b})`, k: 'bool' } : { c: `($t($_=${a})?${b}:$_)`, k: 'x' };
      else if (op === 'or') l = l.k === 'bool' && r.k === 'bool' ? { c: `(${a}||${b})`, k: 'bool' } : { c: `($t($_=${a})?$_:${b})`, k: 'x' };
      else if (op === '==') l = { c: `(${a}===${b})`, k: 'bool' };
      else if (op === '~=') l = { c: `(${a}!==${b})`, k: 'bool' };
      else if (op === '..') l = { c: `$cat(${a},${b})`, k: 'x' };
      else if (pr === 3) l = { c: `$cmp(${a},${b},${JSON.stringify(op)})`, k: 'bool' };
      else l = { c: `$ar(${a},${b},${JSON.stringify(op)})`, k: 'x' };
    }
  }
  function func(self) {
    need('('); open(); const ps = []; let va = '';
    if (self) ps.push(declare('self')), scope.v.get('self').used = true;
    while (!is(')')) { if (opt('...')) { va = '...$va'; break; } const n = need('name').v; ps.push(declare(n)); locals[locals.length - 1].param = true; if (!opt(',')) break; }
    need(')'); const b = block(); need('end'); close();
    return { c: `(function(${ps.concat(va ? [va] : []).join(',')}){let $_;${b}})`, k: 'fn' };
  }
  function block() {
    open(); let s = '';
    while (!['end', 'else', 'elseif', 'until', 'eof'].includes(cur().t)) {
      const ret = is('return'); s += stat(); if (ret) break;
    }
    close(); return s;
  }
  function stat() {
    const line = cur().line, M = mark(line);
    if (opt(';')) return '';
    if (opt('do')) { const b = block(); need('end'); return `${M}{${b}}`; }
    if (opt('break')) return `${M}break;`;
    if (is('name') && cur().v === 'continue' && !['=', '.', '(', ':', '[', ','].includes(tk[p + 1].t)) { p++; return `${M}continue;`; }
    if (opt('return')) {
      if (['end', 'else', 'elseif', 'until', 'eof', ';'].includes(cur().t)) { opt(';'); return `${M}return;`; }
      const es = exprs(); opt(';');
      if (es.length === 1) return `${M}return ${es[0].k === 'va' ? '$M($va)' : es[0].c};`;
      return `${M}return $M([${list(es)}]);`;
    }
    if (opt('if')) {
      let s = `${M}if(${cond(expr())}){`; need('then'); s += block() + '}';
      while (is('elseif')) { p++; s += `else if(${cond(expr())}){`; need('then'); s += block() + '}'; }
      if (opt('else')) s += `else{${block()}}`;
      need('end'); return s;
    }
    if (opt('while')) { const c = cond(expr()); need('do'); const b = block(); need('end'); return `${M}while(${c}){$tick();${b}}`; }
    if (opt('repeat')) {
      open(); let b = ''; while (!is('until')) b += stat(); need('until'); const c = cond(expr()); close();
      return `${M}do{$tick();${b}if(${c})break;}while(true);`;
    }
    if (opt('for')) {
      const n = need('name').v;
      if (opt('=')) {
        const a = one(expr()); need(','); const b = one(expr()); const c = opt(',') ? one(expr()) : '1'; need('do');
        open(); const id = declare(n); const u = ++uid; const body = block(); need('end'); close();
        return `${M}for(let i${u}=$n(${a}),e${u}=$n(${b}),s${u}=$n(${c});s${u}>0?i${u}<=e${u}:i${u}>=e${u};i${u}+=s${u}){let ${id}=i${u};${body}}`;
      }
      const ns = [n]; while (opt(',')) ns.push(need('name').v); need('in'); const es = exprs(); need('do');
      open(); const ids = ns.map(declare); scope.v.forEach(d => { d.param = true; }); const body = block(); need('end'); close();
      return `${M}for(const [${ids.join(',')}] of $it([${list(es)}])){${body}}`;
    }
    if (opt('function')) {
      const n = need('name').v; const id = lookup(n);
      let e = id ? { c: id, set: v => `${id}=${v}` } : { c: `$g(${JSON.stringify(n)})`, set: v => `$G[${JSON.stringify(n)}]=${v}` };
      let self = false;
      while (is('.') || is(':')) {
        self = is(':'); p++; const k = JSON.stringify(need('name').v), o = e.c;
        e = { c: `$i(${o},${k})`, set: v => `$s(${o},${k},${v})` }; if (self) break;
      }
      return `${M}${e.set(func(self).c)};`;
    }
    if (opt('local')) {
      if (opt('function')) { const id = declare(need('name').v); return `${M}let ${id};${id}=${func(false).c};`; }
      const ns = [need('name').v]; while (opt(',')) ns.push(need('name').v);
      const es = opt('=') ? exprs() : [];
      if (ns.length === 1 && es.length === 1) { const c = one(es[0]); return `${M}let ${declare(ns[0])}=${c};`; }
      const c = list(es); return `${M}let [${ns.map(declare).join(',')}]=[${c}];`;
    }
    const e = primary();
    if (e.k === 'call' && !is('=') && !is(',')) return `${M}${e.c};`;
    if (/^(\+|-|\*|\/|\.\.)=$/.test(cur().t)) {
      const op = tk[p++].t.slice(0, -1), v = one(expr());
      return `${M}${e.set(op === '..' ? `$cat(${e.c},${v})` : `$ar(${e.c},${v},${JSON.stringify(op)})`)};`;
    }
    const ts = [e]; while (opt(',')) ts.push(primary()); if (ts.some(x => !x.set)) err('cannot assign');
    need('='); const es = exprs();
    if (ts.length === 1) return `${M}${e.set(one(es[0]))};`;
    const u = ++uid; return `${M}{const r${u}=[${list(es)}];${ts.map((x, i) => x.set(`r${u}[${i}]`)).join(';')};}`;
  }
  const body = block(); if (!is('eof')) err('unexpected token');

  let out = '', line = 1; const code = `(function(...$va){let $_;${body}})`;
  for (const part of code.split('\u0001')) {
    const m = /^(\d+)\u0002/.exec(part); if (!m) { out += part; continue; }
    while (line < +m[1]) { out += '\n'; line++; }
    out += part.slice(m[0].length);
  }
  const unused = locals.filter(d => !d.used && !d.param && d.n !== '_').map(d => `${file}:${d.line}: unused local '${d.n}'`);
  return { code: out, unused };
}

// ------------------------------------------------------------- runtime
class M extends Array { }
class T {
  constructor() { this.a = [undefined]; this.h = new Map(); this.mt = null; }
  get(k) {
    if (typeof k === 'number' && k > 0 && k < this.a.length && Number.isInteger(k)) return this.a[k];
    return this.h.get(k);
  }
  set(k, v) {
    const a = this.a;
    if (typeof k === 'number' && k > 0 && Number.isInteger(k)) {
      if (k < a.length) { a[k] = v; if (v === undefined && k === a.length - 1) { while (a.length > 1 && a[a.length - 1] === undefined) a.pop(); } return; }
      if (k === a.length) { if (v === undefined) { this.h.delete(k); return; } a.push(v); if (this.h.size) while (this.h.has(a.length)) { const n = a.length; a.push(this.h.get(n)); this.h.delete(n); } return; }
    }
    if (k === undefined || k !== k) throw new Error('table index is nil or NaN');
    if (v === undefined) this.h.delete(k); else this.h.set(k, v);
  }
}
class V2 { constructor(x, y) { this.X = x; this.Y = y; this.x = x; this.y = y; } }
const show = v => v === undefined ? 'nil' : v instanceof T ? 'table' : typeof v === 'function' ? 'function' : typeof v === 'number' ? fmtNum(v) : String(v);
const fmtNum = v => Number.isInteger(v) ? String(v) : v === Infinity ? 'inf' : v === -Infinity ? '-inf' : v !== v ? 'nan' : String(Number(v.toPrecision(14)));
const type = v => v === undefined ? 'nil' : v instanceof T ? 'table' : typeof v === 'boolean' ? 'boolean' : typeof v === 'object' ? 'userdata' : typeof v;

function patToRe(pat) {      // Lua pattern -> RegExp source (subset, no %b/%f)
  const cls = { a: 'A-Za-z', d: '0-9', s: '\\s', w: 'A-Za-z0-9', l: 'a-z', u: 'A-Z', p: '!-\\/:-@\\[-`{-~' };
  let r = '', i = 0, inSet = false;
  while (i < pat.length) {
    const c = pat[i];
    if (c === '%') {
      const n = pat[++i]; const l = n.toLowerCase();
      if (cls[l]) r += inSet ? cls[l] : `[${n === l ? '' : '^'}${cls[l]}]`; else r += '\\' + n;
    } else if (c === '[') { inSet = true; r += '['; if (pat[i + 1] === '^') { r += '^'; i++; } }
    else if (c === ']') { inSet = false; r += ']'; }
    else if (c === '-' && !inSet) r += '*?';
    else if ('{}|\\/'.includes(c)) r += '\\' + c; else r += c;
    i++;
  }
  return r;
}

function createRuntime(opts = {}) {
  const G = Object.create(null); let ticks = 0;
  const L = (o) => { const t = new T(); for (const k in o) t.set(k, o[k]); return t; };
  const rnd = opts.random || Math.random;
  const strlib = {
    sub: (s, i, j = -1) => { const n = s.length; if (i < 0) i = Math.max(n + i + 1, 1); else if (i === 0) i = 1; if (j < 0) j = n + j + 1; else if (j > n) j = n; return i > j ? '' : s.slice(i - 1, j); },
    len: s => s.length, upper: s => s.replace(/[a-z]+/g, m => m.toUpperCase()), lower: s => s.replace(/[A-Z]+/g, m => m.toLowerCase()),
    rep: (s, n) => n > 0 ? s.repeat(n) : '',
    byte: (s, i = 1, j = i) => { const r = new M(); for (let k = i; k <= j && k <= s.length; k++) r.push(s.charCodeAt(k - 1)); return r.length === 1 ? r[0] : r; },
    char: (...c) => String.fromCharCode(...c),
    format: (f, ...a) => {
      let i = 0; return f.replace(/%([-0 +]*)(\d*)(?:\.(\d+))?([dsfgxiu%])/g, (_, fl, w, pr, t) => {
        if (t === '%') return '%'; if (i >= a.length) throw new Error('missing argument to format'); const v = a[i++]; let s;
        if (t === 's') s = show(v); else {
          if (typeof v !== 'number') throw new Error('number expected in format, got ' + show(v));
          s = t === 'f' ? (Number.isInteger(v) && pr === '0' ? String(BigInt(v)) : v.toFixed(pr === undefined ? 6 : +pr)) : t === 'x' ? v.toString(16) : t === 'g' ? String(v) : String(Math.trunc(v));
          if ('diu'.includes(t) && !Number.isInteger(v)) throw new Error("%d needs an integer, got " + v);
        }
        w = +w || 0; return fl.includes('-') ? s.padEnd(w) : s.padStart(w, fl.includes('0') ? '0' : ' ');
      });
    },
    gmatch: (s, pat) => { const re = new RegExp(patToRe(pat), 'g'); return () => { const m = re.exec(s); if (!m) return undefined; if (m[0] === '') re.lastIndex++; return m.length > 1 ? M.from(m.slice(1)) : m[0]; }; },
    match: (s, pat) => { const m = new RegExp(patToRe(pat)).exec(s); return !m ? undefined : m.length > 1 ? M.from(m.slice(1)) : m[0]; },
    find: (s, x, i = 1, plain) => { if (plain) { const k = s.indexOf(x, i - 1); return k < 0 ? undefined : M.from([k + 1, k + x.length]); } const m = new RegExp(patToRe(x)).exec(s.slice(i - 1)); return m ? M.from([m.index + i, m.index + i - 1 + m[0].length]) : undefined; },
    gsub: (s, pat, r) => { let n = 0; const o = s.replace(new RegExp(patToRe(pat), 'g'), (...m) => { n++; const c = typeof m[1] === 'string' ? m[1] : m[0]; if (typeof r === 'string') return r.replace(/%(\d)/g, (_, d) => d === '0' ? m[0] : m[+d]); const v = r instanceof T ? r.get(c) : env.$1(r(c)); return v === undefined || v === false ? m[0] : show(v); }); return M.from([o, n]); },
  };
  strlib.sub.length;
  const num = (v, w) => { if (typeof v !== 'number') throw new Error(`number expected in ${w}, got ${show(v)}`); return v; };
  const env = {
    $G: G, $T(a, kv) { const t = new T(); while (a.length && a[a.length - 1] === undefined) a.pop(); if (a.includes(undefined)) a.forEach((v, i) => v !== undefined && t.set(i + 1, v)); else t.a.push(...a); for (const [k, v] of kv) if (v !== undefined) t.set(k, v); return t; },
    $g(n) { const v = G[n]; if (v === undefined) throw new Error(`undefined global '${n}'`); return v; },
    $t: v => v !== undefined && v !== false, $1: v => v instanceof M ? v[0] : v, $x: v => v instanceof M ? v : [v],
    $M: a => a instanceof M ? a : M.from(a), $n: v => num(v, 'for'),
    $i(o, k) {
      if (o instanceof T) { let v = o.get(k); while (v === undefined && o.mt) { const ix = o.mt.get('__index'); if (!(ix instanceof T)) break; o = ix; v = o.get(k); } return v; }
      if (typeof o === 'string') return strlib[k];
      if (o === undefined || typeof o !== 'object') throw new Error(`attempt to index ${show(o)} with '${show(k)}'`);
      if (!(k in o)) { if (o.$lenient) return undefined; throw new Error(`host object ${o.constructor.name} has no member '${show(k)}'`); } return o[k];
    },
    $s(o, k, v) {
      if (o instanceof T) return o.set(k, v);
      if (o === undefined || typeof o !== 'object') throw new Error(`attempt to set field '${show(k)}' of ${show(o)}`);
      if (o instanceof V2 || !(k in o)) throw new Error(`cannot set host member '${show(k)}'`); o[k] = v;
    },
    $m(o, n, ...a) { const f = env.$i(o, n); if (typeof f !== 'function') throw new Error(`attempt to call method '${n}' (${show(f)})`); return typeof o === 'object' && !(o instanceof T) ? f.apply(o, a) : f(o, ...a); },
    $c(f, n, ...a) { if (typeof f !== 'function') throw new Error(`attempt to call ${show(f)} value: ${n}`); return f(...a); },
    $len(v) { if (v instanceof T) return v.a.length - 1; if (typeof v === 'string') return v.length; throw new Error('attempt to get length of ' + show(v)); },
    $neg: v => -num(v, 'unary minus'),
    $cat(a, b) { for (const v of [a, b]) if (typeof v !== 'string' && typeof v !== 'number') throw new Error(`attempt to concatenate ${show(v)}`); return show(a) + show(b); },
    $cmp(a, b, op) { if (typeof a !== typeof b || (typeof a !== 'number' && typeof a !== 'string')) throw new Error(`attempt to compare ${show(a)} ${op} ${show(b)}`); return op === '<' ? a < b : op === '>' ? a > b : op === '<=' ? a <= b : a >= b; },
    $ar(a, b, op) {
      if (typeof a === 'number' && typeof b === 'number') switch (op) {
        case '+': return a + b; case '-': return a - b; case '*': return a * b; case '/': return a / b;
        case '%': return a - Math.floor(a / b) * b; case '//': return Math.floor(a / b); case '^': return Math.pow(a, b);
      }
      if (a instanceof V2 && b instanceof V2 && (op === '+' || op === '-')) return op === '+' ? new V2(a.X + b.X, a.Y + b.Y) : new V2(a.X - b.X, a.Y - b.Y);
      if (a instanceof V2 && typeof b === 'number' && op === '*') return new V2(a.X * b, a.Y * b);
      throw new Error(`attempt to perform arithmetic (${op}) on ${show(a)} and ${show(b)}`);
    },
    $it(e) {
      if (e[0] && e[0].$iter) return e[0].$iter;
      const [f, s] = e; let c = e[2];
      return { [Symbol.iterator]: () => ({ next: () => { const r = env.$x(f(s, c)); if (r[0] === undefined) return { done: true }; c = r[0]; return { done: false, value: r }; } }) };
    },
    $tick() { if (++ticks > 5e8) throw new Error('infinite loop'); },
  };
  G.ipairs = t => { if (!(t instanceof T)) throw new Error('ipairs: table expected, got ' + show(t)); return { $iter: { *[Symbol.iterator]() { for (let i = 1; ; i++) { const v = t.get(i); if (v === undefined) return; yield [i, v]; } } } }; };
  G.pairs = t => { if (!(t instanceof T)) throw new Error('pairs: table expected, got ' + show(t)); const l = []; for (let i = 1; i < t.a.length; i++) if (t.a[i] !== undefined) l.push([i, t.a[i]]); for (const e of t.h) l.push(e); return { $iter: l }; };
  G.next = t => { for (let i = 1; i < t.a.length; i++) return M.from([i, t.a[i]]); for (const e of t.h) return M.from(e); return undefined; };
  G.setmetatable = (t, m) => { t.mt = m; return t; }; G.getmetatable = t => t.mt || undefined;
  G.type = type; G.typeof = type; G.tostring = show;
  G.tonumber = (v, b) => { if (typeof v === 'number') return v; if (typeof v !== 'string' || v.trim() === '') return undefined; const n = b ? parseInt(v, b) : Number(v); return n !== n ? undefined : n; };
  G.error = m => { throw new Error(show(m)); }; G.assert = (v, m) => { if (!env.$t(v)) throw new Error(m || 'assertion failed'); return v; };
  G.pcall = (f, ...a) => { try { return M.from([true, ...env.$x(f(...a))]); } catch (e) { return M.from([false, e.message]); } };
  G.print = (...a) => console.log('[print]', a.map(show).join('\t')); G.log = G.print;
  G.unpack = (t, i = 1, j = t.a.length - 1) => { const r = new M(); for (let k = i; k <= j; k++) r.push(t.get(k)); return r; };
  const ml = { pi: Math.PI, huge: Infinity };
  for (const f of ['abs', 'ceil', 'cos', 'sin', 'tan', 'sqrt', 'exp', 'floor', 'log', 'acos', 'asin', 'atan', 'max', 'min', 'atan2', 'pow']) ml[f] = (...a) => { a.forEach(v => num(v, 'math.' + f)); return Math[f](...a); };
  ml.deg = r => r * 180 / Math.PI; ml.rad = d => d * Math.PI / 180; ml.fmod = (a, b) => a % b;
  ml.sign = v => Math.sign(v); ml.clamp = (v, a, b) => { if (a > b) throw new Error('math.clamp max < min'); return Math.min(b, Math.max(a, v)); }; ml.round = v => Math.round(v);
  ml.random = (a, b) => { if (a === undefined) return rnd(); if (b === undefined) { b = a; a = 1; } a = Math.trunc(a); b = Math.trunc(b); if (a > b) throw new Error('math.random: interval is empty'); return a + Math.floor(rnd() * (b - a + 1)); };
  ml.randomseed = () => { }; G.math = L(ml);
  const tl = {
    insert: (t, i, v) => { if (v === undefined) { if (i === undefined) throw new Error('table.insert nil'); t.set(t.a.length, i); } else t.a.splice(i, 0, v); },
    remove: (t, i) => { const n = t.a.length - 1; if (n === 0) return undefined; if (i === undefined) i = n; if (i < 1 || i > n) return undefined; return t.a.splice(i, 1)[0]; },
    concat: (t, s = '') => t.a.slice(1).map(v => { if (typeof v !== 'string' && typeof v !== 'number') throw new Error('concat of ' + show(v)); return show(v); }).join(s),
    sort: (t, f) => { const a = t.a.slice(1); a.sort(f ? (x, y) => env.$t(env.$1(f(x, y))) ? -1 : env.$t(env.$1(f(y, x))) ? 1 : 0 : (x, y) => x < y ? -1 : x > y ? 1 : 0); t.a = [undefined, ...a]; },
    unpack: G.unpack, clear: t => { t.a = [undefined]; t.h.clear(); },
  };
  G.table = L(tl); G.string = L(strlib); G.os = L({ clock: () => Date.now() / 1000, time: () => Math.floor(Date.now() / 1000) });
  G.vec2 = (x, y) => new V2(num(x, 'vec2'), num(y, 'vec2'));

  const ctx = vm.createContext({ ...env, console });
  const unused = [];
  const load = (src, file) => { const r = compile(src, file); unused.push(...r.unused); return vm.runInContext(r.code, ctx, { filename: file }); };
  return { G, T, M, V2, load, unused, show, env, resetTicks: () => { ticks = 0; } };
}

module.exports = { compile, createRuntime, T, M, V2 };
