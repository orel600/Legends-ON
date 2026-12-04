// Anime-style 3D impact options (Orel 12-04): one signature attack per class x 3 styles (A ink splash, B manga black,
// C neon toon), built on the class preview engine + toon.js cel volumes. Camera always orbits so the 3D depth shows.
// Usage: anime.html?c=<warrior|tank|archer|mage|assassin>. Each module here is an engine "class" with one move: AN.
import { makeToon } from './toon.js';
import archerBase from './archer.js';
import mageBase from './mage.js';
import assassinBase from './assassin.js';

let E, T;
const face = Math.PI / 2;
const SLOW = { k: .3, dur: .7 }; // slow motion right after the hit: 0.3x for 0.7 s (the camera keeps orbiting at full speed)
const slowAt = h => t => t < h + .03 ? t : t < h + .03 + SLOW.dur ? h + .03 + (t - h - .03) * SLOW.k : h + .03 + SLOW.dur * SLOW.k + (t - h - .03 - SLOW.dur);
export const realOf = (h, ts) => ts < h + .03 ? ts : ts < h + .03 + SLOW.dur * SLOW.k ? h + .03 + (ts - h - .03) / SLOW.k : h + .03 + SLOW.dur + (ts - h - .03 - SLOW.dur * SLOW.k);
const orbit = (focus, r, h, a0, speed, lookY = 0) => t => { const a = a0 + t * speed; return [focus.clone().add(E.V(Math.sin(a) * r, h + Math.sin(t * 1.3) * .6, Math.cos(a) * r)), focus.clone().add(E.V(0, lookY, 0))] };
// shared hit punch: impact frame / flash per style + shake + light (POST)
function styleBloom(st) { E.post.bloom = st === 'A' ? .12 : st === 'B' ? .3 : .5 }
function punch(t, h, st, pos, pw = 1) {
  const a = t - h; if (a < 0) return; const { post, C } = E; const fl = Math.exp(-a * 10);
  if (st === 'A') { if (a < .045) post.bri = Math.max(post.bri, .35 * pw); post.con = Math.max(post.con, 1 + .25 * fl) }
  if (st === 'B') { if (a < .035) post.inv = 1; if (a < .25) post.sat = Math.min(post.sat, .35 + a * 2.6); post.con = Math.max(post.con, 1 + .35 * fl) }
  if (st === 'C') { if (a < .07) post.inv = a < .035 ? 1 : .6; post.ca = Math.max(post.ca, .6 * fl * pw); post.bloom = Math.max(post.bloom, .5 + .4 * fl) }
  post.shake = Math.max(post.shake, .18 * pw * fl); post.light = Math.max(post.light, (st === 'C' ? 9 : 4) * pw * fl); post.lightCol.copy(T.CP.main); post.lightPos.copy(pos).add(E.V(0, 1, 0)); post.ctr.copy(E.screenOf(pos));
}
// accents on top of the volumes: star flipbook sparks + streak embers (PART + FLIP) + thrown debris (MESH)
function accents(t, h, st, pos, o = {}) {
  const { burst, rockBurst, C, V } = E; const s = o.size ?? 1, seed = o.seed ?? 5, nrm = o.normal || V(0, 1, 0);
  burst(t, h, { kind: 'star', frames: 1, n: Math.round(7 * s), seed: seed + 1, pos: pos.clone().addScaledVector(nrm, .6), dir: nrm, spread: .9, speed: 7 * s, drag: 4, life: .5, s0: 1.1 * s, s1: .35, col: st === 'A' ? C('#ffffff') : T.CP.hot, a: 1.4 });
  burst(t, h, { kind: 'ember', n: Math.round(14 * s), seed: seed + 2, pos, dir: nrm, spread: 1, speed: 16 * s, drag: 5, life: .35, s0: .16, s1: .04, col: C('#ffffff'), col2: T.CP.main, a: 2, stretch: 7 });
  if (o.rocks !== false) rockBurst(t, h, { n: Math.round(12 * s), seed: seed + 3, pos, speed: 3.5 * s, up: 7 * s, size: .2 * s, life: 1.3, glow: st === 'A' ? null : T.CP.main });
}
function enemyHit(t, h, p, yaw, push = 1) { const a = Math.max(0, t - h); const k = E.eo(E.clamp(a / .5)); E.enemy(0, p.clone().add(E.V(push * 1.2 * k, 0, 0)), yaw, -.45 * k * Math.sign(push) * (t > h ? 1 : 0), 0) }
const ANIME_INFO = { A: { he: 'דיו לבן', note: 'הכי קרוב לסרטון: נפחים לבנים עם צל בצבע של הדמות וקו מתאר שחור עבה.' }, B: { he: 'מנגה שחור', note: 'הליבה שחורה, פס בצבע של הדמות וקו לבן, עם פריים הפוך (שחור-לבן) ברגע המכה.' }, C: { he: 'ניאון טון', note: 'ליבה שחורה בתוך צבע זוהר, קצוות לבנים-לוהטים ושני פריימים הפוכים ברגע המכה.' } };

/* ================= WARRIOR: Skyfall Cleave (overhead two-hand slam) ================= */
const warrior = (() => {
  const ways = { storm: { he: 'סערה: שחור-תכלת', main: '#19e3ff', hot: '#c8fbff', core: '#ffffff', acc: '#1f6bff', rim: ['#19e3ff', '#1f6bff'] } };
  const pals = () => { const C = E.C, w = ways.storm; const b = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#03060a'), smoke: C('#04070a'), tint: C(w.main) }; return { A: b, B: b, C: b, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) } };
  function placeWeapons(o) {
    const { V } = E; const f = E.heroFwd(), up = V(0, 1, 0); const H = E.hand(1); const perp = f.clone().sub(H.fa.clone().multiplyScalar(f.dot(H.fa))); if (perp.lengthSq() < 1e-4) perp.copy(up); perp.normalize();
    const wb = o.wb ?? .5; const dir = H.fa.clone().multiplyScalar(Math.cos(wb)).addScaledVector(perp, Math.sin(wb)).normalize();
    E.placeWeapon(0, H.hp.clone().addScaledVector(H.fa, .15), dir, E.heroRight());
  }
  const H0 = () => E.V(-1.9, 0, 0);
  function pose(t) {
    const { kf, eo, V } = E;
    const raise = kf(t, [[0, 0], [.42, 1], [.5, 1.05], [.62, .06, eo], [1.6, .06], [2.6, .2]]);
    const p = .55 + raise * 2.35; // arm pitch: forward-down .55 .. overhead 2.9
    return { pos: H0().add(V(kf(t, [[0, 0], [.45, -.1], [.62, .55, eo], [2.6, .4]]), kf(t, [[0, 0], [.4, 0], [.52, .45, eo], [.62, 0, eo]]), 0)), yaw: face, crouch: kf(t, [[0, .15], [.42, .3], [.5, .1], [.62, .7, eo], [1.6, .6], [2.6, .25]]), lean: kf(t, [[0, .05], [.45, -.2], [.62, .55, eo], [2.6, .2]]),
      R: [p, .12, p + .1, .05], L: [p - .05, .28, p + .1, .32], wb: kf(t, [[0, .9], [.42, -.15], [.62, -.6, eo], [1.6, -.5], [2.6, .6]]), liftL: kf(t, [[0, 0], [.45, .3], [.62, 0]]) };
  }
  const h = .62, P = () => E.V(1.75, .04, 0), EN = () => E.V(3.6, 0, -1.6);
  function fx(tw, st) {
    const t = slowAt(h)(tw), { V, trail, C } = E; T.resetTris(); styleBloom(st);
    enemyHit(t, h, EN(), -face, 1);
    // weapon smear (TRAIL) during the swing
    if (t > .4 && t < h + .25) trail(t, Math.min(.2, t - .4), tt => { E.poseHero(pose(tt)); return { a: E.wpt(0, 0, 1.0, 0), b: E.wpt(0, 0, 2.35, 0) } }, T.CP.hot, T.CP.main, 1 - E.sm(h, h + .25, t));
    E.poseHero(pose(t));
    // 3D crescent following the blade path (vertical, in the swing plane), then a ground crescent fanning forward
    T.slash(t, h - .08, st, { pos: V(-.9, 2.3, 0), normal: V(0, 0, 1), dir: V(1, -.8, 0), r: 2.9, sw: .08, life: .9, seed: 2, thick: 1.6 });
    T.slash(t, h + .02, st, { pos: P().add(V(-1.4, .15, 0)), normal: V(0, 1, 0), dir: V(.3, 0, 1), r: 2.2, sw: .06, life: .8, seed: 4, thick: 1.2 });
    T.slash(t, h + .04, st, { pos: P().add(V(-1.4, .15, 0)), normal: V(0, -1, 0), dir: V(.3, 0, -1), r: 2.2, sw: .06, life: .8, seed: 6, thick: 1.2 });
    T.impact(t, h, st, { pos: P(), size: 1.55, rings: 2, seed: 3, life: 1.1 });
    accents(t, h, st, P(), { size: 1.2 }); punch(tw, h, st, P(), 1.1);
  }
  const MOVES = { AN: { L: 2.9, camAt: orbit(V0(.2, 0, 0), 11.5, 3.6, -1.1, .75, 1.7), pose: t => pose(slowAt(h)(t)), fx, noAura: true, noWind: true } };
  return { key: 'warrior', he: 'הלוחם', weapons: [{ key: 'sword', scale: 2.1, rough: .35, metal: .75, base: .2 }], placeWeapons, idlePose: () => pose(0), aura() {}, windup() {}, pals, ways, defaultWay: 'storm', MOVES, HITS: { AN: [[h, 1]] }, setup(api) { E = api }, glowCell: 3, camZoom: 0,
    anime: { main: '#19e3ff', hot: '#c8fbff', body: '#f4fbff', shade: '#19c8ff' }, move: { name: 'Skyfall Cleave', he: 'מכת שמיים', desc: 'קפיצה קטנה והחרב יורדת בשתי ידיים: חצי-ירח תלת-ממדי לאורך המכה, כתר נתזים, טבעות הדף וקשתות על הרצפה.' }, events: { swing: .4, hit: h } };
})();
function V0(x, y, z) { return { clone: () => E.V(x, y, z) } }

/* ================= TANK: Titan Slam (spinning jump, both rods down) ================= */
const tank = (() => {
  const ways = { void: { he: 'ריק: סגול-תכלת', main: '#8a2bff', hot: '#4de8ff', core: '#ffffff', acc: '#4de8ff', rim: ['#8a2bff', '#4de8ff'] } };
  const pals = () => { const C = E.C, w = ways.void; const b = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#05020a'), smoke: C('#05020a'), tint: C(w.main) }; return { A: b, B: b, C: b, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) } };
  function placeWeapons(o) {
    const { V } = E; const f = E.heroFwd();
    for (const [i, s] of [[0, -1], [1, 1]]) { const H = E.hand(s); const perp = f.clone().sub(H.fa.clone().multiplyScalar(f.dot(H.fa))); if (perp.lengthSq() < 1e-4) perp.set(0, 1, 0); perp.normalize(); const wb = o.wb ?? .4; const dir = H.fa.clone().multiplyScalar(Math.cos(wb)).addScaledVector(perp, Math.sin(wb)).normalize(); E.placeWeapon(i, H.hp.clone().addScaledVector(H.fa, .1), dir, E.heroRight()) }
  }
  const h = .85, LAND = () => E.V(.4, .04, 0), EN = () => E.V(3.8, 0, -1.8);
  function pose(t) {
    const { kf, eo, V, clamp, TAU } = E; const j = clamp((t - .25) / (h - .25)); const air = t > .25 && t < h;
    const x = kf(t, [[0, -2], [.25, -2], [h, .4, eo], [3, .4]]), y = air ? 4 * 2.4 * j * (1 - j) : 0;
    const raise = kf(t, [[0, .2], [.25, .5], [.55, 1], [.75, 1.05], [h, 0, eo], [2, 0], [3, .2]]); const p = .5 + raise * 2.4;
    return { pos: V(x, y, 0), yaw: face + (air ? TAU * eo(j) : 0), crouch: kf(t, [[0, .2], [.25, .6], [.32, .1], [.8, .2], [h, .85, eo], [2, .7], [3, .3]]), lean: kf(t, [[0, .1], [h - .05, -.1], [h, .5], [3, .2]]),
      R: [p, .35, p + .1, .1], L: [p, .35, p + .1, .1], wb: kf(t, [[0, .3], [.6, -.2], [h, .9, eo], [3, .4]]), liftR: air ? .5 : 0, liftL: air ? .7 : 0 };
  }
  function fx(tw, st) {
    const t = slowAt(h)(tw), { V, trail, clamp, eo, sm } = E; T.resetTris(); styleBloom(st); const P = LAND();
    enemyHit(t, h, EN(), -face, 1.4);
    // rising whoosh swirl that wraps the hero through the spin (MESH + Tween), rod trails (TRAIL)
    if (t > .25 && t < h + .1) { const k = clamp((t - .25) / (h - .15)); const hp = pose(t).pos; T.put('swirl', st, { pos: hp.clone().add(V(0, -.3, 0)), rot: [0, -t * 9, 0], scale: V(2.1, 3.4, 2.1), erode: sm(.75, 1, k) * 1.05 + (1 - sm(0, .15, k)) * .9, tail: .6, side: .3, stripe: 6, scroll: t * 6, seed: 4 }) }
    for (const i of [0, 1]) if (t > .3 && t < h + .2) trail(t, Math.min(.18, t - .3), tt => { E.poseHero(pose(tt)); return { a: E.wpt(i, 0, .6, 0), b: E.wpt(i, 0, 1.5, 0) } }, T.CP.hot, T.CP.main, 1 - sm(h, h + .2, t));
    E.poseHero(pose(t));
    T.impact(t, h, st, { pos: P, size: 2.15, rings: 2, seed: 9, life: 1.2, swirl: true });
    for (let i = 0; i < 3; i++) { const a = i / 3 * Math.PI * 2 + .5; T.slash(t, h + .03 + i * .03, st, { pos: P.clone().add(V(0, .12, 0)), normal: V(0, 1, 0), dir: V(Math.cos(a), 0, Math.sin(a)), r: 2.6, sw: .07, life: .85, seed: 11 + i, thick: 1.3 }) }
    T.impact(t, h + .32, st, { pos: P.clone().add(V(.3, 0, 0)), size: 1.1, rings: 1, seed: 21, life: .7, spikes: false });
    accents(t, h, st, P, { size: 1.5, seed: 8 }); punch(tw, h, st, P, 1.4);
  }
  const MOVES = { AN: { L: 3.1, camAt: orbit(V0(-.3, 0, 0), 14.5, 5.2, -1.3, .75, 2.8), pose: t => pose(slowAt(h)(t)), fx, noAura: true, noWind: true } };
  return { key: 'tank', he: 'הטנק', weapons: [{ key: 'rodL', scale: 2, rough: .4, metal: .7, base: .2 }, { key: 'rodR', scale: 2, rough: .4, metal: .7, base: .2 }], placeWeapons, idlePose: () => pose(0), aura() {}, windup() {}, pals, ways, defaultWay: 'void', MOVES, HITS: { AN: [[h, 1]] }, setup(api) { E = api }, glowCell: 3, camZoom: 0,
    anime: { main: '#8a2bff', hot: '#4de8ff', body: '#f6f2ff', shade: '#8a2bff' }, move: { name: 'Titan Slam', he: 'נחיתת טיטאן', desc: 'קפיצה עם סיבוב שלם בתוך מערבולת רוח, ונחיתה עם שני המוטות: כתר נתזים ענק, שלוש קשתות על הרצפה ורעד שני.' }, events: { swing: .25, hit: h } };
})();

/* ================= ARCHER: Gale Piercer (charged shot through a wind tunnel) ================= */
const archer = (() => {
  const B = archerBase; const h = .98, REL = .72, AP = () => E.V(-4.6, 0, 0), TG = () => E.V(4, 2.7, 0), EN = () => E.V(4.2, 0, 0);
  const pose = t => { const { kf, eo } = E; return B.bowPose(t, { pos: AP().add(E.V(-kf(t, [[0, 0], [REL, 0], [REL + .06, .35, eo], [2, 0]]), 0, 0)), draw: kf(t, [[0, .05], [.6, 1], [REL, 1.05], [REL + .04, 0, eo], [2.8, .1]]), crouch: kf(t, [[0, .15], [.6, .3], [REL + .05, .12], [2.8, .18]]) }) };
  function fx(tw, st) {
    const t = slowAt(h)(tw), { V, clamp, eo, sm, THREE } = E; T.resetTris(); styleBloom(st);
    enemyHit(t, h, EN(), -face, 1);
    const ps = pose(t); E.poseHero(ps);
    const muzzle = E.hand(-1).grip.clone().add(V(.5, 0, 0)), aim = TG().sub(muzzle).normalize(), qa = T.qFromY(aim);
    if (t < REL && t > .15) { B.nockDraw(); const k = clamp((t - .15) / (REL - .15)); // charge: two gyroscope rings + a tight swirl around the arrow
      for (let i = 0; i < 2; i++) T.put('ring', st, { pos: muzzle.clone().addScaledVector(aim, .4 + i * .5), q: qa.clone().multiply(new THREE.Quaternion().setFromAxisAngle(V(1, 0, 0), Math.sin(t * 6 + i) * .5)), scale: V(.55 + .3 * k - i * .12, 1.2, .55 + .3 * k - i * .12), side: .3, tail: 0, erode: (1 - k) * .6, seed: i * 5, nScale: 18 });
      T.put('swirl', st, { pos: muzzle.clone().addScaledVector(aim, -.6), q: qa.clone().multiply(new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), t * 12)), scale: V(.45, 1.6 * k + .1, .45), erode: (1 - k) * .5, tail: .6, stripe: 6, scroll: t * 8, seed: 3 }) }
    // flight: the arrow drags a spiral wind tunnel along its whole path (one long swirl volume), muzzle burst rings
    const fk = clamp((t - REL) / (h - REL)), head = muzzle.clone().lerp(TG(), eo(fk));
    if (t >= REL && t < h) E.arrowAt(head.clone().addScaledVector(aim, -.9), aim, 1.2);
    const dist = TG().distanceTo(muzzle);
    if (t >= REL && t < h + .6) { const k = clamp((t - h) / .6); T.put('swirl', st, { pos: muzzle, q: qa.clone().multiply(new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), -t * 10)), scale: V(.75 + .5 * k, Math.max(.05, head.distanceTo(muzzle)) / 1.7, .75 + .5 * k), erode: sm(0, 1, k) * 1.05, tail: .3, side: .3, stripe: 8, scroll: t * 10, seed: 6, nScale: 12 }) }
    for (let i = 0; i < 3; i++) { const a = t - REL - i * .04; if (a < 0 || a > .45) continue; const k = a / .45; T.put('ring', st, { pos: muzzle.clone().addScaledVector(aim, .3 + i * .9 + k * 1.2), q: qa, scale: V(.5 + 1.4 * eo(k) - i * .1, 1.3, .5 + 1.4 * eo(k) - i * .1), erode: sm(.3, 1, k) * 1.05, tail: 0, side: .4, seed: 12 + i, nScale: 18 }) }
    T.slash(t, REL, st, { pos: muzzle.clone().addScaledVector(aim, .6), normal: aim, dir: V(0, 1, 0), r: .9, sw: .06, life: .4, seed: 13, thick: 1 });
    // impact: the crown bursts back toward the archer, spikes and rings around the arrow line
    const nrm = aim.clone().multiplyScalar(-1).add(V(0, .25, 0)).normalize();
    T.impact(t, h, st, { pos: TG(), normal: nrm, size: 1.25, rings: 2, seed: 17, life: .95 });
    T.impact(t, h + .05, st, { pos: TG().addScaledVector(aim, .9), normal: aim, size: .8, rings: 1, seed: 19, life: .7, spikes: false });
    accents(t, h, st, TG(), { size: 1, normal: nrm, rocks: false }); punch(tw, h, st, TG(), 1);
  }
  const MOVES = { AN: { L: 2.9, camAt: orbit(V0(-.3, 0, 0), 13, 3.8, -1.45, .85, 2.2), pose: t => pose(slowAt(h)(t)), fx, noAura: true, noWind: true } };
  return { ...B, MOVES, HITS: { AN: [[h, 1]] }, camZoom: 0, aura() {}, windup() {}, setup(api) { E = api; B.setup(api) },
    anime: { main: '#2a5bff', hot: '#d8e6ff', body: '#f4f7ff', shade: '#2a5bff' }, move: { name: 'Gale Piercer', he: 'חץ הסערה', desc: 'טעינה עם טבעות מסתובבות סביב החץ, והחץ גורר מנהרת רוח ספירלית לכל אורך הדרך עד לפיצוץ במטרה.' }, events: { swing: .15, release: REL, hit: h } };
})();

/* ================= MAGE: Starfall (staff raised, a comet smashes the target) ================= */
const mage = (() => {
  const B = mageBase; const h = 1.12, MP = () => E.V(-3.6, 0, 0), G = () => E.V(2.8, .04, 0), EN = () => E.V(3.6, 0, 0);
  const pose = t => { const { kf, eo } = E; return B.castPose(t, { pos: MP(), raise: kf(t, [[0, 0], [.55, 1], [.8, 1.05], [.95, .2, eo], [2.8, 0]]), point: kf(t, [[0, .1], [.8, .1], [.95, 1, eo], [2.2, .8], [3, .2]]), crouch: kf(t, [[0, .1], [.8, .05], [.95, .3, eo], [3, .12]]), offhand: kf(t, [[0, .4], [.7, 1], [.95, .5]]) }) };
  function fx(tw, st) {
    const t = slowAt(h)(tw), { V, clamp, eo, sm, THREE } = E; T.resetTris(); styleBloom(st);
    enemyHit(t, h, EN(), -face, .6);
    E.poseHero(pose(t)); const orb = B.mg.orb ? B.mg.orb.clone() : MP().add(V(0, 5, 0));
    // charge: three gyroscope rings around the staff orb (MESH + Tween)
    if (t > .2 && t < 1.0) { const k = clamp((t - .2) / .5), out = sm(.85, 1, t); for (let i = 0; i < 3; i++) T.put('ring', st, { pos: orb, rot: [t * (2 + i) + i * 1.1, t * 3 + i * 2, i * .7], order: 'XYZ', scale: V(.45 + .2 * i * k + .2 * k, 1.1, .45 + .2 * i * k + .2 * k), erode: (1 - eo(k)) * .7 + out * 1.05, tail: 0, side: .3, seed: i * 3, nScale: 18 }) }
    // comet: a fat cel lance from the sky with a swirl wrapped around its head
    const S = G().add(V(-2.2, 7.5, 1.2)), ck = clamp((t - .8) / (h - .8)), head = S.clone().lerp(G(), ei2(ck)), back = S.clone().sub(G()).normalize();
    if (t > .8 && t < h) { T.put('lance', st, { pos: head, q: T.qFromY(back), scale: V(1.5, 4.6, 1.5), stripe: 5, scroll: t * 9, seed: 2 }); T.put('swirl', st, { pos: head.clone().addScaledVector(back, -.3), q: T.qFromY(back).multiply(new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), t * 14)), scale: V(1.5, 3.2, 1.5), tail: .6, stripe: 6, scroll: t * 9, seed: 5 }) }
    T.impact(t, h, st, { pos: G(), size: 1.95, rings: 2, seed: 23, life: 1.15, swirl: true });
    T.slash(t, h + .03, st, { pos: G().add(V(0, .12, 0)), normal: V(0, 1, 0), dir: V(-1, 0, .3), r: 2.4, sw: .08, life: .8, seed: 25, thick: 1.2 });
    T.slash(t, h + .05, st, { pos: G().add(V(0, .12, 0)), normal: V(0, -1, 0), dir: V(1, 0, -.3), r: 2.4, sw: .08, life: .8, seed: 27, thick: 1.2 });
    accents(t, h, st, G(), { size: 1.4, seed: 30 }); punch(tw, h, st, G(), 1.3);
  }
  const ei2 = k => k * k;
  const MOVES = { AN: { L: 3.1, camAt: orbit(V0(-.4, 0, 0), 15, 5.4, -1.3, .8, 3.3), pose: t => pose(slowAt(h)(t)), fx, noAura: true, noWind: true } };
  return { ...B, MOVES, HITS: { AN: [[h, 1]] }, camZoom: 0, aura() {}, windup() {}, setup(api) { E = api; B.setup(api) },
    anime: { main: '#dff3ff', hot: '#ffffff', body: '#f7fbff', shade: '#151a24', line: '#02030a', cGlow: .45 }, move: { name: 'Starfall', he: 'נפילת כוכב', desc: 'המטה עולה עם שלוש טבעות ג׳ירוסקופ סביב הכדור, ושביט עבה בתלת-ממד נופל מהשמיים על המטרה: כתר נתזים, מערבולת וקשתות.' }, events: { swing: .2, release: .8, hit: h } };
})();

/* ================= ASSASSIN: Crimson Cross (dash through, X cut, delayed burst) ================= */
const assassin = (() => {
  const B = assassinBase; const h = .62, h2 = .7, BURST = 1.0, EN = () => E.V(.6, 0, 0), CH = () => E.V(.6, 2.6, 0);
  function pose(t) {
    const { kf, eo, V } = E; const x = kf(t, [[0, -3.4], [.5, -3.2], [.66, 3, eo], [1.2, 3.3], [2.7, 3.2]]);
    const sw = kf(t, [[0, 0], [.5, -.3], [.58, 1, eo], [.66, -.6, eo], [1.2, 0]]);
    return { pos: V(x, 0, 0), yaw: face + kf(t, [[0, 0], [1.05, 0], [1.3, Math.PI, eo], [2.7, Math.PI]]), crouch: kf(t, [[0, .35], [.5, .6], [.66, .7], [1.2, .45]]), lean: kf(t, [[0, .25], [.5, .7], [.66, .5], [1.3, .3]]),
      R: [.7 + sw * 1.2, .35 + sw * .4, 1.3 + sw, .2], L: [.75 - sw * .9, .4 + sw * .3, 1.4 - sw * .6, .25], bR: 1.2, bL: 1.3, liftL: kf(t, [[0, .1], [.55, .5], [.66, .1]]) };
  }
  function fx(tw, st) {
    const t = slowAt(BURST)(tw), { V, trail, sm, clamp, eo, THREE } = E; T.resetTris(); styleBloom(st);
    // the enemy stays put until the delayed burst, then is thrown
    E.enemy(0, EN(), -face, t > BURST ? -.5 * eo(clamp((t - BURST) / .4)) : 0, 0);
    for (const i of [0, 1]) if (t > .5 && t < .9) trail(t, Math.min(.14, t - .5), tt => { E.poseHero(pose(tt)); return { a: B.midPos(i), b: B.tipPos(i) } }, T.CP.hot, T.CP.main, 1 - sm(.7, .9, t));
    E.poseHero(pose(t));
    // dash afterimage: a stretched swirl tunnel along the dash line
    if (t > .5 && t < .95) { const k = clamp((t - .66) / .3); T.put('swirl', st, { pos: V(-3.2, 1.9, 0), q: T.qFromY(V(1, 0, 0)).multiply(new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), t * 8)), scale: V(.9, (clamp((t - .5) / .16) * 6.2) / 1.7 + .05, .9), erode: sm(0, 1, k) * 1.05, tail: .7, side: .3, stripe: 8, scroll: t * 10, seed: 8 }) }
    // the X: two crossing crescents through the chest, revealed on each blade's pass
    T.slash(t, h, st, { pos: CH(), through: true, normal: V(0, 0, 1), dir: V(1, 1, 0), r: 2.1, sw: .05, life: .75, seed: 31, thick: 1.4 });
    T.slash(t, h2, st, { pos: CH(), through: true, normal: V(0, 0, -1), dir: V(1, -1, 0), r: 2.1, sw: .05, life: .75, seed: 33, thick: 1.4 });
    // delayed burst: the cut explodes, crown + rings around the body, sideways
    T.impact(t, BURST, st, { pos: CH(), normal: V(0, 0, 1), size: 1.2, rings: 2, seed: 35, life: .9 });
    T.impact(t, BURST + .03, st, { pos: CH(), normal: V(0, 0, -1), size: 1.0, rings: 0, seed: 37, life: .8, spikes: false });
    accents(t, BURST, st, CH(), { size: 1, normal: V(0, 1, 0), rocks: false, seed: 40 }); punch(tw, h, st, CH(), .6); punch(tw, BURST, st, CH(), 1.2);
  }
  const MOVES = { AN: { L: 2.8, camAt: orbit(V0(.3, 0, 0), 12.5, 3.8, -.55, .7, 2.0), pose: t => pose(slowAt(BURST)(t)), fx: (tw, st) => fx(tw, st), noAura: true, noWind: true } };
  return { ...B, MOVES, HITS: { AN: [[h, 0], [BURST, 1]] }, camZoom: 0, aura() {}, windup() {}, setup(api) { E = api; B.setup(api) },
    anime: { main: '#ff1a2e', hot: '#ffd0d5', body: '#fff6f6', shade: '#ff1a2e' }, move: { name: 'Crimson Cross', he: 'צלב ארגמן', desc: 'דאש דרך האויב בתוך מנהרת רוח, שני חצאי-ירח חוצים בצורת X על החזה, ושנייה אחר כך החתך מתפוצץ.' }, events: { swing: .5, hit: h, hit2: h2, burst: BURST } };
})();

export const CLASSES = { warrior, tank, archer, mage, assassin };
export const INFO = ANIME_INFO;
export function bind(cls, api) {
  E = api; T = makeToon(api); const C = api.C;
  T.setPalette({ main: C(cls.anime.main), hot: C(cls.anime.hot), body: C(cls.anime.body), shade: C(cls.anime.shade), line: C(cls.anime.line || '#05040a'), cGlow: cls.anime.cGlow });
  return T;
}
