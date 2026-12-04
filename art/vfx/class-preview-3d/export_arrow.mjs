// node export_arrow.mjs <out.obj> [A|B|C] : writes one arrow option as OBJ (+ .mtl names) for ARI to rebuild/clean in Blender
import * as THREE from 'three'; import { OBJExporter } from 'three/addons/exporters/OBJExporter.js'; import { buildArrow } from './arrow.js'; import fs from 'fs';
const A = buildArrow(THREE, { variant: process.argv[3] || 'A' }); A.core.name = 'ArrowCore'; A.trim.name = 'ArrowTrim'; A.glow.name = 'ArrowGlow'; A.group.updateMatrixWorld(true);
const out = process.argv[2] || 'arrow.obj'; fs.writeFileSync(out, 'mtllib ' + out.split('/').pop().replace('.obj', '.mtl') + '\n' + new OBJExporter().parse(A.group));
const mtl = [['ArrowCore', '0.08 0.086 0.114', '0 0 0'], ['ArrowTrim', '0.76 0.8 0.86', '0 0 0'], ['ArrowGlow', '0.04 0.06 0.19', '0.25 0.42 1.0']].map(([n, kd, ke]) => `newmtl ${n}\nKd ${kd}\nKe ${ke}\n`).join('\n');
fs.writeFileSync(out.replace('.obj', '.mtl'), mtl); console.log('tris', A.tris, 'len', A.len);
