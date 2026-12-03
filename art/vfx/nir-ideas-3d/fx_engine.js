// Nir's combat ideas, rebuilt with the VFX toolkit (Orel 3.12: "keep Nir's idea, in the new style").
// Engine forked from the Tank 3D preview (art/vfx/tank-preview-3d/fx3d.js). Every layer maps to a Roblox
// system: PART = ParticleEmitter (Emit bursts), FLIP = flipbook sheet on the emitter (4x4), TRAIL/BEAM =
// Trail/Beam, MESH = MeshPart + TweenService, POST = ColorCorrection/Bloom/Blur on the client, LIGHT =
// one PointLight. Variants per idea: A = particles + flipbooks lead, B = meshes + tween lead,
// C = trails + beams lead (Orel's rule: where systems overlap, one sample per system). All use post + light.
import * as THREE from 'three';
import { FBXLoader } from 'three/addons/loaders/FBXLoader.js';
import { OBJLoader } from 'three/addons/loaders/OBJLoader.js';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { ShaderPass } from 'three/addons/postprocessing/ShaderPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';

const A = window.NIR_ASSETS; // urls (data: or relative)
const TAU = Math.PI * 2, V = (x, y, z) => new THREE.Vector3(x, y, z);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const lerp = (a, b, k) => a + (b - a) * k;
const eo = k => 1 - Math.pow(1 - k, 3), ei = k => k * k * k, eio = k => k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2;
const sm = (a, b, x) => { const k = clamp((x - a) / (b - a)); return k * k * (3 - 2 * k) };
const win = (t, a, b) => t >= a && t < b;
function kf(t, K) { if (t <= K[0][0]) return K[0][1]; for (let i = 1; i < K.length; i++) { const [t1, v1, e] = K[i]; if (t <= t1) { const [t0, v0] = K[i - 1]; const k = (t - t0) / (t1 - t0); return lerp(v0, v1, (e || eio)(k)) } } return K[K.length - 1][1] }
function rng(seed) { let s = (seed * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296 } }
const C = h => new THREE.Color(h);
// Orel's palette (12-03): black, red, white, cyan, blue, purple. No orange, gold only for loot.
const PAL = {
  mage: { main: C('#8a2bff'), hot: C('#4de8ff'), core: C('#ffffff'), acc: C('#1f4bff'), dark: C('#05050a'), smoke: C('#0d0820'), tint: C('#6a3bff') },
  assassin: { main: C('#ff1a2e'), hot: C('#ff6b7a'), core: C('#ffffff'), acc: C('#8a2bff'), dark: C('#05050a'), smoke: C('#140a1c'), tint: C('#c0102a') },
  archer: { main: C('#4de8ff'), hot: C('#bff6ff'), core: C('#ffffff'), acc: C('#1f4bff'), dark: C('#05050a'), smoke: C('#0a1220'), tint: C('#3ad0ff') },
  blood: { main: C('#ff1a2e'), hot: C('#ffffff'), core: C('#ffffff'), acc: C('#b0001a'), dark: C('#05050a'), smoke: C('#12040a'), tint: C('#ff2040') }, // fire skills: red/black/white
  heal: { main: C('#4de8ff'), hot: C('#bff6ff'), core: C('#ffffff'), acc: C('#1f4bff'), dark: C('#05050a'), smoke: C('#0a1220'), tint: C('#4de8ff') },
  void: { main: C('#8a2bff'), hot: C('#c06bff'), core: C('#ffffff'), acc: C('#ff1a2e'), dark: C('#05050a'), smoke: C('#120420'), tint: C('#7a3bff') },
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
  uniforms: { tDiffuse: { value: null }, sat: { value: 1 }, con: { value: 1 }, bri: { value: 0 }, tint: { value: C('#ffffff') }, tintAmt: { value: 0 }, blur: { value: 0 }, ctr: { value: new THREE.Vector2(.5, .5) }, vig: { value: .55 } },
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `uniform sampler2D tDiffuse;uniform float sat,con,bri,tintAmt,blur,vig;uniform vec3 tint;uniform vec2 ctr;varying vec2 vUv;
  void main(){vec2 d=(ctr-vUv);vec4 c=vec4(0.);float w=0.;for(int i=0;i<8;i++){float k=float(i)/7.;float ww=1.-k*.6;c+=texture2D(tDiffuse,vUv+d*k*blur)*ww;w+=ww;}c/=w;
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
for (const n of ['smoke', 'flash', 'ember', 'wisp', 'runes', 'crack', 'runecircle', 'glow', 'flame', 'shard', 'frost', 'icons']) { TEX[n] = TL.load(A[n]); }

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
  flame: new Parts(TEX.flame, true, 200), shard: new Parts(TEX.shard, true, 120, false), icon: new Parts(TEX.icons, true, 40),
  dsmoke: new Parts(TEX.smoke, false, 120),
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
  fragmentShader: 'uniform vec3 col;uniform float a,w;varying vec2 vUv;void main(){float r=length(vUv-.5)*2.6;float e=(exp(-pow((r-.92)/w,2.))+.25*smoothstep(.2,.92,r)*step(r,.92))*smoothstep(1.3,1.12,r);gl_FragColor=vec4(col*e*a,1.);}' });
const RING = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(2.6, 2.6), ringMat()); m.renderOrder = 3; return m }, 10);
function ring(pos, radius, col, a, w = .12, normal) { const m = RING.get(); m.position.copy(pos); m.scale.setScalar(Math.max(radius, .01)); m.material.uniforms.col.value.copy(col); m.material.uniforms.a.value = a; m.material.uniforms.w.value = w; if (normal) m.lookAt(pos.clone().add(normal)); else m.rotation.set(-Math.PI / 2, 0, 0); }
const decalMat = tex => new THREE.ShaderMaterial({ uniforms: { map: { value: tex }, col: { value: C('#fff') }, a: { value: 1 }, reveal: { value: 1 }, rot: { value: 0 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform sampler2D map;uniform vec3 col;uniform float a,reveal,rot;varying vec2 vUv;void main(){vec2 p=vUv-.5;float c=cos(rot),s=sin(rot);p=vec2(p.x*c-p.y*s,p.x*s+p.y*c);float r=length(p)*2.;float m=texture2D(map,p+.5).r;float rv=smoothstep(reveal,reveal-.08,r);if(abs(p.x)>.5||abs(p.y)>.5)m=0.;gl_FragColor=vec4(col*m*a*rv,1.);}' });
const DECAL = { crack: pool(() => new THREE.Mesh(new THREE.PlaneGeometry(2, 2), decalMat(TEX.crack)), 8), runecircle: pool(() => new THREE.Mesh(new THREE.PlaneGeometry(2, 2), decalMat(TEX.runecircle)), 8), frost: pool(() => new THREE.Mesh(new THREE.PlaneGeometry(2, 2), decalMat(TEX.frost)), 6) };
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
const SPH = pool(() => { const m = new THREE.Mesh(new THREE.SphereGeometry(1, 32, 20), sphMat()); m.renderOrder = 2; return m }, 6);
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
const THORNS = new THREE.InstancedMesh(new THREE.ConeGeometry(.22, 1, 6), new THREE.MeshStandardMaterial({ color: 0xbfefff, emissive: 0x1a6a90, emissiveIntensity: .8, roughness: .15, metalness: .1, flatShading: true, transparent: true, opacity: .92 }), 40); THORNS.instanceMatrix.setUsage(THREE.DynamicDrawUsage); scene.add(THORNS); let thornN = 0; // ice spikes (MeshParts)
function thorn(base, dir, len, w = 1) { if (thornN >= 40 || len <= .01) return; _q.setFromUnitVectors(V(0, 1, 0), dir.clone().normalize()); _m.compose(base.clone().addScaledVector(dir.clone().normalize(), len / 2), _q, V(w, len, w)); THORNS.setMatrixAt(thornN++, _m) }

/* ---------------- trails & beams (TRAIL/BEAM) ---------------- */
const trailMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, col2: { value: C('#fff') }, a: { value: 1 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'attribute float aK;attribute float aS;varying float vK,vS;void main(){vK=aK;vS=aS;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 col,col2;uniform float a;varying float vK,vS;void main(){float edge=1.-abs(vS*2.-1.);float e=pow(edge,1.5)*pow(1.-vK,1.6);vec3 c=mix(col2,col,vK*1.5);gl_FragColor=vec4(c*e*a*1.6,1.);}' });
const TSEG = 28;
const TRAIL = pool(() => { const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array(TSEG * 2 * 3), 3)); const k = new Float32Array(TSEG * 2), s = new Float32Array(TSEG * 2); for (let i = 0; i < TSEG; i++) { k[i * 2] = k[i * 2 + 1] = i / (TSEG - 1); s[i * 2] = 0; s[i * 2 + 1] = 1 } g.setAttribute('aK', new THREE.BufferAttribute(k, 1)); g.setAttribute('aS', new THREE.BufferAttribute(s, 1)); const idx = []; for (let i = 0; i < TSEG - 1; i++) { const a = i * 2; idx.push(a, a + 1, a + 2, a + 1, a + 3, a + 2) } g.setIndex(idx); const m = new THREE.Mesh(g, trailMat()); m.frustumCulled = false; m.renderOrder = 6; return m }, 8);
// trail from a sampler fn(time)->{a:Vector3,b:Vector3} over [t-len, t]
function trail(t, len, sampler, col, col2, a) { if (a <= .01) return; const m = TRAIL.get(); const pa = m.geometry.attributes.position.array; for (let i = 0; i < TSEG; i++) { const tt = t - len * i / (TSEG - 1); const s = sampler(tt); pa.set([s.a.x, s.a.y, s.a.z], i * 6); pa.set([s.b.x, s.b.y, s.b.z], i * 6 + 3) } m.geometry.attributes.position.needsUpdate = true; m.material.uniforms.col.value.copy(col); m.material.uniforms.col2.value.copy(col2); m.material.uniforms.a.value = a }
const beamMat = () => new THREE.ShaderMaterial({ uniforms: { col: { value: C('#fff') }, a: { value: 1 }, t: { value: 0 }, wob: { value: 0 } }, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide,
  vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: 'uniform vec3 col;uniform float a,t,wob;varying vec2 vUv;void main(){float y=vUv.y-.5+wob*.25*sin(vUv.x*40.-t*30.)*sin(vUv.x*3.14);float e=exp(-y*y*28.)+exp(-y*y*400.)*.8;float flick=.85+.15*sin(vUv.x*60.-t*50.);gl_FragColor=vec4(col*e*a*flick,1.);}' });
const BEAM = pool(() => { const m = new THREE.Mesh(new THREE.PlaneGeometry(1, 1), beamMat()); m.renderOrder = 6; return m }, 6);
function beam(p0, p1, w, col, a, t, wob = 0) { const m = BEAM.get(); const mid = p0.clone().add(p1).multiplyScalar(.5); const d = p1.clone().sub(p0); const L = d.length(); m.position.copy(mid); const x = d.clone().normalize(); const toCam = cam.position.clone().sub(mid).normalize(); const z = toCam.clone().sub(x.clone().multiplyScalar(toCam.dot(x))).normalize(); const y = z.clone().cross(x); m.quaternion.setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z)); m.scale.set(L, w, 1); const u = m.material.uniforms; u.col.value.copy(col); u.a.value = a; u.t.value = t; u.wob.value = wob }

