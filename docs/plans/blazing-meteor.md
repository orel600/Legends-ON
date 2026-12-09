# Blazing Meteor (Mage, Lv 30): office-hours plan

## Gate
1. **Player problem:** the Mage's Lv 30 skill is already "Meteor" (ClassMageMeteor), but what players see today is the
   placeholder from ClassSkillFX: a 3-stud dark ball sliding down from 42 studs and a small puff. The picked MG8
   flipbook look is switched off (MageFXConfig.Enabled = false). The top-level skill of the class looks the weakest.
2. **Smallest version:** rebuild the look and sound of the existing Meteor, no new button, no new skill id, no save change.
   One small logic rule on top (below).
3. **Quality bar:** must read as a movie shot on a phone: sky glow, burning rock with a trail, impact flash, shockwave,
   debris, a burning crater that shows the hit area. If it can't beat the Tank TN rune VFX, shrink it.
4. **Cost:** 0 credits (textures from the vfx-designer library, sound built locally with sfx-designer from CC0 + synth).
   Phone: a fixed part budget (under ~25 parts, under ~250 live particles, Low graphics halves both). Sound upload to
   the LegendsOn group only after Nir types his yes.
5. **Ownership:** open-world skill (class skills are off in Orel's arena). Class VFX is Orel's team's area: Orel's
   Claude gets one Slack heads-up before the build.
6. **Risk:** phone fps during the impact; MageFX turning on later and drawing a second meteor (MageFX.drawsArea skips it
   only when MageFX is enabled, so the two never draw together); balance of the new bonus.
7. **Alternatives:** (a) a brand-new 4th Mage skill: duplicates the Meteor that already exists, so no. (b) turn MageFX
   MG8 on: blocked by the 1:1 gate MAX set, and it is a flat billboard, not a falling rock.

## Verdict: SHRINK to "rebuild the existing Meteor, movie-level"

## Plan
- **Goal:** the Mage's Lv 30 Meteor looks and sounds like the best skill in the game, and rewards combos.
- **What the player sees:**
  1. Cast: the sky above the target turns orange, a glowing warning circle the size of the real hit area spreads on the ground.
  2. Fall (1 s): a burning rock streaks in at an angle from high up, with a fire trail, embers and a growing roar.
  3. Impact: white-orange flash, a ground shockwave ring, rocks and sparks fly, short camera shake, deep boom.
  4. After: a glowing cracked crater with small flames stays ~2.5 s, showing where the ground burns.
- **Logic (no new server code):** SHATTER: +50% on Frozen or Rooted monsters (Rune Prison / Mage cold), using the
  existing VsStatus rule; a direct hit on a Frozen monster already breaks the ice (CoopService). Combo chain:
  Gravity Well pulls them in -> Rune Prison roots them -> Meteor shatters them (+40% in the centre already).
- **Files:** src/shared/Config/ClassSkillConfig.luau (Meteor effect + description), a new
  src/shared/Config/MeteorFXConfig.luau (all look numbers), a new src/client/VFX/MeteorFX.luau (the look),
  src/client/ClassSkillFX.luau (meteor handler calls MeteorFX), SoundConfig (the new sounds, after upload).
- **Assets:** fire, smoke, spark, shockwave and crack textures from the vfx-designer library (0 cost; uploaded with
  the sounds after Nir's yes, or existing ids where they match). Sound: fall roar + impact boom, made locally, 0 cost.
- **Done when:** in Studio at 750x381: day and night look, 60 fps through the impact, 0 errors in output, a filmed
  cast from the caster's camera, and a 2-player check that the other player sees it too.
- **Left out:** new animation clip, the cinematic camera cut, damage numbers changes, arena use.
