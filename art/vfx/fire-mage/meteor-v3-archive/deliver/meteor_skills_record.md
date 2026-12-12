# Meteor Barrage benchmark: skill tools actually run (2026-12-12)

## rig-animator (casting animation FM5_Meteors, 1.6 s)
- scan (MageRig), sheet authoring, bake (contact sheet, motion picture, qa: all PASS), push to RigAnimations, film (take.film.mp4, front/back takes).

## blender-3d-modeler (single volcanic meteor FM_Meteor)
- bridge.py model mode: m3_slabs (molten core + 42 Voronoi crust slabs), m4_mats (crust/core materials), m5_chips (14 flakes, 3 trail fragments), m6_bake (1024 color/emissive/normal/rough).
- checkpoint save (slabs_v5, final_model), compare A/B, qa --contact --cheap final --craft hard --engine roblox: CONTACT PASS, CHEAP AUDIT PASS, CRAFT GATE (hard) PASS. 3,900 tris.
- Uploaded to LegendsOn group via upload_group.py (mesh + 4 maps).

## vfx-designer (entry + impact, Meteor5.luau)
- window.py, film.py marker/camera, rec.py calibrate, shoot.py via take.sh: 18 takes (t1..t17 ult camera, t18close side camera).
- qa.py motion: PASS (t14, t16, t17). qa.py picture t17: white 0%, saturation 0.35 PASS, coverage 11% (ref 13-42), near-black 28% FAIL (limit 30%, daylight test sky).
- qa.py compare A/B with refs: cmp_final_ref060.jpg (flight), cmp_final_ref068.jpg (impact).

## cutscene-designer
- Not run yet: camera kicks/grade are in Meteor5 (kick, grade, sky); the cut-in pass belongs to the barrage step, which is held.

## Verdict vs Flow refs
- Flight (060 crust, 067 trail): matches: dark fractured crust with bright fissures, turbulent flame envelope, long dark smoke trail, acceleration.
- Impact (068): partial: fire burst, dark smoke mushroom, molten fragments on arcs, rim shards, glowing cracks, residual fire. Missing: the tall vertical eruption column with many rocks thrown through it; shockwave not readable.
- Summon line from the staff reads as a flat glowing band in close-up (the brief forbids glowing cylinders): needs to become a thin torn stroke.
- Barrage NOT assembled (brief step 6 held until the single meteor passes).

## Fix cycle (coordinator decision, 2026-12-12): one bounded cycle, single meteor only
- vfx-designer (Meteor5.luau, previous version kept as studio/Meteor5_t17.luau):
  - 2b eruption column: narrow flame_wisp jet (rate 140 for 0.2 s, spread 7) + white-gold fireball core + dark smoke cap at column top; 16 crust chunks (FM_Meteor clones) thrown steeply up through it on ballistic arcs.
  - shockwave: 32 radial dust holders (was 20), faster and lit lighter, plus a low flame heat front racing ahead of the dust.
  - summon: the flat beam is gone. It is now a moving fire bolt (flame_wisp body + embers + short tapered trail), launched from the crystal on the clip's Hit (0.42 s), 0.26 s travel, ignition burst + light where the meteor is born; the meteor starts at 0.68 s.
- Takes: t19, t20 (ult camera), t21close (side camera). shoot.py + qa.py.
- qa.py picture t20: white 0%, saturation 0.42 (ref 0.24-0.40, under the 0.48 limit), near-black 28% FAIL (limit 30, daylight test sky). qa.py motion t20: FAIL, the picture is still for 0.25 s from 1.02 s (the meteor is small and far early in its fall).
- qa.py compare t17 vs t20 with ref068 (cmp_fix_ref068.jpg): B (new) wins. The two differences: a tall column with rocks flying through it, and a ground shockwave you can read.

## Verdict after the fix
- Closed: the eruption column with thrown rocks, the readable shockwave, and the summon is now a staff-driven moving bolt.
- Still open vs 068: the whole frame goes warm red (068 keeps cool dark surroundings and a grey ground); the dust wave reads red, not grey-brown; the burst is more fire mass than dark rock silhouettes. Gap narrowed, not fully closed.
