// Motion layer (Orel 12-04: "the animations we made for the Assassin, add them to every class, each with its own
// character"). Wraps a class module's MOVES so a move gets extra body motion on top of its own pose: offsets
// (hops, slides, flips, spins, levitation), skinned afterimages through fast motion, and dust/landing kicks.
// Each class passes its own spec per move, so the Archer reads acrobatic, the Mage floats, the Warrior swings his
// weight, the Tank shakes the ground. The look layer (engine looks) is separate and works on top of this.
//   spec[id] = { m(t, st) -> {dx, dy, dz, yaw, pitch, roll, crouch, lean, twist, liftR, liftL},
//                ghosts: [[t0, t1], ...], dust: [t, ...], slide: [[t0, t1], ...] }
//   opt = { ghost(st, pl) -> [colour, alpha, dark] }
export function applyMotion(E, MOVES, specs, opt = {}) {
  const { V } = E;
  for (const [id, sp] of Object.entries(specs)) {
    const M = MOVES[id]; if (!M || M.__motion) continue; M.__motion = true;
    const pose0 = M.pose, fx0 = M.fx;
    const pose = function (t, st) { const p = pose0.call(M, t, st); const o = sp.m ? sp.m(t, st) : {};
      const q = { ...p, pos: p.pos.clone().add(V(o.dx || 0, o.dy || 0, o.dz || 0)) };
      q.yaw = (p.yaw || 0) + (o.yaw || 0); q.pitch = (p.pitch || 0) + (o.pitch || 0); q.spinRoll = (p.spinRoll || 0) + (o.roll || 0);
      q.crouch = Math.max(0, (p.crouch || 0) + (o.crouch || 0)); q.lean = (p.lean || 0) + (o.lean || 0); q.twist = (p.twist || 0) + (o.twist || 0);
      if (o.liftR) q.liftR = Math.max(p.liftR || 0, o.liftR); if (o.liftL) q.liftL = Math.max(p.liftL || 0, o.liftL);
      if (o.hide) q.hide = true; return q };
    M.pose = pose;
    // the camera follows part of the extra motion and pulls back while the hero is in the air
    const cam0 = M.camAt ? M.camAt.bind(M) : () => M.cam; const fo = sp.follow ?? .6;
    if (sp.m) M.camAt = (t, st) => { const [c, g] = cam0(t, st); const o = sp.m(t, st); const d = V((o.dx || 0) * fo, (o.dy || 0) * fo, (o.dz || 0) * fo);
      const back = c.clone().sub(g).normalize().multiplyScalar(Math.max(0, o.dy || 0) * (sp.back ?? 1.2)); return [c.clone().add(d).add(back), g.clone().add(d)] };
    M.fx = function (t, st, ...rest) {
      fx0.call(M, t, st, ...rest); E.__ghosting = true;
      const pl = E.PAL[st]; const [gc, ga, dark] = opt.ghost ? opt.ghost(st, pl) : [pl.main, .35, false];
      for (const [a, b] of sp.ghosts || []) { if (t < a || t > b + .2) continue; const fade = 1 - E.sm(b, b + .2, t);
        for (let i = 1; i < 6; i++) { const tt = t - i * .04; if (tt < a) break; E.afterimage(pose(tt, st), gc, ga * (1 - i / 6) * fade, dark) } }
      // landings / take-offs: a ring of dust and a low smoke puff at the feet
      for (const [k, d] of (sp.dust || []).entries()) { const age = t - d; if (age < 0 || age > .9) continue; const f = pose(d, st).pos.clone().setY(.15);
        E.burst(t, d, { n: 9, seed: 500 + k * 7, pos: f, dir: V(0, 1, 0), spread: 1.4, hemi: true, speed: 5, drag: 4, grav: -1, life: .8, s0: .6, s1: 1.8, col: pl.smoke || pl.dark, kind: 'smoke', frames: 1, a: .7 });
        const rk = E.clamp(age / .35); if (rk < 1) E.ring(f.clone().setY(.08), .4 + 2.2 * E.eo(rk), pl.main, .5 * (1 - rk), .05) }
      for (const [a, b] of sp.slide || []) { if (t < a || t > b) continue; const f = pose(t, st).pos.clone().setY(.15);
        E.burst(t, Math.floor(t / .06) * .06, { n: 3, seed: 600 + Math.floor(t / .06), pos: f, dir: V(0, 1, 0), spread: 1, hemi: true, speed: 3, drag: 3, life: .6, s0: .5, s1: 1.4, col: pl.smoke || pl.dark, kind: 'smoke', frames: 1, a: .6 });
        E.burst(t, Math.floor(t / .06) * .06, { n: 2, seed: 700 + Math.floor(t / .06), pos: f, dir: V(0, 1, 0), spread: 1, hemi: true, speed: 6, drag: 3, grav: -10, life: .4, s0: .12, s1: .04, col: pl.hot, kind: 'ember', a: 1.2, stretch: 2 }) }
      E.poseHero(pose(t, st)); E.__ghosting = false;
    };
  }
}
