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
  setup0(api); const { V, kf, eo, sm, clamp, lerp, win, rng, TAU } = E;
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
  INFO.push({ id: 'WB', name: 'מתקפה רגילה (קומבו)', kit: 'Combo: Three', desc: 'שלוש מכות חרב ברצף, השלישית מכה גדולה מלמעלה. שלוש דרכים:', v: {
    A: ['סהרוני סערה', 'כל מכה משאירה סהר אדום-תכלת באוויר. במכה השלישית שלושתם עפים קדימה כגל אחד דרך האויב.'],
    B: ['להב רעם', 'החרב מתמלאת ברקים. כל מכה מורידה ברק מהשמיים על האויב, והמכה השלישית מורידה עמוד סערה לאדמה.'],
    C: ['שובר אדמה', 'מכות כבדות עם צלליות שחורות. המכה השלישית מבקעת את האדמה ולוחות סלע שחורים פורצים עד האויב.'] } });
}
const STYLES = { A: ['סהרוני סערה', 'סהרונים שנשארים באוויר ועפים כגל.'], B: ['להב רעם', 'ברקים מהשמיים ועמוד סערה.'], C: ['שובר אדמה', 'בקע באדמה ולוחות סלע.'] };
export default { key: 'warrior', he: 'הלוחם', weapons: [{ key: 'sword', scale: 1 }], placeWeapons, idlePose, aura, windup, pals, ways, defaultWay: 'storm', MOVES, HITS, INFO, STYLES, setup, glowCell: 3 };
