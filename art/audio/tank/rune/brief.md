# Tank rune VFX: sound brief (sfx-designer full mode)

Interview: Orel delegated design decisions to the coordinator; answers taken from the coordinator's
brief (12-09) and the approved TN picks, recorded here instead of asking.

- What: the sound of each NEW visual layer of the Tank's rune look (style C, Neon Toon look 2, void set):
  rune circle stamp, black core orb, the swelling dome that cools to cyan, light pillars and streaks,
  glyph bursts, the 2 inverted frames, Titan's 4 lashes, the guard and Bulwark held circles.
  Hook chain and parry stun are already voiced by the picked TN5 / TN3 clips (chain_throw/latch/pull,
  stun) and the overhaul layers; reused, not remade.
- Feeling: a heavy armoured giant whose rods stamp void runes into the ground: weight first, magic second.
- Style: anime / cinematic ability (style-cinematic-ability.md), restrained so the picked TN clip stays
  the identity of each move (these are layers UNDER it, never instead of it).
- Use and loudness: in-game, Roblox, 48 kHz mono OGG at phone loudness (sfx.deliver roblox), layer
  volumes set 4-10 dB under the TN clip.
- Timing: one-shots fired by the VFX code at the exact moment each layer spawns (sync by construction);
  two loops for held states.
- Perspective: close, the player's own character, 3D positioned at the layer (RollOff 80 studs).
- Budget: no new paid generation. Sources = picked Tank clips + overhaul ElevenLabs clips (ours) +
  the skill's bundled CC0 / owner library.
