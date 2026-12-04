// Minimal Tank class module for the rank-tier preview only: the rig, the approved rod in each hand (char_tank_weapon.fbx)
// and the Claude set in its void purple-cyan. The real Tank FX live on the Tank page.
import { OBJLoader } from 'three/addons/loaders/OBJLoader.js';
let E, ROD = null;
const ways = { void: { he: 'סגול-ציאן', main: '#8463d6', hot: '#c4ffff', core: '#ffffff', acc: '#8ff6ff', rim: ['#8463d6', '#8ff6ff'], cells: ['#2a2930', '#4b3a80', '#8463d6', '#c4ffff', '#5a5966'], glow: '#8ff6ff' } };
function pals(way) { const w = ways[way], C = E.C; const b = { main: C(w.main), hot: C(w.hot), core: C(w.core), acc: C(w.acc), dark: C('#04050c'), smoke: C('#05060c'), tint: C(w.main) }; return { A: b, B: b, C: b, rim: [C(w.rim[0]), C(w.rim[1])], weapon: C(w.acc) } }
function placeWeapons() { const { V } = E; const f = E.heroFwd(), r = E.heroRight(); for (const [i, s] of [[0, -1], [1, 1]]) { const H = E.hand(s); const dir = V(0, .75, 0).addScaledVector(r, s * .55).addScaledVector(f, .25).normalize(); E.placeWeapon(i, H.grip, dir, f) } }
function idlePose(t) { const br = Math.sin(t * 2); return { pos: E.V(0, 0, 0), yaw: 0, crouch: .35 + .04 * br, lean: .15, R: [.25 + .03 * br, .35, .5, .1], L: [.25, .35, .5, .1], bR: 0, bL: 0 } }
const noop = () => {};
export default { key: 'tank', he: 'הטנק', weapons: [{ key: 'tankw', scale: 1.6 }, { key: 'tankw', scale: 1.6 }], placeWeapons, idlePose, aura: noop, windup: noop, pals, ways, defaultWay: 'void', MOVES: {}, HITS: {}, INFO: [], STYLES: {}, async preload(THREE) { const txt = await (await fetch('ac/tank/char_tank_weapon.obj')).text(); ROD = new OBJLoader().parse(txt);
  const M = { M_TankBlack: new THREE.MeshStandardMaterial({ color: 0x1c1a22, roughness: .4, metalness: .5, flatShading: true }), M_TankIron: new THREE.MeshStandardMaterial({ color: 0x5a5966, roughness: .3, metalness: .85, flatShading: true }), M_TankPurple: new THREE.MeshStandardMaterial({ color: 0x4b3a80, roughness: .35, metalness: .3, emissive: 0x8463d6, emissiveIntensity: 0, flatShading: true }) };
  ROD.traverse(n => { if (n.isMesh) n.material = Array.isArray(n.material) ? n.material.map(m => M[m.name] || M.M_TankIron) : (M[n.material.name] || M.M_TankIron) }); ROD.userData.glow = M.M_TankPurple },
 setup(api) { E = api; for (const w of E.hero.weapons) { w.grp.children.forEach(c => c.visible = false); const r = ROD.clone(true); r.scale.setScalar(1.7); r.position.y = -.25; w.grp.add(r); w.mats = [ROD.userData.glow] } }, glowCell: 3 };
