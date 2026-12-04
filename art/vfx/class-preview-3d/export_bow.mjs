// node export_bow.mjs <out.obj> [A|B|C] : writes the new bow as OBJ (+ .mtl names) for ARI to rebuild/clean in Blender
import * as THREE from 'three'; import { OBJExporter } from 'three/addons/exporters/OBJExporter.js'; import { buildBow } from './bow.js'; import fs from 'fs';
const B = buildBow(THREE, { variant: process.argv[3] || 'A' }); B.core.name = 'BowCore'; B.trim.name = 'BowTrim'; B.glow.name = 'BowGlow'; B.group.updateMatrixWorld(true);
const out = process.argv[2] || 'bow.obj'; fs.writeFileSync(out, 'mtllib ' + out.split('/').pop().replace('.obj', '.mtl') + '\n' + new OBJExporter().parse(B.group));
const mtl = [['BowCore', '0.08 0.086 0.114', '0 0 0'], ['BowTrim', '0.76 0.8 0.86', '0 0 0'], ['BowGlow', '0.04 0.06 0.19', '0.25 0.42 1.0']].map(([n, kd, ke]) => `newmtl ${n}\nKd ${kd}\nKe ${ke}\n`).join('\n');
fs.writeFileSync(out.replace('.obj', '.mtl'), mtl); console.log('tris', B.tris, 'tip', B.tip.toArray().map(v => +v.toFixed(3)));
