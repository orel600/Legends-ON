// Tank FX 3D preview. Every layer maps to a Roblox system:
// PART = ParticleEmitter (Emit bursts), FLIP = flipbook sheet on the emitter, TRAIL/BEAM = Trail/Beam,
// MESH = MeshPart + TweenService, POST = ColorCorrection/Bloom/Blur on the client, LIGHT = one PointLight.
import * as THREE from 'three';
import { FBXLoader } from 'three/addons/loaders/FBXLoader.js';
import { OBJLoader } from 'three/addons/loaders/OBJLoader.js';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';

const A = window.TANK_ASSETS; // urls (data: or relative)
const TAU = Math.PI * 2, V = (x, y, z) => new THREE.Vector3(x, y, z);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const lerp = (a, b, k) => a + (b - a) * k;
const eo = k => 1 - Math.pow(1 - k, 3), ei = k => k * k * k, eio = k => k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2;
const sm = (a, b, x) => { const k = clamp((x - a) / (b - a)); return k * k * (3 - 2 * k) };
const win = (t, a, b) => t >= a && t < b;
function kf(t, K) { if (t <= K[0][0]) return K[0][1]; for (let i = 1; i < K.length; i++) { const [t1, v1, e] = K[i]; if (t <= t1) { const [t0, v0] = K[i - 1]; const k = (t - t0) / (t1 - t0); return lerp(v0, v1, (e || eio)(k)) } } return K[K.length - 1][1] }
function rng(seed) { let s = (seed * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296 } }
const C = h => new THREE.Color(h);
const PAL = {
  A: { main: C('#ff2a10'), hot: C('#ff4a26'), core: C('#ffb09a'), dark: C('#120604'), acc: C('#ff1a2e'), smoke: C('#070304'), tint: C('#ff5a30') },
  B: { main: C('#8a2bff'), hot: C('#c06bff'), core: C('#efe0ff'), dark: C('#05010a'), acc: C('#4a1bff'), smoke: C('#050208'), tint: C('#7a3bff') },
  C: { main: C('#ff1a2e'), hot: C('#ffffff'), core: C('#ffffff'), dark: C('#140205'), acc: C('#ff6b7a'), smoke: C('#070204'), tint: C('#ff2040') },
};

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
  uniforms: { tDiffuse: { value: null }, ca: { value: 0 }, wob: { value: 0 }, time: { value: 0 }, sat: { value: 1 }, con: { value: 1 }, bri: { value: 0 }, tint: { value: C('#ffffff') }, tintAmt: { value: 0 }, blur: { value: 0 }, ctr: { value: new THREE.Vector2(.5, .5) }, vig: { value: .55 } },
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform sampler2D tDiffuse;uniform float sat,con,bri,tintAmt,blur,vig,ca,wob,time;uniform vec3 tint;uniform vec2 ctr;varying vec2 vUv;
  void main(){vec2 uv=vUv;vec2 dd=uv-ctr;float rr=length(dd);uv+=normalize(dd+1e-5)*wob*sin(rr*60.-time*40.)*exp(-rr*4.)*.012;vec2 d=(ctr-uv);vec4 c=vec4(0.);float w=0.;for(int i=0;i<8;i++){float k=float(i)/7.;float ww=1.-k*.6;c+=texture2D(tDiffuse,uv+d*k*blur)*ww;w+=ww;}c/=w;
  if(ca>0.){vec2 o=dd*ca*.04;c.r=mix(c.r,texture2D(tDiffuse,uv+o).r,.8);c.b=mix(c.b,texture2D(tDiffuse,uv-o).b,.8);}
  vec3 col=c.rgb;float l=dot(col,vec3(.299,.587,.114));col=mix(vec3(l),col,sat);col=(col-.5)*con+.5+bri;col=mix(col,col*tint*1.6,tintAmt);
  float r=length(vUv-.5);col*=1.-vig*smoothstep(.35,.85,r);gl_FragColor=vec4(max(col,0.),1.);}`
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
for (const n of ['smoke', 'flash', 'ember', 'wisp', 'runes', 'crack', 'runecircle', 'glow']) { TEX[n] = TL.load(A[n]); }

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
  fragmentShader: 'uniform vec3 col;uniform float a,w;varying vec2 vUv;void main(){float r=length(vUv-.5)*2.;float e=exp(-pow((r-.92)/w,2.))+.25*smoothstep(.2,.92,r)*step(r,.92);gl_FragColor=vec4(col*e*a,1.);}' });
const RING = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), ringMat()); m.renderOrder = 3; return m }, 10);
function ringG(pos, radius, col, a, w = .12, normal) { const m = RING.get(); m.position.copy(pos); m.scale.setScalar(Math.max(radius, .01)); m.material.uniforms.col.value.copy(col); m.material.uniforms.a.value = a; m.material.uniforms.w.value = w; if (normal) m.lookAt(pos.clone().add(normal)); else m.rotation.set(-Math.PI / 2, 0, 0); }
const decalMat = tex => new THREE.ShaderMaterial({ uniforms: { map: { value: tex }, col: { value: C('#fff') }, a: { value: 1 }, reveal: { value: 1 }, rot: { value: 0 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform sampler2D map;uniform vec3 col;uniform float a,reveal,rot;varying vec2 vUv;void main(){vec2 p=vUv-.5;float c=cos(rot),s=sin(rot);p=vec2(p.x*c-p.y*s,p.x*s+p.y*c);float r=length(p)*2.;float m=texture2D(map,p+.5).r;float rv=smoothstep(reveal,reveal-.08,r);if(abs(p.x)>.5||abs(p.y)>.5)m=0.;gl_FragColor=vec4(col*m*a*rv,1.);}' });
const DECAL = { crack: pool(() => new THREE.Mesh(new THREE.PlaneGeometry(2, 2), decalMat(TEX.crack)), 8), runecircle: pool(() => new THREE.Mesh(new THREE.PlaneGeometry(2, 2), decalMat(TEX.runecircle)), 8) };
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
const SPH = pool(() => { const m = new THREE.Mesh(new THREE.SphereGeometry(1, 32, 20), sphMat()); m.renderOrder = 2; return m }, 14);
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
const TRAIL = pool(() => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(TSEG * 2 * 3), 3)); const k = new Float32Array(TSEG * 2), s = new Float32Array(TSEG * 2); for (let i = 0; i < TSEG; i++) { k[i * 2] = k[i * 2 + 1] = i / (TSEG - 1); s[i * 2] = 0; s[i * 2 + 1] = 1 } g.setAttribute('aK', new THREE.BufferAttribute(k, 1)); g.setAttribute('aS', new THREE.BufferAttribute(s, 1)); const idx = []; for (let i = 0; i < TSEG - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2) } g.setIndex(idx); const m = new THREE.Mesh(g, trailMat()); m.frustumCulled = false; m.renderOrder = 6; return m }, 8);
// trail from a sampler fn(time)->{a:Vector3,b:Vector3} over [t-len, t]
function trailG(t, len, sampler, col, col2, a) { if (a <= .01) return; const m = TRAIL.get(); const pa = m.geometry.attributes.position.array; for (let i = 0; i < TSEG; i++) { const tt = t - len * i / (TSEG - 1); const s = sampler(tt); pa.set([s.a.x, s.a.y, s.a.z], i * 6); pa.set([s.b.x, s.b.y, s.b.z], i * 6 + 3) } m.geometry.attributes.position.needsUpdate = true; m.material.uniforms.col.value.copy(col); m.material.uniforms.col2.value.copy(col2); m.material.uniforms.a.value = a ; return m }
const beamMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, a: { value: 1 }, t: { value: 0 }, wob: { value: 0 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 col;uniform float a,t,wob;varying vec2 vUv;void main(){float y=vUv.y-.5+wob*.25*sin(vUv.x*40.-t*30.)*sin(vUv.x*3.14);float e=exp(-y*y*28.)+exp(-y*y*400.)*.8;float flick=.85+.15*sin(vUv.x*60.-t*50.);gl_FragColor=vec4(col*e*a*flick,1.);}' });
const BEAM = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), beamMat()); m.renderOrder = 6; return m }, 6);
function beamG(p0, p1, w, col, a, t, wob = 0) { const m = BEAM.get(); const mid = p0.clone().add(p1).multiplyScalar(.5); const d = p1.clone().sub(p0); const L = d.length(); m.position.copy(mid); const x = d.clone().normalize(); const toCam = cam.position.clone().sub(mid).normalize(); const z = toCam.clone().sub(x.clone().multiplyScalar(toCam.dot(x))).normalize(); const y = z.clone().cross(x); m.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z)); m.scale.set(L, w, 1); const u = m.material.uniforms; u.col.value.copy(col); u.a.value = a; u.t.value = t; u.wob.value = wob }
// chain links between two points (the real weapon's chain, extended for the hook)
const LINKS = new THREE.InstancedMesh(new THREE.TorusGeometry(.13, .045, 5, 8), new THREE.MeshStandardMaterial({ color: 0x2a2a30, metalness: .85, roughness: .35, emissive: 0x000000 }), 90); LINKS.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(LINKS); let linkN = 0;
function chain(p0, p1, sag, t) { const d = p1.clone().sub(p0), L = d.length(); const n = Math.max(3, Math.min(60, Math.round(L / .2))); const dir = d.clone().normalize(); for (let i = 0; i <= n && linkN < 90; i++) { const k = i / n; const p = p0.clone().addScaledVector(d, k); p.y -= sag * 4 * k * (1 - k); _q.setFromUnitVectors(V(0, 0, 1), dir); const tw = new THREE.Quaternion().setFromAxisAngle(dir, (i % 2) * Math.PI / 2); _q.premultiply(tw); _m.compose(p, _q, V(1, 1, 1)); LINKS.setMatrixAt(linkN++, _m) } }

/* ---------------- characters ---------------- */
const tank = { root: new THREE.Group(), rig: null, bones: {}, rest: {}, rods: [], ok: false };
scene.add(tank.root);
const rodMats = { M_TankBlack: new THREE.MeshStandardMaterial({ color: 0x0c0b10, metalness: .6, roughness: .35 }), M_TankIron: new THREE.MeshStandardMaterial({ color: 0x3a3a44, metalness: .9, roughness: .3 }), M_TankPurple: new THREE.MeshStandardMaterial({ color: 0x5a2ea8, metalness: .3, roughness: .4, emissive: 0x2a0a60, emissiveIntensity: .6 }) };
const ballGlow = []; // per rod, emissive driven by style
let TANKH = 5.75;
async function loadAssets() {
  const [rig, rod, bodyTex] = await Promise.all([new FBXLoader().loadAsync(A.rig), new OBJLoader().loadAsync(A.rod), TL.loadAsync(A.body)]);
  bodyTex.colorSpace = THREE.SRGBColorSpace;
  rig.traverse(n => { if (n.isMesh) { if (/_Att$/.test(n.name)) n.visible = false; else { n.material = new THREE.MeshStandardMaterial({ map: bodyTex, roughness: .75, metalness: .1 }); n.frustumCulled = false } } if (n.isBone) tank.bones[n.name] = n });
  const holder = new THREE.Group(); holder.add(rig); tank.root.add(holder); tank.rig = rig;
  rig.updateMatrixWorld(true);
  const W = n => tank.bones[n].getWorldPosition(V(0, 0, 0));
  const right = W('RightUpperArm').sub(W('LeftUpperArm')).normalize(); const up = V(0, 1, 0); const fwd = up.clone().cross(right).normalize();
  // face +Z: right should end at -X
  holder.rotation.y = Math.atan2(fwd.x, fwd.z) * -1; holder.updateMatrixWorld(true);
  const bb = new THREE.Box3().setFromObject(rig); holder.position.y = -bb.min.y; TANKH = bb.max.y - bb.min.y; holder.updateMatrixWorld(true);
  for (const [n, b] of Object.entries(tank.bones)) tank.rest[n] = { q: b.quaternion.clone(), p: b.position.clone() };
  // rods: OBJ, grip at y~0.2, ball ~1.0
  for (let s = 0; s < 2; s++) {
    const g = rod.clone(true); g.traverse(n => { if (n.isMesh) { n.material = Array.isArray(n.material) ? n.material.map(m => rodMats[m.name] || rodMats.M_TankIron) : (rodMats[n.material.name] || rodMats.M_TankIron) } });
    g.scale.set(2.6, 2.1, 2.6); const grp = new THREE.Group(); g.position.y = -.25 * 2.1; grp.add(g); scene.add(grp); tank.rods.push(grp);
  }
  tank.ok = true;
}
// enemy: a stone brute built from parts (stand-in for the stage 1 mobs)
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
const enemies = [makeEnemy(), makeEnemy()];
function enemy(i, p, yaw = 0, tilt = 0, roll = 0, sc = 1) { const e = enemies[i]; e.visible = true; e.position.copy(p); e.rotation.set(tilt, yaw, roll, 'YXZ'); e.scale.setScalar(sc) }

/* ---------------- tank posing (procedural, aims bones in the tank's own frame) ---------------- */
// tank frame: forward +Z, up +Y, right -X. side s: +1 right, -1 left
const _v = new THREE.Vector3(), _w = new THREE.Vector3(), _qa = new THREE.Quaternion(), _qb = new THREE.Quaternion();
function armDir(s, pitch, spread, yaw = 0) { // pitch 0 = down, pi/2 = forward, pi = up; spread = out to the side
  const d = V(0, -Math.cos(pitch), Math.sin(pitch)); const sv = V(-s, 0, 0); d.multiplyScalar(Math.cos(spread)).addScaledVector(sv, Math.sin(spread)); d.applyAxisAngle(V(0, 1, 0), yaw); return d.normalize()
}
function aim(name, child, dirLocal) {
  const b = tank.bones[name], c = tank.bones[child]; if (!b || !c) return;
  b.updateMatrixWorld(true); const bp = b.getWorldPosition(_v), cp = c.getWorldPosition(_w); const cur = cp.sub(bp).normalize();
  const tgt = dirLocal.clone().applyQuaternion(tank.root.quaternion).normalize();
  _qa.setFromUnitVectors(cur, tgt); b.getWorldQuaternion(_qb); _qb.premultiply(_qa);
  const pq = b.parent.getWorldQuaternion(new THREE.Quaternion()).invert(); b.quaternion.copy(pq.multiply(_qb)); b.updateMatrixWorld(true);
}
function twist(name, axisLocal, ang) { const b = tank.bones[name]; if (!b) return; const ax = axisLocal.clone().applyQuaternion(tank.root.quaternion); const wq = b.getWorldQuaternion(new THREE.Quaternion()); wq.premultiply(new THREE.Quaternion().setFromAxisAngle(ax, ang)); const pq = b.parent.getWorldQuaternion(new THREE.Quaternion()).invert(); b.quaternion.copy(pq.multiply(wq)); b.updateMatrixWorld(true) }
const D = { pos: V(0, 0, 0), yaw: 0, crouch: 0, lean: 0, twist: 0, R: [.2, .12, .35, .1], L: [.2, .12, .35, .1], rodR: .9, rodL: .9, kneeR: 0, kneeL: 0, spinRoll: 0 };
// pose: {pos, yaw, crouch, lean, twist, R:[p1,s1,p2,s2], L:[...], rodR, rodL (wrist bend toward forward), lift: leg raise}
function poseTank(o) {
  if (!tank.ok) return; o = Object.assign({}, D, o);
  for (const [n, r] of Object.entries(tank.rest)) { tank.bones[n].quaternion.copy(r.q); tank.bones[n].position.copy(r.p) }
  tank.root.position.copy(o.pos); tank.root.rotation.set(0, o.yaw, o.spinRoll || 0); tank.root.updateMatrixWorld(true);
  const lt = tank.bones.LowerTorso; const dropY = -o.crouch * TANKH * .13; tank.root.position.y += dropY; tank.root.updateMatrixWorld(true);
  aim('UpperTorso', 'Head', V(0, 1, Math.sin(o.lean) * 1.2).normalize());
  if (o.twist) twist('UpperTorso', V(0, 1, 0), o.twist);
  // legs: bend so feet stay near ground
  for (const [s, U, L2, F, lift] of [[1, 'RightUpperLeg', 'RightLowerLeg', 'RightFoot', o.liftR || 0], [-1, 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', o.liftL || 0]]) {
    const c = clamp(o.crouch + lift * 1.2, 0, 1.6), w = .12 + o.crouch * .12;
    aim(U, L2, V(-s * w, -1, .25 + c * .9).normalize()); aim(L2, F, V(-s * .05, -1, -.15 - c * .55 + lift * .8).normalize());
  }
  for (const [s, U, Lo, H, k] of [[1, 'RightUpperArm', 'RightLowerArm', 'RightHand', o.R], [-1, 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', o.L]]) {
    aim(U, Lo, armDir(s, k[0], k[1], (k[4] || 0) * -s + o.twist)); aim(Lo, H, armDir(s, k[2], k[3], (k[5] || 0) * -s + o.twist));
  }
  tank.root.updateMatrixWorld(true);
  // rods follow the hands; the rod points along the forearm, bent by the wrist toward the swing direction
  for (const [i, Lo, H, wb, s, fix] of [[0, 'RightLowerArm', 'RightHand', o.rodR, 1, o.rodDirR], [1, 'LeftLowerArm', 'LeftHand', o.rodL, -1, o.rodDirL]]) {
    const hp = tank.bones[H].getWorldPosition(V()), lp = tank.bones[Lo].getWorldPosition(V()); const fa = hp.clone().sub(lp).normalize();
    const fwd = V(0, 0, 1).applyQuaternion(tank.root.quaternion); const perp = fwd.clone().sub(fa.clone().multiplyScalar(fwd.dot(fa))); if (perp.lengthSq() < 1e-4) perp.set(0, 1, 0); perp.normalize();
    let dir = fa.clone().multiplyScalar(Math.cos(wb)).addScaledVector(perp, Math.sin(wb)).normalize();
    if (fix && fix[3] > 0) dir.lerp(V(fix[0], fix[1], fix[2]).applyQuaternion(tank.root.quaternion).normalize(), fix[3]).normalize();
    const grip = hp.clone().addScaledVector(fa, .35); const rod = tank.rods[i]; rod.position.copy(grip); rod.quaternion.setFromUnitVectors(V(0, 1, 0), dir); rod.updateMatrixWorld(true);
  }
}
// world-space head (ball) and pommel of rod i
const ballPos = i => V(0, 1.0 * 2.1 - .25 * 2.1, 0).applyMatrix4(tank.rods[i].matrixWorld);
const tipPos = i => V(0, 1.45 * 2.1 - .25 * 2.1, 0).applyMatrix4(tank.rods[i].matrixWorld);
const pommelPos = i => V(0, -.2 * 2.1 - .25 * 2.1, 0).applyMatrix4(tank.rods[i].matrixWorld);
function boneW(n) { return tank.bones[n] ? tank.bones[n].getWorldPosition(V()) : V() }

/* ---------------- frame state ---------------- */
const post = { ca: 0, wob: 0, time: 0, sat: 1, con: 1, bri: 0, tint: C('#fff'), tintAmt: 0, blur: 0, ctr: new THREE.Vector2(.5, .5), bloom: .9, shake: 0, light: 0, lightCol: C('#fff'), lightPos: V(0, 2, 0) };
function resetFrame() {
  for (const p of pools) { p.i = 0; for (const m of p.arr) m.visible = false } for (const m of SPH.arr) m.renderOrder = 2;
  for (const k in P) P[k].reset(); rockN = slabN = thornN = linkN = 0; partCount = 0;
  for (const e of enemies) e.visible = false;
  Object.assign(post, { ca: 0, wob: 0, sat: 1, con: 1, bri: 0, tintAmt: 0, blur: 0, bloom: .9, shake: 0, light: 0 }); post.ctr.set(.5, .5);
  for (const m of Object.values(rodMats)) m.emissiveIntensity = m === rodMats.M_TankPurple ? .6 : 0;
  rodMats.M_TankPurple.emissive.set(0x2a0a60); rodMats.M_TankIron.emissive.set(0); rodMats.M_TankBlack.emissive.set(0); LINKS.material.emissive.set(0);
}
function flushFrame() {
  for (const k in P) P[k].flush(); ROCKS.count = rockN; ROCKS.instanceMatrix.needsUpdate = true; SLABS.count = slabN; SLABS.instanceMatrix.needsUpdate = true; THORNS.count = thornN; THORNS.instanceMatrix.needsUpdate = true; LINKS.count = linkN; LINKS.instanceMatrix.needsUpdate = true;
  const u = CC.uniforms; u.ca.value = post.ca; u.wob.value = post.wob; u.time.value = post.time; u.sat.value = post.sat; u.con.value = post.con; u.bri.value = post.bri; u.tint.value.copy(post.tint); u.tintAmt.value = post.tintAmt; u.blur.value = post.blur; u.ctr.value.copy(post.ctr); bloom.strength = post.bloom;
  fxLight.intensity = post.light; fxLight.color.copy(post.lightCol); fxLight.position.copy(post.lightPos);
}
function screenOf(p) { const v = p.clone().project(cam); return new THREE.Vector2(v.x * .5 + .5, v.y * .5 + .5) }
// heat the weapon (style signature on the rods themselves)
function heatRods(st, k) { if (k <= 0) return; const pl = PAL[st]; if (st === 'A') { rodMats.M_TankIron.emissive.copy(pl.main); rodMats.M_TankIron.emissiveIntensity = k * 1.6; rodMats.M_TankPurple.emissive.copy(pl.hot); rodMats.M_TankPurple.emissiveIntensity = .6 + k * 2 } else if (st === 'B') { rodMats.M_TankPurple.emissive.copy(pl.hot); rodMats.M_TankPurple.emissiveIntensity = .6 + k * 3 } else { rodMats.M_TankPurple.emissive.copy(pl.main); rodMats.M_TankPurple.emissiveIntensity = .6 + k * 2.5; rodMats.M_TankIron.emissive.set(0xffffff); rodMats.M_TankIron.emissiveIntensity = k * .25 } }

/* ---------------- shared impact recipe (flash + burst + mesh + decal + post + light) ---------------- */
function impact(t, t0, pos, st, pw = 1, seed = 1, opt = {}) {
  const pl = PAL[st], age = t - t0, R = (opt.radius || 4) * pw, pn = Math.min(pw, 1), ka = st === 'C' ? .55 : 1;
  // B: implosion before the hit
  if (st === 'B' && age > -.32 && age < 0) { const k = (age + .32) / .32; ring(pos.clone().setY(pos.y + .05), lerp(R * .9, .2, eo(k)), pl.hot, .9 * k, .1); burst(t, t0 - .32, { n: Math.round(14 * pn), seed: seed + 3, pos, inward: R * .9, speed: 0, life: .34, s0: 1.4 * pw, s1: .3, col: pl.hot, kind: 'wisp', frames: 1, a: .9, fadeAt: .9, delay: .02 }); post.blur = Math.max(post.blur, .03 * k); post.ctr.copy(screenOf(pos)); post.sat = Math.min(post.sat, 1 - .5 * k) }
  if (age < 0) return;
  const fl = Math.exp(-age * 9);
  // flash (flipbook) + light
  burst(t, t0, { n: 1, seed: seed, pos: pos.clone().setY(pos.y + .4), speed: 0, life: .32, s0: 1.8 * pw, s1: 2.8 * pw, col: st === 'C' ? pl.acc : pl.main, kind: 'flash', frames: 1, a: .55, fadeAt: .5 });
  post.light = Math.max(post.light, 28 * pw * fl); post.lightCol.copy(st === 'C' ? pl.core : pl.hot); post.lightPos.copy(pos).setY(pos.y + 1.2);
  post.shake = Math.max(post.shake, .5 * pw * Math.exp(-age * 7)); post.bloom = Math.max(post.bloom, .9 + .45 * pw * fl);
  // shockwave rings (MESH + Tween)
  const k1 = clamp(age / .45); if (k1 < 1) ring(pos.clone().setY(.06), lerp(.5, R, eo(k1)), st === 'C' ? pl.acc : pl.main, 1.4 * ka * (1 - k1), .1);
  const k2 = clamp((age - .06) / .7); if (k2 > 0 && k2 < 1) ring(pos.clone().setY(.08), lerp(.3, R * 1.25, eo(k2)), pl.main, .8 * ka * (1 - k2), .2);
  // extra layers: ground glow, flare, vertical shell, spark streaks, dust ring, distortion
  { const gk = clamp(age / 1.2); if (gk < 1) P.glow.add(pos.clone().setY(.15), R * 2.2 * (.6 + .4 * eo(gk)), pl.main, .16 * ka * (1 - gk)), partCount++;
    const fk = clamp(age / .35); if (fk < 1) { beam(pos.clone().add(V(-R * 1.1 * eo(fk), 1, 0)), pos.clone().add(V(R * 1.1 * eo(fk), 1, 0)), .9 * pw, st === 'A' ? pl.core : pl.hot, .9 * (1 - fk), t); beam(pos.clone().add(V(0, .2, 0)), pos.clone().add(V(0, 1 + 6 * pw * eo(fk), 0)), .7 * pw, pl.main, .9 * (1 - fk), t) }
    const sk = clamp((age - .02) / .35); if (sk > 0 && sk < 1) sphere(pos.clone().setY(.4), lerp(.6, R * .55, eo(sk)), pl.main, .9 * ka * (1 - sk), 0, 0, t, .45);
    burst(t, t0, { n: Math.round(8 * pn), seed: seed + 21, pos: pos.clone().setY(.6), speed: 14 * pw, spread: .95, hemi: true, drag: 3, grav: -6, life: .35, s0: .2, s1: .05, col: pl.core, col2: pl.hot, kind: 'ember', a: 1.6, stretch: 5 });
    const dk = clamp(age / .8); if (dk < 1) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU + seed; const rr = lerp(.6, R * 1.1, eo(dk)); P.smoke.add(pos.clone().add(V(Math.cos(an) * rr, .35 + .3 * dk, Math.sin(an) * rr)), (1 + 1.6 * dk) * pw, pl.smoke, .55 * (1 - dk), Math.min(15, Math.floor(dk * 16)), an); partCount++ }
    post.ca = Math.max(post.ca, .45 * fl); post.wob = Math.max(post.wob, .7 * Math.exp(-age * 5) * (age < .6 ? 1 : 0)); post.ctr.copy(screenOf(pos)) }
  burst(t, t0, { n: Math.round(10 * pn), seed: seed + 61, pos: pos.clone().setY(.7), speed: 10 * pw, spread: .9, hemi: true, drag: 5, grav: .5, life: .6, s0: .9 * pw, s1: 2.2 * pw, col: C('#030104'), kind: 'smoke', frames: 1, a: 1, fadeAt: .45 });
  darkCore(t, t0, pos.clone().setY(pos.y + .9), st, 1.6 * pw, .5); darkCore(t, t0 + .04, pos.clone().setY(.15), st, 2.4 * pw, .7);
  // CRUNCH: fast white snap sparks, flying shards, a crack that stays, embers that keep rising
  burst(t, t0, { n: Math.round(10 * pn), seed: seed + 51, pos: pos.clone().setY(.5), speed: 24 * pw, spread: 1, hemi: true, drag: 6, grav: -4, life: .16, s0: .16, s1: .04, col: C('#ffffff'), col2: pl.core, kind: 'ember', a: 2, stretch: 7 });
  rockBurst(t, t0, { n: Math.round(8 * pn), seed: seed + 53, pos, speed: 7 * pw, up: 5 * pw, size: .14 * pw + .06, life: 1.1 });
  if (age < .06) post.con = Math.max(post.con, 1 + .4 * (1 - age / .06))
  decal(st === 'C' ? 'runecircle' : 'crack', pos.clone(), R * (st === 'C' ? .55 : .75), st === 'B' ? pl.hot : pl.main, (st === 'C' ? .35 : .55) * sm(.25, .6, age) * (.75 + .25 * Math.sin(age * 3 + seed)), 1, seed * 1.7);
  burst(t, t0 + .3, { n: Math.round(6 * pn), seed: seed + 57, pos: pos.clone().setY(.2), dir: V(0, 1, 0), spread: .7, speed: 1.1, grav: 1.4, drag: .6, life: 2.2, s0: .16, s1: .05, col: st === 'C' ? pl.core : pl.hot, col2: pl.main, kind: st === 'C' ? 'rune' : 'ember', a: 1.1, delay: .9 });
  burst(t, t0 + .35, { n: Math.round(4 * pn), seed: seed + 59, pos: pos.clone().setY(.2), dir: V(0, 1, 0), spread: .4, speed: .7, grav: .9, drag: .4, life: 2.4, s0: 1, s1: 2.6, col: pl.smoke, kind: 'smoke', frames: 1, a: .45, fadeIn: 1, fadeAt: .3 });
  // dust/smoke flipbook
  burst(t, t0, { n: Math.round(8 * pn), seed: seed + 7, pos: pos.clone().setY(.4), speed: 3.5 * pw, spread: .9, hemi: true, drag: 3, grav: .8, life: 1.3, s0: 1.4 * pw, s1: 3.2 * pw, col: pl.smoke, kind: 'smoke', frames: 1, a: .75, fadeAt: .3 });
  if (st === 'A') {
    decal('crack', pos.clone(), R * .85, pl.main, 1.6 * (1 - sm(.9, 2.2, age)), clamp(age / .18) * 1.05, seed);
    burst(t, t0, { n: Math.round(18 * pn), seed: seed + 11, pos: pos.clone().setY(.5), speed: 9 * pw, spread: .7, hemi: true, grav: -14, life: .9, s0: .35, s1: .1, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.4, stretch: 2.5 });
    rockBurst(t, t0, { n: Math.round(9 * pn), seed: seed + 13, pos, speed: 3.5 * pw, up: 9 * pw, size: .32 * pw + .1, life: 1.6, glow: pl.main });
    post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .2 * fl); post.con = 1 + .15 * fl;
    burst(t, t0 + .15, { n: Math.round(8 * pn), seed: seed + 31, pos: pos.clone().setY(.3), dir: V(0, 1, 0), spread: .5, speed: 1.6, grav: 1.2, drag: .5, life: 1.6, s0: .9, s1: 2.2, col: C('#2a0e08'), kind: 'smoke', frames: 1, a: .6, fadeIn: 1, fadeAt: .4 });
    burst(t, t0 + .1, { n: Math.round(6 * pn), seed: seed + 33, pos: pos.clone().setY(.2), speed: 2.5, spread: .8, hemi: true, grav: 2.5, drag: 1, life: 1.8, s0: .22, s1: .08, col: pl.hot, col2: pl.main, kind: 'ember', a: 1.3, delay: .6 });
  } else if (st === 'B') {
    const k = clamp(age / .5); if (k < 1) sphere(pos.clone().setY(.2), lerp(.4, R * .7, eo(k)), pl.main, (1 - k) * 1.2, .55 * (1 - k), 0, t, .6);
    const kc = clamp(age / .25); if (kc < 1) sphere(pos.clone().setY(1), lerp(.8, .1, kc) * pw, pl.dark, 1, 1, 0, t);
    burst(t, t0, { n: Math.round(16 * pn), seed: seed + 11, pos: pos.clone().setY(.6), speed: 7 * pw, spread: 1, hemi: true, drag: 2.5, life: .9, s0: 1.2, s1: .4, col: pl.hot, col2: pl.main, kind: 'wisp', frames: 1, a: 1, spin: 4 });
    rockBurst(t, t0, { n: Math.round(10 * pn), seed: seed + 13, pos, speed: 4 * pw, up: 6 * pw, size: .3 * pw + .1, life: 2, float: 1.1, glow: pl.main });
    if (age < .7) { const r2 = rng(seed + 41); for (let i = 0; i < 4; i++) { const an = r2() * TAU, d = R * (.4 + .5 * r2()); beam(pos.clone().setY(1), pos.clone().add(V(Math.cos(an) * d, .4 + r2() * 1.5, Math.sin(an) * d)), .45, pl.hot, (1 - age / .7) * (Math.sin(age * 60 + i * 2) > -.3 ? 1 : .2), t + i, 1) } }
    const ik = clamp((age - .25) / .6); if (ik > 0 && ik < 1) ring(pos.clone().setY(.1), lerp(R * 1.3, .3, eo(ik)), pl.hot, .9 * (1 - ik) * Math.min(1, ik * 3), .1);
    post.sat = Math.min(post.sat, .45 + .55 * (1 - fl)); post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .3 * fl); post.blur = Math.max(post.blur, .05 * fl); post.ctr.copy(screenOf(pos));
  } else {
    const ks = clamp(age / .2); decal('runecircle', pos.clone(), R * lerp(1.35, .8, eo(ks)), pl.main, (.7 + .8 * (1 - ks)) * (1 - sm(1, 2.2, age)), 1, age * .6 + seed);
    const kp = clamp((age - .05) / .9); if (kp > 0 && kp < 1) { pillar(pos.clone(), .9 * pw, 9 * pw * eo(clamp(kp * 3)), pl.main, (1 - kp) * .65); pillar(pos.clone(), .3 * pw, 12 * pw * eo(clamp(kp * 3)), pl.core, (1 - kp) * .45) }
    burst(t, t0 + .05, { n: Math.round(12 * pn), seed: seed + 11, pos: pos.clone().setY(.4), dir: V(0, 1, 0), spread: .35, speed: 5 * pw, drag: 1.2, life: 1.3, s0: .7, s1: .4, col: pl.core, col2: pl.main, kind: 'rune', a: 1.2, fadeIn: 1 });
    rockBurst(t, t0, { n: Math.round(6 * pn), seed: seed + 13, pos, speed: 3 * pw, up: 7 * pw, size: .25 * pw + .1, life: 1.4 });
    decal('runecircle', pos.clone().setY(.05), R * .5, pl.acc, (.8 + (1 - ks)) * (1 - sm(.8, 1.8, age)), 1, -age * 1.6 - seed);
    if (age < 1.6) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU + age * 2.2; const rr = R * .75; P.rune.add(pos.clone().add(V(Math.cos(an) * rr, .5 + age * 1.6, Math.sin(an) * rr)), .7, i % 2 ? pl.core : pl.main, (1 - age / 1.6) * sm(0, .1, age), i * 2, 0); partCount++ }
    const xk = clamp(age / .3); if (xk < 1) { beam(pos.clone().add(V(-2.5, 3.5, 0)), pos.clone().add(V(2.5, .3, 0)), 1.1, pl.acc, 1.0 * (1 - xk), t); beam(pos.clone().add(V(-2.5, .3, 0)), pos.clone().add(V(2.5, 3.5, 0)), 1.1, pl.main, 1.2 * (1 - xk), t) }
    post.con = Math.max(post.con, 1 + .25 * fl); post.bri = Math.max(post.bri, .05 * fl); post.tint.copy(pl.tint); post.tintAmt = Math.max(post.tintAmt, .2 * fl);
  }
}
// small hit (combo hits, blocks): flash + sparks + ring, no decal
function smallHit(t, t0, pos, st, seed, normal) {
  const pl = PAL[st], age = t - t0; if (age < 0) return; const fl = Math.exp(-age * 12);
  burst(t, t0, { n: 1, seed, pos, speed: 0, life: .2, s0: 1.2, s1: 2.4, col: st === 'B' ? pl.hot : pl.core, kind: 'flash', frames: 1, a: .8 });
  burst(t, t0, { n: 12, seed: seed + 1, pos, dir: normal || V(0, 1, 0), spread: .9, speed: 8, grav: -10, drag: 1.5, life: .45, s0: .25, s1: .08, col: st === 'C' ? pl.core : pl.hot, col2: pl.main, kind: st === 'C' ? 'rune' : 'ember', a: 1.3, stretch: st === 'C' ? 1 : 2.5 });
  const k = clamp(age / .3); if (k < 1) ring(pos, lerp(.2, 1.6, eo(k)), st === 'C' ? pl.core : pl.main, 1.4 * (1 - k), .14, normal || cam.position.clone().sub(pos));
  const k2 = clamp((age - .03) / .4); if (k2 > 0 && k2 < 1) ring(pos, lerp(.3, 2.4, eo(k2)), pl.main, .9 * (1 - k2), .25, normal || cam.position.clone().sub(pos));
  if (age < .18) { const nn = (normal || V(1, 0, 0)).clone().normalize(); const side = V(0, 1, 0).cross(nn).normalize(); beam(pos.clone().addScaledVector(side, -1.8 * (age / .18 + .3)), pos.clone().addScaledVector(side, 1.8 * (age / .18 + .3)), .6, st === 'B' ? pl.hot : pl.core, 1.2 * (1 - age / .18), t) }
  darkCore(t, t0, pos, st, 1.1, .32); burst(t, t0, { n: 5, seed: seed + 63, pos, dir: normal || V(0, 1, 0), spread: .9, speed: 7, drag: 6, life: .4, s0: .5, s1: 1.3, col: C('#030104'), kind: 'smoke', frames: 1, a: 1, fadeAt: .4 });
  burst(t, t0, { n: 6, seed: seed + 9, pos, dir: normal || V(0, 1, 0), spread: 1, speed: 20, drag: 7, life: .12, s0: .12, s1: .03, col: C('#ffffff'), kind: 'ember', a: 2, stretch: 6 });
  rockBurst(t, t0, { n: 4, seed: seed + 11, pos: pos.clone().setY(Math.max(0, pos.y - .4)), speed: 5, up: 4, size: .1, life: .9 });
  if (age < .04) post.con = Math.max(post.con, 1 + .25 * (1 - age / .04));
  burst(t, t0, { n: 3, seed: seed + 5, pos, speed: 1.5, drag: 2, life: .7, s0: .8, s1: 1.8, col: pl.smoke, kind: 'smoke', frames: 1, a: .5 });
  post.ca = Math.max(post.ca, .25 * fl); post.wob = Math.max(post.wob, .3 * fl); post.ctr.copy(screenOf(pos));
  post.light = Math.max(post.light, 12 * fl); post.lightCol.copy(pl.hot); post.lightPos.copy(pos); post.shake = Math.max(post.shake, .12 * fl); post.bloom = Math.max(post.bloom, .9 + .3 * fl);
}
function rodTrails(t, len, st, which, poseAt, a = 1) { const pl = PAL[st]; for (const i of which) { trail(t, len, tt => { poseAt(tt); return { a: ballPos(i), b: tipPos(i) } }, st === 'C' ? pl.core : pl.hot, pl.main, a); trail(t, len * 1.6, tt => { poseAt(tt); const b = ballPos(i), p = pommelPos(i); return { a: p.lerp(b, .45), b: tipPos(i).addScaledVector(tipPos(i).sub(b), .6) } }, pl.main, st === 'B' ? pl.dark : pl.acc, a * .55) } poseAt(t) }
function markAbove(t, p, st, a, seed) { // "exposed" mark
  const pl = PAL[st]; if (a <= 0) return;
  if (st === 'A') { P.flash.add(p, 1.3, pl.main, a * .7, 4); P.ember.add(p, .9, pl.hot, a); partCount += 2 }
  else if (st === 'B') { for (let i = 0; i < 2; i++) ring(p.clone().add(V(0, -.6 + i * .5, 0)), 1.1 + .1 * Math.sin(t * 6 + i), pl.hot, a * .9, .14); }
  else { P.rune.add(p, 1.1, pl.core, a, (seed * 5) % 16, Math.sin(t * 3) * .3); P.glow.add(p, 1.8, pl.main, a * .5); partCount += 2 }
}

/* ---------------- moves ---------------- */
const TK = V(-3.2, 0, 0), EN = V(2.6, 0, 0);
const face = Math.PI / 2; // tank faces +X
const R0 = [.15, .18, .3, .12], L0 = [.15, .18, .3, .12];
function arms(t, KR, KL) { const ev = K => K.map(k => k.length ? kf(t, k) : 0); return { R: ev(KR), L: ev(KL) } }
// contact frames: [time, big]. Drive hit-stop, punch zoom, camera kick and wind-up.
const HITS = { TN1: [[.27, 0], [.64, 0], [1.27, 1]], TN2: [[.69, 0], [1.69, 0]], TN3: [[.53, 1]], TN4: [[1.42, 1]], TN5: [[.55, 0], [2.76, 1]], TN6: [[.42, 1]], TN7: [[.27, 1], [1.55, 0], [2.25, 0]], TN8: [[1.38, 1]] };
// hit-stop: the action freezes on contact (big .1s, small .05s), then catches up over .22s so it ends in sync with the sound
function warp(id, t) { let d = 0; for (const [h, b] of HITS[id]) { const fz = b ? .1 : .05, D = fz * .92, a = t - h - .035; if (a <= 0) continue; if (a < fz) d += a * .92; else if (a < fz + .22) d += D * (1 - (a - fz) / .22) } return t - d }
/* ---------------- black cores wrapped in colour (Orel: "paint it black wrapped in purple/red, that will be the depth") ----
   Every ring, trail and beam gets a dark twin drawn on top of its centre (normal blending), so the colour survives
   only at the edges: a black body with a glowing purple/red rim. Roblox: a second Trail/Beam/mesh with a black
   colour, Transparency 0.05-0.2 and LightEmission 0 inside the coloured one. */
const DKC = 'vec3(.010,.003,.014)';
const ringDarkMat = () => new THREE.ShaderMaterial({ uniforms: { a: { value: 1 }, w: { value: .15 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform float a,w;varying vec2 vUv;void main(){float r=length(vUv-.5)*2.;float e=exp(-pow((r-.915)/(w*.62),2.))+.7*smoothstep(.3,.9,r)*step(r,.9);gl_FragColor=vec4(${DKC},clamp(e*a,0.,.96));}` });
const RINGD = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), ringDarkMat()); m.renderOrder = 3.5; return m }, 10);
const trailDarkMat = () => new THREE.ShaderMaterial({ uniforms: { a: { value: 1 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: 'attribute float aK;attribute float aS;varying float vK,vS;void main(){vK=aK;vS=aS;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform float a;varying float vK,vS;void main(){float edge=1.-abs(vS*2.-1.);float e=smoothstep(.15,.55,edge)*pow(1.-vK,.8);gl_FragColor=vec4(${DKC},clamp(e*a*1.6,0.,.97));}` });
const TRAILD = pool(() => { const m = new THREE.Mesh(TRAIL.arr[0].geometry.clone(), trailDarkMat()); m.frustumCulled = false; m.renderOrder = 6.5; return m }, 8);
const beamDarkMat = () => new THREE.ShaderMaterial({ uniforms: { a: { value: 1 }, t: { value: 0 }, wob: { value: 0 } }, transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform float a,t,wob;varying vec2 vUv;void main(){float y=vUv.y-.5+wob*.25*sin(vUv.x*40.-t*30.)*sin(vUv.x*3.14);float e=exp(-y*y*70.)*smoothstep(0.,.12,vUv.x)*smoothstep(1.,.88,vUv.x);gl_FragColor=vec4(${DKC},clamp(e*a*1.1,0.,.95));}` });
const BEAMD = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), beamDarkMat()); m.renderOrder = 6.5; return m }, 6);
let DARK = 1;
function ring(pos, radius, col, a, w = .12, normal) { ringG(pos, radius, col, a * 1.25, w * 1.35, normal); if (DARK <= 0) return; const m = RINGD.get(), g = RING.arr[Math.min(RING.i - 1, RING.arr.length - 1)]; m.position.copy(g.position); m.quaternion.copy(g.quaternion); m.scale.copy(g.scale); m.position.y += normal ? 0 : .004; m.material.uniforms.a.value = Math.min(1, a) * DARK; m.material.uniforms.w.value = w * 1.35 }
function trail(t, len, sampler, col, col2, a) { const g = trailG(t, len, sampler, col, col2, a * 1.2); if (!g || DARK <= 0) return; const m = TRAILD.get(); m.geometry.attributes.position.array.set(g.geometry.attributes.position.array); m.geometry.attributes.position.needsUpdate = true; m.material.uniforms.a.value = Math.min(1, a) * DARK }
function beam(p0, p1, w, col, a, t, wob = 0) { beamG(p0, p1, w * 1.3, col, a * 1.2, t, wob); if (DARK <= 0) return; const g = BEAM.arr[Math.min(BEAM.i - 1, BEAM.arr.length - 1)], m = BEAMD.get(); m.position.copy(g.position); m.quaternion.copy(g.quaternion); m.scale.copy(g.scale); const u = m.material.uniforms; u.a.value = Math.min(1, a) * DARK; u.t.value = t; u.wob.value = wob }
// a black orb wrapped in a coloured rim at the heart of every hit
function darkCore(t, t0, pos, st, size, life = .45) { const age = t - t0; if (age < 0 || age > life || DARK <= 0) return; const k = age / life; sphere(pos, size * (.35 + .65 * eo(clamp(k * 2.2))), PAL[st].main, (1 - ei(k)) * 1.1, 1, 0, t, .8); SPH.arr[Math.min(SPH.i - 1, SPH.arr.length - 1)].renderOrder = 5.5 }
const MOVES = {
  TN1: { L: 2.7, cam: [V(-1, 4.6, 13.5), V(.2, 2.2, 0)], pose(t) {
    const K = { // right hook .25, left hook .62, overhead double slam 1.25
      R: [[[0, .2], [.13, 1.7], [.27, 1.35, eo], [.45, .5], [.6, .4], [.85, .4], [1.12, 2.9], [1.26, 1.3, eo], [1.95, 1.3], [2.35, .2]], [[0, .2], [.13, .9], [.27, .1, eo], [.5, .2], [1.12, .15], [1.26, .1], [2.35, .2]], [[0, .4], [.13, 2.4], [.27, 1.5, eo], [.5, .5], [1.12, 3.0], [1.26, 1.2, eo], [1.95, 1.2], [2.35, .4]], [[0, .1], [.27, .1]], [], [[0, 0], [.13, .5], [.27, -.4, eo], [.5, 0]]],
      L: [[[0, .2], [.4, .4], [.52, 1.7], [.64, 1.35, eo], [.8, .5], [1.12, 2.9], [1.26, 1.3, eo], [1.95, 1.3], [2.35, .2]], [[0, .2], [.52, .9], [.64, .1, eo], [.9, .2], [1.26, .1], [2.35, .2]], [[0, .4], [.4, .5], [.52, 2.4], [.64, 1.5, eo], [.9, .5], [1.12, 3.0], [1.26, 1.2, eo], [1.95, 1.2], [2.35, .4]], [[0, .1]], [], [[0, 0], [.52, .5], [.64, -.4, eo], [.9, 0]]]
    };
    const a = arms(t, K.R, K.L);
    return { pos: TK.clone().add(V(kf(t, [[0, 0], [.27, .5], [.64, .9], [1.26, 1.5], [2.35, 1.5], [2.6, 0]]), 0, 0)), yaw: face, twist: kf(t, [[0, 0], [.13, .35], [.27, -.3, eo], [.45, 0], [.52, -.35], [.64, .3, eo], [.85, 0]]), crouch: kf(t, [[0, .1], [1.12, 0], [1.26, .85, eo], [1.95, .85], [2.35, .1]]), lean: kf(t, [[0, .05], [1.12, -.25], [1.26, .45, eo], [1.95, .4], [2.35, .05]]), ...a, rodR: kf(t, [[0, .6], [1.12, 1.2], [1.26, .3], [2.35, .6]]), rodL: kf(t, [[0, .6], [1.12, 1.2], [1.26, .3], [2.35, .6]]) }
  }, fx(t, st, pose) {
    const pl = PAL[st]; const ep = EN.clone().add(V(kf(t, [[0, 0], [.25, .3], [.62, .6], [1.25, 1.4, eo], [2.4, 1.4], [2.6, 0]]), 0, 0));
    const fall = kf(t, [[1.25, 0], [1.6, 1.45, eo], [2.3, 1.45], [2.6, 0]]);
    enemy(0, ep, -Math.PI / 2, 0, kf(t, [[0, 0], [.25, -.2, eo], [.45, 0], [.62, .2, eo], [.8, 0]]), 1); enemies[0].rotation.z = 0; enemies[0].rotateX(0); enemies[0].rotation.x = -fall; enemies[0].position.y = fall > 1 ? 0 : 0;
    heatRods(st, .3 + .7 * kf(t, [[1, 0], [1.26, 1], [2.2, 0]]));
    const P_ = tt => poseTank(this.pose(tt));
    if (win(t, .05, .45)) rodTrails(t, .16, st, [0], P_, sm(.05, .15, t) * (1 - sm(.32, .45, t)));
    if (win(t, .42, .85)) rodTrails(t, .16, st, [1], P_, sm(.42, .52, t) * (1 - sm(.7, .85, t)));
    if (win(t, 1.0, 1.6)) rodTrails(t, .2, st, [0, 1], P_, sm(1, 1.12, t) * (1 - sm(1.35, 1.6, t)));
    const hitP = ep.clone().add(V(-.6, 3, 0));
    smallHit(t, .27, hitP.clone().add(V(0, 0, .3)), st, 21, V(-1, .2, 0)); smallHit(t, .64, hitP.clone().add(V(0, 0, -.3)), st, 31, V(-1, .2, 0));
    impact(t, 1.27, ep.clone().add(V(-1.2, 0, 0)), st, 1, 41, { radius: 4.5 });
  }, budget: 'שיא ~38 חלקיקים במכה, 3 טבעות, decal אחד, אור אחד' },
  TN2: { L: 2.8, cam: [V(2, 4.2, 12.5), V(-.4, 2.6, 0)], pose(t) {
    const g = kf(t, [[0, 0], [.18, 1, eo]]); const hit = t2 => Math.exp(-Math.max(0, t - t2) * 10) * (t > t2 ? 1 : 0);
    const push = hit(.69) + hit(1.69);
    return { pos: TK.clone().add(V(-push * .25, 0, 0)), yaw: face, crouch: .35 * g + push * .15, lean: .15 * g - push * .1, R: [lerp(.2, 1.35, g), lerp(.15, -.35, g), lerp(.3, 1.9, g), lerp(.1, -.75, g)], L: [lerp(.2, 1.35, g), lerp(.15, -.35, g), lerp(.3, 1.9, g), lerp(.1, -.75, g)], rodR: lerp(.6, 1.2, g), rodL: lerp(.6, 1.2, g), rodDirR: [.6, 1, .25, g], rodDirL: [-.6, 1, .25, g] }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, .5 + .5 * Math.sin(t * 6) * .2 + (st === 'A' ? .3 : 0));
    const lunge = t2 => kf(t, [[t2 - .45, 0], [t2 - .05, 1, ei], [t2, 1.05], [t2 + .35, 0]]);
    const ep = EN.clone().add(V(.6 - (lunge(.69) + lunge(1.69)) * 1.4, 0, 0)); enemy(0, ep, -Math.PI / 2, (lunge(.69) + lunge(1.69)) * .35);
    const X = TK.clone().add(V(1.7, 3.3, 0)); const g = sm(.05, .2, t);
    linkN = linkN; chain(pommelPos(0), pommelPos(1), .15, t);
    // guard sigil facing the enemy
    if (st === 'A') { beam(ballPos(0), pommelPos(0), .5, pl.main, .9 * g, t); beam(ballPos(1), pommelPos(1), .5, pl.main, .9 * g, t); burst(t, 0, { n: 14, seed: 5, pos: X, speed: .8, dir: V(0, -1, 0), spread: .5, grav: -6, life: .9, s0: .15, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: g, delay: 2.4, stretch: 2 }) }
    else if (st === 'B') { decal('runecircle', X.clone().add(V(.6, 0, 0)), 0.01, pl.main, 0); sphere(X.clone().add(V(.5, 0, 0)), 2.4, pl.main, .55 * g, .15, 0, t, 1); burst(t, 0, { n: 16, seed: 8, pos: X.clone().add(V(.5, 0, 0)), inward: 3, speed: 0, life: .7, s0: .9, s1: .2, col: pl.hot, kind: 'wisp', frames: 1, a: .8 * g, delay: 2.4 }) }
    else { decal('runecircle', X.clone().add(V(.7, 0, 0)), 2.2, pl.main, 1.6 * g, 1, t * .8, V(1, 0, .9)); decal('runecircle', X.clone().add(V(.72, 0, 0)), 1.3, pl.core, .9 * g, 1, -t * 1.4, V(1, 0, .9)) }
    for (const [h, s] of [[.69, 51], [1.69, 61]]) { smallHit(t, h, X.clone().add(V(.8, 0, 0)), st, s, V(1, .1, 0)); const a = t - h; if (a > 0 && a < .3) { if (st === 'B') { ring(X.clone().add(V(.55, 0, 0)), lerp(.3, 2.4, a / .3), pl.hot, 1.2 * (1 - a / .3), .12, V(1, 0, 0)); post.blur = Math.max(post.blur, .06 * (1 - a / .3)); post.ctr.copy(screenOf(X)) } if (st === 'C') post.bri = Math.max(post.bri, .15 * (1 - a / .3)); if (st === 'A') post.tintAmt = Math.max(post.tintAmt, .3 * (1 - a / .3)), post.tint.copy(pl.tint) } }
  }, budget: 'שיא ~26 חלקיקים, מגן אחד (mesh/decal), 2 beams' },
  TN3: { L: 2.9, cam: [V(1.2, 4.4, 13), V(.3, 2.4, 0)], pose(t) {
    const g = kf(t, [[0, 0], [.18, 1, eo], [.45, 1], [.53, 0, eo], [1.4, 0], [1.9, 1], [2.6, 0]]); const whip = kf(t, [[.45, 0], [.53, 1, eo], [.9, 1], [1.4, 0]]);
    return { pos: TK.clone(), yaw: face, crouch: .35 * g + .25 * whip, lean: .15 * g + .3 * whip, twist: -.4 * whip, R: [lerp(1.35, 1.6, whip) * Math.max(g, whip) + .2 * (1 - Math.max(g, whip)), lerp(-.35, .5, whip), lerp(1.9, 1.6, whip), lerp(-.75, .3, whip)], L: [lerp(1.35, 1.6, whip) * Math.max(g, whip) + .2 * (1 - Math.max(g, whip)), lerp(-.35, .9, whip), lerp(1.9, 1.5, whip), lerp(-.75, .9, whip)], rodR: 1.2, rodL: 1.2, rodDirR: [.6, 1, .25, g * (1 - whip)], rodDirL: [-.6, 1, .25, g * (1 - whip)] }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, kf(t, [[.4, .2], [.53, 1], [1.4, .2]]));
    const kb = kf(t, [[.53, 0], [.8, 1, eo], [2.5, 1], [2.8, 0]]); const ep = EN.clone().add(V(-1.2 + kb * 5, 0, 0)); const lunge = kf(t, [[.1, 0], [.5, 1, ei], [.53, 1], [.8, 0]]);
    enemy(0, ep.clone().add(V(-lunge * 1.2, 0, 0)), -Math.PI / 2 + Math.sin(t * 9) * .15 * kb * (t < 1.9 ? 1 : 0), -kb * .4 * Math.exp(-(t - .8) * 3) + lunge * .3);
    const hand = pommelPos(0).add(pommelPos(1)).multiplyScalar(.5);
    const ext = kf(t, [[.45, 0], [.53, 1, eo], [.75, 1], [.95, 0]]); const tip = hand.clone().lerp(ep.clone().add(V(0, 2.8, 0)), ext);
    if (ext > .01) { chain(hand, tip, .1, t); beam(hand, tip, .9, st === 'C' ? pl.core : pl.main, 1.2 * ext, t, st === 'B' ? 1 : .3) } else chain(pommelPos(0), pommelPos(1), .15, t);
    const at = t - .53; if (at >= 0) { const fl = Math.exp(-at * 7);
      post.con = Math.max(post.con, 1 + .5 * fl); post.sat = st === 'B' ? .3 + .7 * (1 - fl) : 1 + .3 * fl; post.tint.copy(st === 'B' ? pl.tint : C('#ff1a2e')); post.tintAmt = .45 * fl; post.bri = .05 * fl; post.blur = .05 * fl; post.ctr.copy(screenOf(ep.clone().add(V(0, 2.8, 0))));
      smallHit(t, .53, ep.clone().add(V(-.4, 2.8, 0)), st, 71, V(-1, 0, 0));
      if (st === 'A') { burst(t, .53, { n: 28, seed: 73, pos: ep.clone().add(V(0, 2.6, 0)), speed: 11, grav: -12, life: .8, s0: .3, s1: .1, col: pl.core, col2: pl.main, kind: 'ember', a: 1.5, stretch: 3 }); ring(ep.clone().add(V(-.3, 2.6, 0)), lerp(.5, 4, eo(clamp(at / .4))), pl.main, 1.3 * (1 - clamp(at / .4)), .12, V(1, 0, 0)) }
      else if (st === 'B') { const k = clamp(at / .55); sphere(hand.clone().add(V(2.2, 0, 0)), lerp(.5, 3.4, eo(k)), pl.main, (1 - k), .1 * (1 - k), 0, t, .9); burst(t, .53, { n: 18, seed: 75, pos: hand, dir: V(1, 0, 0), spread: .6, speed: 10, drag: 2, life: .7, s0: 1.4, s1: .5, col: pl.hot, kind: 'wisp', frames: 1, a: 1 }) }
      else { const k = clamp(at / .25); decal('runecircle', hand.clone().add(V(1.2, 0, 0)), lerp(4, 2.6, eo(k)), pl.main, (1.6 - k * .6) * (1 - sm(.6, 1.2, at)), 1, at, V(1, 0, .9)); decal('runecircle', ep.clone().add(V(-.5, 2.8, 0)), 1.6, pl.core, 1.2 * (1 - sm(.3, .9, at)), 1, -at * 2, V(1, 0, .9)); burst(t, .53, { n: 16, seed: 77, pos: hand.clone().add(V(1, 0, 0)), dir: V(1, 0, 0), spread: .5, speed: 9, drag: 2, life: .8, s0: .6, s1: .3, col: pl.core, col2: pl.main, kind: 'rune', a: 1.3 }) }
      post.light = Math.max(post.light, 35 * fl); post.lightCol.copy(st === 'B' ? pl.hot : C('#ff3040')); post.lightPos.copy(ep).setY(3);
    }
    // stun on the attacker
    if (t > .85 && t < 2.5) { const a = sm(.85, 1, t) * (1 - sm(2.2, 2.5, t)); for (let i = 0; i < 3; i++) { const an = t * 5 + i * TAU / 3; const p = ep.clone().add(V(Math.cos(an) * .8, 4.4, Math.sin(an) * .8)); if (st === 'C') P.rune.add(p, .45, pl.core, a, i * 3), partCount++; else P.ember.add(p, .5, st === 'B' ? pl.hot : pl.hot, a), P.glow.add(p, 1, pl.main, a * .5), partCount += 2 } }
  }, budget: 'שיא ~34 חלקיקים, ColorCorrection של 0.1 שנ\' למגן בלבד, אור אחד' },
  TN4: { L: 3.6, cam: [V(-.5, 6.2, 18.5), V(-.6, 3.0, 0)], pose(t) {
    const up = kf(t, [[0, 0], [.25, 1, eo], [1.3, 1], [1.42, 0, ei], [2.6, 0], [3.2, .0]]); const sl = kf(t, [[1.3, 0], [1.42, 1, ei], [2.4, 1], [3.0, 0]]); const sh = Math.sin(t * 40) * .02 * sm(.3, 1.3, t) * (t < 1.42 ? 1 : 0);
    return { pos: TK.clone().add(V(sh, 0, 0)), yaw: face, crouch: .55 * up + .95 * sl, lean: -.3 * up + .6 * sl, R: [lerp(.2, 2.9, up) + 1.3 * sl, .15, lerp(.3, 3.05, up) + 1.1 * sl, .05], L: [lerp(.2, 2.9, up) + 1.3 * sl, .15, lerp(.3, 3.05, up) + 1.1 * sl, .05], rodR: lerp(.6, .1, up) + .2 * sl, rodL: lerp(.6, .1, up) + .2 * sl }
  }, fx(t, st, pose) {
    const pl = PAL[st]; const ch = sm(.15, 1.3, t) * (t < 1.42 ? 1 : 0); heatRods(st, Math.max(ch, kf(t, [[1.42, 1], [2.6, 0]])));
    const ep = EN.clone().add(V(1.2, 0, 0)); const kb = kf(t, [[1.42, 0], [1.8, 1, eo], [3.1, 1], [3.5, 0]]); enemy(0, ep.clone().add(V(kb * 2.5, 0, 0)), -Math.PI / 2, -kb * 1.4); enemy(1, ep.clone().add(V(-1.5 + kb * 2.5, 0, 4)), -Math.PI / 2, -kb * 1.4);
    const balls = ballPos(0).add(ballPos(1)).multiplyScalar(.5); const feet = TK.clone();
    // charge layers
    if (ch > 0) {
      P.glow.add(balls, 1.5 + 2.5 * ch, pl.main, .8 * ch); partCount++;
      post.shake = Math.max(post.shake, .04 * ch); post.bloom = .9 + .5 * ch;
      if (st === 'A') { decal('crack', feet.clone(), 1.5 + 2.5 * ch, pl.main, 1.2 * ch, ch, 3); burst(t, .2, { n: 26, seed: 81, pos: feet.clone().setY(.2), speed: 1.4, dir: V(0, 1, 0), spread: .9, grav: 2, life: 1.0, s0: .2, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: ch * 1.3, delay: 1.1 }) }
      else if (st === 'B') { burst(t, .15, { n: 24, seed: 83, pos: balls, inward: 4.5, speed: 0, life: .55, s0: 1.2, s1: .2, col: pl.hot, kind: 'wisp', frames: 1, a: ch, delay: 1.0 }); sphere(balls, .2 + .5 * ch, pl.dark, 1, 1, 0, t); for (let i = 0; i < 6; i++) { const an = i / 6 * TAU + t * .8; rock(feet.clone().add(V(Math.cos(an) * 3, .3 + ch * 1.4 + Math.sin(t * 3 + i) * .15, Math.sin(an) * 3)), .25, t + i, i, t * 2) } post.sat = 1 - .35 * ch }
      else { const n = Math.floor(ch * 8); decal('runecircle', feet.clone(), 4.2, pl.main, 1.4 * ch, ch * 1.02, t * .2); for (let i = 0; i < n; i++) { const an = i / 8 * TAU; P.rune.add(feet.clone().add(V(Math.cos(an) * 3.6, .4 + .2 * Math.sin(t * 4 + i), Math.sin(an) * 3.6)), .7, pl.core, .9, i * 2); partCount++ } }
    }
    const hitP = TK.clone().add(V(2.2, 0, 0));
    if (t > 1.0 && t < 1.7) rodTrails(t, .14, st, [0, 1], tt => poseTank(this.pose(tt)), sm(1.28, 1.34, t) * (1 - sm(1.5, 1.7, t)));
    impact(t, 1.42, hitP, st, 1.6, 91, { radius: 5.2 });
    if (st === 'C') { const a = t - 1.47; if (a > 0 && a < 1.2) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU; pillar(hitP.clone().add(V(Math.cos(an) * 5, 0, Math.sin(an) * 5)), .45, 7 * eo(clamp(a * 4)), pl.main, (1 - a / 1.2) * 1.2) } }
    if (st === 'A') { const a = t - 1.42; if (a > 0 && a < 2) for (let i = 0; i < 4; i++) { const an = i / 4 * TAU + .4; decal('crack', hitP.clone().add(V(Math.cos(an) * 4.2, 0, Math.sin(an) * 4.2)), 2.6, pl.main, 1.3 * (1 - sm(1, 2, a)), clamp((a - .08) / .2), i) } }
  }, budget: 'טעינה ~26 חלקיקים, נחיתה ~40 (גבול), 2 טבעות, 1-5 decals, אור אחד' },
  TN5: { L: 4.2, cam: [V(1.5, 7.5, 22), V(1.6, 3.6, 0)], pose(t) {
    const thr = kf(t, [[0, 0], [.2, -1], [.33, 1, eo], [.6, .6], [.7, 0]]); const pull = kf(t, [[.6, 0], [.75, 1, ei], [1.25, .4], [1.35, 0]]); const lift = kf(t, [[1.3, 0], [1.75, 1, eo], [2.05, 1.1], [2.2, .2, ei], [2.6, 0]]);
    return { pos: TK.clone().add(V(-pull * .6, 0, 0)), yaw: face, crouch: .2 + .3 * pull + .2 * lift, lean: thr * .25 - pull * .35 - lift * .25 + kf(t, [[2.1, 0], [2.2, .5], [2.6, 0]]), twist: -.5 * Math.max(0, -thr) + .4 * Math.max(0, thr),
      R: [.2 + Math.max(0, thr) * 1.4 + Math.max(0, -thr) * .8 + pull * 1.2 + lift * 2.7, .25, .3 + Math.max(0, thr) * 1.5 + pull * .7 + lift * 2.6, .1], L: [.2 + pull * 1.0 + lift * 2.7, .25, .3 + pull * .9 + lift * 2.6, .1], rodR: .8, rodL: .8 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, .4 + .4 * sm(.3, .6, t));
    // enemy path: at 9, hooked at .55, pulled to 1.3 m in front, lifted over the head, thrown at 2.15, lands at 2.75 on enemy 2
    const far = EN.clone().add(V(5.5, 0, 0)); const near = TK.clone().add(V(2.2, 0, 0)); const over = TK.clone().add(V(2.0, 5.6, 0)); const land = EN.clone().add(V(2.6, 0, 2.2));
    let ep, tilt = 0; const pk = kf(t, [[.68, 0], [1.3, 1, eio]]);
    if (t < 1.3) ep = far.clone().lerp(near, pk).add(V(0, Math.sin(pk * Math.PI) * 1.2, 0)), tilt = pk * .6;
    else if (t < 2.15) { const k = sm(1.3, 1.75, t); ep = near.clone().lerp(over, k); tilt = .6 + k * (Math.PI / 2 - .6) }
    else { const k = clamp((t - 2.15) / .6); ep = over.clone().lerp(land, k); ep.y = lerp(over.y, 0, k) + Math.sin(k * Math.PI) * 4; tilt = 1.8 + k * 3; if (t > 2.75) { ep = land.clone(); tilt = Math.PI / 2 * 1.0 } }
    if (t > 3.9) ep = far.clone(), tilt = 0;
    enemy(0, ep, -Math.PI / 2, 0, tilt > 3.2 ? 0 : tilt); if (t > 2.75 && t < 3.9) { enemies[0].rotation.set(-Math.PI / 2, -Math.PI / 2, 0, 'YXZ') }
    const e2k = kf(t, [[2.75, 0], [3.0, 1, eo], [3.8, 1], [4.1, 0]]); enemy(1, land.clone().add(V(1.6 + e2k, 0, 1)), -Math.PI / 2 - .5, -e2k * 1.3);
    const hand = pommelPos(0); const hookTo = ep.clone().add(V(0, 2.6, 0));
    const out = kf(t, [[.33, 0], [.55, 1, eo]]); const attached = t >= .55 && t < 2.15; const back = kf(t, [[2.15, 1], [2.4, 0]]);
    let tip = null; if (t >= .33 && t < .55) tip = hand.clone().lerp(far.clone().add(V(0, 2.6, 0)), out); else if (attached) tip = hookTo; else if (t >= 2.15 && back > 0) tip = hand.clone().lerp(hookTo, back * .3);
    if (tip) { chain(hand, tip, attached ? .05 : .2, t); const g = attached ? 1 : .7; beam(hand, tip, st === 'B' ? 1.2 : .7, st === 'C' ? pl.core : pl.main, g, t, st === 'B' ? .8 : .2); if (st === 'A' && attached) burst(t, .55, { n: 22, seed: 101, pos: hand.clone().lerp(tip, .5), speed: .6, grav: -8, life: .6, s0: .18, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: 1, delay: 1.55 }); if (st === 'C') for (let i = 0; i < 4; i++) { const k = ((t * 1.6 + i / 4) % 1); P.rune.add(hand.clone().lerp(tip, k), .5, pl.core, .9 * g, i * 4, 0); partCount++ } if (st === 'B') burst(t, .4, { n: 14, seed: 103, pos: tip, speed: .2, life: .5, s0: 1.1, s1: .3, col: pl.hot, kind: 'wisp', frames: 1, a: .8 * g, delay: 1.7 }) }
    else chain(pommelPos(0), pommelPos(1), .15, t);
    smallHit(t, .55, far.clone().add(V(-.4, 2.6, 0)), st, 105, V(-1, 0, 0));
    if (st === 'C' && t > .55 && t < 2.15) decal('runecircle', hookTo.clone().add(V(-.6, 0, 0)), 1.3, pl.main, 1.2 * (1 - sm(1.8, 2.15, t)), 1, t * 2, cam.position.clone().sub(hookTo));
    if (st === 'B' && t > 1.3 && t < 2.15) sphere(ep.clone().add(V(0, 2.3, 0)), 2.4, pl.main, .7, .1, 0, t, 1.1);
    if (st === 'A' && t > 1.3 && t < 2.75) burst(t, 1.3, { n: 16, seed: 107, pos: ep.clone().add(V(0, 2.2, 0)), speed: 1.5, dir: V(0, 1, 0), spread: .6, grav: 3, life: .7, s0: .6, s1: .2, col: pl.hot, col2: pl.main, kind: 'flash', frames: 1, a: .7, delay: 1.4 });
    if (t > 2.15 && t < 2.78) trail(t, .25, tt => { const k = clamp((tt - 2.15) / .6); const p = over.clone().lerp(land, k); p.y = lerp(over.y, 0, k) + Math.sin(k * Math.PI) * 4 + 2.2; return { a: p.clone().add(V(0, .9, 0)), b: p.clone().add(V(0, -.9, 0)) } }, st === 'C' ? pl.core : pl.hot, pl.main, .9);
    impact(t, 2.76, land.clone(), st, 1.1, 109, { radius: 4 });
  }, budget: 'שיא ~40 חלקיקים בנחיתה, שרשרת = Beam + חוליות mesh, אור אחד' },
  TN6: { L: 2.6, cam: [V(-2, 8.5, 15), V(-.6, 1, 0)], pose(t) {
    const lift = kf(t, [[0, 0], [.32, 1, eo], [.42, 0, ei], [2.6, 0]]); const sl = kf(t, [[.38, 0], [.45, 1, ei], [1.4, 1], [2.0, 0]]);
    return { pos: TK.clone().add(V(.6, 0, 0)), yaw: face, crouch: .1 + .5 * sl, lean: -.2 * lift + .25 * sl, liftR: lift * .9, R: [.3 + .8 * lift, .9, .6 + .4 * lift, .7], L: [.3 + .8 * lift, .9, .6 + .4 * lift, .7], rodR: .4, rodL: .4 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, kf(t, [[.3, 0], [.42, 1], [1.6, 0]]));
    const c = TK.clone().add(V(.6, 0, 0)); const es = [c.clone().add(V(5.4, 0, -2.6)), c.clone().add(V(4.4, 0, 3.4))];
    const kb = kf(t, [[.42, 0], [.6, 1, eo], [2.3, 1], [2.6, 0]]); es.forEach((p, i) => enemy(i, p.clone().add(V(kb * .3, Math.sin(clamp((t - .42) / .4) * Math.PI) * .6, 0)), -Math.PI / 2 - .3 + i * .5, -kb * .2));
    impact(t, .42, c, st, 1.25, 121, { radius: 6.5 });
    // the 18x18 square
    const a = t - .42; if (a > 0) { const k = eo(clamp(a / .25)), fade = 1 - sm(1.4, 2.1, a); const hs = 9 * k * .7;
      const cs = [V(-hs, 0, -hs), V(hs, 0, -hs), V(hs, 0, hs), V(-hs, 0, hs)].map(v => v.add(c).setY(.12));
      for (let i = 0; i < 4; i++) beam(cs[i], cs[(i + 1) % 4], .7, pl.main, (st === 'C' ? .8 : 1.1) * fade, t);
      if (st === 'A') for (let i = 0; i < 4; i++) decal('crack', cs[i].clone().lerp(c, .4), 2.5, pl.main, 1.2 * fade, clamp(a / .3), i * 2);
      if (st === 'B') { post.blur = Math.max(post.blur, .08 * Math.exp(-a * 5)); post.ctr.copy(screenOf(c)); const kd = clamp(a / .6); ring(c.clone().setY(.1), lerp(1, 9, kd), pl.hot, .8 * (1 - kd), .25) }
      if (st === 'C') for (const p of cs) pillar(p, .3, 3.5 * k, pl.main, .35 * fade);
      es.forEach((p, i) => markAbove(t, p.clone().add(V(kb * .3, 4.6, 0)), st, sm(.15, .35, a) * fade, i + 3));
    }
  }, budget: 'שיא ~40 חלקיקים, ריבוע = 4 Beams, סימן "חשוף" = 2 חלקיקים לאויב' },
  TN7: { L: 3.2, cam: [V(0, 6.5, 15), V(-1.6, 2, 0)], pose(t) {
    const r = kf(t, [[0, 0], [.25, 1, eo], [2.8, 1], [3.1, 0]]); const sl = kf(t, [[.15, 0], [.27, 1, ei], [.6, .4]]);
    return { pos: TK.clone(), yaw: face, crouch: .2 + .5 * sl, lean: .1 + .3 * sl, R: [lerp(.2, 1.0, r) + .6 * sl, .6, lerp(.3, .9, r) + .4 * sl, .3], L: [lerp(.2, 1.0, r) + .6 * sl, .6, lerp(.3, .9, r) + .4 * sl, .3], rodR: 1.3, rodL: 1.3 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, .4 + .4 * sm(.2, .4, t));
    const c = TK.clone(); const g = kf(t, [[.25, 0], [.6, 1, eo], [2.7, 1], [3.1, 0]]); const R = 3.1 + .3 * sm(.25, .6, t);
    const hits = [1.55, 2.25]; const lunge = h => kf(t, [[h - .4, 0], [h - .02, 1, ei], [h + .3, 0]]);
    enemy(0, c.clone().add(V(5.6 - lunge(1.55) * 1.9, 0, -1.2)), -Math.PI / 2 + .2, lunge(1.55) * .4 - kf(t, [[1.55, 0], [1.65, .3], [1.9, 0]]));
    enemy(1, c.clone().add(V(4.2 - lunge(2.25) * 1.2, 0, 3.4)), -Math.PI / 2 - .6, lunge(2.25) * .4 - kf(t, [[2.25, 0], [2.35, .3], [2.6, 0]]));
    impact(t, .27, c.clone().add(V(1.2, 0, 0)), st, .6, 131, { radius: 3 });
    if (st === 'A' || st === 'B') { const n = 10; for (let i = 0; i < n; i++) { const an = i / n * TAU + (st === 'B' ? t * .9 : 0); const h = (st === 'A' ? 2.6 : 1.1) * g * (.8 + .3 * Math.sin(i * 7.3)); const p = c.clone().add(V(Math.cos(an) * R, st === 'B' ? .5 + .6 * Math.sin(t * 2 + i) : 0, Math.sin(an) * R)); slab(p, h, st === 'A' ? .7 : .45, an + i, st === 'A' ? Math.sin(i * 3) * .12 : t + i); if (st === 'A' && g > .2) P.glow.add(p.clone().add(V(0, h * .5, 0)), 1.6, pl.main, .35 * g), partCount++ } }
    if (st === 'A') decal('crack', c.clone(), R + 1, pl.main, .9 * g, g, 1);
    if (st === 'B') sphere(c.clone().add(V(0, .2, 0)), R + .4, pl.main, .8 * g, 0, .7, t, .85);
    if (st === 'C') { decal('runecircle', c.clone(), R + .6, pl.main, 1.3 * g, g, t * .3); for (let i = 0; i < 8; i++) { const an = i / 8 * TAU; pillar(c.clone().add(V(Math.cos(an) * R, 0, Math.sin(an) * R)), .25, 4.5 * g, i % 2 ? pl.acc : pl.main, .55 * g) } }
    for (const [i, h] of hits.entries()) { const ep = i ? c.clone().add(V(4.2 - 1.2, 0, 3.4)) : c.clone().add(V(5.6 - 1.9, 0, -1.2)); const dir = ep.clone().sub(c).setY(0).normalize(); const hp = c.clone().addScaledVector(dir, R).setY(2); smallHit(t, h, hp, st, 141 + i * 7, dir); const a = t - h;
      if (a > 0 && a < .6) { const len = 2.2 * eo(clamp(a / .08)) * (1 - sm(.35, .6, a)); if (st === 'A') thorn(hp.clone().setY(1.2), dir.clone().add(V(0, .3, 0)), len), thorn(hp.clone().setY(2.2), dir.clone().add(V(0, -.1, .3)), len * .8), THORNS.material.emissive.copy(pl.main); else if (st === 'B') ring(hp, lerp(.5, 2.8, a / .6), pl.hot, 1.2 * (1 - a / .6), .14, dir); else beam(hp, hp.clone().addScaledVector(dir, len * 1.3), .8, pl.core, 1.3 * (1 - a / .6), t) } }
  }, budget: 'שיא ~24 חלקיקים, 10 לוחות mesh או כיפה אחת, קוצים = 2 meshes למכה' },
  TN8: { L: 3.8, cam: [V(-1, 8.5, 25), V(1, 4.6, 0)], pose(t) {
    const j = clamp((t - .45) / .91); const air = t > .45 && t < 1.36; const start = TK.clone().add(V(-1, 0, 0)), end = EN.clone().add(V(1.5, 0, 0));
    const pos = air ? start.clone().lerp(end, eio(j)).add(V(0, Math.sin(j * Math.PI) * 5.5, 0)) : (t <= .45 ? start : end.clone());
    const spin = air ? eio(j) * TAU * 2 : 0;
    // alternating one-hand swings: R at .7, L at .87, R at 1.04, L at 1.21
    const sw = (c) => Math.exp(-Math.pow((t - c) / .07, 2));
    const sR = sw(.7) + sw(1.04), sL = sw(.87) + sw(1.21);
    const crouch = kf(t, [[0, .1], [.4, .7, eo], [.47, 0, ei], [1.3, .1], [1.38, 1, ei], [2.3, 1], [3.0, .1]]);
    const back = t > 2.9;
    return { pos: back ? start : pos, yaw: face + spin, crouch, lean: air ? .2 : kf(t, [[1.36, 0], [1.4, .5], [2.4, .4], [2.9, 0]]),
      R: [air ? .7 + 1.2 * sR : (t > 1.36 ? 2.0 : .3), air ? 1.2 - .8 * sR : .2, air ? .9 + 1.3 * sR : (t > 1.36 ? 2 : .4), air ? .9 - .9 * sR : .1], L: [air ? .7 + 1.2 * sL : (t > 1.36 ? 2.0 : .3), air ? 1.2 - .8 * sL : .2, air ? .9 + 1.3 * sL : (t > 1.36 ? 2 : .4), air ? .9 - .9 * sL : .1], rodR: air ? .2 + .9 * sR : .4, rodL: air ? .2 + .9 * sL : .4 }
  }, fx(t, st) {
    const pl = PAL[st]; heatRods(st, kf(t, [[.4, .3], [.6, 1], [2.2, .2]]));
    const land = EN.clone().add(V(1.5, 0, 0)); const es = [land.clone().add(V(4, 0, -2)), land.clone().add(V(3.2, 0, 3.2))];
    const kb = kf(t, [[1.36, 0], [1.7, 1, eo], [3.3, 1], [3.7, 0]]); es.forEach((p, i) => enemy(i, p.clone().add(p.clone().sub(land).setY(0).normalize().multiplyScalar(kb * 2.2)), -Math.PI / 2 + (i ? -.6 : .5), -kb * 1.4));
    // landing mark
    const mk = sm(0, .3, t) * (1 - sm(1.36, 1.45, t)); if (mk > 0) { if (st === 'C') decal('runecircle', land.clone(), 3.5, pl.main, 1.3 * mk, sm(0, 1.3, t), t * .4); else if (st === 'A') decal('crack', land.clone(), 2.5 + sm(0, 1.3, t), pl.main, 1.1 * mk, sm(0, 1.2, t), 7); else { ring(land.clone().setY(.1), 3 - 1.2 * sm(0, 1.3, t), pl.hot, mk, .2); sphere(land.clone(), .5 + 1.2 * sm(.2, 1.3, t), pl.dark, mk, 1, 0, t, .3); burst(t, .2, { n: 16, seed: 151, pos: land.clone().setY(.3), inward: 3.5, speed: 0, life: .6, s0: 1, s1: .2, col: pl.hot, kind: 'wisp', frames: 1, a: mk, delay: 1.1 }) } }
    // spin trails: one rod per swing (alternating)
    const P_ = tt => poseTank(this.pose(tt));
    for (const [c, i] of [[.7, 0], [.87, 1], [1.04, 0], [1.21, 1]]) if (win(t, c - .12, c + .2)) rodTrails(t, .22, st, [i], P_, sm(c - .12, c - .04, t) * (1 - sm(c + .06, c + .2, t)));
    if (t > .45 && t < 1.36) { burst(t, .45, { n: 14, seed: 153, pos: tank.root.position.clone().add(V(0, 2.5, 0)), speed: 1.5, life: .4, s0: st === 'B' ? 1 : .25, s1: .1, col: pl.hot, col2: pl.main, kind: st === 'B' ? 'wisp' : (st === 'C' ? 'rune' : 'ember'), frames: st === 'B' ? 1 : 0, a: .9, delay: .9 }); post.bloom = 1.2 }
    impact(t, 1.38, land.clone(), st, 1.8, 161, { radius: 5.5 });
    es.forEach((p, i) => { const a = t - 1.38; if (a > 0) markAbove(t, p.clone().add(p.clone().sub(land).setY(0).normalize().multiplyScalar(kb * 2.2)).add(V(0, 4.6, 0)), st, sm(.1, .3, a) * (1 - sm(1.4, 2, a)), i + 9) });
    if (st === 'C') { const a = t - 1.42; if (a > 0 && a < 1.1) for (let i = 0; i < 6; i++) { const an = i / 6 * TAU; pillar(land.clone().add(V(Math.cos(an) * 6, 0, Math.sin(an) * 6)), .5, 8 * eo(clamp(a * 4)), pl.main, (1 - a / 1.1) * 1.1) } }
  }, budget: 'באוויר ~14 חלקיקים, נחיתה ~40 (גבול), 4 שובלים לסירוגין, אור אחד' },
};

function rodAura(t, st) {
  const pl = PAL[st];
  for (let i = 0; i < 2; i++) { const b = ballPos(i); P.glow.add(b, 1.2 + .2 * Math.sin(t * 7 + i), pl.main, .38); partCount++;
    if (st === 'A') burst(t, Math.floor(t / .6) * .6, { n: 3, seed: 900 + i + Math.floor(t / .6) * 7, pos: b, dir: V(0, 1, 0), spread: .6, speed: 1.2, grav: 1.5, life: .6, s0: .18, s1: .05, col: pl.hot, col2: pl.main, kind: 'ember', a: 1, floor: false });
    else if (st === 'B') { const an = t * 5 + i * 3; P.wisp.add(b.clone().add(V(Math.cos(an) * .4, Math.sin(an * 1.3) * .3, Math.sin(an) * .4)), .9, pl.hot, .7, Math.floor(t * 20) % 16, an); partCount++ }
    else { const an = t * 3 + i * Math.PI; P.rune.add(b.clone().add(V(Math.cos(an) * .55, .2, Math.sin(an) * .55)), .4, pl.core, .9, (i * 5 + Math.floor(t * 2)) % 16, 0); partCount++ } }
}

/* ---------------- render one card ---------------- */
const BASE_CAM = { p: V(), l: V() };
export function renderCard(id, st, t, ctx2d) {
  if (!tank.ok) return 0;
  const M = MOVES[id]; resetFrame();
  cam.position.copy(M.cam[0]); cam.lookAt(M.cam[1]); cam.fov = 38; cam.updateProjectionMatrix(); cam.updateMatrixWorld(true);
  const tw = warp(id, t);
  const pose = M.pose(tw); poseTank(pose); M.fx(tw, st, pose); poseTank(pose); rodAura(tw, st); post.time = t;
  const pl = PAL[st]; let zoom = 0, kick = 0, wind = 0;
  for (const [h, b] of HITS[id]) {
    const a = t - h; if (a > 0) { zoom += (b ? .11 : .05) * Math.exp(-a * 9); kick += (b ? .55 : .25) * Math.exp(-a * 14) }
    const w = sm(h - .38, h - .02, tw) * (tw < h + .02 ? 1 : 0); wind = Math.max(wind, w * (b ? 1 : .6));
  }
  if (wind > 0) { // WIND-UP: the rod heads gather light and sparks before contact
    rodMats.M_TankPurple.emissiveIntensity += 1.5 * wind; post.ca = Math.max(post.ca, .12 * wind); post.con = Math.max(post.con, 1 + .12 * wind);
    for (let i = 0; i < 2; i++) { const b = ballPos(i); P.glow.add(b, .5 + 1.1 * wind, pl.main, .18 * wind); sphere(b, .25 + .55 * wind, pl.main, wind, 1, 0, t, 1); SPH.arr[Math.min(SPH.i - 1, SPH.arr.length - 1)].renderOrder = 5.5; partCount += 2;
      const r = rng(77 + i); for (let j = 0; j < 4; j++) { const an = r() * TAU, el = r() * 2 - 1, d = 1.6 * (1 - ((tw * 3 + j / 4) % 1)); P.ember.add(b.clone().add(V(Math.cos(an) * d, el * d, Math.sin(an) * d)), .14, pl.hot, wind, 0, an, 3); partCount++ } }
  }
  // while frozen, hold a crisp frame: cap bloom and light so the held frame reads sharp, not washed out
  for (const [h, b] of HITS[id]) { const a = t - h; if (a > .02 && a < .035 + (b ? .1 : .05) + .08) { post.bloom = Math.min(post.bloom, 1.15); post.light *= .45; post.ca = Math.max(post.ca, .35) } }
  post.bri = Math.min(post.bri, 0) - .025 * Math.min(1, zoom * 12); post.con = Math.max(post.con, 1 + 1.0 * zoom); post.bloom = Math.min(post.bloom, 1.2);
  if (zoom > 0) { cam.fov = 38 * (1 - zoom); cam.updateProjectionMatrix() }
  if (kick > 0) { const f = M.cam[1].clone().sub(M.cam[0]).normalize(); cam.position.addScaledVector(f, kick * 1.2).add(V(0, -kick * .35, 0)); cam.lookAt(M.cam[1]) }
  if (post.shake > 0) { const s = post.shake; cam.position.add(V(Math.sin(t * 91) * s, Math.sin(t * 73 + 1) * s * .7, 0)); cam.lookAt(M.cam[1]) }
  flushFrame(); composer.render();
  const c = ctx2d.canvas; ctx2d.drawImage(renderer.domElement, 0, 0, c.width, c.height);
  return partCount;
}
export const MOVE_LIST = MOVES;
export const ready = loadAssets();

/* ---------------- armour set: a swappable layer over the body ----------------
   Same rule as the game (Set_Claude_mounts.json mount_rule): each piece is rigid, mounted at rest to one bone,
   then follows that bone. Colourways swap only the 40x8 palette (5 cells: shell, accent dark, accent, glow, metal). */
const armour = { pieces: [], tex: {}, glow: {}, cur: null, ok: false, mat: null };
const b64buf = s => { const bin = atob(s); const u = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) u[i] = bin.charCodeAt(i); return u.buffer };
function paletteTex(cells) { const c = document.createElement('canvas'); c.width = 40; c.height = 8; const g = c.getContext('2d'); cells.forEach((h, i) => { g.fillStyle = h; g.fillRect(i * 8, 0, 8, 8) }); const t = new THREE.CanvasTexture(c); t.magFilter = t.minFilter = THREE.NearestFilter; t.generateMipmaps = false; t.colorSpace = THREE.SRGBColorSpace; return t }
const glowMask = (() => { const c = document.createElement('canvas'); c.width = 40; c.height = 8; const g = c.getContext('2d'); g.fillStyle = '#000'; g.fillRect(0, 0, 40, 8); g.fillStyle = '#fff'; g.fillRect(24, 0, 8, 8); const t = new THREE.CanvasTexture(c); t.magFilter = t.minFilter = THREE.NearestFilter; t.generateMipmaps = false; return t })();
export async function loadArmour(files, mounts, ways) {
  await ready;
  for (const [n, r] of Object.entries(tank.rest)) { tank.bones[n].quaternion.copy(r.q); tank.bones[n].position.copy(r.p) }
  tank.root.position.set(0, 0, 0); tank.root.rotation.set(0, 0, 0); tank.root.updateMatrixWorld(true);
  const holder = tank.rig.parent; const byObj = {}; for (const v of Object.values(mounts)) byObj[v.object] = v;
  armour.mat = new THREE.MeshStandardMaterial({ roughness: .5, metalness: .35, emissiveMap: glowMask, emissiveIntensity: 1.3 });
  for (const [name, w] of Object.entries(ways)) { armour.tex[name] = paletteTex(w.cells); armour.glow[name] = C(w.glow || w.cells[3]) }
  for (const src of Object.values(files)) {
    const fbx = src.startsWith('data:') || !src.includes('.') ? new FBXLoader().parse(b64buf(src.replace(/^data:[^,]*,/, '')), '') : await new FBXLoader().loadAsync(src);
    holder.add(fbx); fbx.updateMatrixWorld(true); const meshes = []; fbx.traverse(n => { if (n.isMesh) meshes.push(n) });
    for (const m of meshes) {
      const key = byObj[m.name] ? m.name : Object.keys(byObj).filter(o => m.name.startsWith(o)).sort((a, b) => b.length - a.length)[0];
      const mt = key && byObj[key]; const bone = mt && tank.bones[mt.mount_bone]; if (!bone) { console.log('armour: no mount for', m.name); continue }
      bone.attach(m); m.material = armour.mat; m.frustumCulled = false; armour.pieces.push(m)
    }
    holder.remove(fbx);
  }
  armour.ok = true; setArmour(Object.keys(ways)[0]); return armour.pieces.length;
}
export function setArmour(name) {
  armour.cur = name; for (const m of armour.pieces) m.visible = !!name; if (!name) return;
  armour.mat.map = armour.tex[name]; armour.mat.emissive.copy(armour.glow[name]); armour.mat.needsUpdate = true;
}
// idle showcase: combat stance, rods in hand, slow orbit; `st` picks the rod aura style
export function renderIdle(st, t, ctx2d, orbit = 0, dist = 11.5) {
  if (!tank.ok) return 0; resetFrame();
  const br = Math.sin(t * 2.2);
  poseTank({ pos: V(0, 0, 0), yaw: 0, crouch: .16 + .03 * br, lean: .06, R: [.55 + .03 * br, .28, 1.05, .12], L: [.5 + .03 * br, .3, 1.0, .1], rodR: .75, rodL: .8 });
  rodAura(t, st); post.time = t;
  const an = orbit + Math.PI * .12; cam.fov = 38; cam.updateProjectionMatrix();
  cam.position.set(Math.sin(an) * dist, 3.9, Math.cos(an) * dist); cam.lookAt(0, 2.6, 0); cam.updateMatrixWorld(true);
  flushFrame(); composer.render(); const c = ctx2d.canvas; ctx2d.drawImage(renderer.domElement, 0, 0, c.width, c.height); return partCount;
}
