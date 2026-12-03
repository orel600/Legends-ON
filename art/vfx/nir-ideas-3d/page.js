import { renderCard, IDEA_LIST, ready } from './fx.js';
const INFO = window.NIR_INFO;
const host = document.getElementById('moves'); const cards = [];
for (const m of INFO) {
  const sec = document.createElement('section'); sec.className = 'move';
  sec.innerHTML = `<div class="mh"><span class="mid">${m.id}</span><div><h2>${m.name} <small>${m.kit}</small></h2><p>${m.desc}</p></div></div><div class="grid"></div>`;
  host.appendChild(sec); const grid = sec.querySelector('.grid');
  for (const st of ['A', 'B', 'C']) {
    const f = document.createElement('figure'); f.className = 'card s' + st;
    f.innerHTML = `<div class="fig"><canvas width="960" height="600"></canvas><span class="pc"></span></div><figcaption class="cap"><b>${m.id}-${st}</b><div><h3>${m.v[st][0]}</h3><p>${m.v[st][1]}</p></div></figcaption>`;
    grid.appendChild(f);
    const c = { id: m.id, st, L: IDEA_LIST[m.id].L, cv: f.querySelector('canvas'), pc: f.querySelector('.pc'), vis: false, t0: performance.now() + Math.random() * 400, peak: 0 };
    c.ctx = c.cv.getContext('2d'); cards.push(c);
  }
}
const io = new IntersectionObserver(es => es.forEach(e => { const c = cards.find(c => c.cv === e.target); if (c) c.vis = e.isIntersecting }), { rootMargin: '100px' });
cards.forEach(c => io.observe(c.cv));
function frame(now) {
  if (window.__stop) return;
  for (const c of cards) {
    if (!c.vis) continue; const T = c.L + .6; const t = ((now - c.t0) / 1000 % T + T) % T;
    const pc = renderCard(c.id, c.st, Math.min(t, c.L), c.ctx); c.peak = Math.max(c.peak * .995, pc); c.pc.textContent = `חלקיקים: ${pc} (שיא ${Math.round(c.peak)})`;
  }
  requestAnimationFrame(frame);
}
ready.then(() => { document.body.classList.add('ready'); requestAnimationFrame(frame) }).catch(e => { console.error(e); document.getElementById('moves').insertAdjacentHTML('afterbegin', '<p>הטעינה נכשלה: ' + e.message + '</p>') });
window.__renderAtCtx = (id, st, t, ctx) => renderCard(id, st, t, ctx);
