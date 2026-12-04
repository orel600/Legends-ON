// Archer arrow options (Orel 12-04 picked the Wyvern bow C, now picks the arrow that goes with it).
// Built from code so the same geometry previews here and exports for ARI (node export_arrow.mjs <out.obj> <A|B|C>).
// Frame: the nock (tail) is at the origin, the arrow points along +Z, the tip sits at about z = 2.0.
// Black core, steel trim, and a glow rim in the set colour, all angular to match the Wyvern bow.
//  A  Fang: a curved dragon-fang head with a back barb, hex shaft with a glow inlay, three steel wing vanes.
//  B  Shard: a long crystal-shard head in a steel claw collar, energy fletching made of glow blades, crystal nock.
//  C  Barb: a wide black broadhead with a glowing rim, barbs down the shaft, split hooked steel fletching.
export const ARROWS = {
  A: { name: 'Fang', he: 'ניב: ראש ניב דרקון ונוצות פלדה' },
  B: { name: 'Shard', he: 'רסיס: ראש קריסטל ונוצות אנרגיה' },
  C: { name: 'Barb', he: 'קוץ: ראש רחב עם שוליים זוהרים וקוצים' },
};
export const ARROW_LEN = 2.0;
export function buildArrow(THREE, o = {}) {
  const k = o.variant || 'A', v = ARROWS[k];
  const V = (x, y, z) => new THREE.Vector3(x, y, z);
  const core = o.core || new THREE.MeshStandardMaterial({ color: 0x14161d, roughness: .36, metalness: .55, flatShading: true });
  const trim = o.trim || new THREE.MeshStandardMaterial({ color: 0xc8d0e0, roughness: .28, metalness: .9, flatShading: true });
  const glow = o.glow || new THREE.MeshStandardMaterial({ color: 0x0b1030, roughness: .4, metalness: .2, emissive: 0x3f6bff, emissiveIntensity: 1.2, flatShading: true });
  const g = new THREE.Group(); g.name = 'Arrow_' + v.name;
  const add = (geo, mat, name, f) => { const m = new THREE.Mesh(geo, mat); m.name = name; if (f) f(m); g.add(m); return m };
  // a flat polygon (x,y pairs) extruded thin, laid in the plane that holds +Z, rotated about Z by `rot`
  const blade = (pts, depth, mat, name, rot, z, out = 0) => {
    const sh = new THREE.Shape(); sh.moveTo(pts[0][0], pts[0][1]); for (const p of pts.slice(1)) sh.lineTo(p[0], p[1]);
    const geo = new THREE.ExtrudeGeometry(sh, { depth, bevelEnabled: false }); geo.translate(0, 0, -depth / 2);
    // shape x = along the arrow (+Z), shape y = outward from the shaft
    geo.rotateY(-Math.PI / 2); // shape x -> +Z, extrude -> x
    return add(geo, mat, name, m => { m.position.set(0, 0, z); m.rotation.z = rot; m.translateY(out) });
  };
  const shaft = (r, z0, z1, sides, mat, name) => add(new THREE.CylinderGeometry(r, r, z1 - z0, sides).rotateX(Math.PI / 2).translate(0, 0, (z0 + z1) / 2), mat, name);
  const T = Math.PI * 2;
  if (k === 'A') {
    shaft(.045, .05, 1.38, 6, core, 'Shaft');
    for (let i = 0; i < 3; i++) blade([[0, 0], [1.26, 0], [1.2, .018], [0, .018]], .012, glow, 'Inlay' + i, i * T / 3 + T / 6, .1, .038);
    // fang head: a curved 4-sided horn plus a back barb
    const fang = blade([[0, -.09], [.2, -.11], [.42, -.06], [.5, .02], [.3, .02], [.12, .1], [0, .09]], .07, core, 'FangHead', 0, 1.33);
    blade([[.03, .085], [.33, .035], [.5, .02], [.31, .055], [.12, .115]], .074, glow, 'FangEdge', 0, 1.33);
    blade([[0, 0], [.16, 0], [-.04, -.16]], .05, trim, 'FangBarb', 0, 1.33, -.08);
    add(new THREE.CylinderGeometry(.075, .06, .08, 6).rotateX(Math.PI / 2), trim, 'Collar', m => m.position.z = 1.34);
    for (let i = 0; i < 3; i++) blade([[0, 0], [.42, 0], [.3, .13], [.12, .2], [-.05, .17]], .014, i === 0 ? glow : trim, 'Vane' + i, i * T / 3, .1, .04);
    add(new THREE.CylinderGeometry(.06, .05, .07, 6).rotateX(Math.PI / 2), trim, 'Nock', m => m.position.z = .03);
    void fang;
  } else if (k === 'B') {
    shaft(.04, .05, 1.2, 6, core, 'Shaft');
    shaft(.052, .55, .6, 6, trim, 'Band');
    for (let i = 0; i < 3; i++) blade([[0, 0], [1.1, 0], [1.05, .016], [0, .016]], .012, glow, 'Inlay' + i, i * T / 3, .08, .034);
    const crys = add(new THREE.OctahedronGeometry(.12, 0), glow, 'CrystalHead', m => { m.scale.set(.85, .85, 3); m.position.z = 1.32 });
    add(new THREE.OctahedronGeometry(.12, 0), core, 'CrystalCore', m => { m.scale.set(.42, .42, 2.4); m.position.z = 1.31 });
    for (let i = 0; i < 3; i++) blade([[0, .02], [.3, 0], [.4, .06], [.1, .07]], .03, trim, 'Claw' + i, i * T / 3, 1.12, .03);
    for (let i = 0; i < 4; i++) blade([[0, 0], [.46, 0], [.26, .1], [.04, .22]], .01, glow, 'EnergyVane' + i, i * T / 4 + T / 8, .08, .035);
    for (let i = 0; i < 4; i++) blade([[.04, 0], [.34, 0], [.22, .05], [.06, .13]], .03, core, 'VaneSpine' + i, i * T / 4 + T / 8, .08, .03);
    add(new THREE.OctahedronGeometry(.07, 0), glow, 'NockCrystal', m => { m.scale.set(1, 1, 1.6); m.position.z = .02 });
    void crys;
  } else {
    shaft(.05, .05, 1.3, 4, core, 'Shaft');
    for (let i = 0; i < 4; i++) blade([[0, 0], [1.18, 0], [1.1, .016], [0, .016]], .012, glow, 'Rim' + i, i * T / 4 + T / 8, .1, .045);
    // broadhead: wide flat black blade with two back barbs and a glowing rim
    blade([[0, 0], [.1, .2], [.46, 0], [.1, -.2], [-.08, -.28], [0, -.06], [0, .06], [-.08, .28]], .04, core, 'Broadhead', 0, 1.3);
    blade([[.1, .2], [.46, 0], [.1, -.2], [.13, -.17], [.4, 0], [.13, .17]], .05, glow, 'BroadRim', 0, 1.3);
    blade([[.03, .02], [.3, 0], [.03, -.02]], .17, trim, 'Ridge', 0, 1.3);
    for (let j = 0; j < 3; j++) for (let i = 0; i < 2; i++) blade([[0, 0], [.1, 0], [-.05, .11]], .035, core, 'Barb' + j + i, i * Math.PI + T / 4 + j * .5, .55 + j * .2, .045);
    for (let i = 0; i < 3; i++) {
      blade([[0, 0], [.4, 0], [.46, .08], [.28, .06], [.2, .18], [-.04, .12]], .014, trim, 'Hook' + i, i * T / 3, .08, .045);
      blade([[.04, .1], [.22, .17], [.28, .07], [.44, .085]], .02, glow, 'HookEdge' + i, i * T / 3, .08, .045);
    }
    add(new THREE.BoxGeometry(.11, .11, .07), trim, 'Nock', m => { m.position.z = .03; m.rotation.z = Math.PI / 4 });
  }
  // bigger heads so the silhouette reads on a phone: scale every head piece 1.4x about its own base
  const HEAD = /^(Fang|Collar|Crystal|Claw|Broad|Ridge)/;
  g.traverse(n => { if (n.isMesh && HEAD.test(n.name)) { n.scale.multiplyScalar(1.4); n.position.x *= 1.4; n.position.y *= 1.4 } });
  let tris = 0; g.traverse(n => { if (n.isMesh) tris += (n.geometry.index ? n.geometry.index.count : n.geometry.attributes.position.count) / 3 });
  return { group: g, core, trim, glow, tris: Math.round(tris), name: v.name, len: ARROW_LEN };
}
