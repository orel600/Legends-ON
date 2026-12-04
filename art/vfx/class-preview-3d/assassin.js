// ASSASSIN v2 (Orel 12-04: apply today's feedback): new big daggers (dagger.js, 3 options), real 3D effects, and for EVERY move
// three genuinely different takes, each with its own mechanic: A blood moon (crescents that hang, stack and collapse),
// B shadow ink (chains, ink pools, decoys, pulls), C razor glint (frozen cuts, glass blinks, delayed bursts).
// Moves from AssassinKitConfig (Four Stabs, Backstab, Smoke, Latch dash) + ClassSkillConfig (Shadow Step, Venom Fan, Death Mark).
import { buildDagger, DAGGERS, TIP_Y } from './dagger.js';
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
const tipPos = i => E.wpt(i, 0, TIP_Y * .96, 0), midPos = i => E.wpt(i, 0, TIP_Y * .4, 0);
// ---------------- daggers (new models, 3 options) ----------------
const DAGS = {}; let DAGK = 'A';
function installDaggers() {
  if (DAGS.A) return; const glow = new E.THREE.MeshStandardMaterial({ color: 0x300408, roughness: .4, metalness: .2, emissive: 0xff1a2e, emissiveIntensity: 1.4, flatShading: true });
  E.hero.weapons.forEach((w, i) => { for (const c of w.grp.children) c.visible = false; // hide the old blade FBX
    for (const k of Object.keys(DAGGERS)) { const d = buildDagger(E.THREE, { variant: k, glow, mirror: i === 0 }); d.group.visible = false; w.grp.add(d.group); (DAGS[k] = DAGS[k] || []).push(d.group) }
    w.mats = [glow]; w.base = .5 });
  setDagger(DAGK);
}
function setDagger(k) { DAGK = k; for (const [kk, gs] of Object.entries(DAGS)) for (const g of gs) g.visible = kk === k }
const daggerOptions = { cur: () => DAGK, set: setDagger, list: Object.entries(DAGGERS).map(([k, v]) => [k, 'פגיון ' + k + ' ' + v.he.split(':')[0]]) };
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
// ---------------- shared pieces for the new takes ----------------
// an afterimage of the assassin (a stretched sphere ghost), a shadow decoy (ink body, head, red eyes), a frozen X cut
const GP = p => ({ pos: p, yaw: face, crouch: .55, lean: .65, R: [.4, .5, 1.2, .2], L: [.4, .5, 1.2, .2], bR: 1.3, bL: 1.3, liftL: .2 });
function ghost(p, a, st, s = 1, pose = null) { const pl = PALf(st); const po = pose || GP(p); E.afterimage(po, st === 'B' ? pl.dark : st === 'C' ? pl.core : pl.main, (st === 'B' ? .75 : st === 'C' ? .16 : .38) * a, st === 'B') }
function decoy(t, p, a, st, seed = 1) { const { V, P } = E; const pl = PALf(st); if (a <= .01) return; const sw = Math.sin(t * 5 + seed) * .1;
  E.afterimage({ pos: p, yaw: face, crouch: .45 + sw, lean: .35, twist: sw, R: [.3, .5, .6, .2], L: [.6, .4, .4, .2], bR: 1.3, bL: 1.3 }, pl.dark, .85 * a, true);
  E.afterimage({ pos: p, yaw: face, crouch: .45 + sw, lean: .35, twist: sw, R: [.3, .5, .6, .2], L: [.6, .4, .4, .2], bR: 1.3, bL: 1.3 }, pl.main, .07 * a);
  const f = V(Math.sin(face), 0, Math.cos(face)); for (const dz of [-.13, .13]) { P.flash.add(p.clone().add(V(0, 4.82, dz)).addScaledVector(f, .32), .28, pl.hot, a, 0) }
  P.ink.add(p.clone().add(V(0, .4, 0)), 2.4, pl.dark, .55 * a, Math.floor(t * 12 + seed) % 16, t); E.decal('crack', p.clone().setY(.03), 1.1, pl.main, .6 * a, 1, seed); E.addParts(3) }
function xcut(t, pos, size, a, st, roll = 0) { const { V } = E; const pl = PALf(st); if (a <= .01) return; const n = E.cam.position.clone().sub(pos).normalize(); const u = V(0, 1, 0).applyAxisAngle(n, roll + .78), w = u.clone().cross(n).normalize();
  for (const d of [u, w]) { E.beam(pos.clone().addScaledVector(d, -size), pos.clone().addScaledVector(d, size), .22, pl.core, 1.3 * a, t); E.beam(pos.clone().addScaledVector(d, -size * 1.1), pos.clone().addScaledVector(d, size * 1.1), .6, pl.main, .5 * a, t) }
  E.P.star.add(pos, .9 * size, pl.core, a, Math.floor(t * 20) % 16); E.addParts(1) }
const decalK = st => st === 'A' ? 'clawmark' : st === 'B' ? 'crack' : 'hexsigil';
function setup(api) {
  E = api; const { V, kf, eo, ei, win, sm, clamp, lerp, TAU } = E; SH = V(-2.6, 0, 0); installDaggers();
  // ======== AS1 four stabs (hits 0.3 / 0.55 / 0.8 / 1.05) ========
  // A blood crescents: every stab leaves a crescent hanging round the target, the 4th collapses all of them into it (bleed burst)
  // B shadow pins: every stab drives a black chain from the target into the floor, the 4th yanks it down onto its knees
  // C frozen cuts: time stops, each stab freezes a white X in the air with no reaction, the 4th sets all four off at once
  HITS.AS1 = [[.3, 0], [.55, 0], [.8, 0], [1.05, 1]];
  MOVES.AS1 = { L: 2.3, cam: [V(-.6, 4.4, 12.5), V(.2, 2.6, 0)], pose(t) {
    const th = h => kf(t, [[0, .3], [h - .12, .2], [h, 1.55, eo], [h + .1, .4]]);
    const R = Math.max(th(.3), th(.8)), L = Math.max(th(.55), th(1.05));
    return { pos: SH.clone().add(V(kf(t, [[0, 0], [.3, .35], [.55, .6], [.8, .9], [1.05, 1.3], [1.9, 1.3], [2.3, 0]]), 0, 0)), yaw: face, crouch: kf(t, [[0, .35], [1.05, .55], [1.6, .4]]), lean: kf(t, [[0, .2], [.3, .35], [1.05, .45], [1.7, .25]]),
      twist: kf(t, [[0, 0], [.3, -.35, eo], [.55, .35, eo], [.8, -.35, eo], [1.05, .4, eo], [1.6, 0]]), R: [.3 + R * .9, .25 - R * .1, .5 + R * .7, .1], L: [.3 + L * .9, .25 - L * .1, .5 + L * .7, .1], bR: .4 + R * .9, bL: .4 + L * .9, liftL: .15 } },
    fx(t, st) {
      const pl = PALf(st), ep = V(1.9, 0, 0), C = ep.clone().add(V(0, 2.6, 0)); const P_ = tt => E.poseHero(this.pose(tt, st));
      const pts = [V(-.5, 2.4, .3), V(-.5, 2.9, -.3), V(-.5, 2.3, -.35), V(-.5, 2.8, .3)].map(d => ep.clone().add(d));
      HITS.AS1.forEach(([h], j) => { if (win(t, h - .14, h + .12)) bladeTrails(t, .12, st, [j % 2 ? 0 : 1], P_, sm(h - .14, h - .06, t) * (1 - sm(h + .04, h + .12, t))) });
      if (st === 'A') {
        E.enemy(0, ep.clone().add(V(kf(t, [[1.05, 0], [1.3, .9, eo]]), 0, 0)), -Math.PI / 2, 0, kf(t, [[0, 0], [.3, .12, eo], [.55, -.12, eo], [.8, .12, eo], [1.05, -.45, eo], [1.9, 0]]));
        HITS.AS1.forEach(([h, b], j) => { if (b) return; cut(t, h, pts[j], st, .5, 20 + j * 9, V(-1, .1, 0));
          // the crescent hangs and orbits the target until the 4th stab pulls it in
          const age = t - h; if (age < .05 || t > 1.2) return; const an = j * 2.1 + age * 2.2, k = t > 1.0 ? eo(clamp((t - 1.0) / .07)) : 0;
          const hp = C.clone().add(V(Math.cos(an) * 1.6 - .2, Math.sin(an * .7) * .6 + j * .15, Math.sin(an) * 1.6)).lerp(C, k); airSlash(t, t - .12, hp, st, .9 * (1 - k * .6), an, 30 + j, .6) });
        cut(t, 1.05, C.clone().add(V(-.3, 0, 0)), st, 1.3, 47, V(-1, .1, 0)); E.burst(t, 1.07, { n: 18, seed: 48, pos: C, speed: 8, drag: 2, grav: -12, life: .9, s0: .26, s1: .08, col: pl.hot, col2: pl.acc, kind: 'ember', a: 1.4, stretch: 2 });
        // bleed pips: one per stab, they burst on the 4th
        for (let j = 0; j < 3; j++) if (t > HITS.AS1[j][0] && t < 1.05) { E.P.glow.add(ep.clone().add(V(0, 5, (j - 1) * .45)), .5, pl.main, 1); E.P.flash.add(ep.clone().add(V(0, 5, (j - 1) * .45)), .3, pl.hot, 1, 0); E.addParts(2) }
      } else if (st === 'B') {
        const yank = t > 1.05 ? eo(clamp((t - 1.05) / .25)) : 0; E.enemy(0, ep.clone().add(V(0, -.7 * yank, 0)), -Math.PI / 2, -.35 * yank, Math.sin(t * 30) * .03 * (t > .3 && t < 1.05 ? 1 : 0));
        const anchors = [V(1.2, 0, 2.6), V(1.4, 0, -2.6), V(4.4, 0, 1.9), V(4.6, 0, -1.9)].map(d => ep.clone().add(d).sub(V(1.9 - ep.x + ep.x - 1.9, 0, 0)));
        HITS.AS1.forEach(([h, b], j) => { cut(t, h, pts[j], st, b ? 1.2 : .5, 20 + j * 9, V(-1, .1, 0));
          if (b || t < h) return; const k = eo(clamp((t - h) / .12)); const a0 = pts[j].clone().lerp(C, .5).add(V(0, -.6 * yank, 0)), a1 = anchors[j].clone().setY(0);
          E.chain(a0, a0.clone().lerp(a1, k), (1 - yank) * .25, t); if (k > .99 && t < h + .3) { E.burst(t, h + .12, { n: 6, seed: 60 + j, pos: a1, speed: 3, spread: .8, hemi: true, drag: 3, life: .6, s0: .7, s1: 1.6, col: pl.dark, kind: 'ink', frames: 1, a: .9 }); E.decal('crack', a1.clone().setY(.03), 1, pl.main, 1 - sm(1.8, 2.2, t), 1, j) } });
        if (yank > 0 && t < 1.9) { const a = 1 - sm(1.4, 1.9, t); E.beam(ep.clone().setY(0), ep.clone().setY(4.5 * yank), 2.2, pl.dark, a, t, 1); E.post.sat = Math.min(E.post.sat, 1 - .5 * a); E.decal('crack', ep.clone().setY(.03), 2.6, pl.main, a, 1, 2) }
      } else {
        const go = t > 1.05 ? 1 : 0; E.enemy(0, ep.clone().add(V(go * kf(t, [[1.05, 0], [1.25, 1.6, eo]]), go * kf(t, [[1.05, 0], [1.25, .8, eo], [1.6, 0, ei]]), 0)), -Math.PI / 2, 0, go * -kf(t, [[1.05, 0], [1.3, 1.1, eo], [2, .8]]));
        const stop = sm(.28, .34, t) * (1 - sm(1.05, 1.1, t)); E.post.sat = Math.min(E.post.sat, 1 - .7 * stop); E.post.bri = Math.max(E.post.bri, .06 * stop); E.post.tint.copy(pl.core); E.post.tintAmt = Math.max(E.post.tintAmt, .08 * stop);
        HITS.AS1.forEach(([h, b], j) => { if (t >= h && t < 1.05) xcut(t, pts[j], .75, sm(h, h + .04, t), st, j * .5); if (!b) { E.P.star.add(pts[j], .8, pl.core, t > h && t < h + .08 ? 1 : 0, 3); E.addParts(1) } });
        pts.forEach((p, j) => { cut(t, 1.05 + j * .025, p, st, .8, 70 + j * 5, V(-1, .1, 0)) });
        if (t > 1.05 && t < 1.25) E.beam(C.clone().add(V(-3, -1, -3)), C.clone().add(V(3, 1, 3)), .3, pl.core, 1.5 * (1 - (t - 1.05) / .2), t);
      }
    }, budget: 'שיא ~40 חלקיקים, 4 חתכים/שרשראות, decal אחד' };
  // ======== AS2 backstab (charge 0.6 s, hit 1.05 in the back) ========
  // A blood orbit: a full circle round the target leaves a ring of crescents, the stab in the back tightens the ring (bleed)
  // B shadow dive: he sinks into his own shadow, the ink slides under the target and he rises behind it
  // C glass blinks: three instant blinks in a zigzag, each leaving shattered glass, the last one behind it
  HITS.AS2 = [[1.05, 1]];
  const ep2 = V(2.4, 0, 0);
  const pos2 = (t, st) => { if (t < .62) return SH.clone();
    if (st === 'A') { const k = sm(.62, .95, t), an = lerp(Math.PI, -Math.PI * .02, eo(k)) - (1 - k) * 0; const a2 = Math.PI + eo(k) * (TAU - Math.PI) * 1.0; return ep2.clone().add(V(Math.cos(a2) * 2.3, 0, -Math.sin(a2) * 2.3)) }
    if (st === 'B') return t < .95 ? SH.clone() : ep2.clone().add(V(2.2, 0, 0));
    const B = [SH.clone(), V(-.2, 0, 2.6), V(1.2, 0, -2.6), ep2.clone().add(V(2.2, 0, 0))]; const i = t < .72 ? 0 : t < .82 ? 1 : t < .92 ? 2 : 3; return B[i] };
  MOVES.AS2 = { L: 2.8, cam: [V(-.5, 5, 14), V(1, 2, 0)], pose(t, st) {
    const p = pos2(t, st); const yaw = t < .62 ? face : Math.atan2(ep2.x - p.x, ep2.z - p.z); const s = kf(t, [[.9, .2], [1.05, 1.7, eo], [1.3, .5]]);
    const hide = st === 'B' ? t > .66 && t < .95 : st === 'C' ? (t > .7 && t < .72) || (t > .8 && t < .82) || (t > .9 && t < .92) : false;
    return { pos: p.clone().add(V(0, st === 'B' ? -kf(t, [[.55, 0], [.66, 1.6, ei]]) * (t < .95 ? 1 : 0) - (t >= .95 ? kf(t, [[.95, 1.6], [1.03, 0, eo]]) : 0) : 0, 0)), yaw, hide, crouch: kf(t, [[0, .35], [.6, .75], [.7, .45], [1.05, .6], [1.8, .4]]), lean: kf(t, [[0, .2], [.6, .5], [1.05, .55], [1.8, .25]]), R: [.3 + s * .9, .25, .5 + s * .8, .1], L: [kf(t, [[0, .3], [.6, 1.8], [.7, .5]]), .4, kf(t, [[0, .5], [.6, 2], [.7, .6]]), .2], bR: .4 + s, bL: 1.2, liftL: .2 } },
    fx(t, st) {
      const pl = PALf(st), ep = ep2; E.enemy(0, ep, -Math.PI / 2, 0, t > 1.05 ? -kf(t, [[1.05, 0], [1.2, -.5, eo], [2, -.1]]) : 0);
      if (t < .66) { const k = sm(0, .6, t); for (let i = 0; i < 2; i++) { const p = tipPos(i); E.P.glow.add(p, .6 + 1.4 * k, pl.main, .4 * k); E.sphere(p, .1 + .3 * k, pl.main, k, 1, 0, t, 1) } E.post.sat = Math.min(E.post.sat, 1 - .3 * k); E.addParts(2) }
      const P_ = tt => E.poseHero(this.pose(tt, st)); if (win(t, .92, 1.2)) bladeTrails(t, .12, st, [1], P_, 1 - sm(1.1, 1.2, t));
      const hp = ep.clone().add(V(.5, 2.6, 0));
      if (st === 'A') {
        if (win(t, .6, 1.05)) { for (let i = 1; i < 7; i++) { const tt = t - i * .045; if (tt < .62) break; ghost(pos2(tt, st), 1 - i / 6, st, 1, MOVES.AS2.pose(tt, st)) } }
        for (let i = 0; i < 6; i++) { const t0 = .65 + i * .05; if (t < t0) continue; const p = pos2(t0, st).add(V(0, 2.4, 0)); const k = t > 1.05 ? eo(clamp((t - 1.05) / .15)) : 0; airSlash(t, t - .1, p.lerp(hp, k), st, 1.1 * (1 - .5 * k), i * 1.1, 80 + i, .6); if (t > 1.25) break }
        cut(t, 1.05, hp, st, 1.4, 210, V(1, 0, 0));
        const bl = sm(1.2, 1.3, t) * (1 - sm(2.4, 2.8, t)); if (bl > 0) E.burst(t, Math.floor(t / .2) * .2, { n: 3, seed: 230 + Math.floor(t / .2), pos: ep.clone().add(V(.4, 2.6, 0)), speed: .6, grav: -8, life: .6, s0: .2, s1: .08, col: pl.hot, col2: pl.acc, kind: 'ember', a: bl });
      } else if (st === 'B') {
        const pool = sm(.5, .62, t) * (1 - sm(.95, 1.2, t)), pool2 = sm(.85, .95, t) * (1 - sm(1.3, 1.7, t)), k = sm(.66, .92, t);
        if (pool > 0) { E.decal('crack', SH.clone().setY(.03), 1.8, pl.main, pool, 1, 1); E.sphere(SH.clone().setY(.05), 1.6 * pool, pl.dark, pool, 1, 0, t, .04) }
        if (pool2 > 0) { const q = ep.clone().add(V(2.2, 0, 0)); E.decal('crack', q.clone().setY(.03), 1.8, pl.main, pool2, 1, 2); E.sphere(q.clone().setY(.05), 1.6 * pool2, pl.dark, pool2, 1, 0, t, .04);
          E.burst(t, .95, { n: 12, seed: 240, pos: q.clone().setY(.5), dir: V(0, 1, 0), spread: .35, speed: 7, drag: 2, life: .7, s0: .8, s1: 1.8, col: pl.dark, kind: 'ink', frames: 1, a: 1 }) }
        if (k > 0 && k < 1) { const x = lerp(SH.x, ep.x + 2.2, ei(k)); E.trail(t, .2, tt => { const kk = sm(.66, .92, tt); const xx = lerp(SH.x, ep.x + 2.2, ei(kk)); return { a: V(xx, .05, -.8), b: V(xx, .05, .8) } }, pl.main, pl.dark, 1); E.P.ink.add(V(x, .3, 0), 1.8, pl.dark, .9, Math.floor(t * 16) % 16, t); E.addParts(1);
          if (Math.abs(x - ep.x) < 1) { E.post.sat = Math.min(E.post.sat, .4) } }
        cut(t, 1.05, hp, st, 1.4, 210, V(1, 0, 0));
        const wk = sm(1.2, 1.35, t) * (1 - sm(2.4, 2.8, t)); if (wk > 0) { const wp = ep.clone().add(V(.7, 2.8, 0)); E.chain(wp, wp.clone().add(V(1.2, -2.8, .4)), .2, t); E.decal('crack', wp, 1, pl.main, wk * 1.3, 1, t * .5, V(1, 0, 0)) }
      } else {
        const B = [SH.clone(), V(-.2, 0, 2.6), V(1.2, 0, -2.6), ep.clone().add(V(2.2, 0, 0))];
        [.71, .81, .91].forEach((tb, i) => { const age = t - tb; if (age < 0 || age > .5) return; const a = B[i].clone().add(V(0, 2.3, 0)), b = B[i + 1].clone().add(V(0, 2.3, 0));
          if (age < .12) { E.beam(a, b, .25, pl.core, 1.5 * (1 - age / .12), t); E.beam(a, b, .9, pl.main, .5 * (1 - age / .12), t) }
          ghost(B[i], 1 - age / .5, st); E.burst(t, tb, { n: 10, seed: 250 + i, pos: a, speed: 7, drag: 3, grav: -6, life: .5, s0: .3, s1: .1, col: pl.core, col2: pl.main, kind: 'shard', a: 1.3, spin: 8 }) });
        cut(t, 1.05, hp, st, 1.5, 210, V(1, 0, 0));
        const wk = sm(1.2, 1.35, t) * (1 - sm(2.4, 2.8, t)); if (wk > 0) { const wp = ep.clone().add(V(.7, 2.8, 0)); E.decal('hexsigil', wp, 1.1, pl.main, wk * 1.3, 1, t, V(1, 0, 0)); xcut(t, wp.clone().add(V(.1, 0, 0)), .5, wk * (.6 + .4 * Math.sin(t * 12)), st) }
      }
    }, budget: 'שיא ~40 חלקיקים, 6 צלליות, נקודת תורפה על הגב' };
  // ======== AS3 smoke (hit 0.32, he is gone for 2 s) ========
  // A blood mist: a red mist; while he is inside, unseen crescents keep cutting whoever stands in it
  // B ink decoys: he melts into the floor and three shadow decoys stand up; the enemies attack them and they burst into ink
  // C flashbang: a white flash blinds everyone, stars spin over their heads (stunned) and he is gone along a white line
  HITS.AS3 = [[.32, 1]];
  MOVES.AS3 = { L: 3.2, cam: [V(-.6, 7, 17), V(0, 1.6, 0)], pose(t, st) { const hide = t > .4 && t < 2.5; return { pos: SH.clone().add(V(t > 2.5 ? -3 : 0, 0, t > 2.5 ? 1.5 : 0)), yaw: face, crouch: kf(t, [[0, .35], [.3, .9], [.4, .5], [2.5, .9], [2.8, .4]]), lean: .3, R: [.3, .5, .4, .3], L: [kf(t, [[0, .4], [.25, 1.6], [.35, .3]]), .4, .6, .2], bR: 1.2, bL: 1.2, hide } },
    fx(t, st) {
      const pl = PALf(st), c = SH.clone(); const ens = [V(3.4, 0, -1), V(4.6, 0, 1.8)];
      E.crunch(t, .32, c.clone().add(V(0, 2, 0)), st, .9, 302);
      const rp = c.clone().add(V(-3, 2.4, 1.5)); if (t > 2.5) E.burst(t, 2.5, { n: 10, seed: 310, pos: rp, speed: 5, drag: 3, life: .6, s0: .8, s1: 2, col: st === 'B' ? pl.dark : pl.smoke, kind: st === 'B' ? 'ink' : 'smoke', frames: 1, a: .9 });
      if (st === 'A') {
        const a = sm(.3, .5, t) * (1 - sm(2.5, 3.1, t)); cloud(t, .3, c.clone().add(V(2.4, 0, .3)), st, 5, a);
        const hits = [[1.0, 0], [1.35, 1], [1.7, 0], [2.05, 1]]; ens.forEach((p, i) => E.enemy(i, p, -Math.PI / 2 + Math.sin(t * 2.5 + i * 2) * .9 * (t > .5 && t < 2.6 ? 1 : 0), 0, hits.reduce((m, [h, e]) => e === i && t > h ? Math.max(m, .35 * Math.exp(-(t - h) * 6)) : m, 0)));
        hits.forEach(([h, i], j) => { cut(t, h, ens[i].clone().add(V(-.3, 2.6, 0)), st, .6, 320 + j * 7, V(-1, .2, 0)) });
        E.post.sat = Math.min(E.post.sat, 1 - .35 * a); E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .12 * a);
      } else if (st === 'B') {
        const melt = sm(.3, .45, t) * (1 - sm(2.4, 2.6, t)); if (melt > 0) { E.decal('crack', c.clone().setY(.03), 2.2, pl.main, melt, 1, 1); E.sphere(c.clone().setY(.05), 1.8 * melt, pl.dark, melt, 1, 0, t, .04) }
        const D = [V(.4, 0, -2.6), V(1, 0, 2.8), V(-.6, 0, .4)]; const dieT = [1.3, 1.75, 2.2];
        ens.forEach((p, i) => { const tgt = D[i === 0 ? 0 : 1]; const lunge = t > dieT[i] - .25 && t < dieT[i] + .2 ? Math.sin(clamp((t - dieT[i] + .25) / .45) * Math.PI) : 0; const yaw = Math.atan2(tgt.x - p.x, tgt.z - p.z);
          E.enemy(i, p.clone().lerp(tgt, .25 * lunge + .15 * sm(.6, 1.2, t)), yaw, -.35 * lunge) });
        D.forEach((p, i) => { const up = sm(.45 + i * .1, .7 + i * .1, t), gone = t > dieT[i] ? 1 : 0; decoy(t, p, up * (1 - gone), st, i * 3);
          if (gone) { E.burst(t, dieT[i], { n: 14, seed: 330 + i, pos: p.clone().add(V(0, 2.4, 0)), speed: 6, drag: 2.5, life: .9, s0: .9, s1: 2.4, col: pl.dark, kind: 'ink', frames: 1, a: 1 }); E.crunch(t, dieT[i], p.clone().add(V(0, 2.4, 0)), st, .6, 340 + i) } });
        E.post.sat = Math.min(E.post.sat, 1 - .4 * melt);
      } else {
        const fl = t > .32 ? Math.exp(-(t - .32) * 5) : 0; E.post.bloom = Math.max(E.post.bloom, 1 + 2.5 * fl); E.post.con = Math.max(E.post.con, 1 + .4 * fl); E.post.sat = Math.min(E.post.sat, 1 - .6 * fl);
        E.burst(t, .32, { n: 1, seed: 350, pos: c.clone().add(V(0, 2.4, 0)), speed: 0, life: .4, s0: 3, s1: 9, col: pl.core, kind: 'flash', frames: 1, a: 1 }); E.burst(t, .32, { n: 24, seed: 351, pos: c.clone().add(V(0, 2.4, 0)), speed: 12, drag: 2.5, grav: -6, life: .9, s0: .35, s1: .1, col: pl.core, col2: pl.main, kind: 'shard', a: 1.4, spin: 8 });
        const ak = clamp((t - .32) / .5); if (ak < 1 && ak > 0) E.ring(c.clone().add(V(0, 2.4, 0)), lerp(.4, 7, eo(ak)), pl.core, 1.2 * (1 - ak), .06, E.cam.position.clone().sub(c));
        const stun = sm(.5, .6, t) * (1 - sm(2.5, 2.7, t)); ens.forEach((p, i) => { E.enemy(i, p, -Math.PI / 2 + Math.sin(t * 3 + i) * .3 * stun, Math.sin(t * 5 + i) * .12 * stun, Math.sin(t * 4 + i * 2) * .15 * stun);
          for (let s = 0; s < 3; s++) { const an = t * 5 + s * TAU / 3 + i; E.P.star.add(p.clone().add(V(Math.cos(an) * .8, 5.2, Math.sin(an) * .8)), .6, pl.core, stun, (s * 5 + Math.floor(t * 10)) % 16); E.addParts(1) } });
        if (t > .34 && t < .6) { const k = sm(.34, .5, t); E.beam(c.clone().add(V(0, 2.4, 0)), c.clone().add(V(0, 2.4, 0)).lerp(rp, k), .25, pl.core, 1.4 * (1 - sm(.5, .6, t)), t) }
        E.decal('starsigil', c.clone().setY(.03), 3, pl.main, sm(.3, .4, t) * (1 - sm(1.6, 2.4, t)), 1, t * .3);
      }
      if (t > 2.5) E.ring(V(rp.x, .06, rp.z), lerp(.3, 2.4, eo(clamp((t - 2.5) / .3))), pl.main, 1 - clamp((t - 2.5) / .5), .1);
    }, budget: 'שיא ~30 חלקיקים גדולים, טבעת, decal אחד' };
  // ======== AS4 latch escape (10-stud dash, grab, climb; hit 0.62) ========
  // A claw climb: dash, the blades bite into the wall and he climbs on them, leaving glowing claw marks
  // B shadow grapple: he throws a chain to the ledge and it reels him up in an arc
  // C wall run: he runs straight up the wall in white blinks and flips onto the top with an X cut on the edge
  HITS.AS4 = [[.62, 0]];
  const p4 = (t, st) => { if (st === 'B') { const k = sm(.35, .9, t); return V(lerp(-5, 5.6, eo(k)) - Math.sin(Math.PI * k) * 1.2, lerp(0, 8.05, ei(k)) + Math.sin(Math.PI * k) * 2.2, 0) }
    if (st === 'C') { const x = t < .45 ? lerp(-5, 5.2, eo(sm(.15, .45, t))) : 5.2 + sm(.85, 1.05, t) * 1.2, y = t < .45 ? 0 : t < .85 ? lerp(0, 8.05, eo(sm(.45, .85, t))) : 8.05 + Math.sin(Math.PI * sm(.85, 1.05, t)) * 1.4; return V(x, y, 0) }
    const k = sm(.2, .55, t), c = sm(.62, .95, t); return V(lerp(-5, 4.6, eo(k)) + c * .9, kf(t, [[0, 0], [.4, .6], [.55, 3.6], [.62, 4.2], [.95, 8.05], [2.4, 8.05]]), 0) };
  MOVES.AS4 = { L: 2.4, cam: [V(-1, 8, 19), V(1.2, 4.6, 0)], camAt(t) { const k = sm(.25, 1.0, t); return [V(-1.5 + 2 * k, 5.5 + 5 * k, 20 + 2 * k), V(.8 + 3 * k, 2.8 + 6 * k, 0)] }, pose(t, st) {
    const climb = st === 'C' ? sm(.45, .5, t) * (1 - sm(.85, .9, t)) : 0, flip = st === 'C' ? sm(.85, 1.05, t) * TAU : 0;
    return { pos: p4(t, st), yaw: face, pitch: -climb * 1.4 + (st === 'C' ? -flip : 0), crouch: kf(t, [[0, .3], [.18, .7], [.25, .3], [.55, .4], [.95, .7], [1.2, .35]]), lean: kf(t, [[0, .2], [.25, .7], [.55, .3], [.8, .6], [1.2, .2]]),
      R: [kf(t, [[0, .3], [.4, 2.8], [.95, 2.4], [1.2, .5]]), .3, kf(t, [[0, .5], [.4, 2.9], [1.2, .6]]), .1], L: [kf(t, [[0, .3], [.5, 2.8], [.95, 2.6], [1.25, .5]]), .3, kf(t, [[0, .5], [.5, 2.9], [1.25, .6]]), .1], bR: 1.4, bL: 1.4, liftR: kf(t, [[.6, 0], [.75, .8], [.95, 0]]), liftL: kf(t, [[.7, 0], [.85, .8], [1, 0]]) } },
    fx(t, st) {
      const pl = PALf(st); for (let z = -6; z <= 6; z += 1.5) E.slab(V(6.6 + Math.abs(Math.sin(z * 3)) * .3, 0, z), 8, 1.5, z);
      const g0 = t - .2; if (g0 > 0 && g0 < .6) E.burst(t, .2, { n: 10, seed: 401, pos: V(-5, .3, 0), dir: V(-1, .2, 0), spread: .6, speed: 7, drag: 3.5, life: .6, s0: .8, s1: 2.2, col: st === 'B' ? pl.dark : pl.smoke, kind: st === 'B' ? 'ink' : 'smoke', frames: 1, a: .8 });
      if (win(t, .18, 1.05)) for (let i = 1; i < 6; i++) { const tt = t - i * .05; if (tt < .2) break; ghost(p4(tt, st), .9 * (1 - i / 5), st, 1, MOVES.AS4.pose(tt, st)) }
      if (st === 'A') {
        for (let j = 0; j < 4; j++) { const t0 = .55 + j * .1, y = 3.8 + j * 1.1; E.decal('clawmark', V(5.66, y, (j % 2 ? .4 : -.4)), 1.1, pl.main, sm(t0, t0 + .05, t) * (1 - sm(1.8, 2.3, t)), 1, j, V(-1, 0, 0)); if (t > t0 && t < t0 + .1) { E.burst(t, t0, { n: 5, seed: 405 + j, pos: V(5.6, y, 0), dir: V(-1, 0, 0), spread: .6, speed: 5, grav: -10, life: .6, s0: .2, s1: .06, col: pl.hot, kind: 'ember', a: 1.2 }) } }
        cut(t, .62, V(5.6, 7.85, 0), st, .7, 410, V(-1, 0, 0)); E.rockBurst(t, .62, { n: 5, seed: 411, pos: V(5.6, 7.2, 0), speed: 2, up: 2, size: .14, life: 1.2 });
      } else if (st === 'B') {
        const hand = () => p4(t, st).add(V(.3, 2.8, 0)), ledge = V(5.7, 8.05, 0); const thr = sm(.15, .35, t);
        if (t > .15 && t < 1) E.chain(t < .35 ? V(-5, 2.8, 0) : hand(), t < .35 ? V(-5, 2.8, 0).lerp(ledge, thr) : ledge, t < .35 ? .4 : .05, t);
        cut(t, .35, ledge, st, .6, 412, V(-1, 0, 0)); E.decal('crack', V(5.66, 7.6, 0), 1.3, pl.main, sm(.35, .4, t) * (1 - sm(1.8, 2.2, t)), 1, 0, V(-1, 0, 0));
        if (t > .95 && t < 1.6) E.burst(t, .95, { n: 10, seed: 413, pos: V(5.8, 8.3, 0), speed: 4, spread: .9, hemi: true, drag: 3, life: .7, s0: .7, s1: 1.8, col: pl.dark, kind: 'ink', frames: 1, a: .9 });
        cut(t, .62, p4(.62, st).add(V(0, 2.4, 0)), st, .4, 414, V(-1, 0, 0));
      } else {
        [.2, .32, .5, .62, .74].forEach((tb, i) => { const age = t - tb; if (age < 0 || age > .3) return; E.burst(t, tb, { n: 6, seed: 420 + i, pos: p4(tb, st).add(V(.4, 1.5, 0)), speed: 5, drag: 3, life: .4, s0: .25, s1: .08, col: pl.core, col2: pl.main, kind: 'shard', a: 1.2, spin: 6 }) });
        if (t > .45 && t < .9) E.beam(V(5.55, .2, 0), V(5.55, p4(t, st).y + 1, 0), .25, pl.core, 1 - sm(.8, .9, t), t);
        cut(t, .62, V(5.6, 6, 0), st, .6, 425, V(-1, 0, 0)); const xa = sm(.95, 1.0, t) * (1 - sm(1.6, 2, t)); xcut(t, V(5.6, 8.2, 0), .9, xa, st);
      }
      const ta = t - .95; if (ta > 0 && ta < .7) E.ring(V(5.9, 8.1, 0), lerp(.3, 2.2, eo(clamp(ta / .35))), pl.main, 1 - ta / .7, .1);
    }, budget: 'שיא ~26 חלקיקים, 5 צלליות, שובל גוף' };
  // ======== AS5 shadow step (through the target 0.42, ambush 1.3 at +60%) ========
  // A blood dash: straight through, the blades burn brighter for the ambush stab
  // B shadow swap: he throws a dagger behind the target and swaps places with it through a chain, then ambushes
  // C pincer: the dash leaves a white afterimage behind; at the ambush the afterimage and he strike from both sides at once
  HITS.AS5 = [[.42, 0], [1.3, 1]];
  const p5 = (t, st) => { if (st === 'B') return t < .4 ? V(-3.2, 0, 0) : V(5.2 - (t > 1.15 ? kf(t, [[1.15, 0], [1.3, .6, eo]]) : 0), 0, 0);
    const k = sm(.3, .5, t); return V(lerp(-3.2, 5.2, eo(k)) - (t > 1.15 ? kf(t, [[1.15, 0], [1.3, .6, eo]]) : 0), 0, 0) };
  MOVES.AS5 = { L: 2.6, cam: [V(.2, 5, 14.5), V(1, 2.2, 0)], pose(t, st) {
    const turn = sm(.75, 1, t); const s = kf(t, [[1.1, .2], [1.3, 1.7, eo], [1.55, .5]]); const thr = st === 'B' ? kf(t, [[0, .3], [.15, 2.2], [.28, .4, eo], [.6, .3]]) : 0;
    return { pos: p5(t, st), yaw: lerp(face, -face, turn), hide: st === 'B' && t > .38 && t < .44, crouch: kf(t, [[0, .35], [.28, .8], [.5, .55], [.75, .45], [1.1, .7], [1.3, .55], [2, .4]]), lean: kf(t, [[0, .2], [.3, .8], [.55, .35], [1.1, .5], [1.3, .7], [2, .25]]), R: [.3 + s * .9 + thr, .25, .5 + s * .8 + thr * .8, .1], L: [kf(t, [[0, .3], [.3, 2.4], [.55, .4]]), .5, kf(t, [[0, .5], [.3, 2.4], [.55, .6]]), .3], bR: .4 + s, bL: 1.3 } },
    fx(t, st) {
      const pl = PALf(st); const ep = V(2, 0, 0); E.enemy(0, ep, -Math.PI / 2 + kf(t, [[.42, 0], [.9, .6]]), 0, kf(t, [[.42, 0], [.5, .15, eo], [.8, 0], [1.3, 0], [1.45, .45, eo], [2.2, .1]]));
      const P_ = tt => E.poseHero(this.pose(tt, st)); if (win(t, 1.15, 1.45)) bladeTrails(t, .12, st, [1], P_, 1 - sm(1.38, 1.45, t));
      const amb = sm(.6, .8, t) * (1 - sm(1.3, 1.35, t)); if (amb > 0) { for (let i = 0; i < 2; i++) { E.P.glow.add(tipPos(i), 1.6, pl.main, .5 * amb); E.P.star.add(tipPos(i), .8, pl.core, amb, Math.floor(t * 20) % 16) } E.addParts(4); E.hero.weapons.forEach(w => w.glow += 2 * amb); E.decal(decalK(st), V(4.6, .04, 0), 1.6, pl.main, amb, 1, t) }
      const hp = ep.clone().add(V(.5, 2.7, 0));
      if (st === 'A' || st === 'C') {
        if (win(t, .28, .62)) { for (let i = 1; i < 7; i++) { const tt = t - i * .035; if (tt < .3) break; ghost(p5(tt, st), 1 - i / 6, st, 1, MOVES.AS5.pose(tt, st)) } E.beam(V(-3.2, 2.4, 0), V(lerp(-3.2, 5.2, eo(sm(.3, .5, t))), 2.4, 0), 1.6, pl.main, 1 - sm(.5, .62, t), t, 0); E.beam(V(-3.2, 2.4, 0), V(lerp(-3.2, 5.2, eo(sm(.3, .5, t))), 2.4, 0), .3, pl.core, 1 - sm(.5, .62, t), t) }
        cut(t, .42, ep.clone().add(V(0, 2.6, 0)), st, .6, 510, V(0, 0, 1)); cut(t, 1.3, hp, st, 1.5, 520, V(1, 0, 0));
        if (st === 'C') { const img = V(-3.2, 0, 0); const ia = sm(.4, .5, t) * (1 - sm(1.4, 1.7, t)); ghost(img.clone().add(V(t > 1.1 ? kf(t, [[1.1, 0], [1.3, 3.8, eo]]) : 0, 0, 0)), ia * 1.6, st, 1.1);
          if (t > 1.3) { cut(t, 1.3, ep.clone().add(V(-.5, 2.7, 0)), st, 1.2, 530, V(-1, 0, 0)); xcut(t, ep.clone().add(V(0, 2.7, 0)), 1.4, 1 - sm(1.3, 1.6, t), st) } }
      } else {
        // the thrown dagger flies past the target and sticks in the floor behind it
        const dk = sm(.15, .32, t), dp = V(lerp(-2.6, 5.2, dk), lerp(2.4, .4, dk * dk) + Math.sin(Math.PI * dk) * .6, 0);
        if (t > .15 && t < .44) { E.P.flash.add(dp, .8, pl.main, 1, 0); E.trail(t, .1, tt => { const k = sm(.15, .32, tt); const q = V(lerp(-2.6, 5.2, k), lerp(2.4, .4, k * k) + Math.sin(Math.PI * k) * .6, 0); return { a: q.clone().add(V(0, .12, 0)), b: q.clone().add(V(0, -.12, 0)) } }, pl.hot, pl.main, 1); E.addParts(1) }
        if (t > .32 && t < .5) { const k = sm(.38, .44, t); E.chain(V(-3.2, 2.4, 0), V(5.2, .4, 0), .1 * (1 - k), t); ghost(V(lerp(-3.2, 5.2, k), 0, 0), 1, st); E.beam(V(-3.2, 2.4, 0), V(5.2, 2.4, 0), 1.4, pl.dark, sm(.36, .4, t) * (1 - sm(.46, .5, t)), t, 1) }
        cut(t, .42, ep.clone().add(V(0, 2.6, 0)), st, .6, 510, V(0, 0, 1)); cut(t, 1.3, hp, st, 1.5, 520, V(1, 0, 0));
        if (t > .44 && t < 1.2) { E.decal('crack', V(5.2, .03, 0), 1.2, pl.main, 1 - sm(.9, 1.2, t), 1, 1) }
      }
      E.burst(t, 1.3, { n: 1, seed: 521, pos: hp, speed: 0, life: .35, s0: 2.6, s1: 4, col: pl.core, kind: 'flash', frames: 1, a: .7 });
    }, budget: 'שיא ~42 חלקיקים במארב, 6 צלליות, קרן אחת' };
  // ======== AS6 venom fan (hit 0.62, poison stacks up to 5 and spreads) ========
  // A blood fan: five knives in a fan, poison pips stack over each target and spread in a ring
  // B venom chains: the knives stick, black chains link the three targets, poison runs along them and the chains yank them together
  // C glass rain: he flips and throws the knives up, they hang in a spinning ring of glass, then rain down on the group
  HITS.AS6 = [[.62, 1]];
  const tg6 = [V(3, 0, -3), V(3.6, 0, 0), V(3, 0, 3)];
  MOVES.AS6 = { L: 2.8, cam: [V(-2.5, 8, 14.5), V(1.2, 1.6, 0)], pose(t, st) { const s = kf(t, [[0, .3], [.35, 2.2], [.5, .9, eo], [1.4, .5]]); const flip = st === 'C' ? sm(.1, .45, t) * TAU : 0;
    return { pos: SH.clone().add(V(-1.4, st === 'C' ? Math.sin(Math.PI * sm(.1, .5, t)) * 2.2 : 0, 0)), yaw: face, pitch: -flip, crouch: kf(t, [[0, .35], [.4, .6], [1.4, .4]]), lean: kf(t, [[0, .2], [.35, -.1], [.5, .45, eo], [1.4, .25]]), twist: kf(t, [[0, 0], [.35, .5], [.5, -.4, eo], [1.2, 0]]), R: [s, .6 - s * .15, s * 1.05, .2, 0, kf(t, [[.35, .5], [.5, -.8, eo]])], L: [.4, .4, .6, .2], bR: 1.1, bL: 1.2 } },
    fx(t, st) {
      const pl = PALf(st), o = V(-3.4, 2.6, 0);
      if (st === 'C') {
        tg6.forEach((p, i) => E.enemy(i, p, -Math.PI / 2 + (i - 1) * .4, 0, -kf(t, [[.62, 0], [.75, .3, eo], [1.3, .05]])));
        const RC = V(3.3, 6.5, 0);
        for (let i = 0; i < 9; i++) { const an = i / 9 * TAU + t * 3, rr = 3.2; const hang = RC.clone().add(V(Math.cos(an) * rr, Math.sin(t * 4 + i) * .2, Math.sin(an) * rr));
          let p; if (t < .3) continue; else if (t < .45) p = o.clone().lerp(hang, eo(sm(.3, .45, t))); else if (t < .55) p = hang; else { const k = clamp((t - .55) / .07); const g = V(RC.x + Math.cos(an) * rr * .6, .3, RC.z + Math.sin(an) * rr * .6); p = hang.clone().lerp(g, ei(k)); if (k >= 1) { if (t < 1) cut(t, .62, g.clone().setY(1.2), st, .35, 600 + i, V(0, 1, 0)); continue } }
          E.rock(p, .18, t * 20 + i, an, t < .55 ? Math.PI / 2 : Math.PI, 3); E.P.star.add(p, .5, pl.core, .8, (i + Math.floor(t * 12)) % 16); E.addParts(1);
          if (t > .55) E.trail(t, .08, tt => { const k = clamp((tt - .55) / .07); const g = V(RC.x + Math.cos(an) * rr * .6, .3, RC.z + Math.sin(an) * rr * .6); const q = hang.clone().lerp(g, ei(k)); return { a: q.clone().add(V(.1, 0, 0)), b: q.clone().add(V(-.1, 0, 0)) } }, pl.core, pl.main, 1) }
        if (t > .45 && t < .62) E.ring(RC, 3.2, pl.core, .6, .04);
        const za = sm(.62, .7, t) * (1 - sm(2.3, 2.8, t)); E.decal('starsigil', V(RC.x, .03, RC.z), 3.6, pl.main, za, 1, t * .3); if (za > 0) E.burst(t, Math.floor(t / .25) * .25, { n: 3, seed: 650 + Math.floor(t / .25), pos: V(RC.x, .3, RC.z), r0: 3, dir: V(0, 1, 0), spread: .3, speed: 1.5, life: .8, s0: .25, s1: .05, col: pl.core, col2: pl.main, kind: 'shard', a: za });
        return }
      const yank = st === 'B' && t > 1.6 ? eo(clamp((t - 1.6) / .3)) : 0, ctr = V(3.3, 0, 0);
      tg6.forEach((p, i) => E.enemy(i, p.clone().lerp(ctr, yank * .55), -Math.PI / 2 + (i - 1) * .4, 0, -kf(t, [[.62, 0], [.75, .25, eo], [1.3, .05]]) - (yank > 0 && yank < 1 ? .4 : 0)));
      for (let i = -2; i <= 2; i++) { const end = V(4, 2.6, i * 2.2); const hit = Math.abs(i) !== 2 ? 1 : 0; const tgt = hit ? tg6[i + 1].clone().add(V(-.4, 2.6, 0)) : end.clone().add(V(4, -1, i)); const tl = .62 + Math.abs(i) * .02;
        if (win(t, .45, tl + (hit ? 0 : .2))) { const k = clamp((t - .45) / (tl - .45)); const p = o.clone().lerp(tgt, k); const d = tgt.clone().sub(o).normalize();
          E.rock(p, .16, t * 30, Math.atan2(d.x, d.z), 0, 3); E.trail(t, .08, tt => { const kk = clamp((tt - .45) / (tl - .45)); const q = o.clone().lerp(tgt, kk); return { a: q.clone().add(V(0, .12, 0)), b: q.clone().add(V(0, -.12, 0)) } }, pl.hot, pl.main, 1) }
        if (hit) cut(t, tl, tgt, st, .65, 600 + i * 7, V(-1, 0, 0)) }
      if (st === 'A') {
        tg6.forEach((p, i) => { const pa = sm(.7, .85, t) * (1 - sm(2.4, 2.8, t)); if (pa <= 0) return; const stacks = 2 + i % 2 + (t > 1.5 ? 1 : 0);
          for (let s = 0; s < stacks; s++) { E.P.glow.add(p.clone().add(V(0, 4.8, (s - (stacks - 1) / 2) * .45)), .45, pl.main, pa); E.P.star.add(p.clone().add(V(0, 4.8, (s - (stacks - 1) / 2) * .45)), .4, pl.core, pa * .8, 7) } E.addParts(stacks * 2);
          E.burst(t, Math.floor(t / .35) * .35, { n: 2, seed: 640 + i + Math.floor(t / .35), pos: p.clone().add(V(-.3, 2.8, 0)), speed: .4, grav: -6, life: .6, s0: .2, s1: .1, col: pl.hot, col2: pl.acc, kind: 'ember', a: pa }) });
        const sp = t - 1.6; if (sp > 0 && sp < .7) { E.ring(V(3.6, .06, 0), lerp(.5, 5, eo(sp / .7)), pl.main, 1 - sp / .7, .1); E.decal('clawmark', V(3.6, .04, 0), 3.6, pl.main, (1 - sp / .7), 1, 1) }
      } else {
        const ln = sm(.75, 1, t) * (1 - sm(2.3, 2.7, t)); const hpI = i => tg6[i].clone().lerp(ctr, yank * .55).add(V(-.2, 2.6, 0));
        if (ln > 0) for (const [a, b] of [[0, 1], [1, 2], [2, 0]]) { const A = hpI(a), B = hpI(b); E.chain(A, A.clone().lerp(B, ln), .3 * (1 - yank), t);
          const u = (t * .9 + a * .33) % 1; E.P.ink.add(A.clone().lerp(B, u), .9, pl.dark, .8 * ln, Math.floor(t * 14 + a) % 16, t); E.P.flash.add(A.clone().lerp(B, u), .4, pl.main, ln, 0); E.addParts(2) }
        if (t > 1.9) { E.burst(t, 1.9, { n: 16, seed: 660, pos: ctr.clone().add(V(0, 2.4, 0)), speed: 7, drag: 2.5, life: 1, s0: 1, s1: 2.6, col: pl.dark, kind: 'ink', frames: 1, a: 1 }); E.crunch(t, 1.9, ctr.clone().add(V(0, 2.4, 0)), st, .9, 661); E.decal('crack', ctr.clone().setY(.03), 3, pl.main, 1 - sm(2.3, 2.8, t), 1, 0) }
      }
    }, budget: 'שיא ~45 חלקיקים, 5 סכינים עם שובל, 3 מוני רעל או שרשראות' };
  // ======== AS7 death mark (strike 0.75: x3 under 35% health; a kill resets it) ========
  // A blood mark: the mark hangs over the target, he blinks in and crosses two giant crescents; the kill bursts into blood mist
  // B execution chains: chains burst from the floor and bind the target, he rises out of its shadow and stabs; the chains snap back into his hands
  // C thousand cuts: six white blinks round the target draw a star of light, then every line fires and it shatters like glass
  HITS.AS7 = [[.75, 1]];
  const ep7 = V(3.2, 0, 0);
  MOVES.AS7 = { L: 2.9, cam: [V(-1, 5.2, 15), V(.8, 2.4, 0)], pose(t, st) { const s = kf(t, [[.6, .2], [.75, 1.9, eo], [1.1, .6]]);
    let pos, hide = false, pitch = 0; if (st === 'B') { pos = t < .45 ? V(-5.5, 0, 0) : ep7.clone().add(V(-1.6, t < .62 ? -3 : -kf(t, [[.62, 2.4], [.74, 0, eo]]), 0)); hide = t > .45 && t < .62 }
    else if (st === 'C') { const pts = [0, 1, 2, 3, 4, 5].map(i => { const a = i * 2.2 + .4; return ep7.clone().add(V(Math.cos(a) * 2.2, 0, Math.sin(a) * 2.2)) }); const i = Math.floor(clamp((t - .4) / .05, 0, 5.99)); pos = t < .4 ? V(-5.5, 0, 0) : t < .7 ? pts[i] : V(1.3, 0, 0); hide = t > .4 && t < .7 && ((t - .4) % .05) < .02 }
    else { const there = t > .55; pos = there ? V(1.3, kf(t, [[.55, 1.8], [.75, 0, eo]]), 0) : V(-5.5, 0, 0); hide = t > .45 && t < .55; pitch = there ? -kf(t, [[.55, .5], [.75, 0]]) : 0 }
    return { pos, yaw: st === 'C' && t > .4 && t < .7 ? Math.atan2(ep7.x - pos.x, ep7.z - pos.z) : face, hide, pitch, crouch: kf(t, [[0, .35], [.4, .7], [.6, .2], [.75, .8, eo], [1.6, .4]]), lean: kf(t, [[0, .25], [.4, .5], [.6, -.2], [.75, .7, eo], [1.6, .25]]), R: [.3 + s * .95, .2, .5 + s * .9, .05], L: [.3 + s * .9, .2, .5 + s * .85, .05], bR: .4 + s, bL: .4 + s } },
    fx(t, st) {
      const pl = PALf(st), ep = ep7; const dead = sm(1.25, 1.6, t); const hp = ep.clone().add(V(-.3, 2.7, 0));
      const mk = sm(0, .3, t) * (1 - sm(.75, .9, t)); if (mk > 0) { const mp = ep.clone().add(V(0, 5.3, 0)); E.decal(decalK(st), mp, 1.1 + .1 * Math.sin(t * 9), pl.main, mk * 1.4, 1, t, E.cam.position.clone().sub(mp)); E.ring(mp, 1.2, pl.hot, mk, .1, E.cam.position.clone().sub(mp)); E.post.sat = Math.min(E.post.sat, 1 - .3 * mk) }
      const P_ = tt => E.poseHero(this.pose(tt, st)); if (win(t, .6, .9)) bladeTrails(t, .14, st, [0, 1], P_, 1 - sm(.82, .9, t));
      if (st === 'A') {
        E.enemy(0, ep, -Math.PI / 2, -dead * 1.5, 0, 1 - sm(1.9, 2.3, t) * .999);
        if (win(t, .45, .6)) E.beam(V(-5.5, 2.4, 0), V(1.3, 4, 0), 1.2, pl.main, 1 - sm(.55, .6, t), t, 1);
        cut(t, .75, hp, st, 1.8, 710, V(-1, .2, 0)); airSlash(t, .78, hp, st, 2.6, -.7, 711, .7); airSlash(t, .8, hp, st, 2.6, .7, 712, .7);
        if (t > 1.6) E.burst(t, 1.6, { n: 16, seed: 720, pos: ep.clone().add(V(0, 1.4, 0)), speed: 4, drag: 2, life: 1.1, s0: 1.4, s1: 3, col: pl.main.clone().multiplyScalar(.4), kind: 'smoke', frames: 1, a: .9 });
      } else if (st === 'B') {
        const bind = sm(.2, .4, t) * (1 - sm(1.5, 1.7, t)); E.enemy(0, ep, -Math.PI / 2, -dead * 1.5 * (t > 1.7 ? 1 : .3), Math.sin(t * 25) * .04 * bind, 1 - sm(1.9, 2.3, t) * .999);
        const G = [V(-2, 0, -2.2), V(2, 0, -2.2), V(-2, 0, 2.2), V(2, 0, 2.2)].map(d => ep.clone().add(d));
        if (bind > 0) G.forEach((g, i) => { const k = sm(.2 + i * .04, .4 + i * .04, t); E.chain(g, g.clone().lerp(ep.clone().add(V(0, 2.4 + (i % 2) * .6, 0)), k), .05, t); if (t < .5) E.burst(t, .2 + i * .04, { n: 6, seed: 730 + i, pos: g.clone().setY(.3), speed: 4, spread: .5, dir: V(0, 1, 0), drag: 3, life: .6, s0: .6, s1: 1.4, col: pl.dark, kind: 'ink', frames: 1, a: .9 }) });
        const pool = sm(.4, .5, t) * (1 - sm(.8, 1, t)); if (pool > 0) { const q = ep.clone().add(V(-1.6, .05, 0)); E.sphere(q, 1.5 * pool, pl.dark, pool, 1, 0, t, .04); E.decal('crack', q, 1.6, pl.main, pool, 1, 1) }
        cut(t, .75, hp, st, 1.8, 710, V(-1, .2, 0));
        if (t > 1.6) { E.burst(t, 1.6, { n: 16, seed: 740, pos: ep.clone().add(V(0, 1.4, 0)), speed: 4, drag: 2, life: 1.1, s0: 1.4, s1: 3, col: pl.dark, kind: 'ink', frames: 1, a: 1 }); E.crunch(t, 1.6, ep.clone().add(V(0, 1.4, 0)), st, .8, 741) }
        const rk = clamp((t - 1.7) / .35); if (rk > 0 && rk < 1) G.forEach(g => E.chain(V(1.6, 2.3, 0), g.clone().setY(2).lerp(V(1.6, 2.3, 0), eo(rk)), .1, t));
      } else {
        const shat = t > .75 ? 1 : 0; E.enemy(0, ep, -Math.PI / 2, 0, 0, shat ? .001 : 1);
        const pts = [0, 1, 2, 3, 4, 5].map(i => { const a = i * 2.2 + .4; return ep.clone().add(V(Math.cos(a) * 2.2, 2.5, Math.sin(a) * 2.2)) });
        for (let i = 0; i < 6; i++) { const tb = .4 + i * .05; if (t < tb + .05 || t > 1.0) continue; const a = pts[i], b = pts[(i + 1) % 6]; const fire = t > .72 ? 1 + 2 * Math.exp(-(t - .75) * 10) : 1; E.beam(a, a.clone().lerp(b, sm(tb + .05, tb + .08, t)), .12, pl.core, .9 * fire * (1 - sm(.9, 1, t)), t); E.P.star.add(a, .5, pl.core, 1, i); E.addParts(1) }
        if (t > .75) { E.burst(t, .75, { n: 30, seed: 750, pos: ep.clone().add(V(0, 2.4, 0)), speed: 9, drag: 2, grav: -12, life: 1.3, s0: .45, s1: .12, col: pl.core, col2: pl.main, kind: 'shard', a: 1.5, spin: 6 }); E.rockBurst(t, .75, { n: 12, seed: 751, pos: ep.clone().add(V(0, 2.2, 0)), speed: 6, up: 5, size: .3, life: 1.4, glow: pl.main }); cut(t, .75, hp, st, 1.8, 710, V(-1, .2, 0)) }
      }
      if (t > .75 && t < 1.4) { E.post.tint.copy(pl.main); E.post.tintAmt = Math.max(E.post.tintAmt, .25 * (1 - (t - .75) / .65)) }
      const rk = clamp((t - 1.9) / .3); if (rk > 0 && rk < 1) { const c = V(1.3, 2.3, 0); E.ring(c, lerp(3, .3, eo(rk)), pl.core, 1.3 * (1 - rk * .5), .12, V(1, 0, 0)); E.P.glow.add(c, 2 * (1 - rk), pl.main, .6); E.addParts(1) }
      if (t > 2.2) E.crunch(t, 2.2, V(1.3, 2.3, 0), st, .4, 730);
    }, budget: 'שיא ~50 חלקיקים במכה, 2 חתכים גדולים או 4 שרשראות או 6 קווים' };
}
const INFO = [
  { id: 'AS1', name: 'ארבע דקירות', kit: 'Combo: Four Stabs', desc: 'ארבע דקירות מהירות בתנועה אחת, יד ימין ושמאל לסירוגין. האחרונה חזקה. שלוש דרכים:', v: { A: ['סהרוני דם', 'כל דקירה משאירה סהר אדום שמסתובב סביב האויב. בדקירה הרביעית כולם קורסים לתוכו ומתפוצצים (דימום).'], B: ['שרשראות צל', 'כל דקירה נועצת שרשרת שחורה מהאויב לרצפה. ברביעית השרשראות מושכות אותו למטה על הברכיים.'], C: ['חתכים קפואים', 'הזמן נעצר: כל דקירה משאירה X לבן באוויר בלי שהאויב זז. ברביעית כל הארבעה מתפוצצים ביחד.'] } },
  { id: 'AS2', name: 'דקירה בגב (טעינה)', kit: 'Backstab', desc: 'טעינה קצרה, מגיעים לגב של האויב ודוקרים. בגב זה 60 נזק ונשארת נקודת תורפה. שלוש דרכים להגיע:', v: { A: ['מעגל דם', 'ריצה במעגל שלם סביב האויב שמשאירה טבעת סהרונים. הדקירה בגב מהדקת את הטבעת לתוכו.'], B: ['צלילה לצל', 'שוקע לתוך הצל של עצמו, הדיו מחליק מתחת לאויב, ועולה מאחוריו.'], C: ['קפיצות זכוכית', 'שלוש השתגרויות בזיגזג, כל אחת משאירה זכוכית מנופצת, והאחרונה מאחורי האויב.'] } },
  { id: 'AS3', name: 'ענן עשן', kit: 'Smoke: Vanish', desc: 'המתנקש נעלם לשתי שניות והאויבים מאבדים אותו. שלוש דרכים:', v: { A: ['ערפל דם', 'ערפל אדום. כל עוד הוא בפנים, סהרונים בלתי נראים חותכים את מי שעומד בתוכו.'], B: ['כפילי צל', 'נמס לתוך הרצפה ושלושה כפילים מצל קמים. האויבים תוקפים אותם והם מתפוצצים לדיו.'], C: ['רימון הלם', 'הבזק לבן מסנוור את כולם, כוכבים מסתובבים מעל הראש (מסוחררים), והוא נעלם בקו לבן.'] } },
  { id: 'AS4', name: 'זינוק ותפיסה', kit: 'Escape: Latch', desc: 'בריחה של 10 צעדים לקיר וטיפוס למעלה. שלוש דרכים:', v: { A: ['טיפוס טפרים', 'הלהבים ננעצים בקיר והוא מטפס עליהם, ונשארים סימני טפרים זוהרים.'], B: ['וו צל', 'זורק שרשרת לקצה הקיר והיא מושכת אותו למעלה בקשת.'], C: ['ריצה על הקיר', 'רץ ישר למעלה על הקיר בהבזקים לבנים ועושה סלטה לראש עם X על הקצה.'] } },
  { id: 'AS5', name: 'צעד צל', kit: 'Shadow Step (רמה 5)', desc: 'עובר דרך האויב, והמכה הבאה תוך 3 שניות היא מארב: פלוס 60%. שלוש דרכים:', v: { A: ['זינוק דם', 'זינוק ישר דרך האויב, הלהבים בוערים חזק יותר עד דקירת המארב.'], B: ['החלפת צל', 'זורק פגיון אל מאחורי האויב ומתחלף איתו דרך שרשרת, ואז מארב.'], C: ['מלקחיים', 'הזינוק משאיר צללית לבנה מאחור. במארב הצללית והוא פוגעים משני הצדדים ביחד.'] } },
  { id: 'AS6', name: 'מניפת ארס', kit: 'Venom Fan (רמה 15)', desc: 'סכינים מורעלות. הרעל נערם (עד 5) ומתפשט. שלוש דרכים:', v: { A: ['מניפת דם', 'חמש סכינים במניפה, מוני רעל נערמים מעל כל אויב ומתפשטים בטבעת.'], B: ['שרשראות ארס', 'הסכינים ננעצות, שרשראות שחורות מחברות את שלושת האויבים, הרעל זורם לאורכן והן מושכות אותם יחד.'], C: ['גשם זכוכית', 'סלטה וזריקה למעלה: הסכינים נתלות בטבעת זכוכית מסתובבת ואז יורדות כמו גשם על כל הקבוצה.'] } },
  { id: 'AS7', name: 'סימן מוות', kit: 'Death Mark (רמה 30)', desc: 'מכה על אויב מסומן: פי 3 על אויב חלש, והריגה מאפסת את המהלך. שלוש דרכים:', v: { A: ['סימן דם', 'קפיצה לאויב ושני סהרונים ענקיים בצורת X. ההריגה מתפוצצת לערפל דם.'], B: ['שרשראות הוצאה להורג', 'שרשראות פורצות מהרצפה וכובלות את האויב, הוא עולה מהצל שלו ודוקר, והשרשראות חוזרות לידיים.'], C: ['אלף חתכים', 'שש השתגרויות לבנות סביב האויב מציירות כוכב של אור, ואז כל הקווים יורים והוא מתנפץ כמו זכוכית.'] } },
];
const STYLES = { A: ['ירח דם', 'סהרונים אדומים שנשארים באוויר, נערמים וקורסים לתוך האויב. טיפות כהות וסימני טפרים.'], B: ['דיו צללים', 'שרשראות, בריכות דיו, כפילים ומשיכות. הצבעים נשאבים מהמסך.'], C: ['להב מבריק', 'חתכי X לבנים שקופאים באוויר, השתגרויות זכוכית ופיצוצים מושהים.'] };
export default { key: 'assassin', he: 'המתנקש', weapons: [{ key: 'bladeL', scale: 2.4, rough: .35, metal: .7, base: .15 }, { key: 'bladeR', scale: 2.4, rough: .35, metal: .7, base: .15 }], placeWeapons, daggerOptions, idlePose, aura, windup, pals, ways, defaultWay: 'crimson', MOVES, HITS, INFO, STYLES, setup, glowCell: 3, tipPos, midPos, ways };
