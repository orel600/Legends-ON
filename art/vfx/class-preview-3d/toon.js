// Anime-style 3D impact layer ("toon FX"), for the anime VFX options (Orel 12-04: "add animations like these, and
// remember we work in 3D"). Every main shape is a real VOLUME (swept mesh with thickness), cel-shaded with hard colour
// bands + an inverted-hull outline, so it reads from any camera angle. No flat cards as the main read.
// Roblox mapping (one per layer):
//   CRESCENT / CROWN / CUP / RING / SWIRL / SPIKES / LANCE = MeshPart (Blender mesh) + TweenService (Size, CFrame,
//     Transparency) + a scrolling erosion texture (SurfaceAppearance/Decal UV offset tween) for the dissolve;
//     the outline = a second, slightly bigger MeshPart with inverted normals in the outline colour.
//   star / ember accents = ParticleEmitter with a flipbook sheet; weapon smear = Trail; punch = ColorCorrection/Bloom.
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

export function makeToon(E) {
  const { THREE, V, C, TAU, clamp, lerp, eo, ei, sm, rng } = E;
  /* ---------- geometry: a swept tube with an elliptical cross-section (uv.x along, uv.y across the width) ---------- */
  function sweep(segU, segV, fn) {
    const pos = [], uv = [], idx = [];
    for (let i = 0; i <= segU; i++) {
      const u = i / segU, s = fn(u);
      for (let j = 0; j <= segV; j++) {
        const a = j / segV * TAU, ca = Math.cos(a), sa = Math.sin(a);
        const p = s.p.clone().addScaledVector(s.n, ca * s.w / 2).addScaledVector(s.b, sa * s.th / 2);
        pos.push(p.x, p.y, p.z); uv.push(u, .5 + .5 * ca);
      }
    }
    for (let i = 0; i < segU; i++) for (let j = 0; j < segV; j++) { const a = i * (segV + 1) + j, b = a + segV + 1; idx.push(a, b, a + 1, b, b + 1, a + 1) }
    const g = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2)); g.setIndex(idx); g.computeVertexNormals(); return g;
  }
  const frame = (pf, u, nHint) => { const e = .004; const t = pf(Math.min(1, u + e)).sub(pf(Math.max(0, u - e))).normalize(); let n = nHint.clone().sub(t.clone().multiplyScalar(nHint.dot(t))); if (n.lengthSq() < 1e-6) n = V(1, 0, 0); n.normalize(); return { t, n, b: t.clone().cross(n).normalize() } };
  const GEO = {};
  // crescent slash: an arc of radius 1 in the XZ plane, head (fat, bright) at u=1, sweeping from -arc/2 to +arc/2
  GEO.crescent = (() => { const arc = 2.7; return sweep(44, 10, u => { const a = -arc / 2 + arc * u; const radial = V(Math.cos(a), 0, Math.sin(a)); const s = Math.pow(Math.sin(Math.PI * u), .55) * (.3 + .7 * u); const w = .5 * s, th = .16 * Math.pow(Math.sin(Math.PI * u), .8) * (.4 + .6 * u); return { p: radial.clone().multiplyScalar(1 + w * .3), n: radial, b: V(0, 1, 0), w, th } }) })();
  // splash crown: spikes rising from a ring and curling outward (the reference's "spiky splash"), merged into one mesh
  function crownGeo(N, seed, hMin, hVar, out, wid, r0) {
    const r = rng(seed), parts = [];
    for (let i = 0; i < N; i++) {
      const th = i / N * TAU + (r() - .5) * .35, h = hMin + hVar * r(), o = out * (.7 + .6 * r()), w = wid * (.75 + .5 * r()), lean = (r() - .5) * .5;
      const rad = V(Math.cos(th), 0, Math.sin(th)), tan = V(-Math.sin(th), 0, Math.cos(th));
      const pf = u => rad.clone().multiplyScalar(r0 + o * Math.pow(u, 1.5) + o * .5 * Math.pow(u, 4)).addScaledVector(tan, lean * u * u).add(V(0, h * Math.sin(u * Math.PI / 2) - h * .25 * Math.pow(u, 5), 0));
      parts.push(sweep(10, 6, u => { const f = frame(pf, u, tan); return { p: pf(u), n: f.n, b: f.b, w: w * Math.pow(1 - u, .85) + .005, th: w * .32 * Math.pow(1 - u, .7) + .004 } }));
    }
    return mergeGeometries(parts);
  }
  GEO.crown = crownGeo(15, 7, .7, .75, .45, .36, .5);
  GEO.cup = crownGeo(11, 21, .28, .22, .85, .55, .45);
  // shock ring: a flat, thick band with a jagged outer edge (closed loop, uv.x around)
  GEO.ring = sweep(96, 6, u => { const a = u * TAU, rad = V(Math.cos(a), 0, Math.sin(a)); const saw = Math.pow((u * 16) % 1, 2.2); const w = .18 * (.55 + .45 * saw); return { p: rad.clone().multiplyScalar(1 + w * .35), n: rad, b: V(0, 1, 0), w, th: .06 } });
  // whoosh swirl: a thick ribbon spiralling up around +Y (wind wrapped around the impact)
  GEO.swirl = (() => { const pf = u => { const a = u * TAU * 1.3, R = .55 + .45 * u; return V(Math.cos(a) * R, 1.7 * u, Math.sin(a) * R) }; return sweep(64, 8, u => { const f = frame(pf, u, V(0, 1, 0)); const s = Math.pow(Math.sin(Math.PI * u), .6); return { p: pf(u), n: f.n, b: f.b, w: .42 * s * (.4 + .6 * u), th: .07 * s } }) })();
  // speed spikes: 3D spindles bursting out of the hit (upper hemisphere + a ring of flat ones)
  GEO.spikes = (() => { const r = rng(33), parts = []; for (let i = 0; i < 18; i++) { const th = r() * TAU, el = i < 12 ? .15 + r() * 1.1 : .02 + r() * .12; const d = V(Math.cos(th) * Math.cos(el), Math.sin(el), Math.sin(th) * Math.cos(el)); const L = .55 + .45 * r(), w0 = .07 + .05 * r(); const pf = u => d.clone().multiplyScalar(.25 + L * u); parts.push(sweep(6, 5, u => { const f = frame(pf, u, V(0, 1, 0).cross(d).lengthSq() > .01 ? V(0, 1, 0) : V(1, 0, 0)); const s = Math.pow(Math.sin(Math.PI * u), .5); return { p: pf(u), n: f.n, b: f.b, w: w0 * s, th: w0 * s } })) } return mergeGeometries(parts) })();
  // lance: a fat comet spindle along +Y, head at y=0 (u=0), tail to y=1
  GEO.lance = sweep(24, 10, u => ({ p: V(0, u, 0), n: V(1, 0, 0), b: V(0, 0, 1), w: .55 * Math.pow(Math.sin(Math.PI * Math.min(1, .12 + u * .88)), .5) * (1 - u * .7), th: .55 * Math.pow(Math.sin(Math.PI * Math.min(1, .12 + u * .88)), .5) * (1 - u * .7) }));
  const TRI = Object.fromEntries(Object.entries(GEO).map(([k, g]) => [k, g.index.count / 3]));

  /* ---------- cel material: hard bands (core / mid / edge), cel shadow, scrolling streaks, noise erosion, burn line ---------- */
  const VS = `uniform float hull,thick;varying vec2 vUv;varying vec3 vN,vV;
  void main(){vUv=uv;vec3 p=position+normal*hull*thick;vec4 mv=modelViewMatrix*vec4(p,1.);vN=normalize(normalMatrix*normal);vV=normalize(-mv.xyz);gl_Position=projectionMatrix*mv;}`;
  const FS = `uniform vec3 cCore,cMid,cEdge,cLine;uniform float hull,erode,tail,side,seed,b1,b2,glow,lineGlow,scroll,stripe,nScale,reveal,shadeMix;varying vec2 vUv;varying vec3 vN,vV;
  float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
  float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y);}
  void main(){
    if(vUv.x>reveal)discard;
    float n=vn(vUv*vec2(nScale,nScale*.3)+seed)*.6+vn(vUv*vec2(nScale*2.7,nScale*.9)+seed*1.7)*.4;
    float e=mix(n,1.-vUv.x,tail)*(1.-side*.45)+(1.-abs(vUv.y-.5)*2.)*side*.45;
    if(e<erode)discard;
    if(hull>.5){gl_FragColor=vec4(cLine*lineGlow,1.);return;}
    vec3 N=normalize(vN),Vv=normalize(vV);if(!gl_FrontFacing)N=-N;
    float f=1.-abs(dot(N,Vv));float l=dot(N,normalize(vec3(-.35,.85,.4)));
    vec3 col=f>b2?cEdge:(f>b1?cMid:cCore);
    if(l<-.1&&f<=b2)col=mix(col,cMid,shadeMix);
    if(stripe>0.){float s=fract(vUv.x*stripe-scroll+vUv.y*.35);if(s<.13&&f<=b2)col=cMid;}
    if(e<erode+.045&&erode>.01)col=cEdge;
    gl_FragColor=vec4(col*glow,1.);}`;
  function toonPair(geo) {
    const U = { cCore: { value: C('#fff') }, cMid: { value: C('#fff') }, cEdge: { value: C('#fff') }, cLine: { value: C('#000') }, hull: { value: 0 }, thick: { value: .04 }, erode: { value: 0 }, tail: { value: 0 }, side: { value: 0 }, seed: { value: 0 }, b1: { value: .5 }, b2: { value: .85 }, glow: { value: 1 }, lineGlow: { value: 1 }, scroll: { value: 0 }, stripe: { value: 0 }, nScale: { value: 7 }, reveal: { value: 1 }, shadeMix: { value: 1 } };
    const body = new THREE.Mesh(geo, new THREE.ShaderMaterial({ uniforms: U, vertexShader: VS, fragmentShader: FS, side: THREE.DoubleSide }));
    const HU = { ...U, hull: { value: 1 } };
    const hull = new THREE.Mesh(geo, new THREE.ShaderMaterial({ uniforms: HU, vertexShader: VS, fragmentShader: FS, side: THREE.BackSide }));
    const g = new THREE.Group(); g.add(body, hull); g.userData = { U, hull }; body.frustumCulled = hull.frustumCulled = false; return g;
  }
  const POOL = {}; for (const [k, n] of [['crescent', 8], ['crown', 3], ['cup', 3], ['ring', 6], ['swirl', 4], ['spikes', 3], ['lance', 2]]) POOL[k] = E.pool(() => toonPair(GEO[k]), n);
  let tris = 0;
  // class anime palette (set per class): main = class colour, hot = its bright partner, body/shade for style A
  let CP = { main: C('#22e6ff'), hot: C('#bff8ff'), body: C('#f4f8ff'), shade: C('#22e6ff'), line: C('#05040a') };
  // The 3 styles. A "ink splash": white cel volumes, class-colour shadow band, thick black ink outline (closest to the clip).
  // B "manga black": black core, class-colour band, white rim line, class-colour outline (our black-core-in-colour rule).
  // C "neon toon": black core, glowing class colour, white-hot edge, no outline, invert impact frames.
  function style(st, o = {}) {
    if (st === 'A') return { cCore: CP.body, cMid: CP.shade, cEdge: CP.main, cLine: CP.line, b1: .62, b2: .9, glow: .8, lineGlow: 1, thick: .045, shadeMix: 1, outline: true };
    if (st === 'B') return { cCore: C('#050307'), cMid: CP.main, cEdge: C('#ffffff'), cLine: CP.main, b1: .42, b2: .8, glow: 1.15, lineGlow: 1.5, thick: .035, shadeMix: 0, outline: true };
    return { cCore: C('#040206'), cMid: CP.main.clone().multiplyScalar(1.5 * (CP.cGlow ?? 1)), cEdge: CP.hot.clone().multiplyScalar(1.8 * (CP.cGlow ?? 1)), cLine: CP.main, b1: .3, b2: .7, glow: 1, lineGlow: 2, thick: .03, shadeMix: 0, outline: false };
  }
  // place one cel volume. o: {pos, q (Quaternion) or rot [x,y,z], scale (number|Vector3), erode, tail, side, reveal, stripe, scroll, seed, nScale}
  function put(kind, st, o) {
    const g = POOL[kind].get(); const U = g.userData.U, s = style(st, o);
    g.position.copy(o.pos); if (o.q) g.quaternion.copy(o.q); else g.rotation.set(...(o.rot || [0, 0, 0]), o.order || 'XYZ');
    if (typeof o.scale === 'number') g.scale.setScalar(Math.max(o.scale, .001)); else g.scale.copy(o.scale);
    for (const k of ['cCore', 'cMid', 'cEdge', 'cLine']) U[k].value.copy(s[k]);
    U.b1.value = o.b1 ?? s.b1; U.b2.value = o.b2 ?? s.b2; U.glow.value = s.glow * (o.glow ?? 1); U.lineGlow.value = s.lineGlow; U.thick.value = (o.thick ?? s.thick) / Math.max(.3, (typeof o.scale === 'number' ? o.scale : o.scale.x) * .35); U.shadeMix.value = s.shadeMix;
    U.erode.value = o.erode ?? 0; U.tail.value = o.tail ?? .5; U.side.value = o.side ?? 0; U.reveal.value = o.reveal ?? 1; U.stripe.value = o.stripe ?? 0; U.scroll.value = o.scroll ?? 0; U.seed.value = o.seed ?? 0; U.nScale.value = o.nScale ?? 7;
    g.userData.hull.visible = s.outline && o.outline !== false; tris += TRI[kind] * (g.userData.hull.visible ? 2 : 1); return g;
  }
  const qFromY = n => new THREE.Quaternion().setFromUnitVectors(V(0, 1, 0), n.clone().normalize());
  const qBasis = (x, y, z) => new THREE.Quaternion().setFromRotationMatrix(new THREE.Matrix4().makeBasis(x, y, z));
  /* ---------- composite layers ---------- */
  // crescent slash through `pos`: plane given by its normal; `dir` = where the head ends. Reveals over `sw` s, then erodes.
  function slash(t, t0, st, o) {
    const age = t - t0, life = o.life ?? .55; if (age < 0 || age > life) return;
    const sw = o.sw ?? .09, k = clamp((age - sw) / (life - sw));
    const nrm = o.normal.clone().normalize(), x = o.dir.clone().sub(nrm.clone().multiplyScalar(o.dir.dot(nrm))).normalize(), z = x.clone().cross(nrm).normalize();
    // geometry arc runs in XZ (local Y = normal); rotate so the head (u=1, angle +1.35) lands on `dir`
    const q = qBasis(x, nrm, z).multiply(new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), 1.35));
    let pos = o.pos; if (o.through) pos = o.pos.clone().sub(V(o.r, 0, 0).applyQuaternion(q));
    put('crescent', st, { pos, q, scale: V(o.r * (1 + .12 * eo(k)), o.r * (o.thick ?? 1), o.r * (1 + .12 * eo(k))), reveal: eo(clamp(age / sw)) * 1.02, erode: ei(k) * 1.05, tail: .65, side: .3, stripe: st === 'A' ? 0 : 5, scroll: age * 6, seed: o.seed || 1, nScale: 9 });
  }
  // the impact stack: crown + cup + 1-2 shock rings + speed spikes, oriented along `normal` (default up)
  function impact(t, t0, st, o) {
    const age = t - t0; if (age < 0) return; const s = o.size ?? 1, nrm = o.normal || V(0, 1, 0), q = qFromY(nrm), seed = o.seed || 3;
    const L = o.life ?? 1.0;
    if (age < L) { const k = age / L; const g = eo(clamp(age / .16)); put('crown', st, { pos: o.pos, q, scale: V(s * (.5 + .6 * g + .15 * k), s * (.2 + 1.0 * g) * (1 - .25 * k), s * (.5 + .6 * g + .15 * k)), erode: sm(.25, 1, k) * 1.05, tail: .55, side: .2, seed, stripe: st === 'C' ? 4 : 0, scroll: age * 3 }) }
    if (age < L * .8) { const k = age / (L * .8); const g = eo(clamp(age / .1)); put('cup', st, { pos: o.pos, q, scale: V(s * (.6 + 1.3 * g), s * (.3 + .6 * g), s * (.6 + 1.3 * g)), erode: sm(.15, 1, k) * 1.05, tail: .5, seed: seed + 5 }) }
    for (let i = 0; i < (o.rings ?? 2); i++) { const a = age - i * .07, RL = .55 + i * .15; if (a < 0 || a > RL) continue; const k = a / RL; const rq = q.clone().multiply(new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), i * 1.3 + seed)); put('ring', st, { pos: o.pos.clone().addScaledVector(nrm, .05 + i * .25), q: rq, scale: V(s * (.6 + (2.6 + i) * eo(k)), s * (1.4 - k), s * (.6 + (2.6 + i) * eo(k))), erode: sm(.3, 1, k) * 1.05, tail: 0, side: .4, seed: seed + i * 9, nScale: 18 }) }
    if (o.spikes !== false && age < .42) { const k = age / .42; put('spikes', st, { pos: o.pos, q, scale: s * (.6 + 2.6 * eo(k)), erode: sm(.2, 1, k) * 1.05, tail: .8, seed: seed + 2 }) }
    if (o.swirl && age < .9) { const k = age / .9; put('swirl', st, { pos: o.pos, q: q.clone().multiply(new THREE.Quaternion().setFromAxisAngle(V(0, 1, 0), -age * 7)), scale: V(s * (.7 + .8 * eo(k)), s * (.6 + 1.1 * eo(k)), s * (.7 + .8 * eo(k))), erode: sm(.1, 1, k) * 1.05, tail: .7, side: .3, stripe: 6, scroll: age * 5, seed: seed + 7 }) }
  }
  return { put, slash, impact, style, GEO, TRI, qFromY, qBasis, setPalette: p => { CP = p }, get CP() { return CP }, resetTris: () => { tris = 0 }, get tris() { return tris } };
}
