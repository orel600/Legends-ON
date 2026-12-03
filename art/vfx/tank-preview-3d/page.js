import { renderCard, MOVE_LIST, ready } from './fx3d.js';
const INFO = window.TANK_INFO, SND = window.TANK_SND || {};
const host = document.getElementById('moves'); const cards = [];
for (const m of INFO) {
  const sec = document.createElement('section'); sec.className = 'move';
  sec.innerHTML = `<div class="mh"><span class="mid">${m.id}</span><div><h2>${m.name} <small>${m.kit}</small></h2><p>${m.desc}</p></div></div><div class="grid"></div>`;
  host.appendChild(sec); const grid = sec.querySelector('.grid');
  for (const st of ['A', 'B', 'C']) {
    const f = document.createElement('figure'); f.className = 'card s' + st;
    f.innerHTML = `<div class="fig"><canvas width="960" height="600"></canvas><span class="pc"></span></div><figcaption class="cap"><b>${m.id}-${st}</b><div><h3>${m.v[st][0]}</h3><p>${m.v[st][1]}</p></div><button type="button" aria-pressed="false">▶ נגן עם סאונד</button></figcaption>`;
    grid.appendChild(f); const c = { id: m.id, st, L: MOVE_LIST[m.id].L, cv: f.querySelector('canvas'), pc: f.querySelector('.pc'), btn: f.querySelector('button'), vis: false, t0: performance.now(), peak: 0, varI: 0 };
    c.ctx = c.cv.getContext('2d'); cards.push(c);
    c.btn.onclick = () => playCard(c);
  }
}
const io = new IntersectionObserver(es => es.forEach(e => { const c = cards.find(c => c.cv === e.target); if (c) c.vis = e.isIntersecting }), { rootMargin: '100px' });
cards.forEach(c => io.observe(c.cv));
let AC = null, cur = null, curSrc = null; const BUF = {};
async function buf(key) { if (BUF[key]) return BUF[key]; const u = SND[key]; if (!u) return null; const r = await fetch(u); const a = await r.arrayBuffer(); BUF[key] = await AC.decodeAudioData(a); return BUF[key] }
async function playCard(c) {
  if (!AC) AC = new (window.AudioContext || window.webkitAudioContext)(); if (AC.state === 'suspended') await AC.resume();
  if (cur && cur !== c) { cur.btn.setAttribute('aria-pressed', 'false'); cur.btn.textContent = '▶ נגן עם סאונד' }
  if (curSrc) { try { curSrc.stop() } catch (e) { } curSrc = null }
  if (cur === c && c.btn.getAttribute('aria-pressed') === 'true') { c.btn.setAttribute('aria-pressed', 'false'); c.btn.textContent = '▶ נגן עם סאונד'; cur = null; return }
  cur = c; c.btn.setAttribute('aria-pressed', 'true'); c.btn.textContent = '■ עצור'; c.t0 = performance.now(); c.loopN = -1;
}
// one shared WebGL renderer draws every visible card in turn
const SPEED = 1;
function frame(now) {
  if (window.__stop) return;
  for (const c of cards) {
    if (!c.vis) continue; const T = c.L + .7; const el = (now - c.t0) / 1000 * SPEED; const t = el % T; const n = Math.floor(el / T);
    if (cur === c && n !== c.loopN) { c.loopN = n; const v = (c.varI++ % 3) + 1; buf(`${c.id}-${c.st}-${v}`).then(b => { if (!b || cur !== c) return; if (curSrc) try { curSrc.stop() } catch (e) { } const s = AC.createBufferSource(); s.buffer = b; s.connect(AC.destination); s.start(); curSrc = s }) }
    const pc = renderCard(c.id, c.st, Math.min(t, c.L), c.ctx); c.peak = Math.max(c.peak * .995, pc); c.pc.textContent = `חלקיקים: ${pc} (שיא ${Math.round(c.peak)})`;
  }
  requestAnimationFrame(frame);
}
ready.then(() => { document.body.classList.add('ready'); requestAnimationFrame(frame) }).catch(e => { console.error(e); document.getElementById('moves').insertAdjacentHTML('afterbegin', '<p>הטעינה נכשלה: ' + e.message + '</p>') });
window.__renderAtCtx = (id, st, t, ctx) => renderCard(id, st, t, ctx);
window.__renderAt = (id, st, t) => { const c = cards.find(c => c.id === id && c.st === st); return renderCard(id, st, t, c.ctx) };
