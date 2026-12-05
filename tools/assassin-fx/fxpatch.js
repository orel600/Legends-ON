
/* ---- assassin-fx patch (tools/assassin-fx): appended to the preview's engine.js at serve time ----
   renderFx() is renderCard() with the fighters and the arena taken out, so only the effect layers are
   drawn (the sample's own drawing code, unchanged). The camera stays still (no kick, punch zoom or shake),
   the full-screen grading is neutral, and every grading / camera value the sample WOULD have applied this
   frame is returned so the game can play it on its own camera and Lighting. `o.bg` is the backdrop colour
   (two passes, black and grey, give the alpha). */
export function renderFx(id, st, t, o) {
  if (!hero.ok) return null;
  const M = CLS.MOVES[id]; resetFrame();
  cam.position.set(...o.cam[0]); cam.lookAt(V(...o.cam[1])); cam.fov = o.fov; cam.updateProjectionMatrix(); cam.updateMatrixWorld(true);
  const tw = warp(id, t);
  window.__FXONLY = true;
  const pose = M.pose(tw, st); poseHero(pose); M.fx(tw, st, pose, API); poseHero(pose);
  let zoom = 0, kick = 0, wind = 0;
  for (const [h, b] of CLS.HITS[id]) {
    const a = t - h; if (a > 0) { zoom += (b ? .11 : .05) * Math.exp(-a * 9); kick += (b ? .55 : .25) * Math.exp(-a * 14) }
    const w = sm(h - .38, h - .02, tw) * (tw < h + .02 ? 1 : 0); wind = Math.max(wind, w * (b ? 1 : .6));
  }
  if (wind > 0 && !M.noWind) { post.ca = Math.max(post.ca, .12 * wind); post.con = Math.max(post.con, 1 + .12 * wind) }
  for (const [h, b] of CLS.HITS[id]) { const a = t - h; if (a > .02 && a < .035 + (b ? .1 : .05) + .08) { post.bloom = Math.min(post.bloom, 1.15); post.light *= .45; post.ca = Math.max(post.ca, .35) } }
  post.bri = Math.min(post.bri, 0) - .025 * Math.min(1, zoom * 12); post.con = Math.max(post.con, 1 + 1.0 * zoom); post.bloom = Math.min(post.bloom, 1.2);
  lookPost(t, CLS.HITS[id], st); if (LOOK.mode) patchAll();
  window.__FXONLY = false;
  const rec = { sat: post.sat, con: post.con, bri: post.bri, tint: '#' + post.tint.getHexString(), tintAmt: post.tintAmt, inv: post.inv, blur: post.blur, bloom: post.bloom, shake: post.shake, zoom, kick, light: post.light, lightCol: '#' + post.lightCol.getHexString() };
  // effects only: hide the hero (and its armour + daggers), the enemies, the arena floor, wall and Bulwark slabs
  hero.root.visible = false; for (const w of hero.weapons) w.grp.visible = false; for (const e of enemies) e.visible = false;
  floor.visible = false; scene.traverse(n => { if (n.isMesh && n.geometry?.type === 'CylinderGeometry' && n.material?.side === THREE.BackSide) n.visible = false });
  slabN = 0;
  Object.assign(post, { imp: 0, spd: 0, inv: 0, ca: 0, wob: 0, sat: 1, con: 1, bri: 0, tintAmt: 0, blur: 0, light: 0 });
  const bg0 = scene.background; scene.background = new THREE.Color(o.bg); CC.uniforms.vig.value = 0;
  flushFrame(); composer.render();
  scene.background = bg0; CC.uniforms.vig.value = .55; hero.root.visible = true; floor.visible = true;
  const px = p => { const v = p.clone().project(cam); return [(v.x * .5 + .5) * RW, (1 - (v.y * .5 + .5)) * RH] };
  const A = V(...o.anchor), a0 = px(A), a1 = px(A.clone().add(V(0, 1, 0)));
  return { png: renderer.domElement.toDataURL('image/png'), rec, anchorPx: a0, pxPerUnit: Math.hypot(a1[0] - a0[0], a1[1] - a0[1]) };
}
