# Tank look spec: make the in-game Tank look like the 3D preview

Orel (2026-12-03): he loves how the Tank looks on the preview page (https://claude.ai/artifact/Sc2HcvDYjSyY4jdb1sv53L) and wants it to look exactly like that in the game, by any means.

Everything below is read from the page source (`fx3d.js` in this folder), so the numbers are exact. Reference frames: `look_ref.jpg` next to this file.

## 1. What the page actually renders

The model is not special. It is our own rig and texture; the look comes from material settings, three coloured lights, a dark arena, tone mapping and bloom.

| Part | Page source | Value |
|---|---|---|
| Body mesh | `assets/char/tank/char_tank_rig.fbx` (all `*_Att` helper meshes hidden) | the same rig as in the repo |
| Body texture | `assets/char/tank/char_tank_static_body_color.png` (1024x1024) | colour map only, no normal map |
| Body material | MeshStandardMaterial | roughness 0.75, metalness 0.10, no emissive |
| Height | rig as exported, feet on the floor | about 5.75 units tall; enemies about 4.1 |
| Rod mesh | `char_tank_weapon.obj`, one per hand | scaled X 2.6, Y 2.1, Z 2.6 (longer, thicker head than the raw OBJ) |
| Rod material `M_TankBlack` | grip and bands | colour #0C0B10, metalness 0.6, roughness 0.35 |
| Rod material `M_TankIron` | shaft and studs | colour #3A3A44, metalness 0.9, roughness 0.30 |
| Rod material `M_TankPurple` | head / ball | colour #5A2EA8, metalness 0.3, roughness 0.4, emissive #2A0A60 at 0.6 (always glows a little) |
| Rod head aura | always on, every style | soft additive glow sprite at each ball, size about 1.4 units, style colour, alpha 0.55, slow pulse (sin, 7 rad/s, plus or minus 0.2 size) |

The style colour of the aura (and the hot tint on the rod metal during moves):
- A molten: main #FF2A10, hot #FFB070
- B void: main #8A2BFF, hot #C06BFF
- C blood runes: main #FF1A2E, hot #FFFFFF

## 2. Lighting (this is most of the look)

| Light | Colour | Strength | Direction |
|---|---|---|---|
| Hemisphere (sky / ground) | sky #8A7AA8, ground #120A10 | 0.7 | ambient |
| Key (directional) | #FFF0E8 warm white | 2.0 | from front-left-above: position (-6, 14, 10) toward origin |
| Rim 1 (directional) | #8A2BFF purple | 1.6 | from behind-right: (8, 6, -10) |
| Rim 2 (directional) | #FF1A2E red | 1.0 | from behind-left: (-10, 4, -6) |
| FX point light | per hit | up to 28, range 18 | only during impacts |

The purple and red back lights are what draw the silhouette: the shoulders, arms and head get a purple edge on one side and a red edge on the other, over a dark body.

## 3. Camera, tone and post

- Tone mapping: ACES Filmic, exposure 1.05. Colours are rich but highlights roll off; nothing on the body clips to white.
- Bloom: strength 0.9, radius 0.55, threshold 0.72 at rest. Only the rod heads, aura and FX bloom; the body does not.
- Vignette: 0.55, from 35% to 85% of the radius.
- Background and fog: #07050A, fog from 22 to 46 units. Floor: dark tiles about #17121A, roughness 0.92. Wall ring #1B1420.
- Camera: 38 degree vertical FOV, a 3/4 view slightly above the Tank.

## 4. How to match it in Roblox

### ARI (art)
1. Import the body with a SurfaceAppearance: ColorMap = `char_tank_static_body_color.png`. Add a flat RoughnessMap at about 0.75 (value 191/255) and a MetalnessMap at about 0.1 (value 26/255). Without a SurfaceAppearance, Roblox's default plastic looks flatter and lighter than the page.
2. Rods: same 2.6 / 2.1 / 2.6 scale as the page relative to the OBJ. Three materials:
   - grip #0C0B10, SmoothPlastic, Reflectance 0.1;
   - shaft #3A3A44 as Metal or a SurfaceAppearance with metalness 0.9, roughness 0.3;
   - head #5A2EA8 with a slight self-glow. Use a SurfaceAppearance with an emissive mask: EmissiveMaskContent white on the head, EmissiveTint #2A0A60 (or the style colour), and a low EmissiveStrength. Emissive masks are live in published games (https://devforum.roblox.com/t/emissive-masks-are-now-live-for-published-experiences/4357705). The fallback is a solid #5A2EA8 part plus the aura below. Do not use Neon: Neon turns reds pink (QUINN 3.12).
3. Rod head aura: a ParticleEmitter or BillboardGui glow on the ball attachment of each rod. Use the `glow.png` sprite, LightEmission 1, size about 1.4 studs scaled to the rig, Transparency about 0.45, and a slow size pulse. Its colour comes from the chosen style.
4. Keep the rig's proportions (no scale change to arms or shoulders), rods on the back out of combat and in the hands in combat (already the plan in art/tank-anims-v2).

### BOB (code, client only)
1. Arena lighting in `src/client/ArenaLook.luau` (or a new `TankLook` data table):
   - `Lighting.Technology = Future` (needed for coloured light on the body);
   - Ambient #2A2433, OutdoorAmbient #3A3048, Brightness about 2;
   - a ColorCorrection with Contrast 0.1 and Saturation 0.1.
2. Rim lights on the local hero, client side: two SpotLights on an Attachment behind the HumanoidRootPart, about 3 studs back and 2 up, pointing at the torso.
   - Purple #8A2BFF, Brightness about 3, Range 12, Angle 70, offset to the right.
   - Red #FF1A2E, Brightness about 2, Range 12, Angle 70, offset to the left.
   - Shadows off.
   - This is the closest Roblox match to the page's two back lights: Roblox has no per-character rim light. Budget: 2 lights per Tank. On low graphics, drop the red one.
3. Bloom while in the arena: BloomEffect Intensity 0.6, Size 24, Threshold 0.95, so that only the glowing rod heads and FX bloom, not the body.
4. Keep the existing per-hit FX light (one PointLight per effect).

### QUINN (check)
Put a Studio screenshot of the Tank in the arena next to `look_ref.jpg` from the same angle (3/4 view, slightly above). Mark PASS when you see:
- a dark body with a warm key light from the front;
- a purple edge on one side and a red edge on the other;
- glowing purple rod heads;
- no white clipping on the body.
Do the check on a phone too.

## 5. What is not on the page (do not add)
- No outline or Highlight around the character.
- No normal map and no extra armour pieces: the plain rig and texture only.
- No fog colour change on the body itself.
