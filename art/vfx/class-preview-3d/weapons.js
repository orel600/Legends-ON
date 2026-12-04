// Weapon options for the picks page (Orel 12-04: a "Weapons" section, 3 options per class with a turntable each).
// Code-built low-poly weapons like bow.js / dagger.js, so the same geometry can be exported for ARI to rebuild in Blender.
// Frame: grip at the origin, the weapon along +Y, the cutting edge (if any) faces +X, thickness along Z.
// Black core, steel trim and a glow material in the class colour (Warrior cyan, Mage cold white).
//  Warrior swords:  A Stormbreaker (broad greatsword, glowing fuller, winged guard, crystal)
//                   B Tidefang (wide curved single edge, notched spine, round guard)
//                   C Skyrend (zigzag lightning blade with a forked tip and a glowing channel)
//  Mage staffs:     A Halo (crystal floating in two crossed rings with orbiting shards)
//                   B Crescent (a big crescent moon head with a crystal hanging inside it)
//                   C Rune spire (three claws gripping a crystal, glowing rune bands down the shaft)
export const WEAPONS = {
  warrior: {
    A: ['שובר הסערה', 'חרב גדולה ורחבה, תעלה זוהרת במרכז, מגן עם כנפיים וקריסטל. הכי קלאסית וכבדה.'],
    B: ['ניב הגאות', 'להב רחב ומעוקל עם צד אחד חד וזוהר, גב עם חריצים ומגן עגול. הכי מהירה במראה.'],
    C: ['קורע השמיים', 'להב זיגזג כמו ברק, קצה מפוצל לשניים ותעלת ברק זוהרת. הכי אגרסיבית.'],
  },
  mage: {
    A: ['הילה', 'קריסטל מרחף בתוך שתי טבעות מוצלבות, עם רסיסים שמסתובבים סביבו. הכי קסום.'],
    B: ['סהר', 'ראש בצורת ירח סהר ענק, וקריסטל תלוי בתוכו. הכי בולט מרחוק.'],
    C: ['צריח רונות', 'שלושה טפרים מחזיקים קריסטל, וטבעות רונות זוהרות לאורך המטה. הכי עתיק.'],
  },
};
export function buildWeapon(THREE, cls, o = {}) {
  const k = o.variant || 'A';
  const glowCol = o.glowCol ?? (cls === 'mage' ? 0xdff3ff : 0x19e0ff);
  const core = new THREE.MeshStandardMaterial({ color: 0x24222b, roughness: .32, metalness: .55, flatShading: true });
  const trim = new THREE.MeshStandardMaterial({ color: 0x9ea2ae, roughness: .3, metalness: .85, flatShading: true });
  const glow = new THREE.MeshStandardMaterial({ color: 0x0a1418, roughness: .4, metalness: .2, emissive: glowCol, emissiveIntensity: 1.0, flatShading: true });
  const crystal = new THREE.MeshStandardMaterial({ color: glowCol, roughness: .15, metalness: .1, emissive: glowCol, emissiveIntensity: .9, transparent: true, opacity: .9, flatShading: true });
  const g = new THREE.Group(); g.name = 'Weapon_' + cls + '_' + k;
  const add = (geo, mat, name) => { const m = new THREE.Mesh(geo, mat); m.name = name; g.add(m); return m };
  const plate = (pts, depth, mat, name, bevel = .012, z = 0) => { const sh = new THREE.Shape(); sh.moveTo(pts[0][0], pts[0][1]); for (const p of pts.slice(1)) sh.lineTo(p[0], p[1]);
    const geo = new THREE.ExtrudeGeometry(sh, { depth, bevelEnabled: bevel > 0, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 1 }); geo.translate(0, 0, -depth / 2 + z); return add(geo, mat, name) };
  const mirror = pts => pts.concat(pts.slice().reverse().map(([x, y]) => [-x, y]));
  const grip = (y0, y1, r, n = 6) => { add(new THREE.CylinderGeometry(r, r * 1.08, y1 - y0, 6).translate(0, (y0 + y1) / 2, 0), core, 'Grip');
    for (let i = 0; i < n; i++) { const y = y0 + (i + .5) * (y1 - y0) / n; add(new THREE.TorusGeometry(r * 1.05, r * .28, 4, 8).rotateX(Math.PI / 2).translate(0, y, 0), trim, 'Wrap' + i) } };
  if (cls === 'warrior') {
    if (k === 'A') {
      grip(-.85, 0, .1, 7); add(new THREE.OctahedronGeometry(.17, 0).scale(1, 1.4, 1).translate(0, -1.0, 0), trim, 'Pommel');
      plate(mirror([[0, -.12], [.3, -.08], [.62, .02], [.82, .22], [.64, .2], [.42, .16]]).concat([[0, .2]]), .2, trim, 'Guard');
      add(new THREE.OctahedronGeometry(.13, 0).scale(1, 1.3, .7).translate(0, .06, 0), crystal, 'GuardCrystal');
      plate(mirror([[.3, .18], [.34, 2.6], [.2, 3.15], [0, 3.45]]), .09, core, 'Blade', .018);
      plate(mirror([[.31, .2], [.35, 2.6], [.21, 3.15], [0, 3.47], [0, 3.33], [.15, 3.08], [.27, 2.58], [.25, .22]]).slice(0, 8), .12, glow, 'EdgeR', .006);
      plate([[-.31, .2], [-.35, 2.6], [-.21, 3.15], [0, 3.47], [0, 3.33], [-.15, 3.08], [-.27, 2.58], [-.25, .22]], .12, glow, 'EdgeL', .006);
      plate([[-.05, .35], [.05, .35], [.04, 2.75], [0, 2.85], [-.04, 2.75]], .14, glow, 'Fuller', 0);
    } else if (k === 'B') {
      grip(-.8, 0, .095, 6); add(new THREE.CylinderGeometry(.14, .1, .16, 6).translate(0, -.88, 0), trim, 'Pommel');
      add(new THREE.TorusGeometry(.32, .07, 5, 12).rotateX(Math.PI / 2).translate(0, .04, 0), trim, 'Tsuba');
      add(new THREE.TorusGeometry(.32, .025, 4, 12).rotateX(Math.PI / 2).translate(0, .1, 0), glow, 'TsubaGlow');
      // wide curved blade: the edge (+X) bulges forward, the spine has notches, the tip sweeps back
      const blade = [[-.22, .1], [.24, .1], [.38, .9], [.48, 1.7], [.46, 2.4], [.3, 2.95], [-.02, 3.3], [.02, 2.9], [-.06, 2.5], [-.12, 2.45], [-.1, 2.05], [-.18, 2.0], [-.16, 1.55], [-.24, 1.5], [-.22, .9]];
      plate(blade, .09, core, 'Blade', .016);
      plate([[.24, .1], [.38, .9], [.48, 1.7], [.46, 2.4], [.3, 2.95], [-.02, 3.3], [.14, 2.82], [.33, 2.36], [.36, 1.7], [.27, .92], [.15, .12]], .12, glow, 'Edge', .006);
      plate([[-.1, .4], [-.05, .4], [.02, 2.2], [-.04, 2.2]], .13, glow, 'Line', 0);
    } else {
      grip(-.85, 0, .1, 7); add(new THREE.ConeGeometry(.13, .34, 5).rotateZ(Math.PI).translate(0, -1.02, 0), trim, 'Spike');
      plate(mirror([[0, -.1], [.36, -.06], [.7, .3], [.5, .26], [.3, .14]]).concat([[0, .18]]), .18, trim, 'Guard');
      // zigzag lightning blade with a forked tip
      const R = [[.26, .15], [.36, .8], [.18, 1.15], [.4, 1.75], [.2, 2.1], [.42, 2.75], [.3, 3.4], [.08, 3.0]];
      const blade = R.concat([[0, 2.95]]).concat(R.slice().reverse().map(([x, y]) => [-x * .9, y - .12]));
      plate(blade, .09, core, 'Blade', .016);
      plate([[0, .2], [.12, .8], [-.05, 1.2], [.13, 1.8], [-.05, 2.2], [.12, 2.8], [.04, 2.85], [-.12, 2.2], [.06, 1.8], [-.13, 1.2], [.05, .8], [-.07, .2]], .13, glow, 'Lightning', 0);
      plate([[.36, .8], [.18, 1.15], [.4, 1.75], [.2, 2.1], [.42, 2.75], [.3, 3.4], [.3, 3.2], [.36, 2.78], [.15, 2.1], [.34, 1.76], [.12, 1.15], [.3, .82]], .12, glow, 'Edge', .006);
    }
  } else if (cls === 'mage') {
    const shaft = (h, r = .07) => { add(new THREE.CylinderGeometry(r, r * 1.15, h, 6).translate(0, h / 2 - .9, 0), core, 'Shaft'); add(new THREE.ConeGeometry(r * 1.3, .3, 6).rotateZ(Math.PI).translate(0, -1.05, 0), trim, 'Ferrule') };
    if (k === 'A') {
      shaft(4.3); grip(.3, 1.1, .085, 5);
      add(new THREE.CylinderGeometry(.14, .08, .3, 6).translate(0, 3.45, 0), trim, 'Collar');
      add(new THREE.OctahedronGeometry(.3, 0).scale(.8, 1.6, .8).translate(0, 4.1, 0), crystal, 'Crystal');
      add(new THREE.TorusGeometry(.62, .045, 5, 20).translate(0, 4.1, 0), trim, 'RingA');
      add(new THREE.TorusGeometry(.62, .02, 4, 20).translate(0, 4.1, .05), glow, 'RingAGlow');
      add(new THREE.TorusGeometry(.55, .045, 5, 20).rotateY(Math.PI / 2).rotateZ(.5).translate(0, 4.1, 0), trim, 'RingB');
      for (let i = 0; i < 4; i++) { const a = i / 4 * Math.PI * 2 + .4; add(new THREE.OctahedronGeometry(.08, 0).scale(1, 1.8, 1).translate(Math.cos(a) * .9, 4.1 + Math.sin(a * 2) * .15, Math.sin(a) * .9), crystal, 'Shard' + i) }
      for (const y of [1.6, 2.4]) add(new THREE.TorusGeometry(.085, .025, 4, 10).rotateX(Math.PI / 2).translate(0, y, 0), glow, 'Band' + y);
    } else if (k === 'B') {
      shaft(4.0); grip(.3, 1.1, .085, 5);
      add(new THREE.CylinderGeometry(.13, .08, .26, 6).translate(0, 3.2, 0), trim, 'Collar');
      // crescent head: a U-shaped moon opening upward, sharp horns, a crystal floating inside
      const D = Math.PI / 180, outer = [], inner = [], lip = [];
      for (let i = 0; i <= 14; i++) { const a = (195 + i * 10) * D; outer.push([Math.cos(a) * 1.0, 4.35 + Math.sin(a) * 1.0]) }
      for (let i = 14; i >= 0; i--) { const a = (205 + i * 130 / 14) * D; inner.push([Math.cos(a) * .74, 4.5 + Math.sin(a) * .74]) }
      plate(outer.concat(inner), .1, core, 'Crescent', .02);
      for (let i = 14; i >= 0; i--) { const a = (195 + i * 10) * D; lip.push([Math.cos(a) * .9, 4.37 + Math.sin(a) * .9]) }
      plate(outer.concat(lip), .13, glow, 'CrescentEdge', .005);
      add(new THREE.OctahedronGeometry(.22, 0).scale(.8, 1.5, .8).translate(0, 4.15, 0), crystal, 'Crystal');
      for (const y of [1.6, 2.4]) add(new THREE.TorusGeometry(.085, .025, 4, 10).rotateX(Math.PI / 2).translate(0, y, 0), glow, 'Band' + y);
    } else {
      shaft(4.1, .08); grip(.3, 1.1, .095, 5);
      for (const y of [1.5, 2.0, 2.5, 3.0]) { add(new THREE.CylinderGeometry(.13, .13, .12, 8).translate(0, y, 0), core, 'RuneRing' + y); add(new THREE.CylinderGeometry(.135, .135, .04, 8).translate(0, y, 0), glow, 'RuneGlow' + y) }
      add(new THREE.CylinderGeometry(.2, .1, .3, 6).translate(0, 3.35, 0), trim, 'Cup');
      add(new THREE.IcosahedronGeometry(.36, 0).scale(1, 1.25, 1).translate(0, 3.95, 0), crystal, 'Crystal');
      for (let i = 0; i < 3; i++) { const a = i / 3 * Math.PI * 2; const claw = new THREE.Group();
        const pts = [[0, 0], [.16, 0], [.36, .55], [.28, 1.1], [.04, 1.35], [.14, 1.05], [.2, .55]];
        const sh = new THREE.Shape(); sh.moveTo(...pts[0]); for (const p of pts.slice(1)) sh.lineTo(...p); const geo = new THREE.ExtrudeGeometry(sh, { depth: .07, bevelEnabled: true, bevelThickness: .01, bevelSize: .01, bevelSegments: 1 }); geo.translate(.12, 0, -.035);
        const m = new THREE.Mesh(geo, trim); m.name = 'Claw' + i; claw.add(m); claw.position.y = 3.4; claw.rotation.y = a; g.add(claw) }
      for (let i = 0; i < 3; i++) { const a = i / 3 * Math.PI * 2 + Math.PI / 3; add(new THREE.OctahedronGeometry(.07, 0).translate(Math.cos(a) * .5, 3.75, Math.sin(a) * .5), glow, 'Rune' + i) }
    }
  }
  let tris = 0; g.traverse(n => { if (n.isMesh) tris += (n.geometry.index ? n.geometry.index.count : n.geometry.attributes.position.count) / 3 });
  return { group: g, glow, crystal, tris: Math.round(tris) };
}
