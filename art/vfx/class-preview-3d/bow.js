// Archer bow options v3 (Orel 12-04: "the bow is too small, the string is too close to the wood, the design is poor").
// Three big, bold bows with a deep curve so the string stands well off the limbs. Built from code so the same
// geometry previews here and exports for ARI (node export_bow.mjs) to rebuild/clean in Blender for Roblox.
// Frame: grip at the origin, limbs along +Y/-Y, +Z points at the target, the string runs between tip / tipBot.
// Holder units (the archer rig is ~5.5 tall, so these bows are ~4.2 tall, about 3/4 of the character).
//  A  Raptor: classic deep recurve, long limbs swept back hard, then curled forward; talon blades at the tips.
//  B  Crescent: one huge moon-blade arc, wide limbs with a sharp glowing outer edge and a crystal heart.
//  C  Wyvern: angular wing limbs with a kink, three layered feather blades per limb, hooked tips.
export const VARIANTS = {
  A: { name: 'Raptor', he: 'דורס: רפלקס עמוק עם אוזני טופר', nock: 4, pts: [[.46, 0], [1.0, -.3], [1.5, -.72], [1.95, -1.02], [2.2, -1.1], [2.45, -.86], [2.56, -.52]], w: [.34, .13], th: [.15, .065] },
  B: { name: 'Crescent', he: 'סהר: קשת ירח ענקית עם להב זוהר', nock: 4, pts: [[.44, 0], [.9, -.24], [1.34, -.6], [1.7, -1.02], [1.92, -1.42]], w: [.36, .12], th: [.13, .06], blade: true },
  C: { name: 'Wyvern', he: 'דרקון: כנפיים זוויתיות עם נוצות פלדה', nock: 3, pts: [[.46, 0], [1.25, -.3], [1.62, -.9], [2.12, -1.12], [2.42, -.78], [2.5, -.45]], w: [.32, .13], th: [.14, .06], angular: true, feathers: true },
};
export const TIP_Y = 2.2; // kept for older callers; use the returned tip instead
export function buildBow(THREE, o = {}) {
  const v = VARIANTS[o.variant || 'A'];
  const V = (x, y, z) => new THREE.Vector3(x, y, z);
  const core = o.core || new THREE.MeshStandardMaterial({ color: 0x14161d, roughness: .36, metalness: .55, flatShading: true });
  const trim = o.trim || new THREE.MeshStandardMaterial({ color: 0xc8d0e0, roughness: .28, metalness: .9, flatShading: true });
  const glow = o.glow || new THREE.MeshStandardMaterial({ color: 0x0b1030, roughness: .4, metalness: .2, emissive: 0x3f6bff, emissiveIntensity: 1.2, flatShading: true });
  const g = new THREE.Group(); g.name = 'Bow_' + v.name;
  const mk = s => { const P = v.pts.map(([y, z]) => V(0, s * y, z)); if (v.angular) { const cp = new THREE.CurvePath(); for (let i = 0; i < P.length - 1; i++) cp.add(new THREE.LineCurve3(P[i], P[i + 1])); return cp } return new THREE.CatmullRomCurve3(P, false, 'centripetal') };
  const curves = { 1: mk(1), '-1': mk(-1) };
  const at = (k, s) => curves[s].getPointAt(Math.min(1, Math.max(0, k)));
  const N = v.angular ? 24 : 16;
  function sweep(s, wFn, tFn, off, mat, name, side0 = 0) { // swept box strip along the limb
    const pos = [], idx = [];
    for (let i = 0; i <= N; i++) { const k = i / N, c = at(k, s), tan = at(k + .01, s).sub(at(k - .01, s)).normalize(), side = V(1, 0, 0), nrm = side.clone().cross(tan).normalize().multiplyScalar(s);
      const w = wFn(k), th = tFn(k); const base = c.clone().addScaledVector(nrm, typeof off === 'function' ? off(k) : off).addScaledVector(side, side0);
      for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) { const p = base.clone().addScaledVector(side, a * w / 2).addScaledVector(nrm, b * th / 2); pos.push(p.x, p.y, p.z) } }
    for (let i = 0; i < N; i++) for (let f = 0; f < 4; f++) { const a = i * 4 + f, b = i * 4 + (f + 1) % 4, c = a + 4, d = b + 4; s > 0 ? idx.push(a, b, d, a, d, c) : idx.push(a, d, b, a, c, d) }
    const e = N * 4; s > 0 ? idx.push(0, 2, 1, 0, 3, 2, e, e + 1, e + 2, e, e + 2, e + 3) : idx.push(0, 1, 2, 0, 2, 3, e, e + 2, e + 1, e, e + 3, e + 2);
    const geo = new THREE.BufferGeometry(); geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); geo.setIndex(idx); geo.computeVertexNormals();
    const m = new THREE.Mesh(geo, mat); m.name = name; g.add(m); return m }
  const [w0, w1] = v.w, [t0, t1] = v.th, W = k => w0 + (w1 - w0) * k, Th = k => t0 + (t1 - t0) * k;
  for (const s of [1, -1]) {
    const tag = s > 0 ? 'Top' : 'Bot';
    sweep(s, W, Th, 0, core, 'Limb' + tag);                                        // black limb core
    sweep(s, k => W(k) * .45, k => .025, k => Th(k) * .5 + .006, glow, 'Inlay' + tag);  // glow strip on the belly (target side)
    sweep(s, k => W(k) * 1.12, k => .02, k => -Th(k) * .5 - .008, trim, 'Plate' + tag); // steel back plate
    if (v.blade) { // crescent: a wide moon blade on the outer (target) edge with a glowing rim
      sweep(s, k => .05, k => .14 * Math.sin(Math.PI * Math.min(1, k * 1.1)) + .02, k => Th(k) * .5 + .08 * Math.sin(Math.PI * Math.min(1, k * 1.1)) + .02, trim, 'MoonBlade' + tag);
      sweep(s, k => .03, k => .03, k => Th(k) * .5 + .16 * Math.sin(Math.PI * Math.min(1, k * 1.1)) + .04, glow, 'MoonEdge' + tag) }
    if (v.feathers) for (let f = 0; f < 3; f++) { // wyvern: three steel feather blades on the back of each limb
      const k = .45 + f * .17, c = at(k, s), tan = at(k + .02, s).sub(at(k - .02, s)).normalize(); const sh = new THREE.Shape(); sh.moveTo(0, 0); sh.lineTo(.5 - f * .08, .06); sh.lineTo(.12, .17); sh.lineTo(0, .1);
      const fg = new THREE.ExtrudeGeometry(sh, { depth: .03, bevelEnabled: false }); fg.translate(0, 0, -.015); const fm = new THREE.Mesh(fg, f === 1 ? glow : trim);
      const d = V(0, s * .5, 1).normalize(), u = V(0, -d.z, d.y); fm.position.copy(c).add(V(0, 0, .04)); fm.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(d, u, V(1, 0, 0))); fm.name = 'Feather' + tag + f; g.add(fm) }
    // tip: big talon blade pointing forward/outward + glowing string nock
    const tip = at(1, s), tan = at(1, s).sub(at(.97, s)).normalize(); const blade = new THREE.ConeGeometry(.1, v.angular ? .75 : .6, 4); blade.translate(0, (v.angular ? .75 : .6) / 2, 0);
    const bm = new THREE.Mesh(blade, trim); bm.position.copy(tip); bm.quaternion.setFromUnitVectors(V(0, 1, 0), tan.clone().add(V(0, 0, v.angular ? .9 : .5)).normalize()); bm.scale.set(1, 1, .45); bm.name = 'Talon' + tag; g.add(bm);
    const nock = new THREE.Mesh(new THREE.OctahedronGeometry(.08, 0), glow); nock.position.set(0, s * v.pts[v.nock][0], v.pts[v.nock][1]); nock.name = 'Nock' + tag; g.add(nock);
  }
  // riser: a bigger grip block with a forward shield fin, collars, an arrow-rest crystal
  const R = .5; const riser = new THREE.Shape(); riser.moveTo(-.09, -R); riser.lineTo(.09, -R); riser.lineTo(.13, -.18); riser.lineTo(.09, .18); riser.lineTo(.13, R); riser.lineTo(-.08, R); riser.lineTo(-.12, .12); riser.lineTo(-.07, -.18);
  const rg = new THREE.ExtrudeGeometry(riser, { depth: .15, bevelEnabled: true, bevelThickness: .02, bevelSize: .015, bevelSegments: 1 }); rg.translate(0, 0, -.075); rg.rotateY(Math.PI / 2);
  const rm = new THREE.Mesh(rg, core); rm.name = 'Riser'; g.add(rm);
  for (const y of [-.47, .47, -.17, .17]) { const c = new THREE.Mesh(new THREE.CylinderGeometry(.11, .11, .05, 6), trim); c.position.set(0, y, 0); c.name = 'Collar'; g.add(c) }
  const wrap = new THREE.Mesh(new THREE.CylinderGeometry(.1, .1, .3, 6), new THREE.MeshStandardMaterial({ color: 0x241a14, roughness: .9, flatShading: true })); wrap.name = 'GripWrap'; g.add(wrap);
  const fin = new THREE.Shape(); fin.moveTo(0, -.42); fin.quadraticCurveTo(.42, -.1, .5, .3); fin.quadraticCurveTo(.25, .05, 0, .42); fin.lineTo(0, -.42);
  const fg = new THREE.ExtrudeGeometry(fin, { depth: .04, bevelEnabled: false }); fg.translate(0, 0, -.02); fg.rotateY(-Math.PI / 2);
  const fm = new THREE.Mesh(fg, trim); fm.position.set(0, 0, .1); fm.name = 'ShieldFin'; g.add(fm);
  const fi = new THREE.Mesh(fg, glow); fi.position.set(0, 0, .12); fi.scale.set(1.3, .7, .7); fi.name = 'ShieldInlay'; g.add(fi);
  const gem = new THREE.Mesh(new THREE.OctahedronGeometry(.12, 0), glow); gem.position.set(0, .3, .14); gem.scale.set(.8, 1.6, .8); gem.name = 'RestCrystal'; g.add(gem);
  if (v.blade) { const heart = new THREE.Mesh(new THREE.OctahedronGeometry(.2, 0), glow); heart.position.set(0, 0, .3); heart.scale.set(.6, 1.3, .6); heart.name = 'MoonHeart'; g.add(heart) }
  let tris = 0; g.traverse(n => { if (n.isMesh) tris += (n.geometry.index ? n.geometry.index.count : n.geometry.attributes.position.count) / 3 });
  const np = s => V(0, s * v.pts[v.nock][0], v.pts[v.nock][1]);
  return { group: g, core, trim, glow, tip: np(1), tipBot: np(-1), tris: Math.round(tris), name: v.name };
}
