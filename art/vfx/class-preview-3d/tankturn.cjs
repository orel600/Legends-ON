// node tankturn.cjs <out.mp4> : 3 s turntable of the approved Tank weapon (two rods from char_tank_weapon.obj joined by a sagging chain)
const {chromium}=require('playwright');const fs=require('fs');const path=require('path');const {execSync}=require('child_process');
const [out]=process.argv.slice(2);const TANK=path.join(__dirname,'../../../assets/char/tank');
const html=`<!doctype html><body style="margin:0;background:#000"><script type="importmap">{"imports":{"three":"/three/build/three.module.js","three/addons/":"/three/examples/jsm/"}}</script>
<script type="module">import * as THREE from 'three';import {OBJLoader} from 'three/addons/loaders/OBJLoader.js';import {EffectComposer} from 'three/addons/postprocessing/EffectComposer.js';import {RenderPass} from 'three/addons/postprocessing/RenderPass.js';import {UnrealBloomPass} from 'three/addons/postprocessing/UnrealBloomPass.js';import {OutputPass} from 'three/addons/postprocessing/OutputPass.js';
const W=640,H=640;const r=new THREE.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});r.setSize(W,H);document.body.append(r.domElement);r.toneMapping=THREE.ACESFilmicToneMapping;
const sc=new THREE.Scene();sc.background=new THREE.Color(0x06070c);sc.add(new THREE.HemisphereLight(0x9a88ff,0x110818,1.1));const k=new THREE.DirectionalLight(0xffffff,2.4);k.position.set(3,4,5);sc.add(k);const rm=new THREE.DirectionalLight(0x8ff6ff,3);rm.position.set(-4,1,-4);sc.add(rm);
const M={M_TankBlack:new THREE.MeshStandardMaterial({color:0x1c1a22,roughness:.4,metalness:.5,flatShading:true}),M_TankIron:new THREE.MeshStandardMaterial({color:0x5a5966,roughness:.3,metalness:.85,flatShading:true}),M_TankPurple:new THREE.MeshStandardMaterial({color:0x4b3a80,roughness:.35,metalness:.3,emissive:0x8463d6,emissiveIntensity:.7,flatShading:true})};
const txt=await (await fetch('/tank/char_tank_weapon.obj')).text();const src=new OBJLoader().parse(txt);
src.traverse(n=>{if(n.isMesh){n.material=Array.isArray(n.material)?n.material.map(m=>M[m.name]||M.M_TankIron):(M[n.material.name]||M.M_TankIron)}});
const pair=new THREE.Group();const ends=[];
for(const s of [-1,1]){const g=src.clone(true);g.position.x=s*.75;g.rotation.z=-s*.28;pair.add(g);g.updateMatrixWorld(true);ends.push(new THREE.Vector3(0,-.18,0).applyMatrix4(g.matrixWorld))}
// chain: alternating torus links along a sag between the two grip ends
const link=new THREE.TorusGeometry(.07,.022,5,10);const p0=ends[0],p1=ends[1];const n=16;const d=p1.clone().sub(p0);const dir=d.clone().normalize();
for(let i=0;i<=n;i++){const t=i/n;const p=p0.clone().addScaledVector(d,t);p.y-=.7*4*t*(1-t);const m=new THREE.Mesh(link,M.M_TankIron);m.position.copy(p);
 const t2=Math.min(1,t+.03),q=p0.clone().addScaledVector(d,t2);q.y-=.7*4*t2*(1-t2);const dd=q.sub(p).normalize();m.quaternion.setFromUnitVectors(new THREE.Vector3(1,0,0),dd);if(i%2)m.rotateX(Math.PI/2);pair.add(m)}
const bb=new THREE.Box3().setFromObject(pair);const c0=bb.getCenter(new THREE.Vector3()),sz=bb.getSize(new THREE.Vector3());pair.position.sub(c0);
const piv=new THREE.Group();piv.add(pair);sc.add(piv);const h=Math.max(sz.x,sz.y)*1.2;const dist=h/2/Math.tan(17*Math.PI/180);
const fl=new THREE.Mesh(new THREE.CircleGeometry(dist*.4,40),new THREE.MeshStandardMaterial({color:0x0c0e16,roughness:.9}));fl.rotation.x=-Math.PI/2;fl.position.y=-h/2;sc.add(fl);
const c=new THREE.PerspectiveCamera(34,1,.1,200);c.position.set(0,h*.08,dist);c.lookAt(0,0,0);
const comp=new EffectComposer(r);comp.addPass(new RenderPass(sc,c));comp.addPass(new UnrealBloomPass(new THREE.Vector2(W,H),.6,.5,.8));comp.addPass(new OutputPass());
let tris=0;pair.traverse(n=>{if(n.isMesh)tris+=(n.geometry.index?n.geometry.index.count:n.geometry.attributes.position.count)/3});window.tris=Math.round(tris);
window.frame=i=>{piv.rotation.y=Math.sin(i/90*Math.PI*2)*1.2;comp.render();return r.domElement.toDataURL('image/jpeg',.9)};window.done=1;</script>`;
(async()=>{const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:640,height:640}});p.on('pageerror',e=>console.log('E',e.message));
await p.route('http://t.local/**',r=>{const u=new URL(r.request().url()).pathname;if(u==='/v.html')return r.fulfill({body:html,headers:{'content-type':'text/html'}});const f=u.startsWith('/three/')?'/tmp/claude-0/cls/node_modules'+u:u.startsWith('/tank/')?TANK+u.slice(5):__dirname+u;r.fulfill({body:fs.readFileSync(f),headers:{'content-type':'text/javascript'}})});
await p.goto('http://t.local/v.html');await p.waitForFunction(()=>window.done,null,{timeout:60000});const dir='/tmp/claude-0/cls/wt_tank_A';fs.mkdirSync(dir,{recursive:true});
for(let i=0;i<90;i++){const u=await p.evaluate(i=>window.frame(i),i);fs.writeFileSync(dir+'/f'+String(i).padStart(3,'0')+'.jpg',Buffer.from(u.split(',')[1],'base64'))}
const tris=await p.evaluate(()=>window.tris);await b.close();execSync(`ffmpeg -v error -y -framerate 30 -i ${dir}/f%03d.jpg -c:v libx264 -pix_fmt yuv420p -crf 22 -movflags +faststart ${out}`);execSync(`cp ${dir}/f000.jpg ${out.replace('.mp4','.jpg')}`);console.log('ok tank',tris)})();
