
/* ---------------- extra meshes ---------------- */
// dark crit shards (MeshParts thrown out, tweened)
const SHARDS = new THREE.InstancedMesh(new THREE.TetrahedronGeometry(.3, 0), new THREE.MeshStandardMaterial({ color: 0x120206, emissive: 0xff1a2e, emissiveIntensity: .9, roughness: .3, metalness: .4, flatShading: true }), 40);
SHARDS.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(SHARDS); let shardN = 0;
function shardAt(p, s, rx, ry) { if (shardN >= 40) return; _q.setFromEuler(_e.set(rx, ry, rx * .7)); _m.compose(p, _q, V(s, s * 2.2, s)); SHARDS.setMatrixAt(shardN++, _m) }
function shardBurst(t, t0, o) {
  const r = rng(o.seed); const age = t - t0; if (age < 0 || age > o.life) return; const k = age / o.life;
  for (let i = 0; i < o.n; i++) { const th = r() * TAU, ph = Math.acos(1 - r() * (o.hemi ? 1 : 2)), sp = o.speed * (.5 + .7 * r()), rr = r();
    const d = V(Math.sin(ph) * Math.cos(th), Math.cos(ph), Math.sin(ph) * Math.sin(th)); const dd = (1 - Math.exp(-3 * age)) / 3;
    const p = o.pos.clone().addScaledVector(d, sp * dd); p.y += -4 * age * age; shardAt(p, o.size * (1 - sm(.6, 1, k)), rr * 9 + age * 8, rr * 5) }
}
// crescent (a torus arc MeshPart, tweened open + faded): Ember Slash B
const cresMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, col2: { value: C('#fff') }, a: { value: 1 }, open: { value: 1 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 col,col2;uniform float a,open;varying vec2 vUv;void main(){float u=vUv.x;if(u>open)discard;float lead=smoothstep(open-.35,open,u);float edge=pow(1.-abs(vUv.y*2.-1.),1.2);vec3 c=mix(col,col2,lead);gl_FragColor=vec4(c*edge*a*(.35+lead*1.4),1.);}' });
const CRES = pool(() => { const m = new THREE.Mesh(new THREE.TorusGeometry(1, .09, 8, 64, Math.PI * .95), cresMat()); m.renderOrder = 6; return m }, 4);
function crescent(center, radius, thick, yaw, tilt, col, col2, a, open) { const m = CRES.get(); m.position.copy(center); m.scale.set(radius, radius, thick); m.rotation.set(Math.PI / 2 + tilt, 0, 0); m.rotateOnWorldAxis(V(0, 1, 0), yaw); const u = m.material.uniforms; u.col.value.copy(col); u.col2.value.copy(col2); u.a.value = a; u.open.value = open }
// floating text (BillboardGui in Roblox): "+45", "CRIT! 245"
const TXT = {}; const TXTP = pool(() => { const s = new THREE.Sprite(new THREE.SpriteMaterial({ transparent: true, depthWrite: false, depthTest: false })); s.renderOrder = 9; return s }, 4);
function textTex(str, col) { const key = str + col; if (TXT[key]) return TXT[key]; const c = document.createElement('canvas'); c.width = 512; c.height = 128; const g = c.getContext('2d'); g.font = '900 92px Rubik, Arial, sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineWidth = 14; g.strokeStyle = '#05050a'; g.strokeText(str, 256, 66); g.fillStyle = col; g.fillText(str, 256, 66); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; TXT[key] = t; return t }
function text(str, col, p, h, a) { if (a <= .01) return; const s = TXTP.get(); s.material.map = textTex(str, col); s.material.opacity = a; s.position.copy(p); s.scale.set(h * 4, h, 1) }

/* ---------------- characters ---------------- */
const HEROES = {};
const _v = new THREE.Vector3(), _w = new THREE.Vector3(), _qa = new THREE.Quaternion(), _qb = new THREE.Quaternion();
function fitLongY(obj, opt) { // wraps a weapon so its long axis is +Y, grip at the origin, scaled to opt.len
  obj.updateMatrixWorld(true); const bb = new THREE.Box3().setFromObject(obj); const sz = bb.getSize(V()); const ctr = bb.getCenter(V());
  const ax = sz.x >= sz.y && sz.x >= sz.z ? 'x' : (sz.y >= sz.z ? 'y' : 'z'); const L = sz[ax];
  // which end is wider: sample vertices in the outer 20% at each end
  let wA = 0, wB = 0; obj.traverse(n => { if (!n.isMesh) return; const p = n.geometry.attributes.position; const v = V(); for (let i = 0; i < p.count; i += 3) { v.fromBufferAttribute(p, i).applyMatrix4(n.matrixWorld); const k = (v[ax] - bb.min[ax]) / L; const r = ax === 'x' ? Math.hypot(v.y - ctr.y, v.z - ctr.z) : ax === 'y' ? Math.hypot(v.x - ctr.x, v.z - ctr.z) : Math.hypot(v.x - ctr.x, v.y - ctr.y); if (k < .2) wA = Math.max(wA, r); if (k > .8) wB = Math.max(wB, r) } });
  let upSign = wB >= wA ? 1 : -1; if (opt.wideDown) upSign = -upSign; if (opt.flip) upSign = -upSign;
  const inner = new THREE.Group(); inner.add(obj); obj.position.sub(ctr);
  const q = new THREE.Quaternion().setFromUnitVectors(ax === 'x' ? V(upSign, 0, 0) : ax === 'y' ? V(0, upSign, 0) : V(0, 0, upSign), V(0, 1, 0)); inner.quaternion.copy(q);
  const s = opt.len / L; const mid = new THREE.Group(); mid.add(inner); mid.scale.setScalar(s); mid.position.y = -(opt.grip - .5) * opt.len;
  if (opt.spin) inner.rotateOnWorldAxis(V(0, 1, 0), opt.spin);
  const g = new THREE.Group(); g.add(mid); scene.add(g); return { g, len: opt.len, grip: opt.grip };
}
async function loadHero(name, rigUrl, weapons) {
  const h = { name, root: new THREE.Group(), bones: {}, rest: {}, mats: [], H: 5.5, w: {}, ok: false };
  scene.add(h.root);
  const rig = await new FBXLoader().loadAsync(rigUrl);
  rig.traverse(n => { if (n.isMesh) { if (/_Att$/.test(n.name)) n.visible = false; else { const old = [].concat(n.material)[0]; const m = new THREE.MeshStandardMaterial({ map: old && old.map ? old.map : null, color: old && old.map ? 0xffffff : 0x6a6878, roughness: .75, metalness: .1, transparent: true }); if (m.map) m.map.colorSpace = THREE.SRGBColorSpace; n.material = m; h.mats.push(m); n.frustumCulled = false } } if (n.isBone) h.bones[n.name] = n });
  const holder = new THREE.Group(); holder.add(rig); h.root.add(holder); rig.updateMatrixWorld(true);
  const W = n => h.bones[n].getWorldPosition(V(0, 0, 0));
  const right = W('RightUpperArm').sub(W('LeftUpperArm')).normalize(); const fwd = V(0, 1, 0).cross(right).normalize();
  holder.rotation.y = Math.atan2(fwd.x, fwd.z) * -1; holder.updateMatrixWorld(true);
  const bb = new THREE.Box3().setFromObject(rig); holder.position.y = -bb.min.y; h.H = bb.max.y - bb.min.y; holder.updateMatrixWorld(true);
  for (const [n, b] of Object.entries(h.bones)) h.rest[n] = { q: b.quaternion.clone(), p: b.position.clone() };
  for (const [k, w] of Object.entries(weapons)) {
    const obj = await new FBXLoader().loadAsync(w.url); let pal = null; if (w.pal) { pal = await TL.loadAsync(w.pal); pal.colorSpace = THREE.SRGBColorSpace; pal.magFilter = THREE.NearestFilter }
    obj.traverse(n => { if (n.isMesh) { const old = [].concat(n.material)[0]; n.material = new THREE.MeshStandardMaterial({ map: pal || (old && old.map) || null, color: pal || (old && old.map) ? 0xffffff : 0x55505e, roughness: .5, metalness: .3, emissive: 0x000000 }); n.frustumCulled = false; h.mats.push(n.material) } });
    h.w[k] = fitLongY(obj, w);
  }
  HEROES[name] = h; h.ok = true; return h;
}
function armDir(s, pitch, spread, yaw = 0) { const d = V(0, -Math.cos(pitch), Math.sin(pitch)); const sv = V(-s, 0, 0); d.multiplyScalar(Math.cos(spread)).addScaledVector(sv, Math.sin(spread)); d.applyAxisAngle(V(0, 1, 0), yaw); return d.normalize() }
function aim(h, name, child, dirLocal) {
  const b = h.bones[name], c = h.bones[child]; if (!b || !c) return;
  b.updateMatrixWorld(true); const bp = b.getWorldPosition(_v), cp = c.getWorldPosition(_w); const cur = cp.sub(bp).normalize();
  const tgt = dirLocal.clone().applyQuaternion(h.root.quaternion).normalize();
  _qa.setFromUnitVectors(cur, tgt); b.getWorldQuaternion(_qb); _qb.premultiply(_qa);
  const pq = b.parent.getWorldQuaternion(new THREE.Quaternion()).invert(); b.quaternion.copy(pq.multiply(_qb)); b.updateMatrixWorld(true);
}
function twist(h, name, axisLocal, ang) { const b = h.bones[name]; if (!b) return; const ax = axisLocal.clone().applyQuaternion(h.root.quaternion); const wq = b.getWorldQuaternion(new THREE.Quaternion()); wq.premultiply(new THREE.Quaternion().setFromAxisAngle(ax, ang)); const pq = b.parent.getWorldQuaternion(new THREE.Quaternion()).invert(); b.quaternion.copy(pq.multiply(wq)); b.updateMatrixWorld(true) }
const D = { pos: V(0, 0, 0), yaw: 0, crouch: 0, lean: 0, twist: 0, R: [.15, .18, .3, .12], L: [.15, .18, .3, .12] };
// pose: {pos, yaw, crouch, lean, twist, R:[p1,s1,p2,s2,yaw1,yaw2], L:[...], wR/wL: weapon dir in hero frame [x,y,z] or bend (number)}
function poseHero(h, o) {
  if (!h || !h.ok) return; o = Object.assign({}, D, o); h.root.visible = true;
  for (const [n, r] of Object.entries(h.rest)) { h.bones[n].quaternion.copy(r.q); h.bones[n].position.copy(r.p) }
  h.root.position.copy(o.pos); h.root.rotation.set(0, o.yaw, 0); h.root.position.y += -o.crouch * h.H * .13; h.root.updateMatrixWorld(true);
  aim(h, 'UpperTorso', 'Head', V(0, 1, Math.sin(o.lean) * 1.2).normalize()); if (o.twist) twist(h, 'UpperTorso', V(0, 1, 0), o.twist);
  for (const [s, U, L2, F] of [[1, 'RightUpperLeg', 'RightLowerLeg', 'RightFoot'], [-1, 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot']]) { const c = clamp(o.crouch, 0, 1.6), w = .1 + o.crouch * .12; aim(h, U, L2, V(-s * w, -1, .25 + c * .9).normalize()); aim(h, L2, F, V(-s * .05, -1, -.15 - c * .55).normalize()) }
  for (const [s, U, Lo, H, k] of [[1, 'RightUpperArm', 'RightLowerArm', 'RightHand', o.R], [-1, 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', o.L]]) { aim(h, U, Lo, armDir(s, k[0], k[1], (k[4] || 0) * -s + o.twist)); aim(h, Lo, H, armDir(s, k[2], k[3], (k[5] || 0) * -s + o.twist)) }
  h.root.updateMatrixWorld(true);
  for (const [k, w] of Object.entries(h.w)) {
    const side = w.side || (k === 'bow' ? 'L' : 'R'); const Hn = side === 'R' ? 'RightHand' : 'LeftHand', Ln = side === 'R' ? 'RightLowerArm' : 'LeftLowerArm';
    if (o.hide && o.hide[k]) { w.g.visible = false; continue } w.g.visible = true;
    const hp = h.bones[Hn].getWorldPosition(V()), lp = h.bones[Ln].getWorldPosition(V()); const fa = hp.clone().sub(lp).normalize();
    const spec = o['w' + side] ?? .9; let dir;
    if (Array.isArray(spec)) dir = V(spec[0], spec[1], spec[2]).applyQuaternion(h.root.quaternion).normalize();
    else { const fwd = V(0, 0, 1).applyQuaternion(h.root.quaternion); const perp = fwd.clone().sub(fa.clone().multiplyScalar(fwd.dot(fa))); if (perp.lengthSq() < 1e-4) perp.set(0, 1, 0); perp.normalize(); dir = fa.clone().multiplyScalar(Math.cos(spec)).addScaledVector(perp, Math.sin(spec)).normalize() }
    w.g.position.copy(hp.clone().addScaledVector(fa, .25)); w.g.quaternion.setFromUnitVectors(V(0, 1, 0), dir);
    if (k === 'bow') w.g.rotateY(Math.PI / 2); w.g.updateMatrixWorld(true);
  }
}
function hideHeroes() { for (const h of Object.values(HEROES)) { h.root.visible = false; for (const w of Object.values(h.w)) w.g.visible = false } }
const wTip = (h, k, f = 1) => V(0, h.w[k].len * (f - h.w[k].grip), 0).applyMatrix4(h.w[k].g.matrixWorld);
function boneW(h, n) { return h.bones[n] ? h.bones[n].getWorldPosition(V()) : V() }
function ghost(h, a) { for (const m of h.mats) { m.opacity = a; m.depthWrite = a > .95 } }
function heroGlow(h, col, k) { for (const m of h.mats) { m.emissive.copy(col); m.emissiveIntensity = k } }
// enemy: a stone brute (stand-in for stage mobs); own materials so a hit can flash it (Highlight)
function makeEnemy() {
  const g = new THREE.Group(); const m = new THREE.MeshStandardMaterial({ color: 0x3b3440, roughness: .85, flatShading: true }); const dk = new THREE.MeshStandardMaterial({ color: 0x221d26, roughness: .9, flatShading: true });
  const add = (geo, mat, x, y, z, sx = 1, sy = 1, sz = 1) => { const o = new THREE.Mesh(geo, mat); o.position.set(x, y, z); o.scale.set(sx, sy, sz); g.add(o); return o };
  const box = new THREE.BoxGeometry(1, 1, 1), ico = new THREE.IcosahedronGeometry(1, 0);
  add(box, dk, -.45, .9, 0, .55, 1.8, .6); add(box, dk, .45, .9, 0, .55, 1.8, .6); add(ico, m, 0, 2.6, 0, 1.35, 1.2, .95); add(ico, m, 0, 3.75, .1, .6, .55, .6);
  add(box, dk, -1.45, 2.3, 0, .55, 1.9, .55); add(box, dk, 1.45, 2.3, 0, .55, 1.9, .55);
  const eye = new THREE.MeshBasicMaterial({ color: 0xff2030 }); add(new THREE.SphereGeometry(.09, 8, 6), eye, -.2, 3.8, .62); add(new THREE.SphereGeometry(.09, 8, 6), eye, .2, 3.8, .62);
  g.userData.mats = [m, dk]; g.visible = false; scene.add(g); return g
}
const enemies = [makeEnemy(), makeEnemy()];
function enemy(i, p, yaw = -Math.PI / 2, tilt = 0) { const e = enemies[i]; e.visible = true; e.position.copy(p); e.rotation.set(tilt, yaw, 0, 'YXZ') }
function enemyGlow(i, col, k) { for (const m of enemies[i].userData.mats) { m.emissive.copy(col); m.emissiveIntensity = k } }

/* ---------------- frame state ---------------- */
const post = { sat: 1, con: 1, bri: 0, tint: C('#fff'), tintAmt: 0, blur: 0, ctr: new THREE.Vector2(.5, .5), bloom: .9, shake: 0, light: 0, lightCol: C('#fff'), lightPos: V(0, 2, 0) };
function resetFrame() {
  for (const p of pools) { p.i = 0; for (const m of p.arr) m.visible = false }
  for (const k in P) P[k].reset(); rockN = thornN = shardN = 0; partCount = 0;
  for (let i = 0; i < enemies.length; i++) { enemies[i].visible = false; enemyGlow(i, C('#000'), 0) }
  hideHeroes(); for (const h of Object.values(HEROES)) { ghost(h, 1); heroGlow(h, C('#000'), 0) }
  Object.assign(post, { sat: 1, con: 1, bri: 0, tintAmt: 0, blur: 0, bloom: .9, shake: 0, light: 0 }); post.ctr.set(.5, .5);
}
function flushFrame() {
  for (const k in P) P[k].flush(); ROCKS.count = rockN; ROCKS.instanceMatrix.needsUpdate = true; THORNS.count = thornN; THORNS.instanceMatrix.needsUpdate = true; SHARDS.count = shardN; SHARDS.instanceMatrix.needsUpdate = true;
  const u = CC.uniforms; u.sat.value = post.sat; u.con.value = post.con; u.bri.value = post.bri; u.tint.value.copy(post.tint); u.tintAmt.value = post.tintAmt; u.blur.value = post.blur; u.ctr.value.copy(post.ctr); bloom.strength = post.bloom;
  fxLight.intensity = post.light; fxLight.color.copy(post.lightCol); fxLight.position.copy(post.lightPos);
}
function screenOf(p) { const v = p.clone().project(cam); return new THREE.Vector2(v.x * .5 + .5, v.y * .5 + .5) }
function lightPulse(t, t0, pos, col, pw = 1, decay = 9) { const age = t - t0; if (age < 0) return; const f = Math.exp(-age * decay); if (11 * pw * f > post.light) { post.light = 11 * pw * f; post.lightCol.copy(col); post.lightPos.copy(pos) } post.bloom = Math.max(post.bloom, .9 + .22 * pw * f) }
function arms(t, KR, KL) { const ev = K => K.map(k => k.length ? kf(t, k) : 0); return { R: ev(KR), L: ev(KL) } }
const HX = V(-3.2, 0, 0), EN = V(3, 0, 0), FACE = Math.PI / 2; // hero faces +X
const IDLE = { R: [.15, .18, .3, .12], L: [.15, .18, .3, .12] };
// shared hit (A/B/C differ): flash flipbook / shell mesh / beam cross
function hitA(t, t0, p, pl, seed, pw = 1) { const age = t - t0; if (age < 0 || age > 1.2) return;
  burst(t, t0, { n: 1, seed, pos: p, speed: 0, life: .26, s0: 1.6 * pw, s1: 3.2 * pw, col: pl.core, kind: 'flash', frames: 1, a: .9 });
  burst(t, t0, { n: 1, seed: seed + 9, pos: p, speed: 0, life: .3, s0: 2.6 * pw, s1: 3.6 * pw, col: pl.dark, kind: 'dsmoke', frames: 1, a: .55 }); // dark star behind (normal blend)
  burst(t, t0, { n: Math.round(14 * pw), seed: seed + 1, pos: p, speed: 9, drag: 2, grav: -8, life: .5, s0: .3, s1: .06, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.4, stretch: 2.6 });
  lightPulse(t, t0, p, pl.main, pw); post.shake = Math.max(post.shake, .14 * pw * Math.exp(-age * 12)) }
function hitB(t, t0, p, pl, seed, pw = 1) { const age = t - t0; if (age < 0 || age > 1.2) return; const k = clamp(age / .32);
  if (k < 1) { sphere(p, lerp(.3, 1.5 * pw, eo(k)), pl.main, .7 * (1 - k), 0, 0, t); ring(p, lerp(.2, 2.2 * pw, eo(k)), pl.core, 1.4 * (1 - k), .12, cam.position.clone().sub(p)) }
  shardBurst(t, t0, { n: Math.round(6 * pw), seed, pos: p, speed: 6, life: .55, size: .55 }); lightPulse(t, t0, p, pl.main, pw); post.shake = Math.max(post.shake, .14 * pw * Math.exp(-age * 12)) }
function hitC(t, t0, p, pl, seed, pw = 1) { const age = t - t0; if (age < 0 || age > 1.2) return; const k = clamp(age / .3); const r = rng(seed);
  if (k < 1) for (let i = 0; i < 3; i++) { const a = r() * Math.PI; const d = V(Math.cos(a) * .3, Math.sin(a), Math.cos(a)).normalize().multiplyScalar(lerp(.6, 2.4 * pw, eo(k))); beam(p.clone().sub(d), p.clone().add(d), lerp(.9, .2, k) * pw, i ? pl.main : pl.core, 1.6 * (1 - k), t) }
  lightPulse(t, t0, p, pl.main, pw); post.shake = Math.max(post.shake, .14 * pw * Math.exp(-age * 12)) }
const HIT = { A: hitA, B: hitB, C: hitC };
function along(a, b, k, arc = 0) { const p = a.clone().lerp(b, k); p.y += Math.sin(k * Math.PI) * arc; return p }

/* ---------------- ideas ---------------- */
const IDEAS = {
  // N1 mage arcane bolts: staff crystal -> each monster hit
  N1: { L: 2.4, hero: 'mage', cam: [V(0, 4.4, 15), V(0, 2.6, 0)], casts: [[.35, 0], [1.05, 1]],
    pose(t) { const c = s => Math.exp(-Math.pow((t - s) / .12, 2)); const k = c(.35) + c(1.05);
      return { pos: HX, yaw: FACE, R: [.4 + 1.1 * k, .2, .7 + .9 * k, .1], L: [.2, .2, .4, .1], wR: [0, .9, .5 + .5 * k], twist: -.15 * k } },
    fx(t, v, h) { const pl = PAL.mage; const ep = [EN.clone().add(V(0, 0, -1.6)), EN.clone().add(V(.6, 0, 2))];
      ep.forEach((p, i) => { const hit = this.casts[i][0] + .32; const kb = kf(t, [[hit, 0], [hit + .12, .35, eo], [hit + .5, 0]]); enemy(i, p.clone().add(V(kb, 0, 0)), -Math.PI / 2 - (i ? .3 : -.2), -kb * .3) });
      const tip = wTip(h, 'staff', .97); const glowK = .4 + .6 * Math.max(...this.casts.map(([c]) => Math.exp(-Math.pow((t - c) / .15, 2))));
      P.glow.add(tip, 1.2 + glowK, pl.hot, .5 + .5 * glowK); partCount++;
      for (const [c, i] of this.casts) { const to = ep[i].clone().add(V(-.4, 2.8, 0)); const age = t - c, k = clamp(age / .32);
        const at = along(tip, to, eo(k), .8);
        if (age > 0 && age < .32) {
          if (v === 'A') { P.flash.add(at, 1.1, pl.core, .9, 3); P.glow.add(at, 2, pl.main, .8); partCount += 2; burst(t, c, { n: 10, seed: 11 + i, pos: tip, dir: to.clone().sub(tip), spread: .25, speed: 0, life: .4, s0: .9, s1: .1, col: pl.hot, col2: pl.main, kind: 'wisp', frames: 1, delay: .3, a: .9 }); for (let j = 1; j < 6; j++) { const kk = eo(clamp((age - j * .025) / .32)); P.ember.add(along(tip, to, kk, .8), .5 - j * .06, pl.hot, .9 - j * .14); partCount++ } }
          if (v === 'B') { sphere(at, .38, pl.main, 1.2, 0, 1, t); ring(at, .7 + .2 * Math.sin(t * 40), pl.hot, 1, .14, to.clone().sub(tip)); }
          if (v === 'C') { trail(t, .14, tt => { const kk = eo(clamp((tt - c) / .32)); const q = along(tip, to, kk, .8); const w = .22 + .1 * Math.sin(tt * 60); return { a: q.clone().add(V(0, w, 0)), b: q.clone().add(V(0, -w, 0)) } }, pl.core, pl.main, 1.2); P.glow.add(at, 1.3, pl.hot, .9); partCount++ }
        }
        if (age > 0 && age < .16) { if (v === 'C') beam(tip, tip.clone().add(to.clone().sub(tip).normalize().multiplyScalar(2.2)), .6, pl.hot, 1.4 * (1 - age / .16), t, 1); else ring(tip, lerp(.2, 1.1, age / .16), pl.hot, 1.2 * (1 - age / .16), .14, to.clone().sub(tip)) }
        HIT[v](t, c + .32, to, pl, 31 + i * 7, .8);
      }
    } },
  // N2 mage Cold Burst: frost orb -> shockwave, ice spikes, frosted ground
  N2: { L: 3.2, hero: 'mage', cam: [V(-1, 7.5, 17), V(1.5, 1.6, 0)],
    pose(t) { const up = kf(t, [[0, 0], [.3, 1, eo], [.95, 1], [1.05, 0, eo], [2.6, 0]]); const sl = kf(t, [[.9, 0], [1.0, 1, ei], [1.4, 1], [1.9, 0]]);
      return { pos: HX, yaw: FACE, crouch: .35 * sl, R: [.4 + 2.3 * up + .9 * sl, .15, .5 + 2.4 * up + .9 * sl, .1], L: [.3 + 1.6 * up, .3, .5 + 1.8 * up, .2], wR: [0, 1, .2 + .8 * sl] } },
    fx(t, v, h) { const pl = PAL.mage, ice = C('#bff6ff'), cy = C('#4de8ff'); const ctr = EN.clone().add(V(-.5, 0, 0)); const ep = [ctr.clone().add(V(.6, 0, -2.2)), ctr.clone().add(V(1, 0, 2.1))];
      const frz = kf(t, [[1, 0], [1.1, 1], [2.6, 1], [3.1, 0]]); ep.forEach((p, i) => { enemy(i, p, -Math.PI / 2 + (i ? -.4 : .4)); enemyGlow(i, cy, .9 * frz) });
      const tip = wTip(h, 'staff', .97); const orbH = kf(t, [[.3, 2.6], [.95, 6.5, eo]]); const orb = ctr.clone().setY(orbH); const grow = kf(t, [[.3, .2], [.9, 1.2, eo]]); const pre = t > .3 && t < 1;
      const slam = 1.0, age = t - slam;
      if (pre) {
        if (t < .55) beam(tip, orb, .5, cy, 1.2 * (1 - sm(.4, .55, t)), t, 1);
        if (v === 'A') { P.glow.add(orb, 3 * grow, cy, .9); P.flash.add(orb, 2 * grow, ice, .6, Math.floor(t * 30) % 4); partCount += 2; burst(t, .3, { n: 18, seed: 3, pos: orb, inward: 2.6, speed: 0, life: .5, s0: .6, s1: .1, col: ice, kind: 'ember', a: 1, delay: .6 }) }
        if (v === 'B') { sphere(orb, grow, cy, 1.1, .25, 1, t); for (let i = 0; i < 6; i++) { const a = i / 6 * TAU + t * 3; thorn(orb.clone().add(V(Math.cos(a) * grow * 1.3, Math.sin(a * 2) * .3, Math.sin(a) * grow * 1.3)), V(Math.cos(a), .2, Math.sin(a)), .9 * grow, .9) } }
        if (v === 'C') { for (let i = 0; i < 3; i++) trail(t, .3, tt => { const a = tt * 9 + i * TAU / 3; const r = grow * 1.4; const q = orb.clone().add(V(Math.cos(a) * r, Math.sin(tt * 7 + i) * .4, Math.sin(a) * r)); return { a: q, b: q.clone().add(V(0, .3, 0)) } }, ice, pl.main, 1.1); P.glow.add(orb, 2.4 * grow, cy, .8); partCount++ }
      }
      if (t > .95 && t < slam) { const k = (t - .95) / .05; const p = orb.clone().lerp(ctr.clone().setY(.4), k); P.glow.add(p, 2.6, ice, 1); partCount++ }
      if (age >= 0) { const R = 5.2;
        burst(t, slam, { n: 1, seed: 5, pos: ctr.clone().setY(.8), speed: 0, life: .35, s0: 3, s1: 6, col: ice, kind: 'flash', frames: 1, a: .9 });
        lightPulse(t, slam, ctr.clone().setY(1.5), cy, 1.8, 5); post.shake = Math.max(post.shake, .4 * Math.exp(-age * 7)); post.sat = Math.min(post.sat, 1 - .45 * Math.exp(-age * 3)); post.tint.copy(cy); post.tintAmt = Math.max(post.tintAmt, .25 * Math.exp(-age * 3));
        decal('frost', ctr.clone(), R * 1.05, cy, 1.3 * (1 - sm(1.4, 2.1, age)), clamp(age / .3) * 1.05, 2);
        const k1 = clamp(age / .5); if (k1 < 1) ring(ctr.clone().setY(.08), lerp(.4, R, eo(k1)), ice, 1.5 * (1 - k1), .1);
        if (v === 'A') { burst(t, slam, { n: 26, seed: 7, pos: ctr.clone().setY(.5), speed: 11, spread: .8, hemi: true, drag: 3, grav: -6, life: 1, s0: .55, s1: .2, col: ice, kind: 'shard', a: 1.2, spin: 3 }); burst(t, slam, { n: 10, seed: 8, pos: ctr.clone().setY(.4), speed: 4, spread: .9, hemi: true, drag: 3, life: 1.6, s0: 1.6, s1: 3.4, col: C('#9fd8f0'), kind: 'smoke', frames: 1, a: .5, fadeAt: .3 }); burst(t, slam + .1, { n: 14, seed: 9, pos: ctr.clone().setY(3), speed: 1.2, grav: -1.5, life: 2, s0: .22, s1: .1, col: ice, kind: 'ember', a: .9, delay: 1 }) }
        if (v === 'B') { const r = rng(13); for (let i = 0; i < 14; i++) { const a = i / 14 * TAU + r() * .3, d = 1.4 + r() * 3.4, gw = eo(clamp((age - d * .05) / .14)) * (1 - sm(1.6, 2.2, age)); if (gw > 0) thorn(ctr.clone().add(V(Math.cos(a) * d, 0, Math.sin(a) * d)), V(Math.cos(a) * .5, 1, Math.sin(a) * .5), (1.4 + r() * 1.6) * gw, 1.6 + r()) } const ks = clamp(age / .45); if (ks < 1) sphere(ctr.clone().setY(.3), lerp(.6, R * .8, eo(ks)), cy, 1.1 * (1 - ks), .1, 1, t, .45) }
        if (v === 'C') { const r = rng(17); for (let i = 0; i < 9; i++) { const a = i / 9 * TAU + r() * .4, L = (R + r()) * eo(clamp(age / .25)); const al = 1.5 * (1 - sm(.9, 1.8, age)); const p0 = ctr.clone().setY(.15), p1 = p0.clone().add(V(Math.cos(a) * L, 0, Math.sin(a) * L)); if (al > 0) beam(p0, p1, .5, i % 2 ? cy : ice, al, t, .6) } const kc = clamp(age / .6); if (kc < 1) { beam(ctr.clone().setY(0), ctr.clone().setY(9 * eo(clamp(kc * 3))), 1.6 * (1 - kc), ice, 1.4 * (1 - kc), t); beam(ctr.clone().setY(0), ctr.clone().setY(9 * eo(clamp(kc * 3))), 3.4 * (1 - kc), pl.main, .8 * (1 - kc), t) } }
      }
    } },
  // N3 assassin smoke bomb + vanish ghost, pops back with a puff
  N3: { L: 3.2, hero: 'assassin', cam: [V(0, 5.5, 15), V(-1, 2, 0)],
    pose(t) { const th = Math.exp(-Math.pow((t - .3) / .1, 2)); return { pos: HX.clone().add(V(kf(t, [[.5, 0], [2.2, 2.2, eio]]), 0, 0)), yaw: FACE, crouch: .25 * th + .1, R: [.5 + .8 * th, .25, .3 + 1.2 * th, .1], L: [.25, .2, .4, .2], wR: 1.2, wL: 1.2 } },
    fx(t, v, h) { const pl = PAL.assassin, vio = C('#8a2bff'); const bomb = HX.clone().add(V(.6, 0, 0)); const ep = EN.clone().add(V(.5, 0, 0)); enemy(0, ep, -Math.PI / 2 + .3 * Math.sin(t * 2) * (t > .5 && t < 2.2 ? 1 : 0));
      const age = t - .45; const vanish = sm(.45, .6, t) * (1 - sm(2.15, 2.3, t)); ghost(h, 1 - .82 * vanish); heroGlow(h, vio, .6 * vanish);
      if (t > .3 && t < .45) { const p = boneW(h, 'RightHand').lerp(bomb.clone().setY(.2), (t - .3) / .15); P.glow.add(p, .8, vio, 1); partCount++ }
      if (age >= 0) {
        burst(t, .45, { n: 1, seed: 2, pos: bomb.clone().setY(.6), speed: 0, life: .25, s0: 1.5, s1: 3.5, col: pl.core, kind: 'flash', frames: 1, a: .8 }); lightPulse(t, .45, bomb.clone().setY(1), vio, 1.2, 6);
        const thin = 1 - sm(1.4, 2.0, age); post.sat = Math.min(post.sat, 1 - .35 * sm(0, .2, age) * thin); post.tint.copy(vio); post.tintAmt = Math.max(post.tintAmt, .18 * sm(0, .2, age) * thin);
        if (v === 'A') { burst(t, .45, { n: 22, seed: 4, pos: bomb.clone().setY(.6), speed: 5, spread: .95, hemi: true, drag: 2.2, grav: .5, life: 2.0, s0: 1.8, s1: 4.2, col: C('#1a0a2a'), col2: C('#05050a'), kind: 'dsmoke', frames: 1, a: .85, fadeAt: .55, delay: .25 }); burst(t, .45, { n: 16, seed: 5, pos: bomb.clone().setY(.5), speed: 9, spread: .8, hemi: true, drag: 2, grav: -8, life: .6, s0: .3, s1: .06, col: C('#c06bff'), col2: vio, kind: 'ember', a: 1.4, stretch: 2.4 }); burst(t, .45, { n: 8, seed: 6, pos: bomb.clone().setY(1), speed: 2, spread: 1, drag: 1, life: 1.8, s0: 1.2, s1: 2.4, col: vio, kind: 'wisp', frames: 1, a: .45, delay: .6 }) }
        if (v === 'B') { const kd = clamp(age / .5); sphere(bomb.clone().setY(.2), lerp(.5, 3.8, eo(kd)), C('#2a0a4a'), .9 * thin, .75 * thin, 0, t, .75); sphere(bomb.clone().setY(.2), lerp(.4, 3.4, eo(kd)), C('#05050a'), .7 * thin, 1, 0, t, .7); const k1 = clamp(age / .4); if (k1 < 1) ring(bomb.clone().setY(.08), lerp(.3, 4.4, eo(k1)), vio, 1.4 * (1 - k1), .12); rockBurst(t, .45, { n: 8, seed: 7, pos: bomb, speed: 3, up: 5, size: .18, life: 1.4, glow: vio }) }
        if (v === 'C') { for (let i = 0; i < 4; i++) trail(t, .45, tt => { const a2 = tt - .45; const ang = a2 * 5 + i * TAU / 4; const r = 1.2 + 1.6 * eo(clamp(a2 / .6)); const y = .3 + a2 * 1.4 + i * .25; const q = bomb.clone().add(V(Math.cos(ang) * r, Math.min(y, 4), Math.sin(ang) * r)); return { a: q, b: q.clone().add(V(0, .5, 0)) } }, i % 2 ? pl.main : vio, C('#05050a'), 1.3 * thin * sm(.45, .55, t)); if (age < .25) for (let i = 0; i < 6; i++) { const a = i / 6 * TAU; beam(bomb.clone().setY(.4), bomb.clone().add(V(Math.cos(a) * 3.5 * eo(age / .25), .4, Math.sin(a) * 3.5 * eo(age / .25))), .6, vio, 1.4 * (1 - age / .25), t, .5) } }
        // ghost afterimage while vanished (C keeps a trail, A/B a faint aura)
        if (vanish > .5) { const hp = h.root.position.clone().add(V(0, 2.8, 0)); if (v === 'C') trail(t, .35, tt => { const x = kf(tt, [[.5, 0], [2.2, 2.2, eio]]); const q = HX.clone().add(V(x, 1, 0)); return { a: q, b: q.clone().add(V(0, 3.4, 0)) } }, vio, C('#05050a'), .7); else { P.wisp.add(hp, 3.6, vio, .35 * vanish, Math.floor(t * 12) % 16); partCount++ } }
      }
      const pop = t - 2.2; if (pop >= 0 && pop < .8) { const hp = h.root.position.clone().add(V(0, 2.4, 0)); if (v === 'A') burst(t, 2.2, { n: 10, seed: 9, pos: hp, speed: 4, drag: 3, life: .7, s0: 1.2, s1: 2.6, col: C('#1a0a2a'), kind: 'dsmoke', frames: 1, a: .8 }); else if (v === 'B') { const k = clamp(pop / .3); if (k < 1) sphere(hp, lerp(.4, 2, eo(k)), vio, 1.1 * (1 - k), .3, 0, t) } else { const k = clamp(pop / .25); if (k < 1) for (let i = 0; i < 4; i++) { const a = i / 4 * TAU + .4; beam(hp, hp.clone().add(V(Math.cos(a) * 2 * eo(k), Math.sin(a) * 2 * eo(k), 0)), .5, vio, 1.3 * (1 - k), t) } } lightPulse(t, 2.2, hp, vio, .7) }
    } },
  // N4 archer shot: arrow streak + light, a flash on top at the hit
  N4: { L: 2.0, hero: 'archer', cam: [V(0, 4.2, 14), V(0, 2.6, 0)],
    pose(t) { const dr = kf(t, [[0, 0], [.45, 1, eo], [.55, 1], [.6, 0, ei], [1.4, 0]]); const aimK = kf(t, [[0, .3], [.25, 1, eo], [1.3, 1], [1.8, .3]]);
      return { pos: HX, yaw: FACE, twist: -.5 * aimK, L: [.2 + 1.35 * aimK, -.1 * aimK, .3 + 1.3 * aimK, -.05], R: [.2 + 1.3 * aimK, -.35 * aimK, .3 + 1.2 * aimK - 2.6 * dr * aimK, -.4 * dr], wL: [0, 1, .05] } },
    fx(t, v, h) { const pl = PAL.archer; const ep = EN.clone().add(V(1.5, 0, 0)); const hit = .78; const kb = kf(t, [[hit, 0], [hit + .1, .4, eo], [hit + .5, 0]]); enemy(0, ep.clone().add(V(kb, 0, 0)), -Math.PI / 2, -kb * .3);
      const bowC = wTip(h, 'bow', .5); const to = ep.clone().add(V(-.6, 3, 0)); const ar = h.w.arrow;
      const fly = clamp((t - .6) / (hit - .6)); const nock = t < .6; const hand = boneW(h, 'RightHand');
      if (nock) { const d = bowC.clone().sub(hand); if (d.lengthSq() < 1e-4) d.set(1, 0, 0); ar.g.visible = t > .05; ar.g.position.copy(hand); ar.g.quaternion.setFromUnitVectors(V(0, 1, 0), d.normalize()) }
      else if (fly < 1) { const p = bowC.clone().lerp(to, fly); ar.g.visible = true; ar.g.position.copy(p.clone().addScaledVector(to.clone().sub(bowC).normalize(), -ar.len * .5)); ar.g.quaternion.setFromUnitVectors(V(0, 1, 0), to.clone().sub(bowC).normalize()) }
      else ar.g.visible = false;
      if (!nock && fly < 1) { const p = bowC.clone().lerp(to, fly);
        if (v === 'A') { for (let j = 0; j < 8; j++) { const q = bowC.clone().lerp(to, Math.max(0, fly - j * .03)); P.glow.add(q, .9 - j * .08, j ? pl.main : pl.core, .9 - j * .1); partCount++ } }
        if (v === 'B') { for (let j = 0; j < 3; j++) { const st = j * .3; const a2 = fly - st; if (a2 > 0) { const q = bowC.clone().lerp(to, st); ring(q, .3 + a2 * 2.4, pl.hot, 1.3 * (1 - a2 * 1.6), .14, to.clone().sub(bowC)) } } sphere(p, .3, pl.main, 1.1, 0, 0, t, 1) }
        if (v === 'C') { trail(t, .12, tt => { const f = clamp((tt - .6) / (hit - .6)); const q = bowC.clone().lerp(to, f); return { a: q.clone().add(V(0, .16, 0)), b: q.clone().add(V(0, -.16, 0)) } }, pl.core, pl.main, 1.5); beam(bowC, p, .25, pl.hot, .9, t) }
        post.light = Math.max(post.light, 8); post.lightCol.copy(pl.main); post.lightPos.copy(p) }
      if (t > .55 && t < .7) { const k = (t - .55) / .15; ring(bowC, lerp(.2, 1.2, k), pl.core, 1.2 * (1 - k), .14, to.clone().sub(bowC)) }
      // the impact flash is drawn on top of the monster (AlwaysOnTop BillboardGui in Roblox)
      const ag = t - hit; if (ag >= 0 && ag < .4) { const fp = to.clone().add(V(-1.1, 0, 0)); burst(t, hit, { n: 1, seed: 3, pos: fp, speed: 0, life: .2, s0: 1.4, s1: 2.8, col: pl.core, kind: 'flash', frames: 1, a: 1 }) }
      HIT[v](t, hit, to.clone().add(V(-.8, 0, 0)), pl, 21, .9);
    } },
  // N5 Ember Slash (weapon skill): a flame crescent sweeps across the swing; your own slash tints the screen
  N5: { L: 2.2, hero: 'assassin', cam: [V(-.5, 5.2, 13), V(.5, 2.5, 0)],
    pose(t) { const s = kf(t, [[0, 0], [.3, -.15, eo], [.38, 0], [.6, 1, eo], [1.3, 1], [1.8, 0]]);
      return { pos: HX.clone().add(V(kf(t, [[.3, 0], [.6, 1.4, eo], [1.8, 1.4], [2.1, 0]]), 0, 0)), yaw: FACE, twist: lerp(.55, -.6, clamp(s)), crouch: .2 + .15 * s, lean: .2 * s, R: [lerp(2.0, 1.3, clamp(s)), lerp(1.0, -.7, clamp(s)), lerp(2.2, 1.4, clamp(s)), lerp(.9, -.8, clamp(s))], L: [.4, .3, .6, .2], wR: .5 } },
    fx(t, v, h) { const pl = PAL.blood; const ep = EN.clone().add(V(-1.2, 0, 0)); const hit = .52; const kb = kf(t, [[hit, 0], [hit + .12, .5, eo], [hit + .6, 0]]); enemy(0, ep.clone().add(V(kb, 0, 0)), -Math.PI / 2, -kb * .3);
      const s = clamp((t - .38) / .22); const ctr = h.root.position.clone().add(V(0, 2.7, 0)); const R = 2.6;
      const arcP = k => { const a = lerp(1.35, -1.35, k); return ctr.clone().add(V(Math.cos(a) * R, -.5 * k + .3, Math.sin(a) * R)) };
      const fade = 1 - sm(.62, .95, t);
      if (t > .36 && t < 1) {
        if (v === 'A') { for (let j = 0; j < 14; j++) { const k = j / 13; if (k > s) break; const p = arcP(k); const life = clamp((t - (.38 + k * .22)) / .45); P.flame.add(p.clone().add(V(0, life * .6, 0)), 1.5 * (1 - life * .5), k > s - .25 ? pl.core : pl.main, 1.2 * (1 - life), Math.min(15, Math.floor(life * 16))); partCount++ } burst(t, .45, { n: 16, seed: 3, pos: arcP(.5), speed: 5, drag: 1.5, grav: 3, life: .8, s0: .25, s1: .05, col: pl.core, col2: pl.main, kind: 'ember', a: 1.3, delay: .2 }); burst(t, .5, { n: 6, seed: 4, pos: arcP(.6), speed: 1.5, grav: 1.5, life: 1, s0: 1.2, s1: 2.6, col: C('#12040a'), kind: 'dsmoke', frames: 1, a: .6 }) }
        if (v === 'B') { crescent(ctr.clone().add(V(0, -.1, 0)), R, 2.2, -Math.PI / 2 + 1.35 + .1, .18, pl.main, pl.core, 1.5 * fade, clamp(s * 1.05)); crescent(ctr.clone().add(V(0, -.1, 0)), R * 1.12, 1, -Math.PI / 2 + 1.35 + .1, .18, C('#b0001a'), pl.main, .9 * fade, clamp(s * 1.05 - .08)); shardBurst(t, hit, { n: 6, seed: 5, pos: arcP(.55), speed: 5, life: .6, size: .4 }) }
        if (v === 'C') { trail(t, .2, tt => { const k = clamp((tt - .38) / .22); const p = arcP(k); return { a: p.clone().lerp(ctr, .18), b: p.clone().lerp(ctr, -.12) } }, pl.core, pl.main, 1.8 * fade); trail(t, .26, tt => { const k = clamp((tt - .38) / .22); const p = arcP(k); return { a: p.clone().lerp(ctr, .35), b: p.clone().lerp(ctr, .05) } }, pl.main, C('#b0001a'), 1.1 * fade); if (s >= 1 && t < .75) beam(arcP(0), arcP(1), .9, pl.main, 1.4 * (1 - (t - .6) / .15), t, .4) }
      }
      if (t > .38) { const tf = Math.exp(-(t - .4) * 5); post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .22 * tf * (t > .38 ? 1 : 0)); post.con = Math.max(post.con, 1 + .12 * tf) }
      HIT[v](t, hit, ep.clone().add(V(-.5, 2.8, 0)), pl, 41, .9);
    } },
  // N6 Ignite: an expanding fire ring, a flash ball, a flame fountain and a boom (red / black / white)
  N6: { L: 2.6, hero: 'assassin', cam: [V(-1, 6.2, 15.5), V(1.5, 2.2, 0)],
    pose(t) { const p = kf(t, [[0, 0], [.3, 1, eo], [1.2, 1], [1.7, 0]]); return { pos: HX, yaw: FACE, R: [.3 + 1.3 * p, .1, .4 + 1.3 * p, 0], L: [.25, .25, .4, .2], wR: 1.3, wL: 1.2 } },
    fx(t, v, h) { const pl = PAL.blood; const ep = EN.clone(); const go = .45; const age = t - go; const kb = kf(t, [[go, 0], [go + .15, .5, eo], [go + .9, 0]]); enemy(0, ep.clone().add(V(kb * .3, 0, 0)), -Math.PI / 2, -kb * .2); enemyGlow(0, pl.main, .8 * Math.exp(-Math.max(age, 0) * 2) * (age > 0 ? 1 : 0));
      if (t > .3 && t < go) { const p = boneW(h, 'RightHand').lerp(ep.clone().setY(2.4), (t - .3) / .15); P.glow.add(p, 1, pl.main, 1); partCount++ }
      if (age < 0) return; const base = ep.clone().setY(.1), mid = ep.clone().setY(2.4);
      lightPulse(t, go, mid, pl.main, 1.6, 4); post.shake = Math.max(post.shake, .3 * Math.exp(-age * 8)); post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .15 * Math.exp(-age * 4));
      burst(t, go, { n: 1, seed: 1, pos: mid, speed: 0, life: .3, s0: 2.5, s1: 5, col: pl.core, kind: 'flash', frames: 1, a: .9 });
      const k1 = clamp(age / .55); if (k1 < 1) ring(base, lerp(.4, 4.2, eo(k1)), pl.main, 1.6 * (1 - k1), .14);
      if (v === 'A') { burst(t, go, { n: 22, seed: 3, pos: base.clone().setY(.5), dir: V(0, 1, 0), spread: .3, speed: 9, drag: 1.2, grav: -4, life: 1.1, s0: 1.4, s1: .6, col: pl.core, col2: pl.main, kind: 'flame', frames: 1, a: 1.2, delay: .35 }); burst(t, go, { n: 18, seed: 4, pos: mid, speed: 10, drag: 2, grav: -10, life: .8, s0: .3, s1: .05, col: pl.core, col2: pl.main, kind: 'ember', a: 1.4, stretch: 2.5 }); burst(t, go + .1, { n: 8, seed: 5, pos: mid.clone().setY(3), speed: 2, grav: 1.5, life: 1.6, s0: 1.4, s1: 3, col: C('#12040a'), kind: 'dsmoke', frames: 1, a: .7 }) }
      if (v === 'B') { const kb2 = clamp(age / .4); if (kb2 < 1) sphere(mid, lerp(.6, 2.6, eo(kb2)), pl.main, 1.2 * (1 - kb2), .2, 0, t); const kc = clamp(age / .25); sphere(mid, 1 - .6 * kc, pl.core, (1 - kc) * 1.2, 0, 0, t); const kp = clamp(age / 1.1); if (kp < 1) { pillar(base, 1.2, 7 * eo(clamp(kp * 3)), pl.main, (1 - kp) * .9); pillar(base, .45, 9 * eo(clamp(kp * 3)), pl.core, (1 - kp) * .6) } rockBurst(t, go, { n: 8, seed: 6, pos: base, speed: 3, up: 8, size: .22, life: 1.4, glow: pl.main }) }
      if (v === 'C') { const r = rng(7); for (let i = 0; i < 7; i++) { const a = r() * TAU, tilt = .15 + r() * .35; const L = 7 * eo(clamp(age / .3)); const al = 1.5 * (1 - sm(.4, .9, age)); if (al > 0) beam(base, base.clone().add(V(Math.cos(a) * L * tilt, L, Math.sin(a) * L * tilt)), .5 + r() * .4, i % 3 ? pl.main : pl.core, al, t, .3) } for (let i = 0; i < 3; i++) trail(t, .4, tt => { const a2 = tt - go; const ang = a2 * 8 + i * TAU / 3; const q = base.clone().add(V(Math.cos(ang) * 1.3, Math.max(0, a2) * 6, Math.sin(ang) * 1.3)); return { a: q, b: q.clone().add(V(0, .4, 0)) } }, pl.core, pl.main, 1.2 * (1 - sm(.6, 1.1, age))) }
    } },
  // N7 scorch pips: 1-3 flame pips over a monster; full pulses white-hot ("slash now")
  N7: { L: 3.2, hero: 'assassin', cam: [V(.5, 5, 12.5), V(1.5, 3, 0)], hits: [.35, .95, 1.55],
    pose(t) { let s = 0; for (const c of this.hits) s += Math.exp(-Math.pow((t - c) / .09, 2)); return { pos: HX.clone().add(V(2.6, 0, 0)), yaw: FACE, twist: -.4 * s, R: [.5 + 1.2 * s, .3 - .6 * s, .6 + 1.1 * s, -.4 * s], L: [.3, .2, .5, .2], wR: .5 + .5 * s } },
    fx(t, v, h) { const pl = PAL.blood; const ep = EN.clone().add(V(.4, 0, 0)); enemy(0, ep, -Math.PI / 2, -.1 * this.hits.reduce((a, c) => a + Math.exp(-Math.pow((t - c - .08) / .08, 2)), 0));
      const n = this.hits.filter(c => t > c).length; const full = n >= 3; const hot = full ? .5 + .5 * Math.sin((t - 1.55) * 14) : 0;
      this.hits.forEach((c, i) => HIT[v](t, c, ep.clone().add(V(-.7, 2.8, 0)), pl, 51 + i, .6));
      for (let i = 0; i < n; i++) { const born = this.hits[i]; const pop = eo(clamp((t - born) / .2)); const p = ep.clone().add(V(0, 5.3, (i - 1) * .9)); const col = full ? pl.core.clone().lerp(pl.main, 1 - hot) : pl.main;
        if (v === 'A') { P.flame.add(p, (1 + .35 * hot) * pop, col, 1.2, Math.floor(t * 18 + i * 5) % 16); P.glow.add(p, 1.4 * pop, pl.main, .5 + .5 * hot); partCount += 2 }
        if (v === 'B') { sphere(p, .32 * pop * (1 + .3 * hot), col, 1.3, .1, 1, t); thorn(p.clone().add(V(0, -.2, 0)), V(0, 1, 0), .7 * pop, 1.4) }
        if (v === 'C') { trail(t, .3, tt => { const a = tt * 8 + i * 2; const q = p.clone().add(V(Math.cos(a) * .45, Math.sin(a * 1.3) * .1, Math.sin(a) * .45)); return { a: q, b: q.clone().add(V(0, .18, 0)) } }, col, pl.main, 1.3 * pop); P.glow.add(p, .8 * pop, col, .9); partCount++ } }
      if (full) { const p = ep.clone().add(V(0, 5.3, 0)); if (v === 'C') ring(p, 1.8 + .2 * hot, pl.core, .9 * hot, .1, V(0, 1, 0)); else if (v === 'B') ring(p.clone().setY(5.1), 1.9, pl.core, .8 * hot, .12); else { P.flash.add(p, 3 * hot, pl.core, .4 * hot, 2); partCount++ } text('SLASH!', '#ffffff', p.clone().add(V(0, 1.2, 0)), .9, sm(1.6, 1.7, t) * (1 - sm(2.9, 3.1, t))); post.light = Math.max(post.light, 10 * hot); post.lightCol.copy(pl.core); post.lightPos.copy(p) }
    } },
  // N8 status marks: exposed, marked, poison (monsters); shield, fury (hero)
  N8: { L: 4, hero: 'archer', cam: [V(0, 6, 16.5), V(0, 3, 0)],
    pose(t) { return { pos: HX.clone().add(V(-.5, 0, 0)), yaw: FACE, R: [.2, .2, .3, .1], L: [.3, .1, .4, .1], wL: [0, 1, .05], hide: { arrow: true } } },
    fx(t, v, h) { const ep = [EN.clone().add(V(-1.4, 0, -1.2)), EN.clone().add(V(2.4, 0, 1.2))]; ep.forEach((p, i) => enemy(i, p, -Math.PI / 2 + (i ? -.3 : .3)));
      const W = C('#ffffff'), RD = C('#ff1a2e'), PU = C('#8a2bff'), CY = C('#4de8ff'), BL = C('#1f4bff');
      const marks = [ // [icon, colour, colour2, where, born]
        [0, W, CY, ep[0].clone().add(V(0, 5.2, -.6)), .2], [1, RD, C('#b0001a'), ep[1].clone().add(V(0, 5.2, 0)), .7], [2, PU, C('#c06bff'), ep[0].clone().add(V(0, 5.2, .7)), 1.2],
        [3, CY, BL, null, 1.7], [4, RD, C('#05050a'), null, 2.2]];
      const hc = h.root.position.clone();
      for (const [ic, col, col2, at, born] of marks) { const k = eo(clamp((t - born) / .25)); if (k <= 0) continue; const fade = 1 - sm(3.6, 3.95, t);
        const p = at || hc.clone().add(V(ic === 3 ? 0 : .2, ic === 3 ? 2.8 : 6.2, ic === 3 ? 0 : 0)); const a = fade;
        if (ic === 3) { // shield: on the hero itself
          if (v === 'A') { burst(t, born, { n: 14, seed: 3, pos: p, speed: 0, inward: -2, life: .9, s0: .35, s1: .1, col: CY, kind: 'ember', a: .9 * a, delay: 2.2 }); P.icon.add(hc.clone().add(V(0, 6.3, -.7)), .9 * k, CY, a, 3); P.glow.add(p, 5 * k, BL, .35 * a); partCount += 2 }
          if (v === 'B') sphere(p, 2.6 * k, CY, .9 * a, 0, 1, t, 1.25);
          if (v === 'C') { for (let i = 0; i < 3; i++) trail(t, .5, tt => { const an = tt * 4 + i * TAU / 3; const q = p.clone().add(V(Math.cos(an) * 1.7, Math.sin(tt * 3 + i) * 1.6, Math.sin(an) * 1.7)); return { a: q, b: q.clone().add(V(0, .3, 0)) } }, CY, BL, 1.2 * a * k) }
          continue }
        if (ic === 4) { heroGlow(h, RD, .35 * k * a * (.7 + .3 * Math.sin(t * 10))); if (v === 'A') burst(t, born, { n: 16, seed: 9, pos: hc.clone().setY(.5), dir: V(0, 1, 0), spread: .3, speed: 4, life: .7, s0: .9, s1: .3, col: RD, col2: C('#05050a'), kind: 'flame', frames: 1, a: a, delay: 1.8 }); }
        if (v === 'A') { P.icon.add(p, 1.1 * k, col, a, ic); P.glow.add(p, 2 * k, col2, .5 * a); partCount += 2; if (ic === 2) burst(t, born, { n: 6, seed: 5, pos: p.clone().add(V(0, -.6, 0)), speed: .2, grav: -2, life: .8, s0: .3, s1: .2, col: PU, kind: 'glow', a: a, delay: 2.4 }) }
        if (v === 'B') { P.icon.add(p, .9 * k, col, a, ic); partCount++; ring(p.clone().add(V(0, -.75, 0)), (.9 + .08 * Math.sin(t * 6 + ic)) * k, col, a * 1.1, .14); ring(p.clone().add(V(0, -.35, 0)), .55 * k, col2, a * .8, .18); if (ic === 1) { for (let j = 0; j < 4; j++) { const an = j / 4 * TAU + t * 2; thorn(p.clone().add(V(Math.cos(an) * 1.3, -.4, Math.sin(an) * 1.3)), V(-Math.cos(an), -.3, -Math.sin(an)), .6, .6) } } }
        if (v === 'C') { P.icon.add(p, .8 * k, col, a, ic); partCount++; const s = 1 * k; const br = [[-1, 1], [1, 1], [1, -1], [-1, -1]]; for (const [bx, by] of br) { const c0 = p.clone().add(V(0, by * s * .8, bx * s * .8)); beam(c0, c0.clone().add(V(0, 0, -bx * .45)), .14, col, a * 1.4, t); beam(c0, c0.clone().add(V(0, -by * .45, 0)), .14, col, a * 1.4, t) } trail(t, .5, tt => { const an = tt * 5 + ic; const q = p.clone().add(V(Math.sin(an) * .2, Math.sin(an) * .9 - .2, Math.cos(an) * .9)); return { a: q, b: q.clone().add(V(0, .12, 0)) } }, col2, col, a) }
      }
      text('EXPOSED', '#ffffff', ep[0].clone().add(V(0, 6.6, 0)), .55, sm(.2, .35, t) * (1 - sm(3.6, 3.95, t))); text('MARKED', '#ff4a58', ep[1].clone().add(V(0, 6.6, 0)), .55, sm(.7, .85, t) * (1 - sm(3.6, 3.95, t)));
    } },
  // N9 heal: rising sparkles in a ring round the hero, "+N" on a big heal
  N9: { L: 2.6, hero: 'archer', cam: [V(0, 4.5, 11.5), V(0, 2.8, 0)],
    pose(t) { return { pos: V(0, 0, 0), yaw: .35, R: [.2, .2, .3, .1], L: [.3, .1, .4, .1], wL: [0, 1, .05], hide: { arrow: true }, lean: -.05 * Math.sin(t * 2) } },
    fx(t, v, h) { const pl = PAL.heal; const c = h.root.position.clone(); const on = sm(.2, .4, t) * (1 - sm(1.7, 2.1, t)); heroGlow(h, pl.main, .35 * on);
      const R = 1.9, pts = 6;
      if (v === 'A') { for (let i = 0; i < pts; i++) { const a = i / pts * TAU; burst(t, .2, { n: 4, seed: 11 + i, pos: c.clone().add(V(Math.cos(a) * R, .3, Math.sin(a) * R)), dir: V(0, 1, 0), spread: .15, speed: 4.5, life: .8, s0: .55, s1: 0, col: pl.core, col2: pl.main, kind: 'ember', a: 1.2 * on, delay: 1.6 }) } P.glow.add(c.clone().setY(2.5), 6 * on, pl.main, .3 * on); partCount++ }
      if (v === 'B') { for (let i = 0; i < 3; i++) { const ph = ((t * .9 + i / 3) % 1); ring(c.clone().setY(.2 + ph * 5), R * (1 - ph * .35), i ? pl.main : pl.core, 1.3 * on * (1 - ph), .1) } const kp = on; if (kp > 0) pillar(c, R * .9, 6 * kp, pl.main, .45 * kp) }
      if (v === 'C') { for (let i = 0; i < 3; i++) trail(t, .5, tt => { const ph = ((tt * .8 + i / 3) % 1); const an = ph * TAU * 1.5 + i * 2; const q = c.clone().add(V(Math.cos(an) * R, ph * 5.5, Math.sin(an) * R)); return { a: q, b: q.clone().add(V(0, .35, 0)) } }, pl.core, pl.main, 1.4 * on); if (on > .2) { beam(c.clone().setY(0), c.clone().setY(7), 2.2, pl.main, .35 * on, t); beam(c.clone().setY(0), c.clone().setY(7), .5, pl.core, .5 * on, t) } }
      post.light = Math.max(post.light, 9 * on); post.lightCol.copy(pl.main); post.lightPos.copy(c.clone().setY(3));
      const nt = t - .9; if (nt > 0 && nt < 1.1) text('+45', '#bff6ff', c.clone().add(V(1.6, 5 + nt * 1.4, 0)), .9, (1 - sm(.6, 1.1, nt)) * sm(0, .1, nt));
    } },
  // N10 critical hit: sparks (and a dark star behind), a big CRIT number, your swing stops a moment
  N10: { L: 2.1, hero: 'assassin', cam: [V(.5, 4.8, 12), V(1.5, 2.8, 0)],
    pose(t) { const s = kf(t, [[0, 0], [.3, -.3, eo], [.42, 1, eo], [.52, 1], [1.2, 1], [1.7, 0]]); return { pos: HX.clone().add(V(2.4, 0, 0)), yaw: FACE, crouch: .2 + .2 * clamp(s), lean: .25 * clamp(s), twist: -.3 * s, R: [.5 + 1.1 * clamp(s), .15, .4 + 1.3 * clamp(s), -.1], L: [.4, .3, .6, .2], wR: 1.45 } },
    fx(t, v, h) { const pl = PAL.assassin; const ep = EN.clone().add(V(.4, 0, 0)); const hit = .44; const kb = kf(t, [[hit, 0], [hit + .14, .6, eo], [hit + .7, 0]]); enemy(0, ep.clone().add(V(kb, 0, 0)), -Math.PI / 2, -kb * .35);
      const p = ep.clone().add(V(-.7, 2.9, 0)); const age = t - hit; if (age < 0) return; const fl = Math.exp(-age * 7);
      post.shake = Math.max(post.shake, .35 * fl); post.con = Math.max(post.con, 1 + .2 * fl); post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .15 * fl);
      if (v === 'A') { burst(t, hit, { n: 1, seed: 1, pos: p, speed: 0, life: .4, s0: 2.6, s1: 5, col: pl.dark, kind: 'dsmoke', frames: 1, a: .8 }); burst(t, hit, { n: 1, seed: 2, pos: p, speed: 0, life: .32, s0: 2.4, s1: 4.6, col: pl.core, kind: 'flash', frames: 1, a: 1 }); burst(t, hit, { n: 24, seed: 3, pos: p, speed: 14, drag: 3, grav: -10, life: .55, s0: .4, s1: .06, col: pl.core, col2: pl.main, kind: 'ember', a: 1.5, stretch: 3 }); P.icon.add(p, 2.2 * eo(clamp(age / .1)) * (1 - sm(.15, .35, age)), pl.main, 1, 7); partCount++ }
      if (v === 'B') { shardBurst(t, hit, { n: 12, seed: 4, pos: p, speed: 9, life: .8, size: .5 }); const k = clamp(age / .35); if (k < 1) { ring(p, lerp(.3, 3, eo(k)), pl.core, 1 * (1 - k), .1, cam.position.clone().sub(p)); ring(p, lerp(.2, 2.2, eo(k)), pl.main, 1.2 * (1 - k), .2, cam.position.clone().sub(p)); sphere(p, lerp(.4, 1.3, eo(k)), pl.main, .55 * (1 - k), .4, 0, t) } }
      if (v === 'C') { const k = clamp(age / .35); if (k < 1) { const L = lerp(1, 3.4, eo(k)); beam(p.clone().add(V(0, L * .7, -L * .7)), p.clone().add(V(0, -L * .7, L * .7)),   .6 * (1 - k * .6), pl.core, 1.2 * (1 - k), t); beam(p.clone().add(V(0, L * .7, L * .7)), p.clone().add(V(0, -L * .7, -L * .7)), .6 * (1 - k * .6), pl.main, 1.2 * (1 - k), t) } trail(t, .18, tt => { const kk = clamp((tt - .3) / .14); const q = boneW(h, 'RightHand'); return { a: q, b: q.clone().add(V(.6 * kk, .4, 0)) } }, pl.core, pl.main, 1 - sm(.5, .7, t)) }
      lightPulse(t, hit, p, pl.main, 1.3, 6);
      text('CRIT! 245', '#ff4a58', p.clone().add(V(0, 1.6 + age * .8, 0)), 1.05 * (1 + .25 * Math.exp(-age * 14)), sm(0, .05, age) * (1 - sm(1, 1.4, age)));
    } },
  // N11 hit flash: every landed hit shows on the target (the old one tinted the monster red)
  N11: { L: 1.9, hero: 'assassin', cam: [V(.5, 4.5, 11.5), V(1.5, 2.8, 0)], hits: [.35, .9],
    pose(t) { let s = 0; for (const c of this.hits) s += Math.exp(-Math.pow((t - c) / .09, 2)); return { pos: HX.clone().add(V(2.4, 0, 0)), yaw: FACE, twist: -.4 * s, R: [.5 + 1.2 * s, .3 - .6 * s, .6 + 1.1 * s, -.4 * s], L: [.3 + .9 * s, .2, .5 + .8 * s, .2], wR: .5 + .5 * s } },
    fx(t, v, h) { const pl = PAL.assassin; const ep = EN.clone().add(V(.4, 0, 0)); let kb = 0; for (const c of this.hits) kb += kf(t, [[c, 0], [c + .08, .3, eo], [c + .4, 0]]); enemy(0, ep.clone().add(V(kb, 0, 0)), -Math.PI / 2, -kb * .3);
      this.hits.forEach((c, i) => { const age = t - c; const p = ep.clone().add(V(-.6, 2.6 + i * .4, (i ? -.3 : .3)));
        if (v === 'B' && age > 0) enemyGlow(0, pl.core.clone().lerp(pl.main, clamp(age / .12)), .75 * Math.exp(-age * 14));
        HIT[v](t, c, p, pl, 61 + i * 3, .75);
        if (v === 'A' && age > 0) enemyGlow(0, pl.main, .5 * Math.exp(-age * 18));
        if (v === 'C' && age > 0 && age < .18) { trail(t, .14, tt => { const k = clamp((tt - c + .1) / .12); const q = p.clone().add(V(0, lerp(1, -1, k), lerp(-1.2, 1.2, k))); return { a: q.clone().add(V(-.2, 0, 0)), b: q.clone().add(V(.2, 0, 0)) } }, pl.core, pl.main, 1.5) } });
    } },
};

/* ---------------- render one card ---------------- */
export function renderCard(id, v, t, ctx2d) {
  const I = IDEAS[id]; const h = HEROES[I.hero]; if (!h || !h.ok) return 0;
  resetFrame(); cam.position.copy(I.cam[0]); cam.lookAt(I.cam[1]); cam.updateMatrixWorld(true);
  const pose = I.pose(t); poseHero(h, pose); I.fx(t, v, h); if (h.w.arrow && I.id !== 'N4' && id !== 'N4') h.w.arrow.g.visible = false;
  if (post.shake > 0) { const s = post.shake; cam.position.add(V(Math.sin(t * 91) * s, Math.sin(t * 73 + 1) * s * .7, 0)); cam.lookAt(I.cam[1]) }
  flushFrame(); composer.render();
  const c = ctx2d.canvas; ctx2d.drawImage(renderer.domElement, 0, 0, c.width, c.height); return partCount;
}
export const IDEA_LIST = IDEAS;
export const ready = Promise.all([
  loadHero('mage', A.mage, { staff: { url: A.staff, pal: A.staffPal, len: 5, grip: .38 } }),
  loadHero('assassin', A.assassin, { blade: { url: A.bladeR, pal: A.bladePal, len: 1.9, grip: .1, wideDown: true }, bladeL: { url: A.bladeL, pal: A.bladePal, len: 1.9, grip: .1, wideDown: true, side: 'L' } }),
  loadHero('archer', A.archer, { bow: { url: A.bow, pal: A.bowPal, len: 4.4, grip: .5, side: 'L' }, arrow: { url: A.arrow, pal: A.arrowPal, len: 2.6, grip: 0, side: 'R' } }),
]);
