// Assassin dagger options (Orel 12-04: apply today's feedback to the Assassin; the old blades read small and weak).
// Three big code-built blade pairs, so the same geometry previews here and can be exported for ARI to rebuild in Blender.
// Frame: grip at the origin, blade along +Y (tip at about y = 2.0 world units, about a third of the 5.5 rig),
// the cutting edge faces +X, thickness along Z. Black core, steel trim, and a glow edge in the set colour.
//  A  Fang: a broad curved fang blade with a serrated spine, a spiked crossguard and a glowing outer edge.
//  B  Night kunai: a long leaf-shaped double-edged blade with a glowing fuller and a big ring pommel with chain links.
//  C  Reaper hook: a karambit-style hooked blade with a second inner spike, back teeth and two glow lines.
export const DAGGERS = {
  A: { name: 'Fang', he: 'ניב: להב מעוקל ורחב עם גב משונן' },
  B: { name: 'Night kunai', he: 'קונאי לילה: להב עלה ארוך עם טבעת ושרשרת' },
  C: { name: 'Reaper hook', he: 'וו הקוצר: להב מכופף כמו טופר עם קוץ פנימי' },
};
export const TIP_Y = 2.0;
export function buildDagger(THREE, o = {}) {
  const k = o.variant || 'A', mir = o.mirror ? -1 : 1;
  const core = o.core || new THREE.MeshStandardMaterial({ color: 0x2a2531, roughness: .3, metalness: .55, flatShading: true });
  const trim = o.trim || new THREE.MeshStandardMaterial({ color: 0x9ea2ae, roughness: .32, metalness: .85, flatShading: true });
  const glow = o.glow || new THREE.MeshStandardMaterial({ color: 0x300408, roughness: .4, metalness: .2, emissive: 0xff1a2e, emissiveIntensity: 1.4, flatShading: true });
  const g = new THREE.Group(); g.name = 'Dagger_' + DAGGERS[k].name;
  const add = (geo, mat, name, f) => { const m = new THREE.Mesh(geo, mat); m.name = name; if (f) f(m); g.add(m); return m };
  // a flat polygon (x, y) extruded along Z and centred, with a small bevel so the edges catch light
  const plate = (pts, depth, mat, name, bevel = .012, z = 0) => { const sh = new THREE.Shape(); sh.moveTo(pts[0][0] * mir, pts[0][1]); for (const p of pts.slice(1)) sh.lineTo(p[0] * mir, p[1]);
    const geo = new THREE.ExtrudeGeometry(sh, { depth, bevelEnabled: bevel > 0, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 1 }); geo.translate(0, 0, -depth / 2 + z); return add(geo, mat, name) };
  const grip = (y0, y1, r, n = 6) => { add(new THREE.CylinderGeometry(r, r * 1.08, y1 - y0, 6).translate(0, (y0 + y1) / 2, 0), core, 'Grip');
    for (let i = 0; i < n; i++) { const y = y0 + (i + .5) * (y1 - y0) / n; add(new THREE.TorusGeometry(r * 1.05, r * .28, 4, 8).rotateX(Math.PI / 2).translate(0, y, 0), trim, 'Wrap' + i) } };
  if (k === 'A') {
    grip(-.52, .02, .085);
    add(new THREE.OctahedronGeometry(.13, 0).scale(1, 1.5, 1).translate(0, -.62, 0), trim, 'Pommel');
    plate([[-.42, .02], [-.5, .16], [-.2, .12], [.2, .12], [.58, .2], [.46, .02], [.2, -.04], [-.2, -.04]], .16, trim, 'Guard');
    // the fang: broad at the base, curving toward +X at the tip
    const blade = [[-.16, .12], [.2, .12], [.36, .5], [.46, .95], [.5, 1.35], [.44, 1.7], [.3, 2.02], [.16, 1.8], [.05, 1.45], [-.05, 1.05], [-.12, .62]];
    plate(blade, .07, core, 'Blade', .015);
    plate([[.2, .12], [.36, .5], [.46, .95], [.5, 1.35], [.44, 1.7], [.3, 2.02], [.3, 1.86], [.37, 1.62], [.41, 1.33], [.37, .96], [.27, .52], [.13, .16]], .09, glow, 'Edge', .01);
    for (let i = 0; i < 6; i++) { const y = .3 + i * .22, x = -.13 + i * .02 + (i > 3 ? (i - 3) * .03 : 0); plate([[x, y], [x - .12, y + .06], [x + .01, y + .13]], .06, trim, 'Tooth' + i, .006) }
    plate([[-.03, .3], [.03, .3], [.12, 1.4], [.06, 1.4]], .1, glow, 'Fuller', 0);
  } else if (k === 'B') {
    grip(-.55, .0, .07, 7);
    add(new THREE.TorusGeometry(.2, .05, 6, 14).translate(0, -.78, 0), trim, 'Ring');
    add(new THREE.TorusGeometry(.2, .02, 4, 14).translate(0, -.78, .03), glow, 'RingGlow');
    for (let i = 0; i < 3; i++) add(new THREE.TorusGeometry(.08, .025, 4, 8).rotateY(i % 2 ? Math.PI / 2 : 0).translate(0, -1.05 - i * .14, 0), trim, 'Link' + i);
    plate([[-.22, -.02], [.22, -.02], [.14, .1], [-.14, .1]], .14, trim, 'Collar');
    const leaf = [[0, .05], [.2, .35], [.27, .8], [.22, 1.3], [.1, 1.8], [0, 2.1], [-.1, 1.8], [-.22, 1.3], [-.27, .8], [-.2, .35]];
    plate(leaf, .06, core, 'Blade', .02);
    plate([[.2, .35], [.27, .8], [.22, 1.3], [.1, 1.8], [0, 2.1], [.04, 1.8], [.15, 1.3], [.2, .8], [.14, .38]], .11, glow, 'EdgeR', .008);
    plate([[-.2, .35], [-.27, .8], [-.22, 1.3], [-.1, 1.8], [0, 2.1], [-.04, 1.8], [-.15, 1.3], [-.2, .8], [-.14, .38]], .11, glow, 'EdgeL', .008);
    plate([[-.025, .2], [.025, .2], [.02, 1.75], [-.02, 1.75]], .12, glow, 'Fuller', 0);
  } else {
    grip(-.5, .02, .08);
    add(new THREE.ConeGeometry(.1, .3, 5).rotateZ(Math.PI).translate(0, -.66, 0), trim, 'Spike');
    add(new THREE.TorusGeometry(.13, .04, 5, 10).rotateY(Math.PI / 2).translate(0, -.42, 0), trim, 'FingerRing');
    plate([[-.3, -.02], [.34, -.02], [.42, .1], [-.36, .1]], .15, trim, 'Guard');
    // the hook: rises, bends hard toward +X and curls back down at the tip
    const hook = [[-.14, .08], [.16, .08], [.24, .6], [.36, 1.1], [.6, 1.55], [.92, 1.82], [1.1, 1.75], [.86, 1.98], [.52, 1.98], [.22, 1.75], [.02, 1.3], [-.1, .7]];
    plate(hook, .07, core, 'Blade', .015);
    plate([[.16, .08], [.24, .6], [.36, 1.1], [.6, 1.55], [.92, 1.82], [1.1, 1.75], [.92, 1.72], [.58, 1.45], [.29, 1.08], [.17, .6], [.08, .1]], .085, glow, 'Edge', .008);
    plate([[-.1, .7], [-.34, .95], [-.06, .98]], .07, trim, 'InnerSpike', .01);
    for (let i = 0; i < 4; i++) { const y = 1.15 + i * .15, x = .02 + i * .1; plate([[x, y], [x - .12, y + .13], [x + .05, y + .1]], .06, trim, 'Tooth' + i, .006) }
    plate([[-.02, .3], [.04, .3], [.3, 1.4], [.24, 1.42]], .09, glow, 'Line', 0);
  }
  let tris = 0; g.traverse(n => { if (n.isMesh) tris += (n.geometry.index ? n.geometry.index.count : n.geometry.attributes.position.count) / 3 });
  return { group: g, core, trim, glow, tris: Math.round(tris), name: DAGGERS[k].name };
}
