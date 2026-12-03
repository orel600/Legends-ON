// ARCHER: bow (left hand) + arrows, moves from ArcherKitConfig + ClassSkillConfig (Fan Volley, Hunter's Mark, Arrow Storm).
// Class colour: sapphire blue + white (default set "sapphire"). Styles: A frost glass, B starfall, C spirit wind.
// Every effect mixes the 5 Roblox systems: PART (burst), FLIP (shard/star/feather/smoke sheets), TRAIL/BEAM, MESH+TWEEN
// (rings, spheres, decals, crystal spikes, net), POST (bloom/contrast/blur/CA + one light).
let E; // engine API, set in placeWeapons/fx calls
const ways = {
  sapphire: { he: 'ספיר: שחור-כחול-לבן', main: '#1f4bff', hot: '#7fa6ff', core: '#ffffff', acc: '#4de8ff', rim: ['#1f4bff', '#9fc0ff'], cells: ['#15171f', '#4a5266', '#1f4bff', '#9fd0ff', '#0d1a4a'], glow: '#4f86ff', note: 'ספיר: קליפה שחורה, לוחות כחולים ופסי זוהר תכלת-לבן. הצבע של הקשת.' },
  moonsilver: { he: 'כסף ירח: שחור-לבן', main: '#cfdcff', hot: '#ffffff', core: '#ffffff', acc: '#4de8ff', rim: ['#ffffff', '#4de8ff'], cells: ['#18181e', '#8a90a2', '#e6e9f2', '#ffffff', '#2c3040'], glow: '#ffffff', note: 'כסף ירח: קליפה שחורה, לוחות לבנים וזוהר לבן. המכות נהיות לבנות-כסופות.' },
  bloodhunt: { he: 'ציד דם: שחור-אדום', main: '#ff1a2e', hot: '#ff6b7a', core: '#ffffff', acc: '#b0001a', rim: ['#ff1a2e', '#8a2bff'], cells: ['#19171c', '#45434c', '#c0121f', '#ff4250', '#3a0a10'], glow: '#ff2a3a', note: 'ציד דם: קליפה שחורה, לוחות אדומים וזוהר אדום. המכות נהיות אדומות.' },
};
function pals(way) {
  const w = ways[way], C = E.C;
  const base = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04050c'), smoke: C('#05060c'), tint: C(w.main) };
  return { A: { ...base }, B: { ...base, main: C(w.main), hot: C(w.core), acc: C(w.hot) }, C: { ...base, main: C(w.hot), hot: C(w.core), acc: C(w.main) }, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) };
}
// ---------------- weapons ----------------
let stringLine = null, nockArrow = false;
function placeWeapons(o, api) {
  E = api; const { V } = E;
  const L = E.hand(-1), f = E.heroFwd(), up = V(0, 1, 0);
  // bow in the left hand: limbs vertical-ish (tilted by o.bowTilt), belly toward the target
  const tilt = o.bowTilt ?? .12; const dy = up.clone().applyAxisAngle(f, tilt).normalize();
  const aimDir = o.aimUp ? f.clone().multiplyScalar(Math.cos(o.aimUp)).add(V(0, Math.sin(o.aimUp), 0)).normalize() : f;
  const dy2 = dy.clone().sub(aimDir.clone().multiplyScalar(dy.dot(aimDir))).normalize();
  E.placeWeapon(0, L.grip.clone().addScaledVector(L.fa, .05), dy2, aimDir);
  if (!stringLine) { stringLine = new E.THREE.Line(new E.THREE.BufferGeometry().setFromPoints([V(), V(), V()]), new E.THREE.LineBasicMaterial({ color: 0xdfe8ff, transparent: true, opacity: .8 })); E.scene.add(stringLine) }
  const top = E.wpt(0, 0, 1.36, .0), bot = E.wpt(0, 0, -1.36, .0); const R = E.hand(1);
  const pull = o.draw ? top.clone().lerp(bot, .5).lerp(R.grip, o.draw) : top.clone().lerp(bot, .5);
  const pa = stringLine.geometry.attributes.position; pa.setXYZ(0, top.x, top.y, top.z); pa.setXYZ(1, pull.x, pull.y, pull.z); pa.setXYZ(2, bot.x, bot.y, bot.z); pa.needsUpdate = true; stringLine.geometry.computeBoundingSphere();
  arch.nock = o.draw > .05 && o.nock !== false ? { tail: pull.clone(), dir: aimDir.clone() } : null;
}
const arch = { nock: null };
function nockDraw() { if (arch.nock) E.arrowAt(arch.nock.tail.clone().addScaledVector(arch.nock.dir, -.1), arch.nock.dir, 1) }
// ---------------- poses ----------------
const face = Math.PI / 2; let AH;
// bow stance: left arm straight to the target, right hand drawn to the cheek by `draw` (0..1); aimUp tilts both up
function bowPose(t, o = {}) {
  const d = o.draw || 0, up = o.aimUp || 0;
  return { pos: (o.pos || AH).clone(), yaw: o.yaw ?? face, crouch: o.crouch ?? .14, lean: o.lean ?? .05 - up * .25, twist: o.twist ?? 0, draw: d, aimUp: up, nock: o.nock,
    L: [Math.PI / 2 + up, .12, Math.PI / 2 + up, .02], R: [Math.PI / 2 + up * .9 - .1, .55 - d * .1, Math.PI / 2 + up * .8, -.3, 0, -(.55 + d * 1.0)], liftR: o.liftR, liftL: o.liftL, pitch: o.pitch, spinRoll: o.spinRoll, bowTilt: o.bowTilt };
}
function idlePose(t) { const br = Math.sin(t * 2.2); return { ...bowPose(t, { pos: E.V(0, 0, 0), yaw: 0, draw: 0, nock: false, aimUp: -1.05 + .03 * br, crouch: .14 + .03 * br, bowTilt: .35 }), twist: .25 } }
// ---------------- style recipes ----------------
const PALf = st => E.PAL[st];
// arrow in flight from p0 to p1 between t0 and t1, with the style's trail; returns the head position or null
function flight(t, t0, t1, p0, p1, st, seed, o = {}) {
  const { V, clamp, trail, P, burst, ring } = E; const pl = PALf(st);
  if (t < t0 || t > t1 + .02) return null;
  const arc = o.arc || 0, at = tt => { const k = clamp((tt - t0) / (t1 - t0)); const p = p0.clone().lerp(p1, k); p.y += arc * 4 * k * (1 - k); return p };
  const k = clamp((t - t0) / (t1 - t0)); const head = at(t), dir = at(Math.min(t1, t + .01)).sub(at(Math.max(t0, t - .01))).normalize();
  if (k < 1) E.arrowAt(head.clone().addScaledVector(dir, -1.7), dir, 1);
  const tl = Math.min(.12, t - t0) + .001; const side = V(0, 1, 0).cross(dir).normalize();
  if (st === 'A') { trail(t, tl, tt => { const p = at(tt); return { a: p.clone().addScaledVector(side, .14), b: p.clone().addScaledVector(side, -.14) } }, pl.hot, pl.main, 1);
    const r = E.rng(seed); for (let i = 0; i < 5; i++) { const tt = t - i * .025 - r() * .02; if (tt < t0) break; const p = at(tt).add(V(r() - .5, r() - .5, r() - .5).multiplyScalar(.35)); P.shard.add(p, .32, i % 2 ? pl.core : pl.main, .9 * (1 - i / 5), Math.floor(r() * 16), r() * 6); P.dshard.add(p.clone().add(V(0, -.1, 0)), .26, pl.dark, .8 * (1 - i / 5), Math.floor(r() * 16), r() * 6); E.addParts(2) } }
  else if (st === 'B') { trail(t, tl * 1.4, tt => { const p = at(tt); return { a: p.clone().add(V(0, .1, 0)), b: p.clone().add(V(0, -.1, 0)) } }, pl.core, pl.main, 1.2);
    const r = E.rng(seed); for (let i = 0; i < 6; i++) { const tt = t - i * .03; if (tt < t0) break; const p = at(tt).add(V(0, (r() - .5) * .5, (r() - .5) * .5)); P.star.add(p, .55 * (1 - i / 7), i % 2 ? pl.core : pl.main, 1, Math.min(15, 4 + i * 2)); E.addParts(1) } }
  else { for (let s = 0; s < 2; s++) trail(t, tl * 1.3, tt => { const p = at(tt), an = tt * 38 + s * Math.PI; const up2 = side.clone().cross(dir); const o2 = side.clone().multiplyScalar(Math.cos(an) * .32).addScaledVector(up2, Math.sin(an) * .32); return { a: p.clone().add(o2), b: p.clone().add(o2.multiplyScalar(.55)) } }, pl.hot, pl.main, .9);
    const r = E.rng(seed); for (let i = 0; i < 3; i++) { const tt = t - i * .05; if (tt < t0) break; P.feather.add(at(tt).add(V(0, -.15 * i, (r() - .5) * .4)), .45, i % 2 ? pl.core : pl.hot, .8 * (1 - i / 3), Math.floor(r() * 16), r() * 6); E.addParts(1) } }
  return head;
}
// release flash at the bow
function release(t, t0, st, seed, pw = 1) {
  const { V, ring, burst, clamp, eo, lerp } = E; const pl = PALf(st), age = t - t0; if (age < 0 || age > .5) return;
  const p = E.wpt(0, 0, 0, .25), f = E.heroFwd(); const k = clamp(age / .25);
  if (k < 1) { ring(p, lerp(.2, 1.4 * pw, eo(k)), pl.hot, 1.2 * (1 - k), .12, f); ring(p.clone().addScaledVector(f, .6), lerp(.1, .9 * pw, eo(k)), pl.main, (1 - k), .2, f) }
  burst(t, t0, { n: 1, seed, pos: p, speed: 0, life: .16, s0: .9 * pw, s1: 1.6 * pw, col: pl.core, kind: 'flash', frames: 1, a: .7 });
  if (st === 'A') burst(t, t0, { n: 6, seed: seed + 1, pos: p, dir: f, spread: .5, speed: 6, drag: 4, life: .4, s0: .3, s1: .1, col: pl.core, col2: pl.main, kind: 'shard', a: 1.2 });
  else if (st === 'B') burst(t, t0, { n: 6, seed: seed + 1, pos: p, dir: f, spread: .6, speed: 5, drag: 4, life: .45, s0: .5, s1: .1, col: pl.core, col2: pl.main, kind: 'star', frames: 1, a: 1.2 });
  else burst(t, t0, { n: 5, seed: seed + 1, pos: p, dir: f.clone().add(V(0, .3, 0)), spread: .8, speed: 4, drag: 3, grav: -2, life: .6, s0: .5, s1: .35, col: pl.core, col2: pl.hot, kind: 'feather', a: 1 });
  E.post.light = Math.max(E.post.light, 8 * (1 - age / .5)); E.post.lightCol.copy(pl.hot); E.post.lightPos.copy(p);
}
// arrow impact on a target point
function hit(t, t0, pos, st, pw = 1, seed = 1, dir) {
  const { V, C, ring, burst, beam, sphere, decal, thorn, clamp, eo, lerp, sm, rng, P, TAU } = E; const pl = PALf(st), age = t - t0; if (age < 0) return; pw *= 1.35; const fl = Math.exp(-age * 9), pn = Math.min(pw, 1);
  dir = (dir || V(1, 0, 0)).clone().normalize(); const back = dir.clone().negate();
  E.crunch(t, t0, pos, st, pw, seed, back);
  burst(t, t0, { n: 1, seed, pos, speed: 0, life: .26, s0: 1.4 * pw, s1: 2.6 * pw, col: pl.main, kind: 'flash', frames: 1, a: .6 });
  const k = clamp(age / .32); if (k < 1) { ring(pos, lerp(.2, 2 * pw, eo(k)), pl.hot, 1.3 * (1 - k), .13, back); ring(pos, lerp(.3, 2.8 * pw, eo(clamp((age - .04) / .4))), pl.main, .8 * (1 - k), .22, back) }
  const fk = clamp(age / .18); if (fk < 1) { const side = V(0, 1, 0).cross(dir).normalize(); beam(pos.clone().addScaledVector(side, -2 * pw * (fk + .3)), pos.clone().addScaledVector(side, 2 * pw * (fk + .3)), .5 * pw, pl.core, 1.1 * (1 - fk), t); beam(pos.clone().add(V(0, -1.6 * pw * (fk + .3), 0)), pos.clone().add(V(0, 1.6 * pw * (fk + .3), 0)), .4 * pw, pl.main, (1 - fk), t) }
  E.post.bloom = Math.max(E.post.bloom, .9 + .4 * pw * fl);
  if (st === 'A') { // frost glass: crystal shards burst, black crystal spikes grow out of the target, frost crack on the floor
    burst(t, t0, { n: Math.round(14 * pn), seed: seed + 11, pos, dir: back, spread: 1.1, speed: 9 * pw, drag: 2.5, grav: -9, life: .8, s0: .45, s1: .15, col: pl.core, col2: pl.main, kind: 'shard', a: 1.4, spin: 6 });
    burst(t, t0, { n: Math.round(8 * pn), seed: seed + 12, pos, dir: back, spread: 1, speed: 7 * pw, drag: 2.5, grav: -9, life: .8, s0: .4, s1: .1, col: pl.dark, kind: 'dshard', a: 1, spin: 5 });
    const gk = clamp(age / .12) * (1 - sm(.9, 1.4, age)); if (gk > 0) { const r = rng(seed + 13); for (let i = 0; i < 6; i++) { const d = V(r() - .5, r() * .9 + .1, r() - .5).add(back.clone().multiplyScalar(.6)).normalize(); thorn(pos.clone().addScaledVector(d, .2), d, (.6 + r() * .9) * pw * gk) } }
    decal('crack', V(pos.x, .03, pos.z), 1.6 * pw, pl.main, 1.2 * (1 - sm(.8, 1.8, age)), clamp(age / .15), seed);
    burst(t, t0 + .05, { n: Math.round(6 * pn), seed: seed + 14, pos: V(pos.x, .4, pos.z), speed: 1.5, spread: .9, hemi: true, drag: 1, grav: .4, life: 1.4, s0: 1, s1: 2.4, col: pl.main.clone().multiplyScalar(.35), kind: 'smoke', frames: 1, a: .55, fadeIn: 1 });
    E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .18 * fl); E.post.sat = Math.min(E.post.sat, 1 - .25 * fl);
  } else if (st === 'B') { // starfall: star burst, constellation lines snap between the sparks, star sigil on the floor
    burst(t, t0, { n: Math.round(12 * pn), seed: seed + 11, pos, speed: 8 * pw, drag: 3, life: .7, s0: .8, s1: .2, col: pl.core, col2: pl.main, kind: 'star', frames: 1, a: 1.3 });
    if (age < .9) { const r = rng(seed + 15); const pts = []; for (let i = 0; i < 5; i++) { const an = r() * TAU, el = r() * 1.2 - .3, d = (1.2 + r() * 1.3) * pw; pts.push(pos.clone().add(V(Math.cos(an) * d, el * d, Math.sin(an) * d))) } const a = (1 - age / .9) * sm(0, .08, age);
      for (let i = 0; i < 4; i++) beam(pts[i], pts[i + 1], .18, pl.core, a, t); for (const p of pts) { P.star.add(p, .9, pl.core, a, 6); E.addParts(1) } }
    decal('starsigil', V(pos.x, .03, pos.z), 2.2 * pw, pl.main, 1.1 * sm(0, .1, age) * (1 - sm(1, 2, age)), 1, age * .5 + seed);
    const sk = clamp(age / .4); if (sk < 1) sphere(pos, lerp(.3, 1.6 * pw, eo(sk)), pl.main, (1 - sk) * 1.1, 0, 0, t, 1);
    E.post.bri = Math.max(E.post.bri, .03 * fl); E.post.con = Math.max(E.post.con, 1 + .2 * fl);
  } else { // spirit wind: gust rings along the shot, a spiral of wind wraps the target, feathers scatter
    for (let i = 0; i < 3; i++) { const kk = clamp((age - i * .05) / .45); if (kk > 0 && kk < 1) ring(pos.clone().addScaledVector(dir, i * .7 * kk), lerp(.3, (1.4 + i * .5) * pw, eo(kk)), i ? pl.main : pl.core, (1 - kk) * 1.1, .1, dir) }
    if (age < .8) for (let s = 0; s < 2; s++) E.trail(t, .25, tt => { const a = (tt - t0); const an = a * 16 + s * Math.PI, rr = .6 + a * 2.2; const c = pos.clone().add(V(0, a * 3 - .8, 0)); return { a: c.clone().add(V(Math.cos(an) * rr, 0, Math.sin(an) * rr)), b: c.clone().add(V(Math.cos(an) * rr * .7, .25, Math.sin(an) * rr * .7)) } }, pl.core, pl.main, (1 - age / .8));
    burst(t, t0, { n: Math.round(10 * pn), seed: seed + 11, pos, speed: 6 * pw, drag: 2.2, grav: -1.5, life: 1.2, s0: .55, s1: .4, col: pl.core, col2: pl.hot, kind: 'feather', a: 1.2, spin: 3 });
    burst(t, t0, { n: Math.round(6 * pn), seed: seed + 12, pos: V(pos.x, .3, pos.z), speed: 6, spread: .25, dir: V(0, 0, 1).applyAxisAngle(V(0, 1, 0), seed), hemi: true, drag: 3, life: .8, s0: 1, s1: 2.6, col: pl.smoke, kind: 'smoke', frames: 1, a: .6 });
    E.post.blur = Math.max(E.post.blur, .03 * fl); E.post.ctr.copy(E.screenOf(pos));
  }
}
// mark above a target (Piercing mark, Hunter's Mark)
function mark(t, p, st, a, seed) {
  const { V, P, ring, decal } = E; const pl = PALf(st); if (a <= 0) return;
  if (st === 'A') { for (let i = 0; i < 3; i++) { const an = t * 2 + i * 2.1; P.shard.add(p.clone().add(V(Math.cos(an) * .45, Math.sin(t * 3 + i) * .1, Math.sin(an) * .45)), .5, i ? pl.main : pl.core, a, i * 5, an) } P.glow.add(p, 1.4, pl.main, a * .4); E.addParts(4) }
  else if (st === 'B') { P.star.add(p, 1.4 + .2 * Math.sin(t * 8), pl.core, a, 7); P.glow.add(p, 1.8, pl.main, a * .5); ring(p, .8 + .05 * Math.sin(t * 5), pl.main, a * .8, .12); E.addParts(2) }
  else { ring(p, .75, pl.hot, a * .9, .1); for (let i = 0; i < 4; i++) { const an = t * 4 + i * Math.PI / 2; P.feather.add(p.clone().add(V(Math.cos(an) * .6, 0, Math.sin(an) * .6)), .4, pl.core, a, i * 3, an) } E.addParts(4) }
}
// target crosshair decal on the ground (MESH: decal + ring)
function reticle(t, p, st, a, R = 1.4) { const pl = PALf(st); if (a <= 0) return; E.decal(st === 'B' ? 'starsigil' : st === 'A' ? 'hexsigil' : 'runecircle', E.V(p.x, .04, p.z), R, pl.main, a * .9, 1, t * .8); E.ring(E.V(p.x, .06, p.z), R * 1.1, pl.hot, a * .8, .08) }
// ---------------- aura (always on) + wind-up ----------------
function aura(t, st) {
  const { V, P } = E; const pl = PALf(st); E.hero.weapons[0].glow = .35 + .15 * Math.sin(t * 5);
  const top = E.wpt(0, 0, 1.3, 0), bot = E.wpt(0, 0, -1.3, 0);
  for (const [i, p] of [[0, top], [1, bot]]) { P.glow.add(p, .7 + .1 * Math.sin(t * 7 + i), pl.main, .45); E.addParts(1);
    if (st === 'A') { P.shard.add(p.clone().add(V(0, Math.sin(t * 3 + i) * .1, 0)), .3, pl.core, .7, (i * 7 + Math.floor(t * 3)) % 16, t * 2) }
    else if (st === 'B') { P.star.add(p, .5 + .2 * Math.sin(t * 9 + i * 2), pl.core, .9, 6) }
    else { const an = t * 5 + i * 3; P.feather.add(p.clone().add(V(Math.cos(an) * .3, .1, Math.sin(an) * .3)), .3, pl.hot, .6, i * 4, an) } E.addParts(1) }
}
function windup(t, st, wind) {
  const { V, P, rng, TAU, sphere } = E; const pl = PALf(st); E.hero.weapons[0].glow += 2 * wind;
  const tip = arch.nock ? arch.nock.tail.clone().addScaledVector(arch.nock.dir, 1.6) : E.wpt(0, 0, 0, .3);
  P.glow.add(tip, .5 + 1.2 * wind, pl.main, .25 * wind); sphere(tip, .15 + .4 * wind, pl.main, wind, 1, 0, t, 1); E.addParts(1);
  const r = rng(91); for (let j = 0; j < 6; j++) { const an = r() * TAU, el = r() * 2 - 1, d = 1.5 * (1 - ((t * 3 + j / 6) % 1)); const kind = st === 'A' ? 'shard' : st === 'B' ? 'star' : 'feather'; P[kind].add(tip.clone().add(V(Math.cos(an) * d, el * d, Math.sin(an) * d)), .25, j % 2 ? pl.core : pl.main, wind, j * 2, an); E.addParts(1) }
}
// ---------------- moves ----------------
const MOVES = {}, HITS = {};
const CAM = (V) => [V(.5, 4.4, 15.5), V(.6, 2.3, 0)];
function setup(api) {
  E = api; const { V, kf, eo, win, sm, clamp, lerp } = E; AH = V(-5, 0, 0);
  const EN = [V(4.2, 0, -.2), V(6, 0, 1.6), V(6.4, 0, -2)];
  const chest = i => EN[i].clone().add(V(-.4, 2.8, 0));
  // AR1 triple shot: 3 arrows, the burst accelerates (0.45, 0.45, 0.30 s)
  HITS.AR1 = [[.47, 0], [.92, 0], [1.24, 1]];
  MOVES.AR1 = { L: 2.4, cam: CAM(V), pose(t) {
    const d = kf(t, [[0, .1], [.25, 1], [.32, 0, eo], [.42, .2], [.7, 1], [.77, 0, eo], [.86, .2], [1.04, 1], [1.11, 0, eo], [1.5, 0], [2.1, .1]]);
    return bowPose(t, { draw: d, lean: .08 - .05 * Math.sin(t * 30) * (t > .3 && t < 1.2 ? .3 : 0), crouch: .16, pos: AH.clone().add(V(-kf(t, [[0, 0], [.32, .12], [.5, 0], [.77, .12], [.95, 0], [1.11, .18], [1.4, 0]]), 0, 0)) }) },
    fx(t, st) {
      E.enemy(0, EN[0], -Math.PI / 2, 0, kf(t, [[0, 0], [.47, -.15, eo], [.6, 0], [.92, .15, eo], [1.05, 0], [1.24, -.3, eo], [1.6, 0]]));
      if (t < .32 || (t > .42 && t < .77) || (t > .86 && t < 1.11)) nockDraw();
      [[.32, .47], [.77, .92], [1.11, 1.24]].forEach(([a, b], i) => { release(t, a, st, 10 + i, i === 2 ? 1.3 : 1); flight(t, a, b, E.wpt(0, 0, 0, .3), chest(0).add(V(0, [.2, -.2, 0][i], [.25, -.25, 0][i])), st, 30 + i); hit(t, b, chest(0).add(V(0, [.2, -.2, 0][i], [.25, -.25, 0][i])), st, i === 2 ? 1.1 : .6, 40 + i * 7, V(1, 0, 0)) });
    }, budget: 'שיא ~34 חלקיקים, 2 טבעות לחץ, decal אחד, אור אחד' };
  // AR2 piercing shot: 1 s charge, the arrow passes through 3 enemies and MARKS them
  HITS.AR2 = [[1.22, 0], [1.29, 0], [1.37, 1]];
  MOVES.AR2 = { L: 3.1, cam: [V(.5, 4.6, 16.5), V(1.2, 2.3, 0)], pose(t) {
    const d = kf(t, [[0, .1], [.3, .7], [1.1, 1.05], [1.15, 0, eo], [2.2, 0], [2.9, .1]]);
    return bowPose(t, { draw: d, crouch: kf(t, [[0, .12], [1.1, .3], [1.2, .1, eo], [2.8, .12]]), lean: kf(t, [[0, .05], [1.1, .18], [1.18, -.15, eo], [1.6, .05]]), pos: AH.clone().add(V(-kf(t, [[1.12, 0], [1.25, .45, eo], [2.4, .45], [2.9, 0]]), 0, 0)) }) },
    fx(t, st) {
      const pl = PALf(st); const xs = [V(1.2, 0, 0), V(3.6, 0, .1), V(6.2, 0, -.1)];
      xs.forEach((p, i) => { const hT = HITS.AR2[i][0]; E.enemy(i, p, -Math.PI / 2, 0, -kf(t, [[hT, 0], [hT + .12, .35, eo], [hT + .5, .1]])) });
      if (t < 1.15) { nockDraw(); const tip = arch.nock && arch.nock.tail.clone().addScaledVector(arch.nock.dir, 1.6); if (tip) { const k = sm(.2, 1.1, t); E.sphere(tip, .2 + .5 * k, pl.main, k, 1, 0, t, 1); E.P.glow.add(tip, .8 + 2 * k, pl.main, .4 * k); E.burst(t, .2, { n: 14, seed: 77, pos: tip, inward: 2.5, speed: 0, life: .5, s0: .5, s1: .1, col: pl.core, kind: st === 'A' ? 'shard' : st === 'B' ? 'star' : 'feather', frames: st === 'B' ? 1 : 0, a: k, delay: .8 }); E.post.ca = Math.max(E.post.ca, .2 * k); E.post.con = Math.max(E.post.con, 1 + .15 * k); E.addParts(1);
        if (st === 'C') E.ring(tip, 1.4 - k, pl.hot, k, .1, E.heroFwd()) } }
      const p0 = V(-3.8, 3.15, 0), p1 = V(12, 3.15, 0);
      release(t, 1.15, st, 90, 1.6); const head = flight(t, 1.15, 1.55, p0, p1, st, 91);
      if (win(t, 1.15, 1.75)) { const a = 1 - sm(1.4, 1.75, t); E.beam(p0, head || p1, 1.1, pl.main, a, t); E.beam(p0, head || p1, .35, pl.core, a, t) }
      xs.forEach((p, i) => { hit(t, HITS.AR2[i][0], p.clone().add(V(0, 3.15, 0)), st, i === 2 ? 1.2 : .8, 120 + i * 9, V(1, 0, 0)); mark(t, p.clone().add(V(0, 5.1, 0)), st, sm(HITS.AR2[i][0] + .1, HITS.AR2[i][0] + .3, t) * (1 - sm(2.6, 3, t)), i) });
    }, budget: 'שיא ~45 חלקיקים בשלוש הפגיעות, קרן אחת, 3 סימונים' };
  // AR3 net: a net arrow that opens over the enemy and pins it (root 1.5 s)
  HITS.AR3 = [[.8, 1]];
  MOVES.AR3 = { L: 2.9, cam: CAM(V), pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.32, 1], [.4, 0, eo], [2.4, 0], [2.8, .1]]), aimUp: kf(t, [[0, 0], [.3, .25], [.6, .1], [1.2, 0]]), crouch: .2 }) },
    fx(t, st) {
      const pl = PALf(st); const ep = EN[0]; const struggle = t > .8 && t < 2.3 ? Math.sin(t * 22) * .06 : 0; E.enemy(0, ep, -Math.PI / 2, 0, struggle);
      if (t < .4) nockDraw(); release(t, .4, st, 300);
      const top = ep.clone().add(V(0, 4.3, 0)); const head = flight(t, .4, .7, E.wpt(0, 0, 0, .3), top.clone().add(V(-.5, .6, 0)), st, 301, { arc: 1.4 });
      // the net: a dome of glowing strands (BEAM) + knot sparks; opens at .7, drops on the enemy at .8, then pins and fades at 2.3
      const open = sm(.68, .8, t), pin = 1 - sm(2.2, 2.6, t);
      if (t > .68 && pin > 0) { const R = lerp(.4, 2.2, open), h = lerp(4.6, 4.2, open); const pts = (i, j) => { const an = i / 8 * E.TAU, k = j / 3; return ep.clone().add(V(Math.cos(an) * R * Math.sin(k * 1.4 + .2), h * (1 - k * .95) * (1 - .05 * Math.sin(t * 20) * (t > .8 ? 1 : 0)), Math.sin(an) * R * Math.sin(k * 1.4 + .2))) };
        const a = pin * (t < .8 ? .7 : 1) * (.8 + .2 * Math.sin(t * 14));
        for (let i = 0; i < 8; i++) for (let j = 0; j < 3; j++) { E.beam(pts(i, j), pts(i, j + 1), .16, j === 2 ? pl.core : pl.main, a * .9, t + i); if (j > 0 && (i + j) % 2 === 0) E.beam(pts(i, j), pts(i + 1, j), .14, pl.hot, a * .7, t + j) }
        for (let i = 0; i < 8; i++) { E.P[st === 'A' ? 'shard' : st === 'B' ? 'star' : 'feather'].add(pts(i, 3), .5, pl.core, a, i * 2, i); E.addParts(1) }
        E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'starsigil' : 'runecircle', V(ep.x, .04, ep.z), 2.6, pl.main, .9 * pin * open, 1, t * .3); E.ring(V(ep.x, .06, ep.z), 2.5, pl.hot, .8 * pin * open, .08) }
      hit(t, .8, ep.clone().add(V(0, 2.4, 0)), st, .9, 310, V(0, -1, 0));
      if (st === 'A' && t > .8) { const gk = sm(.8, .95, t) * pin; const r = E.rng(5); for (let i = 0; i < 8; i++) { const an = i / 8 * E.TAU; E.thorn(ep.clone().add(V(Math.cos(an) * 1.8, 0, Math.sin(an) * 1.8)), V(-Math.cos(an) * .4, 1, -Math.sin(an) * .4), (1 + r()) * gk) } }
      if (st === 'C' && t > .8 && t < 2.3) E.trail(t, .3, tt => { const an = tt * 9, c = ep.clone().add(V(0, 2 + Math.sin(tt * 3), 0)); return { a: c.clone().add(V(Math.cos(an) * 2, 0, Math.sin(an) * 2)), b: c.clone().add(V(Math.cos(an) * 1.6, .4, Math.sin(an) * 1.6)) } }, pl.core, pl.main, pin * .8);
    }, budget: 'שיא ~30 חלקיקים, 40 קרני רשת קצרות (Beam), decal אחד' };
  // AR4 arrow rain: shoot up, 3 pulses land on the area (0.6 s delay, then every 1 s in the game, sped up here)
  HITS.AR4 = [[.95, 1], [1.55, 0], [2.15, 0]];
  MOVES.AR4 = { L: 3.2, cam: [V(.8, 6.5, 16), V(1.8, 2, 0)], pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.25, 1], [.32, 0, eo], [2.6, 0], [3.1, .1]]), aimUp: kf(t, [[0, 0], [.2, .95], [.6, .95], [1, .1]]), crouch: .2, lean: .05 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.6, 0, 0); E.enemy(0, C0.clone().add(V(0, 0, -.5)), -Math.PI / 2, 0, t > .95 ? Math.sin(t * 18) * .05 : 0); E.enemy(1, C0.clone().add(V(1.8, 0, 2)), -Math.PI / 2.3);
      if (t < .32) nockDraw(); release(t, .32, st, 400); flight(t, .32, .62, E.wpt(0, 0, 0, .3), V(-1, 14, 0), st, 401);
      reticle(t, C0, st, sm(.4, .6, t) * (1 - sm(2.6, 3.1, t)), 3.6);
      // sky sign (MESH decal facing down) where the arrows come from
      if (t > .55 && t < 2.6) E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'starsigil' : 'runecircle', C0.clone().add(V(0, 10, 0)), 3.2, pl.main, sm(.55, .75, t) * (1 - sm(2.3, 2.6, t)), 1, -t * .7, V(0, -1, 0));
      for (const [p0, pw] of HITS.AR4) { const r = E.rng(Math.round(p0 * 100)); for (let i = 0; i < 7; i++) { const an = r() * E.TAU, d = Math.sqrt(r()) * 3.4, land = C0.clone().add(V(Math.cos(an) * d, 0, Math.sin(an) * d)), tl = p0 + (r() - .5) * .14; flight(t, tl - .22, tl, land.clone().add(V(-1.2, 9, 0)), land.clone().add(V(0, .3, 0)), st, 410 + i + p0 * 10);
          if (t > tl && t < tl + 1.5) { E.arrowAt(land.clone().add(V(.16, .85, 0)), V(-.15, -1, 0).normalize(), 1) }
          const age = t - tl; if (age > 0 && age < .35) { E.ring(land.clone().setY(.06), lerp(.1, 1, eo(age / .35)), pl.hot, 1 - age / .35, .14); E.burst(t, tl, { n: 4, seed: i + p0 * 31, pos: land.clone().setY(.2), dir: V(0, 1, 0), spread: .6, speed: 5, grav: -12, life: .35, s0: .2, s1: .05, col: pl.core, kind: st === 'A' ? 'shard' : st === 'B' ? 'star' : 'feather', frames: st === 'B' ? 1 : 0, a: 1.2 }) } }
        hit(t, p0, C0.clone().add(V(0, 1.2, 0)), st, pw ? 1.1 : .7, 420 + p0 * 10, V(0, -1, 0)) }
    }, budget: 'שיא ~40 חלקיקים בכל גל, 7 חצים בכל גל, decal שמיים + קרקע' };
  // AR5 back leap: jumps 12 studs backward (0.25 s), a gust at the take-off, landing skid
  HITS.AR5 = [[.62, 0]];
  MOVES.AR5 = { L: 2.1, cam: [V(-1.5, 4.6, 16), V(-2.2, 2.2, 0)], pose(t) {
    const k = sm(.22, .58, t), x = lerp(1.8, -7.2, eo(k)) + (t > .58 ? -kf(t, [[.58, 0], [.8, .6, eo]]) : 0), y = Math.sin(Math.PI * k) * 2.2; const back = t > .2 && t < .62;
    return bowPose(t, { pos: V(x, y, 0), draw: kf(t, [[0, .1], [.15, 0], [.62, 0], [.9, .7], [1.6, .7], [2, .1]]), crouch: kf(t, [[0, .1], [.18, .55], [.24, .1, eo], [.58, .7], [.8, .3], [1.6, .15]]), lean: kf(t, [[0, .05], [.2, .25], [.3, -.35], [.55, -.2], [.65, .25], [.9, .08]]), pitch: back ? -.35 * Math.sin(Math.PI * k) : 0, liftR: back ? .5 : 0, liftL: back ? .7 : 0 }) },
    fx(t, st) {
      const pl = PALf(st); const p0 = V(1.8, 0, 0); E.enemy(0, V(4.4, 0, 0), -Math.PI / 2, kf(t, [[0, 0], [.15, .25], [.5, 0]]), 0);
      const age = t - .22; if (age > 0) { const k = E.clamp(age / .5); if (k < 1) { E.ring(p0.clone().setY(.06), lerp(.3, 3.4, eo(k)), pl.hot, 1.2 * (1 - k), .1); E.ring(p0.clone().setY(1.5), lerp(.2, 2.2, eo(k)), pl.main, (1 - k), .2, V(1, 0, 0)) }
        E.burst(t, .22, { n: 10, seed: 501, pos: p0.clone().setY(.3), spread: .3, dir: V(1, .25, 0), speed: 9, drag: 3, life: .6, s0: 1, s1: 2.6, col: pl.smoke, kind: 'smoke', frames: 1, a: .7 }); E.crunch(t, .22, p0.clone().setY(1), st, .6, 502, V(1, 0, 0)) }
      if (win(t, .2, .75)) { // afterimages (MESH ghost spheres) + body trail
        for (let i = 0; i < 4; i++) { const tt = t - i * .06; if (tt < .22) break; const k = sm(.22, .58, tt), x = lerp(1.8, -7.2, eo(k)), y = Math.sin(Math.PI * k) * 2.2; E.sphere(V(x, y + 2.6, 0), 1.1, pl.main, .5 * (1 - i / 4), 0, 0, t, 1.9) }
        E.trail(t, .2, tt => { const k = sm(.22, .58, tt), x = lerp(1.8, -7.2, eo(k)), y = Math.sin(Math.PI * k) * 2.2; return { a: V(x, y + 4, 0), b: V(x, y + 1, 0) } }, pl.core, pl.main, 1 - sm(.55, .75, t)) }
      if (st === 'A') { E.burst(t, .25, { n: 12, seed: 510, pos: V(-2, 2, 0), dir: V(1, 0, 0), spread: .6, speed: 3, drag: 1, grav: -6, life: .8, s0: .35, s1: .1, col: pl.core, col2: pl.main, kind: 'shard', a: 1.2, delay: .3 }) }
      else if (st === 'B') { for (let i = 0; i < 8; i++) { const tt = .25 + i * .045; if (t > tt && t < tt + .9) { const k = sm(.22, .58, tt), p = V(lerp(1.8, -7.2, eo(k)), Math.sin(Math.PI * k) * 2.2 + 2.5, 0); E.P.star.add(p, .9 * (1 - (t - tt) / .9), pl.core, 1, Math.min(15, Math.floor((t - tt) * 18))); E.addParts(1); if (i) { const kp = sm(.22, .58, tt - .045); E.beam(p, V(lerp(1.8, -7.2, eo(kp)), Math.sin(Math.PI * kp) * 2.2 + 2.5, 0), .12, pl.main, .8 * (1 - (t - tt) / .9), t) } } } }
      else { E.burst(t, .22, { n: 12, seed: 511, pos: V(0, 2.4, 0), dir: V(1, .3, 0), spread: .8, speed: 6, drag: 2, grav: -1.5, life: 1.3, s0: .55, s1: .4, col: pl.core, col2: pl.hot, kind: 'feather', a: 1.1, spin: 3, delay: .3 }); if (win(t, .2, .9)) for (let s = 0; s < 2; s++) E.trail(t, .3, tt => { const k = sm(.22, .58, tt), c = V(lerp(1.8, -7.2, eo(k)), Math.sin(Math.PI * k) * 2.2 + 2.6, 0), an = tt * 30 + s * Math.PI; return { a: c.clone().add(V(0, Math.cos(an) * 1.5, Math.sin(an) * 1.5)), b: c.clone().add(V(0, Math.cos(an) * 1.1, Math.sin(an) * 1.1)) } }, pl.hot, pl.main, 1 - sm(.6, .9, t)) }
      const lp = V(-7.2, 0, 0), la = t - .6; if (la > 0 && la < .8) { E.ring(lp.clone().setY(.06), lerp(.4, 2.6, eo(E.clamp(la / .4))), pl.main, (1 - la / .8), .12); E.burst(t, .6, { n: 8, seed: 520, pos: lp.clone().setY(.2), dir: V(-1, .3, 0), spread: .5, speed: 6, drag: 4, life: .7, s0: .8, s1: 2, col: pl.smoke, kind: 'smoke', frames: 1, a: .7 }); E.decal(st === 'A' ? 'crack' : st === 'B' ? 'starsigil' : 'runecircle', V(-7.6, .03, 0), 1.6, pl.main, .8 * (1 - la / .8), 1, 1) }
    }, budget: 'שיא ~28 חלקיקים, שובל גוף, 4 צלליות' };
  // AR6 fan volley: 5 arrows in a fan, slow; +50% close
  HITS.AR6 = [[.66, 1]];
  MOVES.AR6 = { L: 2.4, cam: [V(-2.5, 8.5, 15), V(.2, 1.6, 0)], pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.38, 1], [.45, 0, eo], [1.8, 0], [2.3, .1]]), bowTilt: kf(t, [[0, .12], [.3, 1.2], [.6, 1.2], [1, .12]]), crouch: .25, twist: kf(t, [[0, 0], [.3, .2], [.45, -.2, eo], [.9, 0]]) }) },
    fx(t, st) {
      const pl = PALf(st); const tg = [V(4, 0, -3.4), V(3.4, 0, -1.4), V(3, 0, .5), V(3.6, 0, 2.4), V(4.4, 0, 4)];
      [1, 2, 3].forEach((j, i) => E.enemy(i, tg[j].clone().add(V(.6, 0, 0)), -Math.PI / 2, 0, -kf(t, [[.66, 0], [.8, .25, eo], [1.4, .05]])));
      if (t < .45) { nockDraw(); if (t > .25) for (let i = -2; i <= 2; i++) E.arrowAt(arch.nock ? arch.nock.tail.clone() : V(), V(1, 0, i * .18).normalize(), 1) }
      release(t, .45, st, 600, 1.4); const p0 = E.wpt(0, 0, 0, .3);
      tg.forEach((p, i) => { const hp = p.clone().add(V(0, 2.4, 0)); flight(t, .45, .66, p0, hp, st, 610 + i); if (i >= 1 && i <= 3) hit(t, .66 + i * .01, hp, st, .75, 620 + i * 5, hp.clone().sub(p0)); else if (t > .66) E.arrowAt(hp.clone().add(V(1.5, -2.2, 0)), V(.5, -1, 0).normalize(), 1) });
      // the fan itself (MESH wedge = rings + beams on the ground), slow frost/star/wind on the hit enemies
      const fk = sm(.45, .6, t) * (1 - sm(.9, 1.3, t)); if (fk > 0) for (let i = -2; i <= 2; i++) E.beam(p0.clone().setY(.1), tg[i + 2].clone().setY(.1), .4, i ? pl.main : pl.core, fk * .8, t);
      [1, 2, 3].forEach(j => { const a = sm(.75, .9, t) * (1 - sm(2, 2.4, t)); if (a > 0) { E.ring(tg[j].clone().add(V(.6, .1, 0)), 1.3, pl.main, a, .1); E.P[st === 'A' ? 'shard' : st === 'B' ? 'star' : 'feather'].add(tg[j].clone().add(V(.6, 1 + ((t * 1.5 + j * .3) % 1) * 2.5, 0)), .35, pl.core, a, j * 3, t); E.addParts(1) } });
    }, budget: 'שיא ~40 חלקיקים (3 פגיעות קטנות), 5 שובלים, מניפה על הקרקע' };
  // AR7 hunter's mark: long shot marks a monster (+35% from everyone); it dies and the mark jumps on
  HITS.AR7 = [[.86, 1], [1.95, 0]];
  MOVES.AR7 = { L: 3.2, cam: [V(.8, 5, 16.5), V(2, 2.5, 0)], pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.62, 1.05], [.7, 0, eo], [2.6, 0], [3.1, .1]]), aimUp: kf(t, [[0, 0], [.6, .06], [.7, .1], [1, 0]]), crouch: kf(t, [[0, .12], [.6, .3], [.75, .15]]) }) },
    fx(t, st) {
      const pl = PALf(st); const e0 = V(4.8, 0, -.4), e1 = V(7.2, 0, 2.6); const dead = sm(1.5, 1.85, t);
      E.enemy(0, e0, -Math.PI / 2, 0, 0, 1 - dead * .999); E.enemy(1, e1, -Math.PI / 1.7);
      if (t < .7) nockDraw(); release(t, .7, st, 700, 1.3); flight(t, .7, .86, E.wpt(0, 0, 0, .3), e0.clone().add(V(-.3, 2.9, 0)), st, 701);
      hit(t, .86, e0.clone().add(V(-.3, 2.9, 0)), st, 1, 710, V(1, 0, 0));
      const m0 = e0.clone().add(V(0, 5.2, 0)), m1 = e1.clone().add(V(0, 5.2, 0));
      mark(t, m0, st, sm(.9, 1.05, t) * (1 - sm(1.5, 1.7, t)), 1); E.decal('hexsigil', V(e0.x, .04, e0.z), 2, pl.main, sm(.9, 1.05, t) * (1 - dead), 1, t);
      if (t > 1.5) { E.burst(t, 1.5, { n: 14, seed: 720, pos: e0.clone().add(V(0, 2, 0)), speed: 4, drag: 2, life: 1, s0: 1.2, s1: 2.6, col: pl.smoke, kind: 'smoke', frames: 1, a: .8 }); E.crunch(t, 1.5, e0.clone().add(V(0, 2, 0)), st, .8, 721) }
      const jk = E.clamp((t - 1.6) / .35); if (jk > 0 && jk < 1) { const p = m0.clone().lerp(m1, eo(jk)); p.y += Math.sin(Math.PI * jk) * 2.5; E.trail(t, .2, tt => { const k = eo(E.clamp((tt - 1.6) / .35)), q = m0.clone().lerp(m1, k); q.y += Math.sin(Math.PI * k) * 2.5; return { a: q.clone().add(V(0, .2, 0)), b: q.clone().add(V(0, -.2, 0)) } }, pl.core, pl.main, 1); E.P.glow.add(p, 1.5, pl.main, .8); E.addParts(1) }
      hit(t, 1.95, m1.clone().add(V(0, -1.2, 0)), st, .6, 730, V(.3, -1, .3)); mark(t, m1, st, sm(1.95, 2.1, t) * (1 - sm(2.8, 3.2, t)), 2); E.decal('hexsigil', V(e1.x, .04, e1.z), 2, pl.main, sm(1.95, 2.1, t) * (1 - sm(2.8, 3.2, t)), 1, -t);
    }, budget: 'שיא ~36 חלקיקים, סימון אחד שקופץ, decal אחד לכל מטרה' };
  // AR8 arrow storm: arrows rain on an area for 2 s, double on marked monsters
  HITS.AR8 = [[1.05, 0], [1.5, 0], [1.95, 0], [2.45, 1]];
  MOVES.AR8 = { L: 3.7, cam: [V(.2, 7.5, 17), V(2.2, 2, 0)], pose(t) { return bowPose(t, { draw: kf(t, [[0, .1], [.32, 1.05], [.4, 0, eo], [3.2, 0], [3.6, .1]]), aimUp: kf(t, [[0, 0], [.25, 1.1], [.7, 1.1], [1.1, .1]]), crouch: kf(t, [[0, .15], [.3, .35], [.45, .1, eo], [3, .15]]), lean: .05 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.4, 0, 0); E.enemy(0, C0.clone().add(V(-.6, 0, -1.2)), -Math.PI / 2, 0, t > 1 ? Math.sin(t * 20) * .05 : 0); E.enemy(1, C0.clone().add(V(1.4, 0, 1.6)), -Math.PI / 2.4, 0, t > 1 ? Math.sin(t * 17) * .05 : 0); E.enemy(2, C0.clone().add(V(2, 0, -2.4)), -Math.PI / 1.6);
      if (t < .4) nockDraw(); release(t, .4, st, 800, 1.5); flight(t, .4, .7, E.wpt(0, 0, 0, .3), V(0, 15, 0), st, 801);
      mark(t, C0.clone().add(V(-.6, 5, -1.2)), st, 1 - sm(3, 3.5, t), 3);
      const sky = C0.clone().add(V(0, 11, 0)); const sa = sm(.7, 1, t) * (1 - sm(3, 3.5, t));
      if (sa > 0) { E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'starsigil' : 'runecircle', sky, 5, pl.main, sa, 1, t * .4, V(0, -1, 0)); E.ring(sky, 5.4, pl.hot, sa, .06, V(0, -1, 0)); E.P.glow.add(sky, 9, pl.main, .25 * sa); E.addParts(1); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .1 * sa); E.post.sat = Math.min(E.post.sat, 1 - .2 * sa) }
      reticle(t, C0, st, sa, 4.8);
      const r = E.rng(808); for (let i = 0; i < 26; i++) { const tl = .95 + r() * 2, an = r() * E.TAU, d = Math.sqrt(r()) * 4.4, land = C0.clone().add(V(Math.cos(an) * d, 0, Math.sin(an) * d)); flight(t, tl - .2, tl, land.clone().add(V(-.8, 10, 0)), land.clone().add(V(0, .3, 0)), st, 820 + i);
        if (t > tl && t < 3.4) E.arrowAt(land.clone().add(V(.1, .85, 0)), V(-.1, -1, 0).normalize(), 1);
        const age = t - tl; if (age > 0 && age < .3) { E.ring(land.clone().setY(.06), lerp(.1, .9, eo(age / .3)), pl.hot, 1 - age / .3, .14); E.burst(t, tl, { n: 3, seed: 900 + i, pos: land.clone().setY(.2), dir: V(0, 1, 0), spread: .6, speed: 4, grav: -12, life: .3, s0: .18, s1: .05, col: pl.core, kind: st === 'A' ? 'shard' : st === 'B' ? 'star' : 'feather', frames: st === 'B' ? 1 : 0, a: 1.2 }) } }
      HITS.AR8.forEach(([h, b], i) => hit(t, h, C0.clone().add(V(-.6 + (i % 2) * 2, b ? 2.6 : 1.6, -1.2 + (i % 2) * 2.8)), st, b ? 1.4 : .55, 950 + i * 7, V(0, -1, 0)));
    }, budget: 'שיא ~55 חלקיקים במכה הגדולה, 26 חצים, decal שמיים + קרקע. במשחק: פחות חצים באיכות נמוכה' };
}
const INFO = [
  { id: 'AR1', name: 'שלישיית חצים', kit: 'Combo: Three', desc: 'שלוש יריות ברצף, כל אחת מהירה מהקודמת. השלישית חזקה יותר.' },
  { id: 'AR2', name: 'חץ חודר (טעינה)', kit: 'Piercing Shot', desc: 'טעינה של שנייה, ואז חץ אחד שעובר דרך שלושה אויבים ומסמן אותם.' },
  { id: 'AR3', name: 'רשת', kit: 'Special: Net', desc: 'חץ רשת שנפתח מעל האויב ומצמיד אותו לרצפה לשנייה וחצי.' },
  { id: 'AR4', name: 'גשם חצים', kit: 'Special: Rain', desc: 'יורה למעלה, ושלושה גלים של חצים נופלים על אזור.' },
  { id: 'AR5', name: 'קפיצה לאחור', kit: 'Escape: Back', desc: 'קפיצה של 12 צעדים אחורה, הרחק מהאויב. ההגנה של הקשת.' },
  { id: 'AR6', name: 'מניפת חצים', kit: 'Fan Volley (רמה 5)', desc: 'חמישה חצים במניפה שמאטים. אויבים קרובים חוטפים יותר.' },
  { id: 'AR7', name: 'סימון הצייד', kit: "Hunter's Mark (רמה 15)", desc: 'ירייה ארוכה שמסמנת אויב. כשהוא מת, הסימון קופץ לאויב הבא.' },
  { id: 'AR8', name: 'סערת חצים', kit: 'Arrow Storm (רמה 30)', desc: 'חצים יורדים על אזור שתי שניות. כפול על אויבים מסומנים.' },
];
const STYLES = { A: ['זכוכית כפור', 'רסיסי קריסטל, קוצים שחורים של קרח וסדקי כפור על הרצפה.'], B: ['מטר כוכבים', 'כוכבים מנצנצים, קווי קבוצת כוכבים שנמתחים בין הניצוצות, וחותם כוכבים על הרצפה.'], C: ['רוח הנץ', 'נוצות, ספירלות רוח סביב החץ וטבעות משב לאורך הירייה.'] };
export default { key: 'archer', he: 'הקשת', weapons: [{ key: 'bow', scale: 2.1, rough: .5, metal: .3, base: .1 }], placeWeapons, idlePose, aura, windup, pals, ways, defaultWay: 'sapphire', camZoom: .18, MOVES, HITS, INFO, STYLES, setup, glowCell: 3 };
