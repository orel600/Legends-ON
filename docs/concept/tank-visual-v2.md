# Tank: מפרט מראה v2 (באותה רמה כמו Benchmark A)

**למי:** MAX, ARI, BOB ו-QUINN. ההסבר בעברית, והוראות הבנייה והבדיקה באנגלית.
**מבוסס על:** `docs/art/art-direction.md`, `docs/concept/benchmark-a-b-review.md` (הלקחים מ-Stormguard), `/mnt/project-files/tank/LOOK_SPEC.md`, `TankFXConfig`, `TankKitConfig.Visuals`, `HeroRimConfig`, `ArmorSetConfig` (הסט "Claude").
**מה לא משתנה (הבחירות של אורל):** TN1-TN8 כולם C. סט void בסגול-תכלת. נשק של שני מוטות ושרשרת. ניצוצות על הסט. צבע המתקפה הולך לפי צבע הסט (void = סגול).

---

## 1. הכיוון במשפט אחד

**"קיר שחור עם סדקי סגול."** הטנק הוא הגיבור הכי רחב והכי כבד. הוא בנוי מעיגולים וגושים, שריון שחור בשכבות, וקווי סגול חמים שזוהרים ביניהן. תכלת מופיע רק בנקודות קטנות של "לב": רונה אחת בחזה. אדום נשאר מוצק, בלי זוהר, כרונות דם קטנות.

## 2. שלוש אפשרויות שבדקתי (brainstorming)

| | אפשרות | יתרון | חיסרון |
|---|---|---|---|
| **A (ההמלצה)** | קווים זוהרים סגולים, תכלת רק בנקודות לב, אדום מוצק | הטנק נראה שונה מהלוחם (שהוא תכלת) כבר מרחוק. מתאים לסט void ולמתקפות הסגולות | סגול כהה פחות בולט מתכלת, לכן צריך את הגוון החם #C06BFF ולא את #8A2BFF |
| B | קווים זוהרים תכלת כמו אצל הלוחם, סגול רק על הנשק | הכי קריא על דשא | הטנק והלוחם נראים כמו אותו סט. זה שובר את הכלל של אורל: סגנון וצבע שונים לכל מחלקה |
| C | בדיוק כמו עמוד התצוגה (גוף בלי קווים, רק ראשי מוטות זוהרים) | אורל אהב את התצוגה | לא עומד בתקן של שריון כהה עם קווים זוהרים, והסט כבר עליו מאז 18.11 |

**ההמלצה: A.** היא שומרת על מה שאורל אהב בתצוגה (גוף כהה, תאורת קצה סגולה, ראשי מוטות סגולים זוהרים) ומוסיפה לו את התקן של Benchmark A.

## 3. חלוקת צבעים ובהירות

| שכבה | חלק מהגוף | צבע | הערה |
|---|---|---|---|
| כהה | 60-70% | void black #141018 (שריון), #1E1530 (בגד תחתון) | השריון מתכתי, הבגד מט |
| ביניים | 20-30% | void purple #3A2266 (בד, רצועות), עור, עור פנים | זה הפס שחסר בסיבוב הראשון של הלוחם (1.3). כאן הוא נבנה מראש |
| זוהר | מתחת ל-8% | קווים #C06BFF. נקודות לב #4DE8FF (פחות מרבע משטח הזוהר) | אותו hex כמו `TankFXConfig.Wraps.void.Hot`, אז השריון והמתקפה באותו צבע |
| אקסנט | מתחת ל-3% | אדום #B0122A מוצק | רונות דם (הקשר ל-TN C). בלי זוהר בכלל |

סה"כ שלושה גוונים (סגול, תכלת, אדום) ועוד שחור ולבן. עור ושיער לא נספרים.

## 4. צללית ועוגן

- **העוגן:** האמות הענקיות והמוטות. בקרב המוטות ביד, ומחוץ לקרב הם על הגב עם השרשרת. זה מה שצריך להיקרא בגודל של טלפון (גיבור בגובה של כ-150 פיקסלים).
- **הכתפיים:** כיפות עגולות גדולות, סימטריות (טנק = קיר, אין אסימטריה כמו אצל הלוחם), **בלי** קווים זוהרים. כך העין הולכת לאמות ולמוטות, לא לכתפיים.
- **רוחב:** כתפיים מעל 3.3 סטאדס (art-direction 2). הטנק הוא הרחב ביותר.
- **בלי:** קישוטים קטנים מ-0.15 סטאדס, וגם לא צורה גדולה שנייה שמתחרה באמות.

## 5. מה זוהר ומה מוצק

| זוהר (emissive mask, לא Neon) | מוצק |
|---|---|
| קווים דקים #C06BFF בין לוחות השריון (חזה, אמות, ירכיים) | כל השריון, הבגד והעור |
| ראש המוט: כדור משובץ שחור-סגול (הבחירה של אורל, 16.11), עם זוהר עצמי סגול | רונות אדומות #B0122A |
| רונה אחת בחזה: לב תכלת קטן | השרשרת (מתכת אפורה כהה) |
| הילת ראש המוט (קיימת, לפי LOOK_SPEC) | הכתפיים |

## 5א. הדרגה: הטנק v2 הוא Legendary

לפי `grades-visual-ladder.md` (התצוגה B, 1:1), כל מה שבמסמך הזה הוא **הדרגה העליונה (Legendary)**. הדרגות הנמוכות מורידות חלקים וגימור, בלי הקטנה:
- **Common:** הגוף עם הבגד התחתון בלבד.
- **Uncommon:** + האמות (כאן העוגן נכנס) והמגפיים.
- **Rare:** + חזה, ברכיים ושוקיים, והקווים צבועים בלי זוהר.
- **Epic:** הסט המלא (כתפיים, ירכיים, גב), הקווים זוהרים בחצי עוצמה, והניצוצות מתחילים.
- **ראשי המוטות:** כדור משובץ שחור-סגול (הבחירה של אורל) מ-Rare. ב-Common וב-Uncommon ראש מוט כהה חלק, כמו בתצוגה B.
- **Legendary:** + קסדה וגלימה, גוון ברונזה כהה על השריון וקווי זהב דקים, עוצמה מלאה, רונת התכלת והרונות האדומות, והילת המוטות.

לטנק אין מגן, כי הידיים תפוסות במוטות.

---

## 6. Build notes (English)

### ARI (art)
1. **Set "Claude" retint (pieces Chest, Back, Hip, Legs, Shoulders, Forearms):** shell base #141018, metalness 0.7, roughness 0.4 (StormguardV2 pattern: one shared SurfaceAppearance, ColorMap + EmissiveMask).
2. **Seams:** thin emissive lines in #C06BFF on Chest, Forearms and Legs only. Width: the same as the StormguardV2 chest seams (lines, never panels; see the pauldron band FAIL in the benchmark). Shoulders get NO seams. EmissiveTint white, colour comes from the ColorMap.
3. **Core points (cyan #4DE8FF):** one small chest rune only (the rod heads keep Orel's checker ball). Total cyan area under 1/4 of the glow area.
4. **Red runes #B0122A:** painted on the Forearms and Chest, at most 3 small runes, outside the emissive mask, roughness 0.5. Leave a gunmetal gap at least as wide as a seam between red and any glow line.
5. **Body map:** undersuit #1E1530 (cloth, roughness 0.85, metal 0) everywhere the set does not cover. No bare skin between pieces except the face and hands (the benchmark sleeve rule).
6. **Forearms = anchor:** scale the Forearm pieces x1.25 (AFTER 5d083cb: x1.15 lost to the shoulders); Shoulder + ShoulderCap x0.85; (X and Z, keep length). Shoulders stay as they are, plain domes.
7. **Weapon:** keep LOOK_SPEC grip #0C0B10 and shaft #3A3A44 (metal 0.9, rough 0.3). Head: **keep the black/purple checker ball (Orel's pick, 16.11)**, with the emissive tint from the colourway (void #8A2BFF). No Neon anywhere.
8. Budgets (art-direction 11): set T3 3,000 tris, 700 per piece; hero total 12,500; MeshParts 25. Legendary is the worst case.
9. **Grade-ready (grades-visual-ladder.md, B 1:1, no scaling):** this spec is the Legendary rung. Piece groups: Uncommon = Forearms + boots; Rare = Chest + knee + shin pieces (split from Legs); Epic = Shoulders, Hip, Back and the rest; Legendary = Helmet, Cloak, gold trims. Each piece must look finished without its higher-grade neighbours. Two masks: `Mask_Seams` (seams, Epic) and `Mask_Full` (seams + cyan points + red-rune cores, Legendary; red runes stay outside the glow, as in 4). Legendary: ColorMap swap = shell dark bronze #2A2014 + thin #B8862E edge lines on the forearm rims, chest-plate edge and helmet band only, under 3% of the front, no extra parts. Sparkles from Epic. Rod heads: plain dark (#1A1620, no checker) at Common/Uncommon, the picked black/purple checker from Rare. Body EmissiveStrength follows the grade (0 at Common-Rare).
10. **New pieces for loot:** Helmet (void, round dome, a single seam line, no face cover: eyes stay readable, T1.6) and Cloak (short, heavy, two panels, undersuit purple #3A2266 lining). No shield, no amulet or ring meshes.

### BOB (code/config)
1. `TankKitConfig.Visuals.ChainColor` 150,150,160 -> #3A3A44 (a light grey chain is a mid-light shape that competes with the rods; it becomes gunmetal).
2. `HeroRimConfig.ByClass.Tank`: arena keeps purple right (#8A2BFF, 3) and red left (2). **Town (not in a run, AFTER 5d083cb: rim invisible at 3): purple 8, red 5, Range 14, Angle 90, Back 2.5**; if still invisible, 12 once, then accept value separation. (Old note:) keep purple right (#8A2BFF, 3). Left red rim (#FF1A2E, 2): **arena only**. In town, swap it for purple #8A2BFF at 1.6 (red light over green grass reads brown/cream). If one rim per context is simpler, use purple 3 right + purple 1.6 left everywhere and keep red for the arena preset.
3. Set sparkles (Orel's pick, TankArmorFX): from Epic (B preview), at rest at most 8 particles/s, colour #C06BFF, off when VfxLibTier = 1 or saved graphics <= 3 (HeroRimConfig LowQuality rule).
4. Put the new look behind `BenchmarkLook` (like StormguardV2 via `BenchmarkWorn.Tank`), so QUINN can film BEFORE/AFTER on the same build.
5. Arena preset (`TankLookConfig`) stays: Bloom threshold 0.95, Contrast 0.1, Saturation 0.1.
6. The grade table and loot mapping are in `grades-visual-ladder.md` (BOB 1-6). The Tank is the first class wired to it. Sparkles and rod aura only at Legendary.

---

## 7. QUINN checklist (in-game, BEFORE next to AFTER)

**Shots needed:** (1) idle and run, town grass, gameplay camera; (2) the same in the arena; (3) TN1 combo; (4) TN8 Titan Slam x1 plus 0.25x; (5) TN2 guard held; (6) front close-up (face, chest); (7) VfxLibTier 1-3. Townsfolk and HUD hidden (round 3-4 lesson).

| # | Check | Pass when | Fix if it fails |
|---|---|---|---|
| T0.1 | Pick / spec match | Picked items not changed here (moves, VFX, kit) match their picks-page preview; the section 8 items match THIS v2 spec. **Any visible difference = FAIL** | Revert to the pick / the spec |
| T1.1 | Anchor | Forearms + rods read in a still at about 150 px hero height | Forearms x1.15 -> x1.25 |
| T1.2 | One dominant feature | Shoulders don't compete with the forearms | Shoulder scale x0.9 |
| T1.3 | Value bands | Dark 60-70%, mid 20-30%, glow under 8% | Retint the undersuit lighter (#2A1D45) if there is no mid band |
| T1.4 | Width | Tank visibly wider than the Warrior side by side | Shoulder X x1.1 |
| T1.5 | No bare skin | Only the face and hands show skin | Undersuit sleeve on the body map |
| T1.6 | Face | Eyes and brows readable in the close-up | Eye whites at least 6 px on the 1024 map |
| T1.7 | Deformation | No clipping in the Titan Slam spin and landing, at 0.25x | Split per bone or pivot from the joint |
| T1.8 | Feet | Boot soles on the floor in idle, run and landing | Offset per art-direction |
| T2.1 | Hues (hero) | On the hero: black, purple, the cyan chest rune, small solid red. No teal, no Warrior-cyan seams. TN FX are judged against their picks, not this line | Name the piece and retint it |
| T2.2 | Shell | Reads dark metal, not grey plastic | Metal 0.7, rough 0.4 |
| T2.3 | Seams | Thin #C06BFF lines, no panels, no bloom bands | Emissive strength down one step; line width x0.5 |
| T2.4 | Red solid | No red or pink glow anywhere on the hero | Move the red out of the mask |
| T2.5 | Cyan small | Cyan only at the chest rune; rod heads show the picked black/purple checker | Remove cyan from any other piece |
| T2.6 | Chain | Gunmetal, not light grey | ChainColor #3A3A44 |
| T3.1 | Town rim | Outline visible against the grass, no brown/cream edge | Left rim purple 1.6 in town |
| T3.2 | Arena rim | Purple edge right, red edge left, like look_ref.jpg | Rim brightness up one step |
| T3.3 | Hero vs VFX | The seams use the void purple of the TN attacks (`Wraps.void.Hot`). The TN1-TN8 FX stay 1:1 to Orel's picked C samples (void = purple + cyan, e.g. the TN8 rings): pick, keep | Seam colour = `Wraps.void.Hot`; never retint the FX |
| T3.4 | Sparkles at rest | At most 8/s, none at tier 1-3 | Rate down, tier gate |
| T3.5 | Guard (TN2) | The shield stays visible for its full duration, hero still readable | (Orel 12-03 rule) |
| T3.7 | Grades | G1-G8 from grades-visual-ladder.md pass for the Tank, filmed with `ArmorGradeOverride` Common..Legendary | Per the G line |
| T3.8 | Perf, 2 Tanks | 2 Tanks at Legendary plus a full wave, forced phone tier (VfxLibTier 1 + lowest graphics): avg FPS and worst frame within the Warrior benchmark numbers (60 fps / 19 ms worst) | Body 11,423 tris is over the 10k line: ARI cuts the body to under 10,000 |
| T3.6 | Budgets | Set under 3,000 tris; hero under 12,500; FPS 60 on PC, no drop at tier 1 | ARI decimates the heaviest piece |

**Must-pass four** (if time is short): T1.1, T2.1, T2.4, T3.1. Grades (T3.7) run after the Legendary look passes.

---

## Self-check (DANA)

1. **Does it answer the ask?** Yes: undersuit colour, armour pieces and anchor, dark shells, seam colour, three hues plus an accent, the weapon retint, the rim light, glowing vs solid, and a numbered checklist with a fix per line. All of Orel's Tank picks are kept.
2. **What's missing?** I haven't seen the current Tank in-game since the set retint, so T1.x is written from the configs and art-direction, not from a BEFORE video. QUINN's BEFORE take is the first step.
3. **Risk:** the purple seams (#C06BFF) are darker than the Warrior's cyan and may not read on bright grass. That is T2.3 and T3.1. If they fail twice, the fallback is to raise the emissive strength one step, not to switch to cyan (that is option B, which Orel's distinct-colours rule rules out).
4. **One open call for MAX:** whether to change the red left rim in town (BOB 2). I recommend changing it. The arena keeps Orel's preview look exactly.

---

## 8. מה כאן משנה בחירה: אומץ (המתאם, 12-05)

**אורל (12-05 10:03): אין סבב בחירות למראה v2 של המחלקות.** הוא אישר את תקן הבנצ'מרק לכל המחלקות, והחלטות העיצוב מואצלות. לכן כל השורות למטה **אומצו כמו שהן במפרט**, ונבנות לפי סעיף 6. אין צורך באפשרות משולבת.

- **שרשרת המוטות** (`ChainColor` אפור בהיר -> #3A3A44): הנשק "מוטות ושרשרת" נבחר (A).
- **האמות x1.15:** שינוי בצללית של הסט void שנבחר.
- **קווים סגולים במקום פסי התכלת של הסט:** הסט void נבחר בתור "סגול-תכלת".
- **קסדה וגלימה חדשות** (לסולם): חלקים שלא היו בתצוגה של הסט.

---

## 9. Shot list: Orel's before/after sample video (30-45 s)

Studio Play, real game place, real rig + set + weapon + VFX + sound. Townsfolk and HUD hidden. One fixed camera (benchmark cam, FOV 55, town spot), identical for BEFORE (`BenchmarkLook` false) and AFTER (true, Legendary). Output: BEFORE | AFTER side by side, full uncropped view, game audio, frame-checked.

| Time | Shot | Notes |
|---|---|---|
| 0-5 s | Idle | 3/4 front, full body |
| 5-12 s | Run | Run across the frame and back, same path both takes |
| 12-20 s | TN1 combo (3 hits) | On the training dummy |
| 20-30 s | TN8 Titan Slam | On the dummy group; the impact is fully in frame |
| 30-40 s | Grade strip (AFTER only, BEFORE side shows the old look still) | `ArmorGradeOverride` Common -> Legendary, 2 s each, idle front, the grade name on screen |
