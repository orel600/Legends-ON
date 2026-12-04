// Options page for one class: the set viewer on top (colourway = armour + attack colour), then every move x 3 styles.
import * as E from './engine.js';
const cls = (await import('./' + window.CLS_KEY + '.js')).default;
const $ = s => document.querySelector(s);
await E.init(cls);
const SND = window.CLS_SND || {};
// ---- set (armour) ----
const way = { cur: cls.defaultWay };
if (window.ARMOUR_FILES) { await E.loadArmour(window.ARMOUR_FILES, window.ARMOUR_MOUNTS, cls.ways, cls.glowCell); E.setArmour(way.cur) }
const swatch = w => `linear-gradient(90deg,${w.cells[0]} 0 38%,${w.cells[2]} 38% 66%,${w.cells[3]} 66% 84%,${w.main} 84%)`;
function chips(el, items, cur, onPick) { el.innerHTML = ''; for (const [v, label, sw] of items) { const b = document.createElement('button'); b.type = 'button'; b.className = 'chip'; b.dataset.v = v; b.setAttribute('aria-pressed', String(cur === v)); if (sw) { const i = document.createElement('i'); i.style.background = sw; b.append(i) } b.append(label); b.onclick = () => { for (const c of el.children) c.setAttribute('aria-pressed', String(c.dataset.v === v)); onPick(v) }; el.append(b) } }
const V = { mode: 'idle', st: 'A', orbit: 0, drag: null, t0: performance.now(), auto: true };
function setWay(v) { way.cur = v; if (v === 'none') { E.setArmour(null); E.setWay(cls.defaultWay) } else { E.setArmour(v); E.setWay(v) } $('#cap').textContent = v === 'none' ? `${cls.he} בלי סט: רק הגוף והנשק. ככה רואים מה הסט מוסיף.` : cls.ways[v].note + ' כל המכות בדף נצבעות בצבע של הסט.'; document.querySelectorAll('.vid').forEach(a => a.hidden = v !== cls.defaultWay && v !== 'none') }
chips($('#ways'), [...Object.entries(cls.ways).map(([k, w]) => [k, w.he, swatch(w)]), ['none', 'בלי סט', '#2a2430']], way.cur, setWay);
chips($('#modes'), [['idle', 'עמידה (סיבוב)'], ...cls.INFO.map(m => [m.id, m.id + ' ' + m.name])], 'idle', v => { V.mode = v; V.t0 = performance.now() });
chips($('#styles'), ['A', 'B', 'C'].map(s => [s, s + ' ' + cls.STYLES[s][0]]), 'A', v => { V.st = v; V.t0 = performance.now() });
if (cls.arrowOptions && $('#extra2')) chips($('#extra2'), cls.arrowOptions.list, cls.arrowOptions.cur(), v => cls.arrowOptions.set(v));
{ const WO = cls.bowOptions || cls.daggerOptions; if (WO && $('#extra')) chips($('#extra'), WO.list, WO.cur(), v => WO.set(v)); }
const vc = $('#view'), vx = vc.getContext('2d');
vc.addEventListener('pointerdown', e => { V.drag = { x: e.clientX, o: V.orbit }; V.auto = false; vc.setPointerCapture(e.pointerId) });
vc.addEventListener('pointermove', e => { if (V.drag) V.orbit = V.drag.o - (e.clientX - V.drag.x) / vc.clientWidth * 4 });
vc.addEventListener('pointerup', () => { V.drag = null });
let viewVis = true; new IntersectionObserver(es => es.forEach(e => viewVis = e.isIntersecting)).observe(vc);
// ---- move cards ----
const host = $('#moves'); const cards = [];
for (const m of cls.INFO) {
  const sec = document.createElement('section'); sec.className = 'move';
  sec.innerHTML = `<div class="mh"><span class="mid">${m.id}</span><div><h2>${m.name} <small>${m.kit}</small></h2><p>${m.desc}</p></div></div><div class="grid"></div>`;
  host.appendChild(sec); const grid = sec.querySelector('.grid');
  for (const st of ['A', 'B', 'C']) {
    const f = document.createElement('figure'); f.className = 'card s' + st;
    f.innerHTML = `<div class="fig"><canvas width="960" height="600"></canvas><span class="pc"></span></div><figcaption class="cap"><b>${m.id}-${st}</b><div><h3>${m.v ? m.v[st][0] : cls.STYLES[st][0]}</h3><p>${m.v ? m.v[st][1] : (cls.MOVES[m.id].budget || '')}</p></div><button type="button" aria-pressed="false">▶ נגן עם סאונד</button><a class="vid" href="v/${m.id}-${st}.mp4" target="_blank" rel="noopener">🎬 סרטון עם סאונד</a></figcaption>`;
    grid.appendChild(f); const c = { id: m.id, st, L: cls.MOVES[m.id].L, cv: f.querySelector('canvas'), pc: f.querySelector('.pc'), btn: f.querySelector('button'), vis: false, t0: performance.now(), peak: 0, varI: 0 };
    c.ctx = c.cv.getContext('2d'); cards.push(c); c.btn.onclick = () => playCard(c);
  }
}
const io = new IntersectionObserver(es => es.forEach(e => { const c = cards.find(c => c.cv === e.target); if (c) c.vis = e.isIntersecting }), { rootMargin: '100px' });
cards.forEach(c => io.observe(c.cv));
// one HTML audio element (plays with the iPhone silent switch, unlike Web Audio)
const audio = new Audio(); audio.preload = 'auto'; audio.playsInline = true; audio.setAttribute('playsinline', '');
try { if (navigator.audioSession) navigator.audioSession.type = 'playback' } catch (e) { }
let cur = null, soundOn = true; const sb = $('#soundbtn');
function setSB() { sb.textContent = soundOn ? '🔊 סאונד פועל' : '🔇 סאונד כבוי'; sb.setAttribute('aria-pressed', soundOn ? 'true' : 'false') }
sb.onclick = () => { soundOn = !soundOn; setSB(); if (!soundOn) audio.pause(); else if (cur) playVariant(cur) }; setSB();
function playVariant(c) { if (!soundOn) return; const v = (c.varI++ % 3) + 1; const u = SND[`${c.id}-${c.st}-${v}`]; if (!u) return; audio.src = u; audio.currentTime = 0; const pr = audio.play(); if (pr && pr.catch) pr.catch(() => { sb.textContent = '🔇 לחץ כאן להפעלת סאונד' }) }
function playCard(c) {
  if (cur && cur !== c) { cur.btn.setAttribute('aria-pressed', 'false'); cur.btn.textContent = '▶ נגן עם סאונד' }
  if (cur === c) { audio.pause(); c.btn.setAttribute('aria-pressed', 'false'); c.btn.textContent = '▶ נגן עם סאונד'; cur = null; return }
  cur = c; c.btn.setAttribute('aria-pressed', 'true'); c.btn.textContent = '■ עצור'; c.t0 = performance.now(); c.loopN = 0;
  if (!soundOn) { soundOn = true; setSB() } playVariant(c);
}
let last = performance.now();
function frame(now) {
  if (window.__stop) return; const dt = (now - last) / 1000; last = now;
  if (viewVis) { const t = (now - V.t0) / 1000; if (V.mode === 'idle') { if (V.auto && !V.drag) V.orbit += dt * .35; E.renderIdle(V.st, t, vx, V.orbit) } else { const M = cls.MOVES[V.mode]; E.renderCard(V.mode, V.st, t % (M.L + .5), vx) } }
  for (const c of cards) {
    if (!c.vis) continue; const T = c.L + .7; const el = (now - c.t0) / 1000; const t = el % T; const n = Math.floor(el / T);
    if (cur === c && n !== c.loopN) { c.loopN = n; playVariant(c) }
    const pc = E.renderCard(c.id, c.st, Math.min(t, c.L), c.ctx); c.peak = Math.max(c.peak * .995, pc); c.pc.textContent = `חלקיקים: ${pc} (שיא ${Math.round(c.peak)})`;
  }
  requestAnimationFrame(frame);
}
setWay(way.cur); document.body.classList.add('ready'); $('#loading')?.remove(); requestAnimationFrame(frame);
window.__renderAtCtx = (id, st, t, ctx) => E.renderCard(id, st, t, ctx);
window.__idleAt = (st, t, ctx, o) => E.renderIdle(st, t, ctx, o);
window.__setWay = setWay;
