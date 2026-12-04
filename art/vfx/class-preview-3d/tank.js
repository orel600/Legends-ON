// TANK class module for the class engine (12-04): TN1-TN8 ported 1:1 from the approved Tank page (art/vfx/tank-preview-3d/fx3d.js,
// branch claude/project-thread-ywoxcj) so the look layer and the motion layer apply to it. Orel picked style C for all eight and
// asked to keep it but recolour it to the void purple-cyan set colour (12-04 note). Weapon: the approved rods + chain (OBJ).
// The motion layer at the bottom gives the Tank its own character: weight that shakes the ground (stomps, quakes, heavy hops).
import { OBJLoader } from 'three/addons/loaders/OBJLoader.js';
import { applyMotion } from './motion.js';
let E, ROD = null, rodMats = {};
let THREE, V, C, TAU, clamp, lerp, eo, ei, eio, sm, win, kf, rng, P, post, burst, ring, trail, beam, sphere, pillar, decal, rockBurst, chain, darkCore, enemy, enemies, screenOf, cam;
const PALp = new Proxy({}, { get: (_, k) => E.PAL[k] }); let PAL = PALp;
const ways = { void: { he: 'סגול-ציאן (void)', main: '#8a2bff', hot: '#c06bff', core: '#efe0ff', acc: '#4de8ff', rim: ['#8a2bff', '#4de8ff'], cells: ['#2a2930', '#4b3a80', '#8463d6', '#c4ffff', '#5a5966'], glow: '#8ff6ff' } };
function pals(way) { const w = ways[way], C = E.C; const b = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04050c'), smoke: C('#07050e'), tint: C(w.main) }; return { A: { ...b }, B: { ...b }, C: { ...b }, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.acc) } }
const RS = 1.7, RY = -.25; // rod OBJ scale + offset inside the weapon holder (rod units: ball 1.0, tip 1.45, pommel -.2)
const ballPos = i => E.wpt(i, 0, 1.0 * RS + RY, 0), tipPos = i => E.wpt(i, 0, 1.45 * RS + RY, 0), pommelPos = i => E.wpt(i, 0, -.2 * RS + RY, 0);
// rods follow the hands: along the forearm, bent by the wrist toward forward (rodR / rodL), optional fixed direction
function placeWeapons(o) { const f = E.heroFwd();
  for (const [i, s, wb, fix] of [[0, 1, o.rodR ?? .9, o.rodDirR], [1, -1, o.rodL ?? .9, o.rodDirL]]) { const H = E.hand(s); const fa = H.fa;
    const perp = f.clone().sub(fa.clone().multiplyScalar(f.dot(fa))); if (perp.lengthSq() < 1e-4) perp.set(0, 1, 0); perp.normalize();
    let dir = fa.clone().multiplyScalar(Math.cos(wb)).addScaledVector(perp, Math.sin(wb)).normalize();
    if (fix && fix[3] > 0) dir.lerp(E.V(fix[0], fix[1], fix[2]).applyQuaternion(E.hero.root.quaternion).normalize(), fix[3]).normalize();
    E.placeWeapon(i, H.hp.clone().addScaledVector(fa, .35), dir, f) } }
function idlePose(t) { const br = Math.sin(t * 2); return { pos: E.V(0, 0, 0), yaw: 0, crouch: .35 + .04 * br, lean: .15, R: [.25 + .03 * br, .35, .5, .1], L: [.25, .35, .5, .1], rodR: .9, rodL: .9 } }
function windup(t, st, wind) { const pl = E.PAL[st]; for (let i = 0; i < 2; i++) { E.P.glow.add(ballPos(i), .6 + 1.4 * wind, pl.main, .3 * wind) } E.addParts(2) }
function heatRods(st, k) { if (k <= 0) return; const pl = PAL[st]; if (st === 'A') { rodMats.M_TankIron.emissive.copy(pl.main); rodMats.M_TankIron.emissiveIntensity = k * 1.6; rodMats.M_TankPurple.emissive.copy(pl.hot); rodMats.M_TankPurple.emissiveIntensity = .6 + k * 2 } else if (st === 'B') { rodMats.M_TankPurple.emissive.copy(pl.hot); rodMats.M_TankPurple.emissiveIntensity = .6 + k * 3 } else { rodMats.M_TankPurple.emissive.copy(pl.main); rodMats.M_TankPurple.emissiveIntensity = .6 + k * 2.5; rodMats.M_TankIron.emissive.set(0xffffff); rodMats.M_TankIron.emissiveIntensity = k * .25 } }

/* ---------------- shared impact recipe (flash + burst + mesh + decal + post + light) ---------------- */
function impact(t, t0, pos, st, pw = 1, seed = 1, opt = {}) {
  const pl = PAL[st], age = t - t0, R = (opt.radius || 4) * pw, pn = Math.min(pw, 1), ka = st === 'C' ? .55 : 1;
  // B: implosion before the hit
  if (st === 'B' && age > -.32 && age < 0) { const k = (age + .32) / .32; ring(pos.clone().setY(pos.y + .05), lerp(R * .9, .2, eo(k)), pl.hot, .9 * k, .1); burst(t, t0 - .32, { n: Math.round(14 * pn), seed: seed + 3, pos, inward: R * .9, speed: 0, life: .34, s0: 1.4 * pw, s1: .3, col: pl.hot, kind: 'wisp', frames: 1, a: .9, fadeAt: .9, delay: .02 }); post.blur = Math.max(post.blur, .03 * k); post.ctr.copy(screenOf(pos)); post.sat = Math.min(post.sat, 1 - .5 * k) }
  if (age < 0) return;
  const fl = Math.exp(-age * 9);
  // flash (flipbook) + light
  burst(t, t0, { n: 1, seed: seed, pos: pos.clone().setY(pos.y + .4), speed: 0, life: .32, s0: 1.8 * pw, s1: 2.8 * pw, col: st === 'C' ? pl.acc : pl.main, kind: 'flash', frames: 1, a: .55, fadeAt: .5 });
  post.light = Math.max(post.light, 28 * pw * fl); post.lightCol.copy(st === 'C' ? pl.core : pl.hot); post.lightPos.copy(pos).setY(pos.y + 1.2);
  post.shake = Math.max(post.shake, .5 * pw * Math.exp(-age * 7)); post.bloom = Math.max(post.bloom, .9 + .45 * pw * fl);
  // shockwave rings (MESH + Tween)
  const k1 = clamp(age / .45); if (k1 < 1) ring(pos.clone().setY(.06), lerp(.5, R, eo(k1)), st === 'C' ? pl.acc : pl.main, 1.4 * ka * (1 - k1), .1);
  const k2 = clamp((age - .06) / .7); if (k2 > 0 && k2 < 1) ring(pos.clone().setY(.08), lerp(.3, R * 1.25, eo(k2)), pl.main, .8 * ka * (1 - k2), .2);
  // extra layers: ground glow, flare, vertical shell, spark streaks, dust ring, distortion
  { const gk = clamp(age / 1.2); if (gk < 1) P.glow.add(pos.clone().setY(.15), R * 2.2 * (.6 + .4 * eo(gk)), pl.main, .16 * ka * (1 - gk)), E.addParts(1);
    const fk = clamp(age / .35); if (fk < 1) { beam(pos.clone().add(V(-R * 1.1 * eo(fk), 1, 0)), pos.clone().add(V(R * 1.1 * eo(fk), 1, 0)), .9 * pw, st === 'A' ? pl.core : pl.hot, .9 * (1 - fk), t); beam(pos.clone().add(V(0, .2, 0)), pos.clone().add(V(0, 1 + 6 * pw * eo(fk), 0)), .7 * pw, pl.main, .9 * (1 - fk), t) }
    const sk = clamp((age - .02) / .35); if (sk > 0 && sk < 1) sphere(pos.clone().setY(.4), lerp(.6, R * .55, eo(sk)), pl.main, .9 * ka * (1 - sk), 0, 0, t, .45);
    burst(t, t0, { n: Math.round(8 * pn), seed: seed + 21, pos: pos.clone().setY(.6), speed: 14 * pw, spread: .95, hemi: true, drag: 3, grav: -6, life: .35, s0: .2, s1: .05, col: pl.core, col2: pl.hot, kind: 'ember', a: 1.6, stretch: 5 });
    const dk = clamp(age / .8); if (dk < 1) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU + seed; const rr = lerp(.6, R * 1.1, eo(dk)); P.smoke.add(pos.clone().add(V(Math.cos(an) * rr, .35 + .3 * dk, Math.sin(an) * rr)), (1 + 1.6 * dk) * pw, pl.smoke, .55 * (1 - dk), Math.min(15, Math.floor(dk * 16)), an); E.addParts(1) }
    post.ca = Math.max(post.ca, .45 * fl); post.wob = Math.max(post.wob, .7 * Math.exp(-age * 5) * (age < .6 ? 1 : 0)); post.ctr.copy(screenOf(pos)) }
  burst(t, t0, { n: Math.round(10 * pn), seed: seed + 61, pos: pos.clone().setY(.7), speed: 10 * pw, spread: .9, hemi: true, drag: 5, grav: .5, life: .6, s0: .9 * pw, s1: 2.2 * pw, col: C('#030104'), kind: 'smoke', frames: 1, a: 1, fadeAt: .45 });
  darkCore(t, t0, pos.clone().setY(pos.y + .9), st, 1.6 * pw, .5); darkCore(t, t0 + .04, pos.clone().setY(.15), st, 2.4 * pw, .7);
  // CRUNCH: fast white snap sparks, flying shards, a crack that stays, embers that keep rising
  burst(t, t0, { n: Math.round(10 * pn), seed: seed + 51, pos: pos.clone().setY(.5), speed: 24 * pw, spread: 1, hemi: true, drag: 6, grav: -4, life: .16, s0: .16, s1: .04, col: C('#ffffff'), col2: pl.core, kind: 'ember', a: 2, stretch: 7 });
  rockBurst(t, t0, { n: Math.round(8 * pn), seed: seed + 53, pos, speed: 7 * pw, up: 5 * pw, size: .14 * pw + .06, life: 1.1 });
  if (age < .06) post.con = Math.max(post.con, 1 + .4 * (1 - age / .06))
  decal(st === 'C' ? 'runecircle' : 'crack', pos.clone(), R * (st === 'C' ? .55 : .75), st === 'B' ? pl.hot : pl.main, (st === 'C' ? .35 : .55) * sm(.25, .6, age) * (.75 + .25 * Math.sin(age * 3 + seed)), 1, seed * 1.7);
  burst(t, t0 + .3, { n: Math.round(6 * pn), seed: seed + 57, pos: pos.clone().setY(.2), dir: V(0, 1, 0), spread: .7, speed: 1.1, grav: 1.4, drag: .6, life: 2.2, s0: .16, s1: .05, col: st === 'C' ? pl.core : pl.hot, col2: pl.main, kind: st === 'C' ? 'rune' : 'ember', a: 1.1, delay: .9 });
  burst(t, t0 + .35, { n: Math.round(4 * pn), seed: seed + 59, pos: pos.clone().setY(.2), dir: V(0, 1, 0), spread: .4, speed: .7, grav: .9, drag: .4, life: 2.4, s0: 1, s1: 2.6, col: pl.smoke, kind: 'smoke', frames: 1, a: .45, fadeIn: 1, fadeAt: .3 });
  // dust/smoke flipbook
  burst(t, t0, { n: Math.round(8 * pn), seed: seed + 7, pos: pos.clone().setY(.4), speed: 3.5 * pw, spread: .9, hemi: true, drag: 3, grav: .8, life: 1.3, s0: 1.4 * pw, s1: 3.2 * pw, col: pl.smoke, kind: 'smoke', frames: 1, a: .75, fadeAt: .3 });
  if (st === 'A') {
    decal('crack', pos.clone(), R * .85, pl.main, 1.6 * (1 - sm(.9, 2.2, age)), clamp(age / .18) * 1.05, seed);
    burst(t, t0, { n: Math.round(18 * pn), seed: seed + 11, pos: pos.clone().setY(.5), speed: 9 * pw, spread: .7, hemi: true, grav: -14, life: .9, s0: .35, s1: .1, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.4, stretch: 2.5 });
    rockBurst(t, t0, { n: Math.round(9 * pn), seed: seed + 13, pos, speed: 3.5 * pw, up: 9 * pw, size: .32 * pw + .1, life: 1.6, glow: pl.main });
    post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .2 * fl); post.con = 1 + .15 * fl;
    burst(t, t0 + .15, { n: Math.round(8 * pn), seed: seed + 31, pos: pos.clone().setY(.3), dir: V(0, 1, 0), spread: .5, speed: 1.6, grav: 1.2, drag: .5, life: 1.6, s0: .9, s1: 2.2, col: C('#2a0e08'), kind: 'smoke', frames: 1, a: .6, fadeIn: 1, fadeAt: .4 });
    burst(t, t0 + .1, { n: Math.round(6 * pn), seed: seed + 33, pos: pos.clone().setY(.2), speed: 2.5, spread: .8, hemi: true, grav: 2.5, drag: 1, life: 1.8, s0: .22, s1: .08, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.3, delay: .6 });
  } else if (st === 'B') {
    const k = clamp(age / .5); if (k < 1) sphere(pos.clone().setY(.2), lerp(.4, R * .7, eo(k)), pl.main, (1 - k) * 1.2, .55 * (1 - k), 0, t, .6);
    const kc = clamp(age / .25); if (kc < 1) sphere(pos.clone().setY(1), lerp(.8, .1, kc) * pw, pl.dark, 1, 1, 0, t);
    burst(t, t0, { n: Math.round(16 * pn), seed: seed + 11, pos: pos.clone().setY(.6), speed: 7 * pw, spread: 1, hemi: true, drag: 2.5, life: .9, s0: 1.2, s1: .4, col: pl.hot, col2: pl.main, kind: 'wisp', frames: 1, a: 1, spin: 4 });
    rockBurst(t, t0, { n: Math.round(10 * pn), seed: seed + 13, pos, speed: 4 * pw, up: 6 * pw, size: .3 * pw + .1, life: 2, float: 1.1, glow: pl.main });
    if (age < .7) { const r2 = rng(seed + 41); for (let i = 0; i < 4; i++) { const an = r2() * TAU, d = R * (.4 + .5 * r2()); beam(pos.clone().setY(1), pos.clone().add(V(Math.cos(an) * d, .4 + r2() * 1.5, Math.sin(an) * d)), .45, pl.hot, (1 - age / .7) * (Math.sin(age * 60 + i * 2) > -.3 ? 1 : .2), t + i, 1) } }
    const ik = clamp((age - .25) / .6); if (ik > 0 && ik < 1) ring(pos.clone().setY(.1), lerp(R * 1.3, .3, eo(ik)), pl.hot, .9 * (1 - ik) * Math.min(1, ik * 3), .1);
    post.sat = Math.min(post.sat, .45 + .55 * (1 - fl)); post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .3 * fl); post.blur = Math.max(post.blur, .05 * fl); post.ctr.copy(screenOf(pos));
  } else {
    const ks = clamp(age / .2); decal('runecircle', pos.clone(), R * lerp(1.35, .8, eo(ks)), pl.main, (.7 + .8 * (1 - ks)) * (1 - sm(1, 2.2, age)), 1, age * .6 + seed);
    const kp = clamp((age - .05) / .9); if (kp > 0 && kp < 1) { pillar(pos.clone(), .9 * pw, 9 * pw * eo(clamp(kp * 3)), pl.main, (1 - kp) * .65); pillar(pos.clone(), .3 * pw, 12 * pw * eo(clamp(kp * 3)), pl.core, (1 - kp) * .45) }
    burst(t, t0 + .05, { n: Math.round(12 * pn), seed: seed + 11, pos: pos.clone().setY(.4), dir: V(0, 1, 0), spread: .35, speed: 5 * pw, drag: 1.2, life: 1.3, s0: .7, s1: .4, col: pl.core, col2: pl.main, kind: 'rune', a: 1.2, fadeIn: 1 });
    rockBurst(t, t0, { n: Math.round(6 * pn), seed: seed + 13, pos, speed: 3 * pw, up: 7 * pw, size: .25 * pw + .1, life: 1.4 });
    decal('runecircle', pos.clone().setY(.05), R * .5, pl.acc, (.8 + (1 - ks)) * (1 - sm(.8, 1.8, age)), 1, -age * 1.6 - seed);
    if (age < 1.6) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU + age * 2.2; const rr = R * .75; P.rune.add(pos.clone().add(V(Math.cos(an) * rr, .5 + age * 1.6, Math.sin(an) * rr)), .7, i % 2 ? pl.core : pl.main, (1 - age / 1.6) * sm(0, .1, age), i * 2, 0); E.addParts(1) }
    const xk = clamp(age / .3); if (xk < 1) { beam(pos.clone().add(V(-2.5, 3.5, 0)), pos.clone().add(V(2.5, .3, 0)), 1.1, pl.acc, 1.0 * (1 - xk), t); beam(pos.clone().add(V(-2.5, .3, 0)), pos.clone().add(V(2.5, 3.5, 0)), 1.1, pl.main, 1.2 * (1 - xk), t) }
    post.con = Math.max(post.con, 1 + .25 * fl); post.bri = Math.max(post.bri, .05 * fl); post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .2 * fl);
  }
}
// small hit (combo hits, blocks): flash + sparks + ring, no decal
function smallHit(t, t0, pos, st, seed, normal) {
  const pl = PAL[st], age = t - t0; if (age < 0) return; const fl = Math.exp(-age * 12);
  burst(t, t0, { n: 1, seed, pos, speed: 0, life: .2, s0: 1.2, s1: 2.4, col: st === 'B' ? pl.hot : pl.core, kind: 'flash', frames: 1, a: .8 });
  burst(t, t0, { n: 12, seed: seed + 1, pos, dir: normal || V(0, 1, 0), spread: .9, speed: 8, grav: -10, drag: 1.5, life: .45, s0: .25, s1: .08, col: st === 'C' ? pl.core : pl.hot, col2: pl.main, kind: st === 'C' ? 'rune' : 'ember', a: 1.3, stretch: st === 'C' ? 1 : 2.5 });
  const k = clamp(age / .3); if (k < 1) ring(pos, lerp(.2, 1.6, eo(k)), st === 'C' ? pl.core : pl.main, 1.4 * (1 - k), .14, normal || cam.position.clone().sub(pos));
  const k2 = clamp((age - .03) / .4); if (k2 > 0 && k2 < 1) ring(pos, lerp(.3, 2.4, eo(k2)), pl.main, .9 * (1 - k2), .25, normal || cam.position.clone().sub(pos));
  if (age < .18) { const nn = (normal || V(1, 0, 0)).clone().normalize(); const side = V(0, 1, 0).cross(nn).normalize(); beam(pos.clone().addScaledVector(side, -1.8 * (age / .18 + .3)), pos.clone().addScaledVector(side, 1.8 * (age / .18 + .3)), .6, st === 'B' ? pl.hot : pl.core, 1.2 * (1 - age / .18), t) }
  darkCore(t, t0, pos, st, 1.1, .32); burst(t, t0, { n: 5, seed: seed + 63, pos, dir: normal || V(0, 1, 0), spread: .9, speed: 7, drag: 6, life: .4, s0: .5, s1: 1.3, col: C('#030104'), kind: 'smoke', frames: 1, a: 1, fadeAt: .4 });
  burst(t, t0, { n: 6, seed: seed + 9, pos, dir: normal || V(0, 1, 0), spread: 1, speed: 20, drag: 7, life: .12, s0: .12, s1: .03, col: C('#ffffff'), kind: 'ember', a: 2, stretch: 6 });
  rockBurst(t, t0, { n: 4, seed: seed + 11, pos: pos.clone().setY(Math.max(0, pos.y - .4)), speed: 5, up: 4, size: .1, life: .9 });
  if (age < .04) post.con = Math.max(post.con, 1 + .25 * (1 - age / .04));
  burst(t, t0, { n: 3, seed: seed + 5, pos, speed: 1.5, drag: 2, life: .7, s0: .8, s1: 1.8, col: pl.smoke, kind: 'smoke', frames: 1, a: .5 });
  post.ca = Math.max(post.ca, .25 * fl); post.wob = Math.max(post.wob, .3 * fl); post.ctr.copy(screenOf(pos));
  post.light = Math.max(post.light, 12 * fl); post.lightCol.copy(pl.hot); post.lightPos.copy(pos); post.shake = Math.max(post.shake, .12 * fl); post.bloom = Math.max(post.bloom, .9 + .3 * fl);
}
function rodTrails(t, len, st, which, poseAt, a = 1) { const pl = PAL[st]; for (const i of which) { trail(t, len, tt => { poseAt(tt); return { a: ballPos(i), b: tipPos(i) } }, st === 'C' ? pl.core : pl.hot, pl.main, a); trail(t, len * 1.6, tt => { poseAt(tt); const b = ballPos(i), p = pommelPos(i); return { a: p.lerp(b, .45), b: tipPos(i).addScaledVector(tipPos(i).sub(b), .6) } }, pl.main, st === 'B' ? pl.dark : pl.acc, a * .55) } poseAt(t) }
function markAbove(t, p, st, a, seed) { // "exposed" mark
  const pl = PAL[st]; if (a <= 0) return;
  if (st === 'A') { P.flash.add(p, 1.3, pl.main, a * .7, 4); P.ember.add(p, .9, pl.hot, a); E.addParts(2) }
  else if (st === 'B') { for (let i = 0; i < 2; i++) ring(p.clone().add(V(0, -.6 + i * .5, 0)), 1.1 + .1 * Math.sin(t * 6 + i), pl.hot, a * .9, .14); }
  else { P.rune.add(p, 1.1, pl.core, a, (seed * 5) % 16, Math.sin(t * 3) * .3); P.glow.add(p, 1.8, pl.main, a * .5); E.addParts(2) }
}

let rodAura = () => {};
function build() {
const TK = V(-3.2, 0, 0), EN = V(2.6, 0, 0);
const face = Math.PI / 2; // tank faces +X
const R0 = [.15, .18, .3, .12], L0 = [.15, .18, .3, .12];
function arms(t, KR, KL) { const ev = K => K.map(k => k.length ? kf(t, k) : 0); return { R: ev(KR), L: ev(KL) } }
// contact frames: [time, big]. Drive hit-stop, punch zoom, camera kick and wind-up.
const HITS = { TN1: [[.27, 0], [.64, 0], [1.27, 1]], TN2: [[.69, 0], [1.69, 0]], TN3: [[.53, 1]], TN4: [[1.42, 1]], TN5: [[.55, 0], [2.76, 1]], TN6: [[.42, 1]], TN7: [[.27, 1], [1.55, 0], [2.25, 0]], TN8: [[1.38, 1]] };
const MOVES = {
  TN1: { L: 2.7, cam: [V(-1, 4.6, 13.5), V(.2, 2.2, 0)], pose(t) {
    const K = { // right hook .25, left hook .62, overhead double slam 1.25
      R: [[[0, .2], [.13, 1.7], [.27, 1.35, eo], [.45, .5], [.6, .4], [.85, .4], [1.12, 2.9], [1.26, 1.3, eo], [1.95, 1.3], [2.35, .2]], [[0, .2], [.13, .9], [.27, .1, eo], [.5, .2], [1.12, .15], [1.26, .1], [2.35, .2]], [[0, .4], [.13, 2.4], [.27, 1.5, eo], [.5, .5], [1.12, 3.0], [1.26, 1.2, eo], [1.95, 1.2], [2.35, .4]], [[0, .1], [.27, .1]], [], [[0, 0], [.13, .5], [.27, -.4, eo], [.5, 0]]],
      L: [[[0, .2], [.4, .4], [.52, 1.7], [.64, 1.35, eo], [.8, .5], [1.12, 2.9], [1.26, 1.3, eo], [1.95, 1.3], [2.35, .2]], [[0, .2], [.52, .9], [.64, .1, eo], [.9, .2], [1.26, .1], [2.35, .2]], [[0, .4], [.4, .5], [.52, 2.4], [.64, 1.5, eo], [.9, .5], [1.12, 3.0], [1.26, 1.2, eo], [1.95, 1.2], [2.35, .4]], [[0, .1]], [], [[0, 0], [.52, .5], [.64, -.4, eo], [.9, 0]]]
    };
    const a = arms(t, K.R, K.L);
    return { pos: TK.clone().add(V(kf(t, [[0, 0], [.27, .5], [.64, .9], [1.26, 1.5], [2.35, 1.5], [2.6, 0]]), 0, 0)), yaw: face, twist: kf(t, [[0, 0], [.13, .35], [.27, -.3, eo], [.45, 0], [.52, -.35], [.64, .3, eo], [.85, 0]]), crouch: kf(t, [[0, .1], [1.12, 0], [1.26, .85, eo], [1.95, .85], [2.35, .1]]), lean: kf(t, [[0, .05], [1.12, -.25], [1.26, .45, eo], [1.95, .4], [2.35, .05]]), ...a, rodR: kf(t, [[0, .6], [1.12, 1.2], [1.26, .3], [2.35, .6]]), rodL: kf(t, [[0, .6], [1.12, 1.2], [1.26, .3], [2.35, .6]]) }
  }, fx(t, st, pose) {
    const pl = PAL[st]; const ep = EN.clone().add(V(kf(t, [[0, 0], [.25, .3], [.62, .6], [1.25, 1.4, eo], [2.4, 1.4], [2.6, 0]]), 0, 0));
    const fall = kf(t, [[1.25, 0], [1.6, 1.45, eo], [2.3, 1.45], [2.6, 0]]);
    enemy(0, ep, -Math.PI / 2, 0, kf(t, [[0, 0], [.25, -.2, eo], [.45, 0], [.62, .2, eo], [.8, 0]]), 1); enemies[0].rotation.z = 0; enemies[0].rotateX(0); enemies[0].rotation.x = -fall; enemies[0].position.y = fall > 1 ? 0 : 0;
    heatRods(st, .3 + .7 * kf(t, [[1, 0], [1.26, 1], [2.2, 0]]));
    const P_ = tt => E.poseHero(this.pose(tt));
    if (win(t, .05, .45)) rodTrails(t, .16, st, [0], P_, sm(.05, .15, t) * (1 - sm(.32, .45, t)));
    if (win(t, .42, .85)) rodTrails(t, .16, st, [1], P_, sm(.42, .52, t) * (1 - sm(.7, .85, t)));
    if (win(t, 1.0, 1.6)) rodTrails(t, .2, st, [0, 1], P_, sm(1, 1.12, t) * (1 - sm(1.35, 1.6, t)));
    const hitP = ep.clone().add(V(-.6, 3, 0));
    smallHit(t, .27, hitP.clone().add(V(0, 0, .3)), st, 21, V(-1, .2, 0)); smallHit(t, .64, hitP.clone().add(V(0, 0, -.3)), st, 31, V(-1, .2, 0));
    impact(t, 1.27, ep.clone().add(V(-1.2, 0, 0)), st, 1, 41, { radius: 4.5 });
  }, budget: 'שיא ~38 חלקיקים במכה, 3 טבעות, decal אחד, אור אחד' },
  TN2: { L: 2.8, cam: [V(2, 4.2, 12.5), V(-.4, 2.6, 0)], pose(t) {
    const g = kf(t, [[0, 0], [.18, 1, eo]]); const hit = t2 => Math.exp(-Math.max(0, t - t2) * 10) * (t > t2 ? 1 : 0);
    const push = hit(.69) + hit(1.69);
    return { pos: TK.clone().add(V(-push * .25, 0, 0)), yaw: face, crouch: .35 * g + push * .15, lean: .15 * g - push * .1, R: [lerp(.2, 1.35, g), lerp(.15, -.35, g), lerp(.3, 1.9, g), lerp(.1, -.75, g)], L: [lerp(.2, 1.35, g), lerp(.15, -.35, g), lerp(.3, 1.9, g), lerp(.1, -.75, g)], rodR: lerp(.6, 1.2, g), rodL: lerp(.6, 1.2, g), rodDirR: [.6, 1, .25, g], rodDirL: [-.6, 1, .25, g] }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, .5 + .5 * Math.sin(t * 6) * .2 + (st === 'A' ? .3 : 0));
    const lunge = t2 => kf(t, [[t2 - .45, 0], [t2 - .05, 1, ei], [t2, 1.05], [t2 + .35, 0]]);
    const ep = EN.clone().add(V(.6 - (lunge(.69) + lunge(1.69)) * 1.4, 0, 0)); enemy(0, ep, -Math.PI / 2, (lunge(.69) + lunge(1.69)) * .35);
    const X = TK.clone().add(V(1.7, 3.3, 0)); const g = sm(.05, .2, t);
     chain(pommelPos(0), pommelPos(1), .15, t);
    // guard sigil facing the enemy
    if (st === 'A') { beam(ballPos(0), pommelPos(0), .5, pl.main, .9 * g, t); beam(ballPos(1), pommelPos(1), .5, pl.main, .9 * g, t); burst(t, 0, { n: 14, seed: 5, pos: X, speed: .8, dir: V(0, -1, 0), spread: .5, grav: -6, life: .9, s0: .15, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: g, delay: 2.4, stretch: 2 }) }
    else if (st === 'B') { decal('runecircle', X.clone().add(V(.6, 0, 0)), 0.01, pl.main, 0); sphere(X.clone().add(V(.5, 0, 0)), 2.4, pl.main, .55 * g, .15, 0, t, 1); burst(t, 0, { n: 16, seed: 8, pos: X.clone().add(V(.5, 0, 0)), inward: 3, speed: 0, life: .7, s0: .9, s1: .2, col: pl.hot, kind: 'wisp', frames: 1, a: .8 * g, delay: 2.4 }) }
    else { decal('runecircle', X.clone().add(V(.7, 0, 0)), 2.2, pl.main, 1.6 * g, 1, t * .8, V(1, 0, .9)); decal('runecircle', X.clone().add(V(.72, 0, 0)), 1.3, pl.core, .9 * g, 1, -t * 1.4, V(1, 0, .9)) }
    for (const [h, s] of [[.69, 51], [1.69, 61]]) { smallHit(t, h, X.clone().add(V(.8, 0, 0)), st, s, V(1, .1, 0)); const a = t - h; if (a > 0 && a < .3) { if (st === 'B') { ring(X.clone().add(V(.55, 0, 0)), lerp(.3, 2.4, a / .3), pl.hot, 1.2 * (1 - a / .3), .12, V(1, 0, 0)); post.blur = Math.max(post.blur, .06 * (1 - a / .3)); post.ctr.copy(screenOf(X)) } if (st === 'C') post.bri = Math.max(post.bri, .15 * (1 - a / .3)); if (st === 'A') post.tintAmt = Math.max(post.tintAmt, .3 * (1 - a / .3)), post.tint.copy(pl.tint) } }
  }, budget: 'שיא ~26 חלקיקים, מגן אחד (mesh/decal), 2 beams' },
  TN3: { L: 2.9, cam: [V(1.2, 4.4, 13), V(.3, 2.4, 0)], pose(t) {
    const g = kf(t, [[0, 0], [.18, 1, eo], [.45, 1], [.53, 0, eo], [1.4, 0], [1.9, 1], [2.6, 0]]); const whip = kf(t, [[.45, 0], [.53, 1, eo], [.9, 1], [1.4, 0]]);
    return { pos: TK.clone(), yaw: face, crouch: .35 * g + .25 * whip, lean: .15 * g + .3 * whip, twist: -.4 * whip, R: [lerp(1.35, 1.6, whip) * Math.max(g, whip) + .2 * (1 - Math.max(g, whip)), lerp(-.35, .5, whip), lerp(1.9, 1.6, whip), lerp(-.75, .3, whip)], L: [lerp(1.35, 1.6, whip) * Math.max(g, whip) + .2 * (1 - Math.max(g, whip)), lerp(-.35, .9, whip), lerp(1.9, 1.5, whip), lerp(-.75, .9, whip)], rodR: 1.2, rodL: 1.2, rodDirR: [.6, 1, .25, g * (1 - whip)], rodDirL: [-.6, 1, .25, g * (1 - whip)] }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, kf(t, [[.4, .2], [.53, 1], [1.4, .2]]));
    const kb = kf(t, [[.53, 0], [.8, 1, eo], [2.5, 1], [2.8, 0]]); const ep = EN.clone().add(V(-1.2 + kb * 5, 0, 0)); const lunge = kf(t, [[.1, 0], [.5, 1, ei], [.53, 1], [.8, 0]]);
    enemy(0, ep.clone().add(V(-lunge * 1.2, 0, 0)), -Math.PI / 2 + Math.sin(t * 9) * .15 * kb * (t < 1.9 ? 1 : 0), -kb * .4 * Math.exp(-(t - .8) * 3) + lunge * .3);
    const hand = pommelPos(0).add(pommelPos(1)).multiplyScalar(.5);
    const ext = kf(t, [[.45, 0], [.53, 1, eo], [.75, 1], [.95, 0]]); const tip = hand.clone().lerp(ep.clone().add(V(0, 2.8, 0)), ext);
    if (ext > .01) { chain(hand, tip, .1, t); beam(hand, tip, .9, st === 'C' ? pl.core : pl.main, 1.2 * ext, t, st === 'B' ? 1 : .3) } else chain(pommelPos(0), pommelPos(1), .15, t);
    const at = t - .53; if (at >= 0) { const fl = Math.exp(-at * 7);
      post.con = Math.max(post.con, 1 + .5 * fl); post.sat = st === 'B' ? .3 + .7 * (1 - fl) : 1 + .3 * fl; post.tint.copy(st === 'B' ? pl.tint : C('#ff1a2e')); post.tintAmt = .45 * fl; post.bri = .05 * fl; post.blur = .05 * fl; post.ctr.copy(screenOf(ep.clone().add(V(0, 2.8, 0))));
      smallHit(t, .53, ep.clone().add(V(-.4, 2.8, 0)), st, 71, V(-1, 0, 0));
      if (st === 'A') { burst(t, .53, { n: 28, seed: 73, pos: ep.clone().add(V(0, 2.6, 0)), speed: 11, grav: -12, life: .8, s0: .3, s1: .1, col: pl.core, col2: pl.main, kind: 'ember', a: 1.5, stretch: 3 }); ring(ep.clone().add(V(-.3, 2.6, 0)), lerp(.5, 4, eo(clamp(at / .4))), pl.main, 1.3 * (1 - clamp(at / .4)), .12, V(1, 0, 0)) }
      else if (st === 'B') { const k = clamp(at / .55); sphere(hand.clone().add(V(2.2, 0, 0)), lerp(.5, 3.4, eo(k)), pl.main, (1 - k), .1 * (1 - k), 0, t, .9); burst(t, .53, { n: 18, seed: 75, pos: hand, dir: V(1, 0, 0), spread: .6, speed: 10, drag: 2, life: .7, s0: 1.4, s1: .5, col: pl.hot, kind: 'wisp', frames: 1, a: 1 }) }
      else { const k = clamp(at / .25); decal('runecircle', hand.clone().add(V(1.2, 0, 0)), lerp(4, 2.6, eo(k)), pl.main, (1.6 - k * .6) * (1 - sm(.6, 1.2, at)), 1, at, V(1, 0, .9)); decal('runecircle', ep.clone().add(V(-.5, 2.8, 0)), 1.6, pl.core, 1.2 * (1 - sm(.3, .9, at)), 1, -at * 2, V(1, 0, .9)); burst(t, .53, { n: 16, seed: 77, pos: hand.clone().add(V(1, 0, 0)), dir: V(1, 0, 0), spread: .5, speed: 9, drag: 2, life: .8, s0: .6, s1: .3, col: pl.core, col2: pl.main, kind: 'rune', a: 1.3 }) }
      post.light = Math.max(post.light, 35 * fl); post.lightCol.copy(st === 'B' ? pl.hot : C('#ff3040')); post.lightPos.copy(ep).setY(3);
    }
    // stun on the attacker
    if (t > .85 && t < 2.5) { const a = sm(.85, 1, t) * (1 - sm(2.2, 2.5, t)); for (let i = 0; i < 3; i++) { const an = t * 5 + i * TAU / 3; const p = ep.clone().add(V(Math.cos(an) * .8, 4.4, Math.sin(an) * .8)); if (st === 'C') P.rune.add(p, .45, pl.core, a, i * 3), E.addParts(1); else P.ember.add(p, .5, st === 'B' ? pl.hot : pl.hot, a), P.glow.add(p, 1, pl.main, a * .5), E.addParts(2) } }
  }, budget: 'שיא ~34 חלקיקים, ColorCorrection של 0.1 שנ\' למגן בלבד, אור אחד' },
  TN4: { L: 3.6, cam: [V(-.5, 6.2, 18.5), V(-.6, 3.0, 0)], pose(t) {
    const up = kf(t, [[0, 0], [.25, 1, eo], [1.3, 1], [1.42, 0, ei], [2.6, 0], [3.2, .0]]); const sl = kf(t, [[1.3, 0], [1.42, 1, ei], [2.4, 1], [3.0, 0]]); const sh = Math.sin(t * 40) * .02 * sm(.3, 1.3, t) * (t < 1.42 ? 1 : 0);
    return { pos: TK.clone().add(V(sh, 0, 0)), yaw: face, crouch: .55 * up + .95 * sl, lean: -.3 * up + .6 * sl, R: [lerp(.2, 2.9, up) + 1.3 * sl, .15, lerp(.3, 3.05, up) + 1.1 * sl, .05], L: [lerp(.2, 2.9, up) + 1.3 * sl, .15, lerp(.3, 3.05, up) + 1.1 * sl, .05], rodR: lerp(.6, .1, up) + .2 * sl, rodL: lerp(.6, .1, up) + .2 * sl }
  }, fx(t, st, pose) {
    const pl = PAL[st]; const ch = sm(.15, 1.3, t) * (t < 1.42 ? 1 : 0); heatRods(st, Math.max(ch, kf(t, [[1.42, 1], [2.6, 0]])));
    const ep = EN.clone().add(V(1.2, 0, 0)); const kb = kf(t, [[1.42, 0], [1.8, 1, eo], [3.1, 1], [3.5, 0]]); enemy(0, ep.clone().add(V(kb * 2.5, 0, 0)), -Math.PI / 2, -kb * 1.4); enemy(1, ep.clone().add(V(-1.5 + kb * 2.5, 0, 4)), -Math.PI / 2, -kb * 1.4);
    const balls = ballPos(0).add(ballPos(1)).multiplyScalar(.5); const feet = TK.clone();
    // charge layers
    if (ch > 0) {
      P.glow.add(balls, 1.5 + 2.5 * ch, pl.main, .8 * ch); E.addParts(1);
      post.shake = Math.max(post.shake, .04 * ch); post.bloom = .9 + .5 * ch;
      if (st === 'A') { decal('crack', feet.clone(), 1.5 + 2.5 * ch, pl.main, 1.2 * ch, ch, 3); burst(t, .2, { n: 26, seed: 81, pos: feet.clone().setY(.2), speed: 1.4, dir: V(0, 1, 0), spread: .9, grav: 2, life: 1.0, s0: .2, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: ch * 1.3, delay: 1.1 }) }
      else if (st === 'B') { burst(t, .15, { n: 24, seed: 83, pos: balls, inward: 4.5, speed: 0, life: .55, s0: 1.2, s1: .2, col: pl.hot, kind: 'wisp', frames: 1, a: ch, delay: 1.0 }); sphere(balls, .2 + .5 * ch, pl.dark, 1, 1, 0, t); for (let i = 0; i < 6; i++) { const an = i / 6 * TAU + t * .8; rock(feet.clone().add(V(Math.cos(an) * 3, .3 + ch * 1.4 + Math.sin(t * 3 + i) * .15, Math.sin(an) * 3)), .25, t + i, i, t * 2) } post.sat = 1 - .35 * ch }
      else { const n = Math.floor(ch * 8); decal('runecircle', feet.clone(), 4.2, pl.main, 1.4 * ch, ch * 1.02, t * .2); for (let i = 0; i < n; i++) { const an = i / 8 * TAU; P.rune.add(feet.clone().add(V(Math.cos(an) * 3.6, .4 + .2 * Math.sin(t * 4 + i), Math.sin(an) * 3.6)), .7, pl.core, .9, i * 2); E.addParts(1) } }
    }
    const hitP = TK.clone().add(V(2.2, 0, 0));
    if (t > 1.0 && t < 1.7) rodTrails(t, .14, st, [0, 1], tt => E.poseHero(this.pose(tt)), sm(1.28, 1.34, t) * (1 - sm(1.5, 1.7, t)));
    impact(t, 1.42, hitP, st, 1.6, 91, { radius: 5.2 });
    if (st === 'C') { const a = t - 1.47; if (a > 0 && a < 1.2) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU; pillar(hitP.clone().add(V(Math.cos(an) * 5, 0, Math.sin(an) * 5)), .45, 7 * eo(clamp(a * 4)), pl.main, (1 - a / 1.2) * 1.2) } }
    if (st === 'A') { const a = t - 1.42; if (a > 0 && a < 2) for (let i = 0; i < 4; i++) { const an = i / 4 * TAU + .4; decal('crack', hitP.clone().add(V(Math.cos(an) * 4.2, 0, Math.sin(an) * 4.2)), 2.6, pl.main, 1.3 * (1 - sm(1, 2, a)), clamp((a - .08) / .2), i) } }
  }, budget: 'טעינה ~26 חלקיקים, נחיתה ~40 (גבול), 2 טבעות, 1-5 decals, אור אחד' },
  TN5: { L: 4.2, cam: [V(1.5, 7.5, 22), V(1.6, 3.6, 0)], pose(t) {
    const thr = kf(t, [[0, 0], [.2, -1], [.33, 1, eo], [.6, .6], [.7, 0]]); const pull = kf(t, [[.6, 0], [.75, 1, ei], [1.25, .4], [1.35, 0]]); const lift = kf(t, [[1.3, 0], [1.75, 1, eo], [2.05, 1.1], [2.2, .2, ei], [2.6, 0]]);
    return { pos: TK.clone().add(V(-pull * .6, 0, 0)), yaw: face, crouch: .2 + .3 * pull + .2 * lift, lean: thr * .25 - pull * .35 - lift * .25 + kf(t, [[2.1, 0], [2.2, .5], [2.6, 0]]), twist: -.5 * Math.max(0, -thr) + .4 * Math.max(0, thr),
      R: [.2 + Math.max(0, thr) * 1.4 + Math.max(0, -thr) * .8 + pull * 1.2 + lift * 2.7, .25, .3 + Math.max(0, thr) * 1.5 + pull * .7 + lift * 2.6, .1], L: [.2 + pull * 1.0 + lift * 2.7, .25, .3 + pull * .9 + lift * 2.6, .1], rodR: .8, rodL: .8 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, .4 + .4 * sm(.3, .6, t));
    // enemy path: at 9, hooked at .55, pulled to 1.3 m in front, lifted over the head, thrown at 2.15, lands at 2.75 on enemy 2
    const far = EN.clone().add(V(5.5, 0, 0)); const near = TK.clone().add(V(2.2, 0, 0)); const over = TK.clone().add(V(2.0, 5.6, 0)); const land = EN.clone().add(V(2.6, 0, 2.2));
    let ep, tilt = 0; const pk = kf(t, [[.68, 0], [1.3, 1, eio]]);
    if (t < 1.3) ep = far.clone().lerp(near, pk).add(V(0, Math.sin(pk * Math.PI) * 1.2, 0)), tilt = pk * .6;
    else if (t < 2.15) { const k = sm(1.3, 1.75, t); ep = near.clone().lerp(over, k); tilt = .6 + k * (Math.PI / 2 - .6) }
    else { const k = clamp((t - 2.15) / .6); ep = over.clone().lerp(land, k); ep.y = lerp(over.y, 0, k) + Math.sin(k * Math.PI) * 4; tilt = 1.8 + k * 3; if (t > 2.75) { ep = land.clone(); tilt = Math.PI / 2 * 1.0 } }
    if (t > 3.9) ep = far.clone(), tilt = 0;
    enemy(0, ep, -Math.PI / 2, 0, tilt > 3.2 ? 0 : tilt); if (t > 2.75 && t < 3.9) { enemies[0].rotation.set(-Math.PI / 2, -Math.PI / 2, 0, 'YXZ') }
    const e2k = kf(t, [[2.75, 0], [3.0, 1, eo], [3.8, 1], [4.1, 0]]); enemy(1, land.clone().add(V(1.6 + e2k, 0, 1)), -Math.PI / 2 - .5, -e2k * 1.3);
    const hand = pommelPos(0); const hookTo = ep.clone().add(V(0, 2.6, 0));
    const out = kf(t, [[.33, 0], [.55, 1, eo]]); const attached = t >= .55 && t < 2.15; const back = kf(t, [[2.15, 1], [2.4, 0]]);
    let tip = null; if (t >= .33 && t < .55) tip = hand.clone().lerp(far.clone().add(V(0, 2.6, 0)), out); else if (attached) tip = hookTo; else if (t >= 2.15 && back > 0) tip = hand.clone().lerp(hookTo, back * .3);
    if (tip) { chain(hand, tip, attached ? .05 : .2, t); const g = attached ? 1 : .7; beam(hand, tip, st === 'B' ? 1.2 : .7, st === 'C' ? pl.core : pl.main, g, t, st === 'B' ? .8 : .2); if (st === 'A' && attached) burst(t, .55, { n: 22, seed: 101, pos: hand.clone().lerp(tip, .5), speed: .6, grav: -8, life: .6, s0: .18, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: 1, delay: 1.55 }); if (st === 'C') for (let i = 0; i < 4; i++) { const k = ((t * 1.6 + i / 4) % 1); P.rune.add(hand.clone().lerp(tip, k), .5, pl.core, .9 * g, i * 4, 0); E.addParts(1) } if (st === 'B') burst(t, .4, { n: 14, seed: 103, pos: tip, speed: .2, life: .5, s0: 1.1, s1: .3, col: pl.hot, kind: 'wisp', frames: 1, a: .8 * g, delay: 1.7 }) }
    else chain(pommelPos(0), pommelPos(1), .15, t);
    smallHit(t, .55, far.clone().add(V(-.4, 2.6, 0)), st, 105, V(-1, 0, 0));
    if (st === 'C' && t > .55 && t < 2.15) decal('runecircle', hookTo.clone().add(V(-.6, 0, 0)), 1.3, pl.main, 1.2 * (1 - sm(1.8, 2.15, t)), 1, t * 2, cam.position.clone().sub(hookTo));
    if (st === 'B' && t > 1.3 && t < 2.15) sphere(ep.clone().add(V(0, 2.3, 0)), 2.4, pl.main, .7, .1, 0, t, 1.1);
    if (st === 'A' && t > 1.3 && t < 2.75) burst(t, 1.3, { n: 16, seed: 107, pos: ep.clone().add(V(0, 2.2, 0)), speed: 1.5, dir: V(0, 1, 0), spread: .6, grav: 3, life: .7, s0: .6, s1: .2, col: pl.hot, col2: pl.main, kind: 'flash', frames: 1, a: .7, delay: 1.4 });
    if (t > 2.15 && t < 2.78) trail(t, .25, tt => { const k = clamp((tt - 2.15) / .6); const p = over.clone().lerp(land, k); p.y = lerp(over.y, 0, k) + Math.sin(k * Math.PI) * 4 + 2.2; return { a: p.clone().add(V(0, .9, 0)), b: p.clone().add(V(0, -.9, 0)) } }, st === 'C' ? pl.core : pl.hot, pl.main, .9);
    impact(t, 2.76, land.clone(), st, 1.1, 109, { radius: 4 });
  }, budget: 'שיא ~40 חלקיקים בנחיתה, שרשרת = Beam + חוליות mesh, אור אחד' },
  TN6: { L: 2.6, cam: [V(-2, 8.5, 15), V(-.6, 1, 0)], pose(t) {
    const lift = kf(t, [[0, 0], [.32, 1, eo], [.42, 0, ei], [2.6, 0]]); const sl = kf(t, [[.38, 0], [.45, 1, ei], [1.4, 1], [2.0, 0]]);
    return { pos: TK.clone().add(V(.6, 0, 0)), yaw: face, crouch: .1 + .5 * sl, lean: -.2 * lift + .25 * sl, liftR: lift * .9, R: [.3 + .8 * lift, .9, .6 + .4 * lift, .7], L: [.3 + .8 * lift, .9, .6 + .4 * lift, .7], rodR: .4, rodL: .4 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, kf(t, [[.3, 0], [.42, 1], [1.6, 0]]));
    const c = TK.clone().add(V(.6, 0, 0)); const es = [c.clone().add(V(5.4, 0, -2.6)), c.clone().add(V(4.4, 0, 3.4))];
    const kb = kf(t, [[.42, 0], [.6, 1, eo], [2.3, 1], [2.6, 0]]); es.forEach((p, i) => enemy(i, p.clone().add(V(kb * .3, Math.sin(clamp((t - .42) / .4) * Math.PI) * .6, 0)), -Math.PI / 2 - .3 + i * .5, -kb * .2));
    impact(t, .42, c, st, 1.25, 121, { radius: 6.5 });
    // the 18x18 square
    const a = t - .42; if (a > 0) { const k = eo(clamp(a / .25)), fade = 1 - sm(1.4, 2.1, a); const hs = 9 * k * .7;
      const cs = [V(-hs, 0, -hs), V(hs, 0, -hs), V(hs, 0, hs), V(-hs, 0, hs)].map(v => v.add(c).setY(.12));
      for (let i = 0; i < 4; i++) beam(cs[i], cs[(i + 1) % 4], .7, pl.main, (st === 'C' ? .8 : 1.1) * fade, t);
      if (st === 'A') for (let i = 0; i < 4; i++) decal('crack', cs[i].clone().lerp(c, .4), 2.5, pl.main, 1.2 * fade, clamp(a / .3), i * 2);
      if (st === 'B') { post.blur = Math.max(post.blur, .08 * Math.exp(-a * 5)); post.ctr.copy(screenOf(c)); const kd = clamp(a / .6); ring(c.clone().setY(.1), lerp(1, 9, kd), pl.hot, .8 * (1 - kd), .25) }
      if (st === 'C') for (const p of cs) pillar(p, .3, 3.5 * k, pl.main, .35 * fade);
      es.forEach((p, i) => markAbove(t, p.clone().add(V(kb * .3, 4.6, 0)), st, sm(.15, .35, a) * fade, i + 3));
    }
  }, budget: 'שיא ~40 חלקיקים, ריבוע = 4 Beams, סימן "חשוף" = 2 חלקיקים לאויב' },
  TN7: { L: 3.2, cam: [V(0, 6.5, 15), V(-1.6, 2, 0)], pose(t) {
    const r = kf(t, [[0, 0], [.25, 1, eo], [2.8, 1], [3.1, 0]]); const sl = kf(t, [[.15, 0], [.27, 1, ei], [.6, .4]]);
    return { pos: TK.clone(), yaw: face, crouch: .2 + .5 * sl, lean: .1 + .3 * sl, R: [lerp(.2, 1.0, r) + .6 * sl, .6, lerp(.3, .9, r) + .4 * sl, .3], L: [lerp(.2, 1.0, r) + .6 * sl, .6, lerp(.3, .9, r) + .4 * sl, .3], rodR: 1.3, rodL: 1.3 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, .4 + .4 * sm(.2, .4, t));
    const c = TK.clone(); const g = kf(t, [[.25, 0], [.6, 1, eo], [2.7, 1], [3.1, 0]]); const R = 3.1 + .3 * sm(.25, .6, t);
    const hits = [1.55, 2.25]; const lunge = h => kf(t, [[h - .4, 0], [h - .02, 1, ei], [h + .3, 0]]);
    enemy(0, c.clone().add(V(5.6 - lunge(1.55) * 1.9, 0, -1.2)), -Math.PI / 2 + .2, lunge(1.55) * .4 - kf(t, [[1.55, 0], [1.65, .3], [1.9, 0]]));
    enemy(1, c.clone().add(V(4.2 - lunge(2.25) * 1.2, 0, 3.4)), -Math.PI / 2 - .6, lunge(2.25) * .4 - kf(t, [[2.25, 0], [2.35, .3], [2.6, 0]]));
    impact(t, .27, c.clone().add(V(1.2, 0, 0)), st, .6, 131, { radius: 3 });
    if (st === 'A' || st === 'B') { const n = 10; for (let i = 0; i < n; i++) { const an = i / n * TAU + (st === 'B' ? t * .9 : 0); const h = (st === 'A' ? 2.6 : 1.1) * g * (.8 + .3 * Math.sin(i * 7.3)); const p = c.clone().add(V(Math.cos(an) * R, st === 'B' ? .5 + .6 * Math.sin(t * 2 + i) : 0, Math.sin(an) * R)); slab(p, h, st === 'A' ? .7 : .45, an + i, st === 'A' ? Math.sin(i * 3) * .12 : t + i); if (st === 'A' && g > .2) P.glow.add(p.clone().add(V(0, h * .5, 0)), 1.6, pl.main, .35 * g), E.addParts(1) } }
    if (st === 'A') decal('crack', c.clone(), R + 1, pl.main, .9 * g, g, 1);
    if (st === 'B') sphere(c.clone().add(V(0, .2, 0)), R + .4, pl.main, .8 * g, 0, .7, t, .85);
    if (st === 'C') { decal('runecircle', c.clone(), R + .6, pl.main, 1.3 * g, g, t * .3); for (let i = 0; i < 8; i++) { const an = i / 8 * TAU; pillar(c.clone().add(V(Math.cos(an) * R, 0, Math.sin(an) * R)), .25, 4.5 * g, i % 2 ? pl.acc : pl.main, .55 * g) } }
    for (const [i, h] of hits.entries()) { const ep = i ? c.clone().add(V(4.2 - 1.2, 0, 3.4)) : c.clone().add(V(5.6 - 1.9, 0, -1.2)); const dir = ep.clone().sub(c).setY(0).normalize(); const hp = c.clone().addScaledVector(dir, R).setY(2); smallHit(t, h, hp, st, 141 + i * 7, dir); const a = t - h;
      if (a > 0 && a < .6) { const len = 2.2 * eo(clamp(a / .08)) * (1 - sm(.35, .6, a)); if (st === 'A') thorn(hp.clone().setY(1.2), dir.clone().add(V(0, .3, 0)), len), thorn(hp.clone().setY(2.2), dir.clone().add(V(0, -.1, .3)), len * .8), THORNS.material.emissive.copy(pl.main); else if (st === 'B') ring(hp, lerp(.5, 2.8, a / .6), pl.hot, 1.2 * (1 - a / .6), .14, dir); else beam(hp, hp.clone().addScaledVector(dir, len * 1.3), .8, pl.core, 1.3 * (1 - a / .6), t) } }
  }, budget: 'שיא ~24 חלקיקים, 10 לוחות mesh או כיפה אחת, קוצים = 2 meshes למכה' },
  TN8: { L: 3.8, cam: [V(-1, 8.5, 25), V(1, 4.6, 0)], pose(t) {
    const j = clamp((t - .45) / .91); const air = t > .45 && t < 1.36; const start = TK.clone().add(V(-1, 0, 0)), end = EN.clone().add(V(1.5, 0, 0));
    const pos = air ? start.clone().lerp(end, eio(j)).add(V(0, Math.sin(j * Math.PI) * 5.5, 0)) : (t <= .45 ? start : end.clone());
    const spin = air ? eio(j) * TAU * 2 : 0;
    // alternating one-hand swings: R at .7, L at .87, R at 1.04, L at 1.21
    const sw = (c) => Math.exp(-Math.pow((t - c) / .07, 2));
    const sR = sw(.7) + sw(1.04), sL = sw(.87) + sw(1.21);
    const crouch = kf(t, [[0, .1], [.4, .7, eo], [.47, 0, ei], [1.3, .1], [1.38, 1, ei], [2.3, 1], [3.0, .1]]);
    const back = t > 2.9;
    return { pos: back ? start : pos, yaw: face + spin, crouch, lean: air ? .2 : kf(t, [[1.36, 0], [1.4, .5], [2.4, .4], [2.9, 0]]),
      R: [air ? .7 + 1.2 * sR : (t > 1.36 ? 2.0 : .3), air ? 1.2 - .8 * sR : .2, air ? .9 + 1.3 * sR : (t > 1.36 ? 2 : .4), air ? .9 - .9 * sR : .1], L: [air ? .7 + 1.2 * sL : (t > 1.36 ? 2.0 : .3), air ? 1.2 - .8 * sL : .2, air ? .9 + 1.3 * sL : (t > 1.36 ? 2 : .4), air ? .9 - .9 * sL : .1], rodR: air ? .2 + .9 * sR : .4, rodL: air ? .2 + .9 * sL : .4 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, kf(t, [[.4, .3], [.6, 1], [2.2, .2]]));
    const land = EN.clone().add(V(1.5, 0, 0)); const es = [land.clone().add(V(4, 0, -2)), land.clone().add(V(3.2, 0, 3.2))];
    const kb = kf(t, [[1.36, 0], [1.7, 1, eo], [3.3, 1], [3.7, 0]]); es.forEach((p, i) => enemy(i, p.clone().add(p.clone().sub(land).setY(0).normalize().multiplyScalar(kb * 2.2)), -Math.PI / 2 + (i ? -.6 : .5), -kb * 1.4));
    // landing mark
    const mk = sm(0, .3, t) * (1 - sm(1.36, 1.45, t)); if (mk > 0) { if (st === 'C') decal('runecircle', land.clone(), 3.5, pl.main, 1.3 * mk, sm(0, 1.3, t), t * .4); else if (st === 'A') decal('crack', land.clone(), 2.5 + sm(0, 1.3, t), pl.main, 1.1 * mk, sm(0, 1.2, t), 7); else { ring(land.clone().setY(.1), 3 - 1.2 * sm(0, 1.3, t), pl.hot, mk, .2); sphere(land.clone(), .5 + 1.2 * sm(.2, 1.3, t), pl.dark, mk, 1, 0, t, .3); burst(t, .2, { n: 16, seed: 151, pos: land.clone().setY(.3), inward: 3.5, speed: 0, life: .6, s0: 1, s1: .2, col: pl.hot, kind: 'wisp', frames: 1, a: mk, delay: 1.1 }) } }
    // spin trails: one rod per swing (alternating)
    const P_ = tt => E.poseHero(this.pose(tt));
    for (const [c, i] of [[.7, 0], [.87, 1], [1.04, 0], [1.21, 1]]) if (win(t, c - .12, c + .2)) rodTrails(t, .22, st, [i], P_, sm(c - .12, c - .04, t) * (1 - sm(c + .06, c + .2, t)));
    if (t > .45 && t < 1.36) { burst(t, .45, { n: 14, seed: 153, pos: E.hero.root.position.clone().add(V(0, 2.5, 0)), speed: 1.5, life: .4, s0: st === 'B' ? 1 : .25, s1: .1, col: pl.hot, col2: pl.main, kind: st === 'B' ? 'wisp' : (st === 'C' ? 'rune' : 'ember'), frames: st === 'B' ? 1 : 0, a: .9, delay: .9 }); post.bloom = 1.2 }
    impact(t, 1.38, land.clone(), st, 1.8, 161, { radius: 5.5 });
    es.forEach((p, i) => { const a = t - 1.38; if (a > 0) markAbove(t, p.clone().add(p.clone().sub(land).setY(0).normalize().multiplyScalar(kb * 2.2)).add(V(0, 4.6, 0)), st, sm(.1, .3, a) * (1 - sm(1.4, 2, a)), i + 9) });
    if (st === 'C') { const a = t - 1.42; if (a > 0 && a < 1.1) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU; pillar(land.clone().add(V(Math.cos(an) * 6, 0, Math.sin(an) * 6)), .5, 8 * eo(clamp(a * 4)), pl.main, (1 - a / 1.1) * 1.1) } }
  }, budget: 'באוויר ~14 חלקיקים, נחיתה ~40 (גבול), 4 שובלים לסירוגין, אור אחד' },
};

rodAura = function (t, st) {
  const pl = PAL[st];
  for (let i = 0; i < 2; i++) { const b = ballPos(i); P.glow.add(b, 1.2 + .2 * Math.sin(t * 7 + i), pl.main, .38); E.addParts(1);
    if (st === 'A') burst(t, Math.floor(t / .6) * .6, { n: 3, seed: 900 + i + Math.floor(t / .6) * 7, pos: b, dir: V(0, 1, 0), spread: .6, speed: 1.2, grav: 1.5, life: .6, s0: .18, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: 1, floor: false });
    else if (st === 'B') { const an = t * 5 + i * 3; P.wisp.add(b.clone().add(V(Math.cos(an) * .4, Math.sin(an * 1.3) * .3, Math.sin(an) * .4)), .9, pl.hot, .7, Math.floor(t * 20) % 16, an); E.addParts(1) }
    else { const an = t * 3 + i * Math.PI; P.rune.add(b.clone().add(V(Math.cos(an) * .55, .2, Math.sin(an) * .55)), .4, pl.core, .9, (i * 5 + Math.floor(t * 2)) % 16, 0); E.addParts(1) } }
}


return { MOVES, HITS } }

function setup(api) { E = api; ({ THREE, V, C, TAU, clamp, lerp, eo, ei, eio, sm, win, kf, rng, P, post, burst, ring, trail, beam, sphere, pillar, decal, rockBurst, chain, darkCore, enemy, enemies, screenOf, cam } = E);
  for (const w of E.hero.weapons) { w.grp.children.forEach(c => c.visible = false); const r = ROD.clone(true); r.scale.setScalar(RS); r.position.y = RY; w.grp.add(r); w.mats = [rodMats.M_TankPurple]; w.base = .2 }
  const { MOVES, HITS } = build(); for (const [id, M] of Object.entries(MOVES)) { MOVTGT[id] = M; HITSX[id] = HITS[id] }
  // ---------- motion layer (12-04): the Tank's weight: stomps that crack the floor, heavy hops, quakes on every big hit ----------
  const hop = (t, a, b, h) => t > a && t < b ? Math.sin(Math.PI * (t - a) / (b - a)) * h : 0;
  const quake = (t, h, a = .12) => t > h && t < h + .5 ? Math.sin((t - h) * 70) * a * (1 - (t - h) / .5) : 0;
  applyMotion(E, MOVTGT, {
    TN1: { m: t => ({ dy: hop(t, 1.0, 1.26, .9), crouch: kf(t, [[0, 0], [.9, .25], [1.0, -.1], [1.26, .35, E.ei], [1.6, .2], [2.4, 0]]), dx: quake(t, 1.27, .08), liftL: hop(t, 1.0, 1.26, .7), liftR: hop(t, 1.0, 1.26, .5), twist: quake(t, .27, .1) + quake(t, .64, .1) }), ghosts: [[1.0, 1.28]], dust: [.27, .64, 1.27] },
    TN2: { m: t => ({ dx: kf(t, [[0, 0], [.6, 0], [.75, -.5, eo], [1.6, -.5], [1.75, -1.0, eo], [2.8, -1.0]]), crouch: .15 + quake(t, .69, .2) + quake(t, 1.69, .2) }), slide: [[.7, .85], [1.7, 1.85]], dust: [.05] },
    TN3: { m: t => ({ dx: kf(t, [[0, 0], [.45, 0], [.55, .7, eo], [1.2, .7], [1.6, 0]]), twist: kf(t, [[0, 0], [.4, .35], [.53, -.45, eo], [1, 0]]), crouch: quake(t, .53, .15) }), ghosts: [[.45, .6]], dust: [.55] },
    TN4: { m: t => ({ dy: kf(t, [[0, 0], [.25, 0], [1.1, 1.6, eo], [1.3, 1.7], [1.42, 0, E.ei]]), crouch: kf(t, [[1.42, 0], [1.46, .3], [2, 0]]), liftL: kf(t, [[.25, 0], [.6, .8], [1.3, .8], [1.42, 0]]), liftR: kf(t, [[.25, 0], [.6, .6], [1.3, .6], [1.42, 0]]), dx: quake(t, 1.42, .14) }), ghosts: [[1.25, 1.44]], dust: [.25, 1.42] },
    TN5: { m: t => ({ dx: kf(t, [[0, 0], [.6, 0], [.75, -.6, eo], [1.3, -.4]]) + quake(t, 2.76, .1), twist: kf(t, [[2.0, 0], [2.15, -.6, eo], [2.5, 0]]), crouch: quake(t, .6, .15) }), slide: [[.62, .8]], dust: [2.76] },
    TN6: { m: t => ({ dy: hop(t, .05, .42, 1.8), crouch: kf(t, [[0, .3], [.06, -.1], [.4, .1], [.44, .5, E.ei], [1, .2]]), liftL: hop(t, .05, .42, .9), liftR: hop(t, .05, .42, .9), dx: quake(t, .42, .16) }), ghosts: [[.1, .44]], dust: [.05, .42] },
    TN7: { m: t => ({ crouch: quake(t, .27, .25) + quake(t, 1.55, .1) + quake(t, 2.25, .1), dx: kf(t, [[0, 0], [.2, .4, eo], [1, .4]]), lean: kf(t, [[0, 0], [.2, .25], [.6, 0]]) }), ghosts: [[.1, .3]], dust: [.27] },
    TN8: { m: t => ({ dy: kf(t, [[0, 0], [.4, 0], [1.1, 2.6, eo], [1.25, 2.7], [1.38, 0, E.ei]]), pitch: kf(t, [[.4, 0], [1.1, -.25], [1.38, .15, E.ei], [1.8, 0]]), liftL: kf(t, [[.4, 0], [.7, .9], [1.3, .8], [1.38, 0]]), liftR: kf(t, [[.4, 0], [.7, .7], [1.3, .6], [1.38, 0]]), dx: quake(t, 1.38, .16) }), ghosts: [[1.2, 1.4]], dust: [.4, 1.38] },
  }, { ghost: (st, pl) => [pl.main, .14, false] });
}
const MOVTGT = {}, HITSX = {};
async function preload(TH) { const txt = await (await fetch('ac/tank/char_tank_weapon.obj')).text(); ROD = new OBJLoader().parse(txt);
  rodMats = { M_TankBlack: new TH.MeshStandardMaterial({ color: 0x1c1a22, roughness: .4, metalness: .5, flatShading: true }), M_TankIron: new TH.MeshStandardMaterial({ color: 0x5a5966, roughness: .3, metalness: .85, flatShading: true }), M_TankPurple: new TH.MeshStandardMaterial({ color: 0x4b3a80, roughness: .35, metalness: .3, emissive: 0x8463d6, emissiveIntensity: 0, flatShading: true }) };
  ROD.traverse(n => { if (n.isMesh) n.material = Array.isArray(n.material) ? n.material.map(m => rodMats[m.name] || rodMats.M_TankIron) : (rodMats[n.material.name] || rodMats.M_TankIron) }) }
const INFO = [['TN1', 'שלוש מכות'], ['TN2', 'מגן'], ['TN3', 'הדיפה'], ['TN4', 'ריסוק טיטאן'], ['TN5', 'וו שרשרת'], ['TN6', 'רקיעה'], ['TN7', 'זעם'], ['TN8', 'קריסת שמיים']].map(([id, name]) => ({ id, name, kit: id, desc: name, v: { C: ['רונות (נבחר), בצבע הסט סגול-ציאן', name] } }));
export default { key: 'tank', he: 'הטנק', weapons: [{ key: 'tankw', scale: 1.6 }, { key: 'tankw', scale: 1.6 }], placeWeapons, idlePose, aura: (t, st) => rodAura(t, st), windup, pals, ways, defaultWay: 'void', MOVES: MOVTGT, HITS: HITSX, INFO, STYLES: {}, preload, setup, glowCell: 3 };
