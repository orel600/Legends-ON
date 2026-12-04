// node bowturn.cjs <variant> <out.mp4> : 3 s turntable of one dagger pair, 30 fps
const {chromium}=require('playwright');const fs=require('fs');const {execSync}=require('child_process');
const [vk,out]=process.argv.slice(2);
const html=`<!doctype html><body style="margin:0;background:#000"><script type="importmap">{"imports":{"three":"/three/build/three.module.js","three/addons/":"/three/examples/jsm/"}}</script>
<script type="module">import * as THREE from 'three';import {buildDagger} from '/dagger.js';import {EffectComposer} from 'three/addons/postprocessing/EffectComposer.js';import {RenderPass} from 'three/addons/postprocessing/RenderPass.js';import {UnrealBloomPass} from 'three/addons/postprocessing/UnrealBloomPass.js';import {OutputPass} from 'three/addons/postprocessing/OutputPass.js';
const W=640,H=640;const r=new THREE.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});r.setSize(W,H);document.body.append(r.domElement);r.toneMapping=THREE.ACESFilmicToneMapping;
const sc=new THREE.Scene();sc.background=new THREE.Color(0x06070c);sc.add(new THREE.HemisphereLight(0x8899ff,0x110808,.7));const k=new THREE.DirectionalLight(0xffffff,2.0);k.position.set(3,4,5);sc.add(k);const rm=new THREE.DirectionalLight(0xff3048,2.4);rm.position.set(-4,1,-4);sc.add(rm);
const fl=new THREE.Mesh(new THREE.CircleGeometry(4,40),new THREE.MeshStandardMaterial({color:0x0c0e16,roughness:.9}));fl.rotation.x=-Math.PI/2;fl.position.y=-2.9;sc.add(fl);
const B=buildDagger(THREE,{variant:'${vk}'});const B2=buildDagger(THREE,{variant:'${vk}',mirror:1});B.group.position.x=-.7;B2.group.position.x=.7;B2.group.rotation.z=-.22;B.group.rotation.z=.22;const pair=new THREE.Group();pair.add(B.group,B2.group);pair.position.y=-.55;
const piv=new THREE.Group();piv.add(pair);sc.add(piv);
const c=new THREE.PerspectiveCamera(34,1,.1,50);c.position.set(0,.3,7.4);c.lookAt(0,0,0);
const comp=new EffectComposer(r);comp.addPass(new RenderPass(sc,c));comp.addPass(new UnrealBloomPass(new THREE.Vector2(W,H),.8,.5,.75));comp.addPass(new OutputPass());
window.frame=i=>{piv.rotation.y=Math.sin(i/90*Math.PI*2)*1.2;comp.render();return r.domElement.toDataURL('image/jpeg',.9)};window.done=1;</script>`;
(async()=>{const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:640,height:640}});p.on('pageerror',e=>console.log('E',e.message));
await p.route('http://t.local/**',r=>{const u=new URL(r.request().url()).pathname;if(u==='/v.html')return r.fulfill({body:html,headers:{'content-type':'text/html'}});const f=u.startsWith('/three/')?'/tmp/claude-0/cls/node_modules'+u:'/home/user/work-classes/art/vfx/class-preview-3d'+u;r.fulfill({body:fs.readFileSync(f),headers:{'content-type':'text/javascript'}})});
await p.goto('http://t.local/v.html');await p.waitForFunction(()=>window.done,null,{timeout:60000});const dir='/tmp/claude-0/cls/dt_'+vk;fs.mkdirSync(dir,{recursive:true});
for(let i=0;i<90;i++){const u=await p.evaluate(i=>window.frame(i),i);fs.writeFileSync(dir+'/f'+String(i).padStart(3,'0')+'.jpg',Buffer.from(u.split(',')[1],'base64'))}
await b.close();execSync(`ffmpeg -v error -y -framerate 30 -i ${dir}/f%03d.jpg -c:v libx264 -pix_fmt yuv420p -crf 22 -movflags +faststart ${out}`);execSync(`cp ${dir}/f000.jpg ${out.replace('.mp4','.jpg')}`);console.log('ok',vk)})();
