// ARCHER v2 (Orel 12-04: "the bow looks bad, the attacks are almost 2D, build attacks from several mechanics").
// New bow (bow.js, "Wildwatch Talon"). Every move now stacks several mechanics (charge, multishot, pierce, split,
// ricochet, pull, root, trap, zone, finisher) and is drawn with real 3D volumes, not flat cards:
//  PART   burst particles + lit 3D debris (instanced crystals / star shards that tumble and land)
//  FLIP   shard / star / feather / smoke flipbook sheets
//  TRAIL/BEAM  trails, beams, and 3D helix tubes (spirals) with black cores
//  MESH+TWEEN  energy bolts (lathe volumes with fresnel rim + black core), cones, tori, spheres, crystals, thorns, slabs
//  POST   bloom / contrast / blur / chromatic aberration / tint + one light; animated 3D camera per move
// Class colour: sapphire blue + white (default set "sapphire"). Styles: A frost glass, B starfall, C spirit wind.
import { applyMotion } from './motion.js';
import { buildBow, VARIANTS } from './bow.js';
import { buildArrow, ARROWS as ARROW_KINDS } from './arrow.js';
const BOW_SCALE = .78; // world size: ~3.5 tall on a 5.5 rig
let E; // engine API
const ways = {
  sapphire: { he: 'ספיר: שחור-כחול-לבן', main: '#1f4bff', hot: '#7fa6ff', core: '#ffffff', acc: '#4de8ff', rim: ['#1f4bff', '#9fc0ff'], cells: ['#15171f', '#4a5266', '#1f4bff', '#9fd0ff', '#0d1a4a'], glow: '#4f86ff', note: 'ספיר: קליפה שחורה, לוחות כחולים ופסי זוהר תכלת-לבן. הצבע של הקשת.' },
  moonsilver: { he: 'כסף ירח: שחור-לבן', main: '#cfdcff', hot: '#ffffff', core: '#ffffff', acc: '#4de8ff', rim: ['#ffffff', '#4de8ff'], cells: ['#18181e', '#8a90a2', '#e6e9f2', '#ffffff', '#2c3040'], glow: '#ffffff', note: 'כסף ירח: קליפה שחורה, לוחות לבנים וזוהר לבן. המכות נהיות לבנות-כסופות.' },
  bloodhunt: { he: 'ציד דם: שחור-אדום', main: '#ff1a2e', hot: '#ff6b7a', core: '#ffffff', acc: '#b0001a', rim: ['#ff1a2e', '#8a2bff'], cells: ['#19171c', '#45434c', '#c0121f', '#ff4250', '#3a0a10'], glow: '#ff2a3a', note: 'ציד דם: קליפה שחורה, לוחות אדומים וזוהר אדום. המכות נהיות אדומות.' },
};
function pals(way) {
  const w = ways[way], C = E.C;
  const base = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04050c'), smoke: C('#05060c'), tint: C(w.main) };
  return { A: { ...base }, B: { ...base, hot: C(w.core), acc: C(w.hot) }, C: { ...base, main: C(w.hot), hot: C(w.core), acc: C(w.main) }, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) };
}
// ---------------- bow (new model) + string ----------------
let stringLine = null, BOW = null;
const arch = { nock: null };
function placeWeapons(o, api) {
  E = api; const { V } = E;
  const L = E.hand(-1), f = E.heroFwd(), up = V(0, 1, 0);
  const tilt = o.bowTilt ?? .12; const dy = up.clone().applyAxisAngle(f, tilt).normalize();
  const aimDir = o.aimUp ? f.clone().multiplyScalar(Math.cos(o.aimUp)).add(V(0, Math.sin(o.aimUp), 0)).normalize() : f;
  const dy2 = dy.clone().sub(aimDir.clone().multiplyScalar(dy.dot(aimDir))).normalize();
  E.placeWeapon(0, L.grip.clone().addScaledVector(L.fa, .05), dy2, aimDir);
  if (!stringLine) { const T = E.THREE; const m = new T.MeshStandardMaterial({ color: 0x9aa6c4, roughness: .5, metalness: .3, emissive: 0x1a2240 }); stringLine = [0, 1].map(() => { const c = new T.Mesh(new T.CylinderGeometry(.02, .02, 1, 6), m); E.scene.add(c); return c }) }
  const tp = BOW.tip.clone().multiplyScalar(BOW_SCALE), bp = BOW.tipBot.clone().multiplyScalar(BOW_SCALE); const top = E.wpt(0, tp.x, tp.y, tp.z), bot = E.wpt(0, bp.x, bp.y, bp.z); const R = E.hand(1);
  const rest = top.clone().lerp(bot, .5); const pull = o.draw ? rest.clone().lerp(R.grip, Math.min(1, o.draw)) : rest;
  [[top, pull], [pull, bot]].forEach(([a, b], i) => { const c = stringLine[i]; c.position.copy(a).add(b).multiplyScalar(.5); c.scale.set(1, Math.max(.01, a.distanceTo(b)), 1); c.quaternion.setFromUnitVectors(V(0, 1, 0), b.clone().sub(a).normalize()) });
  arch.nock = o.draw > .05 && o.nock !== false ? { tail: pull.clone(), dir: aimDir.clone() } : null;
}
const BOWS = {}; let BOWK = 'C';
function installBow() {
  const w = E.hero.weapons[0]; if (!w || BOW) return;
  for (const c of w.grp.children) c.visible = false; // hide the old bow FBX
  const glow = new E.THREE.MeshStandardMaterial({ color: 0x0b1030, roughness: .4, metalness: .2, emissive: 0x3f6bff, emissiveIntensity: 1.2, flatShading: true });
  for (const k of Object.keys(VARIANTS)) { BOWS[k] = buildBow(E.THREE, { variant: k, glow }); BOWS[k].group.scale.setScalar(BOW_SCALE); BOWS[k].group.visible = false; w.grp.add(BOWS[k].group) }
  w.mats = [glow]; w.base = .6; setBow(BOWK); ARROW_GLOW = glow; setArrow(ARROWK);
}
function setBow(k) { BOWK = k; for (const [kk, b] of Object.entries(BOWS)) b.group.visible = kk === k; BOW = BOWS[k] }
let ARROWK = 'A', ARROW_GLOW = null;
function setArrow(k) { ARROWK = k; if (!ARROW_GLOW) return; E.setArrowModel(() => { const a = buildArrow(E.THREE, { variant: k, glow: ARROW_GLOW }).group; a.scale.setScalar(.9); return a }) }
const arrowOptions = { cur: () => ARROWK, set: setArrow, list: Object.entries(ARROW_KINDS).map(([k, v]) => [k, 'חץ ' + k + ': ' + v.he]) };
const bowOptions = { cur: () => BOWK, set: setBow, list: Object.entries(VARIANTS).map(([k, v]) => [k, 'קשת ' + k + ': ' + v.he]) };
function nockDraw() { if (arch.nock) E.arrowAt(arch.nock.tail.clone().addScaledVector(arch.nock.dir, -.1), arch.nock.dir, 1) }
const bowTip = () => arch.nock ? arch.nock.tail.clone().addScaledVector(arch.nock.dir, 1.7) : E.wpt(0, 0, 0, .3);
// ---------------- poses ----------------
const face = Math.PI / 2; let AH;
function bowPose(t, o = {}) {
  beginFrame();
  const d = o.draw || 0, up = o.aimUp || 0;
  return { pos: (o.pos || AH).clone(), yaw: o.yaw ?? face, crouch: o.crouch ?? .14, lean: o.lean ?? .05 - up * .25, twist: o.twist ?? 0, draw: d, aimUp: up, nock: o.nock,
    L: [Math.PI / 2 + up, .12, Math.PI / 2 + up, .02], R: [Math.PI / 2 + up * .9 - .1, .55 - d * .1, Math.PI / 2 + up * .8, -.3, 0, -(.55 + d * 1.0)], liftR: o.liftR, liftL: o.liftL, pitch: o.pitch, spinRoll: o.spinRoll, bowTilt: o.bowTilt };
}
function idlePose(t) { const br = Math.sin(t * 2.2); return { ...bowPose(t, { pos: E.V(0, 0, 0), yaw: 0, draw: 0, nock: false, aimUp: -1.05 + .03 * br, crouch: .14 + .03 * br, bowTilt: .35 }), twist: .25 } }
const PALf = st => E.PAL[st];
// ---------------- 3D effect volumes (MESH + TWEEN) ----------------
let X = null;
function make3D() {
  const T = E.THREE, V = E.V;
  const vs = `varying vec3 vN; varying vec3 vV; varying vec2 vUv; void main(){ vec4 wp = modelMatrix * vec4(position,1.); vN = normalize(mat3(modelMatrix) * normal); vV = normalize(cameraPosition - wp.xyz); vUv = uv; gl_Position = projectionMatrix * viewMatrix * wp; }`;
  // fresnel energy: bright rim, thin body, scrolling bands (Roblox: Neon/ForceField mesh + scrolling texture)
  const fres = () => new T.ShaderMaterial({ uniforms: { col: { value: new T.Color() }, a: { value: 1 }, t: { value: 0 }, pw: { value: 2 }, band: { value: 0 } }, transparent: true, depthWrite: false, blending: T.AdditiveBlending, side: T.DoubleSide, vertexShader: vs,
    fragmentShader: `uniform vec3 col; uniform float a,t,pw,band; varying vec3 vN; varying vec3 vV; varying vec2 vUv; void main(){ float f = 1. - abs(dot(normalize(vN), vV)); float r = pow(f, pw); float b = mix(1., .55 + .45 * sin(vUv.y * 28. - t * 26.), band); float e = smoothstep(0., .12, vUv.y) * smoothstep(1., .82, vUv.y); gl_FragColor = vec4(col * (r * .95 + .05) * b * a * mix(1., e, band), 1.); }` });
  const darkM = () => new T.MeshBasicMaterial({ color: 0x020309, transparent: true, opacity: .92, depthWrite: false });
  // bolt: teardrop lathe, tip at +Z
  const prof = [[0, -1], [.22, -.75], [.42, -.2], [.5, .2], [.34, .62], [.12, .9], [0, 1]].map(([r, y]) => new T.Vector2(r, y));
  const boltG = new T.LatheGeometry(prof, 14); boltG.rotateX(Math.PI / 2);
  const BOLT = E.pool(() => { const g = new T.Group(); const o = new T.Mesh(boltG, fres()); o.renderOrder = 4; const h = new T.Mesh(boltG, fres()); h.renderOrder = 4; h.scale.setScalar(1.7); const d = new T.Mesh(boltG, darkM()); d.renderOrder = 5; d.scale.set(.55, .55, .8); g.add(o, h, d); return g }, 30);
  // helix: 3 turns along +Z (0..1), uv.x = along; window shader reveals a moving head
  class Helix extends T.Curve { getPoint(u, out = new T.Vector3()) { const an = u * Math.PI * 6; return out.set(Math.cos(an), Math.sin(an), u) } }
  const hxMat = dark => new T.ShaderMaterial({ uniforms: { col: { value: new T.Color() }, a: { value: 1 }, head: { value: 1 }, len: { value: 1 } }, transparent: true, depthWrite: false, blending: dark ? T.NormalBlending : T.AdditiveBlending, side: T.DoubleSide,
    vertexShader: `varying vec2 vUv; void main(){ vUv = uv; gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.); }`,
    fragmentShader: `uniform vec3 col; uniform float a, head, len; varying vec2 vUv; void main(){ float d = head - vUv.x; if (d < 0. || d > len) discard; float k = 1. - d / len; ${dark ? 'gl_FragColor = vec4(vec3(.008,.01,.02), .9 * a * smoothstep(0., .3, k));' : 'gl_FragColor = vec4(col * (.2 + .9 * k * k) * a, 1.);'} }` });
  const hxG = new T.TubeGeometry(new Helix(), 120, .07, 6, false), hxGd = new T.TubeGeometry(new Helix(), 120, .032, 5, false);
  const HELIX = E.pool(() => { const g = new T.Group(); const m = new T.Mesh(hxG, hxMat(false)); m.renderOrder = 4; const d = new T.Mesh(hxGd, hxMat(true)); d.renderOrder = 5; g.add(m, d); return g }, 14);
  // cone: open funnel, apex at z=0, mouth at z=1
  const coneG = new T.CylinderGeometry(1, .04, 1, 28, 6, true); coneG.translate(0, .5, 0); coneG.rotateX(Math.PI / 2);
  const CONE = E.pool(() => { const m = new T.Mesh(coneG, fres()); m.material.uniforms.band.value = 1; m.material.uniforms.pw.value = 1.2; m.renderOrder = 3; return m }, 10);
  // torus shock with a black core
  const tG = new T.TorusGeometry(1, .055, 8, 56), tGd = new T.TorusGeometry(1, .024, 6, 56);
  const TOR = E.pool(() => { const g = new T.Group(); const m = new T.Mesh(tG, fres()); m.material.uniforms.pw.value = .8; m.renderOrder = 4; const d = new T.Mesh(tGd, darkM()); d.renderOrder = 5; g.add(m, d); return g }, 16);
  // lit crystals (instanced) and bright star shards (instanced)
  const crysG = new T.OctahedronGeometry(1, 0); crysG.scale(.32, 1, .32);
  const CRYS = new T.InstancedMesh(crysG, new T.MeshStandardMaterial({ color: 0x0a1026, roughness: .12, metalness: .75, flatShading: true, emissive: 0x1f4bff, emissiveIntensity: .45 }), 90); CRYS.instanceMatrix.setUsage(T.DynamicDrawUsage); CRYS.count = 0; CRYS.frustumCulled = false; E.scene.add(CRYS);
  const BITS = new T.InstancedMesh(new T.TetrahedronGeometry(1, 0), new T.MeshBasicMaterial({ color: 0xffffff }), 160); BITS.instanceMatrix.setUsage(T.DynamicDrawUsage); BITS.setColorAt(0, new T.Color()); BITS.count = 0; BITS.frustumCulled = false; E.scene.add(BITS);
  X = { BOLT, HELIX, CONE, TOR, CRYS, BITS, nC: 0, nB: 0, m: new T.Matrix4(), q: new T.Quaternion(), e: new T.Euler(), zA: V(0, 0, 1) };
}
function beginFrame() { if (!X || E.__ghosting) return; X.nC = X.nB = 0; X.CRYS.count = 0; X.BITS.count = 0; X.CRYS.instanceMatrix.needsUpdate = true; X.BITS.instanceMatrix.needsUpdate = true }
function orient(obj, dir, roll = 0) { obj.quaternion.setFromUnitVectors(X.zA, dir.clone().normalize()); if (roll) obj.quaternion.multiply(new E.THREE.Quaternion().setFromAxisAngle(X.zA, roll)) }
function bolt(pos, dir, len, rad, col, a, t) { if (a <= .01) return; const g = X.BOLT.get(); g.visible = true; g.position.copy(pos); orient(g, dir); g.scale.set(rad, rad, len); for (const m of g.children.slice(0, 2)) { m.material.uniforms.col.value.copy(col); m.material.uniforms.a.value = a * (m === g.children[1] ? .35 : 1); m.material.uniforms.t.value = t } g.children[2].material.opacity = .92 * Math.min(1, a) }
function helix(p0, dir, L, r, head, len, col, a, roll = 0) { if (a <= .01) return; const g = X.HELIX.get(); g.visible = true; g.position.copy(p0); orient(g, dir, roll); g.scale.set(r, r, L); for (const m of g.children) { const u = m.material.uniforms; u.col.value.copy(col); u.a.value = a; u.head.value = head; u.len.value = len } }
function cone(p, dir, L, R, col, a, t) { if (a <= .01) return; const m = X.CONE.get(); m.visible = true; m.position.copy(p); orient(m, dir); m.scale.set(R, R, L); const u = m.material.uniforms; u.col.value.copy(col); u.a.value = a; u.t.value = t }
function torus(p, normal, R, col, a, t = 0) { if (a <= .01) return; const g = X.TOR.get(); g.visible = true; g.position.copy(p); orient(g, normal); g.scale.setScalar(R); const u = g.children[0].material.uniforms; u.col.value.copy(col); u.a.value = a * .75; u.t.value = t; g.children[1].material.opacity = .9 * Math.min(1, a) }
function crys(p, dir, len, w = 1, roll = 0) { if (X.nC >= 90 || len <= .02) return; X.q.setFromUnitVectors(E.V(0, 1, 0), dir.clone().normalize()); if (roll) X.q.multiply(new E.THREE.Quaternion().setFromAxisAngle(E.V(0, 1, 0), roll)); X.m.compose(p.clone().addScaledVector(dir.clone().normalize(), len * .5), X.q, E.V(w * len * .9 + .1, len * .5, w * len * .9 + .1)); X.CRYS.setMatrixAt(X.nC++, X.m); X.CRYS.count = X.nC; X.CRYS.instanceMatrix.needsUpdate = true }
function bit(p, s, rx, ry, col) { if (X.nB >= 160 || s <= .005) return; X.q.setFromEuler(X.e.set(rx, ry, rx * .7)); X.m.compose(p, X.q, E.V(s, s, s)); X.BITS.setMatrixAt(X.nB, X.m); X.BITS.setColorAt(X.nB++, col); X.BITS.count = X.nB; X.BITS.instanceMatrix.needsUpdate = true; X.BITS.instanceColor.needsUpdate = true; E.addParts(1) }
// tumbling 3D debris with gravity that lands on the floor. kind: 'crys' (lit crystal) | 'bit' (bright shard)
function debris(t, t0, o) {
  const { V, rng, TAU } = E; const age = t - t0; if (age < 0 || age > o.life) return; const r = rng(o.seed); const base = (o.dir || V(0, 1, 0)).clone().normalize();
  const tmp = Math.abs(base.y) < .9 ? V(0, 1, 0) : V(1, 0, 0), u = tmp.cross(base).normalize(), w = base.clone().cross(u);
  for (let i = 0; i < o.n; i++) {
    const th = r() * TAU, ph = (o.spread ?? 1) * Math.acos(1 - r() * 2 * .5), sp = o.speed * (.45 + .8 * r()), sz = o.size * (.5 + .8 * r()), sx = r() * 9, sy = r() * 9;
    const d = base.clone().multiplyScalar(Math.cos(ph)).addScaledVector(u, Math.sin(ph) * Math.cos(th)).addScaledVector(w, Math.sin(ph) * Math.sin(th));
    const drag = o.drag ?? 1.2, dd = (1 - Math.exp(-drag * age)) / drag; const p = o.pos.clone().addScaledVector(d, sp * dd); p.y += .5 * (o.grav ?? -14) * age * age;
    let spin = age; if (p.y < .08) { p.y = .08; spin = Math.min(age, .5) } const k = age / o.life, s = sz * (1 - E.sm(.65, 1, k));
    if (o.kind === 'crys') crys(p, V(Math.sin(sx + spin * 7), Math.cos(sy + spin * 5), Math.sin(sx * 2)).normalize(), s * 1.6, .6); else bit(p, s, sx + spin * 9, sy + spin * 7, i % 3 ? o.col : o.col2 || o.col);
  }
}
// animated camera: keys [t, [px,py,pz], [tx,ty,tz]] with smooth blends
function camK(K) { return t => { const { V, sm } = E; let i = 0; while (i < K.length - 1 && t > K[i + 1][0]) i++; const a = K[i], b = K[Math.min(i + 1, K.length - 1)]; const k = b === a ? 0 : sm(a[0], b[0], t); const P = V(...a[1]).lerp(V(...b[1]), k), Q = V(...a[2]).lerp(V(...b[2]), k); return [P, Q] } }
const SK = st => st === 'A' ? 'shard' : st === 'B' ? 'star' : 'feather';
// ---------------- shared building blocks ----------------
// energy arrow in flight: FBX arrow + 3D bolt volume + style layer (A crystal wake, B star shards + beam, C helix wind)
function flight(t, t0, t1, p0, p1, st, seed, o = {}) {
  const { V, clamp, trail, P } = E; const pl = PALf(st); if (t < t0 || t > t1 + .02) return null;
  const arc = o.arc || 0, curve = o.curve || null;
  const at = tt => { const k = clamp((tt - t0) / (t1 - t0)); const p = p0.clone().lerp(p1, k); p.y += arc * 4 * k * (1 - k); if (curve) p.addScaledVector(curve, 4 * k * (1 - k)); return p };
  const k = clamp((t - t0) / (t1 - t0)); const head = at(t), dir = at(Math.min(t1, t + .01)).sub(at(Math.max(t0, t - .01))).normalize(); const sc = o.size || 1;
  if (k < 1) { E.arrowAt(head.clone().addScaledVector(dir, -1.7 * sc), dir, sc); bolt(head.clone().addScaledVector(dir, -.4 * sc), dir, 1.1 * sc, .3 * sc, pl.main, 1, t) }
  const tl = Math.min(.14, t - t0) + .001; const side = V(0, 1, 0).cross(dir).normalize(), up2 = side.clone().cross(dir).normalize();
  trail(t, tl, tt => { const p = at(tt); return { a: p.clone().addScaledVector(up2, .12 * sc), b: p.clone().addScaledVector(up2, -.12 * sc) } }, pl.hot, pl.main, .9);
  const r = E.rng(seed);
  if (st === 'A') { for (let i = 0; i < 4; i++) { const tt = t - i * .03; if (tt < t0) break; const p = at(tt).add(V(r() - .5, r() - .5, r() - .5).multiplyScalar(.5 * sc)); crys(p, dir.clone().add(V(r() - .5, r() - .5, r() - .5)), .35 * sc * (1 - i / 5), .7, r() * 6) } }
  else if (st === 'B') { for (let i = 0; i < 5; i++) { const tt = t - i * .028; if (tt < t0) break; const p = at(tt).addScaledVector(side, (r() - .5) * .7 * sc).addScaledVector(up2, (r() - .5) * .7 * sc); bit(p, .1 * sc * (1 - i / 6), tt * 20 + i, i, i % 2 ? pl.core : pl.main); P.star.add(p, .5 * sc * (1 - i / 6), pl.core, .9, 6); E.addParts(1) } }
  else { const L = Math.max(.6, at(t).distanceTo(p0)); const sp = Math.min(L, 4 * sc); helix(head.clone().addScaledVector(dir, -sp), dir, sp, .38 * sc, 1, .9, pl.main, .9, t * 22 + seed); P.feather.add(at(t - .04).addScaledVector(up2, -.2), .4 * sc, pl.core, .8, Math.floor(r() * 16), t * 6); E.addParts(1) }
  return head;
}
// release: muzzle cone + tori in 3D at the bow, string flash
function release(t, t0, st, seed, pw = 1) {
  const { V, burst, clamp, eo, lerp } = E; const pl = PALf(st), age = t - t0; if (age < 0 || age > .55) return;
  const p = bowTip(), f = arch.nock ? arch.nock.dir : E.heroFwd(); const k = clamp(age / .3);
  if (k < 1) { cone(p.clone().addScaledVector(f, -.2), f, lerp(.5, 2.2 * pw, eo(k)), lerp(.15, .6 * pw, eo(k)), pl.main, .8 * (1 - k), t); torus(p.clone().addScaledVector(f, lerp(.3, 1.8 * pw, eo(k))), f, lerp(.2, .6 * pw, eo(k)), pl.main, .9 * (1 - k), t) }
  burst(t, t0, { n: 1, seed, pos: p, speed: 0, life: .16, s0: .9 * pw, s1: 1.7 * pw, col: pl.core, kind: 'flash', frames: 1, a: .7 });
  burst(t, t0, { n: 5, seed: seed + 1, pos: p, dir: f, spread: .55, speed: 6, drag: 4, life: .45, s0: .45, s1: .1, col: pl.core, col2: pl.main, kind: SK(st), frames: st === 'B' ? 1 : 0, a: 1.1 });
  debris(t, t0, { n: Math.round(5 * pw), seed: seed + 2, pos: p, dir: f.clone().add(V(0, .4, 0)), spread: .6, speed: 5, grav: -9, life: .6, size: .1, kind: st === 'A' ? 'crys' : 'bit', col: pl.core, col2: pl.main });
  E.post.light = Math.max(E.post.light, 9 * (1 - age / .55)); E.post.lightCol.copy(pl.hot); E.post.lightPos.copy(p);
}
// impact: 3D shock tori around the hit axis, burst cone, tumbling debris, style volume
function hit(t, t0, pos, st, pw = 1, seed = 1, dir) {
  const { V, ring, burst, beam, sphere, decal, thorn, clamp, eo, lerp, sm, rng, P, TAU } = E; const pl = PALf(st), age = t - t0; if (age < 0) return; pw *= 1.3; const fl = Math.exp(-age * 9), pn = Math.min(pw, 1);
  dir = (dir || V(1, 0, 0)).clone().normalize(); const back = dir.clone().negate();
  E.crunch(t, t0, pos, st, pw, seed, back);
  burst(t, t0, { n: 1, seed, pos, speed: 0, life: .26, s0: 1.4 * pw, s1: 2.6 * pw, col: pl.main, kind: 'flash', frames: 1, a: .6 });
  const k = clamp(age / .4); if (k < 1) { torus(pos, dir, lerp(.3, 1.8 * pw, eo(k)), pl.main, .9 * (1 - k), t); torus(pos.clone().addScaledVector(dir, .5 * eo(k)), dir.clone().add(V(0, .7, 0)), lerp(.2, 1.3 * pw, eo(k)), pl.main, .6 * (1 - k), t); cone(pos.clone().addScaledVector(dir, -.4), dir, lerp(.4, 2.2 * pw, eo(k)), lerp(.2, 1 * pw, eo(k)), pl.main, .5 * (1 - k), t) }
  const sk = clamp(age / .3); if (sk < 1) sphere(pos, lerp(.3, 1.3 * pw, eo(sk)), pl.main, (1 - sk) * .7, 0, 0, t, 1);
  ring(V(pos.x, .06, pos.z), lerp(.4, 2.4 * pw, eo(clamp(age / .5))), pl.main, .8 * (1 - clamp(age / .5)), .12);
  E.post.bloom = Math.max(E.post.bloom, .9 + .4 * pw * fl);
  if (st === 'A') { // frost glass: lit crystal debris, black ice spikes grow out of the target, crystal cluster on the floor
    debris(t, t0, { n: Math.round(12 * pn), seed: seed + 11, pos, dir: back.clone().add(V(0, .5, 0)), spread: 1, speed: 8 * pw, life: 1.4, size: .22 * pw, kind: 'crys' });
    burst(t, t0, { n: Math.round(10 * pn), seed: seed + 12, pos, dir: back, spread: 1.1, speed: 9 * pw, drag: 2.5, grav: -9, life: .7, s0: .4, s1: .12, col: pl.core, col2: pl.main, kind: 'shard', a: 1.3, spin: 6 });
    const gk = clamp(age / .12) * (1 - sm(1, 1.5, age)); if (gk > 0) { const r = rng(seed + 13); for (let i = 0; i < 6; i++) { const d = V(r() - .5, r() * .9 + .1, r() - .5).add(back.clone().multiplyScalar(.6)).normalize(); thorn(pos.clone().addScaledVector(d, .2), d, (.6 + r() * .9) * pw * gk) } for (let i = 0; i < 7; i++) { const an = i / 7 * TAU + seed; crys(V(pos.x + Math.cos(an) * .9 * pw, 0, pos.z + Math.sin(an) * .9 * pw), V(Math.cos(an) * .5, 1, Math.sin(an) * .5), (.5 + r() * .7) * pw * gk, .8, an) } }
    decal('crack', V(pos.x, .03, pos.z), 1.8 * pw, pl.main, 1.1 * (1 - sm(.9, 1.8, age)), clamp(age / .15), seed);
    E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .16 * fl); E.post.sat = Math.min(E.post.sat, 1 - .25 * fl);
  } else if (st === 'B') { // starfall: star shards + a 3D constellation cage that snaps around the target, light pillar
    debris(t, t0, { n: Math.round(16 * pn), seed: seed + 11, pos, dir: back.clone().add(V(0, .6, 0)), spread: 1.2, speed: 9 * pw, life: 1.1, size: .12 * pw, kind: 'bit', col: pl.core, col2: pl.main });
    if (age < 1) { const r = rng(seed + 15); const pts = []; for (let i = 0; i < 7; i++) { const an = r() * TAU, el = r() * 1.6 - .5, d = (1.1 + r() * 1.2) * pw; pts.push(pos.clone().add(V(Math.cos(an) * d, el * d, Math.sin(an) * d))) } const a = (1 - age) * sm(0, .08, age);
      for (let i = 0; i < 6; i++) beam(pts[i], pts[i + 1], .15, pl.core, a, t); beam(pts[6], pts[0], .15, pl.main, a, t); for (const p of pts) { bit(p, .16, t * 4, t * 3, pl.core); P.star.add(p, .9, pl.core, a, 6); E.addParts(1) } }
    if (age < 1.2) E.pillar(V(pos.x, 0, pos.z), .5 * pw * (1 - age / 1.2) + .1, 7, pl.main, .55 * (1 - age / 1.2));
    decal('starsigil', V(pos.x, .03, pos.z), 2.2 * pw, pl.main, 1.1 * sm(0, .1, age) * (1 - sm(1, 2, age)), 1, age * .5 + seed);
    E.post.bri = Math.max(E.post.bri, .03 * fl); E.post.con = Math.max(E.post.con, 1 + .2 * fl);
  } else { // spirit wind: helix spirals climb around the target, gust tori, feathers, dust cone on the floor
    if (age < 1) for (let s = 0; s < 2; s++) helix(V(pos.x, 0, pos.z), V(0, 1, 0), 4.5 * pw, (1.3 - .3 * s) * pw, eo(clamp(age / .5)), .5, pl.main, .8 * (1 - age), age * 6 + s * 3);
    for (let i = 0; i < 3; i++) { const kk = clamp((age - i * .06) / .5); if (kk > 0 && kk < 1) torus(pos.clone().addScaledVector(dir, i * .8 * kk), dir, lerp(.3, (1.2 + i * .4) * pw, eo(kk)), pl.main, (1 - kk) * .7, t) }
    burst(t, t0, { n: Math.round(10 * pn), seed: seed + 11, pos, speed: 6 * pw, drag: 2.2, grav: -1.5, life: 1.2, s0: .55, s1: .4, col: pl.core, col2: pl.hot, kind: 'feather', a: 1.2, spin: 3 });
    const ck = clamp(age / .5); if (ck < 1) cone(V(pos.x, 0, pos.z), V(0, 1, 0), lerp(.3, 1.2, eo(ck)), lerp(.6, 2.6 * pw, eo(ck)), pl.main, .45 * (1 - ck), t);
    E.post.blur = Math.max(E.post.blur, .03 * fl); E.post.ctr.copy(E.screenOf(pos));
  }
}
// 3D mark: two crossed orbit tori + a spinning bolt pointing down + ground sigil
function mark(t, p, st, a, seed = 0) {
  const { V, decal, P } = E; const pl = PALf(st); if (a <= .01) return;
  torus(p, V(Math.sin(t * 2 + seed), 1, Math.cos(t * 2 + seed)), .75, pl.main, a, t); torus(p, V(Math.cos(t * 3), .3, Math.sin(t * 3)), .6, pl.hot, a * .8, t);
  bolt(p.clone().add(V(0, .9 + .15 * Math.sin(t * 6), 0)), V(0, -1, 0), .55, .22, pl.hot, a, t);
  P.glow.add(p, 1.4, pl.main, a * .4); E.addParts(1);
}
function reticle(t, p, st, a, R = 1.4) { const pl = PALf(st); if (a <= 0) return; E.decal(st === 'B' ? 'starsigil' : st === 'A' ? 'hexsigil' : 'runecircle', E.V(p.x, .04, p.z), R, pl.main, a * .9, 1, t * .8); torus(E.V(p.x, .08, p.z), E.V(0, 1, 0), R * 1.05, pl.hot, a * .7, t) }
// charge-up at the arrow tip: inward debris, contracting tori, growing bolt
function charge(t, t0, t1, st, seed, pw = 1) {
  const { V, sm, P, burst } = E; if (t < t0 || t > t1) return 0; const pl = PALf(st), k = sm(t0, t1, t), p = bowTip(), f = arch.nock ? arch.nock.dir : E.heroFwd();
  bolt(p, f, .5 + .9 * k * pw, .2 + .3 * k * pw, pl.main, k, t); P.glow.add(p, .8 + 2.2 * k * pw, pl.main, .4 * k); E.addParts(1);
  for (let i = 0; i < 3; i++) { const kk = ((t - t0) * 2.2 + i / 3) % 1; torus(p.clone().addScaledVector(f, .3), f.clone().add(V(0, .001, 0)), (1 - kk) * 1.4 * pw + .2, pl.main, .7 * k * kk, t) }
  burst(t, t0, { n: 16, seed, pos: p, inward: 2.6 * pw, speed: 0, life: .5, s0: .5, s1: .1, col: pl.core, kind: SK(st), frames: st === 'B' ? 1 : 0, a: k, delay: Math.max(.1, t1 - t0 - .4) });
  if (st === 'C') helix(p.clone().addScaledVector(f, -2), f, 2.6, .6 * (1 - k) + .25, 1, 1, pl.main, .8 * k, t * 18);
  E.post.ca = Math.max(E.post.ca, .2 * k); E.post.con = Math.max(E.post.con, 1 + .15 * k); return k;
}
// ---------------- aura + wind-up ----------------
function aura(t, st) {
  const { V, P } = E; const pl = PALf(st); E.hero.weapons[0].glow = .5 + .3 * Math.sin(t * 5); if (!BOW) return;
  const tp = BOW.tip.clone().multiplyScalar(BOW_SCALE), bp = BOW.tipBot.clone().multiplyScalar(BOW_SCALE); const top = E.wpt(0, tp.x, tp.y, tp.z), bot = E.wpt(0, bp.x, bp.y, bp.z);
  for (const [i, p] of [[0, top], [1, bot]]) { P.glow.add(p, .6 + .1 * Math.sin(t * 7 + i), pl.main, .45); E.addParts(1);
    if (st === 'A') P.shard.add(p.clone().add(V(0, Math.sin(t * 3 + i) * .1, 0)), .3, pl.core, .7, (i * 7 + Math.floor(t * 3)) % 16, t * 2);
    else if (st === 'B') P.star.add(p, .5 + .2 * Math.sin(t * 9 + i * 2), pl.core, .9, 6);
    else { const an = t * 5 + i * 3; P.feather.add(p.clone().add(V(Math.cos(an) * .3, .1, Math.sin(an) * .3)), .3, pl.hot, .6, i * 4, an) } E.addParts(1) }
}
function windup(t, st, wind) { const pl = PALf(st); E.hero.weapons[0].glow += 2 * wind; const tip = bowTip(); E.P.glow.add(tip, .5 + 1.2 * wind, pl.main, .25 * wind); E.addParts(1) }
// ---------------- moves ----------------
const MOVES = {}, HITS = {};
function setup(api) {
  E = api; const { V, kf, eo, win, sm, clamp, lerp, TAU, rng, burst, beam, decal, thorn, slab, sphere, P } = E; AH = V(-5, 0, 0);
  make3D(); installBow();
  const EN = [V(4.2, 0, -.2), V(6, 0, 1.6), V(6.4, 0, -2)];
  const chest = p => p.clone().add(V(-.4, 2.8, 0));
  const behind = [[-11.5, 4.2, 7.5], [-1, 2.6, 0]]; // 3/4 over-the-shoulder
  // AR1 TRIPLE SHOT -> split + detonate: two fast piercing shots stake the target with glowing shards, the third
  // is charged, splits into three spiralling bolts that hunt the stakes, and they detonate together.
  HITS.AR1 = [[.5, 0], [.86, 0], [1.62, 1]];
  MOVES.AR1 = { L: 2.6, camAt: camK([[0, [-11, 4, 7], [-1, 2.6, 0]], [1, [-9.5, 3.6, 6.2], [0, 2.6, 0]], [1.6, [-6, 4.8, 9.5], [2.5, 2.6, 0]], [2.6, [-6.5, 5, 10], [2.5, 2.4, 0]]]),
    pose(t) { const d = kf(t, [[0, .1], [.25, 1], [.32, 0, eo], [.45, .3], [.62, 1], [.68, 0, eo], [.8, .2], [1.32, 1.05], [1.38, 0, eo], [2, 0], [2.5, .1]]);
      return bowPose(t, { draw: d, crouch: kf(t, [[0, .16], [1.3, .32], [1.4, .12, eo], [2.4, .16]]), pos: AH.clone().add(V(-kf(t, [[0, 0], [.32, .12], [.5, 0], [.68, .12], [.86, 0], [1.38, .3, eo], [1.8, 0]]), 0, 0)) }) },
    fx(t, st) {
      const pl = PALf(st); const T0 = chest(EN[0]); const stakes = [T0.clone().add(V(0, .45, .35)), T0.clone().add(V(0, -.35, -.3))];
      E.enemy(0, EN[0], -Math.PI / 2, 0, kf(t, [[0, 0], [.5, -.15, eo], [.62, 0], [.86, .15, eo], [1, 0], [1.62, -.35, eo], [2.1, 0]]));
      if (t < .32 || (t > .45 && t < .68) || (t > .8 && t < 1.38)) nockDraw();
      [[.32, .5], [.68, .86]].forEach(([a, b], i) => { release(t, a, st, 10 + i); flight(t, a, b, bowTip(), stakes[i], st, 30 + i); hit(t, b, stakes[i], st, .55, 40 + i * 7, V(1, 0, 0));
        if (t > b && t < 1.75) { const s = stakes[i]; bolt(s.clone().add(V(-.5, 0, 0)), V(1, 0, 0), .7, .18, pl.hot, .9 + .1 * Math.sin(t * 20), t); torus(s, V(1, 0, 0), .35 + .05 * Math.sin(t * 14 + i), pl.main, .9, t) } });
      charge(t, .9, 1.38, st, 70, 1.2); release(t, 1.38, st, 12, 1.4);
      // split: one bolt to the midpoint, then three spiralling bolts (one per stake + centre)
      const mid = AH.clone().add(V(3.4, 3.1, 0)); flight(t, 1.38, 1.46, bowTip(), mid, st, 33, { size: 1.3 });
      const tg = [stakes[0], stakes[1], T0]; tg.forEach((p, i) => { const cv = V(0, [1.4, -1.2, 0][i], [1.8, -1.8, 0][i]); flight(t, 1.46, 1.62, mid, p, st, 34 + i, { curve: cv, size: .9 }) });
      if (t > 1.46 && t < 1.7) { const k = sm(1.46, 1.5, t) * (1 - sm(1.6, 1.7, t)); torus(mid, V(1, 0, 0), .9, pl.main, .7 * k, t); burst(t, 1.46, { n: 8, seed: 71, pos: mid, speed: 6, drag: 3, life: .4, s0: .5, s1: .1, col: pl.core, col2: pl.main, kind: SK(st), frames: st === 'B' ? 1 : 0, a: 1.2 }) }
      tg.forEach((p, i) => hit(t, 1.62 + i * .015, p, st, i === 2 ? 1.25 : .8, 50 + i * 9, V(1, 0, 0)));
    }, budget: 'שלוש מכניקות: חודר, פיצול, פיצוץ משותף. שיא ~60 חלקיקים, 3 חצי אנרגיה, 4 טבעות תלת-ממד, 2 ספירלות' };
  // AR2 PIERCING SHOT -> charge + pierce + knockback + trench: 3-stage charge (bow shakes, tori tighten), a huge bolt
  // tears a glowing trench through three enemies, knocks each back, marks them; the marks pop one after another.
  HITS.AR2 = [[1.32, 0], [1.4, 0], [1.5, 1], [2.25, 0]];
  MOVES.AR2 = { L: 3.2, camAt: camK([[0, [-8.5, 3.4, 5.5], [-3, 3, 0]], [1.2, [-8, 3.2, 4.8], [-3.2, 3, 0]], [1.3, [-9, 6, 12], [2.5, 2.4, 0]], [3.2, [-7, 6.5, 13], [3, 2.2, 0]]]),
    pose(t) { const d = kf(t, [[0, .1], [.3, .7], [1.2, 1.08], [1.25, 0, eo], [2.4, 0], [3, .1]]); const sh = t > .7 && t < 1.25 ? Math.sin(t * 60) * .02 * sm(.7, 1.2, t) : 0;
      return bowPose(t, { draw: d, crouch: kf(t, [[0, .12], [1.2, .34], [1.3, .1, eo], [2.8, .12]]), lean: kf(t, [[0, .05], [1.2, .2], [1.28, -.2, eo], [1.7, .05]]) + sh, pos: AH.clone().add(V(-kf(t, [[1.22, 0], [1.4, .7, eo], [2.4, .7], [3, 0]]), 0, 0)) }) },
    fx(t, st) {
      const pl = PALf(st); const xs = [V(1.2, 0, 0), V(3.8, 0, .1), V(6.4, 0, -.1)];
      xs.forEach((p, i) => { const hT = HITS.AR2[i][0]; const kb = kf(t, [[hT, 0], [hT + .25, 1.6 - i * .3, eo]]); E.enemy(i, p.clone().add(V(kb, 0, 0)), -Math.PI / 2, 0, -kf(t, [[hT, 0], [hT + .12, .4, eo], [hT + .6, .1]])) });
      if (t < 1.25) nockDraw(); const ck = charge(t, .2, 1.25, st, 77, 1.4);
      if (ck > .33) torus(bowTip(), E.heroFwd(), .6, pl.main, (ck > .66 ? 1 : .5) * .6, t); // charge stages
      const p0 = AH.clone().add(V(1.2, 3.1, 0)), p1 = V(13, 3.1, 0);
      release(t, 1.25, st, 90, 1.8); const head = flight(t, 1.25, 1.6, p0, p1, st, 91, { size: 1.8 });
      if (win(t, 1.25, 2.1)) { const a = 1 - sm(1.6, 2.1, t); const hp = head || p1; E.beam(p0, hp, 1, pl.main, a * .8, t); const L = hp.distanceTo(p0);
        for (let i = 0; i < 5; i++) { const z = (i + .5) / 5 * L; if (head && z > L) break; torus(p0.clone().add(V(z, 0, 0)), V(1, 0, 0), 1.1 + .3 * Math.sin(t * 20 + i), pl.main, a * .6, t) }
        if (st === 'C') helix(p0, V(1, 0, 0), L, 1, 1, 1, pl.main, a * .8, t * 10) }
      // trench: glowing groove + broken slabs along the shot
      const tk = sm(1.25, 1.6, t), ta = 1 - sm(2.6, 3.2, t); if (t > 1.25 && ta > 0) { for (let i = 0; i < 9; i++) { const x = AH.x + 2 + i * 1.6; if (x > AH.x + 2 + tk * 16) break; const r = rng(200 + i); slab(V(x, -.1, (r() > .5 ? 1 : -1) * (.7 + r() * .3)), (.5 + r() * .6) * ta, .45, r() * 3, (r() - .5) * .8); E.ring(V(x, .05, 0), .6, pl.main, .6 * ta, .2) }
        E.beam(V(AH.x + 2, .1, 0), V(AH.x + 2 + tk * 16, .1, 0), .6, pl.main, .7 * ta, t); }
      xs.forEach((p, i) => { const hT = HITS.AR2[i][0]; const hp = p.clone().add(V(kf(t, [[hT, 0], [hT + .25, 1.6 - i * .3, eo]]), 3.1, 0)); hit(t, hT, hp, st, i === 2 ? 1.2 : .8, 120 + i * 9, V(1, 0, 0));
        const ma = sm(hT + .1, hT + .3, t) * (1 - sm(2.2 + i * .08, 2.3 + i * .08, t)); mark(t, hp.clone().add(V(0, 2.1, 0)), st, ma, i);
        if (t > 2.25 + i * .08) hit(t, 2.25 + i * .08, hp.clone().add(V(0, .6, 0)), st, .55, 160 + i, V(0, -1, 0)) });
    }, budget: 'ארבע מכניקות: טעינה בשלבים, חודר, הדיפה, תעלה על הרצפה (וסימון שמתפוצץ). שיא ~70 חלקיקים' };
  // AR3 NET -> pull + root + collapse: the net arrow bursts into a 3D cage dome, pulls the nearby enemies into the
  // centre, pins them for 1.5 s, then the cage collapses into a shockwave.
  HITS.AR3 = [[.78, 0], [2.3, 1]];
  MOVES.AR3 = { L: 3.1, camAt: camK([[0, [-9, 5, 10], [0, 2.4, 0]], [.8, [-6, 6.5, 12], [3.8, 2.2, 0]], [2.2, [-3, 7, 12.5], [4.6, 2, 0]], [3.1, [-4, 6.5, 12], [4.6, 2, 0]]]),
    pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.32, 1], [.4, 0, eo], [2.6, 0], [3, .1]]), aimUp: kf(t, [[0, 0], [.3, .3], [.6, .1], [1.2, 0]]), crouch: .2 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.6, 0, 0); const start = [V(3.2, 0, -2.6), V(6.6, 0, 2.2), V(6.8, 0, -2)], endp = [V(3.9, 0, -.9), V(5.6, 0, .9), V(5.7, 0, -1)];
      const pull = sm(.8, 1.3, t); const pin = t > 1.3 && t < 2.3 ? Math.sin(t * 24) * .06 : 0; const col = sm(2.2, 2.32, t);
      start.forEach((p, i) => E.enemy(i, p.clone().lerp(endp[i], eo(pull)), -Math.PI / 2 + i * .3, kf(t, [[.8, 0], [1.1, .25], [1.4, 0]]), pin + kf(t, [[2.3, 0], [2.45, .5, eo], [3, .2]]) * (i % 2 ? 1 : -1)));
      if (t < .4) nockDraw(); release(t, .4, st, 300);
      const top = C0.clone().add(V(0, 5, 0)); flight(t, .4, .76, bowTip(), top, st, 301, { arc: 1.6 });
      const open = sm(.76, .9, t), live = 1 - col; const R = lerp(.6, 3.2, open) * (1 - .55 * col);
      if (t > .76 && live > 0) { // geodesic cage: 3 latitude tori + 8 meridian beams + knot crystals/bits
        for (let j = 1; j <= 3; j++) { const el = j / 4 * Math.PI / 2, y = Math.sin(el) * R * 1.1, rr = Math.cos(el) * R; torus(C0.clone().add(V(0, y + .1, 0)), V(0, 1, 0), rr, pl.main, live * (.6 + .15 * Math.sin(t * 12 + j)), t) }
        const pts = (i, j) => { const an = i / 8 * TAU + t * .4 * (1 - col), el = j / 4 * Math.PI / 2; return C0.clone().add(V(Math.cos(an) * Math.cos(el) * R, Math.sin(el) * R * 1.1 + .1, Math.sin(an) * Math.cos(el) * R)) };
        for (let i = 0; i < 8; i++) { for (let j = 0; j < 4; j++) E.beam(pts(i, j), pts(i, j + 1), .14, pl.main, live * .9, t + i); if (st === 'A') crys(pts(i, 1), V(0, 1, 0), .5 * open, .7, i); else bit(pts(i, 2), .14, t * 3 + i, i, pl.core) }
        torus(C0.clone().add(V(0, .08, 0)), V(0, 1, 0), R, pl.hot, live, t); reticle(t, C0, st, live * open, R * .95);
        if (pull > 0 && pull < 1) for (let i = 0; i < 3; i++) { const ep = start[i].clone().lerp(endp[i], eo(pull)).add(V(0, 2.4, 0)); E.beam(ep, C0.clone().add(V(0, 2.4, 0)), .25, pl.hot, .8 * (1 - pull), t); burst(t, .8, { n: 6, seed: 330 + i, pos: ep, dir: C0.clone().sub(ep).normalize(), spread: .3, speed: 6, drag: 3, life: .45, s0: .5, s1: .1, col: pl.core, kind: SK(st), frames: st === 'B' ? 1 : 0, a: 1 }) }
        if (st === 'C') helix(V(C0.x, 0, C0.z), V(0, 1, 0), 4, R * .9, 1, 1, pl.main, live * .6, t * 4) }
      hit(t, .78, top.clone().add(V(0, -1, 0)), st, .7, 310, V(0, -1, 0));
      // collapse: everything crushes to the centre, one big shockwave + black core
      hit(t, 2.3, C0.clone().add(V(0, 1.6, 0)), st, 1.5, 320, V(0, -1, 0));
      const ck = clamp((t - 2.3) / .5); if (ck > 0 && ck < 1) { torus(V(C0.x, .2, C0.z), V(0, 1, 0), lerp(.5, 6, eo(ck)), pl.hot, 1.2 * (1 - ck), t); E.rockBurst && E.rockBurst(t, 2.3, { n: 10, seed: 321, pos: V(C0.x, 0, C0.z), speed: 6, up: 8, life: 1.1, size: .3 }) }
    }, budget: 'שלוש מכניקות: משיכה, הצמדה, קריסה עם גל הדף. שיא ~55 חלקיקים, כלוב תלת-ממד מ-3 טבעות ו-32 קרניים' };
  // AR4 ARROW RAIN -> zone + waves + detonate: a sky vortex opens, three waves of bolts fall at a slant and stay in
  // the ground as a crystal/star/wind fence that slows; the last wave detonates every stake.
  HITS.AR4 = [[.95, 0], [1.45, 0], [1.95, 0], [2.55, 1]];
  MOVES.AR4 = { L: 3.4, camAt: camK([[0, [-10, 3.2, 8], [-2, 4, 0]], [.6, [-9, 4, 9], [1, 6, 0]], [1, [-3.5, 6, 15], [4.6, 3.4, 0]], [3.4, [-2, 6.5, 14.5], [4.6, 3, 0]]]),
    pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.25, 1], [.32, 0, eo], [2.9, 0], [3.3, .1]]), aimUp: kf(t, [[0, 0], [.2, 1], [.6, 1], [1, .1]]), crouch: .2, lean: .05 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.6, 0, 0); const sl = t > .95 && t < 2.55 ? .4 : 0; E.enemy(0, C0.clone().add(V(-.4, 0, -.6)), -Math.PI / 2, 0, Math.sin(t * (18 - sl * 20)) * .05 * (t > .95 ? 1 : 0)); E.enemy(1, C0.clone().add(V(1.6, 0, 1.8)), -Math.PI / 2.3, 0, kf(t, [[2.55, 0], [2.7, .4, eo], [3.2, .15]]));
      if (t < .32) nockDraw(); release(t, .32, st, 400); flight(t, .32, .62, bowTip(), C0.clone().add(V(-2, 11, 0)), st, 401);
      const sky = C0.clone().add(V(0, 8, 0)), sa = sm(.6, .85, t) * (1 - sm(2.9, 3.4, t));
      if (sa > 0) { cone(sky.clone().add(V(0, 2.5, 0)), V(0, -1, 0), 3, 3.6, pl.main, sa * .8, t); torus(sky, V(0, 1, 0), 3.8, pl.main, sa, t); torus(sky.clone().add(V(0, -.6, 0)), V(0, 1, 0), 2.6, pl.main, sa * .8, t);
        if (st === 'C') helix(sky.clone().add(V(0, 2.4, 0)), V(0, -1, 0), 2.6, 3, 1, 1, pl.hot, sa, t * 5); E.P.glow.add(sky, 6, pl.main, .08 * sa); E.addParts(1); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .1 * sa) }
      reticle(t, C0, st, sm(.6, .8, t) * (1 - sm(2.9, 3.4, t)), 3.8);
      const stakes = [];
      for (const [p0, b] of HITS.AR4.slice(0, 3)) { const r = rng(Math.round(p0 * 100)); for (let i = 0; i < 6; i++) { const an = r() * TAU, d = 1.2 + r() * 2.4, land = C0.clone().add(V(Math.cos(an) * d, 0, Math.sin(an) * d)), tl = p0 + (r() - .5) * .14;
          flight(t, tl - .22, tl, land.clone().add(V(-2, 7.6, -.8)), land.clone().add(V(0, .4, 0)), st, 410 + i + p0 * 10, { size: .8 }); stakes.push([land, tl, an]);
          const age = t - tl; if (age > 0 && age < .35) { torus(land.clone().setY(.08), V(0, 1, 0), lerp(.1, 1, eo(age / .35)), pl.hot, 1 - age / .35, t); debris(t, tl, { n: 3, seed: i + p0 * 31, pos: land.clone().setY(.2), dir: V(0, 1, 0), spread: .6, speed: 5, life: .6, size: .1, kind: st === 'A' ? 'crys' : 'bit', col: pl.core, col2: pl.main }) } }
        hit(t, p0, C0.clone().add(V(-.4, 1.4, -.6)), st, .6, 420 + p0 * 10, V(.3, -1, .2)) }
      // the fence: each landed stake stays (arrow + style volume) until the detonation
      const det = 2.55; stakes.forEach(([land, tl, an], i) => { if (t < tl) return; const a = t < det ? 1 : 1 - sm(det, det + .15, t); if (a <= 0) return;
        if (t < det + .1) E.arrowAt(land.clone().add(V(.36, .9, .15)), V(-.38, -1, -.15).normalize(), .8);
        if (st === 'A') crys(land, V(Math.cos(an) * .3, 1, Math.sin(an) * .3), .9 * a * sm(tl, tl + .1, t), .8, an); else if (st === 'B') { E.pillar(land, .12, 1.6 * a, pl.main, .7 * a); bit(land.clone().add(V(0, 1.7, 0)), .14 * a, t * 3, i, pl.core) } else helix(land, V(0, 1, 0), 1.6, .35, 1, 1, pl.hot, .7 * a, t * 8 + i);
        if (t > det && t < det + .5) burst(t, det + (i % 4) * .02, { n: 3, seed: 470 + i, pos: land.clone().setY(.6), dir: V(0, 1, 0), spread: .5, speed: 7, drag: 2, life: .5, s0: .6, s1: .1, col: pl.core, col2: pl.main, kind: SK(st), frames: st === 'B' ? 1 : 0, a: 1.2 }) });
      if (t > 1 && t < det) E.ring(V(C0.x, .05, C0.z), 3.6, pl.main, .35 + .1 * Math.sin(t * 8), .5); // slow zone
      hit(t, det, C0.clone().add(V(.4, 1.6, .4)), st, 1.6, 480, V(0, -1, 0));
      const dk = clamp((t - det) / .55); if (dk > 0 && dk < 1) { torus(V(C0.x, .3, C0.z), V(0, 1, 0), lerp(1, 6.5, eo(dk)), pl.hot, 1.3 * (1 - dk), t); cone(V(C0.x, 0, C0.z), V(0, 1, 0), lerp(1, 5, eo(dk)), lerp(2, 5, eo(dk)), pl.main, .9 * (1 - dk), t) }
    }, budget: 'ארבע מכניקות: אזור שמאט, שלושה גלים, גדר שנשארת ברצפה, פיצוץ של כל הגדר. שיא ~75 חלקיקים, 18 חצים' };
  // AR5 BACK LEAP -> dash + trap + aerial shot: drops a spinning trap crystal at take-off, fires a downward shot
  // mid-air while flipping back, the enemy steps on the trap and it erupts.
  HITS.AR5 = [[.62, 0], [1.25, 1]];
  MOVES.AR5 = { L: 2.5, camAt: camK([[0, [-4, 4, 12], [1, 2.4, 0]], [.5, [-6, 5, 13], [-1.5, 3.2, 0]], [1.1, [-3, 5, 13], [0, 2, 0]], [2.5, [-2.5, 5.5, 13.5], [.5, 2, 0]]]),
    pose(t) { const k = sm(.22, .78, t), x = lerp(1.8, -7.2, eo(k)) + (t > .78 ? -kf(t, [[.78, 0], [1, .6, eo]]) : 0), y = Math.sin(Math.PI * k) * 2.8; const air = t > .2 && t < .8;
      return bowPose(t, { pos: V(x, y, 0), draw: kf(t, [[0, .1], [.2, 0], [.42, 1], [.48, 0, eo], [1, 0], [1.4, .6], [2.4, .1]]), aimUp: kf(t, [[0, 0], [.35, -.55], [.5, -.5], [.8, 0]]), crouch: kf(t, [[0, .1], [.18, .55], [.24, .1, eo], [.78, .7], [1, .3], [1.6, .15]]), lean: kf(t, [[0, .05], [.2, .25], [.3, -.3], [.6, -.2], [.82, .25], [1.1, .08]]), pitch: air ? -.6 * Math.sin(Math.PI * k) : 0, liftR: air ? .4 : 0, liftL: air ? .7 : 0 }) },
    fx(t, st) {
      const pl = PALf(st); const trap = V(1.4, 0, 0); const step = sm(.9, 1.25, t); E.enemy(0, V(4.4, 0, 0).lerp(V(1.9, 0, 0), step), -Math.PI / 2, kf(t, [[0, 0], [.15, .25], [.5, 0], [1.25, 0], [1.4, -.35, eo], [2.2, -.15]]), 0);
      // take-off gust + afterimages along the leap arc
      const arcP = tt => { const k = sm(.22, .78, tt); return V(lerp(1.8, -7.2, eo(k)), Math.sin(Math.PI * k) * 2.8 + 2.6, 0) };
      const age = t - .22; if (age > 0 && age < .6) { const k = age / .6; torus(V(1.8, .1, 0), V(0, 1, 0), lerp(.4, 3.4, eo(k)), pl.hot, 1.2 * (1 - k), t); cone(V(1.8, 0, 0), V(-1, .5, 0).normalize(), lerp(.5, 3, eo(k)), lerp(.4, 1.8, eo(k)), pl.main, .8 * (1 - k), t); E.crunch(t, .22, V(1.8, 1, 0), st, .6, 502, V(1, 0, 0)) }
      if (win(t, .22, .95)) { for (let i = 0; i < 5; i++) { const tt = t - i * .06; if (tt < .24) break; sphere(arcP(tt), 1.05, pl.main, .45 * (1 - i / 5), 0, 0, t, 1.9) }
        E.trail(t, .25, tt => { const p = arcP(tt); return { a: p.clone().add(V(0, 1.4, 0)), b: p.clone().add(V(0, -1.6, 0)) } }, pl.core, pl.main, 1 - sm(.7, .95, t));
        if (st === 'C') helix(arcP(.25), arcP(Math.min(t, .78)).sub(arcP(.25)).normalize(), Math.max(.3, arcP(Math.min(t, .78)).distanceTo(arcP(.25))), 1.2, 1, 1, pl.hot, 1 - sm(.7, .95, t), t * 9) }
      // the trap: spinning crystal/star/vortex mine, armed until the enemy steps in
      const ta = sm(.25, .4, t) * (1 - sm(1.25, 1.3, t));
      if (ta > 0) { const sp = t * 6; if (st === 'A') for (let i = 0; i < 5; i++) { const an = sp + i / 5 * TAU; crys(trap.clone().add(V(Math.cos(an) * .4, .1, Math.sin(an) * .4)), V(Math.cos(an) * .4, 1, Math.sin(an) * .4), .7 * ta, .8, an) } else if (st === 'B') { bit(trap.clone().add(V(0, .6, 0)), .4 * ta, sp, sp * .7, pl.core); torus(trap.clone().add(V(0, .6, 0)), V(Math.sin(sp), 1, Math.cos(sp)), .7, pl.main, ta, t) } else cone(trap, V(0, 1, 0), 1.2, .9, pl.main, ta, t * 3);
        torus(trap.clone().add(V(0, .08, 0)), V(0, 1, 0), 1.2 + .1 * Math.sin(t * 10), pl.hot, ta * .9, t); E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'starsigil' : 'runecircle', V(trap.x, .04, trap.z), 1.4, pl.main, ta, 1, t) }
      // aerial shot at the apex, straight down at the enemy's feet
      if (t < .48 && t > .3) nockDraw(); release(t, .48, st, 505); flight(t, .48, .62, arcP(.48).add(V(.8, 0, 0)), V(4.2, .5, 0), st, 506); hit(t, .62, V(4.2, 1.2, 0), st, .6, 507, V(1, -1, 0));
      // trap eruption
      hit(t, 1.25, trap.clone().add(V(0, 1.4, 0)), st, 1.3, 520, V(0, 1, 0)); const ek = clamp((t - 1.25) / .6); if (ek > 0 && ek < 1) { cone(trap, V(0, 1, 0), lerp(.5, 6, eo(ek)), lerp(.5, 1.6, eo(ek)), pl.main, (1 - ek), t); E.pillar(trap, .8 * (1 - ek) + .1, 6, pl.main, .6 * (1 - ek)) }
      if (st === 'A' && t > 1.25) { const gk = sm(1.25, 1.35, t) * (1 - sm(2, 2.4, t)); for (let i = 0; i < 9; i++) { const an = i / 9 * TAU; crys(trap.clone().add(V(Math.cos(an) * .9, 0, Math.sin(an) * .9)), V(Math.cos(an) * .5, 1, Math.sin(an) * .5), (1.2 + (i % 3) * .4) * gk, .8, an) } }
    }, budget: 'שלוש מכניקות: קפיצה, מלכודת, ירייה מהאוויר. שיא ~45 חלקיקים, מלכודת תלת-ממד, 5 צלליות' };
  // AR6 FAN VOLLEY -> multishot + ricochet + slow: five bolts fan out, each one that hits ricochets once to the next
  // enemy, and a cold/star/wind cone stays on the ground and slows.
  HITS.AR6 = [[.66, 1], [.98, 0]];
  MOVES.AR6 = { L: 2.7, camAt: camK([[0, [-12, 6, 6], [0, 2, 0]], [.5, [-10, 8, 4], [1.5, 1.5, 0]], [1, [-6, 10, 9], [3, 1, 0]], [2.7, [-6, 10.5, 9.5], [3, 1, 0]]]),
    pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.38, 1], [.45, 0, eo], [2.1, 0], [2.6, .1]]), bowTilt: kf(t, [[0, .12], [.3, 1.25], [.6, 1.25], [1, .12]]), crouch: .25, twist: kf(t, [[0, 0], [.3, .2], [.45, -.2, eo], [.9, 0]]) }) },
    fx(t, st) {
      const pl = PALf(st); const tg = [V(4, 0, -3.6), V(3.4, 0, -1.5), V(3, 0, .5), V(3.6, 0, 2.5), V(4.4, 0, 4.2)]; const en = [tg[1], tg[2], tg[3]].map(p => p.clone().add(V(.6, 0, 0)));
      const slow = sm(.7, .9, t) * (1 - sm(2.2, 2.7, t));
      en.forEach((p, i) => E.enemy(i, p, -Math.PI / 2, 0, -kf(t, [[.66, 0], [.8, .25, eo], [1.4, .05]]) + Math.sin(t * 3) * .02 * slow));
      if (t < .45) { nockDraw(); if (t > .25) for (let i = -2; i <= 2; i++) E.arrowAt(arch.nock ? arch.nock.tail.clone() : V(), V(1, 0, i * .18).normalize(), 1) }
      release(t, .45, st, 600, 1.5); const p0 = bowTip();
      tg.forEach((p, i) => { const hp = p.clone().add(V(0, 2.4, 0)); flight(t, .45, .66, p0, hp, st, 610 + i); if (i >= 1 && i <= 3) hit(t, .66 + i * .012, hp, st, .75, 620 + i * 5, hp.clone().sub(p0)); else if (t > .66) E.arrowAt(hp.clone().add(V(1.5, -2.2, 0)), V(.5, -1, 0).normalize(), 1) });
      // ricochets: 1 -> 2 -> 3 -> back to 1, short arcing bolts with beams between the enemies
      for (let i = 0; i < 3; i++) { const a = en[i].clone().add(V(0, 2.6, 0)), b = en[(i + 1) % 3].clone().add(V(0, 2.6, 0)); flight(t, .74 + i * .04, .98 + i * .03, a, b, st, 640 + i, { arc: .8, size: .7 }); const ba = sm(.74, .8, t) * (1 - sm(1.2, 1.5, t)); if (ba > 0) E.beam(a, b, .2, pl.hot, ba * .6, t); hit(t, .98 + i * .03, b, st, .5, 650 + i * 3, b.clone().sub(a)) }
      // the fan on the floor: a flat 3D cone wedge + 3 tori that keep slowing
      const fk = sm(.45, .62, t) * (1 - sm(2.2, 2.7, t)); if (fk > 0) { const d = V(1, 0, 0); cone(p0.clone().setY(.15), d, 9, 4.2, pl.main, fk * .55, t); for (let i = -2; i <= 2; i++) E.beam(p0.clone().setY(.1), tg[i + 2].clone().setY(.1), .3, i ? pl.main : pl.core, fk * .7, t) }
      en.forEach((p, j) => { if (slow <= 0) return; torus(p.clone().add(V(0, .3 + ((t * .8 + j * .3) % 1) * 3, 0)), V(0, 1, 0), 1.2, pl.main, slow * .8, t); if (st === 'A') for (let i = 0; i < 4; i++) { const an = i / 4 * TAU + j; crys(p.clone().add(V(Math.cos(an) * .9, 0, Math.sin(an) * .9)), V(0, 1, 0), .6 * slow, .7, an) } else bit(p.clone().add(V(0, 1 + ((t * 1.5 + j * .3) % 1) * 2.5, 0)), .15, t * 4, j, pl.core) });
    }, budget: 'שלוש מכניקות: חמישה חצים, ריקושט בין האויבים, אזור שמאט. שיא ~65 חלקיקים' };
  // AR7 HUNTER'S MARK -> mark + amplify + chain-on-kill: a long homing shot locks a 3D orbit mark on the target, a
  // tether links archer and prey (+35% damage), on the kill the mark bursts and a homing bolt carries it to the next.
  HITS.AR7 = [[.86, 1], [1.5, 0], [2.1, 1]];
  MOVES.AR7 = { L: 3.3, camAt: camK([[0, [-10.5, 4, 7], [0, 2.8, 0]], [.9, [-4, 5.5, 12], [3.5, 3, 0]], [1.6, [-2, 6.5, 13], [5.5, 3, 1]], [3.3, [-1, 6.5, 13], [6, 3, 1.2]]]),
    pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.62, 1.05], [.7, 0, eo], [2.7, 0], [3.2, .1]]), aimUp: kf(t, [[0, 0], [.6, .06], [.7, .1], [1, 0]]), crouch: kf(t, [[0, .12], [.6, .3], [.75, .15]]) }) },
    fx(t, st) {
      const pl = PALf(st); const e0 = V(4.8, 0, -.4), e1 = V(7.4, 0, 2.8); const dead = sm(1.5, 1.8, t);
      E.enemy(0, e0, -Math.PI / 2, kf(t, [[1.5, 0], [1.8, -.5]]), 0, 1 - dead * .999); E.enemy(1, e1, -Math.PI / 1.7, 0, kf(t, [[2.1, 0], [2.25, -.35, eo], [2.8, -.1]]));
      if (t < .7) nockDraw(); charge(t, .1, .7, st, 702, .9); release(t, .7, st, 700, 1.3); flight(t, .7, .86, bowTip(), e0.clone().add(V(-.3, 2.9, 0)), st, 701, { curve: V(0, .8, -.6) });
      hit(t, .86, e0.clone().add(V(-.3, 2.9, 0)), st, 1, 710, V(1, 0, 0));
      const m0 = e0.clone().add(V(0, 5, 0)), m1 = e1.clone().add(V(0, 5, 0)); const ma = sm(.9, 1.05, t) * (1 - sm(1.5, 1.6, t));
      mark(t, m0, st, ma, 1); E.decal('hexsigil', V(e0.x, .04, e0.z), 2, pl.main, ma, 1, t);
      if (ma > 0) { const hp = E.hand(-1).hp; E.beam(hp, e0.clone().add(V(0, 2.8, 0)), .15, pl.main, ma * .6, t, .3); burst(t, .95, { n: 6, seed: 715, pos: e0.clone().add(V(0, 2.8, 0)), speed: 1.5, drag: 1, life: .6, s0: .4, s1: .1, col: pl.core, kind: SK(st), frames: st === 'B' ? 1 : 0, a: ma }) }
      // team shots (amplified) hit the marked one, then it dies and bursts
      [[1.05, V(-2, 2, 6)], [1.2, V(-2, 2, -6)], [1.32, V(0, 8, 4)]].forEach(([tt, from], i) => { const tgt = e0.clone().add(V(0, 2.6 + i * .2, 0)); E.trail(t, .12, s => { const k = clamp((s - (tt - .15)) / .15); return { a: from.clone().lerp(tgt, k).add(V(0, .08, 0)), b: from.clone().lerp(tgt, k).add(V(0, -.08, 0)) } }, pl.core, pl.main, win(t, tt - .15, tt + .05) ? 1 : 0); hit(t, tt, tgt, st, .45, 730 + i, tgt.clone().sub(from)) });
      hit(t, 1.5, e0.clone().add(V(0, 2.2, 0)), st, 1, 740, V(0, 1, 0)); if (t > 1.5) debris(t, 1.5, { n: 14, seed: 741, pos: e0.clone().add(V(0, 2.4, 0)), dir: V(0, 1, 0), spread: 1.2, speed: 7, life: 1.6, size: .3, kind: st === 'A' ? 'crys' : 'bit', col: pl.core, col2: pl.main });
      // the mark jumps: homing bolt along an arc to the next prey
      const jk = clamp((t - 1.6) / .5); if (jk > 0 && jk < 1) { const p = m0.clone().lerp(m1, eo(jk)); p.y += Math.sin(Math.PI * jk) * 3; const d = m1.clone().sub(m0).normalize(); bolt(p, d.clone().add(V(0, Math.cos(Math.PI * jk) * .8, 0)).normalize(), .9, .3, pl.hot, 1, t);
        E.trail(t, .25, tt => { const k = eo(clamp((tt - 1.6) / .5)), q = m0.clone().lerp(m1, k); q.y += Math.sin(Math.PI * k) * 3; return { a: q.clone().add(V(0, .18, 0)), b: q.clone().add(V(0, -.18, 0)) } }, pl.core, pl.main, 1); if (st === 'C') helix(m0, d, m0.distanceTo(m1), .5, jk, .5, pl.hot, 1, t * 10) }
      hit(t, 2.1, e1.clone().add(V(0, 3, 0)), st, .9, 760, V(.3, -1, .3)); const m2 = sm(2.1, 2.25, t) * (1 - sm(2.9, 3.3, t)); mark(t, m1, st, m2, 2); E.decal('hexsigil', V(e1.x, .04, e1.z), 2, pl.main, m2, 1, -t);
    }, budget: 'שלוש מכניקות: סימון, בונוס נזק לכל הקבוצה, קפיצה של הסימון כשהאויב מת. שיא ~55 חלקיקים' };
  // AR8 ARROW STORM -> channel + zone + mark synergy + finisher: the archer fires into a 3D vortex that spins above
  // the area; arrows spiral down for 2 s (marked enemies take double, bigger bolts), then a giant bolt drops from
  // the eye of the storm.
  HITS.AR8 = [[1.1, 0], [1.6, 0], [2.1, 0], [3.05, 1]];
  MOVES.AR8 = { L: 4, camAt: camK([[0, [-10, 3, 7], [-3, 5, 0]], [.7, [-8, 4, 9], [1, 8, 0]], [1.1, [-4, 6, 16], [4.4, 4.6, 0]], [2.9, [-2.5, 7, 16], [4.4, 4.4, 0]], [3.1, [-4, 7, 13], [4.4, 2, 0]], [4, [-4.5, 7, 13.5], [4.4, 2, 0]]]),
    pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.32, 1.05], [.4, 0, eo], [3.5, 0], [3.9, .1]]), aimUp: kf(t, [[0, 0], [.25, 1.1], [.7, 1.1], [1.1, .1]]), crouch: kf(t, [[0, .15], [.3, .35], [.45, .1, eo], [3, .15]]), lean: .05 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.4, 0, 0); const ep = [C0.clone().add(V(-.6, 0, -1.2)), C0.clone().add(V(1.4, 0, 1.6)), C0.clone().add(V(2, 0, -2.4))];
      ep.forEach((p, i) => E.enemy(i, p, -Math.PI / (2 + i * .3), 0, t > 1 && t < 3.05 ? Math.sin(t * (17 + i * 3)) * .05 : kf(t, [[3.05, 0], [3.2, .45 * (i % 2 ? 1 : -1), eo], [4, .2]])));
      if (t < .4) nockDraw(); charge(t, 0, .4, st, 799, 1); release(t, .4, st, 800, 1.6); flight(t, .4, .7, bowTip(), C0.clone().add(V(-1.5, 12, 0)), st, 801, { size: 1.3 });
      mark(t, ep[0].clone().add(V(0, 5, 0)), st, 1 - sm(3.3, 3.8, t), 3);
      const sky = C0.clone().add(V(0, 8.5, 0)), sa = sm(.7, 1, t) * (1 - sm(3.3, 3.9, t)), spin = t * 1.6;
      if (sa > 0) { cone(sky.clone().add(V(0, 3, 0)), V(0, -1, 0), 4, 5.5, pl.main, sa * .7, t); cone(sky.clone().add(V(0, 1.4, 0)), V(0, -1, 0), 2.6, 3.4, pl.hot, sa * .6, -t);
        for (let i = 0; i < 3; i++) torus(sky.clone().add(V(0, -i * .7, 0)), V(Math.sin(spin + i) * .15, 1, Math.cos(spin + i) * .15), 5.6 - i * 1.4, pl.main, sa, t);
        helix(sky.clone().add(V(0, 3.4, 0)), V(0, -1, 0), 3.4, 4.2, 1, 1, st === 'C' ? pl.hot : pl.main, sa * (st === 'C' ? 1 : .5), spin * 2);
        if (st === 'A') for (let i = 0; i < 8; i++) { const an = spin + i / 8 * TAU; crys(sky.clone().add(V(Math.cos(an) * 5, .3 * Math.sin(an * 3), Math.sin(an) * 5)), V(Math.cos(an), 0, Math.sin(an)), .8 * sa, .7, an) } else if (st === 'B') for (let i = 0; i < 10; i++) { const an = spin * 1.3 + i / 10 * TAU; bit(sky.clone().add(V(Math.cos(an) * 4.4, .4 * Math.sin(an * 2), Math.sin(an) * 4.4)), .2 * sa, t * 4, i, i % 2 ? pl.core : pl.main) }
        E.P.glow.add(sky, 7, pl.main, .08 * sa); E.addParts(1); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .12 * sa); E.post.sat = Math.min(E.post.sat, 1 - .2 * sa) }
      reticle(t, C0, st, sa, 5); if (sa > 0) torus(V(C0.x, .1, C0.z), V(0, 1, 0), 5.2, pl.main, sa * .5, t);
      // spiral rain: bolts fall along a rotating pattern; the marked enemy gets doubled big bolts
      const r = rng(808); for (let i = 0; i < 24; i++) { const tl = 1 + (i / 24) * 1.9 + r() * .08, an = tl * 4.2 + i * .5, d = .8 + (i % 6) * .75, land = C0.clone().add(V(Math.cos(an) * d, 0, Math.sin(an) * d)), from = sky.clone().add(V(Math.cos(an + .6) * 4, -.5, Math.sin(an + .6) * 4));
        flight(t, tl - .24, tl, from, land.clone().add(V(0, .3, 0)), st, 820 + i, { size: .75 }); if (t > tl && t < 3.2) E.arrowAt(land.clone().add(V(0, .9, 0)), V(0, -1, 0), .8);
        const age = t - tl; if (age > 0 && age < .3) { torus(land.clone().setY(.08), V(0, 1, 0), lerp(.1, .9, eo(age / .3)), pl.hot, 1 - age / .3, t); burst(t, tl, { n: 2, seed: 900 + i, pos: land.clone().setY(.2), dir: V(0, 1, 0), spread: .6, speed: 4, grav: -12, life: .3, s0: .2, s1: .05, col: pl.core, kind: SK(st), frames: st === 'B' ? 1 : 0, a: 1.2 }) } }
      HITS.AR8.slice(0, 3).forEach(([h], i) => { const mp = ep[0].clone().add(V(0, 2.6, 0)); flight(t, h - .2, h, sky.clone().add(V(-1, -.5, 0)), mp, st, 960 + i, { size: 1.3 }); hit(t, h, mp, st, .8, 950 + i * 7, V(0, -1, 0)) });
      // finisher: giant bolt from the eye of the storm
      flight(t, 2.85, 3.05, sky.clone(), V(C0.x, 1, C0.z), st, 990, { size: 3 }); if (win(t, 2.6, 3.05)) { const k = sm(2.6, 3, t); bolt(sky.clone().add(V(0, -.5, 0)), V(0, -1, 0), 1 + 2 * k, .4 + .6 * k, pl.hot, k, t); E.post.con = Math.max(E.post.con, 1 + .2 * k) }
      hit(t, 3.05, V(C0.x, 1.6, C0.z), st, 2, 995, V(0, -1, 0)); const fk = clamp((t - 3.05) / .6);
      if (fk > 0 && fk < 1) { torus(V(C0.x, .3, C0.z), V(0, 1, 0), lerp(1, 8, eo(fk)), pl.main, 1.2 * (1 - fk), t); cone(V(C0.x, 0, C0.z), V(0, 1, 0), lerp(1, 7, eo(fk)), lerp(2, 6, eo(fk)), pl.main, (1 - fk), t); E.pillar(V(C0.x, 0, C0.z), 1.3 * (1 - fk) + .2, 12, pl.main, .6 * (1 - fk)) }
      if (t > 3.05) { E.rockBurst && E.rockBurst(t, 3.05, { n: 16, seed: 996, pos: V(C0.x, 0, C0.z), speed: 8, up: 10, life: 1.3, size: .35 }); debris(t, 3.05, { n: 18, seed: 997, pos: V(C0.x, .6, C0.z), dir: V(0, 1, 0), spread: 1, speed: 10, life: 1.4, size: .3, kind: st === 'A' ? 'crys' : 'bit', col: pl.core, col2: pl.main }) }
    }, budget: 'ארבע מכניקות: ערוץ, אזור, כפול על מסומנים, מכה סופית מהעין של הסערה. שיא ~90 חלקיקים. במשחק: פחות חצים באיכות נמוכה' };
  // ---------- motion layer (12-04): the Archer is acrobatic: strafe hops between shots, slides, flips and spins ----------
  const arc = (t, a, b, h) => t > a && t < b ? Math.sin(Math.PI * (t - a) / (b - a)) * h : 0;
  applyMotion(E, MOVES, {
    AR1: { m: t => ({ dz: kf(t, [[0, 0], [.36, 0], [.5, .9, eo], [.72, .9], [.86, -.5, eo], [.9, -.5], [1.3, 0]]), dy: arc(t, .36, .5, .5) + arc(t, .72, .86, .5),
        dx: kf(t, [[0, 0], [.9, 0], [1.3, 1.3, eo], [1.38, 1.3], [1.6, .5, eo], [2.6, .5]]), crouch: kf(t, [[0, 0], [.95, 0], [1.1, .45], [1.38, .45], [1.6, .1]]), lean: kf(t, [[0, 0], [.95, 0], [1.1, -.25], [1.38, -.25], [1.6, 0]]),
        twist: kf(t, [[0, 0], [.32, -.2], [.4, .15, eo], [.68, -.2], [.76, .15, eo], [1.38, -.3], [1.5, .2, eo], [2, 0]]), liftL: arc(t, .36, .5, .8) + arc(t, .72, .86, .8) }),
      ghosts: [[.36, .5], [.72, .86], [.95, 1.3], [1.38, 1.6]], dust: [.5, .86], slide: [[.95, 1.3], [1.4, 1.6]] },
    AR2: { m: t => ({ crouch: kf(t, [[0, 0], [.4, .25], [1.25, .4], [1.4, .1]]), lean: kf(t, [[0, 0], [.5, -.25], [1.3, -.35], [1.4, .1, eo], [2, 0]]),
        dx: kf(t, [[0, 0], [1.32, 0], [1.7, -2.4, eo], [3.2, -2.4]]), dy: arc(t, 1.32, 1.6, .7), pitch: kf(t, [[1.32, 0], [1.45, -.25, eo], [1.7, 0]]), liftR: arc(t, 1.32, 1.6, .6), liftL: arc(t, 1.32, 1.6, .9) }),
      ghosts: [[1.32, 1.75]], dust: [1.6], slide: [[1.6, 1.85]] },
    AR3: { m: t => ({ dy: arc(t, .15, 1.15, 2.6), dx: kf(t, [[0, 0], [.15, 0], [1.15, -1.4]]), pitch: kf(t, [[0, 0], [.5, 0], [1.05, -Math.PI * 2, E.eio]]), liftR: arc(t, .15, 1.15, .7), liftL: arc(t, .15, 1.15, 1) }),
      ghosts: [[.15, 1.15]], dust: [.15, 1.15] },
    AR4: { m: t => ({ dy: arc(t, .05, 1.0, 2.4), pitch: kf(t, [[0, 0], [.08, 0], [.32, -.35], [.5, -.35], [.95, -Math.PI * 2, E.eio]]), liftR: arc(t, .05, 1.0, .9), liftL: arc(t, .05, 1.0, .9), crouch: kf(t, [[0, 0], [.04, .4], [.1, 0], [.98, 0], [1.05, .45], [1.4, .1]]) }),
      ghosts: [[.05, 1.0]], dust: [.06, 1.0] },
    AR5: { m: t => ({ roll: kf(t, [[0, 0], [.22, 0], [.78, Math.PI * 2, E.eio]]) * 0, twist: kf(t, [[0, 0], [.4, -.3], [.6, .2], [.9, 0]]) }), ghosts: [[.2, .8]], dust: [.2, .8], slide: [[.8, 1.0]] },
    AR6: { m: t => ({ yaw: kf(t, [[0, 0], [.12, 0], [.42, Math.PI * 2, E.eio]]), dy: arc(t, .12, .42, .7), dx: kf(t, [[0, 0], [.45, 0], [.75, -1.2, eo]]), liftL: arc(t, .12, .42, .9), crouch: kf(t, [[0, 0], [.42, .3], [.6, .1]]) }),
      ghosts: [[.12, .45], [.45, .75]], dust: [.42], slide: [[.45, .75]] },
    AR7: { m: t => ({ dz: kf(t, [[0, 0], [.15, 0], [.42, -1.8, eo], [1.4, -1.8], [1.7, -.6, eo], [3.3, -.6]]), dy: arc(t, .15, .42, .4) + arc(t, 1.4, 1.7, .9), twist: kf(t, [[0, 0], [.42, .25], [.7, -.25, eo], [1, 0]]), liftL: arc(t, .15, .42, .8) + arc(t, 1.4, 1.7, .9), pitch: kf(t, [[1.4, 0], [1.7, -Math.PI * 2, E.eio]]) }),
      ghosts: [[.15, .45], [1.4, 1.7]], dust: [.42, 1.7], slide: [[.42, .6]] },
    AR8: { m: t => ({ dy: kf(t, [[0, 0], [.08, 0], [.38, 3.2, eo], [1.05, 3.5], [1.35, 0, E.ei]]), yaw: kf(t, [[0, 0], [.38, 0], [1.0, -Math.PI * 2, E.eio]]) * 0, pitch: kf(t, [[0, 0], [.38, -.35], [1.0, -.35], [1.3, 0]]),
        liftR: kf(t, [[0, 0], [.1, .8], [1.25, .8], [1.35, 0]]), liftL: kf(t, [[0, 0], [.1, 1], [1.25, 1], [1.35, 0]]), crouch: kf(t, [[0, 0], [.06, .45], [.12, 0], [1.33, 0], [1.42, .55], [2, .2]]) }),
      ghosts: [[.08, .4], [1.05, 1.36]], dust: [.08, 1.35] },
  }, { ghost: (st, pl) => [pl.main, .2, false] });

}
const INFO = [
  { id: 'AR1', name: 'שלישיית חצים', kit: 'Combo: Three', desc: 'שתי יריות מהירות נועצות רסיסים באויב. השלישית נטענת, מתפצלת לשלושה חצים שמסתובבים, וכולם מתפוצצים יחד.' },
  { id: 'AR2', name: 'חץ חודר (טעינה)', kit: 'Piercing Shot', desc: 'טעינה בשלושה שלבים. חץ ענק עובר דרך שלושה אויבים, הודף אותם, חורץ תעלה ברצפה ומסמן אותם. הסימונים מתפוצצים אחד אחרי השני.' },
  { id: 'AR3', name: 'רשת', kit: 'Special: Net', desc: 'החץ נפתח לכלוב תלת-ממדי, מושך פנימה את האויבים שליד, מצמיד אותם, ואז הכלוב קורס בגל הדף.' },
  { id: 'AR4', name: 'גשם חצים', kit: 'Special: Rain', desc: 'מערבולת נפתחת בשמיים. שלושה גלים של חצים ננעצים ברצפה ויוצרים גדר שמאטה. הגל האחרון מפוצץ את כל הגדר.' },
  { id: 'AR5', name: 'קפיצה לאחור', kit: 'Escape: Back', desc: 'קפיצה אחורה עם סלטה. היא משאירה מלכודת במקום שקפצה ממנו ויורה מהאוויר. כשהאויב דורך על המלכודת, היא מתפוצצת.' },
  { id: 'AR6', name: 'מניפת חצים', kit: 'Fan Volley (רמה 5)', desc: 'חמישה חצים במניפה. כל חץ שפוגע קופץ לאויב הבא, ועל הרצפה נשאר אזור שמאט.' },
  { id: 'AR7', name: 'סימון הצייד', kit: "Hunter's Mark (רמה 15)", desc: 'ירייה מתעקלת שנועלת סימון תלת-ממדי. כל הקבוצה מכה חזק יותר באויב המסומן, וכשהוא מת, הסימון עף לאויב הבא.' },
  { id: 'AR8', name: 'סערת חצים', kit: 'Arrow Storm (רמה 30)', desc: 'מערבולת ענקית מסתובבת מעל האזור. חצים יורדים בספירלה, כפול על המסומנים, ובסוף חץ ענק נופל מהעין של הסערה.' },
];
const STYLES = { A: ['זכוכית כפור', 'גבישי קרח אמיתיים בתלת-ממד שמשקפים אור, קוצים שחורים, וגבישים שנשארים על הרצפה.'], B: ['מטר כוכבים', 'רסיסי כוכבים שמתעופפים, כלוב של קווי כוכבים סביב המטרה, ועמודי אור.'], C: ['רוח הנץ', 'ספירלות רוח שמסתובבות סביב החץ ועולות מהמטרה, משפכי רוח, ונוצות.'] };
export default { key: 'archer', he: 'הקשת', weapons: [{ key: 'bow', scale: 2.1, rough: .5, metal: .3, base: .1 }], placeWeapons, arrowOptions, idlePose, aura, windup, pals, ways, defaultWay: 'sapphire', camZoom: 0, bowOptions, MOVES, HITS, INFO, STYLES, setup, glowCell: 3, bowPose, nockDraw, arch, ways };
