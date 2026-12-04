// ASSASSIN: two curved blades (one per hand), moves from AssassinKitConfig (Four Stabs, Backstab, Smoke, Latch dash)
// + ClassSkillConfig (Shadow Step, Venom Fan, Death Mark). Class colour: crimson + black (default set "crimson").
// Styles: A blood moon, B shadow ink, C razor glint. All 5 Roblox systems in every effect.
let E;
const ways = {
  crimson: { he: 'ארגמן: שחור-אדום', main: '#ff1a2e', hot: '#ff5060', core: '#ffffff', acc: '#b0001a', rim: ['#ff1a2e', '#b0001a'], cells: ['#121014', '#3a3840', '#a0101e', '#ff2a3a', '#2a0a0e'], glow: '#ff2a3a', note: 'ארגמן: קליפה שחורה, לוחות אדום כהה ופסי זוהר אדומים. הצבע של המתנקש, הכי הרבה שחור ואדום.' },
  nightshade: { he: 'צל לילה: שחור-סגול', main: '#8a2bff', hot: '#b56bff', core: '#ffffff', acc: '#ff1a2e', rim: ['#8a2bff', '#ff1a2e'], cells: ['#121016', '#3a3842', '#5a1fb0', '#c08aff', '#1e0c36'], glow: '#a050ff', note: 'צל לילה: קליפה שחורה, לוחות סגולים וזוהר סגול. המכות נהיות סגולות.' },
  ghost: { he: 'רוח רפאים: שחור-לבן', main: '#dfe8ff', hot: '#4de8ff', core: '#ffffff', acc: '#9fb0c8', rim: ['#ffffff', '#4de8ff'], cells: ['#141418', '#4a4e5a', '#c8ccd8', '#8ff6ff', '#22252e'], glow: '#bff8ff', note: 'רוח רפאים: קליפה שחורה, לוחות לבנים ופסי תכלת. המכות נהיות לבנות-קרות.' },
};
function pals(way) {
  const w = ways[way], C = E.C;
  const base = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#060205'), smoke: C('#050204'), tint: C(w.main) };
  return { A: { ...base }, B: { ...base, hot: C(w.main), core: C(w.hot) }, C: { ...base, main: C(w.main), hot: C(w.core), core: C(w.core) }, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) };
}
// blades: forward grip, the blade continues the forearm, bent by the wrist (o.bR / o.bL toward forward); o.hide hides the hero (vanish)
function placeWeapons(o) {
  const { V } = E; const f = E.heroFwd(), up = V(0, 1, 0).applyQuaternion(E.hero.root.quaternion);
  for (const [i, s, wb] of [[0, -1, o.bL ?? .9], [1, 1, o.bR ?? .9]]) { const H = E.hand(s); const perp = f.clone().sub(H.fa.clone().multiplyScalar(f.dot(H.fa))); if (perp.lengthSq() < 1e-4) perp.copy(up); perp.normalize();
    const dir = H.fa.clone().multiplyScalar(Math.cos(wb)).addScaledVector(perp, Math.sin(wb)).normalize(); E.placeWeapon(i, H.hp.clone().addScaledVector(H.fa, .2), dir, up.clone().multiplyScalar(-1)) }
  E.hero.root.visible = !o.hide; for (const w of E.hero.weapons) w.grp.visible = !o.hide;
}
const tipPos = i => E.wpt(i, 0, 1.0, 0), midPos = i => E.wpt(i, 0, .35, 0);
const face = Math.PI / 2; let SH;
const D0 = { R: [.25, .25, .5, .15], L: [.25, .25, .5, .15] };
function idlePose(t) { const br = Math.sin(t * 2.4); return { pos: E.V(0, 0, 0), yaw: 0, crouch: .35 + .04 * br, lean: .25, R: [.7 + .04 * br, .35, 1.3, .2], L: [.75, .4, 1.4, .25], bR: 1.2, bL: 1.3, liftL: .1 } }
const PALf = st => E.PAL[st];
function bladeTrails(t, len, st, which, poseAt, a = 1) {
  const pl = PALf(st); for (const i of which) {
    E.trail(t, len, tt => { poseAt(tt); return { a: midPos(i), b: tipPos(i).addScaledVector(tipPos(i).sub(midPos(i)), .3) } }, st === 'C' ? pl.core : pl.hot, pl.main, a);
    if (st !== 'C') E.trail(t, len * 1.7, tt => { poseAt(tt); return { a: midPos(i).lerp(tipPos(i), .5), b: tipPos(i).addScaledVector(tipPos(i).sub(midPos(i)), .9) } }, pl.main, pl.acc, a * .5);
  } poseAt(t);
}
// a slash that stays in the air: a crescent (TRAIL along an arc) + the slash flipbook, through `pos` across `axis`
function airSlash(t, t0, pos, st, size = 2, roll = 0, seed = 1, life = .5) {
  const { V, clamp, eo, P } = E; const pl = PALf(st), age = t - t0; if (age < 0 || age > life) return; const k = age / life;
  const n = E.cam.position.clone().sub(pos).normalize(); const u = V(0, 1, 0).applyAxisAngle(n, roll), w = u.clone().cross(n).normalize();
  const sweep = eo(clamp(age / .08)); const arc = tt => { const a = -1.3 + 2.6 * tt; return pos.clone().addScaledVector(w, Math.cos(a) * size - size * .6).addScaledVector(u, Math.sin(a) * size) };
  const sz = st === 'C' ? .03 : .16 * (1 - k);
  E.trail(1, sweep * .999, tt => { const p = arc(tt), q = arc(tt).sub(pos).normalize(); return { a: p.clone().addScaledVector(q, -sz - .02), b: p.clone().addScaledVector(q, sz + .02) } }, st === 'C' ? pl.core : pl.hot, pl.main, (1 - k) * 1.3);
  if (st !== 'C') { P.slash.add(pos, size * 2.3, pl.main, .9 * (1 - k), Math.min(15, Math.floor(k * 16)), roll + Math.PI * .1); E.addParts(1) }
  else { E.beam(pos.clone().addScaledVector(u, -size * 1.2).addScaledVector(w, size * .3), pos.clone().addScaledVector(u, size * 1.2).addScaledVector(w, -size * .3), .25 * (1 - k), pl.core, 1.4 * (1 - k), t) }
}
// a cut lands
function cut(t, t0, pos, st, pw = 1, seed = 1, normal) {
  const { V, ring, burst, beam, decal, clamp, eo, lerp, sm, rng, P, TAU, sphere } = E; const pl = PALf(st), age = t - t0; if (age < 0) return; const fl = Math.exp(-age * 10), pn = Math.min(pw, 1);
  E.crunch(t, t0, pos, st, pw, seed, normal);
  burst(t, t0, { n: 1, seed, pos, speed: 0, life: .22, s0: 1.2 * pw, s1: 2.3 * pw, col: pl.main, kind: 'flash', frames: 1, a: .65 });
  const nrm = normal || E.cam.position.clone().sub(pos); const k = clamp(age / .28); if (k < 1) ring(pos, lerp(.2, 1.7 * pw, eo(k)), pl.hot, 1.3 * (1 - k), .12, nrm);
  E.post.bloom = Math.max(E.post.bloom, .9 + .35 * pw * fl);
  if (st === 'A') { // blood moon: crimson crescents hang in the air, dark droplets fall, claw marks stay on the floor
    airSlash(t, t0, pos, st, 1.4 * pw, seed * 1.7, seed, .55);
    burst(t, t0, { n: Math.round(12 * pn), seed: seed + 11, pos, dir: nrm, spread: 1, speed: 7 * pw, drag: 2, grav: -14, life: .8, s0: .22, s1: .08, col: pl.hot, col2: pl.acc, kind: 'ember', a: 1.4, stretch: 2 });
    burst(t, t0, { n: Math.round(8 * pn), seed: seed + 12, pos, dir: nrm, spread: 1, speed: 5 * pw, drag: 2, grav: -14, life: .9, s0: .3, s1: .12, col: pl.dark, kind: 'dshard', a: 1 });
    decal('clawmark', V(pos.x, .03, pos.z), 1.5 * pw, pl.main, 1.1 * sm(.05, .15, age) * (1 - sm(1.2, 2, age)), 1, seed * 2.3);
    E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .15 * fl);
  } else if (st === 'B') { // shadow ink: black ink bursts and drips, a shadow tendril lashes, colour drains
    airSlash(t, t0, pos, st, 1.3 * pw, seed * 1.7, seed, .4);
    burst(t, t0, { n: Math.round(9 * pn), seed: seed + 11, pos, speed: 4 * pw, drag: 2.5, grav: -2, life: 1, s0: .8, s1: 2 * pw, col: pl.dark, kind: 'ink', frames: 1, a: .95 });
    burst(t, t0, { n: Math.round(6 * pn), seed: seed + 12, pos, speed: 6 * pw, drag: 3, life: .6, s0: .9, s1: .3, col: pl.hot, kind: 'wisp', frames: 1, a: 1, spin: 4 });
    if (age < .45) { const r = rng(seed + 13); for (let i = 0; i < 3; i++) { const an = r() * TAU; beam(pos, pos.clone().add(V(Math.cos(an) * 2 * pw, (r() - .3) * 2, Math.sin(an) * 2 * pw)), .35, pl.main, (1 - age / .45), t + i, 1) } }
    E.post.sat = Math.min(E.post.sat, .5 + .5 * (1 - fl)); E.post.blur = Math.max(E.post.blur, .03 * fl); E.post.ctr.copy(E.screenOf(pos));
  } else { // razor glint: thin white-hot X cuts freeze in the air, glass shards shatter, a hard white flash line
    airSlash(t, t0, pos, st, 1.5 * pw, .8 + seed, seed, .5); airSlash(t, t0 + .03, pos, st, 1.5 * pw, -.8 + seed, seed + 1, .5);
    burst(t, t0, { n: Math.round(14 * pn), seed: seed + 11, pos, speed: 10 * pw, drag: 3, grav: -6, life: .6, s0: .35, s1: .1, col: pl.core, col2: pl.main, kind: 'shard', a: 1.5, spin: 8 });
    if (age < .12) { const side = V(0, 1, 0).cross(nrm.clone().normalize()).normalize(); beam(pos.clone().addScaledVector(side, -3 * pw), pos.clone().addScaledVector(side, 3 * pw), .2, pl.core, 1.6 * (1 - age / .12), t) }
    const sk = clamp(age / .2); if (sk < 1) sphere(pos, lerp(.2, .9 * pw, eo(sk)), pl.core, (1 - sk), 0, 0, t, 1);
    E.post.con = Math.max(E.post.con, 1 + .3 * fl); E.post.ca = Math.max(E.post.ca, .5 * fl);
  }
}
function aura(t, st) {
  const { V, P } = E; const pl = PALf(st); if (!E.hero.root.visible) return;
  for (let i = 0; i < 2; i++) { E.hero.weapons[i].glow = .4 + .15 * Math.sin(t * 6 + i); const p = tipPos(i).lerp(midPos(i), .4); P.glow.add(p, .6, pl.main, .35); E.addParts(1);
    if (st === 'A') { E.burst(t, Math.floor(t / .7) * .7, { n: 2, seed: 900 + i + Math.floor(t / .7) * 7, pos: tipPos(i), speed: .3, grav: -4, life: .7, s0: .12, s1: .05, col: pl.hot, kind: 'ember', a: 1, floor: false }) }
    else if (st === 'B') { P.ink.add(p.clone().add(V(0, .15, 0)), .6, pl.dark, .6, Math.floor(t * 16 + i * 5) % 16, t); E.addParts(1) }
    else { if (Math.sin(t * 3 + i * 2) > .85) { P.star.add(tipPos(i), .7, pl.core, 1, Math.floor((t * 3 % 1) * 16)); E.addParts(1) } } }
}
function windup(t, st, wind) {
  const { V, P, rng, TAU } = E; const pl = PALf(st); if (!E.hero.root.visible) return;
  for (let i = 0; i < 2; i++) { E.hero.weapons[i].glow += 2.4 * wind; const p = tipPos(i); P.glow.add(p, .4 + .9 * wind, pl.main, .25 * wind); E.addParts(1);
    const r = rng(61 + i); for (let j = 0; j < 3; j++) { const an = r() * TAU, el = r() * 2 - 1, d = 1.2 * (1 - ((t * 3 + j / 3) % 1)); P[st === 'B' ? 'ink' : st === 'A' ? 'ember' : 'shard'].add(p.clone().add(V(Math.cos(an) * d, el * d, Math.sin(an) * d)), st === 'B' ? .4 : .18, st === 'B' ? pl.dark : pl.hot, wind, j * 3, an); E.addParts(1) } }
}
// smoke cloud (Smoke / vanish), shared by AS3
function cloud(t, t0, c, st, R, a) {
  const { V, P, rng, TAU, decal, ring } = E; const pl = PALf(st); if (a <= 0) return; const r = rng(77);
  for (let i = 0; i < 18; i++) { const an = r() * TAU, d = Math.sqrt(r()) * R, y = .6 + r() * 3.4, ph = r() * 6; const p = c.clone().add(V(Math.cos(an + t * .3) * d, y, Math.sin(an + t * .3) * d)); const kind = st === 'B' ? 'ink' : 'smoke';
    P[kind].add(p, 2.6 + 1.2 * Math.sin(t * 1.3 + ph), i % 4 ? pl.smoke : pl.main.clone().multiplyScalar(.25), .75 * a, Math.floor(((t - t0) * 6 + ph * 3) % 16), ph + t * .2); E.addParts(1) }
  ring(V(c.x, .06, c.z), R, pl.main, .7 * a, .08); decal(st === 'A' ? 'clawmark' : st === 'B' ? 'crack' : 'starsigil', V(c.x, .04, c.z), R * .8, pl.main, .5 * a, 1, t * .2);
  if (st === 'C') for (let i = 0; i < 6; i++) { const an = i * 1.7 + t, d = (i * .37 % 1) * R; P.star.add(c.clone().add(V(Math.cos(an) * d, 1 + (i % 3), Math.sin(an) * d)), .6, pl.core, a * (Math.sin(t * 7 + i) > .3 ? 1 : 0), Math.floor((t * 4 + i) % 16)); E.addParts(1) }
}
const MOVES = {}, HITS = {};
function setup(api) {
  E = api; const { V, kf, eo, win, sm, clamp, lerp, TAU } = E; SH = V(-2.6, 0, 0);
  // AS1 four stabs: one continuous motion, 0.25 s apart, alternating hands
  HITS.AS1 = [[.3, 0], [.55, 0], [.8, 0], [1.05, 1]];
  MOVES.AS1 = { L: 2.2, cam: [V(-.6, 4.2, 11.5), V(0, 2.6, 0)], pose(t) {
    const th = (h, s) => kf(t, [[0, .3], [h - .12, .2], [h, 1.55, eo], [h + .1, .4]]);
    const R = Math.max(th(.3), th(.8)), L = Math.max(th(.55), th(1.05));
    return { pos: SH.clone().add(V(kf(t, [[0, 0], [.3, .35], [.55, .6], [.8, .9], [1.05, 1.3], [1.9, 1.3], [2.2, 0]]), 0, 0)), yaw: face, crouch: kf(t, [[0, .35], [1.05, .55], [1.6, .4]]), lean: kf(t, [[0, .2], [.3, .35], [1.05, .45], [1.7, .25]]),
      twist: kf(t, [[0, 0], [.3, -.35, eo], [.55, .35, eo], [.8, -.35, eo], [1.05, .4, eo], [1.6, 0]]), R: [.3 + R * .9, .25 - R * .1, .5 + R * .7, .1], L: [.3 + L * .9, .25 - L * .1, .5 + L * .7, .1], bR: .4 + R * .9, bL: .4 + L * .9, liftL: .15 } },
    fx(t, st) {
      const ep = V(1.6, 0, 0); E.enemy(0, ep.clone().add(V(kf(t, [[1.05, 0], [1.3, .7, eo]]), 0, 0)), -Math.PI / 2, 0, kf(t, [[0, 0], [.3, .12, eo], [.55, -.12, eo], [.8, .12, eo], [1.05, -.35, eo], [1.8, 0]]));
      const P_ = tt => E.poseHero(this.pose(tt));
      HITS.AS1.forEach(([h, b], j) => { if (win(t, h - .14, h + .12)) bladeTrails(t, .12, st, [j % 2 ? 0 : 1], P_, sm(h - .14, h - .06, t) * (1 - sm(h + .04, h + .12, t))); cut(t, h, ep.clone().add(V(-.5, 2.6 + (j % 2 ? .3 : -.2), j % 2 ? -.3 : .3)), st, b ? 1.1 : .55, 20 + j * 9, V(-1, .1, 0)) });
    }, budget: 'שיא ~34 חלקיקים במכה הרביעית, 4 חתכים באוויר, decal אחד' };
  // AS2 backstab: charge 0.6 s, dash around and stab the back (60 dmg), the target keeps a weak point
  HITS.AS2 = [[1.05, 1]];
  MOVES.AS2 = { L: 2.8, cam: [V(-.5, 5, 14), V(1, 2, 0)], pose(t) {
    const k = sm(.62, .95, t); const ep = V(2.4, 0, 0); const an = lerp(Math.PI, 0, eo(k)); const p = t < .62 ? SH.clone() : ep.clone().add(V(Math.cos(an) * 2.2, 0, -Math.sin(an) * 2.2 * 1.4));
    const yaw = t < .62 ? face : Math.atan2(ep.x - p.x, ep.z - p.z); const s = kf(t, [[.9, .2], [1.05, 1.7, eo], [1.3, .5]]);
    return { pos: p, yaw, crouch: kf(t, [[0, .35], [.6, .75], [.7, .45], [1.05, .6], [1.8, .4]]), lean: kf(t, [[0, .2], [.6, .5], [1.05, .55], [1.8, .25]]), R: [.3 + s * .9, .25, .5 + s * .8, .1], L: [kf(t, [[0, .3], [.6, 1.8], [.7, .5]]), .4, kf(t, [[0, .5], [.6, 2], [.7, .6]]), .2], bR: .4 + s, bL: 1.2, liftL: .2 } },
    fx(t, st) {
      const pl = PALf(st); const ep = V(2.4, 0, 0); E.enemy(0, ep, -Math.PI / 2, 0, t > 1.05 ? -kf(t, [[1.05, 0], [1.2, -.5, eo], [2, -.1]]) : 0);
      if (t < .66) { const k = sm(0, .6, t); for (let i = 0; i < 2; i++) { const p = tipPos(i); E.P.glow.add(p, .6 + 1.4 * k, pl.main, .4 * k); E.sphere(p, .1 + .3 * k, pl.main, k, 1, 0, t, 1) } E.burst(t, 0, { n: 12, seed: 201, pos: SH.clone().add(V(0, 2, 0)), inward: 2.4, speed: 0, life: .4, s0: .6, s1: .1, col: pl.hot, kind: st === 'B' ? 'ink' : 'ember', frames: st === 'B' ? 1 : 0, a: k, delay: .3 }); E.post.sat = Math.min(E.post.sat, 1 - .3 * k); E.addParts(2) }
      if (win(t, .6, 1)) { // the dash: afterimages + ground streak
        for (let i = 0; i < 5; i++) { const tt = t - i * .05; if (tt < .62) break; const k = sm(.62, .95, tt), an = lerp(Math.PI, 0, eo(k)); const p = ep.clone().add(V(Math.cos(an) * 2.2, 2.4, -Math.sin(an) * 3.1)); E.sphere(p, 1, st === 'B' ? pl.dark : pl.main, .5 * (1 - i / 5), st === 'B' ? 1 : 0, 0, t, 2) }
        E.trail(t, .25, tt => { const k = sm(.62, .95, tt), an = lerp(Math.PI, 0, eo(k)); const p = ep.clone().add(V(Math.cos(an) * 2.2, 0, -Math.sin(an) * 3.1)); return { a: p.clone().add(V(0, .1, 0)), b: p.clone().add(V(0, 3.4, 0)) } }, pl.hot, pl.main, 1 - sm(.9, 1, t)) }
      const P_ = tt => E.poseHero(this.pose(tt)); if (win(t, .92, 1.2)) bladeTrails(t, .12, st, [1], P_, 1 - sm(1.1, 1.2, t));
      const hp = ep.clone().add(V(.5, 2.6, 0)); cut(t, 1.05, hp, st, 1.4, 210, V(1, 0, 0));
      E.burst(t, 1.05, { n: 12, seed: 211, pos: hp, dir: V(-1, .2, 0), spread: .4, speed: 14, drag: 3, life: .45, s0: .3, s1: .08, col: pl.core, col2: pl.main, kind: 'ember', a: 1.4, stretch: 4 });
      const wk = sm(1.2, 1.35, t) * (1 - sm(2.4, 2.8, t)); if (wk > 0) { const wp = ep.clone().add(V(.7, 2.8, 0)); E.decal(st === 'A' ? 'clawmark' : st === 'B' ? 'crack' : 'hexsigil', wp, 1, pl.main, wk * 1.3, 1, t * .5, V(1, 0, 0)); E.P.glow.add(wp, 1.4, pl.main, .4 * wk); E.addParts(1) }
    }, budget: 'שיא ~40 חלקיקים, 5 צלליות, נקודת תורפה על הגב' };
  // AS3 smoke: he vanishes inside a cloud (radius 10) for 2 s
  HITS.AS3 = [[.32, 1]];
  MOVES.AS3 = { L: 3.2, noAura: false, cam: [V(-.6, 7, 17), V(0, 1.6, 0)], pose(t) { const hide = t > .4 && t < 2.5; return { pos: SH.clone().add(V(t > 2.5 ? -3 : 0, 0, t > 2.5 ? 1.5 : 0)), yaw: face, crouch: kf(t, [[0, .35], [.3, .9], [.4, .5], [2.5, .9], [2.8, .4]]), lean: .3, R: [.3, .5, .4, .3], L: [kf(t, [[0, .4], [.25, 1.6], [.35, .3]]), .4, .6, .2], bR: 1.2, bL: 1.2, hide } },
    fx(t, st) {
      const pl = PALf(st); const c = SH.clone(); const ens = [V(3.4, 0, -1), V(4.6, 0, 1.8)];
      ens.forEach((p, i) => E.enemy(i, p, -Math.PI / 2 + (t > .5 && t < 2.6 ? Math.sin(t * 2.5 + i * 2) * .9 : 0)));
      const a = sm(.3, .5, t) * (1 - sm(2.5, 3.1, t)); cloud(t, .3, c, st, 5, a);
      const pk = t - .32; if (pk > 0 && pk < .6) { E.burst(t, .32, { n: 16, seed: 301, pos: c.clone().add(V(0, 1.2, 0)), speed: 12, spread: .9, hemi: true, drag: 3.5, life: .8, s0: 1.2, s1: 3.6, col: st === 'B' ? pl.dark : pl.smoke, kind: st === 'B' ? 'ink' : 'smoke', frames: 1, a: 1 }); E.ring(V(c.x, .3, c.z), lerp(.5, 6, eo(clamp(pk / .4))), pl.hot, 1.3 * (1 - pk / .6), .1) }
      E.crunch(t, .32, c.clone().add(V(0, 2, 0)), st, .9, 302);
      if (t > .2 && t < .5) { const k = sm(.2, .4, t); E.sphere(c.clone().add(V(0, 2.6, 0)), lerp(.3, 2, k), pl.dark, 1 - sm(.4, .5, t), 1, 0, t, 1.6) }
      // enemies lose him: a "?" glyph made of rune sprites above each
      ens.forEach((p, i) => { const qa = sm(.6, .8, t) * (1 - sm(2.4, 2.6, t)); if (qa > 0) { E.P.rune.add(p.clone().add(V(0, 5, 0)), .9, pl.core, qa * (.7 + .3 * Math.sin(t * 8 + i)), 9); E.addParts(1) } });
      E.post.vig; E.post.sat = Math.min(E.post.sat, 1 - .35 * a); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .08 * a);
      if (t > 2.5) { const rp = c.clone().add(V(-3, 2.4, 1.5)); E.burst(t, 2.5, { n: 10, seed: 310, pos: rp, speed: 5, drag: 3, life: .6, s0: .8, s1: 2, col: st === 'B' ? pl.dark : pl.smoke, kind: st === 'B' ? 'ink' : 'smoke', frames: 1, a: .9 }); E.ring(V(rp.x, .06, rp.z), lerp(.3, 2.4, eo(clamp((t - 2.5) / .3))), pl.main, 1 - clamp((t - 2.5) / .5), .1) }
    }, budget: 'שיא ~30 חלקיקי עשן גדולים, טבעת, decal אחד' };
  // AS4 latch dash: a 10-stud dash that grabs a ledge and climbs up (8)
  HITS.AS4 = [[.62, 0]];
  MOVES.AS4 = { L: 2.4, cam: [V(-1, 8, 19), V(1.2, 4.6, 0)], pose(t) {
    const k = sm(.2, .55, t), c = sm(.62, .95, t); const x = lerp(-5, 4.6, eo(k)) + c * .9, y = kf(t, [[0, 0], [.4, .6], [.55, 3.6], [.62, 4.2], [.95, 8.05], [2.4, 8.05]]);
    return { pos: V(x, y, 0), yaw: face, crouch: kf(t, [[0, .3], [.18, .7], [.25, .3], [.55, .4], [.95, .7], [1.2, .35]]), lean: kf(t, [[0, .2], [.25, .7], [.55, .3], [.8, .6], [1.2, .2]]), R: [kf(t, [[0, .3], [.4, 2.8], [.95, 2.4], [1.2, .5]]), .3, kf(t, [[0, .5], [.4, 2.9], [1.2, .6]]), .1], L: [kf(t, [[0, .3], [.5, 2.8], [.95, 2.6], [1.25, .5]]), .3, kf(t, [[0, .5], [.5, 2.9], [1.25, .6]]), .1], bR: 1.4, bL: 1.4, liftR: kf(t, [[.6, 0], [.75, .8], [.95, 0]]), liftL: kf(t, [[.7, 0], [.85, .8], [1, 0]]) } },
    fx(t, st) {
      const pl = PALf(st); for (let z = -6; z <= 6; z += 1.5) E.slab(V(6.6 + Math.abs(Math.sin(z * 3)) * .3, 0, z), 8, 1.5, z);
      if (win(t, .18, .7)) { for (let i = 0; i < 5; i++) { const tt = t - i * .04; if (tt < .2) break; const k = sm(.2, .55, tt); E.sphere(V(lerp(-5, 4.6, eo(k)), kf(tt, [[0, 0], [.4, .6], [.55, 3.6], [.62, 4.2]]) + 2.4, 0), 1, st === 'B' ? pl.dark : pl.main, .45 * (1 - i / 5), st === 'B' ? 1 : 0, 0, t, 2) }
        E.trail(t, .2, tt => { const k = sm(.2, .55, tt), y = kf(tt, [[0, 0], [.4, .6], [.55, 3.6], [.62, 4.2]]); return { a: V(lerp(-5, 4.6, eo(k)), y + .3, 0), b: V(lerp(-5, 4.6, eo(k)), y + 4, 0) } }, pl.hot, pl.main, 1 - sm(.6, .75, t)) }
      const g0 = t - .2; if (g0 > 0 && g0 < .6) { E.ring(V(-5, .06, 0), lerp(.4, 2.8, eo(clamp(g0 / .35))), pl.hot, 1.2 * (1 - g0 / .6), .1); E.burst(t, .2, { n: 10, seed: 401, pos: V(-5, .3, 0), dir: V(-1, .2, 0), spread: .6, speed: 7, drag: 3.5, life: .6, s0: .8, s1: 2.2, col: st === 'B' ? pl.dark : pl.smoke, kind: st === 'B' ? 'ink' : 'smoke', frames: 1, a: .8 }) }
      const gp = V(5.6, 8.05, 0); cut(t, .62, gp.clone().add(V(0, -.2, 0)), st, .7, 410, V(-1, 0, 0)); E.decal(st === 'A' ? 'clawmark' : st === 'B' ? 'crack' : 'hexsigil', V(5.66, 6.6, 0), 1.4, pl.main, sm(.62, .7, t) * (1 - sm(1.6, 2.2, t)), 1, 0, V(-1, 0, 0));
      E.rockBurst(t, .62, { n: 5, seed: 411, pos: V(5.6, 7.2, 0), speed: 2, up: 2, size: .14, life: 1.2 });
      const ta = t - .95; if (ta > 0 && ta < .7) { E.ring(V(5.6, 8.1, 0), lerp(.3, 2.2, eo(clamp(ta / .35))), pl.main, 1 - ta / .7, .1); E.burst(t, .95, { n: 6, seed: 420, pos: V(5.8, 8.3, 0), speed: 4, spread: .9, hemi: true, drag: 3, life: .6, s0: .6, s1: 1.6, col: pl.smoke, kind: 'smoke', frames: 1, a: .6 }) }
    }, budget: 'שיא ~26 חלקיקים, 5 צלליות, שובל גוף' };
  // AS5 shadow step: dash THROUGH a monster; the next hit within 3 s is an AMBUSH (+60%)
  HITS.AS5 = [[.42, 0], [1.3, 1]];
  MOVES.AS5 = { L: 2.6, cam: [V(.2, 5, 14.5), V(1, 2.2, 0)], pose(t) {
    const k = sm(.3, .5, t); const x = lerp(-3.2, 5.2, eo(k)); const turn = sm(.75, 1, t); const s = kf(t, [[1.1, .2], [1.3, 1.7, eo], [1.55, .5]]);
    return { pos: V(x - (t > 1.15 ? kf(t, [[1.15, 0], [1.3, .6, eo]]) : 0), 0, 0), yaw: lerp(face, -face, turn), crouch: kf(t, [[0, .35], [.28, .8], [.5, .55], [.75, .45], [1.1, .7], [1.3, .55], [2, .4]]), lean: kf(t, [[0, .2], [.3, .8], [.55, .35], [1.1, .5], [1.3, .7], [2, .25]]), R: [.3 + s * .9, .25, .5 + s * .8, .1], L: [kf(t, [[0, .3], [.3, 2.4], [.55, .4]]), .5, kf(t, [[0, .5], [.3, 2.4], [.55, .6]]), .3], bR: .4 + s, bL: 1.3 } },
    fx(t, st) {
      const pl = PALf(st); const ep = V(2, 0, 0); E.enemy(0, ep, -Math.PI / 2 + kf(t, [[.42, 0], [.9, .6]]), 0, kf(t, [[.42, 0], [.5, .15, eo], [.8, 0], [1.3, 0], [1.45, .45, eo], [2.2, .1]]));
      if (win(t, .28, .62)) { for (let i = 0; i < 6; i++) { const tt = t - i * .035; if (tt < .3) break; const k = sm(.3, .5, tt); E.sphere(V(lerp(-3.2, 5.2, eo(k)), 2.3, 0), 1, st === 'B' ? pl.dark : pl.main, .5 * (1 - i / 6), st === 'B' ? 1 : .3, 0, t, 2.1) }
        E.beam(V(-3.2, 2.4, 0), V(lerp(-3.2, 5.2, eo(sm(.3, .5, t))), 2.4, 0), 1.6, pl.main, 1 - sm(.5, .62, t), t, st === 'B' ? 1 : 0); E.beam(V(-3.2, 2.4, 0), V(lerp(-3.2, 5.2, eo(sm(.3, .5, t))), 2.4, 0), .3, pl.core, 1 - sm(.5, .62, t), t) }
      cut(t, .42, ep.clone().add(V(0, 2.6, 0)), st, .6, 510, V(0, 0, 1));
      // ambush charge: his blades burn brighter until the strike
      const amb = sm(.6, .8, t) * (1 - sm(1.3, 1.35, t)); if (amb > 0) { for (let i = 0; i < 2; i++) { E.P.glow.add(tipPos(i), 1.6, pl.main, .5 * amb); E.P.star.add(tipPos(i), .8, pl.core, amb, Math.floor(t * 20) % 16) } E.addParts(4); E.hero.weapons.forEach(w => w.glow += 2 * amb); E.decal(st === 'A' ? 'clawmark' : st === 'B' ? 'crack' : 'hexsigil', V(4.6, .04, 0), 1.6, pl.main, amb, 1, t) }
      const P_ = tt => E.poseHero(this.pose(tt)); if (win(t, 1.15, 1.45)) bladeTrails(t, .12, st, [1], P_, 1 - sm(1.38, 1.45, t));
      cut(t, 1.3, ep.clone().add(V(.5, 2.7, 0)), st, 1.5, 520, V(1, 0, 0)); E.burst(t, 1.3, { n: 1, seed: 521, pos: ep.clone().add(V(.5, 2.7, 0)), speed: 0, life: .35, s0: 2.6, s1: 4, col: pl.core, kind: 'flash', frames: 1, a: .7 });
    }, budget: 'שיא ~42 חלקיקים במארב, 6 צלליות, קרן אחת' };
  // AS6 venom fan: thrown knives in a fan, poison stacks (max 5) and spreads
  HITS.AS6 = [[.62, 1]];
  MOVES.AS6 = { L: 2.8, cam: [V(-2.5, 8, 14.5), V(1.2, 1.6, 0)], pose(t) { const s = kf(t, [[0, .3], [.35, 2.2], [.5, .9, eo], [1.4, .5]]); return { pos: SH.clone().add(V(-1.4, 0, 0)), yaw: face, crouch: kf(t, [[0, .35], [.4, .6], [1.4, .4]]), lean: kf(t, [[0, .2], [.35, -.1], [.5, .45, eo], [1.4, .25]]), twist: kf(t, [[0, 0], [.35, .5], [.5, -.4, eo], [1.2, 0]]), R: [s, .6 - s * .15, s * 1.05, .2, 0, kf(t, [[.35, .5], [.5, -.8, eo]])], L: [.4, .4, .6, .2], bR: 1.1, bL: 1.2 } },
    fx(t, st) {
      const pl = PALf(st); const o = V(-3.4, 2.6, 0); const tg = [V(3, 0, -3), V(3.6, 0, 0), V(3, 0, 3)];
      tg.forEach((p, i) => E.enemy(i, p, -Math.PI / 2 + (i - 1) * .4, 0, -kf(t, [[.62, 0], [.75, .25, eo], [1.3, .05]])));
      for (let i = -2; i <= 2; i++) { const end = V(4, 2.6, i * 2.2); const hit = Math.abs(i) !== 2 ? 1 : 0; const tgt = hit ? tg[i + 1].clone().add(V(-.4, 2.6, 0)) : end.clone().add(V(4, -1, i)); const tl = .62 + Math.abs(i) * .02;
        if (win(t, .45, tl + (hit ? 0 : .2))) { const k = clamp((t - .45) / (tl - .45)); const p = o.clone().lerp(tgt, k); const d = tgt.clone().sub(o).normalize();
          E.rock(p, .14, t * 30, Math.atan2(d.x, d.z), 0, 3); E.trail(t, .08, tt => { const kk = clamp((tt - .45) / (tl - .45)); const q = o.clone().lerp(tgt, kk); return { a: q.clone().add(V(0, .12, 0)), b: q.clone().add(V(0, -.12, 0)) } }, pl.hot, pl.main, 1);
          E.P[st === 'B' ? 'ink' : st === 'A' ? 'ember' : 'shard'].add(p, st === 'B' ? .5 : .25, st === 'B' ? pl.dark : pl.core, 1, Math.floor(t * 20) % 16, t * 9); E.addParts(1) }
        if (hit) cut(t, tl, tgt, st, .65, 600 + i * 7, V(-1, 0, 0)) }
      // poison: stack pips above each target, dripping venom, then it spreads in a ring
      tg.forEach((p, i) => { const pa = sm(.7, .85, t) * (1 - sm(2.4, 2.8, t)); if (pa <= 0) return; const stacks = 2 + i % 2 + (t > 1.5 ? 1 : 0);
        for (let s = 0; s < stacks; s++) { E.P.glow.add(p.clone().add(V(0, 4.8, (s - (stacks - 1) / 2) * .45)), .45, pl.main, pa); E.P.star.add(p.clone().add(V(0, 4.8, (s - (stacks - 1) / 2) * .45)), .4, pl.core, pa * .8, 7) } E.addParts(stacks * 2);
        E.burst(t, Math.floor(t / .35) * .35, { n: 2, seed: 640 + i + Math.floor(t / .35), pos: p.clone().add(V(-.3, 2.8, 0)), speed: .4, grav: -6, life: .6, s0: .2, s1: .1, col: pl.hot, col2: pl.acc, kind: st === 'B' ? 'ink' : 'ember', frames: st === 'B' ? 1 : 0, a: pa });
        E.sphere(p.clone().add(V(0, 2.2, 0)), 1.9, pl.main, pa * .35 * (.7 + .3 * Math.sin(t * 6 + i)), 0, st === 'C' ? 1 : 0, t, 1.3) });
      const sp = t - 1.6; if (sp > 0 && sp < .7) { E.ring(V(3.6, .06, 0), lerp(.5, 5, eo(sp / .7)), pl.main, 1 - sp / .7, .1); E.decal(st === 'A' ? 'clawmark' : st === 'B' ? 'crack' : 'starsigil', V(3.6, .04, 0), 3.6, pl.main, (1 - sp / .7), 1, 1) }
    }, budget: 'שיא ~45 חלקיקים, 5 סכינים עם שובל, 3 מוני רעל' };
  // AS7 death mark: blink to a monster and strike: x3 under 35% health, +15% per poison; a kill resets it
  HITS.AS7 = [[.75, 1]];
  MOVES.AS7 = { L: 2.9, cam: [V(-1, 5.2, 15), V(.8, 2.4, 0)], pose(t) { const there = t > .55; const s = kf(t, [[.6, .2], [.75, 1.9, eo], [1.1, .6]]);
    return { pos: there ? V(1.3, kf(t, [[.55, 1.8], [.75, 0, eo]]), 0) : V(-5.5, 0, 0), yaw: face, hide: t > .45 && t < .55, crouch: kf(t, [[0, .35], [.4, .7], [.6, .2], [.75, .8, eo], [1.6, .4]]), lean: kf(t, [[0, .25], [.4, .5], [.6, -.2], [.75, .7, eo], [1.6, .25]]), R: [.3 + s * .95, .2, .5 + s * .9, .05], L: [.3 + s * .9, .2, .5 + s * .85, .05], bR: .4 + s, bL: .4 + s, pitch: there ? -kf(t, [[.55, .5], [.75, 0]]) : 0 } },
    fx(t, st) {
      const pl = PALf(st); const ep = V(3.2, 0, 0); const dead = sm(1.25, 1.6, t); E.enemy(0, ep, -Math.PI / 2, -dead * 1.5, 0, 1 - sm(1.9, 2.3, t) * .999);
      const mk = sm(0, .3, t) * (1 - sm(.75, .9, t)); if (mk > 0) { const mp = ep.clone().add(V(0, 5.3, 0)); E.decal(st === 'A' ? 'clawmark' : st === 'B' ? 'crack' : 'hexsigil', mp, 1.1 + .1 * Math.sin(t * 9), pl.main, mk * 1.4, 1, t, E.cam.position.clone().sub(mp)); E.P.glow.add(mp, 2, pl.main, .5 * mk); E.ring(mp, 1.2, pl.hot, mk, .1, E.cam.position.clone().sub(mp)); E.addParts(1); E.post.sat = Math.min(E.post.sat, 1 - .3 * mk) }
      for (const [p, t0] of [[V(-5.5, 2.4, 0), .45], [V(1.3, 4, 0), .55]]) { const age = t - t0; if (age > 0 && age < .5) { E.sphere(p, lerp(1.8, .2, eo(clamp(age / .15))) * (t0 < .5 ? 1 : 0) + lerp(.2, 1.6, eo(clamp(age / .2))) * (t0 > .5 ? 1 - age / .5 : 0), st === 'B' ? pl.dark : pl.main, (1 - age / .5), st === 'B' ? 1 : .4, 0, t, 1.5); E.burst(t, t0, { n: 10, seed: 700 + t0 * 10, pos: p, speed: 6, drag: 3, life: .5, s0: .6, s1: .1, col: pl.hot, kind: st === 'B' ? 'ink' : 'ember', frames: st === 'B' ? 1 : 0, a: 1.2 }) } }
      if (win(t, .45, .6)) E.beam(V(-5.5, 2.4, 0), V(1.3, 4, 0), 1.2, pl.main, 1 - sm(.55, .6, t), t, 1);
      const P_ = tt => E.poseHero(this.pose(tt)); if (win(t, .6, .9)) bladeTrails(t, .14, st, [0, 1], P_, 1 - sm(.82, .9, t));
      const hp = ep.clone().add(V(-.3, 2.7, 0)); cut(t, .75, hp, st, 1.8, 710, V(-1, .2, 0)); airSlash(t, .78, hp, st, 2.4, -.7, 711, .6); airSlash(t, .8, hp, st, 2.4, .7, 712, .6);
      if (t > .75 && t < 1.4) { E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .25 * (1 - (t - .75) / .65)) }
      // kill: the body bursts into smoke, the skill resets (a ring snaps back into his hands)
      if (t > 1.6) { E.burst(t, 1.6, { n: 14, seed: 720, pos: ep.clone().add(V(0, 1.4, 0)), speed: 4, drag: 2, life: 1.1, s0: 1.4, s1: 3, col: st === 'B' ? pl.dark : pl.smoke, kind: st === 'B' ? 'ink' : 'smoke', frames: 1, a: .9 }); E.crunch(t, 1.6, ep.clone().add(V(0, 1.4, 0)), st, .8, 721) }
      const rk = clamp((t - 1.9) / .3); if (rk > 0 && rk < 1) { const c = V(1.3, 2.3, 0); E.ring(c, lerp(3, .3, eo(rk)), pl.core, 1.3 * (1 - rk * .5), .12, V(1, 0, 0)); E.P.glow.add(c, 2 * (1 - rk), pl.main, .6); E.addParts(1) }
      if (t > 2.2) E.crunch(t, 2.2, V(1.3, 2.3, 0), st, .4, 730);
    }, budget: 'שיא ~50 חלקיקים במכה, 2 חתכים גדולים באוויר, decal סימון' };
}
const INFO = [
  { id: 'AS1', name: 'ארבע דקירות', kit: 'Combo: Four Stabs', desc: 'ארבע דקירות מהירות בתנועה אחת, יד ימין ושמאל לסירוגין. האחרונה חזקה.' },
  { id: 'AS2', name: 'דקירה בגב (טעינה)', kit: 'Backstab', desc: 'טעינה קצרה, ריצה מסביב לאויב ודקירה בגב. בגב זה 60 נזק ונשארת נקודת תורפה.' },
  { id: 'AS3', name: 'ענן עשן', kit: 'Smoke: Vanish', desc: 'ענן עשן ברדיוס 10. המתנקש נעלם, והאויבים מאבדים אותו לשתי שניות.' },
  { id: 'AS4', name: 'זינוק ותפיסה', kit: 'Escape: Latch', desc: 'זינוק של 10 צעדים, תפיסה של קצה הקיר וטיפוס למעלה.' },
  { id: 'AS5', name: 'צעד צל', kit: 'Shadow Step (רמה 5)', desc: 'זינוק דרך האויב. המכה הבאה תוך 3 שניות היא מארב: פלוס 60%.' },
  { id: 'AS6', name: 'מניפת ארס', kit: 'Venom Fan (רמה 15)', desc: 'סכינים מורעלות במניפה. הרעל נערם (עד 5) ומתפשט כשהאויב מת.' },
  { id: 'AS7', name: 'סימן מוות', kit: 'Death Mark (רמה 30)', desc: 'קפיצה לאויב ומכה. פי 3 על אויב חלש, והריגה מאפסת את המהלך.' },
];
const STYLES = { A: ['ירח דם', 'חתכים בצורת סהר אדום שנשארים באוויר, טיפות כהות נופלות, וסימני טפרים על הרצפה.'], B: ['דיו צללים', 'פיצוצי דיו שחור, זרועות צל שמצליפות, והצבעים נשאבים מהמסך.'], C: ['להב מבריק', 'חתכי X דקים ולבנים שקופאים באוויר, רסיסי זכוכית, וקו הבזק לבן וחד.'] };
export default { key: 'assassin', he: 'המתנקש', weapons: [{ key: 'bladeL', scale: 2.4, rough: .35, metal: .7, base: .15 }, { key: 'bladeR', scale: 2.4, rough: .35, metal: .7, base: .15 }], placeWeapons, idlePose, aura, windup, pals, ways, defaultWay: 'crimson', MOVES, HITS, INFO, STYLES, setup, glowCell: 3, ways, tipPos, midPos };
