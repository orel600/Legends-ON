# AI-generated weapons, VFX and combat animations: assessment

Answer to Kat's request in #claude-kat (17 Nov 2026). Assessment only: nothing here changes the shared game or its art direction.

## Short answer

The video's result (glowing weapon with spiral particles, an enemy with attacks and reactions) is reachable with what we already have. Most of it does not need a mesh generator or an AI animation tool. The "one Lua installer does everything" claim is the weak part.

## What each piece really is

| Piece | How we can make it | Already done in Legends ON? | Needs upload / money? |
|---|---|---|---|
| Weapon shape | Built from parts in code (a "builder" module), low-poly style | Yes: Stormrend, Stormstring, Storm Maces, Crystal Staff, Twin Hooks builders | No |
| Weapon mesh (detailed) | Tripo or NOVA mesh, refined by ARI in Blender, imported to Studio | Partly (armor set, trees) | Yes, a mesh upload (Orel's yes) |
| VFX (glow, spiral, trail, impact) | ParticleEmitter, Beam, Trail, PointLight; authored in VFX Studio or set from code | Yes: CombatKit authored in VFX Studio | No |
| Enemy model | Parts in code, or a mesh like the weapon | Yes: W1-W10 creatures are code-built | No (parts) |
| Enemy actions (attack, dodge/block, hit, death) | Code tweens on the body + telegraphs, or real animation clips | Yes: telegraphs, charge, leap, guard; reactions are code | No |
| Character attack animations | KeyframeSequences made in Blender (ARI) or authored as keyframes | Yes: 24 warrior clips, Studio only | Yes: to play in the live game each clip must be uploaded and owned by the game's owner |
| "Lua installer" for Studio | A script that creates the instances | Not used, on purpose | No |

## Constraints that matter

1. **Animation ownership.** A live Roblox game only plays animations owned by the game's owner (Orel's account or group). AI-made clips still have to be uploaded under that owner. In Studio we register them locally (`AnimationConfig.StudioLocalClips`), which is why the warrior's new attacks show in Studio only.
2. **Rigs.** A generated clip only works on the rig it was made for. Our characters use custom rigs that copy R15 tracks (`docs/tech/rigged-visuals.md`). Clips made for another rig need retargeting in Blender, so there's no drag-and-drop.
3. **Generated meshes.** Tripo-style meshes are often too dense and not low-poly. ARI's pass in Blender (decimate, flat shading, palette) is needed to match `docs/concept/art-style.md`.
4. **Files are the source of truth.** An installer script that builds things inside Studio breaks this rule: what it makes is not in git. The same result as a Rojo builder module is reviewable and safe.
5. **Phones.** Keep each weapon to roughly 2-3 emitters with low Rate and short Lifetime, no ParticleEmitter on every hit for every player, and one PointLight per weapon at most. Test on a real phone before keeping an effect.

## What we can do now with no new tools

- Weapon + VFX: fully, in code (a builder module plus VFX Studio). This is the same path as Stormrend.
- Enemy with attack, block, hit and death: fully in code (tween-based body motion + telegraphs). No clips needed.
- Real character attack animations: ARI in Blender, Studio-only until Orel approves the upload.

## Proposed small demo (isolated, no uploads, no cost)

In Nir's practice place (`roblox-learn`), not the shared game:

1. **One weapon**: "Ember Glaive", built from parts by a builder module, low-poly, with 3 effects: a spiral of embers along the blade (Beam + 2 emitters), a swing trail, and an impact burst.
2. **One enemy**: "Cinder Brute", code-built, with 4 actions as code animations: a telegraphed slam (red circle), a block stance that reduces damage, a hit flinch, and a death collapse.
3. **Measure**: particle count and frame time in Studio, plus one test on Nir's phone.
4. **Report**: screenshots or a short clip, and what it would take to move it into Legends ON (who owns which files).

Estimated effort: one session of about 2 hours, plus a phone check by Nir.

What the demo deliberately skips: real keyframe animation clips (they need an upload decision) and generated meshes (they need ARI's pass and an upload).
