# Rigged visual-only character models: hosting design

Status: design, updated to ARI's studs import (BOB, 2026-11-17). Steps 1 and 2 are on `feat/rigged-visuals`, with the flags off.
Scope: player characters (`ModelSwap.applyCharacter`). Creatures can reuse the same path later.

## 1. What changes, and what does not

- **Visual only.** The rigged model replaces today's static `SwappedVisual` clone. It never takes part in physics, hits or server logic.
- **The hidden R15 avatar stays the authority.** It keeps its Humanoid, HipHeight, collisions, movement, `ActionState` and network ownership. Its parts stay invisible, exactly as now.
- **Opt-in per kit.** A `ModelSwapConfig.RiggedVisuals` flag is set per kit, all off by default. With a kit's flag on, its rig template is `RiggedModelNames[kit]` (for example `SwordFighterRig`), and the static template stays as the fallback. A template counts as rigged if it has **any `Bone` anywhere in the model plus a MeshPart**. Anything else keeps today's static path (scale to fit, a WeldConstraint on every part). In Studio with debug on, a kit whose flag is on but whose template is not detected as rigged logs a warning, so it cannot fall back silently.

## 2. The model under the character

ARI's studs import (warrior, 5.50 studs, facing -Z) contains:
- a `RootPart` (a Part) that carries the 17 R15-named **Bones as its children**, with a Motor6D from RootPart to the body (it drives the skin);
- one skinned MeshPart, the body: the Motor6D's Part1;
- 19 Attachments with short names (Root, Hat, Neck, LeftGrip, RightGrip, ...);
- an AnimationController with NO Animator;
- a Folder of 114 CFrameValues (the importer's pose data, ignored);
- **no Humanoid and no HumanoidRootPart.**

At spawn, `ModelSwap` does the following to the clone:

1. **Sets up the animator.** It **reuses** the import's AnimationController (it creates one only if there is none, and never a second one) and adds an `Animator` under it if one is missing. A Humanoid, if a template ever has one, is removed, because a second Humanoid inside a character competes with the real one.
2. **Applies today's visual settings (`makeVisual`).** Every part is unanchored, `CanCollide`, `CanQuery` and `CanTouch` are false, and every part is Massless.
3. **Places the model without scaling it.** With `RiggedScaleToFit = false` the studs export is not rescaled. `place()` only turns it to the avatar's facing and puts its bounding-box bottom on the hidden avatar's feet.

## 3. How it follows the HumanoidRootPart

- **One joint, not many.** A single `Weld` (`VisualRootWeld`) joins the **visual root** (Part1) to the character's HumanoidRootPart (Part0), with C0 taken from the placed pose.
  - The visual root is chosen in this order: a HumanoidRootPart, then **the root Part whose Motor6D drives the skinned body** (ARI's import), then the PrimaryPart, then the body itself.
  - A separate root is made invisible, non-colliding and Massless. The body is never hidden.
  - The import's own Motor6D (root to body) stays, so the Bones deform freely.
  - Any part with no joint at all is held to the visual root by a WeldConstraint.
- **Result.** The whole visual moves rigidly with the real root: walking, dashes, leaps, knockback, server `moveTo`. The Bones deform freely inside it.
- **Facing.** The visual follows the root's facing, as the static model does today.
- **Feet.** They stay on the avatar's feet because `place()` runs at the fitted height.

## 4. Animation (client)

A new client module, `CharacterAnimator`, runs on every client for every character. Nothing is sent to the server.

- **Movement, mirrored.**
  - It listens to the hidden avatar's `Animator.AnimationPlayed`.
  - For each track the default Animate script plays (idle, walk, run, jump, fall, climb, emotes), it plays the SAME Animation on the visual's Animator, copying Looped, Priority, speed and weight, and stops it when the source stops.
  - The Bones are R15-named, so the stock R15 animations drive them as they are. We write no movement state machine of our own.
- **Attack and state poses.**
  - `src/shared/Config/AnimationConfig.luau` maps each kit pick to its clips: per attack a Windup, Strike and Recover clip (Warrior: Combo "Three" hits 1-3, Special "Lunge", Charge "Spin" release), and per ActionState an Enter + Loop pair (Charging -> Whirlwind charge, Guarding -> Guard, upper body only).
  - The three phase clips play back to back off `AttackStarted`, each sped to fit the action's Windup / Active / Recovery. Hit-stop pauses them; an interrupt state (Stunned, Frozen, KnockedDown, Grabbed, Downed, Dead) stops them.
  - **Where the clips come from.** ARI's KeyframeSequences live in `art/char/warrior/anims/kfs/*.rbxmx` (tracked in git) and Rojo syncs them to `ReplicatedStorage.WarriorClips`.
    - **Studio only:** each client registers them with `KeyframeSequenceProvider:RegisterKeyframeSequence` (temporary local ids, nothing uploaded). Gated on `RunService:IsStudio()` and `AnimationConfig.StudioLocalClips`.
    - **Live:** only `AnimationConfig.AssetIds` (clip name -> uploaded id) is used. **It is empty until Orel approves an upload**, so live servers play movement only.
  - **Fallback.** An action with no playable clip (live today, or a pick with no clips such as Combo "Four" or Charge "Overhead") keeps the old behaviour: the Stormrend grip-weld swing.
- **Distance.** Characters beyond a camera distance stop animating. The local player's own character always animates.
- **Stormrend.** Its rest grip uses `ModelSwapConfig` `RigGripRotationDegrees` (44.59, -90, 0) on the rig. While a clip plays an attack (or the Charging state), the grip-weld swing / wind-back is off and only the trail runs; otherwise the swing plays as before.

## 5. Hit boxes

- **Nothing changes.** Every hit is decided by the server against the hidden R15 avatar. The server's overlap queries (`HitQuery`) include tagged combatants only, and the visual's parts are `CanQuery = false`, so a query can never return them.
- **Size and shape.**
  - The hit box is still the R15 avatar's body.
  - What players see is the visual, fitted to `CharacterVisualHeight`.
  - If a model is much wider than an R15 body (the tank), hits can look like near-misses at the silhouette edge. This is the same trade-off as today's static models: a readability matter for QUINN, not a change in rules.
- **Grabs, hooks, lifts.** They move the real root, and the visual follows through the single weld (section 3).

## 6. Weapons

- Hand weapons should follow the animated hand.
- With one skinned mesh, the hand is a **Bone**. The import's grip attachments use **short names** (`RightGrip`, `LeftGrip`), which `KitVisuals` already accepts, but they sit on the root, not on the hand Bones, so they do not follow the animation. A Weld cannot follow a Bone.
  - **Plan A:** a `RigidConstraint` with Attachment0 on the weapon grip and Attachment1 = the **RightHand / LeftHand Bone** itself. The grip offset is taken at rest as `bone:ToObjectSpace(gripAttachment.WorldCFrame)`. The weapon stays a Massless assembly. The open question is whether the constraint follows the ANIMATED pose (`TransformedWorldCFrame`) or the bind pose. Spike this first.
  - **Plan B (if A does not follow):** each client moves its local copy of each visible weapon to the grip's `TransformedWorldCFrame` every frame. This is cosmetic and cheap. The server keeps today's body-offset weld as the fallback.
- `KitVisuals.placement` already prefers a real Hand part or Grip attachment. Its rigged branch needs only the Bone case.
- `GripCorrectionDegrees` and the per-weapon rotations stay in `ModelSwapConfig`.
- Back-carried weapons (quiver, the tank's maces) can stay on UpperTorso offsets, or move to the UpperTorso Bone the same way.

## 7. Code that touches the visual today

| Code | Change needed |
|---|---|
| CameraOptions fade / first person | works on BaseParts: none |
| CombatFeedback flash / markers (adornee = the visual) | none |
| CharacterNightFill light | holder becomes the hidden UpperTorso (already the first choice) |
| `ModelSwap.characterAttachPart` | names may now resolve to Bones: add a part fallback |
| KitVisuals hand placement | add the Bone grip case (section 6) |
| Weapon VFX hooks, CrystalStaff motors | none |

## 8. Order of work, once ARI re-exports one kit

1. Hosting: the AnimationController (reused or created, plus an Animator) and the single root weld, behind `RiggedVisuals` (done, flags off).
2. Mirrored movement animation (done: `CharacterAnimator`).
3. The weapon-grip spike, Plan A against Plan B.
4. Attack and state poses, after Orel decides on the animation upload.

Each step is QUINN-tested on that one kit before the next kit switches over.
