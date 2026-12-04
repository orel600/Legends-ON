import { applyMotion } from './motion.js';
// MAGE v2 "Hebrew runes" (Orel + Nir 12-04): every spell is built from ancient Hebrew letters and layered magic circles.
// Letters and circles are real 3D strokes (instanced boxes: black core + coloured glow rim, or carved stone), drawn by code
// (no font, no traced art). Circles are layered rings at different depths that rotate in opposite directions, rise, tilt and shatter.
// Kit: MageKitConfig (Staff Shock, Wall, Cold Burst, Collapse, Blink) + ClassSkillConfig (Arcane Missiles, Gravity Well, Meteor).
// Class colour: cold white + black (default set "frost"; purple stays the Tank's, sapphire the Archer's).
// Styles:  A Stone tablets: Paleo-Hebrew letters carved in black stone, glowing engravings, stone circles that rise from the ground.
//          B Rune abyss (Nir's pick, rebuilt): square-script letters, black core + white rim, black-hole cores, ink, colour drain.
//          C Scroll fire: Dead Sea scroll letters that write themselves in white fire, then burn away to embers.
let E;
const ways = {
  frost: { he: 'אור קר: שחור-לבן', main: '#a6e2ff', hot: '#f2fbff', core: '#ffffff', acc: '#6fd8ff', rim: ['#ffffff', '#9fdcff'], cells: ['#16181e', '#5a6070', '#d8e2f0', '#ffffff', '#262c38'], glow: '#bfeaff', gain: .5, note: 'אור קר: קליפה שחורה, אותיות לבנות קרות. ברירת המחדל של המכשף.' },
  amethyst: { he: 'אמטיסט: שחור-סגול', main: '#9a2bff', hot: '#e070ff', core: '#ffffff', acc: '#ff3ad0', rim: ['#9a2bff', '#ff3ad0'], cells: ['#1c1724', '#4c4658', '#8a2bff', '#f0a0ff', '#2a1040'], glow: '#c060ff', note: 'אמטיסט: קליפה שחורה ואותיות סגולות.' },
  astral: { he: 'אסטרלי: שחור-כחול', main: '#1f4bff', hot: '#6b9bff', core: '#ffffff', acc: '#4de8ff', rim: ['#1f4bff', '#4de8ff'], cells: ['#15171f', '#4a4f5e', '#2a50e0', '#8fe8ff', '#0d1a4a'], glow: '#4de8ff', note: 'אסטרלי: קליפה שחורה ואותיות כחולות.' },
  eclipse: { he: 'ליקוי: שחור-אדום', main: '#ff1a2e', hot: '#ff5a8a', core: '#ffffff', acc: '#8a2bff', rim: ['#ff1a2e', '#8a2bff'], cells: ['#140e12', '#3e3a44', '#b0001a', '#ff3a5a', '#2a0610'], glow: '#ff2a4a', note: 'ליקוי: קליפה שחורה ואותיות אדומות.' },
};
function pals(way) {
  const w = ways[way], C = E.C;
  const g = w.gain || 1; const base = { main: C(w.main).multiplyScalar(g), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04060a'), smoke: C('#06080e'), tint: C(w.main) };
  return { A: { ...base }, B: { ...base, core: C(w.hot) }, C: { ...base, main: C(w.glow).multiplyScalar(g), hot: C(w.core), acc: C(w.main) }, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) };
}
const PALf = st => E.PAL[st];
// ---------------- letters: strokes in a unit box (x right, y up), drawn by hand for this project ----------------
// SQ: square (Aramaic / Dead Sea scroll) script. PH: Paleo-Hebrew (the old stone-carved alphabet).
const SQ = {
  'א': [[[-.38, .45], [.38, -.45]], [[.36, .45], [.3, .15], [.1, 0]], [[-.1, -.05], [-.3, -.35], [-.4, -.45]]],
  'ו': [[[-.12, .42], [.06, .45], [.06, -.45]]],
  'ר': [[[-.42, .42], [.3, .42], [.38, .32], [.38, -.45]]],
  'ש': [[[-.42, .45], [-.36, -.42], [.36, -.42], [.42, .45]], [[0, .4], [-.06, -.42]]],
  'ב': [[[-.42, .42], [.32, .42], [.38, .34], [.38, -.42]], [[-.46, -.42], [.46, -.42]]],
  'ק': [[[-.42, .42], [.38, .42], [.38, .05]], [[-.3, .2], [-.3, -.6]]],
  'כ': [[[-.42, .42], [.3, .42], [.38, .32], [.38, -.32], [.3, -.42], [-.42, -.42]]],
  'ח': [[[-.38, -.45], [-.38, .42], [.38, .42], [.38, -.45]]],
  'ת': [[[-.42, .42], [.38, .42], [.38, -.45]], [[-.28, .42], [-.28, -.35], [-.42, -.45]]],
  'ה': [[[-.42, .42], [.38, .42], [.38, -.45]], [[-.32, .12], [-.32, -.45]]],
  'ל': [[[-.32, .78], [-.32, .42], [.36, .42], [.36, .05], [-.1, -.45]]],
  'י': [[[-.12, .42], [.1, .42], [.1, .05]]],
  'ם': [[[-.4, .42], [.38, .42], [.38, -.42], [-.4, -.42], [-.4, .42]]],
};
const PH = {
  'א': [[[.35, .42], [-.35, .08], [.35, -.25]], [[-.1, .48], [.12, -.5]]],
  'ו': [[[-.32, .45], [0, .12], [.32, .45]], [[0, .12], [0, -.5]]],
  'ר': [[[.22, -.5], [.22, .45], [-.28, .22], [.22, 0]]],
  'ש': [[[-.45, .32], [-.22, -.32], [0, .22], [.22, -.32], [.45, .32]]],
  'ב': [[[.28, -.48], [.28, .45], [-.22, .18], [.28, -.05]], [[.28, -.48], [-.32, -.48]]],
  'ק': [[[0, .48], [0, -.52]], [[0, .42], [-.2, .32], [-.22, .12], [0, 0], [.22, .12], [.2, .32], [0, .42]]],
  'כ': [[[-.36, .42], [0, 0], [.36, .42]], [[0, .45], [0, 0], [.16, -.5]]],
  'ח': [[[-.3, .45], [-.3, -.45]], [[.3, .45], [.3, -.45]], [[-.3, .22], [.3, .22]], [[-.3, -.02], [.3, -.02]], [[-.3, -.26], [.3, -.26]]],
  'ת': [[[-.35, .4], [.35, -.4]], [[.35, .4], [-.35, -.4]]],
  'ה': [[[.3, .45], [-.3, .45]], [[-.3, .45], [-.3, -.5]], [[-.3, .15], [.15, .15]], [[-.3, -.15], [.15, -.15]]],
  'ל': [[[.1, .5], [-.15, -.4], [.3, -.4]]],
  'י': [[[.2, .45], [-.2, .2], [.2, 0], [-.2, -.25]], [[.2, .45], [.25, -.1]]],
  'ם': [[[-.3, .45], [-.1, .1], [.1, .45], [.3, .1]], [[.3, .1], [.3, -.5]]],
};
const SEGS = {};
function segsOf(script, ch) {
  const key = script + ch; if (SEGS[key]) return SEGS[key]; const src = (script === 'ph' ? PH : SQ)[ch] || SQ['א'];
  const list = []; let tot = 0; for (const pl of src) for (let i = 0; i < pl.length - 1; i++) { const a = pl[i], b = pl[i + 1], L = Math.hypot(b[0] - a[0], b[1] - a[1]); list.push({ a, b, L0: tot, L }); tot += L }
  return (SEGS[key] = { list, tot });
}
// ---------------- magic circles: geometric layers as polylines in the unit disc ----------------
const TAU = Math.PI * 2;
const ringPl = (r, n = 48) => [Array.from({ length: n + 1 }, (_, i) => [Math.cos(i / n * TAU) * r, Math.sin(i / n * TAU) * r])];
const starPl = (n, step, r, a0 = Math.PI / 2) => { const out = []; const g = gcd(n, step); for (let s = 0; s < g; s++) { const p = []; for (let i = 0; i <= n / g; i++) { const an = a0 + (s + i * step) / n * TAU; p.push([Math.cos(an) * r, Math.sin(an) * r]) } out.push(p) } return out };
function gcd(a, b) { return b ? gcd(b, a % b) : a }
const ticks = (n, r0, r1) => Array.from({ length: n }, (_, i) => { const an = i / n * TAU; return [[Math.cos(an) * r0, Math.sin(an) * r0], [Math.cos(an) * r1, Math.sin(an) * r1]] });
const dots = (n, r, s, a0 = 0) => Array.from({ length: n }, (_, i) => ringPl(s, 8)[0].map(([x, y]) => [x + Math.cos(a0 + i / n * TAU) * r, y + Math.sin(a0 + i / n * TAU) * r]));
// each design: three layers [outer, star, inner], drawn at different depths and spun in opposite directions
const DESIGNS = {
  seal: [[...ringPl(1), ...ringPl(.9), ...ticks(24, .9, 1)], [...starPl(6, 2, .9)], [...ringPl(.45), ...dots(6, .66, .07, Math.PI / 6), ...starPl(4, 1, .45, Math.PI / 4)]],
  penta: [[...ringPl(1), ...ringPl(.93), ...dots(5, .965, .05, Math.PI / 2)], [...starPl(5, 2, .93)], [...ringPl(.36), ...ringPl(.3), ...ticks(10, .3, .36)]],
  square: [[...ringPl(1), ...ticks(16, .94, 1)], [...starPl(4, 1, .94, Math.PI / 4), ...starPl(4, 1, .94, 0)], [...ringPl(.66), ...starPl(3, 1, .66), ...starPl(3, 1, .66, -Math.PI / 2)]],
};
const DSEG = {};
function designSegs(name) {
  if (DSEG[name]) return DSEG[name];
  return (DSEG[name] = DESIGNS[name].map(layer => { const list = []; let tot = 0; for (const pl of layer) for (let i = 0; i < pl.length - 1; i++) { const a = pl[i], b = pl[i + 1], L = Math.hypot(b[0] - a[0], b[1] - a[1]); list.push({ a, b, L0: tot, L }); tot += L } return { list, tot } }));
}
// ---------------- 3D: instanced stroke boxes (glow rim, black core, stone) ----------------
let X = null;
function make3D() {
  const T = E.THREE, box = new T.BoxGeometry(1, 1, 1);
  const inst = (mat, n, ro) => { const m = new T.InstancedMesh(box, mat, n); m.instanceMatrix.setUsage(T.DynamicDrawUsage); m.frustumCulled = false; m.count = 0; if (ro) m.renderOrder = ro; E.scene.add(m); return m };
  const GL = inst(new T.MeshBasicMaterial({ color: 0xffffff, transparent: true, blending: T.AdditiveBlending, depthWrite: false, toneMapped: false }), 6000, 4); GL.setColorAt(0, new T.Color());
  const DK = inst(new T.MeshBasicMaterial({ color: 0x020308 }), 3000);
  const ST = inst(new T.MeshStandardMaterial({ color: 0x1a1b22, roughness: .82, metalness: .2, flatShading: true }), 1400);
  X = { GL, DK, ST, nG: 0, nD: 0, nS: 0, m: new T.Matrix4(), c: new T.Color(), q: new T.Quaternion() };
}
function beginFrame() { if (E && E.__ghosting) return; circBegin(); letBegin(); if (!X) return; X.nG = X.nD = X.nS = 0; for (const k of ['GL', 'DK', 'ST']) { X[k].count = 0; X[k].instanceMatrix.needsUpdate = true } if (X.GL.instanceColor) X.GL.instanceColor.needsUpdate = true }
const _x = () => E.V(0, 0, 0);
function put(kind, center, ax, ay, az, sx, sy, sz, col, a) {
  const M = X[kind], nK = kind === 'GL' ? 'nG' : kind === 'DK' ? 'nD' : 'nS', cap = kind === 'GL' ? 6000 : kind === 'DK' ? 3000 : 1400;
  if (X[nK] >= cap || sx <= .001 || sy <= .001) return;
  X.m.makeBasis(ax, ay, az); X.m.scale(E.V(sx, sy, sz)); X.m.setPosition(center); M.setMatrixAt(X[nK], X.m);
  if (kind === 'GL') { X.c.copy(col).multiplyScalar(Math.max(0, a) * .62); M.setColorAt(X[nK], X.c) }
  M.count = ++X[nK];
}
// one stroke segment between world points A and B, in a plane with normal N. mode: rune | fire | stone | carve
function seg(A, B, N, w, d, mode, pl, a, sh) {
  const { V } = E; let c = A.clone().add(B).multiplyScalar(.5); const dir = B.clone().sub(A); const L = dir.length(); if (L < 1e-4) return; let ax = dir.multiplyScalar(1 / L), az = N.clone(), ay = az.clone().cross(ax).normalize();
  let s = 1;
  if (sh) { // shatter: the piece flies off, spins and shrinks
    const r = E.rng(sh.seed), age = sh.age; const out = c.clone().sub(sh.from); out.y += .3; out.normalize();
    const v = out.multiplyScalar(sh.speed * (.5 + r())).add(V(r() - .5, r() * .8, r() - .5).multiplyScalar(sh.speed * .6));
    const dd = (1 - Math.exp(-1.6 * age)) / 1.6; c.addScaledVector(v, dd); c.y += .5 * (sh.grav ?? -9) * age * age; if (c.y < .06) c.y = .06;
    X.q.setFromAxisAngle(V(r() - .5, r() - .5, r() - .5).normalize(), age * (4 + 6 * r())); ax.applyQuaternion(X.q); ay.applyQuaternion(X.q); az.applyQuaternion(X.q);
    s = 1 - E.sm(.45, 1, age / (sh.life || 1)); if (s <= 0) return;
  }
  const len = L + w;
  if (mode === 'rune') { put('DK', c, ax, ay, az, len * s, w * s, d * s); put('GL', c, ax, ay, az, (len + w * 1.3) * s, w * 2.3 * s, d * .5 * s, pl.main, a); put('GL', c, ax, ay, az, (len + w * 3) * s, w * 3.2 * s, d * .2 * s, pl.main, a * .1) }
  else if (mode === 'fire') { put('GL', c, ax, ay, az, (len + w) * s, w * 2.2 * s, d * .45 * s, pl.main, a * .45); put('GL', c, ax, ay, az, len * s, w * .8 * s, d * .9 * s, pl.hot, a * .7) }
  else if (mode === 'stone') { put('ST', c, ax, ay, az, len * s, w * 1.25 * s, d * s); put('GL', c, ax, ay, az, (len - w * .2) * s, w * .45 * s, d * 1.12 * s, pl.main, a) }
  else { put('GL', c, ax, ay, az, len * s, w * s, d * s, pl.main, a) } // carve: glowing groove through a plate
}
// planar basis for a normal: R x U = N
function basis(N) { const { V } = E; N = N.clone().normalize(); const up = Math.abs(N.y) > .95 ? V(0, 0, -1) : V(0, 1, 0); const R = up.clone().cross(N).normalize(); return [R, N.clone().cross(R).normalize(), N] }
const styleOf = st => st === 'A' ? { script: 'sq', mode: 'stone' } : st === 'B' ? { script: 'sq', mode: 'rune' } : { script: 'sq', mode: 'fire' };
// one letter. o: { pos, R, U, size, st, a, prog (0..1 write-in), sh {age, seed, speed}, w, d, mode, script, plate }
// Letters are modern square Hebrew (readable at a glance) set in Frank Ruhl Libre Black (OFL), a scribal,
// Torah-like face: thick horizontals, wedge serifs. Each letter is a stack of quads from a font atlas:
// a black extruded core (3 offset dark layers), a coloured glow rim and a hot centre line.
const ATL = { cols: 8, cell: 256, idx: {} }; let LTEX = null, LM = [], lmi = 0;
const ATL_CHARS = 'אבגדהוזחטיכךלמםנןסעפףצץקרשת✚0123456789\'!';
// MG10 fun phrases, a preview made for Nir; any in-game text must stay within Roblox community standards
const FUN = { A: ['מכת ברק', 'פיתה בפרצוף'], B: ['בצה רכה', "חמס צ'יפס סלט"], C: ['שקשוקה בפנים', 'אכלת אותה'] };
async function loadLetters(T) {
  const ff = new FontFace('MageHeb', 'url(fonts/FrankRuhlLibre-Black.ttf)'); await ff.load(); document.fonts.add(ff);
  const cv = document.createElement('canvas'); cv.width = cv.height = ATL.cols * ATL.cell; const g = cv.getContext('2d');
  g.fillStyle = '#000'; g.fillRect(0, 0, cv.width, cv.height); g.fillStyle = '#fff'; g.textAlign = 'center'; g.textBaseline = 'alphabetic';
  g.font = '170px MageHeb'; const m = g.measureText('ה'); const xh = m.actualBoundingBoxAscent; // baseline so the body of each letter sits centred
  [...ATL_CHARS].forEach((c, k) => { const x = (k % ATL.cols) * ATL.cell, y = Math.floor(k / ATL.cols) * ATL.cell; ATL.idx[c] = k;
    if (c === '✚') { g.font = '150px DejaVu Sans, sans-serif' } else g.font = '170px MageHeb';
    g.fillText(c, x + ATL.cell / 2, y + ATL.cell / 2 + xh / 2) });
  LTEX = new T.CanvasTexture(cv); LTEX.generateMipmaps = true; LTEX.minFilter = T.LinearMipmapLinearFilter; LTEX.anisotropy = 4; LTEX.needsUpdate = true;
}
function letMesh(kind) { // kind 0 dark (normal blend), 1 glow (additive)
  const T = E.THREE;
  const m = new T.Mesh(new T.PlaneGeometry(1, 1), new T.ShaderMaterial({ uniforms: { map: { value: null }, col: { value: new T.Color() }, a: { value: 1 }, rect: { value: new T.Vector4() }, cut: { value: new T.Vector4(0, 0, 1, 1) }, bias: { value: 0 }, prog: { value: 1 } },
    transparent: true, depthWrite: false, side: T.DoubleSide, blending: kind ? T.AdditiveBlending : T.NormalBlending, toneMapped: false,
    vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: 'uniform sampler2D map;uniform vec3 col;uniform float a,bias,prog;uniform vec4 rect,cut;varying vec2 vUv;void main(){if(vUv.x<cut.x||vUv.y<cut.y||vUv.x>cut.z||vUv.y>cut.w)discard;' +
      'float wv=smoothstep(1.-prog-.04,1.-prog+.04,vUv.x);float l=texture2D(map,rect.xy+vUv*rect.zw,bias).r*wv;' +
      (kind ? 'gl_FragColor=vec4(col*l*a,1.);}' : 'gl_FragColor=vec4(.008,.01,.016,clamp(l*2.2,0.,1.)*a);}') }));
  m.matrixAutoUpdate = false; m.frustumCulled = false; m.renderOrder = kind ? 4.2 : 3.7; m.userData.kind = kind; E.scene.add(m); return m;
}
function letBegin() { for (let i = 0; i < lmi; i++) LM[i].visible = false; lmi = 0 }
function letDraw(ch, c, R, U, N, sz, kind, col, a, bias, prog, cut) {
  let j = -1; for (let k = lmi; k < LM.length; k++) if (LM[k].userData.kind === kind) { j = k; break }
  if (j < 0) { LM.push(letMesh(kind)); j = LM.length - 1 } [LM[lmi], LM[j]] = [LM[j], LM[lmi]]; const m = LM[lmi++];
  const k = ATL.idx[ch] ?? ATL.idx['א'], n = ATL.cols, u = m.material.uniforms; m.visible = true;
  u.map.value = LTEX; u.col.value.copy(col); u.a.value = a; u.bias.value = bias; u.prog.value = prog;
  u.rect.value.set((k % n) / n, 1 - (Math.floor(k / n) + 1) / n, 1 / n, 1 / n); if (cut) u.cut.value.set(cut[0], cut[1], cut[2], cut[3]); else u.cut.value.set(0, 0, 1, 1);
  m.matrix.makeBasis(R.clone().multiplyScalar(sz), U.clone().multiplyScalar(sz), N.clone()).setPosition(c); m.matrixWorldNeedsUpdate = true;
}
function glyph(ch, o) {
  const st = o.st || 'B', sty = styleOf(st), mode = o.mode || sty.mode, pl = PALf(st); if (!LTEX) return;
  const size = (o.size || 1) * 1.55, a = o.a ?? 1, prog = E.clamp(o.prog ?? 1); if (a <= .01 || prog <= 0) return;
  const N = o.R.clone().cross(o.U).normalize(), dz = (o.d ?? .14) * (o.size || 1);
  const layer = (c, R, U, Nn, cut, fa) => {
    for (let k = 3; k >= 1; k--) letDraw(ch, c.clone().addScaledVector(Nn, -dz * k / 3), R, U, Nn, size * 1.02, 0, pl.dark, fa * .9, 2.2, prog, cut); // black extruded core
    if (mode === 'fire') { letDraw(ch, c, R, U, Nn, size * 1.08, 1, pl.main, fa * 1.2, 2.4, prog, cut); letDraw(ch, c, R, U, Nn, size, 1, pl.hot, fa * .65, 0, prog, cut) }
    else if (mode === 'stone' || o.plate) { letDraw(ch, c.clone().addScaledVector(Nn, dz * .2), R, U, Nn, size * .96, 1, pl.main, fa * 1.3, .4, prog, cut) }
    else { letDraw(ch, c, R, U, Nn, size * 1.08, 1, pl.main, fa * 1.1, 2.2, prog, cut); letDraw(ch, c.clone().addScaledVector(Nn, .01), R, U, Nn, size, 1, pl.hot, fa * .55, 0, prog, cut) }
  };
  if (o.plate && !o.sh) { const pw = size * .95, ph = size * 1.05, pd = (o.size || 1) * .16; put('ST', o.pos.clone().addScaledVector(N, -dz - pd / 2), o.R, o.U, N, pw, ph, pd) }
  if (!o.sh || o.sh.age < 0) { layer(o.pos, o.R, o.U, N, null, a);
    if (prog < 1) { const ex = o.pos.clone().addScaledVector(o.R, (.5 - prog) * size); E.P.flash.add(ex, .5 * size, pl.hot, a, 0); E.addParts(1) }
    if (mode === 'rune') { E.P.glow.add(o.pos, 1.4 * size, pl.main, .12 * a); E.addParts(1) } return }
  // shatter: the letter breaks into a 2x3 grid of shards that fly off, tumble and fall
  const sh = o.sh, age = sh.age, life = sh.life || .9, fa = a * (1 - E.sm(life * .45, life, age)); if (fa <= .01) return; const from = sh.from || o.pos;
  for (let gx = 0; gx < 2; gx++) for (let gy = 0; gy < 3; gy++) { const q = E.rng(sh.seed + gx * 7 + gy * 3), r1 = q(), r2 = q(), r3 = q();
    const cx = (gx + .5) / 2 - .5, cy = (gy + .5) / 3 - .5; const home = o.pos.clone().addScaledVector(o.R, cx * size).addScaledVector(o.U, cy * size);
    const dir = home.clone().sub(from); if (dir.lengthSq() < 1e-4) dir.copy(o.R).multiplyScalar(cx).addScaledVector(o.U, cy); dir.normalize().addScaledVector(N, (r1 - .5) * .8).normalize();
    const sp = (sh.speed || 4) * (.6 + .8 * r2) * age; const p = home.addScaledVector(dir, sp).add(E.V(0, (1.5 * r3 + .5) * age - (sh.grav ?? 7) * age * age * .5, 0));
    const tw = (r1 - .5) * age * 8; const Rt = o.R.clone().applyAxisAngle(dir, tw), Ut = o.U.clone().applyAxisAngle(dir, tw), Nt = Rt.clone().cross(Ut).normalize();
    const pc = p.clone().addScaledVector(Rt, -cx * size).addScaledVector(Ut, -cy * size); // keep the shard's own slice of the letter in place on its quad
    layer(pc, Rt, Ut, Nt, [gx / 2, gy / 3, (gx + 1) / 2, (gy + 1) / 3], fa) }
}
// a floating damage number, always facing the camera
function dmg(str, pos, size, pl, a) {
  if (!LTEX || a <= .01) return; const q = E.cam.quaternion, R = E.V(1, 0, 0).applyQuaternion(q), U = E.V(0, 1, 0).applyQuaternion(q), N = R.clone().cross(U); const n = str.length;
  [...str].forEach((c, i) => { const p = pos.clone().addScaledVector(R, (i - (n - 1) / 2) * size * .6);
    letDraw(c, p.clone().addScaledVector(N, -.02), R, U, N, size * 1.2, 0, PALf('A').dark, a, 1.6, 1, null); letDraw(c, p, R, U, N, size, 1, pl.hot, a * 1.2, 0, 1, null); letDraw(c, p, R, U, N, size * 1.1, 1, pl.main, a * .8, 2, 1, null) });
}
// a word, laid right to left (Hebrew reading order)
function word(str, o) { const ch = [...str], n = ch.length, sp = (o.size || 1) * (o.space ?? 1.05); ch.forEach((c, i) => glyph(c, { ...o, pos: o.pos.clone().addScaledVector(o.R, ((n - 1) / 2 - i) * sp), prog: o.prog == null ? 1 : E.clamp(o.prog * n - i), sh: o.sh ? { ...o.sh, seed: o.sh.seed + i * 101 } : null })) }
// a magic circle: 3 layers at different depths, counter-rotating, + a ring of Hebrew letters. o: {c, N, r, design, st, t, a, prog, lift, spin, text, sh, rise}
// ---------------- texture circles: the circle art comes from image files, as a swappable set ----------------
// Each file is line art (white lines on black, luminance = alpha). A design stacks 3 of them as layers at
// different heights and sizes, counter-rotating. CSET = null falls back to the circles drawn in code.
const CIRCLE_SETS = {
  orel3: { he: '3 המעגלים שאוראל בחר, בנויים מחדש', dir: 'circles/orel3/', files: ['seal', 'sigil', 'radiant'], pick: { square: [3, 1, 2], seal: [2, 3, 1], penta: [1, 2, 3] } },
};
let CSET = 'orel3', CTEX = null, CM = [], cmi = 0;
async function preload(T) {
  await loadLetters(T);
  const s = CIRCLE_SETS[CSET]; if (!s) return; const L = new T.TextureLoader();
  CTEX = await Promise.all(s.files.map(f => L.loadAsync(s.dir + f + '.png').catch(() => null)));
  if (CTEX.some(t => !t)) { console.log('circle textures missing, using drawn circles'); CTEX = null; return }
  CTEX.forEach(t => { t.anisotropy = 4; t.generateMipmaps = true; t.minFilter = T.LinearMipmapLinearFilter });
}
function circMesh(dark) {
  const T = E.THREE;
  const m = new T.Mesh(new T.PlaneGeometry(2, 2), new T.ShaderMaterial({ uniforms: { map: { value: null }, col: { value: new T.Color() }, a: { value: 1 }, prog: { value: 1 }, wedge: { value: new T.Vector2(0, 1) } },
    transparent: true, depthWrite: false, side: T.DoubleSide, blending: dark ? T.NormalBlending : T.AdditiveBlending, toneMapped: false,
    vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: 'uniform sampler2D map;uniform vec3 col;uniform float a,prog;uniform vec2 wedge;varying vec2 vUv;void main(){vec2 d=vUv-.5;float an=fract(atan(d.y,d.x)/6.2831853+1.);float rr=length(d)*2.;' +
      'if(an<wedge.x||an>wedge.y)discard;float rv=smoothstep(prog*1.15-.12,prog*1.15,rr*.5+an*.5);' +
      (dark ? 'float l=texture2D(map,vUv,2.2).r;gl_FragColor=vec4(.008,.01,.016,clamp(l*2.6,0.,1.)*a*(1.-rv)*.9);}' : 'float l=texture2D(map,vUv).r;float h=texture2D(map,vUv,3.).r;gl_FragColor=vec4(col*(l*1.25+h*.35)*a*(1.-rv),1.);}') }));
  m.matrixAutoUpdate = false; m.frustumCulled = false; m.renderOrder = dark ? 3.6 : 4.1; E.scene.add(m); return m;
}
function circBegin() { for (let i = 0; i < cmi; i++) CM[i].visible = false; cmi = 0 }
function circDraw(tex, c, R, U, N, r, ang, col, a, prog, dark, wedge) {
  if (cmi >= CM.length) CM.push(circMesh(dark)); let m = CM[cmi];
  if ((m.material.blending === E.THREE.NormalBlending) !== !!dark) { // keep dark and glow meshes in their own slots
    let j = CM.findIndex((q, k) => k >= cmi && (q.material.blending === E.THREE.NormalBlending) === !!dark);
    if (j < 0) { CM.push(circMesh(dark)); j = CM.length - 1 } [CM[cmi], CM[j]] = [CM[j], CM[cmi]]; m = CM[cmi] }
  cmi++; m.visible = true; const u = m.material.uniforms; u.map.value = tex; u.col.value.copy(col); u.a.value = a; u.prog.value = prog; u.wedge.value.set(wedge ? wedge[0] : 0, wedge ? wedge[1] : 1);
  const ca = Math.cos(ang), sa = Math.sin(ang); const Rr = R.clone().multiplyScalar(ca).addScaledVector(U, sa), Ur = U.clone().multiplyScalar(ca).addScaledVector(R, -sa);
  m.matrix.makeBasis(Rr.multiplyScalar(r), Ur.multiplyScalar(r), N.clone()).setPosition(c); m.matrixWorldNeedsUpdate = true;
}
// a layer of the circle from its image: dark under-shadow (the black core) plus the glowing lines; shatters into 8 wedges that fly out and fall
function texLayer(tex, c, R, U, N, r, ang, pl, a, prog, sh, li) {
  if (!sh) { circDraw(tex, c.clone().addScaledVector(N, -.01), R, U, N, r * 1.01, ang, pl.main, a, prog, true); circDraw(tex, c, R, U, N, r, ang, pl.main, a * (li ? .9 : 1.05), prog, false); return }
  const age = sh.age, n = 8; if (age < 0) { texLayer(tex, c, R, U, N, r, ang, pl, a, prog, null, li); return }
  for (let k = 0; k < n; k++) { const q = E.rng(sh.seed + k * 13 + li * 101), r1 = q(), r2 = q(); const mid = (k + .5) / n * TAU + ang;
    const out = R.clone().multiplyScalar(Math.cos(mid)).addScaledVector(U, Math.sin(mid)); const sp = (sh.speed || 4) * (.6 + .8 * r1) * age;
    const p = c.clone().addScaledVector(out, sp).addScaledVector(N, (2.5 * r2 + 1) * age - (sh.grav ?? 6) * age * age * .5);
    const fa = a * (1 - E.sm((sh.life || .9) * .5, sh.life || .9, age)); if (fa <= .01) continue;
    const tw = (r2 - .5) * age * 3; const Rt = R.clone().applyAxisAngle(out, tw), Ut = U.clone().applyAxisAngle(out, tw), Nt = Rt.clone().cross(Ut).normalize();
    circDraw(tex, p, Rt, Ut, Nt, r, ang, pl.main, fa, 1, true, [k / n, (k + 1) / n]); circDraw(tex, p, Rt, Ut, Nt, r, ang, pl.hot, fa * 1.2, 1, false, [k / n, (k + 1) / n]) }
}
function circle(o) {
  const st = o.st, pl = PALf(st), sty = styleOf(st), [R, U, N] = basis(o.N || E.V(0, 1, 0)), r = o.r, a = o.a ?? 1, prog = o.prog ?? 1; if (a <= .01) return;
  const L = designSegs(o.design || 'seal'), spin = o.spin ?? .6, lift = (o.lift ?? .18) * r, tt = o.t || 0, mode = sty.mode === 'stone' ? 'stone' : sty.mode;
  const w = r * (o.w ?? .022), d = r * .03;
  const pick = CTEX && CIRCLE_SETS[CSET].pick[o.design || 'seal'];
  if (pick) pick.forEach((ti, li) => { // the image layers: big, mid, small, each higher and spinning the other way
    const ang = (o.rot || 0) + tt * spin * (li === 1 ? -1.3 : li === 2 ? 1.8 : 1), sc = [1, .64, .36][li];
    const off = N.clone().multiplyScalar(li * lift * 1.4 + (o.rise ?? 0) * (li + 1) * .25 * r), lp = E.clamp(prog * 1.6 - li * .3); if (lp <= 0) return;
    texLayer(CTEX[ti - 1], o.c.clone().add(off), R, U, N, r * sc, ang, pl, a * (li === 0 ? 1 : .9), lp, o.sh ? { ...o.sh, seed: o.sh.seed + li * 997 } : null, li) });
  else L.forEach((layer, li) => {
    const ang = (o.rot || 0) + tt * spin * (li === 1 ? -1.3 : li === 2 ? 1.8 : 1), ca = Math.cos(ang), sa = Math.sin(ang);
    const off = N.clone().multiplyScalar((li - .3) * lift + (o.rise ?? 0) * (li + 1) * .25 * r), lp = E.clamp(prog * 1.6 - li * .3);
    if (lp <= 0) return; const P = lp * layer.tot;
    layer.list.forEach((s, i) => { if (P <= s.L0) return; const f = Math.min(1, (P - s.L0) / s.L);
      const p2 = (x, y) => o.c.clone().add(off).addScaledVector(R, (x * ca - y * sa) * r).addScaledVector(U, (x * sa + y * ca) * r);
      const A = p2(s.a[0], s.a[1]), B = p2(s.a[0] + (s.b[0] - s.a[0]) * f, s.a[1] + (s.b[1] - s.a[1]) * f);
      seg(A, B, N, w * (li === 0 ? 1.1 : 1), d, mode, pl, a * (li === 1 ? 1 : .85), o.sh ? { ...o.sh, seed: o.sh.seed + li * 997 + i * 7, from: o.c } : null) });
  });
  // the letter band outside the outer ring
  const text = [...(o.text ?? 'אורכחאשברק')], n = text.length, rr = r * 1.17, ga = (o.rot || 0) - tt * spin * .7;
  text.forEach((ch, i) => { const th = ga + i / n * TAU; const rad = R.clone().multiplyScalar(Math.cos(th)).addScaledVector(U, Math.sin(th)); const gU = rad, gR = gU.clone().cross(N).normalize();
    glyph(ch, { st, pos: o.c.clone().addScaledVector(rad, rr).addScaledVector(N, -.3 * lift), R: gR, U: gU, size: r * .19, a, prog: E.clamp(prog * n * 1.2 - i), sh: o.sh ? { ...o.sh, seed: o.sh.seed + 5000 + i * 31 } : null }) });
  if (!o.sh) { // flat glow + style ground layer
    if (st === 'B' && !o.noDisc) E.sphere(o.c.clone().addScaledVector(N, -lift * .5), r * .98, pl.dark, a * .55, 1, 0, tt, .006);
    E.P.glow.add(o.c, r * 2, pl.main, .05 * a * prog); E.addParts(1);
  }
}
// ---------------- shared moments ----------------
function shatterFX(t, t0, pos, st, pw = 1, seed = 1) {
  const { V, burst } = E; const pl = PALf(st), age = t - t0; if (age < 0 || age > 2) return;
  burst(t, t0, { n: 1, seed, pos, speed: 0, life: .25, s0: 1.1 * pw, s1: 2 * pw, col: pl.hot, kind: 'flash', frames: 1, a: .45 });
  if (st === 'A') { E.rockBurst(t, t0, { n: Math.round(8 * pw), seed: seed + 1, pos: pos.clone().setY(Math.max(.2, pos.y - .5)), speed: 4 * pw, up: 6, size: .22 * pw, life: 1.4, glow: pl.main }); burst(t, t0, { n: 6, seed: seed + 2, pos, speed: 2.5 * pw, drag: 2, grav: .4, life: 1.1, s0: .9 * pw, s1: 2 * pw, col: pl.smoke, kind: 'smoke', frames: 1, a: .55, fadeAt: .3 }) }
  else if (st === 'B') { burst(t, t0, { n: 8, seed: seed + 1, pos, speed: 4 * pw, drag: 2.5, life: .9, s0: 1.1, s1: 2.2, col: pl.dark, kind: 'ink', frames: 1, a: .85 }); burst(t, t0, { n: 10, seed: seed + 2, pos, speed: 5 * pw, drag: 3, life: .7, s0: .9, s1: .2, col: pl.hot, col2: pl.main, kind: 'wisp', frames: 1, a: 1 }) }
  else { burst(t, t0, { n: 16, seed: seed + 1, pos, speed: 6 * pw, drag: 2, grav: -3, life: 1, s0: .3, s1: .06, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.4, stretch: 2.5 }); burst(t, t0, { n: 5, seed: seed + 2, pos, dir: V(0, 1, 0), spread: .5, speed: 2.5, life: .7, s0: 1, s1: .3, col: pl.hot, col2: pl.main, kind: 'flash', frames: 1, a: .5 }) }
}
function impact(t, t0, pos, st, pw = 1, seed = 1, o = {}) {
  const { V, clamp, lerp, eo, sm } = E; const pl = PALf(st), age = t - t0; if (age < 0) return; const fl = Math.exp(-age * 9), R = (o.radius || 3) * pw;
  E.crunch(t, t0, pos, st, pw, seed, o.normal); shatterFX(t, t0, pos, st, pw, seed + 3);
  const k1 = clamp(age / .45); if (k1 < 1) E.ring(V(pos.x, .06, pos.z), lerp(.4, R * .95, eo(k1)), pl.hot, .75 * (1 - k1) * (1 - k1), .05);
  const sk = clamp(age / .4); if (sk < 1) E.sphere(pos, lerp(.3, R * .55, eo(sk)), pl.main, (1 - sk) * .25, st === 'B' ? .7 * (1 - sk) : 0, 0, t, .8);
  // the letter of the spell is branded on the ground and fades
  if (o.mark) { const a = sm(0, .08, age) * (1 - sm(.8, 1.8, age)); glyph(o.mark, { st, pos: V(pos.x, .08, pos.z), R: V(1, 0, 0), U: V(0, 0, -1), size: R * .7, a, d: .05 }) }
  if (st === 'B') { E.post.sat = Math.min(E.post.sat, .35 + .65 * (1 - fl)); E.post.blur = Math.max(E.post.blur, .04 * fl); E.post.ctr.copy(E.screenOf(pos)) }
  else if (st === 'C') { const kp = clamp(age / .7); if (kp < 1) { E.pillar(V(pos.x, 0, pos.z), .45 * pw, 7 * pw * eo(clamp(kp * 3)), pl.main, (1 - kp) * .3); E.pillar(V(pos.x, 0, pos.z), .14 * pw, 9 * pw * eo(clamp(kp * 3)), pl.hot, (1 - kp) * .35) } }
  else { if (age < 1.6) for (let i = 0; i < 5; i++) { const an = i / 5 * TAU + seed; E.slab(V(pos.x + Math.cos(an) * R * .55, 0, pos.z + Math.sin(an) * R * .55), 1.2 * pw * eo(clamp(age / .15)) * (1 - sm(1, 1.6, age)), .5 * pw, an, .35) } }
  E.post.bloom = Math.max(E.post.bloom, .6 + .3 * pw * fl); E.post.tint.copy(pl.tint); E.post.tintAmt = Math.max(E.post.tintAmt, .15 * fl);
}
// projectile: a spinning letter inside a style shell
function bolt(t, p, dir, st, ch, s = 1, seed = 1) {
  const { V, P } = E; const pl = PALf(st); const [R, U] = basis(dir.clone().normalize()); const sp = t * 6 + seed;
  const Rr = R.clone().multiplyScalar(Math.cos(sp)).addScaledVector(U, Math.sin(sp)), Ur = U.clone().multiplyScalar(Math.cos(sp)).addScaledVector(R, -Math.sin(sp));
  glyph(ch, { st, pos: p, R: Rr, U: Ur, size: .9 * s, a: 1.2 });
  if (st === 'B') { E.sphere(p, .45 * s, pl.dark, 1, 1, 0, t, 1); P.wisp.add(p, 1.5 * s, pl.hot, .7, Math.floor(t * 24) % 16, t * 3) } else if (st === 'C') { P.flash.add(p, 1.2 * s, pl.hot, .45, Math.floor(t * 30) % 6) } else { P.glow.add(p, 1.8 * s, pl.main, .4) }
  E.addParts(2);
}
function boltTrail(t, len, at, st, a = 1) { const pl = PALf(st); E.trail(t, len, tt => { const p = at(tt); return { a: p.clone().add(E.V(0, .25, 0)), b: p.clone().add(E.V(0, -.25, 0)) } }, st === 'C' ? pl.hot : pl.main, pl.main, a) }
// ---------------- hero ----------------
const mg = { orb: null };
function placeWeapons(o) {
  const { V } = E; const R = E.hand(1), f = E.heroFwd();
  let dir = o.staffDir ? o.staffDir.clone().applyQuaternion(E.hero.root.quaternion) : V(0, 1, 0).lerp(R.fa, .25).normalize();
  E.placeWeapon(0, R.grip.clone().addScaledVector(dir, -.15), dir, f);
  mg.orb = E.wpt(0, 0, 1.85, 0);
}
const face = Math.PI / 2; let MH;
function castPose(t, o = {}) {
  beginFrame();
  const p = o.point ?? 0, up = o.raise ?? 0, oh = o.offhand ?? .6;
  const staffDir = E.V(0, Math.cos(p * 1.35) + up * .3, Math.sin(p * 1.35)).normalize();
  return { pos: (o.pos || MH).clone(), yaw: o.yaw ?? face, crouch: o.crouch ?? .12, lean: o.lean ?? .04, twist: o.twist ?? 0, staffDir,
    R: [Math.PI / 2 * (.45 + p * .55) + up * 1.2, .3 - p * .15, Math.PI / 2 * (.5 + p * .6) + up * 1.4, .1], L: [oh * 1.5 + up * 1.4, .35, oh * 1.6 + up * 1.4, .2], liftR: o.liftR, liftL: o.liftL, pitch: o.pitch, spinRoll: o.spinRoll };
}
function idlePose(t) { const br = Math.sin(t * 2.2); return castPose(t, { pos: E.V(0, 0, 0), yaw: 0, point: .1, offhand: .35 + .05 * br, crouch: .1 + .03 * br }) }
// three small letters orbit the staff crystal
function aura(t, st) {
  const { V } = E; const p = mg.orb; if (!p) return; E.hero.weapons[0].glow = .5 + .2 * Math.sin(t * 5);
  E.P.glow.add(p, 1.2, PALf(st).main, .4); E.addParts(1);
  [...'אשת'].forEach((ch, i) => { const an = t * 1.8 + i * TAU / 3; const rad = V(Math.cos(an), .25 * Math.sin(t * 2 + i), Math.sin(an)).normalize(); glyph(ch, { st, pos: p.clone().addScaledVector(rad, .75), R: V(-Math.sin(an), 0, Math.cos(an)), U: V(0, 1, 0), size: .32, a: .9 }) });
}
function windup(t, st, wind) {
  const { V } = E; const pl = PALf(st); const p = mg.orb; if (!p) return; E.hero.weapons[0].glow += 3 * wind;
  E.P.glow.add(p, .6 + 1.4 * wind, pl.main, .25 * wind); E.addParts(1);
  for (let j = 0; j < 5; j++) { const an = j / 5 * TAU + t * 3, d = 2.2 * (1 - wind) + .5; glyph('אשבקר'[j], { st, pos: p.clone().add(V(Math.cos(an) * d, Math.sin(an * 1.3) * d * .4, Math.sin(an) * d)), R: V(-Math.sin(an), 0, Math.cos(an)), U: V(0, 1, 0), size: .3, a: wind }) }
}
// orbiting camera: angle a0 -> a1 around focus f at radius r, height h
function orbit(f, r, h, a0, a1, L, k = []) { return t => { const { V, sm } = E; const u = sm(0, L, t); const an = a0 + (a1 - a0) * u; let ff = f, rr = r, hh = h; for (const [t0, t1, f2, r2, h2] of k) { const s = sm(t0, t1, t); ff = ff.clone().lerp(f2, s); rr += (r2 - rr) * s; hh += (h2 - hh) * s } return [ff.clone().add(V(Math.sin(an) * rr, hh, Math.cos(an) * rr)), ff.clone()] } }
const MOVES = {}, HITS = {};
function setup(api) {
  E = api; const { V, kf, eo, ei, win, sm, clamp, lerp } = E; MH = V(-4, 0, 0); make3D();
  const UP = V(0, 1, 0), FL = [V(1, 0, 0), V(0, 0, -1)]; // flat on the ground, readable from the camera side
  const design = st => st === 'A' ? 'square' : st === 'B' ? 'seal' : 'penta';
  // ---------- MG1 staff shock: write a letter, a fan of letters (cone 1), the word "ברק" fires (cone 2), branded letters detonate ----------
  HITS.MG1 = [[.75, 0], [1.3, 1], [1.62, 0]];
  MOVES.MG1 = { L: 2.7, camAt: orbit(V(.5, 1.8, 0), 14, 5.5, -.55, .45, 2.7), pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.2, .5], [.5, .3], [.62, 1, eo], [.95, .4], [1.18, -.2], [1.3, 1.05, eo], [2.2, .8], [2.6, .2]]), offhand: kf(t, [[0, .6], [.62, 1.1], [.95, .7], [1.3, 1.3], [2.4, .6]]), lean: kf(t, [[0, .05], [.62, .2], [.95, 0], [1.3, .3], [2, .05]]), crouch: .15 }) },
    fx(t, st) {
      const pl = PALf(st); const ens = [V(2, 0, -1.8), V(2.6, 0, 1.4), V(4.6, 0, -.2)];
      ens.forEach((p, i) => E.enemy(i, p, -Math.PI / 2, 0, -kf(t, [[.75, 0], [.85, .25, eo], [1.1, .05], [1.3, 0], [1.42, .5, eo], [1.62, .35], [1.72, .6, eo], [2.6, .1]]) * (i === 2 ? .7 : 1)));
      const O = MH.clone().add(V(1.5, 2.3, 0)); const NB = V(-.35, 0, 1).normalize(); const [R0, U0] = basis(NB);
      if (st === 'B') { // B letter whip: a chain of letters hangs from the staff, lashes across (cone 1), lashes back long (cone 2), binds and yanks
        circle({ st, c: MH.clone().add(V(-.9, 2.2, 0)), N: V(1, 0, 0), r: 1.9, design: 'seal', t: t * 1.5, a: 1 - sm(2.2, 2.6, t), prog: sm(0, .5, t), text: 'שלשלת' });
        const CH = [...'שלשלתברקכח'], n = CH.length;
        // sweep angle over time: hang, lash right->left (cone 1), coil, lash left->right long (cone 2), hang
        const ang = tt => kf(tt, [[0, .9], [.55, 1.1], [.75, -.85, eo], [.95, -1.2], [1.12, .95, eo], [1.3, -.9, eo], [1.7, -1.1], [2.4, -1.3]]);
        const len = tt => kf(tt, [[0, 3], [.55, 4], [.75, 6, eo], [.95, 3.2], [1.12, 3.6], [1.3, 7.4, eo], [1.62, 6.4], [2.1, 3], [2.6, 0]]);
        const linkP = (tt, u) => { const an = ang(tt - u * .07), L = len(tt) * u; const dropY = (1 - sm(.55, .7, tt) * (1 - sm(1.7, 2.2, tt))) * u * 1.6;
          return O.clone().add(V(Math.cos(an) * L, -dropY - u * .5 + Math.sin(tt * 7 + u * 6) * .12 * u, Math.sin(an) * L)) };
        if (t < 2.6) for (let j = 0; j < n; j++) { const u = (j + 1) / n, p = linkP(t, u), q = linkP(t, u - .04), d = p.clone().sub(q).normalize(); const [r1, u1] = basis(d);
          glyph(CH[j], { st, pos: p, R: d, U: UP.clone().cross(d).normalize().cross(d).negate(), size: .5, a: 1 - sm(2.3, 2.6, t) });
          const pv = linkP(t, j / n); E.beam(pv, p, .16, pl.dark, .9 * (1 - sm(2.3, 2.6, t)), t + j, .1); E.beam(pv, p, .09, pl.main, 1 * (1 - sm(2.3, 2.6, t)), t + j, 0); void r1; void u1 }
        if (win(t, .55, .9)) boltTrail(t, .14, tt => linkP(tt, 1), st, 1);
        if (win(t, 1.1, 1.45)) boltTrail(t, .16, tt => linkP(tt, 1), st, 1);
        // the whip crack: a dark ring snaps out at the tip at each lash
        [[.75, .8], [1.3, 1.2]].forEach(([h, s]) => { const age = t - h; if (age < 0 || age > .35) return; const tip = linkP(h, 1); E.ring(tip, lerp(.2, 1.6 * s, eo(age / .35)), pl.hot, (1 - age / .35) * .5, .04); E.sphere(tip, .5 * s * (1 - age / .35), pl.dark, .8 * (1 - age / .35), 1, 0, t, .5) });
        if (t > .75) ens.slice(0, 2).forEach((p, i) => shatterFX(t, .77, p.clone().add(V(-.3, 2.2, 0)), st, .6, 110 + i * 9));
        // binding: a ring of 3 letters wraps each enemy after the long lash, the yank pulls them in and snaps the rings
        ens.forEach((p, i) => { const c = p.clone().add(V(-.1, 1.7, 0)); const k = sm(1.3 + i * .03, 1.45 + i * .03, t);
          if (t > 1.3 && t < 2.6) [...'כבל'].forEach((ch, j) => { const an = j / 3 * TAU + t * 6; const rad = V(Math.cos(an), 0, Math.sin(an)); const o = { st, pos: c.clone().addScaledVector(rad, lerp(2, .95, k)), R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: .55, a: k };
            if (t < 1.62) glyph(ch, o); else glyph(ch, { ...o, sh: { age: t - 1.62, seed: 170 + i * 9 + j, speed: 5, life: .8 } }) });
          if (t > 1.3 && t < 1.62) E.beam(linkP(t, 1), c, .25, pl.dark, .6 * k, t + i, .4);
          E.crunch(t, 1.33, c, st, .8, 150 + i, V(-1, 0, 0)); impact(t, 1.62, c, st, i === 2 ? .7 : .55, 160 + i * 7, { radius: 1.5 }) });
        if (t > 1.6 && t < 2.1) { const k = 1 - clamp((t - 1.62) / .4); E.post.sat = Math.min(E.post.sat, 1 - .45 * k); E.post.ca = Math.max(E.post.ca, .25 * k) }
        return }
      if (st === 'C') { // C starfire drill: a radiant circle at the staff tip, a short helix of letters (cone 1), "אור" charges, a long spinning helix cone drills through (cone 2), pillars of light fall on the marked
        const F = V(1, -.12, 0).normalize(); const [Rf, Uf] = basis(F);
        circle({ st, c: O.clone().add(V(.3, 0, 0)), N: F, r: lerp(.6, 1.5, sm(0, .5, t)) * (1 + .3 * sm(.95, 1.3, t)), design: 'square', t: t * 2.5, a: 1 - sm(1.9, 2.4, t), prog: sm(0, .55, t), text: 'אורכוכב' });
        const helix = (t0, dur, L, R1, strands, per, txt, sp) => { const k = clamp((t - t0) / dur); if (k <= 0 || t > t0 + dur + .45) return; const fade = 1 - sm(t0 + dur + .1, t0 + dur + .45, t);
          const hp = (u, s) => { const an = u * sp + s / strands * TAU + t * 14, rr = R1 * u + .2; return [O.clone().addScaledVector(F, .5 + u * L).addScaledVector(Rf, Math.cos(an) * rr).addScaledVector(Uf, Math.sin(an) * rr), an] };
          for (let s = 0; s < strands; s++) for (let q = 0; q < per * 3; q++) { const u0 = q / (per * 3), u1 = (q + 1) / (per * 3); if (u1 > k * 1.15) break; E.beam(hp(u0, s)[0], hp(u1, s)[0], .07 + u0 * .08, pl.hot, .7 * fade, t + q, 0) }
          for (let s = 0; s < strands; s++) for (let j = 0; j < per; j++) { const u = (j + .5) / per; if (u > k * 1.15) continue; const [p, an] = hp(u, s);
            glyph(txt[(j + s) % txt.length], { st, pos: p, R: Rf.clone().multiplyScalar(-Math.sin(an)).addScaledVector(Uf, Math.cos(an)), U: F, size: .5 + u * .25, a: fade * (1.2 - u * .4) }) } };
        helix(.62, .13, 4.2, 1.3, 2, 8, [...'אשברק'], 9);
        helix(1.18, .14, 7.4, 2.5, 3, 11, [...'אורכחאש'], 13);
        if (t > 1.2 && t < 1.75) { const a = 1 - sm(1.4, 1.75, t); E.beam(O, O.clone().addScaledVector(F, 7.6), 1.1, pl.main, .55 * a, t, 1); E.beam(O, O.clone().addScaledVector(F, 7.6), .3, pl.core, a, t) }
        if (t > .95 && t < 1.32) word('אור', { st, pos: O.clone().add(V(.4, 1.3, 0)), R: V(0, 0, -1), U: UP, size: .8, prog: sm(.95, 1.2, t), a: 1 - sm(1.25, 1.32, t) });
        if (t > .75) ens.slice(0, 2).forEach((p, i) => shatterFX(t, .77, p.clone().add(V(-.3, 2.2, 0)), st, .6, 110 + i * 9));
        ens.forEach((p, i) => { const hp = p.clone().add(V(-.3, 2.2, 0)); E.crunch(t, 1.33, hp, st, .8, 150 + i, V(-1, 0, 0));
          // marked: a star letter burns over each enemy, then a pillar of light falls on it
          if (t > 1.32 && t < 1.62) glyph('✚', { st, pos: hp.clone().add(V(0, 1, 0)), R: V(0, 0, 1), U: UP, size: .7, a: 1 + .6 * Math.sin(t * 40) });
          const pk = clamp((t - 1.55) / .5); if (pk > 0 && pk < 1) { E.pillar(V(p.x, 0, p.z), .55, 9 * eo(clamp(pk * 4)), pl.main, (1 - pk) * .3); E.pillar(V(p.x, 0, p.z), .16, 10 * eo(clamp(pk * 4)), pl.hot, (1 - pk) * .45) }
          if (t > 1.62) glyph('אור'[i], { st, pos: V(p.x, .07, p.z), R: FL[0], U: FL[1], size: 1.3, a: (1 - sm(2.2, 2.7, t)) * (.8 + .2 * Math.sin(t * 13 + i)), d: .04 });
          impact(t, 1.62, hp, st, i === 2 ? .7 : .55, 160 + i * 7, { radius: 1.5 }) });
        return }
      // 1) the staff writes "ב" in the air
      if (t < .75) glyph('ב', { st, pos: O, R: R0, U: U0, size: 1.3, prog: sm(.05, .55, t), a: 1 });
      // 2) cone 1: the letter splits into a fan of 5 letters that fly out and strike
      [...'בברקא'].forEach((ch, i) => { const an = (i / 4 - .5) * Math.PI / 2; const d = V(Math.cos(an), -.12, Math.sin(an)); const k = clamp((t - .62) / .25); if (k <= 0 || t > 1.05) return;
        const p = O.clone().addScaledVector(d, 7 * eo(k)); const [r1, u1] = basis(d.clone().negate()); glyph(ch, { st, pos: p, R: r1, U: u1, size: .8, a: 1 - sm(.92, 1.05, t), sh: k >= 1 ? { age: t - .87, seed: 100 + i, speed: 4 } : null });
        if (k < 1) boltTrail(t, .1, tt => O.clone().addScaledVector(d, 7 * eo(clamp((tt - .62) / .25))), st, .8) });
      if (t > .75) ens.slice(0, 2).forEach((p, i) => shatterFX(t, .77, p.clone().add(V(-.3, 2.3, 0)), st, .6, 110 + i * 9));
      // 3) the word "ברק" writes itself over the staff and fires a cone of lightning
      const wp = O.clone().add(V(-.2, 1.4, 0)); if (t > .95 && t < 1.42) word('ברק', { st, pos: wp, R: R0, U: U0, size: .85, prog: sm(.95, 1.25, t), a: 1 - sm(1.32, 1.42, t) });
      if (t > 1.3 && t < 1.9) { const a = 1 - sm(1.45, 1.9, t); ens.forEach((p, i) => { const hp = p.clone().add(V(-.3, 2.4, 0)); E.beam(wp, hp, .9, i % 2 ? pl.main : pl.hot, a, t + i, 1); E.beam(wp, hp, .25, pl.core, a, t + i) });
        circle({ st, c: wp.clone().add(V(.6, 0, 0)), N: V(1, 0, 0), r: 1.7, design: design(st), t, a: a, prog: sm(1.25, 1.35, t), text: 'ברקברק' }) }
      // 4) each enemy wears a branded letter that detonates
      ens.forEach((p, i) => { const hp = p.clone().add(V(-.55, 2.4, 0)); if (t > 1.32 && t < 1.62) glyph('ק', { st, pos: hp, R: V(0, 0, 1), U: UP, size: .9, a: 1 + .5 * Math.sin(t * 40) }); if (t >= 1.62 && t < 2.6) glyph('ק', { st, pos: hp, R: V(0, 0, 1), U: UP, size: .9, a: 1, sh: { age: t - 1.62, seed: 140 + i, speed: 5, life: .9 } });
        E.crunch(t, 1.33, hp, st, .8, 150 + i, V(-1, 0, 0)); impact(t, 1.62, hp, st, i === 2 ? .7 : .55, 160 + i * 7, { radius: 1.6 }) });
    }, budget: 'שיא ~380 קוביות אותיות (instanced, 3 draw calls), 6 קרניים, ~40 חלקיקים' };
  // ---------- MG2 wall: the line writes itself on the ground, monoliths with "אש אש קור" rise, an enemy hits it, the letters lift and shatter ----------
  HITS.MG2 = [[1.1, 1], [2.2, 0], [2.85, 0]];
  MOVES.MG2 = { L: 3.5, camAt: orbit(V(1.6, 2, 0), 16, 6.5, -.7, .5, 3.5), pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.2, .6], [1, .7], [1.1, 0, eo], [2.8, 0]]), point: kf(t, [[0, .2], [1, .3], [1.1, 1, eo], [2.6, .8], [3.2, .2]]), offhand: kf(t, [[0, .5], [1, 1.3], [1.1, .9]]), crouch: kf(t, [[0, .1], [1, .25], [1.1, .1, eo]]) }) },
    fx(t, st) {
      const pl = PALf(st); const X0 = 2.4, txt = [...'אשאשקור'];
      const ex = lerp(7, 3.2, sm(1.5, 2.2, t)) + (t > 2.2 ? kf(t, [[2.2, 0], [2.45, 1.1, eo]]) : 0); E.enemy(0, V(ex, 0, .4), -Math.PI / 2, 0, t > 2.2 ? -kf(t, [[2.2, 0], [2.35, .45, eo], [3, .15]]) : 0);
      if (st === 'B') { // B chain fence: two sigil circles stand at the ends of the line, three chains of letters stretch between them, the enemy hits and they bow, then snap
        const zE = 6.2, hits = t > 2.2 ? Math.exp(-(t - 2.2) * 5) * Math.sin((t - 2.2) * 22) : 0, snap = t >= 2.85;
        circle({ st, c: MH.clone().add(V(0, .06, 0)), r: 1.8, design: 'seal', t, a: 1 - sm(1.2, 1.5, t), prog: sm(0, .6, t), text: 'כבלכבל' });
        for (const sgn of [-1, 1]) circle({ st, c: V(X0, 2, sgn * zE), N: V(0, 0, -sgn), r: 1.7, design: 'seal', t: t * sgn * 1.5, a: sm(.3, .7, t) * (1 - sm(3.1, 3.45, t)), prog: sm(.3, 1.0, t), text: 'שלשלת', noDisc: true, sh: snap ? { age: t - 2.85, seed: 380 + sgn, speed: 3, life: .9 } : null });
        const CH = [...'אשקוראשקוראשקור']; const n = CH.length;
        for (let r = 0; r < 3; r++) { const y = .9 + r * 1.05, k = eo(clamp((t - .85 - r * .08) / .3));
          const at = u => { const z = lerp(-zE, zE, u), bow = Math.sin(Math.PI * clamp((z + zE - (zE + .4)) / (zE * .9) * .5 + .5)) ; return V(X0 + .9 * hits * Math.exp(-Math.pow((z - .4) / 2.2, 2)) * (1 - r * .15), y + Math.sin(t * 5 + u * 9 + r) * .05, z * k) ; void bow };
          if (!snap) for (let j = 0; j < n; j++) { const u = (j + .5) / n; E.beam(at(j / n), at((j + 1) / n), .12, pl.dark, .9 * k, t + j, .1); E.beam(at(j / n), at((j + 1) / n), .06, pl.main, .9 * k, t + j, 0) }
          for (let j = 0; j < n; j++) { const u = (j + .5) / n, p = at(u); const o = { st, pos: p, R: V(0, 0, -1), U: UP, size: .7, a: k * (1 + .8 * Math.abs(hits)) };
            if (!snap) glyph(CH[(j + r * 3) % 4 === 0 ? j % n : j], o); else glyph(CH[j], { ...o, sh: { age: t - 2.85 - Math.abs(u - .5) * .2, seed: 390 + r * 30 + j, speed: 4, life: .9 } }) } }
        if (t >= 1.1 && t < 1.6) for (const sgn of [-1, 1]) E.rockBurst(t, 1.1, { n: 4, seed: 395 + sgn, pos: V(X0, 0, sgn * zE), speed: 2, up: 5, size: .2, life: .9, glow: pl.main });
        impact(t, 1.1, V(X0, .5, 0), st, .7, 350, { radius: 2.8 });
        if (t > 2.2) { const hp = V(X0 + .5, 2, .4); E.crunch(t, 2.2, hp, st, .9, 360, V(1, 0, 0)); shatterFX(t, 2.2, hp, st, .8, 361); if (t < 3.3) { E.P.star.add(V(ex, 4.6, .4), .7, pl.core, 1, Math.floor(t * 18) % 16); E.addParts(1) } }
        if (t > 2.85 && t < 3.2) { const k = 1 - clamp((t - 2.85) / .35); E.post.sat = Math.min(E.post.sat, 1 - .5 * k); E.post.wob = Math.max(E.post.wob, .4 * k); E.post.ctr.copy(E.screenOf(V(X0, 2, 0))) }
        return }
      if (st === 'C') { // C verse curtain: lines of words fall from the sky along the line and burn into a curtain of fire, the enemy hits and the curtain flares, then the words fly up
        circle({ st, c: MH.clone().add(V(0, .06, 0)), r: 1.8, design: 'square', t, a: 1 - sm(1.2, 1.5, t), prog: sm(0, .6, t), text: 'אשאשאש' });
        circle({ st, c: V(X0, 7.5, 0), N: V(0, -1, 0), r: 3.2, design: 'penta', t: -t, a: sm(.2, .5, t) * (1 - sm(1.4, 1.9, t)), prog: sm(.2, .8, t), text: 'אשקור' });
        const VERSES = ['אש אש קור', 'קור אש אש', 'אש קור אש'], COLS = 9, ROWS = 3;
        for (let c = 0; c < COLS; c++) { const z = (c / (COLS - 1) - .5) * 12; const flare = Math.exp(-Math.pow(z - .4, 2) / 4) * (t > 2.2 ? Math.exp(-(t - 2.2) * 4) : 0);
          if (t > 1.1 && t < 3.1) { const h = 3.4 * eo(clamp((t - 1.1 - c * .02) / .25)) * (1 - sm(2.85, 3.1, t)); E.beam(V(X0, 0, z), V(X0, h * (1 + .6 * flare), z), .9 + flare, pl.main, .35 + .4 * flare, t + c, 1) }
          for (let r = 0; r < ROWS; r++) { const txt = [...VERSES[r].replace(/ /g, '')], ch = txt[c % txt.length]; const t0 = .2 + c * .05 + r * .12; const k = clamp((t - t0) / .55); if (k <= 0) continue;
            const y = lerp(7.5, .8 + r * 1.1, ei(k)); const up = t > 2.85 ? eo(clamp((t - 2.85 - c * .015) / .5)) * 4 : 0;
            const o = { st, pos: V(X0 - .2, y + up, z), R: V(0, 0, -1), U: UP, size: .8, a: 1 + flare * 1.5 };
            if (t < 2.85 + .35) glyph(ch, o); else glyph(ch, { ...o, sh: { age: t - 3.2, seed: 500 + c * 7 + r, speed: 3, life: .7 } }) } }
        impact(t, 1.1, V(X0, .5, 0), st, .7, 350, { radius: 2.8 });
        if (t > 2.2) { const hp = V(X0 + .5, 2, .4); E.crunch(t, 2.2, hp, st, .9, 360, V(1, 0, 0)); shatterFX(t, 2.2, hp, st, .8, 361); if (t < 3.3) { E.P.star.add(V(ex, 4.6, .4), .7, pl.core, 1, Math.floor(t * 18) % 16); E.addParts(1) } }
        [2.85].forEach(h => E.burst(t, h, { n: 16, seed: 370, pos: V(X0, 1.5, 0), r0: 5, dir: UP, spread: .4, speed: 5, drag: 1, life: .9, s0: .5, s1: .1, col: pl.hot, col2: pl.main, kind: 'ember', frames: 0, a: 1 }));
        return }
      // charge: the line of letters burns into the ground and a circle under the mage turns
      circle({ st, c: MH.clone().add(V(0, .06, 0)), r: 1.8, design: design(st), t, a: 1 - sm(1.2, 1.5, t), prog: sm(0, .6, t), text: 'אשקור' });
      txt.forEach((ch, i) => { const z = (i / 6 - .5) * 12; const g0 = sm(.15 + i * .1, .5 + i * .1, t);
        if (t < 1.1) glyph(ch, { st, pos: V(X0, .07, z), R: FL[0], U: FL[1], size: 1.2, prog: g0, a: 1, d: .05 });
        if (t >= 1.1) { const up = eo(clamp((t - 1.1 - i * .03) / .3)); const sink = sm(3.05, 3.45, t); const h = 3.6 * up * (1 - sink); const c = V(X0, h / 2 - .1, z);
          const crack = i === 4 && t > 2.2; // the monolith the enemy hits breaks
          if (st === 'A') { if (!crack) E.slab(V(X0, 0, z), h, 1.4, Math.PI / 2, 0) }
          else if (st === 'B') { if (!crack) { put('DK', c, V(0, 0, 1), V(0, 1, 0), V(1, 0, 0), 1.3, h, .35); E.beam(V(X0, 0, z + .66), V(X0, h, z + .66), .35, pl.main, .8, t, 0); E.beam(V(X0, 0, z - .66), V(X0, h, z - .66), .35, pl.main, .8, t, 0) } }
          else { E.beam(V(X0, 0, z), V(X0, h * (.9 + .1 * Math.sin(t * 11 + i)), z), 1.4, pl.main, .55 * (1 - sink), t + i, 1); E.burst(t, Math.floor(t / .2) * .2, { n: 2, seed: i * 31 + Math.floor(t / .2), pos: V(X0, .3, z), dir: UP, spread: .3, speed: 4, grav: 2, life: .7, s0: .8, s1: .2, col: pl.hot, col2: pl.main, kind: 'flash', frames: 1, a: .5 * (1 - sink) }) }
          const lift = t > 2.75 ? eo(clamp((t - 2.75 - i * .04) / .35)) * 1.8 : 0; const gp = V(X0 - .25 - lift * .3, h * .62 + lift, z);
          const flare = i === 4 ? 1 + 1.5 * Math.exp(-Math.max(0, t - 2.2) * 6) * (t > 2.2 ? 1 : 0) : 1;
          if (!crack || t < 2.2) { if (t < 2.85 + i * .04) glyph(ch, { st, pos: gp, R: V(0, 0, 1), U: UP, size: 1.15 * Math.min(1, up * 1.2), a: flare, mode: st === 'A' ? 'stone' : undefined }); else glyph(ch, { st, pos: gp, R: V(0, 0, 1), U: UP, size: 1.15, a: 1, sh: { age: t - 2.85 - i * .04, seed: 300 + i, speed: 3, life: .9 } }) }
          else { glyph(ch, { st, pos: gp, R: V(0, 0, 1), U: UP, size: 1.15, a: 1.4, sh: { age: t - 2.2, seed: 320, speed: 5, life: 1.1 } }); if (st === 'A') E.rockBurst(t, 2.2, { n: 10, seed: 321, pos: V(X0, 1.2, z), speed: 4, up: 5, size: .35, life: 1.5, glow: pl.main }) }
          if (t < 1.6) E.rockBurst(t, 1.1 + i * .03, { n: 2, seed: 340 + i, pos: V(X0, 0, z), speed: 2, up: 5, size: .2, life: .9, glow: pl.main }) } });
      impact(t, 1.1, V(X0, .5, 0), st, .9, 350, { radius: 3.5 });
      if (t > 2.2) { const hp = V(X0 + .5, 2.4, 1.1); E.crunch(t, 2.2, hp, st, .9, 360, V(1, 0, 0)); shatterFX(t, 2.2, hp, st, .8, 361); if (t < 3.3) { E.P.star.add(V(ex, 4.6, .4), .7, pl.core, 1, Math.floor(t * 18) % 16); E.addParts(1) } }
      [2.85].forEach(h => E.burst(t, h, { n: 12, seed: 370, pos: V(X0, 2.4, 0), speed: 3, drag: 2, life: .8, s0: .5, s1: .1, col: pl.hot, col2: pl.main, kind: st === 'B' ? 'wisp' : 'ember', frames: st === 'B' ? 1 : 0, a: 1 }));
    }, budget: 'שיא ~520 קוביות אותיות, 7 עמודים, ~45 חלקיקים. הקיר חי 6 שניות במשחק' };
  // ---------- MG3 cold burst: the letter "ק" arcs to the area, counter-rotating circles, letter cages lock the enemies, the cages shatter ----------
  HITS.MG3 = [[.7, 1], [2.35, 0]];
  MOVES.MG3 = { L: 3.1, camAt: orbit(V(3.4, 1.8, 0), 15, 7, .6, -.5, 3.1), pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.42, -.3], [.66, 1.05, eo], [1.9, .8], [2.6, .2]]), offhand: kf(t, [[0, .5], [.66, 1.2], [2.2, .5]]), lean: kf(t, [[0, 0], [.66, .25], [1.6, .05]]), crouch: .2 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.4, 0, 0); const ens = [V(3.6, 0, -2), V(4.9, 0, 1.4), V(6.3, 0, -.5)];
      const fr = sm(1.25, 1.35, t) * (t < 2.35 ? 1 : 0); ens.forEach((p, i) => E.enemy(i, p, -Math.PI / 2, 0, t < 2.35 ? -kf(t, [[.7, 0], [.8, .15, eo], [1, .1]]) : -kf(t, [[2.35, .1], [2.5, .5, eo], [3, .2]])));
      const at = tt => { const k = clamp((tt - .42) / .28); const p = mg.orb.clone().lerp(C0.clone().add(V(0, 1.5, 0)), eo(k)); p.y += Math.sin(Math.PI * k) * 2.5; return p };
      if (win(t, .42, .7)) { bolt(t, at(t), at(t + .01).sub(at(t)), st, 'ק', 1.1, 3); boltTrail(t, .15, at, st) }
      if (st === 'B') { // B ink pool: the seal lands, the ground turns into a black pool, a spiral of letters drags the enemies down to the waist, then ink pillars erupt
        impact(t, .7, C0.clone().add(V(0, .6, 0)), st, 1.1, 400, { radius: 3 });
        const ca = sm(.7, .9, t) * (1 - sm(2.6, 3.05, t));
        if (ca > 0) { circle({ st, c: C0.clone().add(V(0, .06, 0)), r: 4.4, design: 'seal', t: -t * 1.3, a: ca, prog: sm(.7, 1.05, t), text: 'תהוםתהום' }); E.sphere(C0.clone().add(V(0, -.2, 0)), 4.2 * sm(.7, 1, t), pl.dark, .85 * ca, 1, 0, t, .02) }
        const sink = sm(.9, 1.5, t) * (1 - sm(2.35, 2.6, t));
        ens.forEach((p, i) => E.enemy(i, p.clone().add(V(0, -1.7 * sink, 0)), -Math.PI / 2, 0, t > 2.35 ? -kf(t, [[2.35, 0], [2.5, .5, eo], [3, .2]]) : Math.sin(t * 9 + i) * .08 * sink));
        if (t > .85 && t < 2.6) for (let j = 0; j < 30; j++) { const u = ((j / 30) + t * .45) % 1, an = u * 14 + j * .3, rr = lerp(4.2, .3, u); const p = C0.clone().add(V(Math.cos(an) * rr, .08 + (1 - u) * .1, Math.sin(an) * rr));
          glyph('קורתהום'[j % 7], { st, pos: p, R: V(-Math.sin(an), 0, Math.cos(an)), U: V(Math.cos(an), 0, Math.sin(an)).multiplyScalar(-1).add(V(0, .5, 0)).normalize(), size: .55, a: ca * (1 - u * .6) }) }
        ens.forEach((p, i) => { if (t > 1.2 && t < 2.35) { E.P.ink.add(p.clone().add(V(0, .4, 0)), 1.4, pl.dark, .8 * sink, Math.floor(t * 12 + i) % 8); E.addParts(1) }
          const pk = clamp((t - 2.35) / .55); if (pk > 0 && pk < 1) { E.beam(V(p.x, 0, p.z), V(p.x, 5 * eo(clamp(pk * 3)), p.z), 1.4, pl.dark, (1 - pk) * .9, t + i, .6); E.beam(V(p.x, 0, p.z), V(p.x, 5 * eo(clamp(pk * 3)), p.z), .3, pl.hot, (1 - pk), t + i, 0) }
          shatterFX(t, 2.35, p.clone().add(V(0, 1.5, 0)), st, .9, 440 + i * 5); E.crunch(t, 2.36, p.clone().add(V(0, 1.5, 0)), st, .7, 450 + i) });
        E.post.sat = Math.min(E.post.sat, 1 - .45 * sink);
        return }
      if (st === 'C') { // C ice crown: the bolt lands, letters fall from the sky and stack into icicle spires around each enemy, the spires burst outward
        impact(t, .7, C0.clone().add(V(0, .6, 0)), st, 1.1, 400, { radius: 3 });
        const ca = sm(.7, .9, t) * (1 - sm(2.6, 3.05, t));
        if (ca > 0) { circle({ st, c: C0.clone().add(V(0, .06, 0)), r: 4.2, design: 'penta', t, a: ca, prog: sm(.7, 1.05, t), text: 'קרחקרחקרח' }); circle({ st, c: C0.clone().add(V(0, 6.5, 0)), N: V(0, -1, 0), r: 3, design: 'square', t: -t, a: ca * .9, prog: sm(.75, 1.1, t), text: 'קור' }) }
        ens.forEach((p, i) => E.enemy(i, p, -Math.PI / 2, 0, t < 2.35 ? -kf(t, [[.7, 0], [.8, .15, eo], [1, .1]]) : -kf(t, [[2.35, .1], [2.5, .5, eo], [3, .2]])));
        ens.forEach((p, i) => { for (let s = 0; s < 5; s++) { const an = s / 5 * TAU + i, rad = V(Math.cos(an), 0, Math.sin(an)), base = p.clone().addScaledVector(rad, 1.15);
            for (let j = 0; j < 4; j++) { const t0 = .85 + i * .1 + s * .04 + j * .07, k = clamp((t - t0) / .35); if (k <= 0) continue; const y = lerp(7, .4 + j * .75, ei(k)), sz = .75 - j * .13;
              const o = { st, pos: base.clone().add(V(0, y, 0)).addScaledVector(rad, -j * .12), R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: sz, a: 1, plate: false };
              if (t < 2.35) glyph('קרחק'[j], o); else glyph('קרחק'[j], { ...o, sh: { age: t - 2.35, seed: 470 + i * 40 + s * 5 + j, speed: 5, life: .8, from: p.clone().add(V(0, 1, 0)) } }) }
            if (t > 1.2 && t < 2.35) E.beam(base, base.clone().add(V(0, 3.1, 0)).addScaledVector(rad, -.4), .25, pl.main, .5 * sm(1.2, 1.5, t), t + s, 0) }
          if (t > 1.3 && t < 2.35) { E.P.star.add(p.clone().add(V(0, 4.2, 0)), .6, pl.core, 1, 7); E.addParts(1) }
          shatterFX(t, 2.35, p.clone().add(V(0, 1.6, 0)), st, 1, 440 + i * 5); E.crunch(t, 2.36, p.clone().add(V(0, 1.6, 0)), st, .8, 450 + i) });
        const fr = sm(1.25, 1.4, t) * (t < 2.35 ? 1 : 0); E.post.sat = Math.min(E.post.sat, 1 - .3 * fr);
        return }
      impact(t, .7, C0.clone().add(V(0, .6, 0)), st, 1.4, 400, { radius: 3.6, mark: 'ק' });
      const ca = sm(.7, .9, t) * (1 - sm(2.6, 3.05, t)); if (ca > 0) { circle({ st, c: C0.clone().add(V(0, .06 + .4 * sm(.7, 1, t), 0)), r: 4.6, design: design(st), t, a: ca, prog: sm(.7, 1.05, t), rise: sm(.7, 1.2, t) * .5, text: 'קורקורקור' });
        circle({ st, c: C0.clone().add(V(0, 3.6, 0)), N: V(0, -1, 0), r: 2.4, design: 'seal', t: -t * 1.4, a: ca * .9, prog: sm(.85, 1.2, t), text: 'קור' }) }
      // the letter cage: 3 tablets orbit each enemy, close in and lock
      ens.forEach((p, i) => { const c = p.clone().add(V(0, 2.1, 0)); const k = sm(.85, 1.3, t); if (t < .85 || t > 3) return;
        [...'קור'].forEach((ch, j) => { const an = j / 3 * TAU + (1 - k) * 4 + i; const rr = lerp(3, 1.1, k); const rad = V(Math.cos(an), 0, Math.sin(an));
          const o = { st, pos: c.clone().addScaledVector(rad, rr).add(V(0, (j - 1) * .5 * (1 - k), 0)), R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: 1.1, a: 1 + .4 * fr * Math.sin(t * 9 + j), plate: st === 'A' };
          if (t < 2.35) glyph(ch, o); else glyph(ch, { ...o, plate: false, sh: { age: t - 2.35, seed: 420 + i * 10 + j, speed: 4.5, life: .8 } }) });
        if (fr > 0) { if (st === 'B') E.sphere(c, 1.7, pl.dark, .5 * fr, 1, 0, t, 1.2); E.sphere(c, 1.9, pl.main, .14 * fr, 0, 0, t, 1.2); E.P.star.add(c.clone().add(V(0, 2.2, 0)), .6, pl.core, fr, 7); E.addParts(1) }
        shatterFX(t, 2.35, c, st, .9, 440 + i * 5); E.crunch(t, 2.36, c, st, .7, 450 + i) });
      E.post.sat = Math.min(E.post.sat, 1 - .25 * fr);
    }, budget: 'שיא ~600 קוביות אותיות (2 מעגלים + 9 לוחות), 3 כיפות, ~50 חלקיקים' };
  // ---------- MG4 collapse: letters spiral in to a shell around the mage, the shell bursts outward as projectiles, a direct hit, letters fall and shatter ----------
  HITS.MG4 = [[1.4, 1], [1.55, 0], [2.4, 0]];
  MOVES.MG4 = { L: 3.4, camAt: orbit(V(-2.2, 2.2, 0), 16, 7, -.9, .7, 3.4), pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.3, .9], [1.3, 1.1], [1.4, -.2, eo], [2.4, -.1], [3, 0]]), point: kf(t, [[0, .1], [1.3, 0], [1.4, .3, eo], [3, .1]]), offhand: kf(t, [[0, .5], [1.3, 1.4], [1.4, .3, eo], [3, .5]]), crouch: kf(t, [[0, .1], [1.3, .3], [1.4, .05, eo], [2.4, .1]]) }) },
    fx(t, st) {
      const pl = PALf(st); const c = MH.clone().add(V(0, 2.2, 0)); const ens = [V(-1.5, 0, .4), V(-7, 0, 2.6), V(-1.6, 0, -3.6), V(-7.4, 0, -2.4)];
      const push = t > 1.4 ? kf(t, [[1.4, 0], [1.8, 2.6, eo]]) : 0;
      ens.slice(0, 3).forEach((p, i) => { const d = p.clone().sub(MH).setY(0).normalize(); E.enemy(i, p.clone().addScaledVector(d, push * (i ? .7 : 1)), Math.atan2(-d.x, -d.z), t > 1.4 ? -kf(t, [[1.4, 0], [1.6, .5, eo], [2.6, .2]]) : 0) });
      if (st === 'B') { // B abyss vortex: three spiral arms of letters whirl in flat around her and a black core grows, then the vortex flips: a dark dome bursts out and the arms fling outward along the floor
        circle({ st, c: MH.clone().add(V(0, .06, 0)), r: 3.4, design: 'seal', t: -t * (1 + 3 * sm(.3, 1.4, t)), a: 1 - sm(2.8, 3.3, t), prog: sm(0, .8, t), text: 'תהוםתהום' });
        for (let arm = 0; arm < 3; arm++) for (let j = 0; j < 9; j++) { const u = j / 8, ch = 'תהוםכחאשבר'[(j + arm * 3) % 10];
          let rr, an, y, a = 1;
          if (t < 1.4) { const k = sm(.1, 1.3, t); rr = lerp(9, 1.2, k) * (.35 + u * .65); an = arm / 3 * TAU + u * 2.4 - t * (3 + 6 * k); y = .3 + u * .2 + .4 * k * (1 - u); a = sm(.05 + j * .03, .3 + j * .03, t) }
          else { const k = clamp((t - 1.4) / .55); rr = lerp(1.2 * (.35 + u * .65), 8.5 * (.4 + u * .6), eo(k)); an = arm / 3 * TAU + u * 2.4 - 1.4 * 9 - eo(k) * 2; y = .25 + Math.sin(Math.PI * k) * .8 * u }
          const p = MH.clone().add(V(Math.cos(an) * rr, y, Math.sin(an) * rr)); const o = { st, pos: p, R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: .7, a };
          if (t < 2.4) glyph(ch, o); else glyph(ch, { ...o, sh: { age: t - 2.4 - u * .1, seed: 560 + arm * 20 + j, speed: 2.5, life: .8 } }) }
        if (t < 1.4) { const k = sm(.2, 1.35, t); E.sphere(c.clone().setY(1.4), 1.8 * k, pl.dark, k, 1, 0, t, 1); E.post.wob = Math.max(E.post.wob, .6 * k); E.post.sat = Math.min(E.post.sat, 1 - .4 * k); E.post.ctr.copy(E.screenOf(c)) }
        const ak = clamp((t - 1.4) / .7); if (ak > 0 && ak < 1) { E.sphere(MH.clone().setY(.2), lerp(1, 6.5, eo(ak)), pl.dark, (1 - ak) * .45, 1, 0, t, .55); E.ring(V(MH.x, .1, MH.z), lerp(1, 8.8, eo(ak)), pl.hot, (1 - ak) * .45, .05) }
        impact(t, 1.4, MH.clone().add(V(0, .5, 0)), st, 1.2, 520, { radius: 3 });
        const hp = ens[0].clone().add(V(.2, 2.5, 0)); E.crunch(t, 1.55, hp, st, 1.1, 530); shatterFX(t, 1.55, hp, st, 1, 531);
        return }
      if (st === 'C') { // C crown of verses: four columns of letters rise around her with the circle lifting to her head, then the columns topple outward like burning trees and a pillar of fire goes up
        circle({ st, c: MH.clone().add(V(0, .06 + 3.4 * sm(.3, 1.3, t) * (1 - sm(1.4, 1.6, t)), 0)), r: 2.6, design: 'square', t: t * (1 + 2 * sm(.3, 1.4, t)), a: 1 - sm(2.8, 3.3, t), prog: sm(0, .8, t), text: 'כתרכתר' });
        const COL = ['אור', 'כח', 'אש', 'ברק'];
        for (let q = 0; q < 4; q++) { const an = q / 4 * TAU + .4 + t * .3 * (t < 1.4 ? 1 : 0), rad = V(Math.cos(an), 0, Math.sin(an)), base = MH.clone().addScaledVector(rad, 2.2);
          const fall = t > 1.4 ? eo(clamp((t - 1.4 - q * .03) / .45)) * Math.PI / 2 * .98 : 0; const txt = [...(COL[q] + COL[(q + 1) % 4])];
          txt.forEach((ch, j) => { const up = sm(.15 + j * .08 + q * .04, .5 + j * .08 + q * .04, t); const h = .6 + j * .8; const p = base.clone().addScaledVector(rad, Math.sin(fall) * h).add(V(0, Math.cos(fall) * h * up, 0));
            const o = { st, pos: p, R: V(-Math.sin(an), 0, Math.cos(an)), U: UP.clone().multiplyScalar(Math.cos(fall)).addScaledVector(rad, Math.sin(fall)), size: .75, a: up * (1 + (t > 1.4 && t < 1.8 ? 1 : 0)) };
            if (t < 2.4) glyph(ch, o); else glyph(ch, { ...o, sh: { age: t - 2.4 - j * .02, seed: 580 + q * 20 + j, speed: 2.5, life: .8 } }) });
          if (t < 1.4) E.beam(base, base.clone().add(V(0, 5.5 * sm(.2, 1.1, t), 0)), .5, pl.main, .35, t + q, 1);
          if (t > 1.85 && t < 2.6) { E.P.flash.add(base.clone().addScaledVector(rad, 3.5).setY(.3), 1.6, pl.hot, .7 * (1 - sm(2.2, 2.6, t)), Math.floor(t * 20) % 6); E.addParts(1) } }
        const kp = clamp((t - 1.4) / .8); if (kp > 0 && kp < 1) { E.pillar(V(MH.x, 0, MH.z), 1.6, 11 * eo(clamp(kp * 3)), pl.main, (1 - kp) * .25); E.pillar(V(MH.x, 0, MH.z), .45, 12 * eo(clamp(kp * 3)), pl.hot, (1 - kp) * .4) }
        impact(t, 1.4, MH.clone().add(V(0, .5, 0)), st, 1.2, 520, { radius: 3 });
        const hp = ens[0].clone().add(V(.2, 2.5, 0)); E.crunch(t, 1.55, hp, st, 1.1, 530); shatterFX(t, 1.55, hp, st, 1, 531);
        if (t > 2.4) for (let i = 0; i < 4; i++) shatterFX(t, 2.4 + i * .03, MH.clone().add(V(Math.cos(i / 4 * TAU + .4) * 6, .5, Math.sin(i / 4 * TAU + .4) * 6)), st, .5, 540 + i * 3);
        return }
      circle({ st, c: MH.clone().add(V(0, .06, 0)), r: 3.2, design: design(st), t: t * (1 + 2 * sm(.3, 1.4, t)), a: 1 - sm(2.8, 3.3, t), prog: sm(0, .8, t), rise: t < 1.4 ? .6 * sm(.3, 1.3, t) : .6 * (1 - sm(1.4, 1.6, t)), text: 'כחכחכחכח' });
      const n = 18, txt = 'אורכחאשברקתהאורכחאש';
      for (let i = 0; i < n; i++) { const g = i * 2.399, el = Math.acos(1 - 2 * (i + .5) / n); const dir = V(Math.sin(el) * Math.cos(g + t * .8), Math.cos(el), Math.sin(el) * Math.sin(g + t * .8)); const [R1, U1] = basis(dir);
        if (t < 1.4) { const k = sm(.1 + i * .02, .9 + i * .02, t); const rr = lerp(10, 2, eo(k)); glyph(txt[i], { st, pos: c.clone().addScaledVector(dir, rr), R: R1, U: U1, size: .7, a: k }) }
        else if (t < 2.4) { const k = clamp((t - 1.4) / .5); const rr = lerp(2, 8.5, eo(k)); const p = c.clone().addScaledVector(dir, rr); p.y = Math.max(.4, p.y - (t - 1.9) * (t > 1.9 ? 6 : 0)); glyph(txt[i], { st, pos: p, R: R1, U: U1, size: .8, a: 1 }); if (k < 1 && i % 3 === 0) boltTrail(t, .08, tt => c.clone().addScaledVector(dir, lerp(2, 8.5, eo(clamp((tt - 1.4) / .5)))), st, .6) }
        else { const p0 = c.clone().addScaledVector(dir, 8.5); p0.y = .4; glyph(txt[i], { st, pos: p0, R: R1, U: U1, size: .8, a: 1, sh: { age: t - 2.4 - (i % 4) * .03, seed: 500 + i, speed: 2.5, life: .8 } }) } }
      if (t < 1.4) { const k = sm(.2, 1.35, t); if (st === 'B') E.sphere(c, 1.6 * k, pl.dark, k, 1, 0, t, 1); E.sphere(c, 2.2, pl.main, .14 * k, 0, 0, t, 1); E.post.wob = Math.max(E.post.wob, .5 * k); E.post.ctr.copy(E.screenOf(c)) }
      impact(t, 1.4, MH.clone().add(V(0, .5, 0)), st, 1.6, 520, { radius: 3.4, mark: 'כ' });
      const ak = clamp((t - 1.4) / .6); if (ak > 0 && ak < 1) { for (let i = 0; i < 2; i++) E.ring(V(MH.x, .5 + i * 1.2, MH.z), lerp(1, 8.5, eo(ak)), i ? pl.main : pl.hot, (1 - ak) * (1 - ak) * .9, .05); E.sphere(c, lerp(1, 8, eo(ak)), pl.main, (1 - ak) * .22, 0, 0, t, .45) }
      const hp = ens[0].clone().add(V(.2, 2.5, 0)); E.crunch(t, 1.55, hp, st, 1.1, 530); shatterFX(t, 1.55, hp, st, 1, 531);
      if (t > 2.4) for (let i = 0; i < 6; i++) shatterFX(t, 2.4 + (i % 4) * .03, MH.clone().add(V(Math.cos(i) * 7, .5, Math.sin(i) * 7)), st, .5, 540 + i * 3);
    }, budget: 'שיא ~450 קוביות אותיות, מעגל אחד, 2 טבעות, ~50 חלקיקים. במשחק: מחזיקים את הכפתור' };
  // ---------- MG5 blink: a circle under her feet, she breaks into a stream of letters, they fly 14 studs and rebuild her inside a second circle ----------
  HITS.MG5 = [[.62, 0]];
  MOVES.MG5 = { L: 2.3, noWind: true, camAt: orbit(V(-1, 2, 0), 15.5, 5, .5, -.4, 2.3), pose(t) { const gone = t > .38 && t < .62; return { ...castPose(t, { pos: t < .5 ? V(3.4, 0, 0) : V(-6.6, 0, 0), point: .2, offhand: kf(t, [[0, .5], [.3, 1], [.62, .8], [1.3, .5]]), crouch: kf(t, [[0, .1], [.3, .35], [.62, .45], [1.1, .12]]) }), pos: gone ? V(0, -50, 0) : (t < .5 ? V(3.4, 0, 0) : V(-6.6, 0, 0)) } },
    fx(t, st) {
      const pl = PALf(st); E.enemy(0, V(6.4 + kf(t, [[0, 0], [.4, .4], [1.2, -.6]]), 0, 0), -Math.PI / 2, 0, 0);
      const a0 = V(3.4, 1.6, 0), a1 = V(-6.6, 1.6, 0);
      if (st === 'B') { // B ink door: a standing circle opens as a portal, she steps in and is swallowed, a chain of letters runs under the floor, a second door opens far away and she steps out
        const door = (x, t0, t1, sgn) => { const k = sm(t0, t0 + .15, t) * (1 - sm(t1, t1 + .3, t)); if (k <= 0) return; const c = V(x, 1.7, 0);
          circle({ st, c, N: V(sgn * .4, 0, 1).normalize(), r: 1.5 * k, design: 'seal', t: t * 4 * sgn, a: k, prog: sm(t0, t0 + .2, t), text: 'שער', noDisc: true }); E.sphere(c, 1.3 * k, pl.dark, .95 * k, 1, 0, t, .15) };
        door(a0.x - .6, .1, .45, -1); door(a1.x + .6, .45, .75, 1);
        if (t > .2 && t < .45) { const k = sm(.2, .4, t); E.post.sat = Math.min(E.post.sat, 1 - .4 * k); E.post.wob = Math.max(E.post.wob, .4 * k); E.post.ctr.copy(E.screenOf(a0)) }
        const txt = 'שערחשךכחאור';
        for (let i = 0; i < 11; i++) { const s0 = .36 + i * .012; const k = clamp((t - s0) / .22); if (k <= 0 || k >= 1) continue; const x = lerp(a0.x - .6, a1.x + .6, ei(k));
          const p = V(x, .12 + Math.abs(Math.sin(k * Math.PI * 3 + i)) * .3, ((i * 5) % 7 - 3) * .18); glyph(txt[i], { st, pos: p, R: FL[0], U: FL[1], size: .7, a: 1, d: .04 });
          if (i % 2 === 0) { E.P.ink.add(p.clone().add(V(0, .3, 0)), 1, pl.dark, .7, Math.floor(t * 14 + i) % 8); E.addParts(1) } }
        if (t > .36 && t < .65) E.beam(V(a0.x - .6, .1, 0), V(lerp(a0.x - .6, a1.x + .6, ei(clamp((t - .36) / .22))), .1, 0), .5, pl.dark, .8, t, .3);
        impact(t, .62, a1.clone().setY(.5), st, .5, 620, { radius: 1.8 });
        return }
      if (st === 'C') { // C starfall: she goes up as a column of light into a sky circle, then falls as a comet of letters onto the far spot
        circle({ st, c: V(3.4, .06, 0), r: 1.8, design: 'square', t: t * 3, a: 1 - sm(.6, 1, t), prog: sm(0, .3, t), text: 'אור' });
        circle({ st, c: V(-1.6, 5.6, 0), N: V(0, -1, 0), r: 2.4, design: 'penta', t: -t * 2, a: sm(.25, .4, t) * (1 - sm(.7, 1, t)), prog: sm(.25, .45, t), text: 'כוכב' });
        circle({ st, c: V(-6.6, .06, 0), r: 1.9, design: 'square', t: -t * 3, a: 1 - sm(1.8, 2.25, t), prog: sm(.55, .7, t), text: 'אור' });
        const kp = clamp((t - .32) / .4); if (kp > 0 && kp < 1) { E.pillar(V(3.4, 0, 0), .8, 9 * eo(clamp(kp * 3)), pl.main, (1 - kp) * .35); E.pillar(V(3.4, 0, 0), .25, 10 * eo(clamp(kp * 3)), pl.hot, (1 - kp) * .5) }
        const txt = 'כוכבאוראש';
        for (let i = 0; i < 9; i++) { const k1 = clamp((t - .34 - i * .01) / .1); if (t < .34 || t > .64) continue;
          let p; if (t < .46) p = V(3.4 + Math.cos(i) * .3, lerp(1, 5.6, k1), Math.sin(i) * .3); else { const k = clamp((t - .46) / .16); p = V(-1.6, 5.6, 0).lerp(V(-6.6, 1.2, 0), ei(k)).add(V(i * .25 * (1 - k), i * .3 * (1 - k), ((i % 3) - 1) * .25)) }
          glyph(txt[i], { st, pos: p, R: V(0, 0, 1), U: UP, size: .6, a: 1 }) }
        const at = tt => V(-1.6, 5.6, 0).lerp(V(-6.6, 1.2, 0), ei(clamp((tt - .46) / .16)));
        if (win(t, .46, .62)) { boltTrail(t, .14, at, st, 1); E.P.flash.add(at(t), 1.4, pl.hot, .8, 0); E.addParts(1) }
        impact(t, .62, a1.clone().setY(.5), st, .8, 620, { radius: 2.4 });
        return }
      circle({ st, c: V(3.4, .06, 0), r: 1.9, design: design(st), t: t * 3, a: (1 - sm(1, 1.4, t)) * (t < 1 ? 1 : 0) + (t >= 1 ? 0 : 0), prog: sm(0, .35, t), rise: .8 * sm(.2, .4, t), text: 'אור', sh: t > 1 ? { age: t - 1, seed: 600, speed: 2.5, life: .8 } : null });
      if (t > 1) circle({ st, c: V(3.4, .06, 0), r: 1.9, design: design(st), t: 3, a: 1, prog: 1, rise: .8, text: 'אור', sh: { age: t - 1, seed: 600, speed: 2.5, life: .8 } });
      circle({ st, c: V(-6.6, .06, 0), r: 1.9, design: design(st), t: -t * 3, a: 1 - sm(1.8, 2.25, t), prog: sm(.5, .66, t), rise: .8 * (1 - sm(.62, 1.1, t)), text: 'אור' });
      const txt = 'אורכחאשברקתהי';
      for (let i = 0; i < 13; i++) { const s0 = .36 + i * .008, s1 = .58 + i * .004; if (t < s0 - .05 || t > s1 + .06) continue; const k = clamp((t - s0) / (s1 - s0)); const off = V(0, (i % 5) * .45 - .2, ((i * 7) % 5 - 2) * .25);
        const p = a0.clone().add(off).lerp(a1.clone().add(off), ei(k) * .6 + k * .4); p.y += Math.sin(Math.PI * k) * (1 + (i % 3) * .6); glyph(txt[i], { st, pos: p, R: V(0, 0, 1), U: UP, size: .55, a: 1 }); if (i % 3 === 0 && k > 0 && k < 1) boltTrail(t, .07, tt => { const kk = clamp((tt - s0) / (s1 - s0)); const q = a0.clone().add(off).lerp(a1.clone().add(off), ei(kk) * .6 + kk * .4); q.y += Math.sin(Math.PI * kk) * (1 + (i % 3) * .6); return q }, st, .7) }
      shatterFX(t, .4, a0, st, .8, 610); impact(t, .62, a1.clone().setY(.5), st, .6, 620, { radius: 2.2 });
      E.post.blur = Math.max(E.post.blur, t > .38 && t < .62 ? .05 : 0);
    }, budget: 'שיא ~380 קוביות אותיות, 2 מעגלים, ~25 חלקיקים' };
  // ---------- MG6 arcane missiles: three letters orbit the staff, home in on curved paths, brand the target, then link and detonate ----------
  HITS.MG6 = [[.95, 0], [1.1, 0], [1.25, 0], [1.75, 1]];
  MOVES.MG6 = { L: 2.8, camAt: orbit(V(.6, 2.2, 0), 14, 5, -.3, .55, 2.8), pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.35, -.1], [.55, 1, eo], [1.6, .9], [2.3, .2]]), offhand: kf(t, [[0, .5], [.55, 1.2], [1.9, .5]]), lean: kf(t, [[0, .02], [.55, .2], [1.8, .04]]), crouch: .15 }) },
    fx(t, st) {
      const pl = PALf(st); const ep = V(4.6, 0, 0); E.enemy(0, ep, -Math.PI / 2, 0, -kf(t, [[.95, 0], [1, .12], [1.1, 0], [1.15, .14], [1.25, 0], [1.3, .1], [1.75, .1], [1.85, .5, eo], [2.6, .05]]));
      const chs = 'אשת';
      if (st === 'B') { // B chain hooks: three hook letters fire straight out on dark chains, bite in one after another, then she yanks: the chains snap tight, pull the target and it detonates
        HITS.MG6.slice(0, 3).forEach(([h], i) => { const t0 = .6 + i * .12; const tgt = ep.clone().add(V(-.6, 1.6 + i * .6, (i - 1) * .5));
          const k = clamp((t - t0) / (h - t0)), src = mg.orb.clone().add(V(0, (i - 1) * .3, 0)); const tip = src.clone().lerp(tgt, eo(k));
          const sag = (t < 1.6 ? .6 : .6 * (1 - sm(1.6, 1.72, t))) * Math.min(1, k);
          if (t > t0 && t < 1.95) { const N = 8; for (let j = 0; j < N; j++) { const u0 = j / N, u1 = (j + 1) / N; const pa = src.clone().lerp(tip, u0).add(V(0, -Math.sin(Math.PI * u0) * sag, 0)), pb = src.clone().lerp(tip, u1).add(V(0, -Math.sin(Math.PI * u1) * sag, 0));
              E.beam(pa, pb, .2, pl.dark, .9, t + j, .1); E.beam(pa, pb, .1, pl.main, t > 1.6 ? 1.6 : .9, t + j, 0) }
            glyph(chs[i], { st, pos: tip, R: V(0, 0, 1), U: UP, size: .75, a: 1.2 + (t > 1.6 ? .8 : 0) }) }
          E.crunch(t, h, tgt, st, .5, 660 + i, V(-1, 0, 0)); shatterFX(t, h, tgt, st, .4, 670 + i * 3);
          if (t >= 1.95) glyph(chs[i], { st, pos: tgt, R: V(0, 0, 1), U: UP, size: .75, a: 1.2, sh: { age: t - 1.95, seed: 650 + i, speed: 5, life: .9 } }) });
        if (t > 1.6 && t < 1.95) { const k = sm(1.6, 1.75, t); E.post.sat = Math.min(E.post.sat, 1 - .45 * k); E.post.ca = Math.max(E.post.ca, .2 * k) }
        circle({ st, c: mg.orb.clone().add(V(.3, 0, 0)), N: V(1, 0, 0), r: 1.1, design: 'seal', t: t * 3, a: sm(.4, .6, t) * (1 - sm(1.8, 2.1, t)), prog: sm(.4, .7, t), text: 'וו', noDisc: true });
        impact(t, 1.75, ep.clone().add(V(-.6, 2.4, 0)), st, 1, 680, { radius: 2.2, normal: V(-1, 0, 0) });
        return }
      if (st === 'C') { // C falling verses: three words write themselves in the sky above the target, dive down one after another, then a circle under the target erupts in a column of fire
        circle({ st, c: ep.clone().add(V(0, 7, 0)), N: V(0, -1, 0), r: 2.6, design: 'square', t: -t * 1.5, a: sm(.35, .6, t) * (1 - sm(1.3, 1.6, t)), prog: sm(.35, .7, t), text: 'אשתאשת' });
        const W = ['אש', 'אור', 'כח'];
        HITS.MG6.slice(0, 3).forEach(([h], i) => { const t0 = h - .2; const top = ep.clone().add(V(-.4, 6.2 - i * .2, (i - 1) * 1.6)), tgt = ep.clone().add(V(-.6, 2.4, (i - 1) * .4));
          if (t > .45 + i * .08 && t < t0) word(W[i], { st, pos: top, R: V(0, 0, -1), U: UP, size: .75, prog: sm(.45 + i * .08, .7 + i * .08, t), a: 1 });
          const at = tt => top.clone().lerp(tgt, ei(clamp((tt - t0) / .2)));
          if (win(t, t0, h)) { word(W[i], { st, pos: at(t), R: V(0, 0, -1), U: UP, size: .75, a: 1.3 }); boltTrail(t, .12, at, st, 1) }
          if (t >= h && t < 1.75) glyph(W[i][0], { st, pos: tgt.clone().add(V(0, i * .5 - .5, 0)), R: V(0, 0, 1), U: UP, size: .6, a: 1 });
          E.crunch(t, h, tgt, st, .5, 660 + i, V(-1, 0, 0)); shatterFX(t, h, tgt, st, .4, 670 + i * 3) });
        circle({ st, c: ep.clone().setY(.06), r: 2.2, design: 'penta', t: t * 2, a: sm(1.3, 1.5, t) * (1 - sm(2.2, 2.6, t)), prog: sm(1.3, 1.65, t), text: 'אשאש', sh: t >= 1.75 ? { age: t - 1.75, seed: 690, speed: 3, life: .9 } : null });
        const kp = clamp((t - 1.75) / .6); if (kp > 0 && kp < 1) { E.pillar(V(ep.x, 0, ep.z), 1.2, 9 * eo(clamp(kp * 3)), pl.main, (1 - kp) * .15); E.pillar(V(ep.x, 0, ep.z), .35, 10 * eo(clamp(kp * 3)), pl.hot, (1 - kp) * .35) }
        impact(t, 1.75, ep.clone().add(V(-.6, 2.4, 0)), st, .6, 680, { radius: 2, normal: V(-1, 0, 0) });
        return }
      HITS.MG6.slice(0, 3).forEach(([h], i) => { const t0 = .55 + i * .1, side = (i - 1) * 3.2; const tgt = ep.clone().add(V(-.6, 2.2 + i * .55, (i - 1) * .55));
        if (t < t0) { const k = sm(.05, .45, t); const an = t * 4 + i * TAU / 3; glyph(chs[i], { st, pos: mg.orb.clone().add(V(Math.cos(an) * .9, Math.sin(an) * .9, 0).multiplyScalar(k)), R: V(0, 0, 1), U: UP, size: .6 * k, a: k }) }
        const at = tt => { const k = clamp((tt - t0) / (h - t0)); const p0 = mg.orb.clone(); const ctrl = MH.clone().add(V(3.5, 4.5 + i, side)); return p0.clone().multiplyScalar((1 - k) * (1 - k)).add(ctrl.multiplyScalar(2 * k * (1 - k))).add(tgt.clone().multiplyScalar(k * k)) };
        if (win(t, t0, h)) { bolt(t, at(t), at(t + .01).sub(at(t)), st, chs[i], .8, i); boltTrail(t, .2, at, st) }
        if (t >= h && t < 1.75) glyph(chs[i], { st, pos: tgt, R: V(0, 0, 1), U: UP, size: .75, a: 1 + .5 * Math.sin((t - h) * 30) });
        if (t >= 1.75) glyph(chs[i], { st, pos: tgt, R: V(0, 0, 1), U: UP, size: .75, a: 1.2, sh: { age: t - 1.75, seed: 650 + i, speed: 5, life: .9 } });
        E.crunch(t, h, tgt, st, .5, 660 + i, V(-1, 0, 0)); shatterFX(t, h, tgt, st, .4, 670 + i * 3);
        if (t > 1.3 && t < 1.8) { const nx = ep.clone().add(V(-.6, 2.2 + ((i + 1) % 3) * .55, (((i + 1) % 3) - 1) * .55)); E.beam(tgt, nx, .5, pl.hot, sm(1.3, 1.45, t), t + i, 1) } });
      if (t > .55 && t < .75) E.ring(mg.orb, lerp(.3, 1.6, eo((t - .55) / .2)), pl.hot, 1 - (t - .55) / .2, .12, E.heroFwd());
      circle({ st, c: ep.clone().add(V(-.7, 2.75, 0)), N: V(-1, 0, 0), r: 1.6, design: design(st), t: t * 2, a: sm(1.3, 1.5, t) * (1 - sm(1.75, 1.95, t)), prog: sm(1.3, 1.6, t), text: 'אשת' });
      impact(t, 1.75, ep.clone().add(V(-.6, 2.6, 0)), st, 1, 680, { radius: 2.4, normal: V(-1, 0, 0) });
    }, budget: 'שיא ~300 קוביות אותיות, 3 טילים עם שובל, מעגל אחד' };
  // ---------- MG7 gravity well: a circle opens in the sky, a helix of letters pulls them in, the sky circle slams down ----------
  HITS.MG7 = [[.75, 0], [3.0, 1]];
  MOVES.MG7 = { L: 3.7, camAt: orbit(V(3, 2.6, 0), 16, 6, -.6, .7, 3.7), pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.45, -.2], [.72, 1.05, eo], [2.6, .9], [2.85, 1.3], [3.0, .7, eo], [3.6, .2]]), offhand: kf(t, [[0, .5], [.72, 1.3], [2.8, 1.5], [3, .5]]), lean: .1, crouch: .18 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.4, 0, 0); const pull = sm(.8, 2.4, t); const ens = [V(1, 0, -3.2), V(7.8, 0, -2.4), V(4.6, 0, 3.8)];
      ens.forEach((p, i) => { const q = p.clone().lerp(C0, pull * .7); q.y = .4 * pull * (t < 3 ? 1 : 1 - sm(3, 3.15, t)); E.enemy(i, q, Math.atan2(-(C0.x - q.x), -(C0.z - q.z)) + Math.PI, t > .75 ? Math.sin(t * 8 + i) * .12 : 0, t > 3 ? -kf(t, [[3, 0], [3.15, .6, eo], [3.6, .3]]) : .2 * pull) });
      const at = tt => { const k = clamp((tt - .45) / .3); const p = mg.orb.clone().lerp(C0.clone().add(V(0, 5, 0)), eo(k)); return p };
      if (st === 'B') { // B black hole on chains: a black core hangs over the field, a chain of letters hooks every enemy and reels it in, then the core implodes to a point and bursts
        const c = C0.clone().add(V(0, 2.4, 0)), a = sm(.75, .95, t), grow = sm(.8, 2.8, t);
        if (win(t, .45, .75)) { bolt(t, at(t), at(t + .01).sub(at(t)), st, 'כ', 1, 7); boltTrail(t, .14, at, st) }
        circle({ st, c: C0.clone().setY(.06), r: 4, design: 'seal', t: -t * (1 + 2 * grow), a: a * (1 - sm(3.1, 3.5, t)), prog: sm(.8, 1.3, t), text: 'תהוםכח', sh: t >= 3 ? { age: t - 3, seed: 705, speed: 4, life: .9 } : null });
        if (t > .75 && t < 3.0) { const imp = sm(2.75, 3, t); E.sphere(c, (1 + 1.2 * grow) * (1 - imp * .9) + .1 * Math.sin(t * 12), pl.dark, a, 1, 0, t, 1); E.ring(c, (1.6 + 1.4 * grow) * (1 - imp), pl.hot, a * .5, .03, V(0, 1, .3).normalize());
          E.post.wob = Math.max(E.post.wob, .7 * a); E.post.ctr.copy(E.screenOf(c)); E.post.sat = Math.min(E.post.sat, 1 - .45 * a) }
        if (t > .85 && t < 3.0) ens.forEach((p, i) => { const q = p.clone().lerp(C0, pull * .7).add(V(0, 2, 0)); const k = sm(.85 + i * .08, 1.1 + i * .08, t); const tip = c.clone().lerp(q, k); const N = 9;
          for (let j = 0; j < N; j++) { const u0 = j / N, u1 = (j + 1) / N, pa = c.clone().lerp(tip, u0), pb = c.clone().lerp(tip, u1); pa.y -= Math.sin(Math.PI * u0) * .4; pb.y -= Math.sin(Math.PI * u1) * .4; E.beam(pa, pb, .18, pl.dark, .9, t + j + i, .1); E.beam(pa, pb, .08, pl.main, .9, t + j + i, 0);
            if (j % 2 === 1) glyph('כחמשך'[j % 5], { st, pos: pa, R: pb.clone().sub(pa).normalize(), U: UP, size: .45, a: k }) } });
        const ak = clamp((t - 3) / .6); if (ak > 0 && ak < 1) { E.sphere(c, lerp(.3, 5, eo(ak)), pl.dark, (1 - ak) * .3, 1, 0, t, 1); E.ring(V(C0.x, .1, C0.z), lerp(.5, 8, eo(ak)), pl.hot, (1 - ak) * .4, .05) }
        impact(t, .75, c, st, .4, 720, { radius: 1.2 }); impact(t, 3.0, C0.clone().add(V(0, 1.5, 0)), st, .8, 730, { radius: 2.2 });
        return }
      if (st === 'C') { // C verse maelstrom: rings of words fall from the sky and stack into a spinning funnel, the enemies spin up inside it, then the funnel erupts into a column of fire and throws them up
        if (win(t, .45, .75)) { bolt(t, at(t), at(t + .01).sub(at(t)), st, 'כ', 1, 7); boltTrail(t, .14, at, st) }
        const a = sm(.75, .95, t), launch = t > 3 ? kf(t, [[3, 0], [3.25, 3.2, eo], [3.7, 2.2]]) : 0;
        ens.forEach((p, i) => { const an = Math.atan2(p.z - C0.z, p.x - C0.x) + pull * 3 * pull; const rr = p.clone().sub(C0).setY(0).length() * (1 - pull * .7); const q = C0.clone().add(V(Math.cos(an) * rr, .6 * pull + launch * (1 + i * .2), Math.sin(an) * rr));
          E.enemy(i, q, -an + Math.PI / 2 + t * 4 * pull, Math.sin(t * 8 + i) * .2 * pull, t > 3 ? -kf(t, [[3, 0], [3.3, .9, eo]]) : 0) });
        circle({ st, c: C0.clone().setY(.06), r: 4, design: 'square', t: t * (1 + 3 * pull), a: a * (1 - sm(3.2, 3.6, t)), prog: sm(.8, 1.3, t), text: 'סערהסערה', sh: t >= 3 ? { age: t - 3, seed: 706, speed: 5, life: 1 } : null });
        circle({ st, c: C0.clone().setY(7), N: V(0, -1, 0), r: 3.6, design: 'penta', t: -t * 2, a: a * (1 - sm(2.6, 3, t)), prog: sm(.8, 1.2, t), text: 'אורכח' });
        const VR = ['אור אש ברק כח', 'כח ברק אש אור', 'אש אור כח ברק', 'ברק כח אור אש', 'אור כח'];
        if (t < 3.05) for (let r = 0; r < 5; r++) { const txt = [...VR[r].replace(/ /g, '')], n = txt.length, k = ei(clamp((t - .85 - r * .14) / .5)), hy = .7 + r * 1.15, rr = 1.2 + r * .75;
          for (let j = 0; j < n; j++) { const an = j / n * TAU + t * (2.5 - r * .3) * (r % 2 ? 1 : -1); const p = C0.clone().add(V(Math.cos(an) * rr, lerp(8.5, hy, k), Math.sin(an) * rr));
            glyph(txt[j], { st, pos: p, R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: .55, a: k * (1 + sm(2.6, 3, t)) }) } }
        else for (let r = 0; r < 5; r++) { const txt = [...VR[r].replace(/ /g, '')], n = txt.length; for (let j = 0; j < n; j++) { const an = j / n * TAU + 3 * (2.5 - r * .3) * (r % 2 ? 1 : -1), rr = 1.2 + r * .75;
            glyph(txt[j], { st, pos: C0.clone().add(V(Math.cos(an) * rr, .7 + r * 1.15, Math.sin(an) * rr)), R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: .55, a: 1, sh: { age: t - 3.05, seed: 740 + r * 20 + j, speed: 5, life: .9 } }) } }
        if (t > 1 && t < 3) { E.post.wob = Math.max(E.post.wob, .35 * a); E.post.ctr.copy(E.screenOf(C0.clone().setY(3))) }
        const kp = clamp((t - 3) / .7); if (kp > 0 && kp < 1) { E.pillar(V(C0.x, 0, C0.z), 3, 12 * eo(clamp(kp * 3)), pl.main, (1 - kp) * .08); E.pillar(V(C0.x, 0, C0.z), .7, 13 * eo(clamp(kp * 3)), pl.hot, (1 - kp) * .3) }
        impact(t, .75, C0.clone().add(V(0, 4.6, 0)), st, .5, 720, { radius: 1.5 }); impact(t, 3.0, C0.clone().add(V(0, .4, 0)), st, .8, 730, { radius: 2.2 });
        return }
      if (win(t, .45, .75)) { bolt(t, at(t), at(t + .01).sub(at(t)), st, 'כ', 1, 7); boltTrail(t, .14, at, st) }
      const a = sm(.75, .95, t);
      const skyY = t < 2.75 ? 5 : lerp(5, .1, ei(clamp((t - 2.75) / .25)));
      if (t < 3.0) circle({ st, c: C0.clone().setY(skyY), N: V(0, -1, 0), r: 3.4, design: design(st), t: t * (1.5 + pull * 2), a, prog: sm(.75, 1.15, t), text: 'כחכחכחכח' });
      else circle({ st, c: C0.clone().setY(.1), N: UP, r: 3.4, design: design(st), t: 3, a: 1, prog: 1, text: 'כחכחכחכח', sh: { age: t - 3, seed: 700, speed: 4, life: .9 } });
      if (t < 3) circle({ st, c: C0.clone().setY(.06), r: 3.8, design: 'seal', t: -t * 1.2, a: a * .8, prog: sm(.8, 1.3, t), text: 'אור' });
      // helix of letters spiralling into the core
      if (t > .8 && t < 3.0) { const c = C0.clone().add(V(0, 2.4, 0)); for (let i = 0; i < 14; i++) { const u = ((t * .5 + i / 14) % 1); const an = u * 12 + i; const rr = 3.4 * (1 - u * .85); const p = C0.clone().add(V(Math.cos(an) * rr, 4.6 - u * 4.2, Math.sin(an) * rr)); glyph('אורכחאשברקתהיל'[i], { st, pos: p, R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: .55, a: a * sm(0, .1, u) * (1 - sm(.85, 1, u)) }) }
        if (st === 'B') E.sphere(c, 1 + .1 * Math.sin(t * 12), pl.dark, a, 1, 0, t, 1); E.sphere(c, 1.4, pl.main, a * .22, 0, 0, t, 1);
        E.burst(t, .75, { n: 16, seed: 710 + Math.floor(t * 3), pos: c, inward: 5, speed: 0, life: .7, s0: .8, s1: .15, col: pl.hot, kind: st === 'B' ? 'wisp' : st === 'C' ? 'ember' : 'shard', frames: st === 'B' ? 1 : 0, a, delay: .6 });
        E.post.wob = Math.max(E.post.wob, .5 * a); E.post.ctr.copy(E.screenOf(c)); E.post.sat = Math.min(E.post.sat, 1 - .25 * a) }
      impact(t, .75, C0.clone().add(V(0, 4.6, 0)), st, .5, 720, { radius: 1.5 });
      impact(t, 3.0, C0.clone().add(V(0, .4, 0)), st, 1.8, 730, { radius: 3.6, mark: 'כ' });
    }, budget: 'שיא ~700 קוביות (2 מעגלים, 14 אותיות), ~40 חלקיקים' };
  // ---------- MG9 rune prison: a circle on the ground and its twin in the sky, columns of letters lock the group in a cylinder, pulses tick damage, the sky ring slams down and everything bursts ----------
  HITS.MG9 = [[1.0, 1], [1.6, 0], [2.1, 0], [2.6, 0], [3.1, 0], [3.75, 1]];
  MOVES.MG9 = { L: 4.7, camAt: orbit(V(4.4, 2.4, 0), 17, 6.5, -.75, .65, 4.7), pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.3, 1], [.55, 1.15], [.7, .3, eo], [3.4, .3], [3.6, 1.1], [3.75, -.1, eo], [4.5, 0]]), point: kf(t, [[0, .1], [.55, 0], [.7, 1, eo], [3.4, .9], [3.75, .2, eo], [4.5, .1]]), offhand: kf(t, [[0, .5], [.55, 1.4], [.7, 1.1, eo], [3.4, 1.2], [3.75, .4, eo]]), crouch: kf(t, [[0, .1], [.55, 0], [.7, .2, eo], [3.6, .05], [3.75, .3, eo], [4.5, .1]]) }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.6, 0, 0), SKY = 5.6, RB = 3.3, NB = 8;
      const ens = [V(3.6, 0, -1.1), V(5.5, 0, -1.3), V(3.9, 0, 1.2), V(5.6, 0, .9), V(4.6, 0, -.1)];
      const lock = t >= 1.0 && t < 3.75;
      // the slam: the sky ring drops onto the ground ring
      const drop = t < 3.5 ? 0 : ei(clamp((t - 3.5) / .25)), topY = lerp(SKY, .35, drop);
      ens.forEach((p, i) => { const tick = [1.6, 2.1, 2.6, 3.1].reduce((m, h) => Math.max(m, t > h ? Math.exp(-(t - h) * 12) : 0), 0);
        const q = p.clone(); if (lock) { q.x += Math.sin(t * 23 + i * 2) * .03; q.z += Math.cos(t * 19 + i) * .03 } // rooted: they shake but can't move
        const fall = t > 3.75 ? kf(t, [[3.75, 0], [3.95, .9, eo], [4.6, 1.2]]) : 0;
        E.enemy(i, q.addScaledVector(p.clone().sub(C0).setY(0).normalize(), fall * 1.2), Math.atan2(-(C0.x - p.x), -(C0.z - p.z)) + Math.PI, -tick * .25 - fall, lock ? Math.sin(t * 9 + i) * .06 : 0) });
      // the bolt that marks the spot
      const at = tt => { const k = clamp((tt - .5) / .3); const p = mg.orb.clone().lerp(C0.clone().add(V(0, SKY, 0)), eo(k)); p.y += Math.sin(Math.PI * k) * 1.2; return p };
      if (win(t, .5, .8)) { bolt(t, at(t), at(t + .01).sub(at(t)), st, 'כ', 1, 9); boltTrail(t, .14, at, st) }
      // ground and sky circles (3 image layers each), the sky one upside down and spinning the other way
      const ca = sm(.6, .85, t), sh = t >= 3.75 ? { age: t - 3.75, seed: 900, speed: 5, life: 1 } : null;
      if (t > .6 && (!sh || sh.age < 1.1)) {
        circle({ st, c: C0.clone().setY(.06), r: 4.2, design: design(st), t: t * (1 + 2 * sm(3.3, 3.75, t)), a: ca * (sh ? .45 : 1), prog: sm(.6, 1.0, t), rise: .15 * sm(.6, 1, t), text: 'כלאכלאכלאכלא', sh });
        circle({ st, c: C0.clone().setY(topY), N: V(0, -1, 0), r: 4.2, design: design(st), t: -t * 1.4, a: ca * (sh ? .45 : 1), noDisc: true, prog: sm(.7, 1.05, t), text: 'אורכחאורכח', sh: sh ? { ...sh, seed: 950 } : null }) }
      // three takes on the cage. A stone bars: carved letter columns burst up from the ground. B chains: every enemy is bound by its own
      // double helix of letters hanging from the sky ring. C falling verses: lines of words rain down into three counter-rotating rings.
      const COL = 'כלאאורכחאש';
      const barPos = (b, tt) => { const an = b / NB * TAU + .2 + tt * .15 * (1 - drop); return [V(C0.x + Math.cos(an) * RB, 0, C0.z + Math.sin(an) * RB), an] };
      if (st === 'A' && t > .85 && t < 3.75 + 1.2) for (let b = 0; b < NB; b++) {
        const [p0, an] = barPos(b, t), R1 = V(-Math.sin(an), 0, Math.cos(an)), sp = (topY - .4) / 6;
        const rise = eo(sm(.85 + b * .02, 1.0 + b * .02, t)), topple = t >= 3.75 ? eo(clamp((t - 3.75) / .35)) : 0;
        if (t < 3.75) { E.slab(p0, rise * (topY - .2), .55, an, 0); E.beam(V(p0.x, .15, p0.z), V(p0.x, topY - .1, p0.z), .35, pl.main, .35 * rise, t + b, .2) }
        for (let j = 0; j < 6; j++) { const o = { st, pos: V(p0.x, .55 + j * sp * rise, p0.z).addScaledVector(R1.clone().cross(UP), -.3), R: R1, U: UP, size: .75, a: rise * (1 + .4 * Math.max(0, Math.sin(t * 7 + b + j))), mode: 'carve' };
          if (t < 3.75) glyph(COL[(b + j) % COL.length], o); else glyph(COL[(b + j) % COL.length], { ...o, sh: { age: t - 3.75 - j * .015, seed: 1000 + b * 17 + j, speed: 6, life: 1.1, from: C0.clone().setY(o.pos.y) } }) }
        if (topple > 0 && topple < 1) E.rockBurst(t, 3.75, { n: 4, seed: 1050 + b, pos: p0.clone().setY(1.5), speed: 5, up: 5, size: .3, life: 1.3, glow: pl.main }) }
      if (st === 'B' && t > .85 && t < 3.75 + 1.2) ens.forEach((p, i) => {
        const top = V(p.x, topY - .2, p.z), bot = p.clone().add(V(0, 1.6, 0)); const reach = eo(sm(.85 + i * .04, 1.1 + i * .04, t)), yank = t > 3.45 ? eo(clamp((t - 3.45) / .3)) : 0;
        if (t < 3.75) E.beam(top, bot, .3, pl.dark, .8 * reach, t + i, .5);
        for (let h = 0; h < 2; h++) for (let j = 0; j < 9; j++) { const u = j / 8 * reach, an = u * 9 + h * Math.PI + t * 2.5, rr = lerp(1.6, .55, u) * (1 - .6 * yank);
          const q = top.clone().lerp(bot, u).add(V(Math.cos(an) * rr, 0, Math.sin(an) * rr)); const o = { st, pos: q, R: V(-Math.sin(an), 0, Math.cos(an)), U: UP, size: .5, a: reach };
          if (t < 3.75) glyph(COL[(j + h * 3 + i) % COL.length], o); else glyph(COL[(j + h * 3 + i) % COL.length], { ...o, sh: { age: t - 3.75, seed: 1100 + i * 40 + h * 20 + j, speed: 6, life: 1, from: C0.clone().setY(2) } }) } });
      if (st === 'B' && t > 3.4 && t < 3.8) { const k = sm(3.4, 3.7, t) * (1 - sm(3.74, 3.8, t)); E.sphere(C0.clone().setY(2.2), 1.6 * k + .2, pl.dark, k, 1, 0, t, 1); E.post.wob = Math.max(E.post.wob, .6 * k); E.post.ctr.copy(E.screenOf(C0.clone().setY(2.2))) }
      if (st === 'C' && t > .7 && t < 3.75 + 1.2) { const VERSE = ['אור אש ברק כח', 'כח ברק אש אור', 'אש אור כח ברק'];
        for (let r = 0; r < 3; r++) { const hy = 1 + r * 1.45 * (1 - drop * .8), txt = [...VERSE[r].replace(/ /g, '·')], n = txt.length, rot = t * (r % 2 ? -.5 : .5);
          const ign = [1.6, 2.1, 2.6, 3.1].reduce((m, h, ti) => ti % 3 === r ? Math.max(m, t > h ? Math.exp(-(t - h) * 5) : 0) : m, 0);
          for (let j = 0; j < n; j++) { if (txt[j] === '·') continue; const an = -j / n * TAU + rot, k = sm(.75 + r * .1 + j * .02, .95 + r * .1 + j * .02, t);
            const q = V(C0.x + Math.cos(an) * RB, lerp(SKY + 2.5, hy, eo(k)), C0.z + Math.sin(an) * RB); const o = { st, pos: q, R: V(Math.sin(an), 0, -Math.cos(an)), U: UP, size: .8, a: k * (1 + 1.2 * ign) };
            if (t < 3.75) glyph(txt[j], o); else glyph(txt[j], { ...o, sh: { age: t - 3.75 - r * .03, seed: 1200 + r * 40 + j, speed: 7, life: 1.1, from: C0.clone().setY(hy) } });
            if (ign > .3 && j % 3 === 0) { E.P.flash.add(q, 1.2 * ign, pl.hot, .6 * ign, Math.floor(t * 30) % 6); E.addParts(1) } } }
        if (t > 3.75) { const kp = clamp((t - 3.75) / .8); if (kp < 1) { E.pillar(V(C0.x, 0, C0.z), RB * .9, 9 * eo(clamp(kp * 3)), pl.main, (1 - kp) * .12); E.pillar(V(C0.x, 0, C0.z), .5, 11 * eo(clamp(kp * 3)), pl.hot, (1 - kp) * .35) } } }
      // damage ticks: a pulse runs down every bar, the enemies flinch, numbers float up
      [1.6, 2.1, 2.6, 3.1].forEach((h, ti) => { const age = t - h; if (age < -.35 || age > .9) return;
        if (age < 0) { const u = (age + .35) / .35; if (st === 'A') for (let b = 0; b < NB; b++) { const [p0] = barPos(b, t); E.P.flash.add(V(p0.x, lerp(.3, topY, u), p0.z), .9, pl.hot, .9, 0); E.addParts(1) } else if (st === 'B') ens.forEach(p => { E.P.ink.add(V(p.x, lerp(topY, 1.6, u), p.z), 1.2, pl.dark, .9, 0); E.P.flash.add(V(p.x, lerp(topY, 1.6, u), p.z), .6, pl.hot, .8, 0); E.addParts(2) }) }
        if (age >= 0) { E.ring(V(C0.x, .1, C0.z), lerp(RB, .5, eo(clamp(age / .3))), pl.hot, (1 - clamp(age / .25)) * .35, .05);
          ens.forEach((p, i) => { E.crunch(t, h, p.clone().add(V(0, 2, 0)), st, .45, 1100 + ti * 10 + i); dmg(String([14, 14, 15, 16][ti] + (i % 2)), p.clone().add(V(0, 3 + age * 1.6, 0)), .55, pl, (1 - sm(.5, .9, age)) * (1 - sm(3.6, 3.75, t))) }) } });
      // the lock: both rings flash, the world drains of colour around the prison
      if (t > .95 && t < 1.5) { const a = 1 - clamp((t - 1) / .5), ra = .3 * (1 - clamp((t - 1) / .25)); E.post.sat = Math.min(E.post.sat, 1 - .5 * a); E.post.ca = Math.max(E.post.ca, .3 * a); E.post.ctr.copy(E.screenOf(C0.clone().setY(2.5)));
        if (ra > .01) { E.ring(V(C0.x, .1, C0.z), lerp(1, 4.6, eo(clamp((t - 1) / .25))), pl.hot, ra, .05); E.ring(V(C0.x, SKY, C0.z), lerp(1, 4.6, eo(clamp((t - 1) / .25))), pl.hot, ra, .05) } }
      if (lock) { const lk = sm(1, 1.2, t); E.post.sat = Math.min(E.post.sat, 1 - .2 * lk); E.post.light = Math.max(E.post.light, 5 * lk); E.post.lightCol.copy(pl.main); E.post.lightPos.copy(C0.clone().setY(2.5));
        E.burst(t, Math.floor(t / .25) * .25, { n: 3, seed: 1200 + Math.floor(t / .25), pos: C0.clone().setY(.4), r0: RB * .9, speed: 1.5, dir: UP, spread: .2, grav: -1.5, life: 1.2, s0: .25, s1: .05, col: pl.hot, col2: pl.main, kind: st === 'B' ? 'wisp' : 'ember', frames: st === 'B' ? 1 : 0, a: .8 }) }
      // the slam and burst
      impact(t, 3.75, C0.clone().add(V(0, .4, 0)), st, st === 'C' ? 1.2 : 1.5, 1300, { radius: 2.6 });
      if (t >= 3.75) { const age = t - 3.75; ens.forEach((p, i) => dmg(String(52 + i * 3), p.clone().add(V(0, 3.2 + age * 1.2, 0)), .9, pl, 1 - sm(.6, .95, age)));
        const burn = sm(3.85, 4.1, t); word('כלא', { st, pos: C0.clone().setY(.07), R: FL[0], U: FL[1], size: 2.4, a: burn * (.75 + .25 * Math.sin(t * 9)), d: .04 });
        E.burst(t, Math.floor(t / .2) * .2, { n: 4, seed: 1400 + Math.floor(t / .2), pos: V(C0.x, .2, C0.z), r0: 1.5, speed: 2, spread: .9, hemi: true, grav: 2, drag: 1, life: .8, s0: .3, s1: .08, col: pl.hot, col2: pl.main, kind: st === 'B' ? 'wisp' : 'ember', frames: st === 'B' ? 1 : 0, a: burn }) }
    }, budget: 'שיא ~2 מעגלים (6 שכבות), 48 אותיות, 8 קרני אור, ~60 חלקיקים, 5 מספרי נזק' };
  // ---------- MG8 meteor: a circle written in the sky, a carved tablet "אש" falls through it, shatters into its letters, the word stays burning ----------
  HITS.MG8 = [[1.7, 1]];
  MOVES.MG8 = { L: 3.9, camAt: orbit(V(3.6, 3.4, 0), 18, 5.5, -.55, .55, 3.9, [[.2, 1.4, V(4, 5.5, 0), 19, 4], [1.6, 2.2, V(4.2, 1.6, 0), 16, 6.5]]), pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.25, 1.1], [.7, 1.2], [.85, .2, eo], [3, 0]]), point: kf(t, [[0, .1], [.7, 0], [.85, .9, eo], [2.8, .7], [3.4, .1]]), offhand: kf(t, [[0, .5], [.7, 1.6], [.85, 1, eo], [3, .5]]), crouch: kf(t, [[0, .1], [.7, 0], [.85, .2, eo], [3, .1]]) }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.6, 0, 0); const ens = [V(4, 0, -1.6), V(5.8, 0, 1.6)];
      ens.forEach((p, i) => E.enemy(i, p.clone().add(V(t > 1.7 ? kf(t, [[1.7, 0], [1.95, 1.4, eo]]) * (i ? 1 : -.5) : 0, 0, 0)), -Math.PI / 2, t > 1.7 ? -kf(t, [[1.7, 0], [1.95, 1.2, eo], [3.4, 1.3]]) : 0));
      if (st === 'B') { // B rift fall: the sky circle tears open into a black rift, a waterfall of letters pours down into a growing ink column, it hits and a black dome bursts
        const SKYb = C0.clone().add(V(0, 8.5, 0)), rift = sm(.5, .85, t) * (1 - sm(1.8, 2.3, t));
        circle({ st, c: SKYb, N: V(0, -1, 0), r: 4, design: 'seal', t: -t * 1.4, a: 1 - sm(2, 2.6, t), prog: sm(.2, .85, t), text: 'תהוםתהום' });
        if (rift > 0) { E.P.ink.add(SKYb.clone().add(V(0, -.5, 0)), 4 * rift, pl.dark, .8 * rift, Math.floor(t * 10) % 8); E.addParts(1) }
        circle({ st, c: C0.clone().setY(.06), r: 3, design: 'seal', t: t, a: sm(.5, .8, t) * (1 - sm(1.7, 1.8, t)), prog: sm(.5, .9, t), text: 'אש', noDisc: true });
        const pour = sm(.85, 1.7, t);
        if (t > .85 && t < 1.75) { for (let j = 0; j < 26; j++) { const u = ((j / 26) + t * 1.6) % 1; if (u > pour * 1.05) continue; const an = j * 2.4 + t * 3, rr = .5 + (j % 4) * .35;
            glyph('אשתהוםכחברק'[j % 11], { st, pos: SKYb.clone().add(V(Math.cos(an) * rr, -u * 7, Math.sin(an) * rr)), R: V(0, 0, 1), U: UP, size: .6, a: 1 }) }
          E.beam(SKYb, SKYb.clone().add(V(0, -8.5 * pour, 0)), 2.2 * pour, pl.dark, .9, t, .4); E.beam(SKYb, SKYb.clone().add(V(0, -8.5 * pour, 0)), .4, pl.hot, .8, t, 0);
          E.post.sat = Math.min(E.post.sat, 1 - .4 * pour); E.post.wob = Math.max(E.post.wob, .4 * pour); E.post.ctr.copy(E.screenOf(C0.clone().setY(3))) }
        const ak = clamp((t - 1.7) / .7); if (ak > 0 && ak < 1) E.sphere(C0.clone().setY(.2), lerp(1, 5.5, eo(ak)), pl.dark, (1 - ak) * .6, 1, 0, t, .6);
        if (t >= 1.7) word('אש', { st, pos: C0.clone().add(V(0, 1.6, 0)), R: V(0, 0, -1), U: UP, size: 1.4, a: 1.3, sh: { age: t - 1.7, seed: 800, speed: 6, life: 1.4 } });
        impact(t, 1.7, C0.clone().add(V(0, .3, 0)), st, 1.5, 820, { radius: 3 });
        const burn = sm(1.9, 2.2, t) * (1 - sm(3.4, 3.9, t)); if (burn > 0) { word('אש', { st, pos: C0.clone().setY(.07), R: FL[0], U: FL[1], size: 2.2, a: burn * (.8 + .2 * Math.sin(t * 9)), d: .05, prog: sm(1.9, 2.3, t) }); E.P.ink.add(C0.clone().setY(.6), 3, pl.dark, .5 * burn, Math.floor(t * 10) % 8); E.addParts(1) }
        return }
      if (st === 'C') { // C comet through three gates: the word "אש" comes in on a long diagonal and punches through three circles stacked in the air, each one flares, then it lands
        const P0 = C0.clone().add(V(-9, 13, -6)), P1 = C0.clone().add(V(0, 1.6, 0)); const pathAt = k => P0.clone().lerp(P1, ei(k)); const k0 = sm(.85, 1.7, t), p = pathAt(k0), dir = P1.clone().sub(P0).normalize();
        [.3, .55, .8].forEach((g, i) => { const gc = P0.clone().lerp(P1, ei(g)); const pass = .85 + .85 * g; const fl = t > pass ? Math.exp(-(t - pass) * 6) : 0;
          circle({ st, c: gc, N: dir, r: 2.2 - i * .3, design: ['penta', 'square', 'seal'][i], t: t * (2 + i), a: sm(.2 + i * .12, .5 + i * .12, t) * (1 + 1.5 * fl) * (1 - sm(1.9, 2.4, t)), prog: sm(.2 + i * .12, .6 + i * .12, t), text: ['אור', 'אש', 'כח'][i], noDisc: true, sh: t > pass + .25 ? { age: t - pass - .25, seed: 850 + i, speed: 3, life: .8 } : null }) });
        if (t > .85 && t < 1.7) { word('אש', { st, pos: p, R: V(0, 0, -1), U: dir.clone().negate(), size: 1.5, a: 1.4 }); E.P.flash.add(p, 3, pl.hot, .4, Math.floor(t * 30) % 6); E.addParts(1);
          E.trail(t, .35, tt => { const q = pathAt(sm(.85, 1.7, tt)); return { a: q.clone().add(V(0, 1, 0)), b: q.clone().add(V(0, -1, 0)) } }, pl.core, pl.main, 1);
          E.post.light = Math.max(E.post.light, 10 * k0); E.post.lightCol.copy(pl.main); E.post.lightPos.copy(p) }
        if (t >= 1.7) word('אש', { st, pos: P1, R: V(0, 0, -1), U: UP, size: 1.5, a: 1.3, sh: { age: t - 1.7, seed: 800, speed: 6, life: 1.4 } });
        impact(t, 1.7, C0.clone().add(V(0, .3, 0)), st, 1.6, 820, { radius: 3 });
        E.rockBurst(t, 1.7, { n: 10, seed: 821, pos: C0, speed: 5, up: 8, size: .3, life: 1.5, glow: pl.main });
        const burn = sm(1.9, 2.2, t) * (1 - sm(3.4, 3.9, t)); if (burn > 0) { word('אש', { st, pos: C0.clone().setY(.07), R: FL[0], U: FL[1], size: 2.2, a: burn * (.8 + .2 * Math.sin(t * 9)), d: .05, prog: sm(1.9, 2.3, t) });
          E.burst(t, Math.floor(t / .2) * .2, { n: 4, seed: 830 + Math.floor(t / .2), pos: V(C0.x, .2, C0.z), r0: 0, speed: 2.5, spread: .9, hemi: true, grav: 2.5, drag: 1, life: .9, s0: .3, s1: .08, col: pl.hot, col2: pl.main, kind: 'ember', frames: 0, a: burn * 1.2 }) }
        return }
      const SKY = C0.clone().add(V(0, 10, 0));
      circle({ st, c: SKY, N: V(0, -1, 0), r: 4.2, design: design(st), t: t * 1.2, a: 1 - sm(2, 2.6, t), prog: sm(.2, .85, t), text: 'אשאשאשאש' });
      circle({ st, c: C0.clone().setY(.06), r: 3, design: 'seal', t: -t, a: sm(.5, .8, t) * (1 - sm(1.7, 1.8, t)), prog: sm(.5, .9, t), text: 'אש' });
      const k0 = sm(.85, 1.7, t); const p = SKY.clone().lerp(C0.clone().add(V(0, 1.6, 0)), ei(k0)); const spin = (1 - k0) * 2.5;
      const R1 = V(Math.cos(spin), 0, Math.sin(spin)), U1 = UP;
      if (t > .85 && t < 1.7) { // the falling tablet
        if (st === 'A') { put('ST', p, R1, U1, R1.clone().cross(U1), 3.4, 2.6, .6); word('אש', { st, pos: p, R: R1, U: U1, size: 1.3, mode: 'carve', d: .7, a: 1.3 }); word('אש', { st, pos: p, R: R1.clone().negate(), U: U1, size: 1.3, mode: 'carve', d: .7, a: 1.3 }) }
        else if (st === 'B') { E.sphere(p, 1.7, pl.dark, 1, 1, 0, t, 1); word('אש', { st, pos: p, R: R1, U: U1, size: 1.4, a: 1.2 }) }
        else { word('אש', { st, pos: p, R: R1, U: U1, size: 1.6, a: 1.3 }); E.P.flash.add(p, 3, pl.hot, .35, Math.floor(t * 30) % 6); E.addParts(1) }
        E.trail(t, .25, tt => { const q = SKY.clone().lerp(C0.clone().add(V(0, 1.6, 0)), ei(sm(.85, 1.7, tt))); return { a: q.clone().add(V(0, 1.3, 0)), b: q.clone().add(V(0, -1.3, 0)) } }, pl.core, pl.main, 1);
        E.P.glow.add(p, 6, pl.main, .15); E.addParts(1); E.post.light = Math.max(E.post.light, 10 * k0); E.post.lightCol.copy(pl.main); E.post.lightPos.copy(p) }
      if (t >= 1.7) { word('אש', { st, pos: C0.clone().add(V(0, 1.6, 0)), R: R1, U: U1, size: st === 'C' ? 1.6 : 1.3, a: 1.3, sh: { age: t - 1.7, seed: 800, speed: 6, life: 1.4 } }); if (st === 'A') for (let i = 0; i < 9; i++) { const r = E.rng(810 + i); const age = t - 1.7; const q = C0.clone().add(V((r() - .5) * 2.4, 1.6 + 6 * age - 9 * age * age, (r() - .5) * 2.4).add(V(r() - .5, 0, r() - .5).multiplyScalar(5 * age))); if (q.y > .2 && age < 1.2) put('ST', q, V(1, 0, 0), V(0, Math.cos(age * 6 + i), Math.sin(age * 6 + i)), V(0, -Math.sin(age * 6 + i), Math.cos(age * 6 + i)), .9, .7, .5) } }
      impact(t, 1.7, C0.clone().add(V(0, .3, 0)), st, 2, 820, { radius: 3.2 });
      E.rockBurst(t, 1.7, { n: 12, seed: 821, pos: C0, speed: 5, up: 9, size: .35, life: 1.6, glow: pl.main });
      const burn = sm(1.9, 2.2, t) * (1 - sm(3.4, 3.9, t)); if (burn > 0) { word('אש', { st, pos: C0.clone().setY(.07), R: FL[0], U: FL[1], size: 2.2, a: burn * (.8 + .2 * Math.sin(t * 9)), d: .05, prog: sm(1.9, 2.3, t) });
        E.burst(t, Math.floor(t / .2) * .2, { n: 4, seed: 830 + Math.floor(t / .2), pos: V(C0.x, .2, C0.z), r0: 0, speed: 2.5, spread: .9, hemi: true, grav: 2.5, drag: 1, life: .9, s0: .3, s1: .08, col: pl.hot, col2: pl.main, kind: st === 'B' ? 'wisp' : 'ember', frames: st === 'B' ? 1 : 0, a: burn * 1.2 }); E.addParts(1) }
    }, budget: 'שיא ~600 קוביות (2 מעגלים, לוח, מילה), ~60 חלקיקים בנחיתה' };
  // ---------- MG10 fun runes (a preview for Nir, never in the live game as is): funny phrases pop in letter by letter on a circle, flash, then fly in and smash the dummy ----------
  HITS.MG10 = [[1.4, 0], [3.0, 1]];
  MOVES.MG10 = { L: 3.9, camAt: orbit(V(3.6, 3.6, 0), 21, 4.4, -.25, .25, 3.9), pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.3, .8], [.95, 1.1], [1.1, .2, eo], [1.65, .8], [2.55, 1.15], [2.7, .2, eo], [3.6, 0]]), point: kf(t, [[0, .2], [.95, .3], [1.1, 1, eo], [1.6, .4], [2.55, .3], [2.7, 1.1, eo], [3.6, .2]]), offhand: kf(t, [[0, .5], [.95, 1.3], [1.1, .8], [2.55, 1.4], [2.7, .6]]), crouch: .15 }) },
    fx(t, st) {
      const pl = PALf(st), ph = FUN[st], EP = V(6.4, 0, .3);
      const h1 = t > 1.4 ? kf(t, [[1.4, 0], [1.55, .5, eo], [1.9, .15], [3, .1]]) : 0;
      const up = t > 3 ? kf(t, [[3, 0], [3.3, 1.8, eo], [3.65, 0, ei], [3.75, .15, eo], [3.85, 0]]) : 0, spin = t > 3 ? eo(clamp((t - 3) / .6)) * TAU * 1.5 : 0;
      E.enemy(0, EP.clone().add(V(h1 * .8 + (t > 3 ? eo(clamp((t - 3) / .6)) * 1.6 : 0), up, 0)), -Math.PI / 2 + spin, 0, -h1 - (t > 3.6 ? 1.3 * sm(3.6, 3.8, t) : 0));
      [[.3, 1.4, ph[0], 0], [1.65, 3.0, ph[1], 1]].forEach(([t0, h, str, k]) => {
        const chars = [...str], n = chars.length, gap = .95, sp = chars.map(c => c === ' ' ? .6 : c === "'" ? .35 : gap); const W = sp.reduce((a, b) => a + b, 0);
        const A = V((MH.x + EP.x) / 2 + .2, 5.2, 0), R = V(1, 0, 0), U = UP; let x = W / 2; const cnt = chars.filter(c => c !== ' ').length;
        const pops = t0 + cnt * .07, f = pops + .15, fly0 = f + .12; if (t < t0 - .1 || t > h + 1.2) return;
        circle({ st, c: A.clone().add(V(0, 0, -.5)), N: V(0, 0, 1), r: W * .5, design: ['square', 'seal', 'penta'][k + (st === 'B' ? 1 : 0)], t: t * 2, a: .4 * sm(t0 - .1, t0 + .15, t) * (1 - sm(fly0, fly0 + .3, t)), prog: sm(t0 - .1, t0 + .3, t), text: '', noDisc: true });
        let j = 0;
        chars.forEach((ch, i) => { x -= sp[i] / 2; const px = x; x -= sp[i] / 2; if (ch === ' ') return; const ti = t0 + j * .07, jj = j++;
          const pop = kf(t, [[ti, 0], [ti + .08, 1.5, eo], [ti + .17, 1]]); if (t < ti) return;
          const home = A.clone().addScaledVector(R, px).add(V(0, ch === "'" ? .35 : 0, 0)), tgt = EP.clone().add(V(-.5, 2.3 + (jj % 3 - 1) * .3, (jj % 4 - 1.5) * .25));
          const kf2 = clamp((t - fly0 - jj * .012) / (h - fly0 - .05)); const p = home.clone().lerp(tgt, ei(kf2)); p.y += Math.sin(Math.PI * kf2) * (1.2 + (jj % 3) * .4);
          const flash = t > f && t < fly0 + .05 ? 1.6 : 0;
          const o = { st, pos: p, R, U, size: (ch === "'" ? .55 : 1.1) * pop * (1 - .35 * kf2), a: 1 + flash };
          if (t < h) glyph(ch, o); else glyph(ch, { ...o, sh: { age: t - h, seed: 1500 + k * 50 + jj, speed: 6, life: .9, from: tgt } });
          if (t >= ti && t < ti + .1) { E.P.flash.add(home, .9, pl.hot, .7 * (1 - (t - ti) / .1), 0); E.addParts(1) }
          if (kf2 > 0 && kf2 < 1 && jj % 3 === 0) boltTrail(t, .1, tt => { const q = clamp((tt - fly0 - jj * .012) / (h - fly0 - .05)); const r = home.clone().lerp(tgt, ei(q)); r.y += Math.sin(Math.PI * q) * (1.2 + (jj % 3) * .4); return r }, st, .7) });
        // the flash: the whole phrase blinks, a ring snaps out, the screen punches
        if (t > f && t < f + .25) { const a = 1 - (t - f) / .25; E.ring(A.clone().add(V(0, 0, -.3)), lerp(W * .4, W * .7, 1 - a), pl.hot, a * .25, .04, V(0, 0, 1)); E.post.ca = Math.max(E.post.ca, .35 * a); E.post.light = Math.max(E.post.light, 6 * a); E.post.lightCol.copy(pl.main); E.post.lightPos.copy(A) }
        // the smash
        const hp = EP.clone().add(V(-.3, 2.3, 0)); E.crunch(t, h, hp, st, k ? 1.1 : .7, 1550 + k, V(-1, 0, 0)); impact(t, h, hp, st, k ? .9 : .55, 1560 + k * 9, { radius: k ? 2 : 1.4, normal: V(-1, 0, 0) });
        if (t > h && t < h + .9) dmg(k ? '9999' : '42', EP.clone().add(V(0, 3.4 + (t - h) * 1.4, 0)), k ? 1 : .7, pl, 1 - sm(h + .6, h + .9, t));
        if (k && t > h && t < h + .35) { const a = 1 - (t - h) / .35; E.post.sat = Math.min(E.post.sat, 1 - .4 * a) } });
    }, budget: 'תצוגה בלבד, לא למשחק: עד 13 אותיות, מעגל אחד, ~30 חלקיקים' };
  // ---------- motion layer (12-04): the Mage floats: rises into every cast, glides, hovers with a slow bob, slams down ----------
  const bob = (t, a) => Math.sin(t * 3.1) * a, up = (t, K) => kf(t, K);
  applyMotion(E, MOVES, {
    MG1: { m: t => ({ dy: up(t, [[0, 0], [.3, .7, eo], [1.18, .9], [1.3, .2, E.ei], [1.62, .6, eo], [2.4, .3]]) + bob(t, .08), dx: kf(t, [[0, 0], [.6, .8, eo], [1.3, 1.4, eo], [2.7, 1.2]]), twist: kf(t, [[0, 0], [.62, .35, eo], [1.18, -.35, eo], [1.3, .2, eo], [1.8, 0]]), lean: kf(t, [[0, 0], [.62, .2], [1.3, .35], [1.8, .05]]), liftL: .3, liftR: .15 }),
      ghosts: [[.5, .75], [1.15, 1.35]], dust: [1.3] },
    MG2: { m: t => ({ dy: up(t, [[0, 0], [.9, 1.6, eo], [1.05, 1.8], [1.12, 0, E.ei], [2.2, 0], [2.6, .5, eo], [3.5, .4]]) + bob(t, .06), lean: kf(t, [[0, 0], [.9, -.25], [1.1, .45, eo], [1.6, .1]]), crouch: kf(t, [[1.05, 0], [1.12, .5], [1.6, .15]]), liftL: kf(t, [[0, 0], [.3, .5], [1.05, .5], [1.12, 0]]) }),
      ghosts: [[1.0, 1.15]], dust: [1.12] },
    MG3: { m: t => ({ dy: up(t, [[0, 0], [.4, 1.2, eo], [.7, 1.4], [1.0, .8, eo], [3.1, .7]]) + bob(t, .08), dx: kf(t, [[0, 0], [.7, 0], [1.1, -1.2, eo]]), yaw: kf(t, [[0, 0], [.35, -.5, eo], [.66, .2, eo], [1, 0]]), lean: kf(t, [[0, 0], [.66, .3], [1.1, -.1]]), liftL: .4, liftR: .2 }),
      ghosts: [[.55, 1.1]] },
    MG4: { m: t => ({ dy: up(t, [[0, 0], [1.3, 2.6, eo], [1.4, 1.2, eo], [2.4, 1.1], [3.4, .3]]) + bob(t, .05), yaw: kf(t, [[0, 0], [.2, 0], [1.3, Math.PI * 2, E.eio]]), roll: kf(t, [[1.3, 0], [1.4, -.15], [1.8, 0]]), lean: kf(t, [[0, 0], [1.3, -.3], [1.4, .3, eo], [2.2, 0]]), liftL: kf(t, [[0, 0], [.3, .8], [1.3, .9], [1.5, .3]]), liftR: kf(t, [[0, 0], [.3, .6], [1.3, .7], [1.5, .2]]) }),
      ghosts: [[.3, 1.3], [1.3, 1.5]], dust: [.25] },
    MG5: { m: t => ({ dy: up(t, [[0, 0], [.36, .9, eo], [.62, .9], [1.0, .3, eo], [2.3, .3]]) + bob(t, .06), pitch: kf(t, [[0, 0], [.38, -.3], [.62, -.2], [1, 0]]), liftL: .4 }), ghosts: [[.2, .4], [.6, .85]] },
    MG6: { m: t => ({ dy: up(t, [[0, 0], [.5, 1.1, eo], [2.8, 1.0]]) + bob(t, .1), dz: kf(t, [[0, 0], [.55, 0], [1.3, 1.4, E.eio], [1.9, .4, E.eio], [2.8, .4]]), roll: kf(t, [[.55, 0], [.9, -.25], [1.3, 0], [1.6, .2], [1.9, 0]]), twist: kf(t, [[0, 0], [.95, -.2], [1.1, .2], [1.25, -.2], [1.75, .3], [2.2, 0]]), liftL: .4, liftR: .25 }),
      ghosts: [[.55, 1.9]] },
    MG7: { m: t => ({ dy: up(t, [[0, 0], [.6, 1.4, eo], [2.6, 2.2, E.eio], [3.0, .4, E.ei], [3.7, .4]]) + bob(t, .07), yaw: kf(t, [[0, 0], [.8, 0], [2.6, -Math.PI * 2, E.eio]]) , lean: kf(t, [[2.6, -.3], [3.0, .4, eo], [3.5, .1]]), crouch: kf(t, [[2.95, 0], [3.02, .4], [3.5, .1]]), liftL: kf(t, [[0, 0], [.6, .6], [2.9, .6], [3.02, 0]]) }),
      ghosts: [[.8, 2.6], [2.6, 3.0]], dust: [3.0] },
    MG8: { m: t => ({ dy: up(t, [[0, 0], [1.4, 3.0, eo], [1.6, 3.2], [1.75, .6, E.ei], [3.9, .5]]) + bob(t, .06), pitch: kf(t, [[0, 0], [1.4, -.35], [1.6, .3, eo], [2.2, 0]]), lean: kf(t, [[0, 0], [1.4, -.4], [1.7, .5, eo], [2.4, .1]]), liftL: kf(t, [[0, 0], [.4, .9], [1.6, .9], [1.8, .2]]), liftR: kf(t, [[0, 0], [.4, .7], [1.6, .7], [1.8, .1]]) }),
      ghosts: [[1.55, 1.8]], dust: [1.75] },
  }, { ghost: (st, pl) => [pl.core, .1, false] });

}
const INFO = [
  { id: 'MG1', name: 'הלם המטה', kit: 'Combo: Staff Shock', desc: 'שתי מכות חרוט מול המכשף, השנייה חזקה, ובסוף פיצוץ על כל מי שנפגע. שלוש דרכים שונות לגמרי:', v: { A: ["מניפה וברק", "האות ב מתפצלת למניפה של אותיות, המילה \"ברק\" יורה ברקים, ועל כל אויב נשארת אות שמתפוצצת."], B: ["שוט של אותיות", "שרשרת אותיות יוצאת מהמטה ומצליפה לרוחב, ואז הצלפה ארוכה לצד השני. היא כורכת טבעת אותיות סביב כל אויב, מושכת, והטבעות נקרעות."], C: ["מקדחה ספירלית", "מעגל זוהר בקצה המטה. ספירלה קצרה של אותיות, ואז ספירלה ארוכה ומסתובבת שקודחת קדימה, ועמודי אור נופלים על המסומנים."] } },
  { id: 'MG2', name: 'קיר אש וקור', kit: 'Wall (טעינה)', desc: 'טעינה, קיר באורך 12 עולה, אויב נתקע בו, ובסוף הקיר מתפרק. שלוש צורות קיר:', v: { A: ["עמודי אבן", "שורת אותיות נחרטת ברצפה ועמודי אבן עם \"אש אש קור\" עולים ממנה. העמוד שהאויב פוגע בו נשבר."], B: ["גדר שרשראות", "שני מעגלים עומדים בקצוות, ושלוש שרשראות של אותיות נמתחות ביניהם. האויב נכנס, השרשראות מתכופפות וזורקות אותו, ובסוף נקרעות."], C: ["וילון פסוקים", "שורות מילים נופלות מהשמיים לאורך הקו ונדלקות לווילון אש. האויב פוגע והווילון מתלקח, ובסוף המילים עפות למעלה."] } },
  { id: 'MG3', name: 'פרץ קור', kit: 'Cold', desc: 'כדור קור נוחת על אזור ומקפיא את כל מי שבתוכו, ובסוף ההקפאה מתנפצת. שלוש דרכים להקפיא:', v: { A: ["כלובי לוחות", "שני מעגלים מסתובבים הפוך, ושלושה לוחות \"קור\" סוגרים על כל אויב ומקפיאים אותו. הכלובים מתנפצים."], B: ["בריכת דיו", "המעגל נוחת והרצפה הופכת לבריכה שחורה. ספירלה של אותיות גוררת את האויבים פנימה עד המותניים, ובסוף עמודי דיו מתפרצים."], C: ["כתר קרח", "אותיות נופלות מהשמיים ונערמות לנטיפי קרח סביב כל אויב, ובסוף הנטיפים מתפוצצים החוצה."] } },
  { id: 'MG4', name: 'קריסה', kit: 'Collapse (מחזיקים)', desc: 'מחזיקים: הכוח נאסף סביב המכשף, ואז מתפוצץ החוצה והודף את כולם. שלוש צורות:', v: { A: ["כדור אותיות", "אותיות מסתחררות פנימה לכדור סביב המכשף. כשמשחררים, הכדור מתפוצץ והאותיות עפות כמו טילים."], B: ["מערבולת תהום", "שלוש זרועות של אותיות מסתחררות על הרצפה ולב שחור גדל. בשחרור המערבולת מתהפכת, כיפה שחורה מתפוצצת והזרועות נזרקות החוצה."], C: ["כתר עמודים", "ארבעה עמודי אותיות עולים סביב המכשף והמעגל עולה לגובה הראש. בשחרור העמודים נופלים החוצה כמו עצים בוערים, ועמוד אש עולה."] } },
  { id: 'MG5', name: 'שיגור', kit: 'Blink', desc: 'נעלם ומופיע 14 צעדים משם בפחות משנייה. שלוש דרכים לעבור:', v: { A: ["זרם אותיות", "המכשף מתפרק לזרם של אותיות שעף, ונבנה מחדש בתוך מעגל שני."], B: ["דלת דיו", "מעגל עומד נפתח כמו שער, המכשף נבלע בו, שרשרת אותיות רצה מתחת לרצפה, והוא יוצא משער שני."], C: ["נפילת כוכב", "המכשף עולה כעמוד אור אל מעגל בשמיים, ונופל כשביט של אותיות על המקום החדש."] } },
  { id: 'MG6', name: 'טילים קסומים', kit: 'Arcane Missiles (רמה 5)', desc: 'שלוש פגיעות קטנות באויב ואז פיצוץ אחד גדול. שלוש דרכים:', v: { A: ["טילים מתעקלים", "שלוש אותיות מסתובבות סביב המטה, עפות בקשתות ונחרטות על האויב, ואז מתחברות ומתפוצצות."], B: ["ווי שרשרת", "שלוש אותיות-וו נורות ישר על שרשראות שחורות ונתפסות באויב אחת אחרי השנייה. המכשף מושך, השרשראות נמתחות, והאויב מתפוצץ."], C: ["פסוקים נופלים", "שלוש מילים נכתבות בשמיים מעל האויב וצוללות עליו אחת אחרי השנייה, ואז מעגל מתחתיו מתפרץ בעמוד אש."] } },
  { id: 'MG7', name: 'באר כבידה', kit: 'Gravity Well (רמה 15)', desc: 'מערבולת שמושכת את האויבים למרכז, ובסוף מכה גדולה. שלוש דרכים למשוך:', v: { A: ["מעגל שמיים", "מעגל נפתח בשמיים, ספירלה של אותיות מושכת פנימה, והמעגל העליון נוחת על כולם."], B: ["חור שחור בשרשראות", "לב שחור תלוי מעל השטח, שרשרת אותיות נתפסת בכל אויב ומושכת אותו פנימה, ובסוף הלב קורס לנקודה ומתפוצץ."], C: ["סופת פסוקים", "טבעות של מילים נופלות מהשמיים ונערמות למשפך מסתובב. האויבים מסתחררים בפנים, ובסוף המשפך מתפרץ לעמוד אש וזורק אותם למעלה."] } },
  { id: 'MG8', name: 'מטאור', kit: 'Meteor (רמה 30)', desc: 'משהו ענק נופל מהשמיים, מכה גדולה, והאדמה ממשיכה לבעור. שלושה דברים שנופלים:', v: { A: ["לוח אבן", "מעגל ענק בשמיים, ולוח אבן עם \"אש\" נופל דרכו ומתנפץ לאותיות."], B: ["קרע תהום", "המעגל בשמיים נקרע לחור שחור, ומפל של אותיות נשפך ממנו לעמוד דיו שפוגע וכיפה שחורה מתפוצצת."], C: ["שביט דרך שערים", "המילה \"אש\" מגיעה באלכסון ארוך ועוברת דרך שלושה מעגלים באוויר, כל אחד מתלקח, ואז נוחתת."] } },
  { id: 'MG9', name: 'כלא רונות', kit: 'Rune Prison (חדש)', desc: 'מעגל על הרצפה מתחת לקבוצה ומעגל תאום בשמיים. כולם נעולים במקום, פולסים פוגעים בהם 4 פעמים, ובסוף המעגל העליון נופל, הכל מתנפץ ונשאר סימן בוער. שלוש צורות כלא:', v: { A: ["סורגי אבן", "עמודים של אותיות חרוטות מתפרצים מהרצפה, פולסים עולים לאורכם, ובסוף העמודים קורסים ונשברים."], B: ["שרשראות", "כל אויב נקשר בשרשרת כפולה של אותיות שתלויה מהמעגל העליון. דיו רץ לאורכן, ובסוף הן נמתחות וקריסה שחורה מכה."], C: ["פסוקים נופלים", "\"אור אש ברק כח\" נופלים מהשמיים לשלוש טבעות שמסתובבות הפוך. כל פולס מדליק טבעת, ובסוף עמוד אור."] } },
  { id: 'MG10', name: 'רונות מצחיקות (לניר)', kit: 'Fun runes, preview only', desc: 'דוגמה בשביל ניר: משפטים מצחיקים בעברית קופצים אות אחרי אות על מעגל, מהבהבים, ואז עפים ומתרסקים על הבובה. תצוגה בלבד: טקסט במשחק עצמו חייב לעמוד בכללי Roblox.', v: { A: ['"מכת ברק" ו"פיתה בפרצוף"', 'אותיות אבן חרוטות קופצות אחת אחת, מהבהבות ומתרסקות.'], B: ['"בצה רכה" ו"חמס צ\'יפס סלט"', 'אותיות תהום עם ליבה שחורה, אחרי המכה השנייה הבובה עפה ומסתובבת.'], C: ['"שקשוקה בפנים" ו"אכלת אותה"', 'אותיות אש לבנה. עוד רעיונות: חביתה במצח, סע הביתה, יאללה ביי.'] } },
];
const STYLES = { A: ['אבן וחריטה', 'בכל מהלך גרסה אחרת: עמודים, לוחות וכדורים של אותיות חרוטות באבן שחורה עם חריטות זוהרות, שנשברים לשברים ואבק.'], B: ['תהום ושרשראות', 'בכל מהלך גרסה אחרת: שרשראות של אותיות, חורים שחורים, דלתות ובריכות דיו. האותיות עם ליבה שחורה ושוליים לבנים, והצבעים נשאבים מהמסך.'], C: ['אור ופסוקים', 'בכל מהלך גרסה אחרת: מילים שנופלות מהשמיים כמו פסוקים, ספירלות, שביטים ועמודי אור. האותיות נכתבות באש לבנה ונשרפות לגחלים.'] };
export default { preload, key: 'mage', he: 'המכשף', weapons: [{ key: 'staff', scale: 2.2, rough: .4, metal: .5, base: .3 }], placeWeapons, idlePose, aura, windup, pals, ways, defaultWay: 'frost', camZoom: .12, MOVES, HITS, INFO, STYLES, setup, glowCell: 3, castPose, mg, ways };
