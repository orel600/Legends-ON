// MAGE: crystal staff (right hand), moves from MageKitConfig (Staff Shock, Fire+Cold Wall, Cold Burst, Collapse, Blink)
// + ClassSkillConfig (Arcane Missiles, Gravity Well, Meteor). Class colour: cold white + black (default set "frost"; purple stays the Tank's).
// Styles: A arcane geometry, B abyss rift, C starfire. All 5 Roblox systems in every effect.
let E;
const ways = {
  frost: { he: 'אור קר: שחור-לבן', main: '#dff3ff', hot: '#ffffff', core: '#ffffff', acc: '#8fe6ff', rim: ['#ffffff', '#9fdcff'], cells: ['#16181e', '#5a6070', '#d8e2f0', '#ffffff', '#262c38'], glow: '#eaf6ff', note: 'אור קר: קליפה שחורה, לוחות לבנים-כסופים וזוהר לבן קר. הצבע של המכשף.' },
  amethyst: { he: 'אמטיסט: שחור-סגול', main: '#9a2bff', hot: '#e070ff', core: '#ffffff', acc: '#ff3ad0', rim: ['#9a2bff', '#ff3ad0'], cells: ['#1c1724', '#4c4658', '#8a2bff', '#f0a0ff', '#2a1040'], glow: '#c060ff', note: 'אמטיסט: קליפה שחורה, לוחות סגולים ופסי זוהר ורוד-סגול. המכות נהיות סגולות.' },
  astral: { he: 'אסטרלי: שחור-כחול', main: '#1f4bff', hot: '#6b9bff', core: '#ffffff', acc: '#4de8ff', rim: ['#1f4bff', '#4de8ff'], cells: ['#15171f', '#4a4f5e', '#2a50e0', '#8fe8ff', '#0d1a4a'], glow: '#4de8ff', note: 'אסטרלי: קליפה שחורה, לוחות כחולים ופסי תכלת. המכות נהיות כחולות.' },
  eclipse: { he: 'ליקוי: שחור-אדום', main: '#ff1a2e', hot: '#ff5a8a', core: '#ffffff', acc: '#8a2bff', rim: ['#ff1a2e', '#8a2bff'], cells: ['#140e12', '#3e3a44', '#b0001a', '#ff3a5a', '#2a0610'], glow: '#ff2a4a', note: 'ליקוי: קליפה שחורה, לוחות אדומים וזוהר אדום. המכות נהיות אדומות.' },
};
function pals(way) {
  const w = ways[way], C = E.C;
  const base = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04060a'), smoke: C('#06080e'), tint: C(w.main) };
  return { A: { ...base }, B: { ...base, hot: C(w.hot), core: C(w.hot) }, C: { ...base, main: C(w.hot), hot: C(w.core), acc: C(w.main) }, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) };
}
const mg = { orb: null };
function placeWeapons(o) {
  const { V } = E; const R = E.hand(1), f = E.heroFwd();
  let dir = o.staffDir ? o.staffDir.clone().applyQuaternion(E.hero.root.quaternion) : V(0, 1, 0).lerp(R.fa, .25).normalize();
  E.placeWeapon(0, R.grip.clone().addScaledVector(dir, -.15), dir, f);
  mg.orb = E.wpt(0, 0, 1.85, 0);
}
const face = Math.PI / 2; let MH;
// cast pose: staff arm forward, the staff tilted toward `point` (0 up .. 1 straight at the target), off hand open
function castPose(t, o = {}) {
  const p = o.point ?? 0, up = o.raise ?? 0, oh = o.offhand ?? .6;
  const staffDir = E.V(0, Math.cos(p * 1.35) + up * .3, Math.sin(p * 1.35)).normalize();
  return { pos: (o.pos || MH).clone(), yaw: o.yaw ?? face, crouch: o.crouch ?? .12, lean: o.lean ?? .04, twist: o.twist ?? 0, staffDir,
    R: [Math.PI / 2 * (.45 + p * .55) + up * 1.2, .3 - p * .15, Math.PI / 2 * (.5 + p * .6) + up * 1.4, .1], L: [oh * 1.5 + up * 1.4, .35, oh * 1.6 + up * 1.4, .2], liftR: o.liftR, liftL: o.liftL, pitch: o.pitch, spinRoll: o.spinRoll };
}
function idlePose(t) { const br = Math.sin(t * 2.2); return castPose(t, { pos: E.V(0, 0, 0), yaw: 0, point: .1, offhand: .35 + .05 * br, crouch: .1 + .03 * br }) }
const PALf = st => E.PAL[st];
const kindOf = st => st === 'A' ? 'shard' : st === 'B' ? 'wisp' : 'ember';
// spell projectile/bolt head with the style's look
function orbHead(t, p, st, s = 1, seed = 1) {
  const { V, P } = E; const pl = PALf(st);
  E.sphere(p, .32 * s, pl.main, 1, 1, st === 'A' ? 1 : 0, t, 1); P.glow.add(p, 1.6 * s, pl.main, .55); E.addParts(1);
  if (st === 'A') { for (let i = 0; i < 3; i++) { const an = t * 9 + i * 2.1; P.shard.add(p.clone().add(V(Math.cos(an) * .5 * s, Math.sin(an * 1.3) * .3 * s, Math.sin(an) * .5 * s)), .32 * s, i ? pl.main : pl.core, 1, i * 5, an) } E.addParts(3) }
  else if (st === 'B') { P.wisp.add(p, 1.3 * s, pl.hot, .9, Math.floor(t * 24) % 16, t * 3); P.ink.add(p, 1 * s, pl.dark, .8, Math.floor(t * 20) % 16, -t * 2); E.addParts(2) }
  else { P.flash.add(p, 1.1 * s, pl.hot, .55, Math.floor(t * 30) % 6); P.ember.add(p, .6 * s, pl.core, 1); E.addParts(2) }
}
function boltTrail(t, len, at, st, a = 1) { const pl = PALf(st); E.trail(t, len, tt => { const p = at(tt); return { a: p.clone().add(E.V(0, .22, 0)), b: p.clone().add(E.V(0, -.22, 0)) } }, pl.hot, pl.main, a); if (st === 'C') E.trail(t, len * 1.5, tt => { const p = at(tt); return { a: p.clone().add(E.V(0, 0, .25)), b: p.clone().add(E.V(0, 0, -.25)) } }, pl.core, pl.main, a * .6) }
// spell impact
function blast(t, t0, pos, st, pw = 1, seed = 1, o = {}) {
  const { V, C, ring, burst, beam, sphere, decal, pillar, clamp, eo, lerp, sm, rng, P, TAU } = E; const pl = PALf(st), age = t - t0, R = (o.radius || 3) * pw, pn = Math.min(pw, 1);
  if (st === 'B' && age > -.3 && age < 0) { const k = (age + .3) / .3; ring(V(pos.x, .07, pos.z), lerp(R, .2, eo(k)), pl.hot, k, .1); burst(t, t0 - .3, { n: 10, seed: seed + 3, pos, inward: R, speed: 0, life: .32, s0: 1.2 * pw, s1: .3, col: pl.hot, kind: 'wisp', frames: 1, a: .9, fadeAt: .9 }); E.post.blur = Math.max(E.post.blur, .04 * k); E.post.ctr.copy(E.screenOf(pos)) }
  if (age < 0) return; const fl = Math.exp(-age * 9);
  E.crunch(t, t0, pos, st, pw, seed, o.normal);
  burst(t, t0, { n: 1, seed, pos, speed: 0, life: .3, s0: 1.8 * pw, s1: 3 * pw, col: pl.main, kind: 'flash', frames: 1, a: .6 });
  const k1 = clamp(age / .45); if (k1 < 1) ring(V(pos.x, .06, pos.z), lerp(.4, R * 1.3, eo(k1)), pl.hot, 1.3 * (1 - k1), .1);
  const k2 = clamp((age - .05) / .6); if (k2 > 0 && k2 < 1) ring(V(pos.x, .08, pos.z), lerp(.3, R * 1.6, eo(k2)), pl.main, .8 * (1 - k2), .2);
  const sk = clamp(age / .4); if (sk < 1) sphere(pos, lerp(.3, R * .6, eo(sk)), pl.main, (1 - sk) * 1.2, st === 'B' ? .6 * (1 - sk) : 0, st === 'A' ? 1 : 0, t, .8);
  burst(t, t0, { n: Math.round(8 * pn), seed: seed + 7, pos: V(pos.x, .4, pos.z), speed: 3 * pw, spread: .9, hemi: true, drag: 3, grav: .6, life: 1.2, s0: 1.2 * pw, s1: 3 * pw, col: pl.smoke, kind: 'smoke', frames: 1, a: .7, fadeAt: .3 });
  E.post.bloom = Math.max(E.post.bloom, .9 + .45 * pw * fl);
  if (st === 'A') { // arcane geometry: hex sigil stamps, crystal lattice shards orbit out, a thin light pillar
    decal('hexsigil', V(pos.x, .03, pos.z), R * lerp(1.3, .9, eo(clamp(age / .2))), pl.main, (1.2 - .4 * clamp(age / .2)) * (1 - sm(1, 2, age)), 1, age * .8 + seed);
    burst(t, t0, { n: Math.round(14 * pn), seed: seed + 11, pos, speed: 7 * pw, drag: 2.5, life: .9, s0: .5, s1: .15, col: pl.core, col2: pl.main, kind: 'shard', a: 1.3, spin: 5 });
    const kp = clamp((age - .03) / .7); if (kp > 0 && kp < 1) { pillar(V(pos.x, 0, pos.z), .5 * pw, 7 * pw * eo(clamp(kp * 3)), pl.main, (1 - kp) * .6); pillar(V(pos.x, 0, pos.z), .15 * pw, 9 * pw * eo(clamp(kp * 3)), pl.core, (1 - kp) * .5) }
    if (age < 1.2) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU + age * 2.5, rr = R * .7 * eo(clamp(age * 3)); P.shard.add(pos.clone().add(V(Math.cos(an) * rr, .6 + age * .6, Math.sin(an) * rr)), .55, i % 2 ? pl.core : pl.main, 1 - age / 1.2, i * 2, an); E.addParts(1) }
    E.post.con = Math.max(E.post.con, 1 + .2 * fl);
  } else if (st === 'B') { // abyss rift: black hole core, tendrils lash out, ink smoke, colour drained
    const kc = clamp(age / .55); if (kc < 1) sphere(pos, lerp(.9, .1, kc) * pw * 1.4, pl.dark, 1, 1, 0, t);
    burst(t, t0, { n: Math.round(10 * pn), seed: seed + 11, pos, speed: 6 * pw, drag: 2.5, life: .9, s0: 1.4, s1: .5, col: pl.hot, col2: pl.main, kind: 'wisp', frames: 1, a: 1, spin: 4 });
    burst(t, t0, { n: Math.round(8 * pn), seed: seed + 12, pos, speed: 5 * pw, drag: 2.5, life: 1.1, s0: 1.2, s1: 2.6, col: pl.dark, kind: 'ink', frames: 1, a: .9 });
    if (age < .7) { const r = rng(seed + 41); for (let i = 0; i < 5; i++) { const an = r() * TAU, d = R * (.6 + .6 * r()); beam(pos, pos.clone().add(V(Math.cos(an) * d, .3 + r() * 2.2, Math.sin(an) * d)), .5, pl.hot, (1 - age / .7) * (Math.sin(age * 60 + i * 2) > -.3 ? 1 : .2), t + i, 1) } }
    decal('crack', V(pos.x, .03, pos.z), R * .8, pl.main, .9 * (1 - sm(1, 2, age)), clamp(age / .2), seed);
    E.post.sat = Math.min(E.post.sat, .4 + .6 * (1 - fl)); E.post.tint.copy(pl.tint); E.post.tintAmt = Math.max(E.post.tintAmt, .25 * fl); E.post.blur = Math.max(E.post.blur, .05 * fl); E.post.ctr.copy(E.screenOf(pos));
  } else { // starfire: violet-white flame column, comet sparks, burning ground that stays
    burst(t, t0, { n: Math.round(16 * pn), seed: seed + 11, pos, dir: V(0, 1, 0), spread: .9, speed: 9 * pw, drag: 2, grav: -6, life: .9, s0: .35, s1: .1, col: pl.core, col2: pl.main, kind: 'ember', a: 1.5, stretch: 3 });
    burst(t, t0, { n: Math.round(10 * pn), seed: seed + 12, pos: V(pos.x, .3, pos.z), dir: V(0, 1, 0), spread: .45, speed: 4 * pw, drag: 1, life: .8, s0: 1.4 * pw, s1: .5, col: pl.hot, col2: pl.main, kind: 'flash', frames: 1, a: .7 });
    burst(t, t0 + .15, { n: Math.round(8 * pn), seed: seed + 13, pos: V(pos.x, .2, pos.z), speed: R * .5, spread: .9, hemi: true, drag: 1.5, grav: 2, life: 1.6, s0: .5, s1: .2, col: pl.hot, col2: pl.main, kind: 'flash', frames: 1, a: .5, delay: .6 });
    decal('starsigil', V(pos.x, .03, pos.z), R * .9, pl.main, (1 - sm(1.2, 2.2, age)) * sm(0, .12, age), 1, -age * .5);
    E.post.tint.copy(pl.tint); E.post.tintAmt = Math.max(E.post.tintAmt, .2 * fl); E.post.con = Math.max(E.post.con, 1 + .15 * fl);
  }
}
function aura(t, st) {
  const { V, P } = E; const pl = PALf(st); const p = mg.orb; if (!p) return; E.hero.weapons[0].glow = .5 + .2 * Math.sin(t * 5);
  P.glow.add(p, 1.3 + .2 * Math.sin(t * 7), pl.main, .5); E.addParts(1);
  if (st === 'A') { for (let i = 0; i < 3; i++) { const an = t * 2.5 + i * 2.1; P.shard.add(p.clone().add(V(Math.cos(an) * .55, Math.sin(t * 2 + i) * .2, Math.sin(an) * .55)), .28, i ? pl.main : pl.core, .9, i * 5, an) } E.addParts(3) }
  else if (st === 'B') { P.wisp.add(p, 1.1, pl.hot, .8, Math.floor(t * 20) % 16, t); P.ink.add(p.clone().add(V(0, .2, 0)), .7, pl.dark, .6, Math.floor(t * 16) % 16, -t); E.addParts(2) }
  else { E.burst(t, Math.floor(t / .5) * .5, { n: 3, seed: 900 + Math.floor(t / .5) * 7, pos: p, dir: V(0, 1, 0), spread: .5, speed: 1.2, grav: 1.5, life: .5, s0: .2, s1: .05, col: pl.core, col2: pl.main, kind: 'ember', a: 1, floor: false }) }
}
function windup(t, st, wind) {
  const { V, P, rng, TAU } = E; const pl = PALf(st); const p = mg.orb; if (!p) return; E.hero.weapons[0].glow += 3 * wind;
  P.glow.add(p, .6 + 1.4 * wind, pl.main, .25 * wind); E.sphere(p, .2 + .5 * wind, pl.main, wind, 1, st === 'A' ? 1 : 0, t, 1); E.addParts(1);
  const r = rng(71); for (let j = 0; j < 6; j++) { const an = r() * TAU, el = r() * 2 - 1, d = 1.6 * (1 - ((t * 3 + j / 6) % 1)); P[kindOf(st)].add(p.clone().add(V(Math.cos(an) * d, el * d, Math.sin(an) * d)), st === 'B' ? .6 : .25, j % 2 ? pl.core : pl.main, wind, j * 2, an); E.addParts(1) }
}
const MOVES = {}, HITS = {};
function setup(api) {
  E = api; const { V, kf, eo, ei, win, sm, clamp, lerp, TAU } = E; MH = V(-4, 0, 0);
  const CAM = [V(.2, 4.6, 15), V(.4, 2.3, 0)];
  // MG1 staff shock: two instant 90-degree cones in front (range 10)
  HITS.MG1 = [[.36, 0], [.86, 1]];
  MOVES.MG1 = { L: 2.3, cam: [V(-1.5, 7.5, 14), V(.6, 1.5, 0)], pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.22, -.2], [.34, 1, eo], [.6, .5], [.72, -.3], [.84, 1.05, eo], [1.6, .9], [2.1, .2]]), offhand: kf(t, [[0, .6], [.34, 1.1], [.6, .7], [.84, 1.2], [2, .6]]), lean: kf(t, [[0, .05], [.34, .2], [.6, 0], [.84, .3], [1.8, .05]]), crouch: .15, twist: kf(t, [[0, 0], [.22, .3], [.34, -.2, eo], [.72, .35], [.84, -.25, eo], [1.6, 0]]) }) },
    fx(t, st) {
      const pl = PALf(st); const ens = [V(1.8, 0, -1.6), V(2.4, 0, 1.2), V(4.4, 0, -.2)];
      ens.forEach((p, i) => E.enemy(i, p, -Math.PI / 2, 0, -kf(t, [[.36, 0], [.45, .2, eo], [.7, 0], [.86, 0], [.98, .4, eo], [1.6, .05]]) * (i === 2 ? .6 : 1)));
      HITS.MG1.forEach(([h, b], j) => { const age = t - h; if (age < 0 || age > .9) return; const o = MH.clone().add(V(1, 1.6, 0)); const k = clamp(age / .25);
        for (let i = -3; i <= 3; i++) { const an = i / 3 * Math.PI / 4, d = 10 * eo(k) * (b ? 1 : .8); const e = o.clone().add(V(Math.cos(an) * d, -1.2 * eo(k), Math.sin(an) * d)); E.beam(o, e, b ? .6 : .4, i % 2 ? pl.main : pl.hot, (1 - age / .9) * (st === 'B' ? (Math.sin(age * 70 + i) > 0 ? 1 : .3) : 1), t + i, st === 'C' ? 0 : 1) }
        for (let r = 0; r < 3; r++) { const kk = clamp((age - r * .05) / .4); if (kk > 0 && kk < 1) for (let s = -1; s <= 1; s += 2) E.ring(V(o.x, .06, o.z), lerp(1, 9 * (b ? 1 : .8), eo(kk)), pl.main, (1 - kk) * .5, .06) }
        E.burst(t, h, { n: b ? 14 : 9, seed: 100 + j, pos: o, dir: V(1, -.1, 0), spread: .8, speed: 12, drag: 3, life: .5, s0: .4, s1: .1, col: pl.core, col2: pl.main, kind: kindOf(st), frames: st === 'B' ? 1 : 0, a: 1.3, stretch: st === 'C' ? 3 : 1 });
        ens.forEach((p, i) => { if (!b && i === 2) return; const hp = p.clone().add(V(-.3, 2.4, 0)); E.crunch(t, h + .03, hp, st, b ? .8 : .5, 110 + i + j * 5, V(-1, 0, 0)); E.burst(t, h + .03, { n: 1, seed: 120 + i, pos: hp, speed: 0, life: .2, s0: 1.2, s1: 2.2, col: pl.hot, kind: 'flash', frames: 1, a: .7 }) });
        if (b) blast(t, h, V(2.6, .3, 0), st, .8, 130, { radius: 3.5 }) });
    }, budget: 'שיא ~40 חלקיקים במכה השנייה, 7 קרניים במניפה, decal אחד' };
  // MG2 fire + cold wall: charge 1 s, the wall rises 12 long; an enemy walks into it (entry hit + stagger)
  HITS.MG2 = [[1.08, 1], [2.05, 0]];
  MOVES.MG2 = { L: 3.2, cam: [V(-4, 6.5, 15), V(1, 2, 0)], pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.2, .6], [1, .7], [1.08, 0, eo], [2.6, 0]]), point: kf(t, [[0, .2], [1, .3], [1.08, 1, eo], [2.4, .8], [3, .2]]), offhand: kf(t, [[0, .5], [1, 1.3], [1.08, .9]]), crouch: kf(t, [[0, .1], [1, .25], [1.08, .1, eo]]) }) },
    fx(t, st) {
      const pl = PALf(st); const W0 = V(2.4, 0, 0); const up = sm(1.08, 1.35, t), down = 1 - sm(2.7, 3.1, t);
      const ex = lerp(6.5, 3.1, sm(1.4, 2.05, t)) + (t > 2.05 ? kf(t, [[2.05, 0], [2.3, .9, eo]]) : 0); E.enemy(0, V(ex, 0, -.5), -Math.PI / 2, 0, t > 2.05 ? -kf(t, [[2.05, 0], [2.2, .35, eo], [2.8, .1]]) : 0);
      if (t < 1.08) { const k = sm(.1, 1.0, t); E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'crack' : 'starsigil', V(W0.x, .04, W0.z), 2 + 4 * k, pl.main, k * .8, k, t * .6); for (let i = 0; i < 7; i++) { const z = (i / 6 - .5) * 12; E.P.glow.add(V(W0.x, .2, z), .8 * k, pl.main, .5 * k * (Math.sin(t * 12 + i) * .3 + .7)); E.addParts(1) } }
      if (t >= 1.08) { const h = 6 * eo(up) * down;
        for (let i = 0; i < 9; i++) { const z = (i / 8 - .5) * 12; const fire = i < 5; const col = fire ? pl.main : pl.hot;
          E.beam(V(W0.x, 0, z), V(W0.x, h * (.8 + .2 * Math.sin(t * 9 + i)), z), 1.6, col, .8 * down, t + i, st === 'C' ? 1 : 0);
          if (st === 'A') { E.P.shard.add(V(W0.x, h * ((t * .6 + i * .37) % 1), z), .7, fire ? pl.main : pl.core, down, i * 3, t); E.thorn(V(W0.x, 0, z + .3), V(0, 1, 0), h * .5 * (fire ? .6 : 1)) }
          else if (st === 'B') { E.P.ink.add(V(W0.x, h * .5, z), 2.4, pl.dark, .7 * down, Math.floor(t * 12 + i) % 16, i); E.P.wisp.add(V(W0.x, h * ((t * .8 + i * .29) % 1), z), 1, pl.hot, down, Math.floor(t * 20) % 16, i) }
          else { E.burst(t, Math.floor(t / .25) * .25, { n: 2, seed: i * 31 + Math.floor(t / .25), pos: V(W0.x, .3, z), dir: V(0, 1, 0), spread: .3, speed: 4, grav: 2, life: .7, s0: 1, s1: .3, col: fire ? pl.hot : pl.core, col2: pl.main, kind: 'flash', frames: 1, a: .6 * down }) } E.addParts(2) }
        E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'crack' : 'starsigil', V(W0.x, .04, 0), 6.5, pl.main, .7 * down, 1, t * .3);
        E.ring(V(W0.x, .06, 0), 6.4 * eo(up), pl.hot, (1 - up) * 1.2 + .2 * down, .05); }
      blast(t, 1.08, V(W0.x, .5, 0), st, .9, 210, { radius: 4 });
      if (t > 2.05) { const hp = V(3.1, 2.5, -.5); E.crunch(t, 2.05, hp, st, .9, 220, V(1, 0, 0)); E.burst(t, 2.05, { n: 10, seed: 221, pos: hp, dir: V(1, .3, 0), spread: .8, speed: 7, drag: 3, life: .6, s0: .4, s1: .1, col: pl.core, col2: pl.main, kind: kindOf(st), frames: st === 'B' ? 1 : 0, a: 1.3 }); if (t < 3) { E.P.star.add(V(3.6, 4.6, -.5), .8, pl.core, 1 - sm(2.6, 3, t), Math.floor(t * 16) % 16); E.addParts(1) } }
    }, budget: 'שיא ~45 חלקיקים, 9 קרני קיר, decal אחד. הקיר חי 6 שניות במשחק' };
  // MG3 cold burst: a slowing blast on an area at range (radius 10), freezes the enemies in it
  HITS.MG3 = [[.62, 1]];
  MOVES.MG3 = { L: 2.6, cam: [V(-.5, 7, 16), V(2, 1.6, 0)], pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.38, -.3], [.6, 1.05, eo], [1.8, .8], [2.4, .2]]), offhand: kf(t, [[0, .5], [.6, 1.2], [2, .5]]), lean: kf(t, [[0, 0], [.6, .25], [1.6, .05]]), crouch: .2 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.4, 0, 0); const ens = [V(3.8, 0, -2), V(4.8, 0, 1.2), V(6.2, 0, -.6)];
      const fr = sm(.65, .8, t) * (1 - sm(2.1, 2.5, t)); ens.forEach((p, i) => E.enemy(i, p, -Math.PI / 2, 0, -kf(t, [[.62, 0], [.7, .15, eo], [.9, .1]]) + (t > .8 ? Math.sin(t * 3) * .02 : 0)));
      const at = tt => { const k = clamp((tt - .38) / .24); const p = mg.orb.clone().lerp(C0.clone().add(V(0, 1.5, 0)), eo(k)); p.y += Math.sin(Math.PI * k) * 2.5; return p };
      if (win(t, .38, .62)) { orbHead(t, at(t), st, 1.1); boltTrail(t, .14, at, st) }
      blast(t, .62, C0.clone().add(V(0, .6, 0)), st, 1.6, 300, { radius: 4.2 });
      ens.forEach((p, i) => { if (fr <= 0) return; const c = p.clone().add(V(0, 2, 0));
        if (st === 'A') { E.sphere(c, 2.1, pl.main, fr * .6, 0, 1, t, 1.3); const r = E.rng(310 + i); for (let j = 0; j < 5; j++) { const d = V(r() - .5, r() * .5 + .5, r() - .5).normalize(); E.thorn(p.clone().add(V((r() - .5) * 1.6, 0, (r() - .5) * 1.6)), d, (1 + r()) * fr) } }
        else if (st === 'B') { E.sphere(c, 2, pl.dark, fr * .8, 1, 0, t, 1.3); E.P.wisp.add(c, 3, pl.hot, fr * .8, Math.floor(t * 18) % 16, t + i); E.addParts(1) }
        else { E.sphere(c, 2, pl.hot, fr * .5, 0, 0, t, 1.3); E.burst(t, Math.floor(t / .3) * .3, { n: 3, seed: 330 + i + Math.floor(t / .3), pos: c, speed: 1.5, life: .6, s0: .25, s1: .05, col: pl.core, kind: 'ember', a: fr }) }
        E.P.star.add(c.clone().add(V(0, 2.4, 0)), .7, pl.core, fr * (.6 + .4 * Math.sin(t * 9 + i)), 7); E.addParts(1) });
      E.post.sat = Math.min(E.post.sat, 1 - .2 * fr);
    }, budget: 'שיא ~45 חלקיקים, 3 כיפות קיפאון, decal אחד' };
  // MG4 collapse: hold, then a ring centred on the mage: direct hit on the nearest, area on the rest, push and stagger
  HITS.MG4 = [[1.3, 1]];
  MOVES.MG4 = { L: 3.2, cam: [V(-1, 7.5, 16), V(-1.6, 1.8, 0)], pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.3, .9], [1.2, 1.1], [1.3, -.2, eo], [2.4, -.1], [3, 0]]), point: kf(t, [[0, .1], [1.2, 0], [1.3, .3, eo], [3, .1]]), offhand: kf(t, [[0, .5], [1.2, 1.4], [1.3, .3, eo], [3, .5]]), crouch: kf(t, [[0, .1], [1.2, .05], [1.3, .7, eo], [2.2, .6], [3, .1]]), lean: kf(t, [[0, .02], [1.2, -.1], [1.3, .35, eo], [2.3, .3], [3, .04]]), pos: MH.clone().add(V(0, kf(t, [[0, 0], [1.1, .6], [1.25, .7], [1.3, 0, eo]]), 0)) }) },
    fx(t, st) {
      const pl = PALf(st); const c = MH.clone(); const ens = [V(-1.6, 0, .4), V(-6.4, 0, 2.6), V(-1.2, 0, -3.4), V(-7, 0, -2.4)];
      const push = t > 1.3 ? kf(t, [[1.3, 0], [1.7, 2.6, eo]]) : 0;
      ens.slice(0, 3).forEach((p, i) => { const d = p.clone().sub(c).setY(0).normalize(); E.enemy(i, p.clone().addScaledVector(d, push * (i ? .7 : 1)), Math.atan2(-d.x, -d.z), t > 1.3 ? -kf(t, [[1.3, 0], [1.5, .5, eo], [2.6, .2]]) : 0) });
      // charge: a sphere gathers around her, glyph circle draws in, everything is sucked in
      if (t < 1.3) { const k = sm(.1, 1.25, t); E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'crack' : 'starsigil', V(c.x, .04, c.z), 2 + 4 * k, pl.main, k, k, t * 1.4); E.ring(V(c.x, .06, c.z), lerp(7, 1.2, k), pl.hot, k, .06);
        E.sphere(c.clone().add(V(0, 2.6, 0)), 3.4 - 1.2 * k, pl.main, k * .7, st === 'B' ? .5 * k : 0, st === 'A' ? 1 : 0, t, 1); E.burst(t, .1, { n: 18, seed: 401, pos: c.clone().add(V(0, 2.5, 0)), inward: 5, speed: 0, life: .5, s0: .9, s1: .2, col: pl.hot, kind: kindOf(st), frames: st === 'B' ? 1 : 0, a: k, delay: 1 }); E.post.sat = Math.min(E.post.sat, 1 - .35 * k); E.post.ca = Math.max(E.post.ca, .25 * k) }
      blast(t, 1.3, c.clone().add(V(0, .5, 0)), st, 1.9, 410, { radius: 3.6 });
      const ak = clamp((t - 1.3) / .6); if (ak > 0 && ak < 1) { for (let i = 0; i < 2; i++) E.ring(V(c.x, .5 + i * 1.2, c.z), lerp(1, 8.5, eo(ak)), i ? pl.main : pl.hot, (1 - ak) * 1.4, .1); E.sphere(c.clone().add(V(0, 1.5, 0)), lerp(1, 8, eo(ak)), pl.main, (1 - ak) * .8, 0, st === 'A' ? 1 : 0, t, .4) }
      const hp = ens[0].clone().add(V(-.2, 2.6, 0)); E.crunch(t, 1.36, hp, st, 1.1, 420); E.burst(t, 1.36, { n: 1, seed: 421, pos: hp, speed: 0, life: .3, s0: 2, s1: 3.2, col: pl.core, kind: 'flash', frames: 1, a: .8 });
      if (t > 1.4) ens.slice(0, 3).forEach((p, i) => { const a = 1 - sm(2.6, 3.1, t); for (let j = 0; j < 3; j++) { const an = t * 5 + j * 2.1; E.P.star.add(p.clone().add(V(Math.cos(an) * .7, 4.6, Math.sin(an) * .7)), .5, pl.core, a, Math.floor(t * 18 + j) % 16) } E.addParts(3) });
    }, budget: 'שיא ~55 חלקיקים בפיצוץ, 2 טבעות, כיפה אחת. במשחק: מחזיקים את הכפתור' };
  // MG5 blink: 14 studs in 0.15 s, the fastest escape in the game
  HITS.MG5 = [[.48, 0]];
  MOVES.MG5 = { L: 2, noWind: true, cam: [V(-1, 4.8, 16), V(-1.2, 2.2, 0)], pose(t) { const gone = t > .36 && t < .48; return { ...castPose(t, { pos: t < .42 ? V(3.4, 0, 0) : V(-6.6, 0, 0), point: .2, offhand: kf(t, [[0, .5], [.3, 1], [.5, .8], [1.2, .5]]), crouch: kf(t, [[0, .1], [.3, .35], [.5, .45], [1, .12]]) }), pos: gone ? V(0, -30, 0) : (t < .42 ? V(3.4, 0, 0) : V(-6.6, 0, 0)) } },
    fx(t, st) {
      const pl = PALf(st); E.enemy(0, V(6.2 + kf(t, [[0, 0], [.4, .4], [1.2, -.6]]), 0, 0), -Math.PI / 2, 0, 0);
      const a0 = V(3.4, 2.6, 0), a1 = V(-6.6, 2.6, 0);
      // out: the body folds into a point (sphere + ring), in: it unfolds with a shock ring
      for (const [p, t0, sg] of [[a0, .36, -1], [a1, .48, 1]]) { const age = t - t0; if (age > -.12 && age < .7) { const k = clamp((age + .12) / .82); E.sphere(p, sg < 0 ? lerp(2.2, .1, clamp((age + .12) / .14)) : lerp(.1, 2.4, eo(clamp(age / .25))), pl.main, sg < 0 ? (age < .02 ? 1 : 0) : (1 - clamp(age / .5)), st === 'B' ? .6 : 0, st === 'A' ? 1 : 0, t, 1.6);
          if (age > 0) { E.ring(V(p.x, .06, p.z), lerp(.4, 3.4, eo(clamp(age / .45))), pl.hot, 1.2 * (1 - clamp(age / .45)), .1); E.ring(p, lerp(.3, 2.6, eo(clamp(age / .35))), pl.main, (1 - clamp(age / .35)), .14, V(1, 0, 0)) }
          E.burst(t, t0, { n: 12, seed: 500 + t0 * 10, pos: p, speed: 6, drag: 3, life: .6, s0: .5, s1: .1, col: pl.core, col2: pl.main, kind: kindOf(st), frames: st === 'B' ? 1 : 0, a: 1.2 });
          E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'crack' : 'starsigil', V(p.x, .04, p.z), 2, pl.main, (1 - clamp(age / .7)) * (age > 0 ? 1 : 0), 1, t) } }
      if (win(t, .36, .6)) { const a = 1 - sm(.48, .6, t); E.beam(a0, a1, 1.6, pl.main, a, t, st === 'B' ? 1 : 0); E.beam(a0, a1, .4, pl.core, a, t); if (st === 'A') for (let i = 0; i < 8; i++) { E.P.shard.add(a0.clone().lerp(a1, i / 7).add(V(0, Math.sin(i * 3) * .4, 0)), .5, pl.core, a, i * 2, i); E.addParts(1) } else if (st === 'C') E.burst(t, .36, { n: 14, seed: 531, pos: a0.clone().lerp(a1, .5), dir: V(-1, 0, 0), spread: .2, speed: 18, drag: 2, life: .5, s0: .4, s1: .1, col: pl.core, col2: pl.main, kind: 'ember', a: 1.3, stretch: 4 }) }
      if (t > .48) E.crunch(t, .48, a1, st, .6, 540);
      E.post.blur = Math.max(E.post.blur, t > .34 && t < .5 ? .06 : 0);
    }, budget: 'שיא ~30 חלקיקים, 2 כיפות, קרן אחת' };
  // MG6 arcane missiles: three seeking missiles; +60% on slowed / stunned / frozen monsters
  HITS.MG6 = [[.85, 0], [1.02, 0], [1.2, 1]];
  MOVES.MG6 = { L: 2.6, cam: CAM, pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.3, -.1], [.5, 1, eo], [1.6, .9], [2.2, .2]]), offhand: kf(t, [[0, .5], [.5, 1.2], [1.8, .5]]), lean: kf(t, [[0, .02], [.5, .2], [1.8, .04]]), crouch: .15 }) },
    fx(t, st) {
      const pl = PALf(st); const ep = V(4.6, 0, 0); E.enemy(0, ep, -Math.PI / 2, 0, -kf(t, [[.85, 0], [.9, .12], [1.02, 0], [1.07, .14], [1.2, 0], [1.3, .35, eo], [1.9, .05]]));
      HITS.MG6.forEach(([h, b], i) => { const t0 = .5 + i * .1, side = (i - 1) * 3.2; const tgt = ep.clone().add(V(-.5, 2.7 + (i - 1) * .3, 0));
        const at = tt => { const k = clamp((tt - t0) / (h - t0)); const p0 = mg.orb.clone(); const ctrl = MH.clone().add(V(3.5, 4.5 + i, side)); const q = p0.clone().multiplyScalar((1 - k) * (1 - k)).add(ctrl.multiplyScalar(2 * k * (1 - k))).add(tgt.clone().multiplyScalar(k * k)); return q };
        if (win(t, t0, h)) { orbHead(t, at(t), st, .7, i); boltTrail(t, .2, at, st) }
        blast(t, h, tgt, st, b ? .8 : .45, 600 + i * 9, { radius: 2.2, normal: V(-1, 0, 0) }) });
      if (t > .5 && t < .7) { E.ring(mg.orb, lerp(.3, 1.6, eo((t - .5) / .2)), pl.hot, 1 - (t - .5) / .2, .12, E.heroFwd()) }
    }, budget: 'שיא ~40 חלקיקים, 3 טילים עם שובל, אור אחד' };
  // MG7 gravity well: a vortex that pulls monsters together and slows them
  HITS.MG7 = [[.7, 1]];
  MOVES.MG7 = { L: 3.4, cam: [V(-.5, 8.5, 15), V(2.6, 1.2, 0)], pose(t) { return castPose(t, { point: kf(t, [[0, .2], [.45, -.2], [.68, 1.05, eo], [2.6, .9], [3.2, .2]]), offhand: kf(t, [[0, .5], [.68, 1.3], [2.8, 1.2], [3.2, .5]]), lean: .1, crouch: .18 }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.4, 0, 0); const pull = sm(.75, 2.2, t); const ens = [V(1.2, 0, -3), V(7.6, 0, -2.4), V(4.4, 0, 3.6)];
      ens.forEach((p, i) => { const q = p.clone().lerp(C0, pull * .72); E.enemy(i, q, Math.atan2(-(C0.x - q.x), -(C0.z - q.z)) + Math.PI, t > .7 ? Math.sin(t * 8 + i) * .12 : 0, t > .7 ? .2 * pull : 0) });
      const at = tt => { const k = clamp((tt - .45) / .25); const p = mg.orb.clone().lerp(C0.clone().add(V(0, 1.8, 0)), eo(k)); p.y += Math.sin(Math.PI * k) * 1.6; return p };
      if (win(t, .45, .7)) { orbHead(t, at(t), st, 1.1); boltTrail(t, .14, at, st) }
      blast(t, .7, C0.clone().add(V(0, 1, 0)), st, .9, 700, { radius: 3 });
      const a = sm(.7, .9, t) * (1 - sm(2.7, 3.2, t)); if (a > 0) {
        const c = C0.clone().add(V(0, 1.8, 0)); E.sphere(c, 1.1 + .1 * Math.sin(t * 12), pl.dark, a, 1, 0, t, 1); E.sphere(c, 1.6, pl.main, a * .8, 0, st === 'A' ? 1 : 0, t, 1);
        for (let i = 0; i < 3; i++) E.ring(V(C0.x, .06 + i * .02, C0.z), (5 - ((t * 2.2 + i / 3) % 1) * 4.4), i ? pl.main : pl.hot, a * .9, .08);
        for (let s = 0; s < 3; s++) E.trail(t, .35, tt => { const an = tt * 7 + s * TAU / 3, rr = 4.2 - ((tt * .9 + s * .3) % 1) * 3.4; return { a: C0.clone().add(V(Math.cos(an) * rr, .4 + rr * .25, Math.sin(an) * rr)), b: C0.clone().add(V(Math.cos(an) * rr * .85, .2 + rr * .25, Math.sin(an) * rr * .85)) } }, pl.core, pl.main, a * .9);
        E.burst(t, .7, { n: 16, seed: 710 + Math.floor(t * 3), pos: c, inward: 5, speed: 0, life: .7, s0: .8, s1: .15, col: pl.hot, kind: kindOf(st), frames: st === 'B' ? 1 : 0, a: a, delay: .6 });
        E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'crack' : 'starsigil', V(C0.x, .04, C0.z), 4.6, pl.main, a * .9, 1, -t * 1.5);
        E.P.glow.add(c, 5, pl.main, .25 * a); E.addParts(1); E.post.wob = Math.max(E.post.wob, .6 * a); E.post.ctr.copy(E.screenOf(c)); E.post.blur = Math.max(E.post.blur, .025 * a); E.post.sat = Math.min(E.post.sat, 1 - .25 * a) }
    }, budget: 'שיא ~40 חלקיקים, 3 שובלי מערבולת, 3 טבעות, decal אחד' };
  // MG8 meteor: a huge hit after 1 s, +40% in the centre, the ground keeps burning
  HITS.MG8 = [[1.45, 1]];
  MOVES.MG8 = { L: 3.6, cam: [V(-2, 6, 17), V(2.4, 3, 0)], pose(t) { return castPose(t, { raise: kf(t, [[0, 0], [.25, 1.1], [.5, 1.2], [.65, .2, eo], [3, 0]]), point: kf(t, [[0, .1], [.5, 0], [.65, .9, eo], [2.8, .7], [3.4, .1]]), offhand: kf(t, [[0, .5], [.5, 1.6], [.65, 1, eo], [3, .5]]), crouch: kf(t, [[0, .1], [.5, 0], [.65, .3, eo], [1.45, .25], [1.6, .4], [2.6, .15]]) }) },
    fx(t, st) {
      const pl = PALf(st); const C0 = V(4.6, 0, 0); const ens = [V(4, 0, -1.4), V(5.8, 0, 1.6)];
      ens.forEach((p, i) => E.enemy(i, p.clone().add(V(t > 1.45 ? kf(t, [[1.45, 0], [1.7, 1.4, eo]]) * (i ? 1 : -.5) : 0, 0, 0)), -Math.PI / 2, t > 1.45 ? -kf(t, [[1.45, 0], [1.7, 1.2, eo], [3.2, 1.3]]) : 0));
      const k0 = sm(.5, 1.45, t); const sky = C0.clone().add(V(-6, 16, -2));
      E.decal(st === 'A' ? 'hexsigil' : st === 'B' ? 'crack' : 'starsigil', V(C0.x, .04, C0.z), 4.4, pl.main, sm(.6, .9, t) * (1 - sm(1.4, 1.6, t)), 1, t);
      E.ring(V(C0.x, .06, C0.z), lerp(5, 1.6, k0), pl.hot, k0 * (t < 1.45 ? 1 : 0), .07);
      if (win(t, .5, 1.45)) { const p = sky.clone().lerp(C0.clone().add(V(0, 1.2, 0)), ei(k0)); const R = 1.5;
        E.sphere(p, R, pl.dark, 1, 1, 0, t, 1); E.sphere(p, R * 1.25, pl.main, 1, 0, st === 'A' ? 1 : 0, t, 1); E.rock(p, R * .9, t * 3, t * 2, 1);
        E.trail(t, .25, tt => { const q = sky.clone().lerp(C0.clone().add(V(0, 1.2, 0)), ei(sm(.5, 1.45, tt))); return { a: q.clone().add(V(0, R, 0)), b: q.clone().add(V(0, -R, 0)) } }, pl.core, pl.main, 1);
        E.burst(t, .5, { n: 20, seed: 800, pos: p, speed: 2, drag: 1, life: .5, s0: 1.4, s1: .4, col: st === 'B' ? pl.dark : pl.hot, col2: pl.main, kind: st === 'B' ? 'ink' : 'flash', frames: 1, a: .8, delay: .9 });
        E.P.glow.add(p, 6, pl.main, .4); E.addParts(1); E.post.light = Math.max(E.post.light, 10 * k0); E.post.lightCol.copy(pl.main); E.post.lightPos.copy(p) }
      blast(t, 1.45, C0.clone().add(V(0, .3, 0)), st, 2, 810, { radius: 3.2 });
      E.rockBurst(t, 1.45, { n: 12, seed: 811, pos: C0, speed: 5, up: 9, size: .35, life: 1.6, glow: pl.main });
      const burn = sm(1.6, 1.9, t) * (1 - sm(3.1, 3.6, t)); if (burn > 0) { E.decal('crack', V(C0.x, .035, C0.z), 4, pl.main, 1.3 * burn * (.8 + .2 * Math.sin(t * 9)), 1, 2); E.P.glow.add(V(C0.x, .3, C0.z), 7, pl.main, .25 * burn);
        E.burst(t, Math.floor(t / .2) * .2, { n: 4, seed: 820 + Math.floor(t / .2), pos: V(C0.x, .2, C0.z), r0: 0, speed: 2.5, spread: .9, hemi: true, grav: 2.5, drag: 1, life: .9, s0: .3, s1: .08, col: pl.hot, col2: pl.main, kind: st === 'B' ? 'wisp' : 'ember', frames: st === 'B' ? 1 : 0, a: burn * 1.2 }); E.addParts(1) }
    }, budget: 'שיא ~60 חלקיקים בנחיתה, מטאור אחד, אדמה בוערת. במשחק: פחות שכבות באיכות נמוכה' };
}
const INFO = [
  { id: 'MG1', name: 'הלם המטה', kit: 'Combo: Staff Shock', desc: 'שתי מכות של חרוט אנרגיה של 90 מעלות מול המכשף. השנייה חזקה יותר.' },
  { id: 'MG2', name: 'קיר אש וקור', kit: 'Wall (טעינה)', desc: 'טעינה של שנייה, ואז קיר באורך 12 עולה מהרצפה. אויב שנכנס בו נפגע ונעצר.' },
  { id: 'MG3', name: 'פרץ קור', kit: 'Cold', desc: 'כדור קור שנוחת על אזור ומקפיא את כל מי שבתוכו.' },
  { id: 'MG4', name: 'קריסה', kit: 'Collapse (מחזיקים)', desc: 'מחזיקים את הכפתור: הכוח נאסף סביב המכשף, ואז טבעת מתפוצצת ממנו החוצה והודפת את כולם.' },
  { id: 'MG5', name: 'שיגור', kit: 'Blink', desc: 'נעלם ומופיע 14 צעדים משם, בפחות משנייה. הבריחה הכי מהירה במשחק.' },
  { id: 'MG6', name: 'טילים קסומים', kit: 'Arcane Missiles (רמה 5)', desc: 'שלושה טילים שמתעקלים ומחפשים את האויב.' },
  { id: 'MG7', name: 'באר כבידה', kit: 'Gravity Well (רמה 15)', desc: 'מערבולת שמושכת את האויבים למרכז ומאטה אותם.' },
  { id: 'MG8', name: 'מטאור', kit: 'Meteor (רמה 30)', desc: 'מטאור נופל אחרי שנייה, מכה ענקית, והאדמה ממשיכה לבעור.' },
];
const STYLES = { A: ['גאומטריה קסומה', 'חותמים משושים, רסיסי קריסטל שמסתובבים, עמודי אור דקים ורשת משושים על הכדורים.'], B: ['קרע תהום', 'חור שחור עם שוליים צבעוניים, זרועות אנרגיה שמצליפות, עשן דיו, והצבעים נשאבים מהמסך.'], C: ['אש כוכבים', 'להבות לבנות קרות, ניצוצות כמו שביטים, וחותם כוכבים שנשאר בוער על הרצפה.'] };
export default { key: 'mage', he: 'המכשף', weapons: [{ key: 'staff', scale: 2.2, rough: .4, metal: .5, base: .3 }], placeWeapons, idlePose, aura, windup, pals, ways, defaultWay: 'frost', camZoom: .12, MOVES, HITS, INFO, STYLES, setup, glowCell: 3, castPose, mg, ways };
