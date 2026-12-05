// node render.cjs <preview dir> <three node_modules dir> <out dir> <MG1,MG2|all>
// Renders the picked Mage moves straight from the sample's own code (art/vfx/class-preview-3d on the class
// previews branch: engine.js + mage.js + motion.js, look 2 = anime neon toon, style A, frost set) into
// transparent frames, 30 fps. Nothing in the drawing code changes. The page is only instrumented:
//  - the hero, weapon, armour, enemies, afterimages, floor and wall go to a camera layer that is not drawn
//    (they still run, so every effect that follows the staff or the enemies is where the sample puts it);
//  - the move's camera is replaced by three fixed, near-orthographic views (a telephoto camera 300 units
//    away), so a picture maps to world studs linearly and the game can lay it on world-locked panels:
//      side: level, from the caster's right (the panel that holds the cast direction: bolts, streaks);
//      back: level, from behind the caster (the crossing panel: what goes into the distance);
//      top:  straight down, only what lies within 0.35 units of the floor (rings, glyphs, decals);
//    the game blends side / back by the view angle and lays top flat on the floor (Orel 12-04: ground
//    effects lie ON the floor). Side / back drop the rows below 0.35 units in pack.py (that is the top's).
//  - the sample's camera punch / kick / shake and its invert frames are switched off and recorded instead;
//  - fog and vignette off (screen effects, not part of the layer).
// Each frame is drawn twice, over black and over white, and the pair gives true alpha (difference matte,
// normalised by an empty reference pair so tone mapping and bloom of the backdrop cancel out).
// Output: <out>/<move>/<view>/k0000.png, w0000.png ... and <out>/<move>/meta.json (per view: the window,
// anchors in pixels, pixels per unit, the split point in pixels; hits, invert frames, per-frame post).
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const PNG = (u) => Buffer.from(u.split(',')[1], 'base64');
const [DIR, NM, OUT, WHICH] = process.argv.slice(2);
const JOBS = JSON.parse(fs.readFileSync(path.join(__dirname, 'jobs.json'), 'utf8'));
const FPS = 30, TAIL = 0.6, MAXZOOM = 3; // the final clips run L + 0.6 s

async function serve(p) {
  await p.route('http://t.local/**', (r) => {
    const u = new URL(r.request().url()); const rel = decodeURIComponent(u.pathname);
    const f = rel.startsWith('/three/') ? path.join(NM, rel.replace('/three/', 'three/')) : path.join(DIR, rel);
    if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) return r.fulfill({ status: 404, body: 'nf' });
    let body = fs.readFileSync(f);
    if (rel === '/mage.js' && process.env.MG10_PHRASE) {
      // MG10 funny runes (docs/concept/mg10-funny-runes.md): one clean phrase per render, the first volley only
      let s = body.toString();
      const rep = (a, b) => { if (!s.includes(a)) throw new Error('mage.js patch point missing: ' + a); s = s.replace(a, b) };
      rep('ph = FUN[st]', 'ph = [window.__PHRASE, window.__PHRASE]');
      rep('[[.3, 1.4, ph[0], 0], [1.65, 3.0, ph[1], 1]].forEach', '[[.3, 1.4, ph[0], 0]].forEach');
      body = Buffer.from(s);
    }
    if (rel === '/engine.js') {
      let s = body.toString();
      const rep = (a, b) => { if (!s.includes(a)) throw new Error('engine.js patch point missing: ' + a); s = s.replace(a, b) };
      rep('if (zoom > 0) {', 'if (zoom > 0 && !window.__NOCAM) {');
      rep('if (kick > 0) {', 'if (kick > 0 && !window.__NOCAM) {');
      rep('if (post.shake > 0) {', 'window.__shake = post.shake; if (post.shake > 0 && !window.__NOCAM) {');
      rep('lookPost(t, CLS.HITS[id], st);', 'lookPost(t, CLS.HITS[id], st); window.__inv = post.inv; window.__post = { con: post.con, bri: post.bri, sat: post.sat, tintAmt: post.tintAmt, bloom: post.bloom, light: post.light, ca: post.ca }; if (window.__NOCAM) post.inv = 0;');
      body = Buffer.from(s);
    }
    const ext = path.extname(f);
    r.fulfill({ status: 200, body, headers: { 'content-type': { '.html': 'text/html', '.js': 'text/javascript', '.png': 'image/png', '.jpg': 'image/jpeg', '.json': 'application/json' }[ext] || 'application/octet-stream' } });
  });
}

(async () => {
  const b = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 960, height: 600 } });
  p.on('pageerror', (e) => console.log('E:', e.message));
  await serve(p);
  if (process.env.MG10_PHRASE) await p.addInitScript((ph) => { window.__PHRASE = ph }, process.env.MG10_PHRASE);
  await p.goto('http://t.local/dev.html?c=mage&armour=1');
  await p.waitForFunction(() => document.title === 'ready', null, { timeout: 180000 });
  await p.evaluate(() => {
    const E = window.E, A = E.API, T = A.THREE, CLS = window.CLS;
    E.setLook(2); // anime = neon toon (Orel 12-04, picks section 13)
    window.__NOCAM = true;
    A.scene.fog.near = 1e4; A.scene.fog.far = 2e4; A.CC.uniforms.vig.value = 0;
    const HIDE = 31;
    const hide = (o) => o.traverse((n) => n.layers.set(HIDE));
    hide(A.hero.root); for (const w of A.hero.weapons) hide(w.grp); for (const e of A.enemies) hide(e);
    for (const c of A.scene.children) {
      const g = c.geometry && c.geometry.type;
      if (g === 'CircleGeometry' || g === 'CylinderGeometry') hide(c); // the arena floor and wall
      let skinned = false; c.traverse((n) => { if (n.isSkinnedMesh) skinned = true });
      if (skinned) hide(c); // afterimage ghosts (the game makes its own from the real character)
    }
    A.cam.layers.set(0);
    const cv = document.getElementById('cv'); const ctx = cv.getContext('2d');
    const R = 300, H0 = 30; // camera distance; the unshifted window is H0 units tall
    window.__fovOverride = 2 * Math.atan(H0 / 2 / R) * 180 / Math.PI;
    // view: { dir: camera look direction, up: camera up, focus: world point the window centres on }
    window.__setup = (id, view) => {
      const M = CLS.MOVES[id]; const V = (a) => new T.Vector3(a[0], a[1], a[2]);
      const dir = V(view.dir).normalize(), focus = V(view.focus);
      const eye = focus.clone().addScaledVector(dir, -R), look = focus.clone();
      const z = CLS.camZoom || 0; // renderCard pulls the camera this far toward the target
      const pos = eye.clone().sub(look.clone().multiplyScalar(z)).multiplyScalar(1 / (1 - z));
      if (!M.__camAt0) M.__camAt0 = M.camAt || (() => M.cam);
      M.camAt = () => [pos.clone(), look.clone()];
      A.cam.up.copy(V(view.up));
      window.__eye = eye; window.__dir = dir;
    };
    window.__view = null; // [fullW, fullH, x, y] or null = the whole frustum in the 960x600 frame
    window.__frame = (id, t, near, far, bg) => {
      A.scene.background = new T.Color(bg);
      A.cam.near = near; A.cam.far = far;
      if (window.__view) { const v = window.__view; A.cam.setViewOffset(v[0], v[1], v[2], v[3], cv.width, cv.height) } else A.cam.clearViewOffset();
      const pm = A.cam.updateProjectionMatrix.bind(A.cam);
      A.cam.updateProjectionMatrix = () => { A.cam.fov = window.__fovOverride; pm() };
      E.renderCard(id, window.__STYLE || 'A', t, ctx);
      A.cam.updateProjectionMatrix = pm;
      return cv.toDataURL('image/png');
    };
    // a world point -> pixel in the current window
    window.__project = (a) => { const v = new T.Vector3(a[0], a[1], a[2]);
      const c = A.cam.clone(); c.clearViewOffset(); c.updateProjectionMatrix(); c.updateMatrixWorld(true); v.project(c); const W = window.__view || [cv.width, cv.height, 0, 0];
      return [(v.x + 1) / 2 * W[0] - W[2], (1 - v.y) / 2 * W[1] - W[3]] };
    window.__bbox = () => { const d = ctx.getImageData(0, 0, cv.width, cv.height).data; let x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1;
      for (let y = 0; y < cv.height; y++) for (let x = 0; x < cv.width; x++) { const i = (y * cv.width + x) * 4; if (d[i] + d[i + 1] + d[i + 2] > 15) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y } }
      return x1 < 0 ? null : [x0, y0, x1, y1] };
    window.__depth = (a) => { const v = new T.Vector3(a[0], a[1], a[2]); return v.sub(window.__eye).dot(window.__dir) };
  });

  // MG_STYLE: the sample style to draw (default A; MG10 is C, picks-final)
  await p.evaluate((st) => { window.__STYLE = st }, process.env.MG_STYLE || 'A');
  const L = await p.evaluate(() => Object.fromEntries(Object.entries(window.CLS.MOVES).map(([k, v]) => [k, [v.L, window.CLS.HITS[k]]])));
  const ids = WHICH === 'all' ? Object.keys(JOBS.moves).filter((k) => k !== 'MG10') : WHICH.split(',');
  const R = 300, FLOOR = 0.35;
  for (const id of ids) {
    const job = JOBS.moves[id]; const t0 = Date.now();
    const f = job.fwd, ca = job.caster, up = [0, 1, 0];
    const right = [f[1] * up[2] - f[2] * up[1], f[2] * up[0] - f[0] * up[2], f[0] * up[1] - f[1] * up[0]]; // fwd x up
    const at = (d, h = 0) => [ca[0] + f[0] * d, h, ca[2] + f[2] * d];
    const mid = job.target ? (job.split || 3) : 2;
    const focus = at(mid, 3);
    const VIEWS = {
      side: { dir: right.map((x) => -x), up, focus, near: R - 30, far: R + 30 },
      back: { dir: f, up, focus, near: R - 30, far: R + 30 },
      top: { dir: [0, -1, 0], up: f, focus: at(mid, 0), near: R - FLOOR, far: R + 5 },
    };
    const len = (job.until || L[id][0]) + TAIL, n = Math.ceil(len * FPS);
    const meta = { id, L: L[id][0], hits: L[id][1], fps: FPS, frames: n, size: [960, 600], job, views: {}, post: [] };
    for (const [vname, view] of Object.entries(VIEWS)) {
      if (job.views && !job.views.includes(vname)) continue;
      await p.evaluate(([id, view]) => window.__setup(id, view), [id, view]);
      // back: the caster / target split by depth ahead (camera planes); side / top are split in pack.py
      let layers = [[vname, view.near, view.far]];
      if (vname === 'back' && job.split != null) {
        const d = await p.evaluate((a) => window.__depth(a), at(job.split, 1));
        layers = [['back_caster', view.near, d], ['back_target', d, view.far]];
      }
      for (const [name, near, far] of layers) {
        let bb = null;
        await p.evaluate(() => { window.__view = null });
        for (let i = 0; i < n; i += 2) {
          const b2 = await p.evaluate(([id, t, near, far]) => { window.__frame(id, t, near, far, '#000000'); return window.__bbox() }, [id, Math.min(i / FPS, L[id][0]), near, far]);
          if (b2) bb = bb ? [Math.min(bb[0], b2[0]), Math.min(bb[1], b2[1]), Math.max(bb[2], b2[2]), Math.max(bb[3], b2[3])] : b2;
        }
        if (!bb) { console.log('empty', id, name); continue }
        const pad = 24, bw = bb[2] - bb[0] + 2 * pad, bh = bb[3] - bb[1] + 2 * pad;
        const s = Math.max(1, Math.min(MAXZOOM, 960 / bw, 600 / bh));
        const cx = (bb[0] + bb[2]) / 2 * s, cy = (bb[1] + bb[3]) / 2 * s;
        const win = [960 * s, 600 * s, Math.round(cx - 480), Math.round(cy - 300)];
        await p.evaluate((v) => { window.__view = v }, win);
        const d = path.join(OUT, id, name); fs.mkdirSync(d, { recursive: true });
        const ref = await p.evaluate(([id, near, far]) => { const M = window.CLS.MOVES[id]; const fx = M.fx, aura = window.CLS.aura, wu = window.CLS.windup; M.fx = () => {}; window.CLS.aura = () => {}; window.CLS.windup = () => {};
          const k = window.__frame(id, 0, near, far, '#000000'), w = window.__frame(id, 0, near, far, '#ffffff'); M.fx = fx; window.CLS.aura = aura; window.CLS.windup = wu; return [k, w] }, [id, near, far]);
        fs.writeFileSync(path.join(d, 'ref_k.png'), PNG(ref[0])); fs.writeFileSync(path.join(d, 'ref_w.png'), PNG(ref[1]));
        for (let i = 0; i < n; i++) {
          const t = Math.min(i / FPS, L[id][0]);
          const [k, w, inv, post, shake] = await p.evaluate(([id, t, near, far]) => { const k = window.__frame(id, t, near, far, '#000000'); const inv = window.__inv, post = window.__post, sh = window.__shake; const w = window.__frame(id, t, near, far, '#ffffff'); return [k, w, inv, post, sh] }, [id, t, near, far]);
          fs.writeFileSync(path.join(d, `k${String(i).padStart(4, '0')}.png`), PNG(k));
          fs.writeFileSync(path.join(d, `w${String(i).padStart(4, '0')}.png`), PNG(w));
          if (vname === 'side') meta.post[i] = { t: i / FPS, inv, post, shake };
        }
        // anchors: the caster / target floor points; ppu = pixels per sample unit; axis = the screen
        // direction of the cast (side: +x or -x; top: up); split = the split point in pixels
        const pr = (a) => p.evaluate((a) => window.__project(a), a);
        const c0 = await pr(ca), c1 = await pr(vname === 'top' ? at(1, 0) : [ca[0], 1, ca[2]]);
        const info = { window: win, anchors: { caster: c0 }, ppu: Math.hypot(c1[0] - c0[0], c1[1] - c0[1]) };
        if (job.target) info.anchors.target = await pr(job.target);
        if (job.split != null) info.split = await pr(at(job.split, 0));
        meta.views[name] = info;
      }
    }
    fs.writeFileSync(path.join(OUT, id, 'meta.json'), JSON.stringify(meta));
    console.log('done', id, n, 'frames', Object.keys(meta.views).join(','), ((Date.now() - t0) / 1000).toFixed(0) + 's');
  }
  await b.close();
})();
