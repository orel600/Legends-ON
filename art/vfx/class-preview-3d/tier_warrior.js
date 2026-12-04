// Minimal Warrior class module for the rank-tier preview only (no moves): the rig, sword A from weapons.js in the right hand,
// and the Stormguard set in the Warrior's cyan. The real Warrior FX live on the approved WN1-WN6 page.
import { buildWeapon } from './weapons.js';
let E;
export let SWORD = 'A';
const ways = { cyan: { he: 'תכלת', main: '#19e0ff', hot: '#8ff6ff', core: '#ffffff', acc: '#3a6bff', rim: ['#19e0ff', '#3a6bff'], cells: ['#16191f', '#3a4252', '#1fb8e0', '#8ff6ff', '#4a5060'], glow: '#19e0ff' } };
function pals(way) { const w = ways[way], C = E.C; const b = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04050c'), smoke: C('#05060c'), tint: C(w.main) }; return { A: b, B: b, C: b, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.main) } }
function placeWeapons(o) { const { V } = E; const H = E.hand(1), f = E.heroFwd(); const up = V(0, 1, 0);
  const dir = up.clone().multiplyScalar(.9).addScaledVector(f, -.25).addScaledVector(E.heroRight(), .2).normalize(); E.placeWeapon(0, H.grip, dir, f.clone().multiplyScalar(-1)) }
function idlePose(t) { const br = Math.sin(t * 2.4); return { pos: E.V(0, 0, 0), yaw: 0, crouch: .3 + .04 * br, lean: .15, R: [.7 + .04 * br, .35, 1.3, .2], L: [.35, .35, .6, .2], bR: 0, bL: 0 } }
function setup(api) { E = api; const w = E.hero.weapons[0]; w.grp.children.forEach(c => c.visible = false); const B = buildWeapon(E.THREE, 'warrior', { variant: SWORD }); B.group.scale.setScalar(.95); B.group.position.y = -.15; w.grp.add(B.group); w.mats = [B.glow, B.crystal]; w.base = .3 }
const noop = () => {};
export default { key: 'warrior', he: 'הלוחם', weapons: [{ key: 'sword', scale: 1 }], placeWeapons, idlePose, aura: noop, windup: noop, pals, ways, defaultWay: 'cyan', MOVES: {}, HITS: {}, INFO: [], STYLES: {}, setup, glowCell: 3 };
