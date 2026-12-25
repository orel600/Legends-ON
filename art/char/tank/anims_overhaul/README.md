# Tank overhaul animations (9.12.2026)

- `Tank_Walk` replaced: 124544647971098 (LegendsOn group, Approved). Old: 92819741267989 (a short shuffle).
- Built with the rig-animator skill on a copy of `ServerStorage.Models.Characters.TankRig`, in an empty Baseplate
  (`baseplate.project.json`, never the live place): `anim.py scan` -> `tank.json`, `anim.py gait --style walk --arms none`
  -> `walk.json`, bake (checks passed: no foot slide, loop seam 3.4 deg), push.
- The arms are not animated by the gait: every keyframe carries the Tank_Idle rods-up hold (frame 0 of 71869121644702),
  so the walk keeps the rods steady, as SteadyArms/HoldFromIdle expect.
- `poses_to_rbxmx.py` turns the pose dump into the uploaded `.rbxmx`; upload with `art/char/tank/upload_group.py`
  (now also `.rbxmx` -> Animation).
- Kept on purpose: Tank_Idle, Guard, all TN1-8 attack clips (Orel's picks, Hit markers untouched) and the shared
  Superhero run (Nir's pick for every hero).
- Evidence: `walk_old_vs_new_side.jpg` (left new, right old), `Tank_Walk_v2.png` (contact sheet).
