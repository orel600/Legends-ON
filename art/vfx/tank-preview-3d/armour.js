import { ready, loadArmour, setArmour, renderIdle, renderCard, MOVE_LIST } from './fx3d.js';
const $ = s => document.querySelector(s);
const cv = $('#view'), ctx = cv.getContext('2d');
const W = window.TANK_WAYS;
const state = { way: 'crimson', mode: 'idle', st: 'A', orbit: 0, drag: null, t0: performance.now(), autoSpin: true };
function chips(el, items, key, onPick) {
  el.innerHTML = ''; for (const [v, label, sw] of items) { const b = document.createElement('button'); b.type = 'button'; b.className = 'chip'; b.dataset.v = v; b.setAttribute('aria-pressed', String(state[key] === v));
    if (sw) { const i = document.createElement('i'); i.style.background = sw; b.append(i) } b.append(label); b.onclick = () => { state[key] = v; for (const c of el.children) c.setAttribute('aria-pressed', String(c.dataset.v === v)); onPick(v) }; el.append(b) }
}
const swatch = w => `linear-gradient(90deg,${w.cells[0]} 0 40%,${w.cells[2]} 40% 70%,${w.cells[1]} 70% 88%,${w.cells[3]} 88%)`;
chips($('#ways'), [...Object.entries(W).map(([k, w]) => [k, w.he, swatch(w)]), ['none', 'בלי סט', '#2a2430']], 'way', v => { setArmour(v === 'none' ? null : v); caption() });
chips($('#modes'), [['idle', 'עמידה (סיבוב)'], ['TN1', 'TN1 קומבו'], ['TN4', 'TN4 שובר אדמה'], ['TN8', 'TN8 קפיצת טיטאן']], 'mode', () => { state.t0 = performance.now(); caption() });
chips($('#styles'), [['A', 'A מותך'], ['B', 'B ריק'], ['C', 'C רונות דם']], 'st', () => { state.t0 = performance.now() });
function caption() { const w = W[state.way]; $('#cap').textContent = state.way === 'none' ? 'הטנק בלי שריון: רק הגוף והמוטות. ככה רואים מה הסט מוסיף.' : w.note }
cv.addEventListener('pointerdown', e => { state.drag = { x: e.clientX, o: state.orbit }; state.autoSpin = false; cv.setPointerCapture(e.pointerId) });
cv.addEventListener('pointermove', e => { if (state.drag) state.orbit = state.drag.o - (e.clientX - state.drag.x) / cv.clientWidth * 4 });
cv.addEventListener('pointerup', () => { state.drag = null });
let last = performance.now();
function frame(now) {
  if (window.__stop) return; const dt = (now - last) / 1000; last = now;
  const t = (now - state.t0) / 1000;
  if (state.mode === 'idle') { if (state.autoSpin && !state.drag) state.orbit += dt * .35; renderIdle('B', t, ctx, state.orbit) }
  else { const M = MOVE_LIST[state.mode]; renderCard(state.mode, state.st, (t % (M.L + .4)), ctx) }
  requestAnimationFrame(frame);
}
(async () => {
  await ready;
  const files = {}; for (const [k, v] of Object.entries(window.ARMOUR_FILES)) files[k] = v;
  await loadArmour(files, window.ARMOUR_MOUNTS, W); setArmour(state.way); caption();
  document.body.classList.add('ready'); $('#loading').remove(); requestAnimationFrame(frame);
})();
window.__render = (way, mode, st, t, orbit, c) => { setArmour(way === 'none' ? null : way); return mode === 'idle' ? renderIdle('B', t, c, orbit) : renderCard(mode, st, t, c) };
