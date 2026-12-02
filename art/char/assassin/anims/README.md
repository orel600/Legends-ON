# Assassin attack clips: first pass (ARI, 2.12.2026, local only, not uploaded)

Assassin part of the MAX 2.12 assignment. The clips are authored on the in-game assassin rig (`assets/char/assassin/char_assassin_rig.fbx`) with the warrior pipeline (`art/char/warrior/anims/`) plus `assassin_clips.py`.

They are built headless:
- `assassin_anims_run.py` (copy of `tools-lab/scripts/assassin_anims_run.py`), run via `mcp_call.py blender_python_exec`
- args: `repo`, `out`, `blend`
- a rebuild takes about 6 s

The format is the same as the Tank, Archer and Mage: one Full clip per action, plus `kfs/splits.json` (WindupEnd / ActiveEnd, clip-local seconds), a `.rbxmx` KeyframeSequence, Priority Action, 60 keyframes per second, and no root motion.

| Clip | Action | Length | WindupEnd | ActiveEnd | Notes |
|---|---|---|---|---|---|
| `Assassin_Stab1` | AssassinStab1 (0.10 / 0.10 / 0.05) | 0.25 | 0.10 | 0.20 | right reverse-grip slash, in → out |
| `Assassin_Stab2` | AssassinStab2 | 0.25 | 0.10 | 0.20 | the same with the left blade (exact mirror) |
| `Assassin_Stab3` | AssassinStab3 | 0.25 | 0.10 | 0.20 | right overhand stab, down into the target |
| `Assassin_Stab4` | AssassinStab4 | 0.25 | 0.10 | 0.20 | closer: both blades scissor out through an X |

- **Upper body only:** nothing in her kit slows her, so she keeps her full 1.15× walk under the clips.
- **Timings:** final (DANA): 0.10 / 0.10 / 0.05 per stab.
- **Short clips:** 15 frames each, with contact at frames 6–12. That's enough for these fast cuts.
- **Not made:** the LatchFourth pick and the other assassin actions.

## One continuous take (DANA 2.12, BOB fix/final-kit-timings @4b3449f)

The final timings (`docs/concept/kit-timings-final.md`) keep 0.10 / 0.10 / 0.05 per stab. DANA wants the four stabs to read as **one 1.0 s motion with four hit frames**.

So the four clips are cut from one chained take:
- **Exact joins:** each clip ends exactly on the pose the next one starts from. The junction pose sits halfway between stab n's strike end and stab n+1's windup.
- **No stop at the joins:** the segments into and out of each junction are linear, so the motion carries through.
- **Ends:** Stab1 starts from idle. Only Stab4 settles back to idle.
- **Join check:** across the exported KeyframeSequences, the Stab1→2, 2→3 and 3→4 joins differ by 0 on every Pose CFrame, and Stab4 ends exactly at rest.
- **Hand-off:** BOB's runtime hands a chained combo step over with a 0 s fade, so the joins are invisible. A chain that stops early settles from the junction pose.

The names and splits are unchanged.

## The blades

The BladeL model goes in the right hand and BladeR in the left. Each rides its hand Bone, with the rigged rest `Grip * (90, 0, 0)`. The blade's +Y runs up the hanging arm, so she holds them in a **reverse grip**, with the tip toward the elbow.

- With no wrist bend, a blade trails along the forearm. That's the reverse-grip slash used in Stab 1, 2 and 4.
- Stab 3 cocks the wrist with `rb` (a world direction for the right blade, with a weight and a max bend) to drive the point down and forward.
- `_steer` is the warrior's `blade_to` split per side: it rolls the forearm first, then bends the wrist within a limit.

The blades in the strips are preview proxies (`BladeProxyR/L`). They are not exported.

## Checks

- **Rest frames:** `rest_frames_AssassinRig.json` comes from the route B dump via `art/char/tank/anims/rest_from_dump.py`.
- **Round trip:** 0 position error and 0° rotation error on all 4 clips.
- **Stab 3 probe:** the blade lands exactly on its target direction (`tools-lab/scripts/assassin_probe.py`).
- **Renders:** `renders/strip_<clip>.jpg` shows the key poses. The top row is the front three-quarter view; the bottom row is the side view.

The working `.blend` is `C:\Orel claude\tools-lab\work\assassin_attack_anims.blend`, outside git.
