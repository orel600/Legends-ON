import { renderCard, MOVE_LIST, ready } from './fx3d.js';
const INFO = window.TANK_INFO, SND = window.TANK_SND || {};
const host = document.getElementById('moves'); const cards = [];
for (const m of INFO) {
  const sec = document.createElement('section'); sec.className = 'move';
  sec.innerHTML = `<div class="mh"><span class="mid">${m.id}</span><div><h2>${m.name} <small>${m.kit}</small></h2><p>${m.desc}</p></div></div><div class="grid"></div>`;
  host.appendChild(sec); const grid = sec.querySelector('.grid');
  for (const st of ['A', 'B', 'C']) {
    const f = document.createElement('figure'); f.className = 'card s' + st;
    f.innerHTML = `<div class="fig"><canvas width="960" height="600"></canvas><span class="pc"></span></div><figcaption class="cap"><b>${m.id}-${st}</b><div><h3>${m.v[st][0]}</h3><p>${m.v[st][1]}</p></div><button type="button" aria-pressed="false">▶ נגן עם סאונד</button><a class="vid" href="v/${m.id}-${st}.mp4" target="_blank" rel="noopener">🎬 סרטון עם סאונד</a></figcaption>`;
    grid.appendChild(f); const c = { id: m.id, st, L: MOVE_LIST[m.id].L, cv: f.querySelector('canvas'), pc: f.querySelector('.pc'), btn: f.querySelector('button'), vis: false, t0: performance.now(), peak: 0, varI: 0 };
    c.ctx = c.cv.getContext('2d'); cards.push(c);
    c.btn.onclick = () => playCard(c);
  }
}
const io = new IntersectionObserver(es => es.forEach(e => { const c = cards.find(c => c.cv === e.target); if (c) c.vis = e.isIntersecting }), { rootMargin: '100px' });
cards.forEach(c => io.observe(c.cv));
// sound: one HTML audio element (plays even with the iPhone silent switch, unlike Web Audio)
const audio = new Audio(); audio.preload = 'auto'; audio.playsInline = true; audio.setAttribute('playsinline', '');
try { if (navigator.audioSession) navigator.audioSession.type = 'playback' } catch (e) { }
let cur = null, soundOn = true;
const sb = document.getElementById('soundbtn');
function setSB() { sb.textContent = soundOn ? '🔊 סאונד פועל' : '🔇 סאונד כבוי'; sb.setAttribute('aria-pressed', soundOn ? 'true' : 'false') }
sb.onclick = () => { soundOn = !soundOn; setSB(); if (!soundOn) audio.pause(); else if (cur) playVariant(cur) }; setSB();
function playVariant(c) { if (!soundOn) return; const v = (c.varI++ % 3) + 1; const u = SND[`${c.id}-${c.st}-${v}`]; if (!u) return; audio.src = u; audio.currentTime = 0; const pr = audio.play(); if (pr && pr.catch) pr.catch(e => { sb.textContent = '🔇 לחץ כאן להפעלת סאונד' }) }
function playCard(c) {
  if (cur && cur !== c) { cur.btn.setAttribute('aria-pressed', 'false'); cur.btn.textContent = '▶ נגן עם סאונד' }
  if (cur === c) { audio.pause(); c.btn.setAttribute('aria-pressed', 'false'); c.btn.textContent = '▶ נגן עם סאונד'; cur = null; return }
  cur = c; c.btn.setAttribute('aria-pressed', 'true'); c.btn.textContent = '■ עצור'; c.t0 = performance.now(); c.loopN = 0;
  if (!soundOn) { soundOn = true; setSB() }
  playVariant(c); // inside the tap, so the phone allows it
}
// one shared WebGL renderer draws every visible card in turn
const SPEED = 1;
function frame(now) {
  if (window.__stop) return;
  for (const c of cards) {
    if (!c.vis) continue; const T = c.L + .7; const el = (now - c.t0) / 1000 * SPEED; const t = el % T; const n = Math.floor(el / T);
    if (cur === c && n !== c.loopN) { c.loopN = n; playVariant(c) }
    const pc = renderCard(c.id, c.st, Math.min(t, c.L), c.ctx); c.peak = Math.max(c.peak * .995, pc); c.pc.textContent = `חלקיקים: ${pc} (שיא ${Math.round(c.peak)})`;
  }
  requestAnimationFrame(frame);
}
ready.then(() => { document.body.classList.add('ready'); requestAnimationFrame(frame) }).catch(e => { console.error(e); document.getElementById('moves').insertAdjacentHTML('afterbegin', '<p>הטעינה נכשלה: ' + e.message + '</p>') });
window.__renderAtCtx = (id, st, t, ctx) => renderCard(id, st, t, ctx);
window.__renderAt = (id, st, t) => { const c = cards.find(c => c.id === id && c.st === st); return renderCard(id, st, t, c.ctx) };
