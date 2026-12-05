// node render.cjs <preview dir> <three node_modules dir> <out dir> <MG1,MG2|all>
// Renders the picked Mage moves straight from the sample's own code (art/vfx/class-preview-3d on the class
// previews branch: engine.js + mage.js + motion.js, look 2 = anime neon toon, style A, frost set) into
// transparent frames, 30 fps, from a fixed game-style chase camera behind the caster.
// Nothing in the drawing code changes. The page is only instrumented:
//  - the hero, weapon, armour, enemies, afterimages, floor and wall go to a camera layer that is not drawn
//    (they still run, so every effect that follows the staff or the enemies is where the sample puts it);
//  - the move's orbiting camera is replaced by the fixed chase camera; the sample's camera punch / kick /
//    shake and its invert frames are switched off and recorded instead (the game does those on the real
//    camera and with a ColorCorrection pulse);
//  - fog and vignette off (screen effects, not part of the layer).
// Each frame is drawn twice, over black and over white, and the pair gives true alpha (difference matte,
// normalised by an empty reference pair so tone mapping and bloom of the backdrop cancel out).
// A move with a target is split by camera depth into a caster layer and a target layer, so each can be
// placed where the game puts it (the caster; the server's area point / target).
// Output: <out>/<move>/<layer>/f0000.png ... and <out>/<move>/meta.json (anchors in pixels, studs per pixel
// at the anchor's depth, hits, invert frames, per-frame post values).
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
  await p.goto('http://t.local/dev.html?c=mage&armour=1');
  await p.waitForFunction(() => document.title === 'ready', null, { timeout: 180000 });
  await p.evaluate((cam) => {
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
    window.__setup = (id, job) => {
      const M = CLS.MOVES[id]; const V = (a) => new T.Vector3(a[0], a[1], a[2]);
      const fwd = V(job.fwd).normalize(), up = new T.Vector3(0, 1, 0), ca = V(job.caster);
      // the camera looks level along the cast (so its near/far planes split the layers by distance ahead);
      // each layer is framed with a lens shift (setViewOffset) instead of tilting the camera
      const eye = ca.clone().addScaledVector(fwd, -cam.back).addScaledVector(up, cam.eyeUp);
      const look = eye.clone().add(fwd);
      const z = CLS.camZoom || 0; // renderCard pulls the camera this far toward the target
      const pos = eye.clone().sub(look.clone().multiplyScalar(z)).multiplyScalar(1 / (1 - z));
      if (!M.__camAt0) M.__camAt0 = M.camAt || (() => M.cam);
      M.camAt = () => [pos.clone(), look.clone()];
      window.__eye = eye; window.__look = look; window.__fwd = fwd;
      window.__fovOverride = cam.fov;
    };
    window.__view = null; // [fullW, fullH, x, y] or null = the whole frustum in the 960x600 frame
    window.__frame = (id, t, near, far, bg) => {
      A.scene.background = new T.Color(bg);
      A.cam.near = near; A.cam.far = far;
      if (window.__view) { const v = window.__view; A.cam.setViewOffset(v[0], v[1], v[2], v[3], cv.width, cv.height) } else A.cam.clearViewOffset();
      // renderCard sets fov 38 each frame; draw with the game's fov instead
      const pm = A.cam.updateProjectionMatrix.bind(A.cam);
      A.cam.updateProjectionMatrix = () => { A.cam.fov = window.__fovOverride; pm() };
      E.renderCard(id, 'A', t, ctx);
      A.cam.updateProjectionMatrix = pm;
      return cv.toDataURL('image/png');
    };
    // a world point -> pixel in the current window, and its depth along the (level) view axis
    window.__project = (a) => { const v = new T.Vector3(a[0], a[1], a[2]); const d = v.clone().sub(A.cam.position).dot(A.cam.getWorldDirection(new T.Vector3()));
      const c = A.cam.clone(); c.clearViewOffset(); c.updateProjectionMatrix(); v.project(c); const V = window.__view || [cv.width, cv.height, 0, 0];
      return [(v.x + 1) / 2 * V[0] - V[2], (1 - v.y) / 2 * V[1] - V[3], d] };
    // the bounding box of everything drawn over black (luminance), in the current window's pixels
    window.__bbox = () => { const d = ctx.getImageData(0, 0, cv.width, cv.height).data; let x0 = 1e9, y0 = 1e9, x1 = -1, y1 = -1;
      for (let y = 0; y < cv.height; y++) for (let x = 0; x < cv.width; x++) { const i = (y * cv.width + x) * 4; if (d[i] + d[i + 1] + d[i + 2] > 15) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y } }
      return x1 < 0 ? null : [x0, y0, x1, y1] };
    window.__depth = (a) => { const v = new T.Vector3(a[0], a[1], a[2]); return v.sub(window.__eye).dot(window.__look.clone().sub(window.__eye).normalize()) };
  }, JOBS.camera);

  const L = await p.evaluate(() => Object.fromEntries(Object.entries(window.CLS.MOVES).map(([k, v]) => [k, [v.L, window.CLS.HITS[k]]])));
  const ids = WHICH === 'all' ? Object.keys(JOBS.moves) : WHICH.split(',');
  for (const id of ids) {
    const job = JOBS.moves[id]; const t0 = Date.now();
    await p.evaluate(([id, job]) => window.__setup(id, job), [id, job]);
    const len = L[id][0] + TAIL, n = Math.ceil(len * FPS);
    const splitD = job.split == null ? null : await p.evaluate((a) => window.__depth(a), [job.caster[0] + job.fwd[0] * job.split, 1, job.caster[2] + job.fwd[2] * job.split]);
    const layers = splitD == null ? [['caster', 0.1, 200]] : [['caster', 0.1, splitD], ['target', splitD, 200]];
    // coarse pass: the whole frustum, every 2nd frame, to find each layer's box; then frame it with a lens
    // shift at up to MAXZOOM x the coarse density (one 960x600 window per layer, no tiles, no bloom seams)
    const views = {};
    for (const [name, near, far] of layers) {
      let bb = null;
      await p.evaluate(() => { window.__view = null });
      for (let i = 0; i < n; i += 2) {
        const b2 = await p.evaluate(([id, t, near, far]) => { window.__frame(id, t, near, far, '#000000'); return window.__bbox() }, [id, Math.min(i / FPS, L[id][0]), near, far]);
        if (b2) bb = bb ? [Math.min(bb[0], b2[0]), Math.min(bb[1], b2[1]), Math.max(bb[2], b2[2]), Math.max(bb[3], b2[3])] : b2;
      }
      if (!bb) bb = [0, 0, 959, 599];
      const pad = 24, bw = bb[2] - bb[0] + 2 * pad, bh = bb[3] - bb[1] + 2 * pad;
      const s = Math.max(1, Math.min(MAXZOOM, 960 / bw, 600 / bh));
      const cx = (bb[0] + bb[2]) / 2 * s, cy = (bb[1] + bb[3]) / 2 * s;
      views[name] = [960 * s, 600 * s, Math.round(cx - 480), Math.round(cy - 300)];
      views[name + '_coarse'] = bb;
    }
    // reference pair: the same camera with nothing drawn
    const ref = {};
    for (const [name, near, far] of layers) {
      await p.evaluate((v) => { window.__view = v }, views[name]);
      ref[name] = await p.evaluate(([id, near, far]) => { const M = window.CLS.MOVES[id]; const fx = M.fx, aura = window.CLS.aura, wu = window.CLS.windup; M.fx = () => {}; window.CLS.aura = () => {}; window.CLS.windup = () => {};
        const k = window.__frame(id, 0, near, far, '#000000'), w = window.__frame(id, 0, near, far, '#ffffff'); M.fx = fx; window.CLS.aura = aura; window.CLS.windup = wu; return [k, w] }, [id, near, far]);
      const d = path.join(OUT, id, name); fs.mkdirSync(d, { recursive: true });
      fs.writeFileSync(path.join(d, 'ref_k.png'), PNG(ref[name][0])); fs.writeFileSync(path.join(d, 'ref_w.png'), PNG(ref[name][1]));
    }
    const frames = [];
    for (let i = 0; i < n; i++) {
      const t = Math.min(i / FPS, L[id][0]);
      const tt = i / FPS; // the clock keeps running through the tail (the sample holds the last pose)
      const rec = { t: tt };
      for (const [name, near, far] of layers) {
        await p.evaluate((v) => { window.__view = v }, views[name]);
        const [k, w, inv, post, shake] = await p.evaluate(([id, t, near, far]) => { const k = window.__frame(id, t, near, far, '#000000'); const inv = window.__inv, post = window.__post, sh = window.__shake; const w = window.__frame(id, t, near, far, '#ffffff'); return [k, w, inv, post, sh] }, [id, t, near, far]);
        const d = path.join(OUT, id, name);
        fs.writeFileSync(path.join(d, `k${String(i).padStart(4, '0')}.png`), PNG(k));
        fs.writeFileSync(path.join(d, `w${String(i).padStart(4, '0')}.png`), PNG(w));
        rec.inv = inv; rec.post = post; rec.shake = shake;
      }
      frames.push(rec);
    }
    const anchors = {};
    await p.evaluate((v) => { window.__view = v }, views.caster);
    anchors.caster = await p.evaluate((a) => window.__project(a), job.caster);
    if (job.target) { await p.evaluate((v) => { window.__view = v }, views.target); anchors.target = await p.evaluate((a) => window.__project(a), job.target) }
    const meta = { id, L: L[id][0], hits: L[id][1], fps: FPS, frames: n, size: [960, 600], fov: JOBS.camera.fov, views, split: splitD, layers: layers.map((x) => x[0]), anchors, job, post: frames };
    fs.writeFileSync(path.join(OUT, id, 'meta.json'), JSON.stringify(meta));
    console.log('done', id, n, 'frames', layers.length, 'layers', ((Date.now() - t0) / 1000).toFixed(0) + 's');
  }
  await b.close();
})();
