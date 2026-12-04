// node arrowvid.cjs <A|B|C> <out.mp4> : 2.5 s turntable + 2.5 s in-flight shot of one arrow, 30 fps, with sound
const {chromium}=require('playwright');const fs=require('fs');const {execSync}=require('child_process');
const [vk,out]=process.argv.slice(2);
const html=`<!doctype html><body style="margin:0;background:#000"><script type="importmap">{"imports":{"three":"/three/build/three.module.js","three/addons/":"/three/examples/jsm/"}}</script>
<script type="module">import * as THREE from 'three';import {buildArrow} from '/arrow.js';import {buildBow} from '/bow.js';import {EffectComposer} from 'three/addons/postprocessing/EffectComposer.js';import {RenderPass} from 'three/addons/postprocessing/RenderPass.js';import {UnrealBloomPass} from 'three/addons/postprocessing/UnrealBloomPass.js';import {OutputPass} from 'three/addons/postprocessing/OutputPass.js';
const W=960,H=600;const r=new THREE.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});r.setSize(W,H);document.body.append(r.domElement);r.toneMapping=THREE.ACESFilmicToneMapping;
const sc=new THREE.Scene();sc.background=new THREE.Color(0x0a0c16);sc.fog=new THREE.Fog(0x05060b,9,26);sc.add(new THREE.HemisphereLight(0xaab4ff,0x221818,1.3));const k=new THREE.DirectionalLight(0xffffff,2.6);k.position.set(3,5,5);sc.add(k);const fi=new THREE.DirectionalLight(0xcfd8ff,1.6);fi.position.set(-2,2,6);sc.add(fi);const rm=new THREE.DirectionalLight(0x3f6bff,3);rm.position.set(-4,1,-4);sc.add(rm);
const GC=0x3f6bff;const glow=new THREE.MeshStandardMaterial({color:0x0b1030,roughness:.4,metalness:.2,emissive:GC,emissiveIntensity:1.4,flatShading:true});
const A=buildArrow(THREE,{variant:'${vk}',glow});window.TRIS=A.tris;
// turntable rig
const piv=new THREE.Group();const ag=A.group;ag.position.z=-.9;piv.add(ag);sc.add(piv);
const fl=new THREE.Mesh(new THREE.PlaneGeometry(60,60),new THREE.MeshStandardMaterial({color:0x0b0d15,roughness:.95}));fl.rotation.x=-Math.PI/2;fl.position.y=-1.2;sc.add(fl);
// flight props: Wyvern bow at the start, a dummy target at the end
const bow=buildBow(THREE,{variant:'C',glow});bow.group.scale.setScalar(.55);bow.group.rotation.y=-Math.PI/2;bow.group.position.set(-7.4,0,0);sc.add(bow.group);
const dm=new THREE.MeshStandardMaterial({color:0x2a2630,roughness:.8,flatShading:true});const dummy=new THREE.Group();
dummy.add(new THREE.Mesh(new THREE.CylinderGeometry(.5,.6,1.6,7),dm));const hd=new THREE.Mesh(new THREE.IcosahedronGeometry(.38,0),dm);hd.position.y=1.1;dummy.add(hd);const leg=new THREE.Mesh(new THREE.CylinderGeometry(.12,.12,1.2,5),dm);leg.position.y=-1.2;dummy.add(leg);
for(const s of [-1,1]){const e=new THREE.Mesh(new THREE.SphereGeometry(.05,6,4),new THREE.MeshBasicMaterial({color:0xff2030}));e.position.set(-.33,1.15,s*.13);dummy.add(e)}
dummy.position.set(5,0,0);sc.add(dummy);
// trail ribbon
const TN=26;const tpos=new Float32Array(TN*2*3),tcol=new Float32Array(TN*2*3);const tg=new THREE.BufferGeometry();tg.setAttribute('position',new THREE.BufferAttribute(tpos,3));tg.setAttribute('color',new THREE.BufferAttribute(tcol,3));const ti=[];for(let i=0;i<TN-1;i++){const a=i*2;ti.push(a,a+1,a+2,a+1,a+3,a+2)}tg.setIndex(ti);
const trail=new THREE.Mesh(tg,new THREE.MeshBasicMaterial({vertexColors:true,transparent:true,blending:THREE.AdditiveBlending,side:THREE.DoubleSide,depthWrite:false}));trail.frustumCulled=false;sc.add(trail);
const dark=trail.clone();dark.material=new THREE.MeshBasicMaterial({color:0,transparent:true,opacity:.55,side:THREE.DoubleSide,depthWrite:false});dark.frustumCulled=false;dark.scale.set(1,.45,.45);
// sparks
const SN=60;const sp=new Float32Array(SN*3);const sg=new THREE.BufferGeometry();sg.setAttribute('position',new THREE.BufferAttribute(sp,3));const spark=new THREE.Points(sg,new THREE.PointsMaterial({color:0x9fc0ff,size:.09,transparent:true,blending:THREE.AdditiveBlending,depthWrite:false}));sc.add(spark);const sv=[];for(let i=0;i<SN;i++){const u=Math.random()*2-1,a=Math.random()*6.283;sv.push(new THREE.Vector3(-Math.random()*3-1,(Math.random()*2-.3)*2.2,(Math.random()*2-1)*2.2))}
const flash=new THREE.Mesh(new THREE.SphereGeometry(.5,16,10),new THREE.MeshBasicMaterial({color:0x3f6bff,transparent:true,blending:THREE.AdditiveBlending,depthWrite:false}));sc.add(flash);
const ringM=new THREE.MeshBasicMaterial({color:GC,transparent:true,blending:THREE.AdditiveBlending,side:THREE.DoubleSide,depthWrite:false});const ring=new THREE.Mesh(new THREE.TorusGeometry(.5,.04,6,32),ringM);ring.rotation.y=Math.PI/2;sc.add(ring);
const c=new THREE.PerspectiveCamera(36,W/H,.05,80);
const comp=new EffectComposer(r);comp.addPass(new RenderPass(sc,c));comp.addPass(new UnrealBloomPass(new THREE.Vector2(W,H),.9,.5,.7));comp.addPass(new OutputPass());
const P0=new THREE.Vector3(-7.1,0,0),P1=new THREE.Vector3(4.8,.35,0);const T0=.35,T1=.95;const hist=[];
window.frame=i=>{
  const flightMode=i>=75;bow.group.visible=dummy.visible=fl.visible=flightMode;trail.visible=spark.visible=flash.visible=ring.visible=flightMode;
  if(!flightMode){const t=i/75;piv.position.set(0,0,0);ag.position.set(0,0,-.9);piv.rotation.set(.3*Math.sin(t*6.283),Math.PI/2+Math.sin(t*6.283)*1.05,0);c.position.set(0,.35,3.1);c.lookAt(0,0,0);comp.render();return r.domElement.toDataURL('image/jpeg',.9)}
  const t=(i-75)/30;piv.rotation.set(0,0,0);piv.scale.setScalar(1);
  const k=Math.min(1,Math.max(0,(t-T0)/(T1-T0)));const e=k;const p=P0.clone().lerp(P1,e);p.y+=Math.sin(e*Math.PI)*.55;
  const p2=P0.clone().lerp(P1,Math.min(1,e+.01));p2.y+=Math.sin(Math.min(1,e+.01)*Math.PI)*.55;const dir=p2.sub(p).normalize();if(k>=1)dir.set(1,-.12,0).normalize();
  // the arrow: tip leads, tail at p - dir*len
  piv.position.copy(p);piv.quaternion.setFromUnitVectors(new THREE.Vector3(0,0,1),dir);ag.position.set(0,0,-2.0);piv.scale.setScalar(1.25);
  if(t<T0){piv.position.set(-7.4+.05,0,0);piv.quaternion.setFromUnitVectors(new THREE.Vector3(0,0,1),new THREE.Vector3(1,0,0));ag.position.set(0,0,-.2-Math.min(1,t/T0)*.5)}
  // bow string pull
  // trail history
  if(t>=T0&&k<1)hist.unshift(p.clone().addScaledVector(dir,-1.6*1.25));if(hist.length>TN)hist.length=TN;
  const fade=k>=1?Math.max(0,1-(t-T1)/.35):1;
  for(let j=0;j<TN;j++){const q=hist[Math.min(j,hist.length-1)]||p;const w=.13*(1-j/TN);const a=(1-j/TN)*fade*(hist.length?1:0);
    tpos.set([q.x,q.y+w,q.z],j*6);tpos.set([q.x,q.y-w,q.z],j*6+3);const cr=[.2*a,.38*a,1*a];tcol.set(cr,j*6);tcol.set(cr,j*6+3)}
  tg.attributes.position.needsUpdate=tg.attributes.color.needsUpdate=true;
  const h=t-T1;const hit=P1.clone().add(new THREE.Vector3(.0,0,0));
  if(h>0){flash.position.copy(hit);const f=Math.max(0,1-h/.25);flash.scale.setScalar(.2+h*2.5);flash.material.opacity=f;ring.position.copy(hit);ring.scale.setScalar(.4+h*6);ringM.opacity=Math.max(0,1-h/.5);
    for(let j=0;j<SN;j++){const v=sv[j];sp.set([hit.x+v.x*h,hit.y+v.y*h-4*h*h,hit.z+v.z*h],j*3)}sg.attributes.position.needsUpdate=true;spark.material.opacity=Math.max(0,1-h/.7);
    dummy.rotation.z=-.18*Math.exp(-h*5)*Math.sin(h*30)-.05;}else{flash.material.opacity=0;ringM.opacity=0;spark.material.opacity=0;dummy.rotation.z=0}
  // camera: side-on tracking the arrow, then a 3/4 close-up of the impact
  const cx=t<T0?-6.6:(k<1?p.x+.4:4.2);const cp=new THREE.Vector3(cx-1.6,1.1,5.2);if(h>0){const s=Math.min(1,h/.4);cp.lerp(new THREE.Vector3(2.6,1.2,3.2),s*s*(3-2*s))}
  c.position.lerp(cp,i===75?1:.35);const look=new THREE.Vector3(Math.min(cx,4.6),.3,0);c.lookAt(look);
  comp.render();return r.domElement.toDataURL('image/jpeg',.9)};window.done=1;</script>`;
(async()=>{const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:960,height:600}});p.on('pageerror',e=>console.log('E',e.message));
await p.route('http://t.local/**',r=>{const u=new URL(r.request().url()).pathname;if(u==='/v.html')return r.fulfill({body:html,headers:{'content-type':'text/html'}});const f=u.startsWith('/three/')?'/tmp/claude-0/cls/node_modules'+u:'/home/user/work-classes/art/vfx/class-preview-3d'+u;r.fulfill({body:fs.readFileSync(f),headers:{'content-type':'text/javascript'}})});
await p.goto('http://t.local/v.html');await p.waitForFunction(()=>window.done,null,{timeout:60000});console.log('tris',await p.evaluate(()=>window.TRIS));const dir='/tmp/claude-0/cls/av_'+vk;fs.mkdirSync(dir,{recursive:true});
const only=process.env.ONLY?process.env.ONLY.split(',').map(Number):null;
for(let i=0;i<150;i++){const u=await p.evaluate(i=>window.frame(i),i);if(!only||only.includes(i))fs.writeFileSync(dir+'/f'+String(i).padStart(3,'0')+'.jpg',Buffer.from(u.split(',')[1],'base64'))}
await b.close();if(only){console.log('frames only');return}
const A='/tmp/claude-0/cls/aud';const acc={A:A+'/tank/rod_hit.mp3',B:A+'/tank/acc_rune.mp3',C:A+'/warrior/hit_finisher.mp3'}[vk];
execSync(`ffmpeg -v error -y -framerate 30 -i ${dir}/f%03d.jpg -i ${A}/warrior/swing_light.mp3 -i ${A}/warrior/hit.mp3 -i ${acc} -filter_complex "[1]adelay=2850|2850,volume=0.8[a];[2]adelay=3450|3450[b];[3]adelay=3470|3470,volume=0.7[c];[a][b][c]amix=inputs=3:normalize=0,atrim=0:5[o]" -map 0:v -map "[o]" -c:v libx264 -pix_fmt yuv420p -crf 22 -c:a aac -b:a 128k -shortest -movflags +faststart ${out}`);
execSync(`cp ${dir}/f020.jpg ${out.replace('.mp4','.jpg')}`);console.log('ok',vk)})();
