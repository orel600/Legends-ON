# תוכנית סאונד לקטע הקולנועי של השער (גרסת וידאו v3c)

## סיכום לאורל (עברית)

- **מה זה:** תוכנית בלבד, בלי ליצור אף צליל, בלי לשלם ובלי מפתחות. לכל אפקט בסרטון יש פירוק ל-5 שכבות צליל, ולכל שכבה פרומפט מוכן באנגלית ליצירה ועוצמה מומלצת במיקס.
- **5 השכבות** (לפי המדריך שבחרת):
  1. מכה קצרה בהתחלה (transient)
  2. המנגנון, כלומר הצליל "המכני" של הפעולה (mechanism)
  3. הגוף המרכזי של הצליל (body)
  4. בס עמוק שמרגישים יותר משומעים (sub)
  5. הזנב, כלומר ההד והדעיכה (tail)
- **10 אפקטים**, לפי הסדר בסרטון: שליפת החרב מהאבן, תנופה, זריקה, מעוף, פגיעה בקריסטל, רטט, הדלקת האבנים, סדקים וקרן הפורטל, היד המקוללת, והכניסה לפורטל.
- **תזמונים:** רוב הזמנים במסמך הם הערכה. לפני שיוצרים צליל כלשהו, ARI יקבע כל צליל לפי הרגע האמיתי באנימציה.
- **בלי קולות:** אין לחישות ואין מילים, רק מרקמים כהים של פנטזיה.
- **עוצמות:** המספרים הם נקודת התחלה בלבד. במיקס הסופי בודקים שהשיא לא חורג.
- **הקלטה ביתית:** רק עם חפצי בית בטוחים (אבן, מפתחות, כפית, עור, בד).
- **שני מסלולים:**
  - **א. יצירה בכלי AI.** המדריך משתמש ב-OpenRouter, ששם משלמים לפי שימוש. **צריך את ה"כן" שלך לפני כל תשלום.**
  - **ב. מסלול חינמי:** ספריות צלילים חינמיות וסינתזה פשוטה (רשימה בסוף המסמך). אותן 5 שכבות עובדות גם כך. **התקנת תוכנה או פתיחת חשבון: רק בהחלטה שלך (דרך MAX).** כלים שעובדים בדפדפן, כמו jsfxr ו-ChipTone, לא צריכים לא התקנה ולא חשבון.
- **חשוב לדעת:**
  - הרשימה של הספריות היא הצעות בלבד, לא צלילים שכבר אושרו. לכל קובץ שנשתמש בו רושמים מאיפה הוא, מה הרישיון, ואיזה קרדיט צריך. אם אין את כל זה, יוצרים צליל דומה בסינתזה.
  - להעלות צלילים ל-Roblox זו העלאה מהמחשב החוצה, ולכן גם זה דורש את האישור שלך.
- **מה פתוח, להחלטתך:**
  1. מסלול א או ב (או שילוב).
  2. מה חשוב יותר: עוצמה קולנועית מלאה, או צליל קצר וקל שמתאים גם למשחק עצמו.
  3. הטון של היד המקוללת: מפחיד-כיפי או אפל יותר.

---

## Conventions (English)

- **Timeline:** 24 fps, 16.7 s. **Time t = (frame − 1) / 24**, so frame 1 = 0.00 s. Every timestamp below uses this formula.
- **Estimates:** frame numbers in the effect headers come from MAX's v3c cut list. The gem steps in effect 7 come from ARI's v3c build report (via MAX). Every other frame marked **≈** is a DANA estimate. ARI anchors all cues to the real animation events (descent, contact, grip, lift, portal crossing) before any audio is made. Until then, treat every timing as provisional.
- **Gain:** the mix levels are **starting points only**, as suggested peak levels **per layer** relative to full scale (dBFS). The loudest single layer, the crystal-impact transient, starts at -3 dBFS. Stacked layers sum louder than any one of them. The final mix needs headroom, a limiter or bus ceiling at -1 dBFS, and a **true-peak check** (at or below -1 dBTP) before export.
- **Subs:** "sub" layers are mono and below ~80 Hz. Keep them short, because phone speakers drop them and long subs muddy the mix. Every sub needs a matching body layer that carries the hit on phones.
- **Prompts:** written for a text-to-audio model. Each asks for a single isolated layer, dry unless the layer is a tail, so the layers can be mixed afterwards.
- **Nonverbal by default:** all textures are nonverbal dark fantasy. No spoken whispers, voices or words.
- **Pitch:** notes are relative ("-3 st" = pitched down 3 semitones in post).
- No real-world brand, game or film sound is referenced or copied.

---

## 1. Sword pull from the stone: f40–56 (1.63–2.29 s)

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Stone crack as the blade breaks loose | 0 | dry, sharp grit | f40 | -10 dB |
| Mechanism | Metal scraping against rock | rising +2 st over the pull | gritty, grinding | ≈f40–54 | -12 dB |
| Body | Heavy blade sliding free, low metallic ring | -3 st | dense, resonant | ≈f44–56 | -9 dB |
| Sub | Low thump as the stone releases | ~45 Hz | soft pressure | ≈f54 | -14 dB |
| Tail | Pebbles and dust falling | 0 | sparse, scattered | ≈f54–72 | -20 dB |

Prompts:
- T: `single sharp crack of solid rock splitting, close, dry, no reverb, 0.3 seconds`
- M: `long heavy steel blade scraping slowly out of stone, gritty grinding friction, rising tension, dry, 0.7 seconds`
- B: `massive ancient sword sliding free from rock, deep metallic ring, low resonant hum, dry, 0.6 seconds`
- S: `deep low frequency thump, soft sub bass pressure hit, no high frequencies, 0.4 seconds`
- Tl: `small pebbles and dust trickling onto stone floor, sparse, light room reverb, 1 second`

## 2. Wind-up: f56–126 (2.29–5.21 s)

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Grip tightening, leather and armour creak | 0 | small, close | f56 | -18 dB |
| Mechanism | Slow whoosh as the sword circles back | rising +5 st | airy, smooth | ≈f60–120 | -14 dB |
| Body | Building magical hum in the blade | rising +7 st, slow | tonal, shimmering | ≈f70–126 | -12 dB |
| Sub | Rising low drone (tension) | 35→60 Hz | smooth | ≈f80–126 | -16 dB |
| Tail | None (cut sharp into the release) | – | – | – | – |

Prompts:
- T: `leather grip tightening and light armor creak, close foley, dry, 0.4 seconds`
- M: `slow heavy sword swing whoosh, wide arc, rising pitch, smooth air, dry, 2.5 seconds`
- B: `magical energy charging inside a metal blade, tonal shimmering hum rising in pitch and intensity, fantasy, dry, 3 seconds`
- S: `low sub bass drone slowly rising in pitch, building tension, clean, no high end, 2 seconds`

## 3. Throw release: f126 (5.21 s)

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Sharp snap of release | +2 st | crisp | f126 | -8 dB |
| Mechanism | Fast cloth and arm whip | 0 | swishy | ≈f124–127 | -14 dB |
| Body | Energy burst leaving the hands | 0 | bright, airy | ≈f126–129 | -10 dB |
| Sub | Short punch | ~55 Hz | tight | f126 | -12 dB |
| Tail | Short air ripple | 0 | thin | ≈f127–132 | -20 dB |

Prompts:
- T: `sharp whip crack snap, very short, close, dry, 0.15 seconds`
- M: `fast cloth and sleeve whoosh of a throwing arm, quick, dry, 0.3 seconds`
- B: `burst of magical energy released, bright airy pop with sparkle, fantasy, dry, 0.4 seconds`
- S: `short tight sub bass punch, 55 hertz, no high end, 0.2 seconds`
- Tl: `brief air ripple fading out, thin, light reverb, 0.3 seconds`

## 4. Sword flight with air-pressure FX: f126–137 (5.21–5.67 s, 12 frames)

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | None (the release covers it) | – | – | – | – |
| Mechanism | Spinning blade "whum-whum" | Doppler, +3 st on approach | rhythmic | ≈f126–136 | -11 dB |
| Body | Air-pressure tear around the blade | rising | roaring, compressed | ≈f127–136 | -9 dB |
| Sub | Pressure swell | 40→70 Hz | building | ≈f130–136 | -14 dB |
| Tail | Cut sharp: 1 frame of silence (≈f137) before the impact at f138 | – | – | ≈f137 | – |

Prompts:
- M: `heavy spinning sword flying fast past the listener, rhythmic whum whum, doppler pitch rise, dry, 0.5 seconds`
- B: `violent air pressure tearing, compressed roaring wind rush building fast, dry, 0.5 seconds`
- S: `sub bass pressure swell rising quickly then stopping abruptly, no high end, 0.4 seconds`

## 5. Impact into the crystal: f138 (5.71 s), loudest moment

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Metal-on-crystal strike | 0 | glassy, sharp | f138 | -3 dB |
| Mechanism | Blade biting into crystal, crunch | -2 st | crunchy, splintering | ≈f138–140 | -8 dB |
| Body | Huge bell-like crystal ring | -5 st | tonal, ringing | ≈f138–150 | -6 dB |
| Sub | Big boom | ~40 Hz | heavy | ≈f138–142 | -6 dB |
| Tail | Long crystal shimmer and hall echo | 0 | airy, wide | ≈f140–190 | -16 dB |

Prompts:
- T: `extremely sharp metal sword striking hard crystal, glassy impact transient, close, dry, 0.2 seconds`
- M: `steel blade biting deep into crystal, crunching splintering glass texture, dry, 0.3 seconds`
- B: `giant crystal struck like a huge bell, deep tonal ringing resonance, fantasy, dry, 1.5 seconds`
- S: `massive cinematic sub bass boom, 40 hertz, short and heavy, no high frequencies, 0.6 seconds`
- Tl: `long crystalline shimmer decaying in a large stone hall, wide airy reverb tail, 2 seconds`

## 6. Vibration: f139–143 (5.75–5.92 s)

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | None (the impact covers it) | – | – | – | – |
| Mechanism | Blade quivering, rapid buzz | fast wobble ±1 st | buzzing, metallic | f139–143 | -12 dB |
| Body | Humming sword resonance | 0 | tonal | ≈f139–150 | -14 dB |
| Sub | Low tremor | ~35 Hz | wobbling | ≈f139–145 | -18 dB |
| Tail | Fades into the gem sequence | – | – | – | – |

Prompts:
- M: `sword embedded in stone quivering rapidly, metallic buzzing vibration with fast pitch wobble, dry, 0.5 seconds`
- B: `steady humming metal resonance slowly fading, tonal, dry, 1 second`
- S: `low sub bass tremor wobble, 35 hertz, no high end, 0.5 seconds`

## 7. Gem sequence lighting up: f142–175 (5.88–7.25 s)

Gem timing from ARI's v3c build report (via MAX); per-step gem counts ≈, ARI confirms.

21 front gems: 5 on the ring bottom (centre diamond, 2 pentagons, 2 squares), 12 diamond studs on the pillars (6 per pillar), 2 square insets at the pillar tops, 2 square insets on the step blocks. They light in a wave out from the crystal, one step every 3 frames:

| Step | Frame (s) | Gems | Count |
|---|---|---|---|
| 1 | f142 (5.88) | ring-bottom centre | 1 |
| 2 | f145 (6.00) | ring pentagons | 2 |
| 3 | f148 (6.13) | ring squares | 2 |
| 4–7 | f151, 154, 157, 160 (6.25–6.63) | 12 pillar gems, spreading up and down from crystal level | ≈3 per step |
| 8 | f163 (6.75) | pillar tops | 2 |
| 9 | f166 (6.88) | step insets | 2 |

9 steps, 21 gems, all lit by f166 and settled by about f175. One chime per step (9 chimes), with its layering scaled to the gem count: step 1 is a single clean chime, 2-gem steps get 2 slightly detuned chime copies, and ≈3-gem pillar steps get 3 copies, about +1 dB louder.

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Bright "tink" per step, stacked 1–3 copies by gem count | rising one scale step per step, 9 steps | crystalline | f142, 145 … 166 | -12 dB (pillar steps -11 dB) |
| Mechanism | Energy flowing along the ring between gems | rising | flowing, electric | f142–175 | -16 dB |
| Body | Warm chord swell under the sequence | rising +5 st | magical, airy pad (nonverbal) | ≈f145–180 | -12 dB |
| Sub | Gentle swell to the last gem | 40→55 Hz | soft | ≈f160–176 | -18 dB |
| Tail | Sparkle hang after the last gem | 0 | glittery | ≈f175–200 | -20 dB |

Prompts:
- T: `single bright magical crystal chime tink, clean, short, dry, 0.3 seconds` (generate one and pitch it per step, or ask for `a rising sequence of 9 crystal chimes, each one step higher, one every 0.125 seconds, 1.1 seconds total`)
- M: `magical energy current flowing along a stone ring, electric crackle and hum moving forward, rising, dry, 1.4 seconds`
- B: `warm mystical synth pad swelling and rising, airy, no voices, fantasy, soft, 1.6 seconds`
- S: `soft sub bass swell rising gently, no high end, 0.7 seconds`
- Tl: `fine glittering magic sparkles fading out, airy, light reverb, 1 second`

## 8. Ground cracks, rupture and portal beam: ~f181–300 (7.50–12.46 s)

Three beats inside one effect, all estimates: cracks (≈f181–220), rupture (≈f220–240), beam (≈f240–300). ARI anchors them to the cut.

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Sharp crack snaps, then one big rupture hit | 0, rupture -3 st | dry, splitting | cracks ≈f181+, rupture ≈f220 | -8 dB (rupture -5 dB) |
| Mechanism | Rock grinding and splitting, debris | slowly falling | gritty, crumbling | ≈f181–240 | -11 dB |
| Body | Portal beam roar shooting to the sky | rising +7 st on launch, then steady | huge, tonal plus noise | ≈f240–300 | -6 dB |
| Sub | Earthquake rumble into the beam's low drone | 30–50 Hz | rolling | ≈f181–300 | -9 dB |
| Tail | Beam hum settling, wind | 0 | wide, airy | ≈f290–320 | -16 dB |

Prompts:
- T: `series of sharp rock cracks snapping across stone ground, then one big rupture hit, dry, 1.5 seconds`
- M: `heavy rock grinding and splitting apart, crumbling debris and gravel falling, dry, 2.5 seconds`
- B: `massive magical energy beam erupting from the ground and shooting into the sky, rising roar becoming a sustained powerful tonal hum, fantasy, 2.5 seconds`
- S: `deep earthquake rumble rolling into a steady low drone, 30 to 50 hertz, no high end, 5 seconds`
- Tl: `sustained magical hum settling with soft swirling wind, wide reverb tail, 1.5 seconds`

## 9. The cursed hand: descent and grab: f313–364 (13.00–15.13 s)

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Grab impact: tight clench | -2 st | stony, leathery | grip frame ≈f355–364 (ARI anchors) | -6 dB |
| Mechanism | Creaking fingers, joints flexing | -4 st | creaky, stone and old wood | ≈f313–364 | -12 dB |
| Body | Dark descending whoosh with a nonverbal airy hiss | falling -7 st | ominous, breathy (no voice) | descent ≈f313–355 | -9 dB |
| Sub | Low dread drone, swelling to the grab | 30–45 Hz | dark | ≈f313–364 | -12 dB |
| Tail | Reversed dark shimmer after the grab | 0 | reversed, reverberant | ≈f364–375 | -18 dB |

Prompts:
- T: `huge hand clenching shut on something, tight impactful grab, stone and leather texture, dry, 0.3 seconds`
- M: `giant stone fingers creaking and flexing, slow joint creaks, cursed and old, dry, 2 seconds`
- B: `dark ominous descending whoosh with a low airy hiss, falling pitch, dark fantasy, nonverbal, no voices or whispers, not too scary, dry, 1.8 seconds`
- S: `low dark sub bass dread drone swelling, no high end, 2 seconds`
- Tl: `reversed dark magical shimmer fading away, nonverbal, no voices, reverberant, 0.5 seconds`

Note: a Roblox audience includes young players, so keep it "spooky", not horror (no screams, no voices).

## 10. Carry and entry into the portal: f364–386, gone at f386 (15.13–16.04 s)

| Layer | Source idea | Pitch | Texture | Timing | Mix |
|---|---|---|---|---|---|
| Transient | Portal "swallow" pop at disappearance | 0 | deep, clean | f386 (portal crossing, ARI anchors) | -5 dB |
| Mechanism | Fast upward whoosh of the carry (lift) | rising +5 st | airy | ≈f364–384 | -10 dB |
| Body | Portal hum growing louder as they approach | rising | tonal | ≈f364–386 | -8 dB |
| Sub | Suction pull ending in a drop | 50→30 Hz | vacuum | ≈f376–388 | -10 dB |
| Tail | Soft hum fading to silence by the end | 0 | soft | ≈f386–end | -22 dB |

Prompts:
- T: `deep clean magical portal swallow pop, someone vanishing into a portal, dry, 0.3 seconds`
- M: `fast upward whoosh, being lifted and carried through the air, rising pitch, dry, 0.9 seconds`
- B: `magical portal hum growing louder and more intense on approach, tonal, fantasy, dry, 1 second`
- S: `sub bass vacuum suction pull dropping in pitch, no high end, 0.5 seconds`
- Tl: `soft magical hum fading to silence, light reverb, 0.6 seconds`

---

## Free / no-cost path (alternative to paid generation)

The same 5-layer method works with free sources.

**This list is suggestions, not cleared assets.** For every file actually used, record its exact source (URL or pack name), its licence, and any attribution it requires. If any of these is missing or unclear, use a synthesized substitute instead. CC0 is easiest. CC-BY needs a credit line. Avoid "NonCommercial" files, because the game may earn later.

| Source | What it gives | Notes |
|---|---|---|
| Freesound.org | Large library of recorded sounds (stone, metal, whoosh, crystal) | Needs an account. Licence per file (CC0 / CC-BY / CC-BY-NC): filter by licence |
| Sonniss "GDC Game Audio Bundle" | Large professional packs, released yearly | Free and royalty-free for games per its licence. Big downloads |
| Kenney.nl audio packs | Small UI, impact and sci-fi packs | CC0. Mostly short and simple |
| OpenGameArt.org | Mixed game sounds | Licence varies per file |
| Roblox Creator Store audio | Sounds already licensed for Roblox | Free, but inserting assets via Studio MCP (`insert_asset`) needs Orel's yes |
| Audacity | Editing: pitch shift, layer, fade, EQ | Free (install). Enough to build all 5 layers from raw sounds |
| jsfxr / ChipTone | Quick synthesized hits, pops, tinks | Free, in the browser. Good for transients and gem "tinks" |
| Vital (free tier) or Surge XT | Synth for subs, drones, rising hums | Free (install). Subs and drones are easy to synthesize |
| Phone foley recording | Real scrapes, creaks, cloth whooshes | Free. Safe household items only: a stone or brick dragged on a tile, old keys or a spoon scraped on stone, leather and cloth |

**Installing any program or creating an account is Orel's call (through MAX); browser tools like jsfxr/ChipTone need neither.**

Rough split: transients and subs are easy to synthesize; mechanism and texture come best from libraries or foley; bodies and tails can come from either.

---

## Open for Orel (through MAX)

1. Path A (AI generation, paid per use, needs a yes), path B (free), or a mix.
2. Target: a full cinematic mix for the preview video only, or also short, light versions for the in-game gate. In game, each sound is a separate Roblox upload, which also needs a yes.
3. Tone of the cursed hand: spooky-fun or darker (nonverbal either way).

## Self-review (DANA)

1. **Does it answer the brief?** Yes: every effect from MAX's list has 5 layers with source, pitch, texture, timing, a prompt and a mix level, plus a free path. Nothing paid is assumed.
2. **What's missing?** All ≈ timings are estimates, mainly the sub-beats in effect 8 and the grip frame in effect 9. The gem steps in effect 7 come from ARI's v3c build report (via MAX); the per-step gem counts are ≈ and ARI confirms them. ARI anchors every cue to the real animation events before any audio is made. There is no music bed; that is a separate question.
3. **Risk:** the mix levels are starting points only. They should be checked by ear on a phone and on headphones, with a true-peak check on the final mix. On phones, subs vanish and the body layers must carry each hit.
