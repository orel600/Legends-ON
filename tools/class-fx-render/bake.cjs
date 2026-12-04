// node bake.cjs <preview dir> <jobs.json> <out dir>
// Renders the picked sample's OWN code (art/vfx/class-preview-3d on the looks branch) frame by frame with
// only the effect layers: no hero, enemy, floor, wall, fog, colour grading or camera shake/zoom (the game
// plays those itself). Each frame is drawn twice, on black and on white, so matte.py can recover true
// alpha (black cores stay opaque black, glows stay soft). Camera = the move's base camera, fixed.
// Writes <out>/<job>/b_####.png, w_####.png and <out>/<job>/meta.json (fps, anchor + knight in pixels).
const { chromium } = require('playwright'); const fs = require('fs'); const path = require('path');
const [dir, jobsFile, out] = process.argv.slice(2); const serve = require(path.join(path.resolve(dir), 'serve.cjs'));
const jobs = JSON.parse(fs.readFileSync(jobsFile, 'utf8'));
(async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const byCls = {}; for (const j of jobs) (byCls[j.cls] = byCls[j.cls] || []).push(j);
  for (const [cls, list] of Object.entries(byCls)) {
    const p = await b.newPage({ viewport: { width: 960, height: 600 } }); p.on('pageerror', e => console.log('E:', e.message));
    await serve(p, path.resolve(dir));
    await p.goto('http://t.local/dev.html?c=' + cls + '&armour=1'); await p.waitForFunction(() => document.title === 'ready', null, { timeout: 180000 });
    await p.evaluate(() => {
      const A = window.E.API, THREE = A.THREE; const comp = A.composer, ren = A.renderer; const orig = comp.render.bind(comp);
      let floor = null, wall = null; A.scene.traverse(o => { if (o.isMesh && o.geometry?.type === 'CircleGeometry') floor = o; if (o.isMesh && o.geometry?.type === 'CylinderGeometry' && o.material?.side === THREE.BackSide) wall = o });
      window.__bake = { bg: 0, cam: null };
      comp.render = function () {
        const B = window.__bake; if (!B.cam) return orig();
        const hide = [A.hero.root, floor, wall, ...A.enemies].filter(Boolean); const vis = hide.map(o => o.visible); hide.forEach(o => o.visible = false);
        const bg = A.scene.background, fog = A.scene.fog; A.scene.background = new THREE.Color(B.bg, B.bg, B.bg); A.scene.fog = null;
        A.cam.position.copy(B.cam[0]); A.cam.fov = 38; A.cam.updateProjectionMatrix(); A.cam.lookAt(B.cam[1]); A.cam.updateMatrixWorld(true);
        A.CC.enabled = false; orig(); A.CC.enabled = true;
        A.scene.background = bg; A.scene.fog = fog; hide.forEach((o, i) => o.visible = vis[i]);
      };
      const c = document.createElement('canvas'); c.width = 960; c.height = 600; window.__vx = c.getContext('2d');
      window.__px = v => { const q = new THREE.Vector3(...v).project(A.cam); return [(q.x + 1) / 2 * 960, (1 - q.y) / 2 * 600] };
    });
    for (const j of list) {
      const d = path.join(out, j.name); fs.mkdirSync(d, { recursive: true }); const FPS = j.fps || 30;
      const info = await p.evaluate(([j]) => { const M = window.CLS.MOVES[j.move]; window.E.setLook(j.look); if (j.way) window.E.setWay(j.way); const cam = j.cam ? j.cam.map(v => new window.E.API.THREE.Vector3(...v)) : [M.cam[0].clone(), M.cam[1].clone()]; window.__bake.cam = cam; return { cam: cam.map(v => v.toArray()) } }, [j]);
      const n = Math.round((j.t1 - j.t0) * FPS); const t0 = Date.now();
      for (let i = 0; i < n; i += 6) {
        const urls = await p.evaluate(([j, i, n, FPS]) => { const r = []; for (let k = i; k < Math.min(n, i + 6); k++) { const t = j.t0 + k / FPS; for (const bg of [0, 1]) { window.__bake.bg = bg; window.__card(j.move, j.style, t); window.__vx.clearRect(0, 0, 960, 600); window.__vx.drawImage(window.E.API.renderer.domElement, 0, 0, 960, 600); r.push(window.__vx.canvas.toDataURL('image/png')) } } return r }, [j, i, n, FPS]);
        urls.forEach((u, k) => fs.writeFileSync(path.join(d, `${k % 2 ? 'w' : 'b'}_${String(i + (k >> 1)).padStart(4, '0')}.png`), Buffer.from(u.split(',')[1], 'base64')));
      }
      const geo = await p.evaluate(([j]) => ({ anchor: window.__px(j.anchor), feet: window.__px(j.feet), head: window.__px([j.feet[0], j.feet[1] + (j.knightH || window.E.API.hero.H), j.feet[2]]) }), [j]);
      fs.writeFileSync(path.join(d, 'meta.json'), JSON.stringify({ ...j, fps: FPS, frames: n, cam: info.cam, anchorPx: geo.anchor, knightPx: geo.feet[1] - geo.head[1], size: [960, 600] }, null, 1));
      console.log('baked', j.name, n, 'frames', ((Date.now() - t0) / 1000).toFixed(1) + 's');
    }
    await p.close();
  }
  await b.close();
})();
