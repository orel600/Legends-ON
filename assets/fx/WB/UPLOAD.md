# WB-B uploads (LegendsOn group 1009357979, as Images, not Decals)

Put each image id into WarriorFlipbookConfig in this order (Images = the plain sheets, Mirrors = *_mirror):
- WB_Cut1: WB_Cut1_0.png, WB_Cut1_1.png | mirrors WB_Cut1_0_mirror.png, WB_Cut1_1_mirror.png
- WB_Cut2: WB_Cut2_0.png, WB_Cut2_1.png | mirrors WB_Cut2_0_mirror.png, WB_Cut2_1_mirror.png
- WB_Finisher: WB_Finisher_0.png, WB_Finisher_1.png, WB_Finisher_2.png | mirrors *_mirror.png
Audio (art/audio/picked-attacks/game/): WB_windup_v1_game.mp3 -> WarriorFXConfig.Sounds.WBWindup,
WB_hit_v3_game.mp3 -> Sounds.WBHit.

## Floor-flat finisher (12-04, Orel: ground effects lie ON the floor)
- WB_FinisherAir (WarriorFlipbookConfig.Effects.WB_FinisherAir): WB_FinisherAir_0..3.png | mirrors WB_FinisherAir_0..3_mirror.png
- WB_FinisherGround (Effects.WB_FinisherGround, Images only, no mirrors): WB_FinisherGround_0..3.png
Once all 12 ids are in, the finisher plays Air (billboard) + Ground (flat on the floor) instead of WB_Finisher.
