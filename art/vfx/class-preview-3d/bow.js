// New Archer bow ("Wildwatch Talon"): a low-poly hunting recurve built from code, so the same geometry can be
// previewed here and exported for ARI (node export_bow.mjs -> bow.obj) to rebuild/clean in Blender for Roblox.
// Frame: grip at the origin, limbs along +Y/-Y (tips at y = +-TIP_Y), +Z points at the target. Holder units
// (the archer rig is ~5.5 tall). Budget: ~1.1k triangles, 3 materials (black core, steel trim, glow inlay).
export const TIP_Y = 1.36;
export function buildBow(THREE, o = {}) {
  const V = (x, y, z) => new THREE.Vector3(x, y, z);
  const core = o.core || new THREE.MeshStandardMaterial({ color: 0x14161d, roughness: .38, metalness: .55, flatShading: true });
  const trim = o.trim || new THREE.MeshStandardMaterial({ color: 0xc3cbdc, roughness: .3, metalness: .85, flatShading: true });
  const glow = o.glow || new THREE.MeshStandardMaterial({ color: 0x0b1030, roughness: .4, metalness: .2, emissive: 0x3f6bff, emissiveIntensity: 1.2, flatShading: true });
  const g = new THREE.Group(); g.name = 'Bow_WildwatchTalon';
  // limb centre line: from the riser (y=.34) to the tip; bends back toward the archer (-Z), the last 18% recurves forward
  const limbC = (k, s) => { // k 0..1 along the limb, s = +1 top / -1 bottom
    const y = .34 + k * (TIP_Y - .34); const back = -.42 * Math.pow(k, 1.6); const rec = k > .74 ? .34 * Math.pow((k - .74) / .26, 2) : 0;
    return V(0, s * y, back + rec) };
  const N = 12;
  function sweep(s, wFn, tFn, zOff, mat, name) { // flat strip swept along the limb, 4-sided cross-section
    const pos = [], idx = [];
    for (let i = 0; i <= N; i++) { const k = i / N, c = limbC(k, s), c2 = limbC(Math.min(1, k + .01), s), c1 = limbC(Math.max(0, k - .01), s);
      const tan = c2.clone().sub(c1).normalize(), side = V(1, 0, 0), nrm = side.clone().cross(tan).normalize().multiplyScalar(s);
      const w = wFn(k), th = tFn(k); const base = c.clone().addScaledVector(nrm, typeof zOff === 'function' ? zOff(k) : zOff);
      for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) { const p = base.clone().addScaledVector(side, a * w / 2).addScaledVector(nrm, b * th / 2); pos.push(p.x, p.y, p.z) } }
    for (let i = 0; i < N; i++) for (let f = 0; f < 4; f++) { const a = i * 4 + f, b = i * 4 + (f + 1) % 4, c = a + 4, d = b + 4; s > 0 ? idx.push(a, b, d, a, d, c) : idx.push(a, d, b, a, c, d) }
    const e = N * 4; s > 0 ? idx.push(0, 2, 1, 0, 3, 2, e, e + 1, e + 2, e, e + 2, e + 3) : idx.push(0, 1, 2, 0, 2, 3, e, e + 2, e + 1, e, e + 3, e + 2);
    const geo = new THREE.BufferGeometry(); geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); geo.setIndex(idx); geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, mat); m.name = name; g.add(m); return m }
  for (const s of [1, -1]) {
    const tag = s > 0 ? 'Top' : 'Bot';
    sweep(s, k => .17 - .1 * k, k => .075 - .035 * k, 0, core, 'Limb' + tag);                 // black limb core
    sweep(s, k => .09 - .05 * k, k => .02, k => .05 - .02 * k, glow, 'LimbInlay' + tag);           // glowing inlay on the belly (faces the target)
    sweep(s, k => .19 - .1 * k, k => .016, k => -.045 + .015 * k, trim, 'LimbPlate' + tag);        // steel back plate
    // tip talon: a swept blade pointing forward/outward at each limb end + a string nock
    const tip = limbC(1, s); const blade = new THREE.ConeGeometry(.07, .42, 4); blade.translate(0, .21, 0);
    const bm = new THREE.Mesh(blade, trim); bm.position.copy(tip); bm.quaternion.setFromUnitVectors(V(0, 1, 0), V(0, s * .55, 1).normalize()); bm.scale.set(1, 1, .45); bm.name = 'Talon' + tag; g.add(bm);
    const nock = new THREE.Mesh(new THREE.OctahedronGeometry(.055, 0), glow); nock.position.copy(tip); nock.name = 'Nock' + tag; g.add(nock);
  }
  // riser: grip block, steel collars, arrow-rest crystal, front hawk-wing guard
  const riser = new THREE.Shape(); riser.moveTo(-.07, -.38); riser.lineTo(.07, -.38); riser.lineTo(.1, -.14); riser.lineTo(.07, .14); riser.lineTo(.1, .38); riser.lineTo(-.06, .38); riser.lineTo(-.09, .1); riser.lineTo(-.05, -.14);
  const rg = new THREE.ExtrudeGeometry(riser, { depth: .11, bevelEnabled: true, bevelThickness: .015, bevelSize: .012, bevelSegments: 1 }); rg.translate(0, 0, -.055); rg.rotateY(Math.PI / 2);
  const rm = new THREE.Mesh(rg, core); rm.name = 'Riser'; g.add(rm);
  for (const y of [-.36, .36, -.13, .13]) { const c = new THREE.Mesh(new THREE.CylinderGeometry(.085, .085, .04, 6), trim); c.position.set(0, y, 0); c.name = 'Collar'; g.add(c) }
  const wrap = new THREE.Mesh(new THREE.CylinderGeometry(.075, .075, .22, 6), new THREE.MeshStandardMaterial({ color: 0x241a14, roughness: .9, flatShading: true })); wrap.name = 'GripWrap'; g.add(wrap);
  const gem = new THREE.Mesh(new THREE.OctahedronGeometry(.08, 0), glow); gem.position.set(0, .2, .1); gem.scale.set(.8, 1.5, .8); gem.name = 'RestCrystal'; g.add(gem);
  const wing = new THREE.Shape(); wing.moveTo(0, -.02); wing.quadraticCurveTo(.16, .02, .3, .2); wing.quadraticCurveTo(.12, .1, 0, .06);
  const wg = new THREE.ExtrudeGeometry(wing, { depth: .03, bevelEnabled: false }); wg.translate(0, 0, -.015);
  for (const s of [1, -1]) { const w = new THREE.Mesh(wg, trim); w.position.set(0, .02 * s, .06); w.rotation.set(0, -Math.PI / 2, s > 0 ? .5 : -.5); w.scale.set(1, s, 1); w.name = 'WingGuard'; g.add(w);
    const wi = new THREE.Mesh(wg, glow); wi.position.set(0, .02 * s, .065); wi.rotation.copy(w.rotation); wi.scale.set(.6, s * .6, 1.2); wi.name = 'WingInlay'; g.add(wi) }
  let tris = 0; g.traverse(n => { if (n.isMesh) tris += (n.geometry.index ? n.geometry.index.count : n.geometry.attributes.position.count) / 3 });
  return { group: g, core, trim, glow, tip: limbC(1, 1), tipBot: limbC(1, -1), tris: Math.round(tris) };
}
