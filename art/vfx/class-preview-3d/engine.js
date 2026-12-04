// Class FX 3D preview engine (Archer, Mage, Assassin), forked from the Tank's fx3d.js (art/vfx/tank-preview-3d).
// Every layer maps to a Roblox system:
// PART = ParticleEmitter (Emit bursts), FLIP = flipbook sheet on the emitter, TRAIL/BEAM = Trail/Beam,
// MESH = MeshPart + TweenService, POST = ColorCorrection/Bloom/Blur on the client, LIGHT = one PointLight.
// The class module (archer.js, mage.js, assassin.js) supplies the weapons, poses, moves and its palettes.
import * as THREE from 'three';
import { FBXLoader } from 'three/addons/loaders/FBXLoader.js';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';
import * as SkeletonUtils from 'three/addons/utils/SkeletonUtils.js';
import { makeToon } from './toon.js';

const A = window.CLS_ASSETS; // urls (or names of window globals holding base64)
const TAU = Math.PI * 2, V = (x, y, z) => new THREE.Vector3(x, y, z);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const lerp = (a, b, k) => a + (b - a) * k;
const eo = k => 1 - Math.pow(1 - k, 3), ei = k => k * k * k, eio = k => k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2;
const sm = (a, b, x) => { const k = clamp((x - a) / (b - a)); return k * k * (3 - 2 * k) };
const win = (t, a, b) => t >= a && t < b;
function kf(t, K) { if (t <= K[0][0]) return K[0][1]; for (let i = 1; i < K.length; i++) { const [t1, v1, e] = K[i]; if (t <= t1) { const [t0, v0] = K[i - 1]; const k = (t - t0) / (t1 - t0); return lerp(v0, v1, (e || eio)(k)) } } return K[K.length - 1][1] }
function rng(seed) { let s = (seed * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296 } }
const C = h => new THREE.Color(h);
// live palette per style, set from the class + armour colourway (attacks follow the set's colour)
let PAL = { A: {}, B: {}, C: {} };
/* ---------------- renderer, composer, post (POST) ---------------- */
const RW = 960, RH = 600;
const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true, powerPreference: 'high-performance' });
renderer.setPixelRatio(window.innerWidth < 700 ? 1 : Math.min(window.devicePixelRatio || 1, 1.5));
renderer.setSize(RW, RH, false);
renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.05;
const scene = new THREE.Scene();
scene.background = C('#07050a'); scene.fog = new THREE.Fog(0x07050a, 22, 46);
const cam = new THREE.PerspectiveCamera(38, RW / RH, .1, 120);
const composer = new EffectComposer(renderer);
composer.addPass(new RenderPass(scene, cam));
const bloom = new UnrealBloomPass(new THREE.Vector2(RW, RH), .9, .55, .72); composer.addPass(bloom);
const CC = new ShaderPass({
  uniforms: { tDiffuse: { value: null }, look: { value: 0 }, imp: { value: 0 }, spd: { value: 0 }, px: { value: new THREE.Vector2(1 / RW, 1 / RH) }, inv: { value: 0 }, ca: { value: 0 }, wob: { value: 0 }, time: { value: 0 }, sat: { value: 1 }, con: { value: 1 }, bri: { value: 0 }, tint: { value: C('#ffffff') }, tintAmt: { value: 0 }, blur: { value: 0 }, ctr: { value: new THREE.Vector2(.5, .5) }, vig: { value: .55 } },
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform sampler2D tDiffuse;uniform float look,imp,spd,inv,sat,con,bri,tintAmt,blur,vig,ca,wob,time;uniform vec3 tint;uniform vec2 ctr,px;varying vec2 vUv;
  float lu(vec2 q){return dot(texture2D(tDiffuse,q).rgb,vec3(.299,.587,.114));}float hs(float n){return fract(sin(n*91.345)*47453.5);}
  void main(){vec2 uv=vUv;vec2 dd=uv-ctr;float rr=length(dd);uv+=normalize(dd+1e-5)*wob*sin(rr*60.-time*40.)*exp(-rr*4.)*.012;vec2 d=(ctr-uv);vec4 c=vec4(0.);float w=0.;for(int i=0;i<8;i++){float k=float(i)/7.;float ww=1.-k*.6;c+=texture2D(tDiffuse,uv+d*k*blur)*ww;w+=ww;}c/=w;
  if(ca>0.){vec2 o=dd*ca*.04;c.r=mix(c.r,texture2D(tDiffuse,uv+o).r,.8);c.b=mix(c.b,texture2D(tDiffuse,uv-o).b,.8);}
  vec3 col=c.rgb;float l=dot(col,vec3(.299,.587,.114));col=mix(vec3(l),col,sat);col=(col-.16)*con+.16+bri;col=mix(col,col*tint*1.6,tintAmt);col=mix(col,vec3(1.)-clamp(col*1.4,0.,1.),inv);
  if(look>2.5){/* INK ANIME (old take, look 3): cel bands + ink outlines + speed lines + impact frames */
    col=max(col,0.);float L=dot(col,vec3(.299,.587,.114));float q=L<.2?L:L<.5?.36:L<.8?.66:1.;col=mix(col,col*(q/max(L,1e-3)),.8*step(.2,L));
    float gx=-lu(uv-px)-2.*lu(uv+vec2(-px.x,0.))-lu(uv+vec2(-px.x,px.y))+lu(uv+vec2(px.x,-px.y))+2.*lu(uv+vec2(px.x,0.))+lu(uv+px);
    float gy=-lu(uv-px)-2.*lu(uv+vec2(0.,-px.y))-lu(uv+vec2(px.x,-px.y))+lu(uv+vec2(-px.x,px.y))+2.*lu(uv+vec2(0.,px.y))+lu(uv+px);
    float ink=smoothstep(.22,.5,length(vec2(gx,gy)));col*=1.-ink*.92;
    float an=atan(dd.y,dd.x);float sl=floor(an*150./6.2832+floor(time*15.)*17.);float ln=step(.8,hs(sl))*smoothstep(.3+.25*hs(sl+7.),.8,rr);col=mix(col,vec3(1.),ln*spd*.85);
    if(imp>0.){float t2=step(.11,L);vec3 pw=imp<1.5?vec3(1.-t2):mix(vec3(0.),tint*1.2+.25,t2);col=mix(pw,imp<1.5?vec3(0.):vec3(1.),ln*.9);}
  }
  if(look>.5&&look<1.5){/* CLASSIC ROBLOX: flat, bright, no grading */ float L=dot(col,vec3(.299,.587,.114));col=mix(vec3(L),col,1.12);}
  float r=length(vUv-.5);col*=1.-vig*(look>.5&&look<1.5?0.:1.)*smoothstep(.35,.85,r);gl_FragColor=vec4(max(col,0.),1.);}`
}); composer.addPass(CC);
composer.addPass(new OutputPass());
composer.setSize(RW, RH);

/* ---------------- arena ---------------- */
scene.add(new THREE.HemisphereLight(0x8a7aa8, 0x120a10, .7));
const key = new THREE.DirectionalLight(0xfff0e8, 2.0); key.position.set(-6, 14, 10); scene.add(key);
const rim = new THREE.DirectionalLight(0x8a2bff, 1.6); rim.position.set(8, 6, -10); scene.add(rim);
const rim2 = new THREE.DirectionalLight(0xff1a2e, 1.0); rim2.position.set(-10, 4, -6); scene.add(rim2);
const fxLight = new THREE.PointLight(0xffffff, 0, 18, 1.6); scene.add(fxLight); // LIGHT: max one per effect
function floorTex() {
  const c = document.createElement('canvas'); c.width = c.height = 512; const g = c.getContext('2d');
  g.fillStyle = '#17121a'; g.fillRect(0, 0, 512, 512); const r = rng(5);
  for (let i = 0; i < 9; i++) for (let j = 0; j < 9; j++) { const v = 18 + r() * 14; g.fillStyle = `rgb(${v + 6},${v},${v + 8})`; g.fillRect(i * 57 + 2, j * 57 + 2, 53, 53) }
  for (let i = 0; i < 900; i++) { g.fillStyle = `rgba(0,0,0,${r() * .25})`; g.fillRect(r() * 512, r() * 512, 2, 2) }
  const t = new THREE.CanvasTexture(c); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(6, 6); t.colorSpace = THREE.SRGBColorSpace; return t
}
const floor = new THREE.Mesh(new THREE.CircleGeometry(40, 48), new THREE.MeshStandardMaterial({ map: floorTex(), roughness: .92, metalness: .05 }));
floor.rotation.x = -Math.PI / 2; scene.add(floor);
// arena wall ring
{ const g = new THREE.CylinderGeometry(30, 30, 6, 40, 1, true); const m = new THREE.MeshStandardMaterial({ color: 0x1b1420, side: THREE.BackSide, roughness: 1 }); const w = new THREE.Mesh(g, m); w.position.y = 3; scene.add(w) }

/* ---------------- textures ---------------- */
const TL = new THREE.TextureLoader();
const TEX = {};
for (const n of ['smoke', 'flash', 'ember', 'wisp', 'runes', 'crack', 'runecircle', 'glow', 'star', 'feather', 'shard', 'slash', 'ink', 'hexsigil', 'starsigil', 'clawmark']) { TEX[n] = TL.load(A[n]); }

/* ---------------- billboard particles (PART + FLIP) ---------------- */
class Parts {
  constructor(tex, additive, cap = 600, sheet = true) {
    const q = new THREE.InstancedBufferGeometry(); const b = new THREE.PlaneGeometry(1, 1);
    q.index = b.index; q.setAttribute('position', b.attributes.position); q.setAttribute('uv', b.attributes.uv);
    this.cap = cap; this.off = new Float32Array(cap * 3); this.col = new Float32Array(cap * 4); this.misc = new Float32Array(cap * 4);
    q.setAttribute('aOff', new THREE.InstancedBufferAttribute(this.off, 3)); q.setAttribute('aCol', new THREE.InstancedBufferAttribute(this.col, 4)); q.setAttribute('aMisc', new THREE.InstancedBufferAttribute(this.misc, 4));
    q.instanceCount = 0; this.g = q;
    this.m = new THREE.ShaderMaterial({
      uniforms: { map: { value: tex }, sheet: { value: sheet ? 4 : 1 } }, transparent: true, depthWrite: false,
      blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending,
      vertexShader: `attribute vec3 aOff;attribute vec4 aCol;attribute vec4 aMisc;varying vec4 vCol;varying vec2 vUv;uniform float sheet;
      void main(){vCol=aCol;float s=aMisc.x,r=aMisc.y,f=floor(aMisc.z),str=aMisc.w;vec2 p=position.xy;p.y*=max(str,1.);
      float cr=cos(r),sr=sin(r);p=vec2(p.x*cr-p.y*sr,p.x*sr+p.y*cr)*s;
      vec4 mv=modelViewMatrix*vec4(aOff,1.);mv.xy+=p;gl_Position=projectionMatrix*mv;
      float fx=mod(f,sheet),fy=floor(f/sheet);vUv=(uv+vec2(fx,sheet-1.-fy))/sheet;}`,
      fragmentShader: `uniform sampler2D map;varying vec4 vCol;varying vec2 vUv;void main(){float a=texture2D(map,vUv).r;gl_FragColor=vec4(vCol.rgb*(${additive ? 'a' : '1.'}),a*vCol.a);if(gl_FragColor.a<.003)discard;}`
    });
    this.mesh = new THREE.Mesh(q, this.m); this.mesh.frustumCulled = false; this.mesh.renderOrder = additive ? 5 : 4; scene.add(this.mesh); this.n = 0;
  }
  reset() { this.n = 0 }
  add(p, size, col, a, frame = 0, rot = 0, stretch = 1) {
    if (this.n >= this.cap) return; const i = this.n++;
    this.off[i * 3] = p.x; this.off[i * 3 + 1] = p.y; this.off[i * 3 + 2] = p.z;
    this.col[i * 4] = col.r; this.col[i * 4 + 1] = col.g; this.col[i * 4 + 2] = col.b; this.col[i * 4 + 3] = a;
    this.misc[i * 4] = size; this.misc[i * 4 + 1] = rot; this.misc[i * 4 + 2] = frame; this.misc[i * 4 + 3] = stretch;
  }
  flush() { this.g.instanceCount = this.n; for (const k of ['aOff', 'aCol', 'aMisc']) this.g.attributes[k].needsUpdate = true }
}
const P = {
  ember: new Parts(TEX.ember, true), flash: new Parts(TEX.flash, true, 60), wisp: new Parts(TEX.wisp, true, 200),
  rune: new Parts(TEX.runes, true, 200), smoke: new Parts(TEX.smoke, false, 200), glow: new Parts(TEX.glow, true, 200, false),
  star: new Parts(TEX.star, true, 200), feather: new Parts(TEX.feather, true, 120), shard: new Parts(TEX.shard, true, 160), slash: new Parts(TEX.slash, true, 40), ink: new Parts(TEX.ink, false, 160), dshard: new Parts(TEX.shard, false, 120),
};
let partCount = 0;
// burst emitter, a pure function of time. o: {n,seed,pos,dir,spread,speed,grav,drag,life,s0,s1,col,col2,a,kind,frames,delay,spin,stretch,orbit}
function burst(t, t0, o) {
  const r = rng(o.seed), pool = P[o.kind || 'ember'];
  for (let i = 0; i < o.n; i++) {
    const d = (o.delay || 0) * r(), life = o.life * (.7 + .6 * r()), age = t - t0 - d;
    const th = r() * TAU, ph = (o.spread ?? 1) * Math.acos(1 - r() * 2 * (o.hemi ? .5 : 1)), sp = o.speed * (.5 + .8 * r());
    const rs = r(), rr = r(), r3 = r();
    if (age < 0 || age > life) continue;
    const k = age / life; let dir;
    if (o.dir) { const base = o.dir.clone().normalize(); const tmp = Math.abs(base.y) < .9 ? V(0, 1, 0) : V(1, 0, 0); const u = tmp.cross(base).normalize(), w = base.clone().cross(u); dir = base.multiplyScalar(Math.cos(ph)).add(u.multiplyScalar(Math.sin(ph) * Math.cos(th))).add(w.multiplyScalar(Math.sin(ph) * Math.sin(th))) }
    else dir = V(Math.sin(ph) * Math.cos(th), Math.cos(ph), Math.sin(ph) * Math.sin(th));
    const drag = o.drag || 0, dd = drag ? (1 - Math.exp(-drag * age)) / drag : age;
    const p = o.pos.clone().addScaledVector(dir, sp * dd); p.y += .5 * (o.grav || 0) * age * age;
    if (o.inward) { p.copy(o.pos).addScaledVector(dir, o.inward * (1 - eo(k)) * (.6 + .4 * rs)) }
    if (o.floor !== false && p.y < .05) p.y = .05;
    const col = o.col2 ? o.col.clone().lerp(o.col2, k) : o.col;
    const a = (o.a ?? 1) * (o.fadeIn ? sm(0, .15, k) : 1) * (1 - sm(o.fadeAt ?? .6, 1, k));
    const frame = o.frames ? Math.min(15, Math.floor(k * 16)) : (o.kind === 'rune' ? Math.floor(rr * 16) : 0);
    pool.add(p, lerp(o.s0, o.s1 ?? o.s0, k) * (.75 + .5 * r3), col, a, frame, (o.spin || 0) * age + rr * TAU, o.stretch || 1); partCount++;
  }
}

/* ---------------- meshes (MESH + TweenService) ---------------- */
const pools = [];
function pool(make, n) { const arr = []; for (let i = 0; i < n; i++) { const m = make(); m.visible = false; scene.add(m); arr.push(m) } const p = { arr, i: 0, get() { const m = arr[Math.min(this.i++, arr.length - 1)]; m.visible = true; return m } }; pools.push(p); return p }
const ringMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, a: { value: 1 }, w: { value: .15 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 col;uniform float a,w;varying vec2 vUv;void main(){float r=length(vUv-.5)*2.;float e=(exp(-pow((r-.92)/w,2.))+.25*smoothstep(.2,.92,r)*step(r,.92))*smoothstep(1.,.95,r);gl_FragColor=vec4(col*e*a,1.);}' });
const RING = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), ringMat()); m.renderOrder = 3; return m }, 32);
function ringG(pos, radius, col, a, w = .12, normal) { const m = RING.get(); m.position.copy(pos); m.scale.setScalar(Math.max(radius, .01)); m.material.uniforms.col.value.copy(col); m.material.uniforms.a.value = a; m.material.uniforms.w.value = w; if (normal) m.lookAt(pos.clone().add(normal)); else m.rotation.set(-Math.PI / 2, 0, 0); }
const decalMat = tex => new THREE.ShaderMaterial({ uniforms: { map: { value: tex }, col: { value: C('#fff') }, a: { value: 1 }, reveal: { value: 1 }, rot: { value: 0 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform sampler2D map;uniform vec3 col;uniform float a,reveal,rot;varying vec2 vUv;void main(){vec2 p=vUv-.5;float c=cos(rot),s=sin(rot);p=vec2(p.x*c-p.y*s,p.x*s+p.y*c);float r=length(p)*2.;float m=texture2D(map,p+.5).r;float rv=smoothstep(reveal,reveal-.08,r);if(abs(p.x)>.5||abs(p.y)>.5)m=0.;gl_FragColor=vec4(col*m*a*rv,1.);}' });
const DECAL = {}; for (const k of ['crack', 'runecircle', 'hexsigil', 'starsigil', 'clawmark']) DECAL[k] = pool(() => new THREE.Mesh(new THREE.PlaneGeometry(2, 2), decalMat(TEX[k])), 8);
function decal(kind, pos, radius, col, a, reveal = 1, rot = 0, normal) { const m = DECAL[kind].get(); m.position.copy(pos); if (!normal) m.position.y = Math.max(m.position.y, .03 + DECAL[kind].i * .004); m.scale.setScalar(radius); const u = m.material.uniforms; u.col.value.copy(col); u.a.value = a; u.reveal.value = reveal; u.rot.value = rot; if (normal) m.lookAt(pos.clone().add(normal)); else m.rotation.set(-Math.PI / 2, 0, 0) }
const pillarMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, a: { value: 1 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;varying vec3 vN,vV;void main(){vUv=uv;vec4 mv=modelViewMatrix*vec4(position,1.);vN=normalize(normalMatrix*normal);vV=normalize(-mv.xyz);gl_Position=projectionMatrix*mv;}',
  fragmentShader: 'uniform vec3 col;uniform float a;varying vec2 vUv;varying vec3 vN,vV;void main(){float f=1.-abs(dot(vN,vV));float e=(pow(f,1.5)+.25)*(1.-vUv.y)*smoothstep(0.,.08,vUv.y+.02);gl_FragColor=vec4(col*e*a*1.4,1.);}' });
const PILLAR = pool(() => { const m = new THREE.Mesh(new THREE.CylinderGeometry(1, 1, 1, 24, 1, true), pillarMat()); m.geometry.translate(0, .5, 0); return m }, 10);
function pillar(pos, r, h, col, a) { const m = PILLAR.get(); m.position.copy(pos); m.scale.set(r, h, r); m.material.uniforms.col.value.copy(col); m.material.uniforms.a.value = a }
const sphMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, a: { value: 1 }, core: { value: 0 }, hex: { value: 0 }, t: { value: 0 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: 'varying vec3 vN,vV,vP;void main(){vP=position;vec4 mv=modelViewMatrix*vec4(position,1.);vN=normalize(normalMatrix*normal);vV=normalize(-mv.xyz);gl_Position=projectionMatrix*mv;}',
  fragmentShader: `uniform vec3 col;uniform float a,core,hex,t;varying vec3 vN,vV,vP;
  void main(){float f=1.-abs(dot(vN,vV));float e=pow(f,2.2);
  vec2 h=vec2(atan(vP.z,vP.x)*3.,vP.y*5.);h.x+=mod(floor(h.y),2.)*.5;vec2 g=abs(fract(h)-.5);float hx=smoothstep(.42,.5,max(g.x,g.y))*hex*(.6+.4*sin(t*6.+vP.y*8.));
  vec3 c=col*(e*1.6+hx)+vec3(1.)*pow(f,6.)*.4;float al=clamp(e*1.2+hx+core,0.,1.)*a;gl_FragColor=vec4(mix(c,vec3(0.),core*(1.-f)),al);}` });
const SPH = pool(() => { const m = new THREE.Mesh(new THREE.SphereGeometry(1, 32, 20), sphMat()); m.renderOrder = 2; return m }, 32);
function sphere(pos, r, col, a, core = 0, hex = 0, t = 0, squash = 1) { const m = SPH.get(); m.position.copy(pos); m.scale.set(r, r * squash, r); const u = m.material.uniforms; u.col.value.copy(col); u.a.value = a; u.core.value = core; u.hex.value = hex; u.t.value = t }
// rocks: low-poly debris MeshParts
const rockGeo = new THREE.IcosahedronGeometry(1, 0);
const ROCKS = new THREE.InstancedMesh(rockGeo, new THREE.MeshStandardMaterial({ color: 0x1a1518, roughness: .8, flatShading: true, emissive: 0x000000 }), 80);
ROCKS.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(ROCKS); let rockN = 0;
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _e = new THREE.Euler();
function rock(p, s, rx, ry, rz, sy = 1) { if (rockN >= 80) return; _q.setFromEuler(_e.set(rx, ry, rz)); _m.compose(p, _q, V(s, s * sy, s)); ROCKS.setMatrixAt(rockN++, _m) }
// rock burst: rocks thrown with gravity (A,C) or floating (B)
function rockBurst(t, t0, o) {
  const r = rng(o.seed);
  for (let i = 0; i < o.n; i++) {
    const th = r() * TAU, sp = o.speed * (.5 + .7 * r()), up = o.up * (.6 + .6 * r()), s = o.size * (.5 + r()), spin = (r() - .5) * 12, rr = r(), d0 = (o.r0 || 0) * r();
    const age = t - t0; if (age < 0 || age > o.life) continue;
    let x = Math.cos(th) * (d0 + sp * age), z = Math.sin(th) * (d0 + sp * age), y;
    if (o.float) { const hang = Math.min(age, o.float); const fall = Math.max(0, age - o.float); y = up * .35 * (1 - Math.exp(-hang * 6)) + Math.sin(age * 3 + rr * 6) * .08 - 4.9 * fall * fall; x = Math.cos(th) * (d0 + sp * .35 * (1 - Math.exp(-age * 5))); z = Math.sin(th) * (d0 + sp * .35 * (1 - Math.exp(-age * 5))) }
    else y = up * age - 9.8 * age * age * .5;
    const p = o.pos.clone().add(V(x, Math.max(y, 0) + s * .5, z)); const k = age / o.life;
    rock(p, s * (1 - sm(.8, 1, k)), spin * age + rr, spin * age * .7, rr * 3);
    if (o.glow && k < .85) P.glow.add(p, s * 2.4, o.glow, .55 * (1 - k)), partCount++;
  }
}
// slabs (Iron Bulwark walls) and thorns
const SLABS = new THREE.InstancedMesh(new THREE.CylinderGeometry(.55, .85, 1, 5, 1), new THREE.MeshStandardMaterial({ color: 0x15111a, roughness: .7, flatShading: true, metalness: .2 }), 24); SLABS.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(SLABS); let slabN = 0;
function slab(p, h, w, ry, tilt = 0) { if (slabN >= 24) return; _q.setFromEuler(_e.set(tilt, ry, 0)); _m.compose(p.clone().add(V(0, h / 2, 0)), _q, V(w, h, w)); SLABS.setMatrixAt(slabN++, _m) }
const THORNS = new THREE.InstancedMesh(new THREE.ConeGeometry(.22, 1, 5), new THREE.MeshStandardMaterial({ color: 0x0c0a0e, emissive: 0x000000, flatShading: true }), 24); THORNS.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(THORNS); let thornN = 0;
function thorn(base, dir, len) { if (thornN >= 24 || len <= .01) return; _q.setFromUnitVectors(V(0, 1, 0), dir.clone().normalize()); _m.compose(base.clone().addScaledVector(dir.clone().normalize(), len / 2), _q, V(1, len, 1)); THORNS.setMatrixAt(thornN++, _m) }

/* ---------------- trails & beams (TRAIL/BEAM) ---------------- */
const trailMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, col2: { value: C('#fff') }, a: { value: 1 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'attribute float aK;attribute float aS;varying float vK,vS;void main(){vK=aK;vS=aS;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 col,col2;uniform float a;varying float vK,vS;void main(){float edge=1.-abs(vS*2.-1.);float e=pow(edge,1.5)*pow(1.-vK,1.6);vec3 c=mix(col2,col,vK*1.5);gl_FragColor=vec4(c*e*a*1.6,1.);}' });
const TSEG = 28;
const TRAIL = pool(() => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(TSEG * 2 * 3), 3)); const k = new Float32Array(TSEG * 2), s = new Float32Array(TSEG * 2); for (let i = 0; i < TSEG; i++) { k[i * 2] = k[i * 2 + 1] = i / (TSEG - 1); s[i * 2] = 0; s[i * 2 + 1] = 1 } g.setAttribute('aK', new THREE.BufferAttribute(k, 1)); g.setAttribute('aS', new THREE.BufferAttribute(s, 1)); const idx = []; for (let i = 0; i < TSEG - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2) } g.setIndex(idx); const m = new THREE.Mesh(g, trailMat()); m.frustumCulled = false; m.renderOrder = 6; return m }, 24);
// trail from a sampler fn(time)->{a:Vector3,b:Vector3} over [t-len, t]
function trailG(t, len, sampler, col, col2, a) { if (a <= .01) return; const m = TRAIL.get(); const pa = m.geometry.attributes.position.array; for (let i = 0; i < TSEG; i++) { const tt = t - len * i / (TSEG - 1); const s = sampler(tt); pa.set([s.a.x, s.a.y, s.a.z], i * 6); pa.set([s.b.x, s.b.y, s.b.z], i * 6 + 3) } m.geometry.attributes.position.needsUpdate = true; m.material.uniforms.col.value.copy(col); m.material.uniforms.col2.value.copy(col2); m.material.uniforms.a.value = a ; return m }
const beamMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, a: { value: 1 }, t: { value: 0 }, wob: { value: 0 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 col;uniform float a,t,wob;varying vec2 vUv;void main(){float y=vUv.y-.5+wob*.25*sin(vUv.x*40.-t*30.)*sin(vUv.x*3.14);float e=exp(-y*y*28.)+exp(-y*y*400.)*.8;float flick=.85+.15*sin(vUv.x*60.-t*50.);gl_FragColor=vec4(col*e*a*flick,1.);}' });
const BEAM = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), beamMat()); m.renderOrder = 6; return m }, 96);
function beamG(p0, p1, w, col, a, t, wob = 0) { const m = BEAM.get(); const mid = p0.clone().add(p1).multiplyScalar(.5); const d = p1.clone().sub(p0); const L = d.length(); m.position.copy(mid); const x = d.clone().normalize(); const toCam = cam.position.clone().sub(mid).normalize(); const z = toCam.clone().sub(x.clone().multiplyScalar(toCam.dot(x))).normalize(); const y = z.clone().cross(x); m.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z)); m.scale.set(L, w, 1); const u = m.material.uniforms; u.col.value.copy(col); u.a.value = a; u.t.value = t; u.wob.value = wob }
// chain links between two points (the real weapon's chain, extended for the hook)
const LINKS = new THREE.InstancedMesh(new THREE.TorusGeometry(.13, .045, 5, 8), new THREE.MeshStandardMaterial({ color: 0x2a2a30, metalness: .85, roughness: .35, emissive: 0x000000 }), 90); LINKS.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(LINKS); let linkN = 0;
function chain(p0, p1, sag, t) { const d = p1.clone().sub(p0), L = d.length(); const n = Math.max(3, Math.min(60, Math.round(L / .2))); const dir = d.clone().normalize(); for (let i = 0; i <= n && linkN < 90; i++) { const k = i / n; const p = p0.clone().addScaledVector(d, k); p.y -= sag * 4 * k * (1 - k); _q.setFromUnitVectors(V(0, 0, 1), dir); const tw = new THREE.Quaternion().setFromAxisAngle(dir, (i % 2) * Math.PI / 2); _q.premultiply(tw); _m.compose(p, _q, V(1, 1, 1)); LINKS.setMatrixAt(linkN++, _m) } }

/* ---------------- arrows (the archer's real arrow mesh, pooled) ---------------- */
const ARROWS = []; let arrowN = 0, arrowSrc = null;
// swap every pooled arrow for a new model (make() returns a fresh Group: tail at origin, pointing +Z)
function setArrowModel(make) { for (const g of ARROWS) { for (const c of [...g.children]) g.remove(c); g.add(make()) } if (!arrowSrc) arrowSrc = true }
function arrowAt(tail, dir, len = 1) { if (!arrowSrc || arrowN >= ARROWS.length) return null; const a = ARROWS[arrowN++]; a.visible = true; a.position.copy(tail); a.quaternion.setFromUnitVectors(V(0, 0, 1), dir.clone().normalize()); a.scale.setScalar(len); a.updateMatrixWorld(true); return a }

/* ---------------- hero (the class rig from the game) ---------------- */
const hero = { root: new THREE.Group(), rig: null, bones: {}, rest: {}, weapons: [], ok: false, H: 5.5, bodyMat: null };
scene.add(hero.root);
const b64buf = s => { const bin = atob(s); const u = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) u[i] = bin.charCodeAt(i); return u.buffer };
const loadFBX = async src => src.startsWith('data:') || !/\.fbx$/i.test(src) ? new FBXLoader().parse(b64buf((window[src] || src).replace(/^data:[^,]*,/, '')), '') : await new FBXLoader().loadAsync(src);
function stdFrom(m, o = {}) { const ms = Array.isArray(m) ? m : [m]; const out = ms.map(x => { const n = new THREE.MeshStandardMaterial({ map: x.map || null, roughness: o.rough ?? .75, metalness: o.metal ?? .1, color: x.map ? 0xffffff : x.color }); if (n.map) n.map.colorSpace = THREE.SRGBColorSpace; if (o.emissiveMap && n.map) n.emissiveMap = n.map; return n }); return Array.isArray(m) ? out : out[0] }
let CLS = null;
async function loadAssets(cls) {
  CLS = cls;
  const rig = await loadFBX(A.rig);
  rig.traverse(n => { if (n.isMesh) { if (/_Att$/.test(n.name)) n.visible = false; else { n.material = stdFrom(n.material); hero.bodyMat = n.material; n.frustumCulled = false } } if (n.isBone) hero.bones[n.name] = n });
  const holder = new THREE.Group(); holder.add(rig); hero.root.add(holder); hero.rig = rig;
  rig.updateMatrixWorld(true);
  const W = n => hero.bones[n].getWorldPosition(V(0, 0, 0));
  const right = W('RightUpperArm').sub(W('LeftUpperArm')).normalize(); const up = V(0, 1, 0); const fwd = up.clone().cross(right).normalize();
  holder.rotation.y = Math.atan2(fwd.x, fwd.z) * -1; holder.updateMatrixWorld(true);
  const bb = new THREE.Box3().setFromObject(rig); holder.position.y = -bb.min.y; hero.H = bb.max.y - bb.min.y; holder.updateMatrixWorld(true);
  for (const [n, b] of Object.entries(hero.bones)) hero.rest[n] = { q: b.quaternion.clone(), p: b.position.clone() };
  for (const w of cls.weapons) {
    const o = await loadFBX(A[w.key]); const mats = [];
    o.traverse(n => { if (n.isMesh) { n.material = stdFrom(n.material, { rough: w.rough ?? .45, metal: w.metal ?? .5, emissiveMap: true }); (Array.isArray(n.material) ? n.material : [n.material]).forEach(m => mats.push(m)); n.frustumCulled = false } });
    o.scale.setScalar(w.scale || 2); if (w.rot) o.rotation.set(...w.rot); if (w.off) o.position.set(...w.off);
    const grp = new THREE.Group(); grp.add(o); scene.add(grp);
    hero.weapons.push({ key: w.key, grp, mats, glow: 0, base: w.base ?? .15, glowCol: C('#ffffff') });
  }
  if (A.arrow) { arrowSrc = await loadFBX(A.arrow); arrowSrc.traverse(n => { if (n.isMesh) { n.material = stdFrom(n.material, { rough: .5, metal: .3, emissiveMap: true }); n.material.emissive = C('#ffffff'); n.material.emissiveIntensity = .25 } });
    for (let i = 0; i < 24; i++) { const g = new THREE.Group(); const c = arrowSrc.clone(true); c.scale.setScalar(2.4); c.position.z = .36 * 2.4; g.add(c); g.visible = false; scene.add(g); ARROWS.push(g) } }
  // afterimages: skinned clones of the hero posed from past frames (Roblox: a cloned character with ForceField/Neon parts fading out)
  for (let i = 0; i < 8; i++) { const g = SkeletonUtils.clone(holder); const bones = {}; const mat = new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: .4, depthWrite: false, blending: THREE.AdditiveBlending });
    g.traverse(n => { if (n.isBone) bones[n.name] = n; if (n.isMesh) { n.material = mat; n.frustumCulled = false; n.renderOrder = 3 } }); const r = new THREE.Group(); r.add(g); r.visible = false; scene.add(r); GHOSTS.push({ r, bones, mat }) }
  hero.ok = true;
}
const GHOSTS = []; let ghostN = 0;
function afterimage(pose, col, a, dark = false) { if (!hero.ok || ghostN >= GHOSTS.length || a <= .01) return; const G = GHOSTS[ghostN++]; poseHero(pose);
  for (const [n, b] of Object.entries(G.bones)) { const h = hero.bones[n]; if (h) { b.quaternion.copy(h.quaternion); b.position.copy(h.position) } }
  G.r.position.copy(hero.root.position); G.r.quaternion.copy(hero.root.quaternion); G.r.visible = true; G.mat.color.copy(col); G.mat.opacity = Math.min(1, a); G.mat.blending = dark ? THREE.NormalBlending : THREE.AdditiveBlending; G.r.updateMatrixWorld(true) }
// enemy: a stone brute built from parts (stand-in for the stage 1 mobs), same as the Tank page
function makeEnemy() {
  const g = new THREE.Group(); const m = new THREE.MeshStandardMaterial({ color: 0x3b3440, roughness: .85, flatShading: true }); const dk = new THREE.MeshStandardMaterial({ color: 0x221d26, roughness: .9, flatShading: true });
  const add = (geo, mat, x, y, z, sx = 1, sy = 1, sz = 1) => { const o = new THREE.Mesh(geo, mat); o.position.set(x, y, z); o.scale.set(sx, sy, sz); g.add(o); return o };
  const box = new THREE.BoxGeometry(1, 1, 1), ico = new THREE.IcosahedronGeometry(1, 0);
  add(box, dk, -.45, .9, 0, .55, 1.8, .6); add(box, dk, .45, .9, 0, .55, 1.8, .6);
  add(ico, m, 0, 2.6, 0, 1.35, 1.2, .95); add(ico, m, 0, 3.75, .1, .6, .55, .6);
  add(box, dk, -1.45, 2.3, 0, .55, 1.9, .55); add(box, dk, 1.45, 2.3, 0, .55, 1.9, .55);
  const eye = new THREE.MeshBasicMaterial({ color: 0xff2030 }); add(new THREE.SphereGeometry(.09, 8, 6), eye, -.2, 3.8, .62); add(new THREE.SphereGeometry(.09, 8, 6), eye, .2, 3.8, .62);
  g.visible = false; scene.add(g); return g
}
const enemies = [makeEnemy(), makeEnemy(), makeEnemy(), makeEnemy(), makeEnemy()];
function enemy(i, p, yaw = 0, tilt = 0, roll = 0, sc = 1) { const e = enemies[i]; e.visible = true; e.position.copy(p); e.rotation.set(tilt, yaw, roll, 'YXZ'); e.scale.setScalar(sc) }

/* ---------------- posing (procedural, aims bones in the hero's own frame: forward +Z, up +Y, right -X) ---------------- */
const _v = new THREE.Vector3(), _w = new THREE.Vector3(), _qa = new THREE.Quaternion(), _qb = new THREE.Quaternion();
function armDir(s, pitch, spread, yaw = 0) { const d = V(0, -Math.cos(pitch), Math.sin(pitch)); const sv = V(-s, 0, 0); d.multiplyScalar(Math.cos(spread)).addScaledVector(sv, Math.sin(spread)); d.applyAxisAngle(V(0, 1, 0), yaw); return d.normalize() }
function aim(name, child, dirLocal) {
  const b = hero.bones[name], c = hero.bones[child]; if (!b || !c) return;
  b.updateMatrixWorld(true); const bp = b.getWorldPosition(_v), cp = c.getWorldPosition(_w); const cur = cp.sub(bp).normalize();
  const tgt = dirLocal.clone().applyQuaternion(hero.root.quaternion).normalize();
  _qa.setFromUnitVectors(cur, tgt); b.getWorldQuaternion(_qb); _qb.premultiply(_qa);
  const pq = b.parent.getWorldQuaternion(new THREE.Quaternion()).invert(); b.quaternion.copy(pq.multiply(_qb)); b.updateMatrixWorld(true);
}
function twist(name, axisLocal, ang) { const b = hero.bones[name]; if (!b) return; const ax = axisLocal.clone().applyQuaternion(hero.root.quaternion); const wq = b.getWorldQuaternion(new THREE.Quaternion()); wq.premultiply(new THREE.Quaternion().setFromAxisAngle(ax, ang)); const pq = b.parent.getWorldQuaternion(new THREE.Quaternion()).invert(); b.quaternion.copy(pq.multiply(wq)); b.updateMatrixWorld(true) }
const D = { pos: V(0, 0, 0), yaw: 0, crouch: 0, lean: 0, twist: 0, R: [.2, .12, .35, .1], L: [.2, .12, .35, .1], kneeR: 0, kneeL: 0, spinRoll: 0, pitch: 0 };
// pose: {pos, yaw, crouch, lean, twist, R:[p1,s1,p2,s2,yaw1,yaw2], L:[...], liftR, liftL, pitch (whole-body flip), spinRoll}
function poseHero(o) {
  if (!hero.ok) return; o = Object.assign({}, D, o);
  for (const [n, r] of Object.entries(hero.rest)) { hero.bones[n].quaternion.copy(r.q); hero.bones[n].position.copy(r.p) }
  hero.root.position.copy(o.pos); hero.root.rotation.set(o.pitch || 0, o.yaw, o.spinRoll || 0, 'YXZ'); hero.root.updateMatrixWorld(true);
  const dropY = -o.crouch * hero.H * .13; hero.root.position.y += dropY; hero.root.updateMatrixWorld(true);
  aim('UpperTorso', 'Head', V(0, 1, Math.sin(o.lean) * 1.2).normalize());
  if (o.twist) twist('UpperTorso', V(0, 1, 0), o.twist);
  for (const [s, U, L2, F, lift] of [[1, 'RightUpperLeg', 'RightLowerLeg', 'RightFoot', o.liftR || 0], [-1, 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', o.liftL || 0]]) {
    const c = clamp(o.crouch + lift * 1.2, 0, 1.6), w = .12 + o.crouch * .12;
    aim(U, L2, V(-s * w, -1, .25 + c * .9).normalize()); aim(L2, F, V(-s * .05, -1, -.15 - c * .55 + lift * .8).normalize());
  }
  for (const [s, U, Lo, H, k] of [[1, 'RightUpperArm', 'RightLowerArm', 'RightHand', o.R], [-1, 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', o.L]]) {
    aim(U, Lo, armDir(s, k[0], k[1], (k[4] || 0) * -s + o.twist)); aim(Lo, H, armDir(s, k[2], k[3], (k[5] || 0) * -s + o.twist));
  }
  hero.root.updateMatrixWorld(true);
  CLS.placeWeapons(o, API);
}
const boneW = n => hero.bones[n] ? hero.bones[n].getWorldPosition(V()) : V();
// hand frame: grip point and forearm direction of side s (+1 right, -1 left)
function hand(s) { const H = s > 0 ? 'RightHand' : 'LeftHand', Lo = s > 0 ? 'RightLowerArm' : 'LeftLowerArm'; const hp = boneW(H), lp = boneW(Lo); const fa = hp.clone().sub(lp).normalize(); return { hp, lp, fa, grip: hp.clone().addScaledVector(fa, .3) } }
const heroFwd = () => V(0, 0, 1).applyQuaternion(hero.root.quaternion);
const heroRight = () => V(-1, 0, 0).applyQuaternion(hero.root.quaternion);
// orient weapon i: local +Y along dirY, local +Z toward dirZ (made perpendicular)
function placeWeapon(i, pos, dirY, dirZ) { const w = hero.weapons[i]; if (!w) return; const y = dirY.clone().normalize(); let z = dirZ.clone().sub(y.clone().multiplyScalar(dirZ.dot(y))); if (z.lengthSq() < 1e-5) z = V(0, 0, 1); z.normalize(); const x = y.clone().cross(z); w.grp.position.copy(pos); w.grp.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z)); w.grp.updateMatrixWorld(true) }
const wpt = (i, x, y, z) => V(x, y, z).applyMatrix4(hero.weapons[i].grp.matrixWorld); // a point in weapon i's frame (holder units)
/* ---------------- frame state ---------------- */
const post = { imp: 0, spd: 0, inv: 0, ca: 0, wob: 0, time: 0, sat: 1, con: 1, bri: 0, tint: C('#fff'), tintAmt: 0, blur: 0, ctr: new THREE.Vector2(.5, .5), bloom: .9, shake: 0, light: 0, lightCol: C('#fff'), lightPos: V(0, 2, 0) };
function resetFrame() {
  for (const p of pools) { p.i = 0; for (const m of p.arr) m.visible = false } for (const m of SPH.arr) m.renderOrder = 2;
  for (const k in P) P[k].reset(); rockN = slabN = thornN = linkN = 0; for (const g of GHOSTS) g.r.visible = false; ghostN = 0; partCount = 0;
  for (const e of enemies) e.visible = false;
  Object.assign(post, { imp: 0, spd: 0, inv: 0, ca: 0, wob: 0, sat: 1, con: 1, bri: 0, tintAmt: 0, blur: 0, bloom: .9, shake: 0, light: 0 }); post.ctr.set(.5, .5);
  for (const w of hero.weapons) { w.glow = 0; w.grp.visible = true } LINKS.material.emissive.set(0); for (const a of ARROWS) a.visible = false; arrowN = 0;
}
function flushFrame() {
  for (const w of hero.weapons) for (const m of w.mats) { m.emissive.copy(w.glowCol); m.emissiveIntensity = w.base + w.glow }
  for (const k in P) P[k].flush(); ROCKS.count = rockN; ROCKS.instanceMatrix.needsUpdate = true; SLABS.count = slabN; SLABS.instanceMatrix.needsUpdate = true; THORNS.count = thornN; THORNS.instanceMatrix.needsUpdate = true; LINKS.count = linkN; LINKS.instanceMatrix.needsUpdate = true;
  const u = CC.uniforms; u.look.value = LOOK.mode; u.imp.value = post.imp; u.spd.value = post.spd; u.inv.value = post.inv; u.ca.value = post.ca; u.wob.value = post.wob; u.time.value = post.time; u.sat.value = post.sat; u.con.value = post.con; u.bri.value = post.bri; u.tint.value.copy(post.tint); u.tintAmt.value = post.tintAmt; u.blur.value = post.blur; u.ctr.value.copy(post.ctr); bloom.strength = post.bloom;
  fxLight.intensity = post.light; fxLight.color.copy(post.lightCol); fxLight.position.copy(post.lightPos);
}
/* ---------------- black cores wrapped in colour (Orel: "paint it black wrapped in purple/red, that will be the depth") ----
   Every ring, trail and beam gets a dark twin drawn on top of its centre (normal blending), so the colour survives
   only at the edges: a black body with a glowing purple/red rim. Roblox: a second Trail/Beam/mesh with a black
   colour, Transparency 0.05-0.2 and LightEmission 0 inside the coloured one. */
const DKC = 'vec3(.010,.006,.014)';
const ringDarkMat = () => new THREE.ShaderMaterial({ uniforms: { a: { value: 1 }, w: { value: .15 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform float a,w;varying vec2 vUv;void main(){float r=length(vUv-.5)*2.;float e=(exp(-pow((r-.915)/(w*.62),2.))+.7*smoothstep(.3,.9,r)*step(r,.9))*smoothstep(1.,.95,r);gl_FragColor=vec4(${DKC},clamp(e*a,0.,.96));}` });
const RINGD = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), ringDarkMat()); m.renderOrder = 3.5; return m }, 32);
const trailDarkMat = () => new THREE.ShaderMaterial({ uniforms: { a: { value: 1 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: 'attribute float aK;attribute float aS;varying float vK,vS;void main(){vK=aK;vS=aS;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform float a;varying float vK,vS;void main(){float edge=1.-abs(vS*2.-1.);float e=smoothstep(.15,.55,edge)*pow(1.-vK,.8);gl_FragColor=vec4(${DKC},clamp(e*a*1.6,0.,.97));}` });
const TRAILD = pool(() => { const m = new THREE.Mesh(TRAIL.arr[0].geometry.clone(), trailDarkMat()); m.frustumCulled = false; m.renderOrder = 6.5; return m }, 24);
const beamDarkMat = () => new THREE.ShaderMaterial({ uniforms: { a: { value: 1 }, t: { value: 0 }, wob: { value: 0 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform float a,t,wob;varying vec2 vUv;void main(){float y=vUv.y-.5+wob*.25*sin(vUv.x*40.-t*30.)*sin(vUv.x*3.14);float e=exp(-y*y*70.)*smoothstep(0.,.12,vUv.x)*smoothstep(1.,.88,vUv.x);gl_FragColor=vec4(${DKC},clamp(e*a*1.1,0.,.95));}` });
const BEAMD = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), beamDarkMat()); m.renderOrder = 6.5; return m }, 96);
let DARK = 1;
function ring(pos, radius, col, a, w = .12, normal) { ringG(pos, radius, col, a * 1.25, w * 1.35, normal); if (DARK <= 0) return; const m = RINGD.get(), g = RING.arr[Math.min(RING.i - 1, RING.arr.length - 1)]; m.position.copy(g.position); m.quaternion.copy(g.quaternion); m.scale.copy(g.scale); m.position.y += normal ? 0 : .004; m.material.uniforms.a.value = Math.min(1, a) * DARK; m.material.uniforms.w.value = w * 1.35 }
function trail(t, len, sampler, col, col2, a) { const g = trailG(t, len, sampler, col, col2, a * 1.2); if (!g || DARK <= 0) return; const m = TRAILD.get(); m.geometry.attributes.position.array.set(g.geometry.attributes.position.array); m.geometry.attributes.position.needsUpdate = true; m.material.uniforms.a.value = Math.min(1, a) * DARK }
function beam(p0, p1, w, col, a, t, wob = 0) { beamG(p0, p1, w * 1.3, col, a * 1.2, t, wob); if (DARK <= 0) return; const g = BEAM.arr[Math.min(BEAM.i - 1, BEAM.arr.length - 1)], m = BEAMD.get(); m.position.copy(g.position); m.quaternion.copy(g.quaternion); m.scale.copy(g.scale); const u = m.material.uniforms; u.a.value = Math.min(1, a) * DARK; u.t.value = t; u.wob.value = wob }
// a black orb wrapped in a coloured rim at the heart of every hit
function darkCore(t, t0, pos, st, size, life = .45) { const age = t - t0; if (age < 0 || age > life || DARK <= 0) return; const k = age / life; sphere(pos, size * (.35 + .65 * eo(clamp(k * 2.2))), PAL[st].main, (1 - ei(k)) * 1.1, 1, 0, t, .8); SPH.arr[Math.min(SPH.i - 1, SPH.arr.length - 1)].renderOrder = 5.5 }
function screenOf(p) { const v = p.clone().project(cam); return new THREE.Vector2(v.x * .5 + .5, v.y * .5 + .5) }
// shared crunch layer for every contact: white snap sparks, black smoke kick, contrast spike, dark core
function crunch(t, t0, pos, st, pw = 1, seed = 1, normal) {
  const pl = PAL[st], age = t - t0; if (age < 0) return; const fl = Math.exp(-age * 12), pn = Math.min(pw, 1);
  burst(t, t0, { n: Math.round(8 * pn), seed: seed + 9, pos, dir: normal || V(0, 1, 0), spread: 1, speed: 20 * pw, drag: 7, life: .14, s0: .14, s1: .03, col: C('#ffffff'), col2: pl.core, kind: 'ember', a: 2, stretch: 6 });
  burst(t, t0, { n: Math.round(6 * pn), seed: seed + 63, pos, dir: normal || V(0, 1, 0), spread: .9, speed: 7 * pw, drag: 6, life: .45, s0: .5 * pw, s1: 1.4 * pw, col: C('#030104'), kind: 'smoke', frames: 1, a: 1, fadeAt: .4 });
  darkCore(t, t0, pos, st, 1.2 * pw, .34 + .1 * pw);
  if (age < .05) post.con = Math.max(post.con, 1 + .3 * pw * (1 - age / .05));
  post.ca = Math.max(post.ca, .3 * pw * fl); post.wob = Math.max(post.wob, .4 * pw * fl); post.ctr.copy(screenOf(pos));
  post.light = Math.max(post.light, 16 * pw * fl); post.lightCol.copy(pl.hot); post.lightPos.copy(pos); post.shake = Math.max(post.shake, .14 * pw * fl); post.bloom = Math.max(post.bloom, .9 + .3 * fl);
}

/* ---------------- render one card ---------------- */
function warp(id, t) { let d = 0; for (const [h, b] of CLS.HITS[id]) { const fz = b ? .1 : .05, D = fz * .92, a = t - h - .035; if (a <= 0) continue; if (a < fz) d += a * .92; else if (a < fz + .22) d += D * (1 - (a - fz) / .22) } return t - d }
/* ---------------- style looks (Orel 12-04): 0 = as picked now, 1 = classic Roblox, 2 = anime ----------------
   The same move code, poses, camera and timing run in every look; only how the layers are drawn changes.
   classic: flat Neon parts (two hard brightness steps, hard-edged particles), no bloom or grading, sky + grey baseplate.
   anime: cel bands on every effect layer (dark cut, colour band, white-hot core), ink outlines, speed lines, 1-2 impact frames per hit. */
const LOOK = { mode: 0 }; let TOON = null; const LMAIN = { value: new THREE.Color('#ffffff') }; const LU = { value: 0 };
const LOOKFN = `
uniform float uLook;uniform vec3 uMain;
vec4 lookFx(vec4 c){ if(uLook<.5) return c; float l=max(max(c.r,c.g),c.b); vec3 h=l>1e-4?c.rgb/l:vec3(0.); bool op=c.a>.999;
 if(uLook>1.5&&uLook<2.5){ /* NEON TOON: black core, glowing class colour, white-hot edge, hard bands, no outline */
   vec3 mn=uMain/max(max(uMain.r,uMain.g),max(uMain.b,1e-3)); if(max(h.r,max(h.g,h.b))-min(h.r,min(h.g,h.b))<.3) h=mix(mn,h,.15);
   if(op){ vec3 o=l>.8?vec3(.012):(l>.4?h*1.25:mix(h,vec3(1.),.5)*1.35); return vec4(o,step(.24,l)*.92); }
   return vec4(l<.08?c.rgb:h*1.1, c.a); }
 if(uLook<1.5){ if(op) return vec4(mix(h,vec3(1.),step(1.,l)*.5)*.95, step(.13,l)*.9); return vec4(h*(step(.15,l)*.7+.3), c.a*.9); }
 float s=step(.1,l)*.55+step(.42,l)*.45; vec3 o=mix(h*s,vec3(1.),step(1.05,l)*.9); return vec4(o, op?1.:c.a); }
void main(){ main_o(); gl_FragColor=lookFx(gl_FragColor); }`;
function patchMat(m) { if (!m || !m.isShaderMaterial || m.fragmentShader.includes('cCore') || (m.blending !== THREE.NormalBlending && m.blending !== THREE.AdditiveBlending && !m.userData.lookP)) return; if (m.userData.lookP) { const b = LOOK.mode === 1 || LOOK.mode === 2 ? THREE.NormalBlending : m.userData.blend0; if (m.blending !== b) { m.blending = b; m.needsUpdate = true } return } m.userData.lookP = 1; m.userData.blend0 = m.blending; if (LOOK.mode === 1 || LOOK.mode === 2) m.blending = THREE.NormalBlending; m.uniforms.uLook = LU; m.uniforms.uMain = LMAIN; m.fragmentShader = m.fragmentShader.replace(/void\s+main\s*\(\s*\)\s*\{/, 'void main_o(){') + LOOKFN; m.needsUpdate = true }
function patchAll() { scene.traverse(o => { if (o.material) (Array.isArray(o.material) ? o.material : [o.material]).forEach(patchMat) }) }
const SCN = { bg: scene.background.clone(), fog: [scene.fog.color.clone(), scene.fog.near, scene.fog.far], floorMap: null, wall: null };
function baseplateTex() { const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d'); g.fillStyle = '#5f6062'; g.fillRect(0, 0, 256, 256);
  for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) { const x = i * 32 + 16, y = j * 32 + 16; g.fillStyle = '#6c6d6f'; g.beginPath(); g.arc(x, y, 9, 0, TAU); g.fill(); g.fillStyle = '#525355'; g.beginPath(); g.arc(x + 1.5, y + 1.5, 9, 0, Math.PI * .1, Math.PI * 1.1); g.fill() }
  g.strokeStyle = 'rgba(0,0,0,.25)'; g.lineWidth = 2; g.strokeRect(0, 0, 256, 256);
  const t = new THREE.CanvasTexture(c); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(20, 20); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t }
const LIGHTS = { hemi: null };
export function setLook(mode) {
  LOOK.mode = mode; LU.value = mode; patchAll();
  if (!SCN.floorMap) { SCN.floorMap = floor.material.map; SCN.base = baseplateTex(); scene.traverse(o => { if (o.isHemisphereLight) LIGHTS.hemi = o; if (o.isMesh && o.geometry?.type === 'CylinderGeometry' && o.material?.side === THREE.BackSide) SCN.wall = o }); LIGHTS.h0 = [LIGHTS.hemi.color.clone(), LIGHTS.hemi.groundColor.clone(), LIGHTS.hemi.intensity]; LIGHTS.k0 = key.intensity; LIGHTS.r0 = [rim.intensity, rim2.intensity] }
  const classic = mode === 1; renderer.toneMappingExposure = mode === 3 ? 1.45 : 1.05; if (mode === 2 && !TOON) TOON = makeToon(API);
  scene.background = classic ? C('#86b9ea') : SCN.bg.clone(); scene.fog.color.set(classic ? '#a9cdf0' : SCN.fog[0]); scene.fog.near = classic ? 34 : SCN.fog[1]; scene.fog.far = classic ? 90 : SCN.fog[2];
  floor.material.map = classic ? SCN.base : SCN.floorMap; floor.material.roughness = classic ? .6 : .92; floor.material.needsUpdate = true; if (SCN.wall) SCN.wall.visible = !classic;
  if (classic) { LIGHTS.hemi.color.set('#e6f0ff'); LIGHTS.hemi.groundColor.set('#5a5a5a'); LIGHTS.hemi.intensity = 1.35; key.intensity = 2.3; rim.intensity = .25; rim2.intensity = 0 }
  else { LIGHTS.hemi.color.copy(LIGHTS.h0[0]); LIGHTS.hemi.groundColor.copy(LIGHTS.h0[1]); LIGHTS.hemi.intensity = LIGHTS.h0[2]; key.intensity = LIGHTS.k0; rim.intensity = LIGHTS.r0[0]; rim2.intensity = LIGHTS.r0[1] }
}
// neon toon impact volumes (toon.js style C) on every contact: ground crown + cup + jagged rings + spikes on big hits,
// a small spike + ring burst at chest height on small ones. Placed on the nearest visible enemy.
function toonHits(t, hits, st) {
  const pl = PAL[st] || PAL.C; LMAIN.value.copy(pl.main); TOON.setPalette({ main: pl.main, hot: pl.hot || pl.core, body: C('#fff'), shade: pl.main, line: C('#05040a') }); TOON.resetTris();
  const hp = hero.root.position; let tgt = null, best = 1e9; for (const e of enemies) if (e.visible) { const d = e.position.distanceToSquared(hp); if (d < best) { best = d; tgt = e.position } }
  const base = tgt ? tgt.clone().setY(.05) : hp.clone().addScaledVector(heroFwd(), 2.2).setY(.05);
  hits.forEach(([h, b], i) => { const a = t - h; if (a < 0 || a > 1.1) return;
    if (b) TOON.impact(t, h, 'C', { pos: base, size: 1.35, rings: 2, seed: 3 + i * 5 });
    else { const to = hp.clone().sub(base).setY(0); if (to.lengthSq() < 1e-4) to.set(-1, 0, 0); to.normalize(); TOON.impact(t, h, 'C', { pos: base.clone().setY(2.2).addScaledVector(to, .5), normal: to.clone().add(V(0, .35, 0)), size: .55, rings: 1, seed: 7 + i * 3, life: .5 }) } });
}
function lookPost(t, hits, st) {
  if (LOOK.mode === 1) { Object.assign(post, { ca: 0, wob: 0, blur: 0, inv: 0, tintAmt: 0, sat: 1, bri: 0 }); post.bloom = .1; post.con = Math.min(post.con, 1.08); post.shake *= .35; post.light *= .35; return }
  if (LOOK.mode === 2) { let inv = 0; const f = 1 / 30; for (const [h, b] of hits) { const a = t - h; if (a >= 0 && a < (b ? 2 : 1) * f + .001) inv = Math.max(inv, b ? 1 : 0) }
    post.inv = inv; post.imp = 0; post.spd = 0; post.bloom = Math.min(post.bloom, .45); post.ca = Math.min(post.ca, .2); post.light *= .6; toonHits(t, hits, st); return }
  if (LOOK.mode !== 3) return;
  let imp = 0, spd = 0, ctr = null;
  for (const [h, b] of hits) { const a = t - h; if (a < 0) continue; const f = 1 / 30;
    if (a < (b ? 2 : 1) * f + .001) { imp = b && a >= f ? 2 : 1 }
    const s = (b ? 1 : .6) * Math.exp(-a * (b ? 4.5 : 7)); if (s > spd) spd = s }
  post.imp = imp; post.spd = Math.max(post.spd, spd); post.inv = 0; post.blur *= .4; post.ca = Math.min(post.ca, .25); post.bloom = Math.min(post.bloom, .55);
}
export function renderCard(id, st, t, ctx2d) {
  if (!hero.ok) return 0;
  const M = CLS.MOVES[id]; resetFrame();
  const CP = M.camAt ? M.camAt(warp(id, t), st) : M.cam; // camAt: animated camera [pos, target] per frame
  cam.position.copy(CP[0]).lerp(CP[1], CLS.camZoom || 0); cam.lookAt(CP[1]); cam.fov = 38; cam.updateProjectionMatrix(); cam.updateMatrixWorld(true);
  const tw = warp(id, t);
  const pose = M.pose(tw, st); poseHero(pose); M.fx(tw, st, pose, API); poseHero(pose); if (!M.noAura) CLS.aura(tw, st, API); post.time = t;
  let zoom = 0, kick = 0, wind = 0;
  for (const [h, b] of CLS.HITS[id]) {
    const a = t - h; if (a > 0) { zoom += (b ? .11 : .05) * Math.exp(-a * 9); kick += (b ? .55 : .25) * Math.exp(-a * 14) }
    const w = sm(h - .38, h - .02, tw) * (tw < h + .02 ? 1 : 0); wind = Math.max(wind, w * (b ? 1 : .6));
  }
  if (wind > 0 && !M.noWind) { post.ca = Math.max(post.ca, .12 * wind); post.con = Math.max(post.con, 1 + .12 * wind); CLS.windup(tw, st, wind, API) }
  for (const [h, b] of CLS.HITS[id]) { const a = t - h; if (a > .02 && a < .035 + (b ? .1 : .05) + .08) { post.bloom = Math.min(post.bloom, 1.15); post.light *= .45; post.ca = Math.max(post.ca, .35) } }
  post.bri = Math.min(post.bri, 0) - .025 * Math.min(1, zoom * 12); post.con = Math.max(post.con, 1 + 1.0 * zoom); post.bloom = Math.min(post.bloom, 1.2);
  if (zoom > 0) { cam.fov = 38 * (1 - zoom); cam.updateProjectionMatrix() }
  if (kick > 0) { const f = CP[1].clone().sub(cam.position).normalize(); cam.position.addScaledVector(f, kick * 1.2).add(V(0, -kick * .35, 0)); cam.lookAt(CP[1]) }
  if (LOOK.mode === 3 && wind > 0) post.spd = Math.max(post.spd, .2 * wind); lookPost(t, CLS.HITS[id], st); if (LOOK.mode) patchAll();
  if (post.shake > 0) { const s = post.shake; cam.position.add(V(Math.sin(t * 91) * s, Math.sin(t * 73 + 1) * s * .7, 0)); cam.lookAt(CP[1]) }
  flushFrame(); composer.render();
  const c = ctx2d.canvas; ctx2d.drawImage(renderer.domElement, 0, 0, c.width, c.height);
  return partCount;
}
// colourway: palettes for A/B/C + rim lights + the hero's weapon tint (attacks follow the set colour)
export function setWay(way) { const p = CLS.pals(way); PAL.A = p.A; PAL.B = p.B; PAL.C = p.C; rim.color.copy(p.rim[0]); rim2.color.copy(p.rim[1]); for (const w of hero.weapons) w.glowCol.copy(p.weapon || p.A.main) }

/* ---------------- armour set: a swappable layer over the body ----------------
   Same rule as the game (mounts.json mount_rule): each piece is rigid, mounted at rest to one bone, then follows
   that bone. Colourways swap only the 40x8 palette (5 cells). The set also gets its own sparkle layer (Orel). */
const armour = { pieces: [], tex: {}, glow: {}, cur: null, ok: false, mat: null, glowPieces: [] };
function paletteTex(cells) { const c = document.createElement('canvas'); c.width = 40; c.height = 8; const g = c.getContext('2d'); cells.forEach((h, i) => { g.fillStyle = h; g.fillRect(i * 8, 0, 8, 8) }); const t = new THREE.CanvasTexture(c); t.magFilter = t.minFilter = THREE.NearestFilter; t.generateMipmaps = false; t.colorSpace = THREE.SRGBColorSpace; return t }
let glowMask = null;
function maskTex(cell) { const c = document.createElement('canvas'); c.width = 40; c.height = 8; const g = c.getContext('2d'); g.fillStyle = '#000'; g.fillRect(0, 0, 40, 8); g.fillStyle = '#fff'; g.fillRect(cell * 8, 0, 8, 8); const t = new THREE.CanvasTexture(c); t.magFilter = t.minFilter = THREE.NearestFilter; t.generateMipmaps = false; return t }
export async function loadArmour(files, mounts, ways, glowCell = 3) {
  for (const [n, r] of Object.entries(hero.rest)) { hero.bones[n].quaternion.copy(r.q); hero.bones[n].position.copy(r.p) }
  hero.root.position.set(0, 0, 0); hero.root.rotation.set(0, 0, 0); hero.root.updateMatrixWorld(true);
  const holder = hero.rig.parent; const byObj = {}; for (const [k, v] of Object.entries(mounts)) byObj[v.object || k] = v;
  glowMask = maskTex(glowCell);
  armour.mat = new THREE.MeshStandardMaterial({ roughness: .5, metalness: .35, emissiveMap: glowMask, emissiveIntensity: 1.3 });
  for (const [name, w] of Object.entries(ways)) { armour.tex[name] = paletteTex(w.cells); armour.glow[name] = C(w.glow || w.cells[glowCell]) }
  for (const [fileKey, src] of Object.entries(files)) {
    const fbx = await loadFBX(src);
    holder.add(fbx); fbx.updateMatrixWorld(true); const meshes = []; fbx.traverse(n => { if (n.isMesh) meshes.push(n) });
    for (const m of meshes) {
      const nm = m.name.replace(/^Set_[A-Za-z0-9]+_/, ''); const key = byObj[nm] ? nm : byObj[m.name] ? m.name : Object.keys(byObj).filter(o => m.name.startsWith(o) || o.startsWith(m.name)).sort((a, b) => b.length - a.length)[0];
      const mt = key && byObj[key]; const bone = mt && hero.bones[mt.mount_bone || mt.bone]; if (!bone) { console.log('armour: no mount for', m.name); continue }
      bone.attach(m); m.material = armour.mat; m.frustumCulled = false; m.userData.item = mt.item || fileKey; armour.pieces.push(m)
    }
    holder.remove(fbx);
  }
  armour.ok = true; return armour.pieces.length;
}
export function setArmour(name) {
  armour.cur = name; for (const m of armour.pieces) m.visible = !!name; if (!name) return;
  armour.mat.map = armour.tex[name]; armour.mat.emissive.copy(armour.glow[name]); armour.mat.needsUpdate = true;
}
// set sparkle: twinkling stars on the armour's pieces and a slow ring of motes (the "extra FX" Orel asked for)
function setSparkle(t, way) {
  if (!armour.cur || !armour.pieces.length) return; const g = armour.glow[armour.cur]; const r = rng(17);
  for (let i = 0; i < 14; i++) { const m = armour.pieces[Math.floor(r() * armour.pieces.length)]; const ph = r() * 7, sp = .6 + r() * .8; const k = ((t * sp + ph) % 1.6) / 1.6; if (k > 1) continue;
    const bb = m.geometry.boundingBox || (m.geometry.computeBoundingBox(), m.geometry.boundingBox); const lp = V(lerp(bb.min.x, bb.max.x, r()), lerp(bb.min.y, bb.max.y, r()), lerp(bb.min.z, bb.max.z, r())); const p = lp.applyMatrix4(m.matrixWorld);
    P.star.add(p, .55 * Math.sin(Math.PI * k), i % 3 ? g : C('#ffffff'), .9, Math.min(15, Math.floor(k * 16)), 0); partCount++ }
  const c = hero.root.position.clone();
  for (let i = 0; i < 10; i++) { const an = t * .7 + i / 10 * TAU, y = 1 + ((t * .35 + i * .37) % 1) * 4.2; P.glow.add(c.clone().add(V(Math.cos(an) * 1.6, y, Math.sin(an) * 1.6)), .35, g, .55 * Math.sin(Math.PI * ((t * .35 + i * .37) % 1))); partCount++ }
}
// idle showcase: combat stance, slow orbit; `st` picks the weapon aura style
export function renderIdle(st, t, ctx2d, orbit = 0, dist = 11.5) {
  if (!hero.ok) return 0; resetFrame();
  poseHero(CLS.idlePose(t)); CLS.aura(t, st, API); setSparkle(t); post.time = t;
  const an = orbit + Math.PI * .12; cam.fov = 38; cam.updateProjectionMatrix();
  cam.position.set(Math.sin(an) * dist, 3.9, Math.cos(an) * dist); cam.lookAt(0, 2.6, 0); cam.updateMatrixWorld(true);
  flushFrame(); composer.render(); const c = ctx2d.canvas; ctx2d.drawImage(renderer.domElement, 0, 0, c.width, c.height); return partCount;
}
const API = { THREE, scene, pool, V, C, TAU, clamp, lerp, eo, ei, eio, sm, win, kf, rng, get PAL() { return PAL }, P, post, burst, ring, trail, beam, sphere, pillar, decal, rock, rockBurst, slab, thorn, chain, afterimage, darkCore, crunch, arrowAt, setArrowModel, enemy, enemies, poseHero, hand, heroFwd, heroRight, placeWeapon, wpt, renderer, composer, bloom, CC, hero, boneW, screenOf, cam, addParts: n => { partCount += n } };
export async function init(cls) { await loadAssets(cls); if (cls.preload) await cls.preload(THREE); cls.setup(API); setWay(cls.defaultWay); return API }
// rank tiers preview: one look for the worn set (palette cells, glow colour and strength, finish, which items show)
const lookTex = {};
export function armourLook(o) { if (!armour.ok) return; const key = o.cells.join(','); lookTex[key] = lookTex[key] || paletteTex(o.cells);
  armour.mat.map = lookTex[key]; armour.mat.emissive.set(o.glow); armour.mat.emissiveIntensity = o.intensity; armour.mat.metalness = o.metal ?? .35; armour.mat.roughness = o.rough ?? .5; armour.mat.needsUpdate = true;
  for (const m of armour.pieces) m.visible = !o.items || o.items.includes(m.userData.item); armour.cur = 'look'; armour.glow.look = C(o.glow) }
export function renderTier(t, ctx2d, orbit, fx, dist = 11.5) {
  if (!hero.ok) return 0; resetFrame(); poseHero(CLS.idlePose(t)); fx(t, API); post.time = t;
  const an = orbit + Math.PI * .12; cam.fov = 38; cam.updateProjectionMatrix(); cam.position.set(Math.sin(an) * dist, 3.9, Math.cos(an) * dist); cam.lookAt(0, 2.6, 0); cam.updateMatrixWorld(true);
  flushFrame(); composer.render(); const c = ctx2d.canvas; ctx2d.drawImage(renderer.domElement, 0, 0, c.width, c.height); return partCount }
export { API, armour, setSparkle };
