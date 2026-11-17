# Rigged visual-only character models: hosting design

Status: design, no code yet (BOB, 2026-11-17). Implementation follows ARI's first R15 re-export.
Scope: player characters (`ModelSwap.applyCharacter`). Creatures can reuse the same path later.

## 1. What changes, and what does not

- **Visual only.** The rigged model replaces today's static `SwappedVisual` clone. It never takes part in physics, hits or server logic.
- **The hidden R15 avatar stays the authority.** It keeps its Humanoid, HipHeight, collisions, movement, `ActionState` and network ownership. Its parts stay invisible, exactly as now.
- **Opt-in per kit.** A new `ModelSwapConfig.RiggedVisuals` flag is set per kit. A template counts as rigged only if it has a MeshPart with `Bone` descendants plus an `Animator`. Anything else keeps today's static path (scale to fit, a WeldConstraint on every part). A bad export therefore falls back by itself.

## 2. The model under the character

The imported template contains:
- one skinned MeshPart with R15-named Bones;
- the importer's Humanoid and Animator;
- a HumanoidRootPart;
- the R15 attachments.

At spawn, `ModelSwap` does the following to the clone:

1. **Applies today's visual settings (`makeVisual`).** Every part is unanchored, `CanCollide`, `CanQuery` and `CanTouch` are false, and every part is Massless.
2. **Removes the visual's Humanoid.** A second Humanoid inside a character competes with the real one: states, the name and health display, HipHeight, and joints breaking on death. It is not moved anywhere.
3. **Adds an `AnimationController`** and moves the importer's `Animator` under it. Skinned Bones animate under an AnimationController exactly as under a Humanoid.
4. **Scales and places the model (`place()`, unchanged).** `Model:ScaleTo` scales the mesh, the Bones and the joint offsets together, and the bounding-box bottom sits on the hidden avatar's feet.

## 3. How it follows the HumanoidRootPart

- **One joint, not many.** A single `Weld` joins the visual's HumanoidRootPart (Part1) to the character's HumanoidRootPart (Part0), with C0 taken from the placed pose.
  - Today every part gets its own WeldConstraint. On a rig that would pin the parts and fight the animation.
  - The visual's own internal root-to-mesh joint stays as imported.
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
  - An `AnimationConfig` table maps an action (or a Stormrend flavour) to its windup, strike and recover clips.
  - These clips play off the existing `AttackStarted` event, timed to the action's Windup and Active.
  - State loops come from the replicated ActionState: Charging, Guarding, Stunned, KnockedDown, Downed and Frozen.
  - **These clips are animation assets that must be uploaded, which needs Orel's yes.** Until then the table is empty and only movement plays.
- **Distance.** Characters beyond a camera distance stop animating. The local player's own character always animates.
- **Stormrend.** Its grip-weld swing stays on top of the animation until real attack clips replace it.

## 5. Hit boxes

- **Nothing changes.** Every hit is decided by the server against the hidden R15 avatar. The server's overlap queries (`HitQuery`) include tagged combatants only, and the visual's parts are `CanQuery = false`, so a query can never return them.
- **Size and shape.**
  - The hit box is still the R15 avatar's body.
  - What players see is the visual, fitted to `CharacterVisualHeight`.
  - If a model is much wider than an R15 body (the tank), hits can look like near-misses at the silhouette edge. This is the same trade-off as today's static models: a readability matter for QUINN, not a change in rules.
- **Grabs, hooks, lifts.** They move the real root, and the visual follows through the single weld (section 3).

## 6. Weapons

- Hand weapons should follow the animated hand.
- With one skinned mesh, the hand is a **Bone**, or a `RightGripAttachment` / `LeftGripAttachment` under one. It is not a part. A Weld cannot follow a Bone.
  - **Plan A:** a `RigidConstraint` between a grip attachment on the weapon and the hand Bone or grip attachment (a Bone is an Attachment). The weapon stays a Massless assembly. The open question is whether the constraint follows the ANIMATED pose (`TransformedWorldCFrame`) or the bind pose. Spike this first on ARI's export.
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

1. Hosting: the AnimationController swap and the single root weld, behind `RiggedVisuals`.
2. Mirrored movement animation.
3. The weapon-grip spike, Plan A against Plan B.
4. Attack and state poses, after Orel decides on the animation upload.

Each step is QUINN-tested on that one kit before the next kit switches over.
