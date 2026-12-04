// node export_meshes.mjs <preview dir> <out dir>
// Writes the Archer style-B / neon-toon 3D volumes as OBJ, built by the approved sample's OWN geometry code
// (art/vfx/class-preview-3d/archer.js make3D() and toon.js makeToon(), branch claude/project-thread-ot3xmq).
// Nothing is re-modelled: the same lathe profile, torus, funnel, helix and swept cel volumes, same segment counts.
// Axes (kept from the sample): Bolt / Cone / Helix / Torus point along +Z; Crown / Cup / Ring / Spikes are Y-up.
// ArcherFX orients them the same way (see ArcherFXConfig.Meshes).
import * as THREE from 'three';
import { OBJExporter } from 'three/addons/exporters/OBJExporter.js';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';

const [src, out] = [process.argv[2], process.argv[3] || '.'];
const { makeToon } = await import(pathToFileURL(path.join(src, 'toon.js')).href);
const TAU = Math.PI * 2, V = (x, y, z) => new THREE.Vector3(x, y, z);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const eo = k => 1 - Math.pow(1 - k, 3), ei = k => k * k * k, lerp = (a, b, k) => a + (b - a) * k;
const sm = (a, b, x) => { const k = clamp((x - a) / (b - a)); return k * k * (3 - 2 * k) };
function rng(seed) { let s = (seed * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296 } }
const E = { THREE, V, C: h => new THREE.Color(h), TAU, clamp, lerp, eo, ei, sm, rng, pool: (make, n) => ({ get: () => make() }) };
const toon = makeToon(E);

// archer.js make3D(): bolt lathe (tip at +Z), helix tube (3 turns along +Z 0..1), funnel cone (apex z=0, mouth z=1),
// torus shock (R 1) with its thin core.
const prof = [[0, -1], [.22, -.75], [.42, -.2], [.5, .2], [.34, .62], [.12, .9], [0, 1]].map(([r, y]) => new THREE.Vector2(r, y));
const boltG = new THREE.LatheGeometry(prof, 14); boltG.rotateX(Math.PI / 2);
class Helix extends THREE.Curve { getPoint(u, o = new THREE.Vector3()) { const an = u * Math.PI * 6; return o.set(Math.cos(an), Math.sin(an), u) } }
const helixG = new THREE.TubeGeometry(new Helix(), 120, .07, 6, false);
const coneG = new THREE.CylinderGeometry(1, .04, 1, 28, 6, true); coneG.translate(0, .5, 0); coneG.rotateX(Math.PI / 2);
const torusG = new THREE.TorusGeometry(1, .055, 8, 56), torusCoreG = new THREE.TorusGeometry(1, .024, 6, 56);
const crysG = new THREE.OctahedronGeometry(1, 0);

const list = { Bolt: boltG, Helix: helixG, Cone: coneG, Torus: torusG, TorusCore: torusCoreG, StarBit: new THREE.TetrahedronGeometry(1, 0), Crystal: crysG,
  ToonCrown: toon.GEO.crown, ToonCup: toon.GEO.cup, ToonRing: toon.GEO.ring, ToonSpikes: toon.GEO.spikes, ToonLance: toon.GEO.lance };
fs.mkdirSync(out, { recursive: true });
for (const [name, g] of Object.entries(list)) {
  const m = new THREE.Mesh(g, new THREE.MeshBasicMaterial()); m.name = name;
  const txt = new OBJExporter().parse(m); fs.writeFileSync(path.join(out, `Archer_${name}.obj`), txt);
  const n = g.index ? g.index.count / 3 : g.attributes.position.count / 3; g.computeBoundingBox(); const b = g.boundingBox;
  console.log(name.padEnd(10), 'tris', String(n).padStart(5), 'bbox', b.min.toArray().map(v => +v.toFixed(2)).join(','), '..', b.max.toArray().map(v => +v.toFixed(2)).join(','));
}
