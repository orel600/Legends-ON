// WARRIOR basic attack (WB, Orel 12-04: "the normal combo as its own item, like TN1/AR1/MG1/AS1").
// The live combo is "Three" (WarriorKitConfig): three cuts, the third is the finisher. Hero holds sword C Skyrend
// (Orel's weapon pick). Colours follow the approved WN1-WN6 / layers sample B look: black core, red body, cyan edge,
// a little purple, white cores; sample B = particle rings + a Beam streak on the heavy hit.
// Three genuinely different takes, each mixing the 5 systems (particles, flipbook, trails/beams, meshes+tween, post):
//  A Storm crescents: every cut leaves its own 3D crescent hanging in the air; the finisher launches all three as a wave
//  B Thunder blade: the sword charges with cyan lightning; each hit calls a bolt from the sky, the finisher a storm pillar
//  C Earth breaker: heavy black cuts with afterimages; the overhead finisher splits the ground in a fissure of slabs
import { buildWeapon } from './weapons.js';
let E;
export let SWORD = 'C';
const ways = { storm: { he: 'סערה: שחור-אדום-תכלת', main: '#ff1a2e', hot: '#4de8ff', core: '#ffffff', acc: '#8a2bff', rim: ['#4de8ff', '#ff1a2e'],
  cells: ['#16191f', '#3a4252', '#1fb8e0', '#8ff6ff', '#4a5060'], glow: '#19e0ff', note: 'הסט של הלוחם בתכלת, המכות באדום-שחור עם קצה תכלת כמו WN1-WN6.' } };
function pals(way) { const w = ways[way], C = E.C; const b = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04050c'), smoke: C('#05060c'), tint: C(w.main) };
  return { A: { ...b }, B: { ...b, main: C('#19c8ff'), hot: C('#bff6ff'), acc: C('#8a2bff') }, C: { ...b, hot: C('#ff6a20') }, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.glow) } }
const PALf = st => E.PAL[st];
// the blade continues the forearm, bent by the wrist (o.bR) toward the hero's up
function placeWeapons(o) { const { V } = E; const H = E.hand(1); const up = V(0, 1, 0).applyQuaternion(E.hero.root.quaternion); const f = E.heroFwd();
  let perp = up.clone().sub(H.fa.clone().multiplyScalar(up.dot(H.fa))); if (perp.lengthSq() < 1e-4) perp = f.clone(); perp.normalize();
  const wb = o.bR ?? .5; const dir = H.fa.clone().multiplyScalar(Math.cos(wb)).addScaledVector(perp, Math.sin(wb)).normalize();
  const side = dir.clone().cross(perp).normalize(); E.placeWeapon(0, H.hp.clone().addScaledVector(H.fa, .15), dir, o.edge === -1 ? side.multiplyScalar(-1) : side) }
const TIP = 3.05, MID = 1.1;
const tipPos = () => E.wpt(0, 0, TIP, 0), midPos = () => E.wpt(0, 0, MID, 0);
function idlePose(t) { const br = Math.sin(t * 2.4); return { pos: E.V(0, 0, 0), yaw: 0, crouch: .3 + .04 * br, lean: .15, R: [.7 + .04 * br, .35, 1.3, .2], L: [.35, .35, .6, .2], bR: .2 } }
function setup0(api) { E = api; const w = E.hero.weapons[0]; w.grp.children.forEach(c => c.visible = false); const B = buildWeapon(E.THREE, 'warrior', { variant: SWORD }); B.group.scale.setScalar(.95); B.group.position.y = -.15; w.grp.add(B.group); w.mats = [B.glow, B.crystal]; w.base = .4 }
function aura(t, st) { const pl = PALf(st); E.hero.weapons[0].glow = .5 + .15 * Math.sin(t * 5); const p = tipPos().lerp(midPos(), .5); E.P.glow.add(p, .9, pl.hot, .22); E.addParts(1) }
function windup(t, st, wind) { const pl = PALf(st); E.hero.weapons[0].glow += 1.1 * wind; E.P.glow.add(tipPos(), .5 + 1.2 * wind, pl.hot, .3 * wind); E.addParts(1);
  if (st === 'B' && wind > .2) bladeArcs(t, st, wind) }
const face = Math.PI / 2;
const MOVES = {}, HITS = {}, INFO = [];
// ---------- shared pieces ----------
// the blade's own swoosh (two trails: hot edge + wide red body; trail() also draws the black core under it)
function swoosh(t, len, st, poseAt, a = 1, w = 1) { const pl = PALf(st);
  E.trail(t, len * 1.5, tt => { poseAt(tt); const m = midPos(), p = tipPos(); const d = p.clone().sub(m); return { a: m.addScaledVector(d, .1), b: p.addScaledVector(d, .2 * w) } }, pl.main, pl.acc, a);
  E.trail(t, len, tt => { poseAt(tt); const m = midPos(), p = tipPos(); const d = p.clone().sub(m); return { a: p.clone().addScaledVector(d, .1 * w), b: p.addScaledVector(d, .24 * w) } }, pl.hot, pl.core, a * 1.2); poseAt(t) }
// a crescent frozen where the blade swept between t0 and t1 (sampled from the real swing): red body + cyan outer edge
function frozenArc(t, t0, t1, st, poseAt, a, dx = 0, grow = 0) { const pl = PALf(st); if (a <= .01) return; const off = E.V(dx, 0, 0);
  E.trail(t1, t1 - t0, tt => { poseAt(tt); const m = midPos(), p = tipPos(); const d = p.clone().sub(m); return { a: m.addScaledVector(d, .1 + grow * .2).add(off), b: p.addScaledVector(d, .2 + grow * .4).add(off) } }, pl.main, pl.acc, a);
  E.trail(t1, t1 - t0, tt => { poseAt(tt); const m = midPos(), p = tipPos(); const d = p.clone().sub(m); return { a: p.clone().addScaledVector(d, .17 + grow * .38).add(off), b: p.addScaledVector(d, .27 + grow * .48).add(off) } }, pl.hot, pl.core, a * 1.3) }
function sparks(t, t0, pos, st, n, dir, seed, pw = 1) { const pl = PALf(st);
  E.burst(t, t0, { n, seed, pos, dir, spread: .9, speed: 13 * pw, drag: 4, grav: -9, life: .45, s0: .2, s1: .05, col: pl.main, col2: pl.acc, kind: 'ember', a: 1.6, stretch: 3 });
  E.burst(t, t0, { n: Math.round(n * .5), seed: seed + 3, pos, dir, spread: 1, speed: 9 * pw, drag: 4, grav: -6, life: .35, s0: .16, s1: .04, col: pl.hot, kind: 'ember', a: 1.6, stretch: 4 }) }
// layers sample B: a ring of particles flying out flat + a short Beam streak
function pring(t, t0, pos, st, R, n, seed, normal) { const { V, TAU, clamp, eo } = E; const pl = PALf(st), age = t - t0; if (age < 0 || age > .45) return; const k = eo(clamp(age / .45));
  const nn = (normal || V(0, 1, 0)).clone().normalize(); const tmp = Math.abs(nn.y) < .9 ? V(0, 1, 0) : V(1, 0, 0); const u = tmp.cross(nn).normalize(), w = nn.clone().cross(u);
  for (let i = 0; i < n; i++) { const an = i / n * TAU + seed; const p = pos.clone().addScaledVector(u, Math.cos(an) * R * k).addScaledVector(w, Math.sin(an) * R * k);
    E.P.ember.add(p, .32 * (1 - k * .6), i % 3 ? pl.main : pl.hot, 1.5 * (1 - k), 0, an, 2.5); } E.addParts(n);
  E.ring(pos, R * k, pl.hot, .35 * (1 - k), .04, nn) }
// the hit on the target: flash, crunch, sparks, flipbook slash, dark core, post grade
function hit(t, t0, pos, st, pw, seed, dir) { const { V, clamp, eo } = E; const pl = PALf(st), age = t - t0; if (age < 0) return; const fl = Math.exp(-age * 12);
  E.crunch(t, t0, pos, st, pw, seed, dir); E.darkCore(t, t0, pos, st, .9 * pw, .35);
  E.burst(t, t0, { n: 1, seed, pos, speed: 0, life: .18, s0: 1.1 * pw, s1: 2.2 * pw, col: pl.core, kind: 'flash', frames: 1, a: .8 });
  sparks(t, t0, pos, st, Math.round(12 * pw), dir || V(1, .3, 0), seed + 5, pw);
  if (age < .3) { E.P.slash.add(pos, 1.8 * pw, pl.main, .8 * (1 - age / .3), Math.min(15, Math.floor(age / .3 * 16)), seed); E.addParts(1) }
  E.post.bloom = Math.max(E.post.bloom, .9 + .4 * pw * fl); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .1 * pw * fl) }
// a jagged lightning bolt from a to b (re-rolls every 0.05 s), a hot core inside a wide glow
function bolt(t, a, b, w, st, al, seed, forks = 2) { const { V, rng } = E; const pl = PALf(st); if (al <= .01) return; const r = rng(seed + Math.floor(t * 20) * 13); const n = 7; let prev = a.clone();
  const d = b.clone().sub(a), L = d.length(); const s1 = V(0, 1, 0).cross(d).normalize(); if (s1.lengthSq() < .01) s1.set(1, 0, 0); const s2 = d.clone().cross(s1).normalize();
  for (let i = 1; i <= n; i++) { const k = i / n; const j = i === n ? 0 : L * .09; const p = a.clone().addScaledVector(d, k).addScaledVector(s1, (r() - .5) * 2 * j).addScaledVector(s2, (r() - .5) * 2 * j);
    E.beam(prev, p, w * .35, pl.core, al * 1.4, t); E.beam(prev, p, w * 1.6, pl.main, al * .7, t);
    if (forks > 0 && i > 1 && i < n && r() < .35) { const q = p.clone().addScaledVector(s1, (r() - .5) * L * .3).addScaledVector(d, .08 + r() * .1); E.beam(p, q, w * .3, pl.hot, al, t) } prev = p } }
function bladeArcs(t, st, a) { const { rng } = E; const pl = PALf(st); const r = rng(Math.floor(t * 24) + 5); const m = midPos(), p = tipPos();
  for (let i = 0; i < 2; i++) { const k0 = r() * .6, k1 = k0 + .3; const q0 = m.clone().lerp(p, k0), q1 = m.clone().lerp(p, k1); const off = E.V(r() - .5, r() - .5, r() - .5).multiplyScalar(.7); E.beam(q0, q1.add(off), .18, pl.hot, a * 1.2, t, 1) }
  E.P.glow.add(p, .8, pl.main, .5 * a); E.addParts(1) }
// ---------- the combo pose: 3 cuts (0.42 / 0.82 / 1.3 finisher) ----------
const SH = () => E.V(-2.2, 0, 0);
function comboPose(t, st) { const { V, kf, eo, ei } = E;
  // yaw of the swing (+ = across to his left), arm pitch (1.57 = forward level, 3 = overhead), wrist bend
  const yaw = kf(t, [[0, -.2], [.25, -1.1, eo], [.42, 1.0, eo], [.55, 1.15], [.66, 1.2, eo], [.82, -1.0, eo], [.95, -1.05], [1.05, -.2, eo], [1.3, .05], [1.9, .05], [2.3, -.2]]);
  const pitch = kf(t, [[0, .9], [.25, 2.7, eo], [.42, .85, eo], [.55, .8], [.66, .7, eo], [.82, 2.5, eo], [.95, 2.5], [1.12, 3.1, eo], [1.3, .55, ei], [1.9, .6], [2.3, .9]]);
  const lower = kf(t, [[0, 1.3], [.25, 2.6], [.42, 1.0], [.66, .8], [.82, 2.4], [1.12, 2.9], [1.3, .7, ei], [1.9, .7], [2.3, 1.3]]);
  const step = kf(t, [[0, 0], [.42, .5, eo], [.82, 1.0, eo], [1.12, 1.2], [1.3, 2.0, eo], [1.9, 2.0], [2.4, 1.4]]);
  const bR = kf(t, [[0, .2], [.25, .2], [.42, .1], [.82, .1], [1.12, .4], [1.3, .1], [2, .2]]);
  return { pos: SH().add(V(step, st === 'C' ? -kf(t, [[1.1, 0], [1.2, -.25, eo], [1.3, 0, ei]]) : 0, 0)), yaw: face, crouch: kf(t, [[0, .3], [.42, .45], [.82, .45], [1.12, .2], [1.3, .85, ei], [1.9, .7], [2.4, .35]]),
    lean: kf(t, [[0, .15], [.42, .4], [.82, .4], [1.12, -.1], [1.3, .75, ei], [1.9, .55], [2.4, .2]]), twist: kf(t, [[0, 0], [.25, -.55, eo], [.42, .5, eo], [.66, .6], [.82, -.5, eo], [1.05, 0], [2.4, 0]]),
    R: [pitch, .25, lower, .1, yaw, yaw * .6], L: [kf(t, [[0, .4], [.42, .9], [.82, .6], [1.12, 2.4], [1.3, .7], [2.3, .4]]), .45, .8, .2, kf(t, [[1.05, 0], [1.12, .7], [1.3, .3]]), 0], bR, liftL: kf(t, [[0, 0], [1.2, .35], [1.3, 0]]) } }
function setup(api) {
  setup0(api); const { V, C, kf, eo, sm, clamp, lerp, win, rng, TAU } = E;
  HITS.WB = [[.42, 0], [.82, 0], [1.3, 1]];
  const ep = V(2.4, 0, 0), C0 = ep.clone().add(V(-.4, 2.6, 0));
  MOVES.WB = { L: 2.7, cam: [V(-.8, 4.6, 14.5), V(.2, 2.4, 0)], pose: comboPose,
    camAt(t) { const k = sm(1.0, 1.35, t) * (1 - sm(1.9, 2.5, t)); return [V(-.8 + .5 * k, 4.6 - .3 * k, 14.5 - 1.2 * k), V(.2 + .5 * k, 2.4 - .2 * k, 0)] },
    fx(t, st) {
      const pl = PALf(st); const P_ = tt => E.poseHero(comboPose(tt, st));
      const cuts = [[.25, .45], [.66, .85], [1.12, 1.33]];
      const ko = sm(1.3, 1.45, t);
      E.enemy(0, ep.clone().add(V(st === 'C' ? 0 : 1.3 * eo(ko), st === 'C' ? -.35 * ko : 0, 0)), -Math.PI / 2, st === 'C' ? -.5 * ko : 0, kf(t, [[0, 0], [.42, .15, eo], [.6, 0], [.82, -.18, eo], [1.0, 0], [1.3, 0], [1.4, -.45, eo], [2.2, -.2]]));
      cuts.forEach(([a, b], j) => { if (win(t, a, b + .12)) swoosh(t, .14, st, P_, sm(a, a + .05, t) * (1 - sm(b, b + .12, t)), j === 2 ? 1.5 : 1) });
      const hp = [C0.clone().add(V(0, .1, .3)), C0.clone().add(V(0, .4, -.3)), C0.clone().add(V(.1, -.2, 0))];
      if (st === 'A') {
        // A storm crescents: each cut freezes its crescent in the air (red body, cyan edge, black core); the finisher
        // sends all three forward through the target as one spinning wave, then a sample-B particle ring + Beam streak
        cuts.forEach(([a, b], j) => { if (t < b) return; const age = t - b; const launch = clamp((t - 1.36) / .55);
          if (launch <= 0) { frozenArc(t, a + .03, b, st, P_, (1 - .3 * sm(0, .3, age)) * 1.1, 0, j === 2 ? .3 : 0); return }
          if (launch < 1) { const dx = E.eio(launch) * 4.2 + j * .15; frozenArc(t, a + .03, b, st, P_, 1.2 * (1 - sm(.6, 1, launch)), dx, .2 + .5 * launch);
            E.burst(t, 1.36, { n: 10, seed: 300 + j, pos: C0.clone().add(V(dx - 1, .3 * j, 0)), dir: V(-1, 0, 0), spread: .5, speed: 3, drag: 2, life: .5, s0: .25, s1: .05, col: pl.main, col2: pl.hot, kind: 'ember', a: 1.4, stretch: 3 }) } P_(t) });
        hit(t, .42, hp[0], st, .6, 11, V(1, .2, .5)); hit(t, .82, hp[1], st, .6, 21, V(1, .3, -.5)); hit(t, 1.3, hp[2], st, 1.0, 31, V(1, .1, 0));
        [0, 1, 2].forEach(j => { const tw = 1.56 + j * .05; hit(t, tw, C0.clone().add(V(.5 + j * .3, .3 - j * .3, 0)), st, .8, 41 + j * 7, V(1, 0, 0)) });
        pring(t, 1.62, C0.clone().add(V(.8, 0, 0)), st, 3.2, 26, 1, V(1, 0, 0)); pring(t, 1.66, ep.clone().setY(.15), st, 3.5, 22, 2);
        const sk = clamp((t - 1.58) / .35); if (sk > 0 && sk < 1) { E.beam(C0.clone().add(V(-2, 0, 0)), C0.clone().add(V(7 * eo(sk), 0, 0)), 1.1 * (1 - sk), pl.main, 1.2 * (1 - sk), t); E.beam(C0.clone().add(V(-1, 0, 0)), C0.clone().add(V(7 * eo(sk), 0, 0)), .25, pl.core, 1.4 * (1 - sk), t) }
        if (t > 1.58 && t < 1.78) E.post.shake = .12 * (1 - (t - 1.58) / .2);
      } else if (st === 'B') {
        // B thunder blade: the sword crackles; each cut calls a forked bolt from the sky onto the target; the overhead
        // finisher pulls a storm pillar down the blade into the ground: crack decal, particle ring, white flash then desat
        const charge = sm(0, .25, t) * (1 - sm(1.6, 2.2, t)); if (charge > 0) bladeArcs(t, st, charge * (t > 1.0 && t < 1.3 ? 1.6 : .8));
        hit(t, .42, hp[0], st, .6, 11, V(1, .2, .5)); hit(t, .82, hp[1], st, .6, 21, V(1, .3, -.5));
        [[.42, 0], [.82, 1]].forEach(([h, j]) => { const age = t - h; if (age < 0 || age > .3) return; const k = 1 - age / .3; bolt(t, hp[j].clone().add(V(.8 - j * 1.6, 9, j ? -1.5 : 1.5)), hp[j], 1, st, k, 70 + j * 9); E.post.bri = Math.max(E.post.bri, .05 * k) });
        // finisher: the sky bolt hits the raised blade, then the slam drives it into the ground
        if (win(t, 1.05, 1.32)) { const k = sm(1.05, 1.12, t); bolt(t, tipPos().add(V(.5, 9, .4)), tipPos(), 1.4, st, k * 1.1, 91); E.post.bri = Math.max(E.post.bri, .06 * k) }
        const g = ep.clone().add(V(-1, .05, 0)); const ga = t - 1.3;
        if (ga > 0 && ga < .55) { const k = 1 - ga / .55; E.pillar(g, .7 + .5 * (1 - k), 12, pl.hot, .18 * k); bolt(t, g.clone().add(V(0, 12, 0)), g, 2.2, st, k * 1.2, 95); for (let i = 0; i < 5; i++) { const an = i / 5 * TAU + .4; bolt(t, g.clone().add(V(0, .2, 0)), g.clone().add(V(Math.cos(an) * 3.2, .1, Math.sin(an) * 3.2)), .7, st, k, 100 + i, 0) } }
        hit(t, 1.3, C0.clone().add(V(-.3, -1.4, 0)), st, 1.1, 31, V(0, 1, 0)); pring(t, 1.32, g.clone().setY(.2), st, 4.2, 28, 3); pring(t, 1.42, g.clone().setY(.2), st, 2.8, 18, 4);
        E.decal('crack', g, 3.4, pl.main, sm(1.3, 1.36, t) * (1 - sm(2.2, 2.7, t)), 1, .5);
        const fl = clamp(1 - (t - 1.3) / .1); if (t > 1.3 && fl > 0) { E.post.bri = Math.max(E.post.bri, .25 * fl); E.post.tint.copy(pl.hot); E.post.tintAmt = Math.max(E.post.tintAmt, .3 * fl) }
        if (t > 1.4) E.post.sat = Math.min(E.post.sat, 1 - .45 * (1 - sm(1.6, 2.2, t))); if (t > 1.3 && t < 1.55) E.post.shake = .15 * (1 - (t - 1.3) / .25);
        if (t > 1.35) E.burst(t, 1.35, { n: 14, seed: 120, pos: g.clone().add(V(0, .3, 0)), dir: V(0, 1, 0), spread: .7, speed: 6, drag: 2, grav: -3, life: 1, s0: .2, s1: .06, col: pl.hot, col2: pl.acc, kind: 'ember', a: 1.5, stretch: 2 });
      } else {
        // C earth breaker: heavy cuts with black afterimages and black shards; the overhead slam splits the ground:
        // a fissure of black slabs erupts toward and through the target, rocks fly, red-orange magma in the crack
        cuts.forEach(([a, b]) => { if (win(t, a, b + .15)) for (let i = 2; i < 5; i++) { const tt = t - i * .035; if (tt < a) break; const al = (1 - i / 5) * (1 - sm(b, b + .15, t)); E.afterimage(comboPose(tt, st), pl.dark, .6 * al, true); E.afterimage(comboPose(tt, st), pl.main, .06 * al) } }); P_(t);
        hit(t, .42, hp[0], st, .6, 11, V(1, .2, .5)); hit(t, .82, hp[1], st, .6, 21, V(1, .3, -.5));
        [[.42, 0], [.82, 1]].forEach(([h, j]) => E.burst(t, h, { n: 8, seed: 140 + j, pos: hp[j], dir: V(1, .2, 0), spread: .8, speed: 8, drag: 2, grav: -14, life: .7, s0: .28, s1: .1, col: pl.dark, kind: 'dshard', a: 1, spin: 6 }));
        const g0 = SH().add(V(3.4, .02, 0)); hit(t, 1.3, g0.clone().add(V(0, .4, 0)), st, 1.1, 31, V(0, 1, 0));
        const fa = t - 1.3; if (fa > 0) { const N = 7; for (let i = 0; i < N; i++) { const ti = i * .045; const k = clamp((fa - ti) / .12); if (k <= 0) continue; const x = g0.x + .3 + i * .9; const down = sm(1.4 + i * .05, 1.9 + i * .05, t);
            const h = (1.1 + (i % 3) * .5 + (i === 3 || i === 4 ? 1 : 0)) * eo(k) * (1 - down); E.slab(V(x, -.3, (i % 2 ? .45 : -.45)), h * 1.3 + .3, .8 + (i % 3) * .15, i * .9, (i % 2 ? .3 : -.3)); if (h > .1) { E.beam(V(x, .05, 0), V(x + (i % 2 ? .1 : -.1), h * 1.3, (i % 2 ? .3 : -.3)), .5, pl.hot, .6 * (1 - down), t); E.P.glow.add(V(x, .2, 0), 1.6, pl.hot, .5 * (1 - down)); E.addParts(1) }
            if (k < 1) E.burst(t, 1.3 + ti, { n: 4, seed: 160 + i, pos: V(x, .3, 0), dir: V(0, 1, 0), spread: .6, speed: 5, drag: 2, life: .7, s0: .8, s1: 1.8, col: pl.smoke, kind: 'smoke', frames: 1, a: .8 }) }
          E.rockBurst(t, 1.32, { n: 10, seed: 170, pos: ep.clone().add(V(-.4, .4, 0)), speed: 6, up: 7, size: .3, life: 1.3, glow: pl.hot });
          const cr = sm(1.3, 1.6, t) * (1 - sm(2.2, 2.7, t)); E.post.light = Math.max(E.post.light, 12 * cr); E.post.lightCol.copy(pl.hot); E.post.lightPos.set(g0.x + 3, 1, 1.5); for (let i = 0; i < 3; i++) E.decal('crack', V(g0.x + 1 + i * 2.2, .03, 0), 1.8, pl.hot, cr * 1.2, sm(1.3 + i * .08, 1.45 + i * .08, t), i * 1.3);
          E.trail(1, .999, tt => { const x = lerp(g0.x, g0.x + 7, tt); return { a: V(x, .06, -.12), b: V(x, .06, .12) } }, pl.hot, pl.main, cr * sm(1.3, 1.6, t));
          E.burst(t, 1.33, { n: 16, seed: 180, pos: ep.clone().add(V(-.5, .3, 0)), dir: V(0, 1, 0), spread: .5, speed: 9, drag: 1.5, grav: -10, life: 1, s0: .2, s1: .06, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.5, stretch: 2 });
          pring(t, 1.3, g0.clone().setY(.2), st, 3.6, 24, 5) }
        if (t > 1.3 && t < 1.7) { const k = 1 - (t - 1.3) / .4; E.post.shake = .25 * k; E.post.con = Math.max(E.post.con, 1 + .35 * k); E.post.tint.copy(pl.hot); E.post.tintAmt = Math.max(E.post.tintAmt, .12 * k) }
      }
    }, budget: 'שיא ~60 חלקיקים במכה הגדולה, 3 שובלים, טבעת חלקיקים אחת' };

  // ================= WN moves (the approved WN1-WN6 look, layers sample B) with heavy-momentum motion =================
  // the Warrior's character: weight. Every move winds up low, commits the whole body, overshoots and skids to a stop.
  const W = 'A';
  const P0 = (o) => ({ pos: SH(), yaw: face, crouch: .3, lean: .15, twist: 0, R: [.7, .35, 1.3, .2], L: [.35, .35, .6, .2], bR: .2, ...o });
  // WN1 combo (Three): the WB cuts with body weight: each cut steps in, the finisher is a jumping overhead
  HITS.WN1 = HITS.WB;
  MOVES.WN1 = { L: 2.7, cam: MOVES.WB.cam, camAt: MOVES.WB.camAt, pose: (t, st) => { const p = comboPose(t, st); p.pos.y += kf(t, [[1.0, 0], [1.15, .9, eo], [1.3, 0, E.ei]]); p.liftL = Math.max(p.liftL || 0, kf(t, [[1.0, 0], [1.15, .8], [1.3, 0]])); p.liftR = kf(t, [[1.0, 0], [1.15, .5], [1.3, 0]]); return p },
    fx(t) { const st = W, pl = PALf(st); const P_ = tt => E.poseHero(MOVES.WN1.pose(tt, st)); const cuts = [[.25, .45], [.66, .85], [1.12, 1.33]];
      E.enemy(0, ep.clone().add(V(1.3 * eo(sm(1.3, 1.45, t)), 0, 0)), -Math.PI / 2, 0, kf(t, [[0, 0], [.42, .15, eo], [.6, 0], [.82, -.18, eo], [1.0, 0], [1.3, 0], [1.4, -.45, eo], [2.2, -.2]]));
      cuts.forEach(([a, b], j) => { if (win(t, a, b + .12)) swoosh(t, .14, st, P_, sm(a, a + .05, t) * (1 - sm(b, b + .12, t)), j === 2 ? 1.5 : 1); if (t > b && t < b + .4) frozenArc(t, a + .03, b, st, P_, 1 - (t - b) / .4); P_(t) });
      const hp = [C0.clone().add(V(0, .1, .3)), C0.clone().add(V(0, .4, -.3)), C0.clone().add(V(.1, -.2, 0))];
      hit(t, .42, hp[0], st, .6, 11, V(1, .2, .5)); hit(t, .82, hp[1], st, .6, 21, V(1, .3, -.5)); hit(t, 1.3, hp[2], st, 1.1, 31, V(1, .1, 0)); pring(t, 1.3, hp[2], st, 2.8, 20, 1, V(1, 0, 0));
      if (t > 1.3 && t < 1.55) E.post.shake = .15 * (1 - (t - 1.3) / .25) }, budget: 'WN1: 3 חתכים, טבעת חלקיקים במכה השלישית' };
  // WN3 spin (charge .8 s): the sword drags behind and scrapes sparks off the floor, he coils, then two full whirls
  HITS.WN3 = [[1.0, 0], [1.25, 1]];
  const ring3 = [0, 1, 2, 3].map(i => { const a = i / 4 * TAU + .5; return V(Math.cos(a) * 3.6, 0, Math.sin(a) * 3.6) });
  const spinYaw = t => face + kf(t, [[0, 0], [.8, -.9, eo], [.85, -.9], [1.35, Math.PI * 4 - .9, E.eio], [1.8, Math.PI * 4 - .7, eo]]);
  MOVES.WN3 = { L: 2.6, cam: [V(0, 8.5, 15), V(0, 1.6, 0)], camAt: t => { const k = sm(.6, 1.2, t) * (1 - sm(1.8, 2.5, t)); return [V(0, 8.5 - 2 * k, 15 - 3 * k), V(0, 1.6, 0)] },
    pose: t => P0({ pos: V(0, kf(t, [[.85, 0], [1.05, .5, eo], [1.35, 0, E.ei]]), 0), yaw: spinYaw(t), crouch: kf(t, [[0, .3], [.8, .85], [.9, .5], [1.35, .6], [1.6, .8, E.ei], [2.4, .35]]), lean: kf(t, [[0, .15], [.8, .55], [.9, .2], [1.4, .3], [1.6, .6], [2.4, .2]]),
      twist: kf(t, [[0, 0], [.8, -.7, eo], [.9, .3, eo], [1.4, .2], [2, 0]]), R: [kf(t, [[0, .7], [.8, .55], [.9, 1.55, eo], [1.4, 1.5], [1.6, .9], [2.4, .7]]), kf(t, [[0, .35], [.8, .5], [.9, 1.3, eo], [1.4, 1.3], [1.6, .5]]), kf(t, [[0, 1.3], [.8, .5], [.9, 1.55], [1.4, 1.5], [1.6, 1.1]]), .1, kf(t, [[0, 0], [.8, -1.4], [.9, 0, eo]]), 0], bR: kf(t, [[0, .2], [.8, -.3], [.9, 0]]), liftL: kf(t, [[.85, 0], [1.05, .5], [1.35, 0]]), liftR: kf(t, [[.85, 0], [1.05, .3], [1.35, 0]]) }),
    fx(t) { const st = W, pl = PALf(st); const P_ = tt => E.poseHero(MOVES.WN3.pose(tt)); const ko = sm(1.0, 1.3, t);
      ring3.forEach((p, i) => { const out = p.clone().normalize().multiplyScalar(2.2 * eo(clamp((t - 1.0 - i * .05) / .3))); E.enemy(i, p.clone().add(out), Math.atan2(-p.x, -p.z), -.5 * ko * (1 - sm(1.8, 2.4, t)), 0) });
      // the drag: sparks scraping off the floor while he coils
      if (t > .15 && t < .85) { const tp = tipPos(); E.burst(t, Math.floor(t / .05) * .05, { n: 3, seed: 800 + Math.floor(t / .05), pos: V(tp.x, .1, tp.z), dir: V(0, 1, 0), spread: .9, speed: 8, drag: 3, grav: -14, life: .4, s0: .14, s1: .04, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.6, stretch: 3 }); E.P.glow.add(V(tp.x, .1, tp.z), 1.2, pl.main, .5); E.addParts(1) }
      const ch = sm(.1, .8, t) * (1 - sm(.85, .9, t)); if (ch > 0) { E.ring(V(0, .08, 0), 1.6 - .8 * ch, pl.main, .8 * ch, .06); E.P.glow.add(tipPos(), .6 + 1.4 * ch, pl.hot, .4 * ch); E.post.sat = Math.min(E.post.sat, 1 - .25 * ch) }
      // the whirl: the swoosh is the red disc of the blade, plus a ground ring and a cyan edge ring
      if (win(t, .88, 1.45)) { swoosh(t, .16, W, P_, sm(.88, .92, t) * (1 - sm(1.35, 1.45, t)), 1.4); const k = clamp((t - .88) / .5); E.ring(V(0, 1.9, 0), 3.9, pl.hot, .6 * (1 - sm(1.3, 1.45, t)), .05); E.ring(V(0, 2.0, 0), 3.4, pl.main, .9 * (1 - sm(1.3, 1.45, t)), .2) }
      HITS.WN3.forEach(([h, b], j) => ring3.forEach((p, i) => hit(t, h + i * .03, p.clone().setY(2.3), W, b ? .9 : .5, 60 + i * 7 + j * 31, p.clone().normalize())));
      pring(t, 1.25, V(0, .15, 0), W, 6, 32, 1); pring(t, 1.33, V(0, .15, 0), W, 4, 22, 2);
      E.burst(t, 1.3, { n: 18, seed: 870, pos: V(0, .3, 0), dir: V(0, 1, 0), spread: 1.5, hemi: true, speed: 9, drag: 3, life: .9, s0: .8, s1: 2.2, col: pl.smoke, kind: 'smoke', frames: 1, a: .7 });
      if (t > 1.6 && t < 1.85) E.post.shake = .12 * (1 - (t - 1.6) / .25); if (t > 1.0 && t < 1.4) E.post.blur = Math.max(E.post.blur, .03) }, budget: 'WN3: דיסק סיבוב, 2 טבעות קרקע, ניצוצות גרירה' };
  // WN4 lunge: crouch and coil back, a 0.25 s dash THROUGH the enemy, afterimages, the Beam streak, a long skid
  HITS.WN4 = [[.72, 1]];
  const lx = t => kf(t, [[0, -4.5], [.5, -5.1, eo], [.6, -5.1], [.85, 3.2, E.ei], [1.25, 4.6, eo], [2.6, 4.6]]);
  MOVES.WN4 = { L: 2.6, cam: [V(0, 4.6, 16.5), V(0, 2.2, 0)], camAt: t => { const k = sm(.6, .9, t); return [V(-1 + 2.2 * k, 4.6, 16.5), V(-1 + 2.2 * k, 2.2, 0)] },
    pose: t => P0({ pos: V(lx(t), 0, 0), crouch: kf(t, [[0, .3], [.5, .9], [.6, .85], [.85, .55], [1.25, .95], [2, .5], [2.6, .35]]), lean: kf(t, [[0, .15], [.5, .7], [.85, .9], [1.25, -.2, eo], [2, .2]]),
      R: [kf(t, [[0, .7], [.5, 1.1], [.6, 1.15], [.7, 1.6, eo], [1.25, 1.5], [2, .8]]), .2, kf(t, [[0, 1.3], [.5, .4], [.7, 1.6, eo], [1.25, 1.5], [2, 1.2]]), .05, kf(t, [[0, 0], [.5, -.6], [.7, 0, eo]]), 0], bR: kf(t, [[0, .2], [.5, -.2], [.7, 0]]), L: [kf(t, [[0, .35], [.6, 1.2], [.85, -.4], [1.25, .6]]), .4, .8, .2], liftL: kf(t, [[.6, 0], [.75, .5], [.85, 0]]) }),
    fx(t) { const st = W, pl = PALf(st); const P_ = tt => E.poseHero(MOVES.WN4.pose(tt)); const ep4 = V(.6, 0, 0);
      E.enemy(0, ep4.clone().add(V(-.6 * sm(.72, .9, t), 0, 0)), -Math.PI / 2, kf(t, [[.72, 0], [.85, -.5, eo], [1.6, -.3], [2.2, 0]]), Math.sin(t * 40) * .06 * sm(.72, .8, t) * (1 - sm(1.6, 2, t)));
      if (t > .1 && t < .6) { const k = sm(.1, .55, t); E.P.glow.add(tipPos(), .5 + 1.6 * k, pl.hot, .35 * k); E.ring(V(lx(t), .08, 0), 1.4 - .6 * k, pl.main, .7 * k, .05); E.addParts(1) }
      if (win(t, .6, 1.0)) { for (let i = 1; i < 7; i++) { const tt = t - i * .03; if (tt < .6) break; E.afterimage(MOVES.WN4.pose(tt), pl.main, .12 * (1 - i / 7), false) } P_(t); swoosh(t, .1, W, P_, 1 - sm(.85, 1.0, t)) }
      const sk = clamp((t - .62) / .4); if (sk > 0 && sk < 1) { const x0 = -5.1, x1 = lx(t); E.beam(V(x0, 2.3, 0), V(x1 + 1.5, 2.3, 0), 1.3 * (1 - sk), pl.main, 1.3 * (1 - sk), t); E.beam(V(x0 + 1, 2.3, 0), V(x1 + 1.5, 2.3, 0), .3, pl.core, 1.5 * (1 - sk), t) }
      hit(t, .72, ep4.clone().add(V(0, 2.5, 0)), W, 1.2, 90, V(1, 0, 0)); pring(t, .74, ep4.clone().add(V(0, 2.5, 0)), W, 2.6, 22, 1, V(1, 0, 0));
      if (t > .85 && t < 1.25) E.burst(t, Math.floor(t / .05) * .05, { n: 3, seed: 900 + Math.floor(t / .05), pos: V(lx(t), .15, 0), dir: V(-1, 1, 0), spread: .7, speed: 5, drag: 3, life: .6, s0: .5, s1: 1.4, col: pl.smoke, kind: 'smoke', frames: 1, a: .7 });
      if (t > .85 && t < 1.25) { const tp = tipPos(); E.burst(t, Math.floor(t / .04) * .04, { n: 2, seed: 950 + Math.floor(t / .04), pos: V(lx(t) - .5, .1, .3), dir: V(-1, 1, 0), spread: .6, speed: 9, drag: 3, grav: -12, life: .35, s0: .14, s1: .04, col: pl.hot, kind: 'ember', a: 1.5, stretch: 3 }) }
      // stagger stars over the enemy
      const sg = sm(.9, 1, t) * (1 - sm(1.9, 2.2, t)); for (let i = 0; i < 3; i++) { const an = t * 5 + i * 2.1; E.P.star.add(ep4.clone().add(V(Math.cos(an) * .7 - .4, 4.4, Math.sin(an) * .7)), .5, pl.acc, sg, i * 3); E.addParts(1) } }, budget: 'WN4: דאש עם 6 צלליות, קרן Beam, החלקה' };
  // WN5 guard (Partial): sword across the body, two blows land, each pushes him back a skid; hex chips off the rim
  HITS.WN5 = [[.7, 0], [1.4, 0]];
  const gx = t => kf(t, [[0, -2.2], [.7, -2.2], [.85, -2.8, eo], [1.4, -2.8], [1.55, -3.4, eo], [2.4, -3.4]]);
  MOVES.WN5 = { L: 2.4, cam: [V(-1.5, 4.4, 13), V(-1, 2.4, 0)], pose: t => { const b = Math.max(Math.exp(-Math.max(0, t - .7) * 10) * (t > .7 ? 1 : 0), Math.exp(-Math.max(0, t - 1.4) * 10) * (t > 1.4 ? 1 : 0));
      return P0({ pos: V(gx(t), 0, 0), crouch: .6 + .25 * b, lean: -.05 - .3 * b, R: [1.3, .1, 1.5, .1, 1.1, 1.4], bR: 1.0, L: [1.3, .3, 1.5, .2, -.6, 0], twist: .15 - .15 * b }) },
    fx(t) { const st = W, pl = PALf(st); const ep5 = V(.8, 0, 0); const sw = j => kf(t, [[.45 + j * .7, 0], [.62 + j * .7, .5, E.ei], [.7 + j * .7, .55], [.95 + j * .7, 0, eo]]);
      E.enemy(0, ep5.clone().add(V(-.6 * Math.max(sw(0), sw(1)), 0, 0)), -Math.PI / 2, -.4 * Math.max(sw(0), sw(1)), 0);
      const gp = () => midPos().lerp(tipPos(), .35);
      // the guard: a red rim along the blade and a faint hex wall
      const ga = sm(0, .2, t); E.P.glow.add(gp(), 1.6, pl.main, .25 * ga); E.addParts(1);
      HITS.WN5.forEach(([h], j) => { const age = t - h; const p = gp(); if (age < 0) return; E.crunch(t, h, p, W, .6, 120 + j, V(1, .2, 0));
        E.burst(t, h, { n: 10, seed: 130 + j, pos: p, dir: V(1, .3, 0), spread: .8, speed: 8, drag: 3, grav: -10, life: .6, s0: .3, s1: .1, col: pl.hot, col2: pl.main, kind: 'shard', a: 1.4, spin: 8 });
        const k = clamp(age / .3); if (k < 1) { E.decal('hexsigil', p.clone().add(V(.25, 0, 0)), .7 + 1.3 * eo(k), pl.hot, 1.3 * (1 - k), 1, j, V(1, 0, 0)); E.ring(p.clone().add(V(.2, 0, 0)), .3 + 1.5 * eo(k), pl.main, 1 - k, .06, V(1, 0, 0)) }
        if (age < .3) E.burst(t, h, { n: 5, seed: 140 + j, pos: V(gx(h), .15, 0), dir: V(-1, 1, 0), spread: .7, speed: 4, drag: 3, life: .6, s0: .5, s1: 1.4, col: pl.smoke, kind: 'smoke', frames: 1, a: .7 }) });
      E.trail(1, .999, tt => { const x = lerp(-2.2, -3.4, tt); return { a: V(x + .2, .05, -.25), b: V(x + .2, .05, .25) } }, pl.main, pl.acc, .35 * sm(.7, .9, t) * (1 - sm(1.9, 2.4, t))) }, budget: 'WN5: שבבי משושה, טבעת קטנה, בלי גרייד' };
  // WN6 parry: the blow comes, a sharp upward flick in the 0.2 s window, a white + red burst, the enemy is thrown back,
  // and he answers with a riposte cut
  HITS.WN6 = [[.62, 1], [1.2, 0]];
  MOVES.WN6 = { L: 2.4, cam: [V(-.8, 4.4, 13), V(-.4, 2.6, 0)], pose: t => P0({ pos: V(kf(t, [[0, -2.2], [.9, -2.2], [1.2, -1.1, eo], [2.4, -1.1]]), 0, 0), crouch: kf(t, [[0, .5], [.55, .6], [.65, .25, eo], [1.0, .4], [1.2, .7, eo], [2.4, .4]]), lean: kf(t, [[0, .1], [.62, -.25, eo], [1.0, .2], [1.2, .6, eo], [2, .2]]),
      twist: kf(t, [[0, .1], [.62, -.4, eo], [1.0, .5], [1.2, -.4, eo], [1.8, 0]]), R: [kf(t, [[0, 1.3], [.55, 1.2], [.65, 2.8, eo], [1.0, 2.6], [1.2, 1.2, eo], [2, .8]]), .2, kf(t, [[0, 1.5], [.65, 2.6, eo], [1.0, 2.5], [1.2, 1.1, eo]]), .1, kf(t, [[0, .7], [.55, .7], [.65, -.3, eo], [1.0, .7], [1.2, -1.0, eo]]), 0], bR: kf(t, [[0, -.1], [.62, .3], [1.2, .1]]) }),
    fx(t) { const st = W, pl = PALf(st); const P_ = tt => E.poseHero(MOVES.WN6.pose(tt)); const ep6 = V(1.1, 0, 0);
      const back = sm(.62, .8, t); E.enemy(0, ep6.clone().add(V(1.6 * eo(back), 0, 0)), -Math.PI / 2, kf(t, [[0, 0], [.35, .3], [.6, -.45, E.ei], [.7, .5, eo], [1.4, .2], [2.2, 0]]), Math.sin(t * 34) * .05 * sm(.7, .8, t) * (1 - sm(1.6, 2, t)));
      const pp = V(-.6, 3.3, 0); const age = t - .62;
      if (age > 0 && age < .5) { const k = age / .5; E.ring(pp, .3 + 3.2 * eo(k), pl.core, 1.4 * (1 - k), .05, V(1, 0, 0)); E.ring(pp, .3 + 2.4 * eo(k), pl.main, 1.2 * (1 - k), .12, V(1, 0, 0)); E.sphere(pp, .4 + .8 * eo(k), pl.core, 1 - k, 0, 0, t, 1) }
      E.crunch(t, .62, pp, W, 1, 200, V(1, .5, 0)); sparks(t, .62, pp, W, 22, V(1, .6, 0), 210, 1.2); pring(t, .64, pp, W, 2.8, 24, 1, V(1, 0, 0));
      if (age > 0 && age < .14) { E.post.bri = Math.max(E.post.bri, .2 * (1 - age / .14)); E.post.sat = Math.min(E.post.sat, .3) } if (age > .14 && age < .6) E.post.sat = Math.min(E.post.sat, 1 - .5 * (1 - (age - .14) / .46));
      if (win(t, .55, .75)) swoosh(t, .1, W, P_, 1 - sm(.68, .75, t)); if (win(t, 1.0, 1.32)) swoosh(t, .14, W, P_, sm(1.0, 1.05, t) * (1 - sm(1.22, 1.32, t)), 1.2);
      hit(t, 1.2, ep6.clone().add(V(1.6, 2.5, 0)), W, .9, 220, V(1, .2, 0));
      const sg = sm(.8, .9, t) * (1 - sm(2.0, 2.3, t)); for (let i = 0; i < 3; i++) { const an = t * 5 + i * 2.1; E.P.star.add(ep6.clone().add(V(1.6 + Math.cos(an) * .7 - .4, 4.4, Math.sin(an) * .7)), .5, pl.acc, sg, i * 3); E.addParts(1) } }, budget: 'WN6: טבעת לבנה+אדומה, פלאש קצר, תשובה' };
  // Battle Cry: he slams the sword point-down, throws his arms back and roars: a roar wave on the floor and in the air,
  // enemies flinch, embers rise round him, his blade and armour burn red
  HITS.WCRY = [[.55, 1]];
  MOVES.WCRY = { L: 2.6, cam: [V(-.5, 4, 12.5), V(-1.2, 2.8, 0)], noWind: true, pose: t => { const r = sm(.4, .55, t) * (1 - sm(1.6, 2.2, t));
      return P0({ crouch: kf(t, [[0, .3], [.35, .75], [.55, .35, eo], [2, .4]]), lean: kf(t, [[0, .15], [.35, .55], [.55, -.55, eo], [1.6, -.45], [2.2, .15]]), R: [lerp(.5, 1.6, r), lerp(.3, 1.3, r), lerp(.3, 1.9, r), .2, -.6 * r, 0], L: [lerp(.4, 1.6, r), lerp(.35, 1.3, r), lerp(.6, 1.9, r), .2, -.6 * r, 0], bR: kf(t, [[0, .2], [.35, -1.2], [.55, .3]]) }) },
    fx(t) { const st = W, pl = PALf(st); const age = t - .55; const ep7 = [V(3, 0, -1.6), V(3.6, 0, 1.4)];
      ep7.forEach((p, i) => E.enemy(i, p.clone().add(V(.7 * sm(.6 + i * .05, .8 + i * .05, t), 0, 0)), -Math.PI / 2 - .3 + i * .6, -.4 * sm(.6, .75, t) * (1 - sm(1.4, 2, t)), Math.sin(t * 30 + i) * .05 * sm(.6, .7, t) * (1 - sm(1.3, 1.8, t))));
      if (t > .3 && t < .55) { const tp = tipPos(); E.burst(t, .45, { n: 10, seed: 300, pos: V(tp.x, .15, tp.z), dir: V(0, 1, 0), spread: 1.2, speed: 8, drag: 3, life: .5, s0: .5, s1: 1.4, col: pl.smoke, kind: 'smoke', frames: 1, a: .8 }) }
      const H = V(-2.2, 4.6, 0);
      for (let w = 0; w < 3; w++) { const a2 = age - w * .14; if (a2 < 0 || a2 > .7) continue; const k = a2 / .7; E.ring(V(-2.2, .1, 0), .5 + 7 * eo(k), pl.main, 1.2 * (1 - k), .1); E.ring(H, .4 + 4.5 * eo(k), w % 2 ? pl.hot : pl.main, .9 * (1 - k), .07, V(1, 0, 0)) }
      if (age > 0 && age < .6) { E.post.blur = Math.max(E.post.blur, .05 * (1 - age / .6)); E.post.ctr.copy(E.screenOf(H)); E.post.shake = Math.max(E.post.shake, .2 * (1 - age / .6)); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .2 * (1 - age / .6)) }
      E.crunch(t, .55, V(-2.2, 2.8, 0), W, .8, 310, V(0, 1, 0)); pring(t, .55, V(-2.2, .2, 0), W, 6.5, 36, 1);
      const fury = sm(.55, .8, t); if (fury > 0) { E.hero.weapons[0].glow = 1.5 * fury; E.burst(t, Math.floor(t / .1) * .1, { n: 4, seed: 330 + Math.floor(t / .1), pos: V(-2.2, .5, 0), dir: V(0, 1, 0), spread: .5, speed: 3, drag: 1, grav: 2, life: 1.2, s0: .18, s1: .05, col: pl.main, col2: C('#ff7828'), kind: 'ember', a: 1.4 * fury, delay: .1 });
        E.afterimage(MOVES.WCRY.pose(t), pl.main, .06 * fury * (.7 + .3 * Math.sin(t * 12)), false) } }, budget: 'WCRY: 3 גלי שאגה, גחלים עולות, הילה אדומה' };
  // Skyfall Blade: a crouch, a huge leap, the blade of light grows overhead at the top, he drops onto the target: dust,
  // debris, a ground shock, the heaviest grade
  HITS.WSKY = [[1.25, 1]];
  const skx = t => kf(t, [[0, -5], [.55, -5], [1.0, 0, E.eio], [1.25, 1.2, E.ei]]), sky = t => kf(t, [[0, 0], [.55, 0], [.9, 6.5, eo], [1.0, 6.8], [1.25, 0, E.ei]]);
  MOVES.WSKY = { L: 3.0, cam: [V(-1, 5, 17), V(-1, 3, 0)], camAt: t => { const y = sky(t); return [V(-1 + .5 * skx(t), 5 + y * .8, 17 + y * .6), V(-1 + .5 * skx(t), 3 + y * .9, 0)] },
    pose: t => P0({ pos: V(skx(t), sky(t), 0), crouch: kf(t, [[0, .3], [.5, .95], [.6, .1, eo], [1.15, .2], [1.27, 1.0, eo], [2.3, .6], [3, .35]]), lean: kf(t, [[0, .15], [.5, .6], [.6, -.2], [1.0, -.3], [1.25, .85, eo], [2.3, .5]]),
      pitch: kf(t, [[.55, 0], [1.0, .2], [1.25, -.15]]), R: [kf(t, [[0, .7], [.5, .5], [.7, 3.1, eo], [1.1, 3.1], [1.25, .6, E.ei], [2.3, .7]]), .25, kf(t, [[0, 1.3], [.7, 3.0], [1.1, 3.0], [1.25, .6, E.ei]]), .1, 0, 0], L: [kf(t, [[0, .35], [.7, 2.9], [1.1, 2.9], [1.25, .6]]), .25, kf(t, [[0, .6], [.7, 2.8], [1.25, .6]]), .1, 0, 0], bR: .2,
      liftL: kf(t, [[.55, 0], [.7, .9], [1.15, .7], [1.25, 0]]), liftR: kf(t, [[.55, 0], [.7, .6], [1.15, .5], [1.25, 0]]) }),
    fx(t) { const st = W, pl = PALf(st); const P_ = tt => E.poseHero(MOVES.WSKY.pose(tt)); const ep8 = V(2.4, 0, 0); const gold = C('#ffe9a0');
      E.enemy(0, ep8.clone().add(V(0, -.7 * sm(1.25, 1.35, t), 0)), -Math.PI / 2, -.6 * sm(1.25, 1.4, t), 0, 1 - .3 * sm(1.25, 1.35, t));
      if (t > .45 && t < .6) E.burst(t, .55, { n: 14, seed: 400, pos: V(-5, .2, 0), dir: V(0, 1, 0), spread: 1.4, hemi: true, speed: 7, drag: 3, life: .8, s0: .6, s1: 1.8, col: pl.smoke, kind: 'smoke', frames: 1, a: .8 });
      if (win(t, .55, 1.3)) { for (let i = 1; i < 6; i++) { const tt = t - i * .04; if (tt < .55) break; E.afterimage(MOVES.WSKY.pose(tt), pl.main, .09 * (1 - i / 6), false) } P_(t) }
      // the blade of light: a long beam along the sword, gold-white core in a red body, growing at the top of the leap
      const bl = sm(.75, .95, t) * (1 - sm(1.3, 1.5, t)); if (bl > 0) { const m = midPos(), p = tipPos(); const d = p.clone().sub(m).normalize(); const L = 1 + 3.5 * bl; E.beam(m, p.clone().addScaledVector(d, L), .9 * bl, pl.main, 1.1 * bl, t); E.beam(m, p.clone().addScaledVector(d, L), .3 * bl, gold, 1.5 * bl, t); E.P.glow.add(p.clone().addScaledVector(d, L * .5), 2.5 * bl, gold, .4 * bl); E.addParts(1) }
      if (win(t, 1.05, 1.35)) swoosh(t, .16, W, P_, sm(1.05, 1.1, t) * (1 - sm(1.25, 1.35, t)), 2);
      const g = V(1.6, .05, 0); hit(t, 1.25, g.clone().add(V(.4, 1.6, 0)), W, 1.5, 420, V(0, 1, 0));
      pring(t, 1.25, g.clone().setY(.2), W, 7, 40, 1); pring(t, 1.33, g.clone().setY(.2), W, 4.5, 28, 2);
      const ga = t - 1.25; if (ga > 0) { E.decal('crack', g, 4.2, pl.main, sm(1.25, 1.3, t) * (1 - sm(2.4, 3, t)), 1, .7); E.rockBurst(t, 1.26, { n: 14, seed: 430, pos: g.clone().add(V(0, .3, 0)), speed: 7, up: 8, size: .35, life: 1.4, glow: pl.main });
        E.burst(t, 1.25, { n: 22, seed: 440, pos: g.clone().add(V(0, .3, 0)), dir: V(0, 1, 0), spread: 1.5, hemi: true, speed: 10, drag: 3, life: 1.1, s0: 1, s1: 2.6, col: pl.smoke, kind: 'smoke', frames: 1, a: .8 });
        const k = clamp(ga / .5); if (k < 1) { E.ring(g, .5 + 8 * eo(k), pl.hot, .8 * (1 - k), .08); E.sphere(g, .5 + 3.5 * eo(k), pl.main, .7 * (1 - k), 1, 0, t, .35) }
        if (ga < .5) { E.post.shake = Math.max(E.post.shake, .35 * (1 - ga / .5)); E.post.con = Math.max(E.post.con, 1 + .4 * (1 - ga / .5)); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .25 * (1 - ga / .5)) } } }, budget: 'WSKY: להב אור, נחיתה: אבק, סלעים, גל הלם, הגרייד הכבד ביותר' };
  INFO.push({ id: 'WB', name: 'מתקפה רגילה (קומבו)', kit: 'Combo: Three', desc: 'שלוש מכות חרב ברצף, השלישית מכה גדולה מלמעלה. שלוש דרכים:', v: {
    A: ['סהרוני סערה', 'כל מכה משאירה סהר אדום-תכלת באוויר. במכה השלישית שלושתם עפים קדימה כגל אחד דרך האויב.'],
    B: ['להב רעם', 'החרב מתמלאת ברקים. כל מכה מורידה ברק מהשמיים על האויב, והמכה השלישית מורידה עמוד סערה לאדמה.'],
    C: ['שובר אדמה', 'מכות כבדות עם צלליות שחורות. המכה השלישית מבקעת את האדמה ולוחות סלע שחורים פורצים עד האויב.'] } });
  for (const [id, name, kit, desc] of [['WN1', 'קומבו (WN1)', 'Combo: Three', 'שלושה חתכים, כל אחד עם צעד קדימה, והשלישי בקפיצה מלמעלה.'], ['WN3', 'סיבוב (WN3)', 'Charge: Spin', 'החרב נגררת ומתיזה ניצוצות, הוא מתכווץ ומסתובב פעמיים, האויבים מסביב עפים.'],
    ['WN4', 'זינוק (WN4)', 'Special: Lunge', 'מתכווץ לאחור, זינוק דרך האויב עם צלליות וקרן, והחלקה ארוכה לעצירה.'], ['WN5', 'הגנה (WN5)', 'Guard: Partial', 'החרב לרוחב הגוף, שתי מכות נחסמות וכל אחת דוחפת אותו אחורה בהחלקה.'],
    ['WN6', 'הדיפה (WN6)', 'Parry', 'הנפה מהירה למעלה ברגע הנכון, פיצוץ לבן-אדום, האויב נזרק אחורה ויש מכת תשובה.'], ['WCRY', 'זעקת קרב', 'Battle Cry (רמה 15)', 'נועץ את החרב, פורש ידיים ושואג. גלי שאגה, אויבים נרתעים, גחלים עולות.'],
    ['WSKY', 'להב השמיים', 'Skyfall Blade (רמה 30)', 'קפיצה ענקית, להב של אור גדל למעלה, ונחיתה על האויב עם הלם, סלעים ואבק.']]) INFO.push({ id, name, kit, desc, v: { A: ['WN (נבחר)', desc] } });
}
const STYLES = { A: ['סהרוני סערה', 'סהרונים שנשארים באוויר ועפים כגל.'], B: ['להב רעם', 'ברקים מהשמיים ועמוד סערה.'], C: ['שובר אדמה', 'בקע באדמה ולוחות סלע.'] };
export default { key: 'warrior', he: 'הלוחם', weapons: [{ key: 'sword', scale: 1 }], placeWeapons, idlePose, aura, windup, pals, ways, defaultWay: 'storm', MOVES, HITS, INFO, STYLES, setup, glowCell: 3 };
