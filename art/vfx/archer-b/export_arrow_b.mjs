// node export_arrow_b.mjs <dir holding arrow.js> <out dir>
// The picked arrow B "Shard" from the sample's own arrow.js (buildArrow), one OBJ per material so the game can colour
// them like the preview: Core (black), Trim (steel), Glow (set colour). Frame kept: nock at z=0, tip at about z=+2.
import * as THREE from 'three';
import { OBJExporter } from 'three/addons/exporters/OBJExporter.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import fs from 'fs';
import path from 'path';
import { pathToFileURL } from 'url';
const [src, out] = [process.argv[2], process.argv[3] || '.'];
const { buildArrow } = await import(pathToFileURL(path.join(src, 'arrow.js')).href);
const core = new THREE.MeshStandardMaterial(), trim = new THREE.MeshStandardMaterial(), glow = new THREE.MeshStandardMaterial();
const g = buildArrow(THREE, { variant: 'B', core, trim, glow }).group; g.updateMatrixWorld(true);
const by = new Map([[core, []], [trim, []], [glow, []]]);
g.traverse(m => { if (!m.isMesh) return; let geo = m.geometry.clone().applyMatrix4(m.matrixWorld); geo = geo.index ? geo.toNonIndexed() : geo; for (const k of Object.keys(geo.attributes)) if (k !== 'position' && k !== 'normal') geo.deleteAttribute(k); by.get(m.material)?.push(geo) });
fs.mkdirSync(out, { recursive: true });
for (const [name, mat] of [['Core', core], ['Trim', trim], ['Glow', glow]]) {
  const geo = mergeGeometries(by.get(mat)); geo.computeBoundingBox(); const b = geo.boundingBox;
  fs.writeFileSync(path.join(out, `Archer_ArrowB_${name}.obj`), new OBJExporter().parse(new THREE.Mesh(geo)));
  console.log(name, 'tris', geo.attributes.position.count / 3, 'bbox', b.min.toArray().map(v => +v.toFixed(2)).join(','), '..', b.max.toArray().map(v => +v.toFixed(2)).join(','));
}
