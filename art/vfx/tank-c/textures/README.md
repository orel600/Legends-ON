# Tank style C textures (game copies)

White RGB with the shape in the alpha channel (the preview's greyscale maps, alpha = luminance), so the
ParticleEmitter / ImageLabel colour sets the hue.

| File | Size | Use | TankFXConfig.Textures |
|---|---|---|---|
| runecircle.png | single 256 | rune circle under impacts (SurfaceGui ImageLabel) | RuneCircle |
| runes.png | 4x4 flipbook | rune particles and armour motes (Grid4x4, Random) | Runes |
| smoke.png | 4x4 flipbook | black smoke (Grid4x4, OneShot) | Smoke |
| glow.png | single | soft glow | Glow |

Upload to the LegendsOn group (1009357979) as images, then put the IMAGE ids (not decal ids) into
`src/shared/Config/TankFXConfig.luau` -> `Textures`. Until then the ids are 0 and the code uses the
engine sparkle / smoke textures. Regenerate with `make_textures.py` (numpy + Pillow, writes greyscale
to tex/; convert to alpha as above).
