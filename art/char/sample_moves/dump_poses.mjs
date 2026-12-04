// Dump every move's pose(t, st) of a class preview module at 60 fps (ARI 4.12). Usage: node dump_poses.mjs <class> <st> <out.json>
class Vec {
  constructor(x = 0, y = 0, z = 0) { this.x = x; this.y = y; this.z = z }
  set(x, y, z) { this.x = x; this.y = y; this.z = z; return this } clone() { return new Vec(this.x, this.y, this.z) } copy(v) { this.x = v.x; this.y = v.y; this.z = v.z; return this }
  add(v) { this.x += v.x; this.y += v.y; this.z += v.z; return this } sub(v) { this.x -= v.x; this.y -= v.y; this.z -= v.z; return this }
  addScaledVector(v, s) { this.x += v.x * s; this.y += v.y * s; this.z += v.z * s; return this } multiplyScalar(s) { this.x *= s; this.y *= s; this.z *= s; return this }
  divideScalar(s) { return this.multiplyScalar(1 / s) } negate() { return this.multiplyScalar(-1) }
  lerp(v, k) { this.x += (v.x - this.x) * k; this.y += (v.y - this.y) * k; this.z += (v.z - this.z) * k; return this }
  lerpVectors(a, b, k) { return this.copy(a).lerp(b, k) } addVectors(a, b) { return this.copy(a).add(b) } subVectors(a, b) { return this.copy(a).sub(b) }
  length() { return Math.hypot(this.x, this.y, this.z) } lengthSq() { return this.x * this.x + this.y * this.y + this.z * this.z }
  normalize() { const l = this.length() || 1; return this.multiplyScalar(1 / l) } setLength(l) { return this.normalize().multiplyScalar(l) }
  dot(v) { return this.x * v.x + this.y * v.y + this.z * v.z } distanceTo(v) { return Math.hypot(this.x - v.x, this.y - v.y, this.z - v.z) }
  cross(v) { const { x, y, z } = this; this.x = y * v.z - z * v.y; this.y = z * v.x - x * v.z; this.z = x * v.y - y * v.x; return this }
  crossVectors(a, b) { return this.copy(a).cross(b) }
  setX(x) { this.x = x; return this } setY(y) { this.y = y; return this } setZ(z) { this.z = z; return this }
  applyAxisAngle(ax, a) { const c = Math.cos(a), s = Math.sin(a), k = ax.clone().normalize(); const d = k.dot(this); const cr = k.clone().cross(this);
    const r = this.clone().multiplyScalar(c).add(cr.multiplyScalar(s)).add(k.multiplyScalar(d * (1 - c))); return this.copy(r) }
}
const anyFn = () => new Proxy(function () {}, { get: (t, p) => p === Symbol.toPrimitive ? () => 0 : anyFn(), apply: () => anyFn(), construct: () => anyFn() });
const TAU = Math.PI * 2, V = (x, y, z) => new Vec(x, y, z);
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const lerp = (a, b, k) => a + (b - a) * k;
const eo = k => 1 - Math.pow(1 - k, 3), ei = k => k * k * k, eio = k => k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2;
const sm = (a, b, x) => { const k = clamp((x - a) / (b - a)); return k * k * (3 - 2 * k) };
const win = (t, a, b) => t >= a && t < b;
function kf(t, K) { if (t <= K[0][0]) return K[0][1]; for (let i = 1; i < K.length; i++) { const [t1, v1, e] = K[i]; if (t <= t1) { const [t0, v0] = K[i - 1]; const k = (t - t0) / (t1 - t0); return lerp(v0, v1, (e || eio)(k)) } } return K[K.length - 1][1] }
function rng(seed) { let s = (seed * 2654435761) >>> 0 || 1; return () => { s ^= s << 13; s >>>= 0; s ^= s >> 17; s ^= s << 5; s >>>= 0; return s / 4294967296 } }
const hero = { root: anyFn(), weapons: [], bones: {}, rest: {}, H: 5.5, ok: false };
const api = new Proxy({ THREE: anyFn(), V, TAU, clamp, lerp, eo, ei, eio, sm, win, kf, rng, C: () => anyFn(), PAL: { A: {}, B: {}, C: {} }, hero, enemies: [], poseHero: () => {} },
  { get: (t, p) => (p in t ? t[p] : anyFn()) });
const [cls, st, out] = process.argv.slice(2);
const mod = (await import('./' + cls + '.js')).default;
mod.setup(api);
const res = { cls, st, moves: {} };
const ser = o => { const r = {}; for (const [k, v] of Object.entries(o)) r[k] = v instanceof Vec ? [v.x, v.y, v.z] : v; return r };
for (const [id, M] of Object.entries(mod.MOVES)) {
  const frames = []; const n = Math.round(M.L * 60);
  try { for (let i = 0; i <= n; i++) frames.push(ser(M.pose(i / 60, st))) } catch (e) { res.moves[id] = { error: String(e) }; continue }
  res.moves[id] = { L: M.L, hits: (mod.HITS || {})[id] || [], frames };
}
res.idle = [0, .5, 1, 1.5, 2, 2.5].map(t => ser(mod.idlePose(t)));
(await import('fs')).writeFileSync(out, JSON.stringify(res));
console.log(cls, st, Object.entries(res.moves).map(([k, v]) => k + (v.error ? ' ERR ' + v.error : ' ' + v.frames.length)).join(' | '));
