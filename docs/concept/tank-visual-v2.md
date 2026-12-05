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

### ARI (art): FULL NEW BUILD
**Rule (Orel, 12-05 11:19, binding):** a FULL NEW BUILD to the Stormguard V2 standard. New clean body-fitted pieces, a real silhouette change, layered materials (never one flat colour), glowing seams in the class colour, big rounded plates, no holes, sane shoulders, a real headpiece. **No retint, no decimated or recoloured old set meshes** (the "Claude" set is reference only). Gate: an in-game screenshot beside the Warrior benchmark, same camera, must read as the same quality tier, or it goes back to ARI (never to Orel).

**General build rules:** every piece is fitted to the rig at rest (0% poke, no gaps to the body, no open back faces). Plates have a 2-segment bevel minimum with a painted light edge on top and a dark line under. Shoulders: the outer edge sits at most 0.6 studs past the upper arm at rest and never rises above the ear line. Anything that crosses a joint is split per bone or pivots from the joint. One MeshPart per piece, grouped by grade (below).

**Silhouette vs the Warrior:** the Warrior is squares on a triangle (one big right pauldron, cape, long blade). The Tank is a symmetric barrel with a low centre of mass: the widest hero, huge rounded forearms as the anchor, short heavy cape, round helmet. No tapered waist.

**Colours (3 + seam):** shell void black #141018 (plate face) with a painted bevel #2A2433; mid void purple #3A2266 (cloth, padding, cape lining); accent red runes #B0122A, solid. **Seam #C06BFF** (one cyan #4DE8FF chest rune only).

**Material layers:** L1 undersuit cloth #1E1530, rough 0.85, metal 0. L2 padding and straps #2A1D3A leather, rough 0.7. L3 plate shell #141018, metal 0.7, rough 0.4, painted bevel. L4 edge trim steel #3A3A44, metal 1, rough 0.3, on plate rims only. L5 seams, emissive mask.

**Pieces (new):**
| Piece | Shape | Grade |
|---|---|---|
| Gauntlets L/R (forearm + hand back) | the anchor: 3 stacked rounded rings, about 1.25x the old forearm width, one seam per ring | Uncommon |
| Boots L/R | heavy, rounded toe, thick sole on the floor | Uncommon |
| Chest | 2-layer rounded breastplate, chest rune, red runes on the lower plate | Rare |
| Knees L/R, Shins L/R | round knee caps over shin plates | Rare |
| Pauldrons L/R | rounded domes in 2 overlapping plates, symmetric, NO seams (so the gauntlets lead) | Epic |
| Back plate | rounded, with the 2 rod mounts and the chain hooks | Epic |
| Belt + Tassets | thick belt, 3 rounded tassets per side, split per leg | Epic |
| Thighs L/R | plate over padding | Epic |
| Helmet | round void dome, open face (eyes and brows clear), a single crest seam | Legendary |
| Cape | short and heavy, 2 panels, purple lining, hip length | Legendary |

**Weapon (pick, keep 1:1):** rods + chain (A), checker ball black/purple from Rare (plain dark #1A1620 at Common/Uncommon), grip #0C0B10, shaft #3A3A44, chain #3A3A44.

- Seams: thin lines in the seam colour, never panels; `Mask_Seams` (Epic) and `Mask_Full` (Legendary). Each piece looks finished without its higher-grade neighbours.
- Legendary: ColorMap swap to a dark bronze shell #2A2014 plus thin #B8862E edge lines, under 3%, no extra parts.
- Budgets (art-direction 11): set T3 3,000 tris, 700 per piece; hero total 12,500; MeshParts 25. Legendary is the worst case.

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
| T0.2 | Benchmark tier | In-game screenshot beside the Warrior StormguardV2, same camera and spot: reads as the same quality tier (new fitted pieces, layered materials, no holes, real headpiece) | Back to ARI, never to Orel |
| T0.1 | Pick / spec match | Picked items not changed here (moves, VFX, kit) match their picks-page preview; the section 8 items match THIS v2 spec. **Any visible difference = FAIL** | Revert to the pick / the spec |
| T1.1 | Anchor | Forearms + rods read in a still at about 150 px hero height | Forearms x1.15 -> x1.25 |
| T1.2 | One dominant feature | Shoulders don't compete with the forearms | Shoulder scale x0.9 |
| T1.3 | Value bands | Dark 60-70%, mid 20-30%, glow under 8% | Retint the undersuit lighter (#2A1D45) if there is no mid band |
| T1.4 | Width | Tank visibly wider than the Warrior side by side | Shoulder X x1.1 |
| T1.5 | No bare skin | Only the face and hands show skin | Undersuit sleeve on the body map |
| T1.6 | Face | Eyes and brows readable in the close-up | Eye whites at least 6 px on the 1024 map |
| T1.7 | Deformation | No clipping in the Titan Slam spin and landing, at 0.25x | Split per bone or pivot from the joint |
| T1.8 | Feet | Boot soles on the floor in idle, run and landing | Offset per art-direction |
| T2.1 | Hues (hero) | On the hero: black, purple, the cyan chest rune, small solid red. No teal, no Warrior-cyan seams. TN FX are judged against their picks, not this line | Name the piece; ARI fixes its texture |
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
2. **What's missing?** I haven't seen the current Tank in-game since the rebuild, so T1.x is written from the configs and art-direction, not from a BEFORE video. QUINN's BEFORE take is the first step.
3. **Risk:** the purple seams (#C06BFF) are darker than the Warrior's cyan and may not read on bright grass. That is T2.3 and T3.1. If they fail twice, the fallback is to raise the emissive strength one step, not to switch to cyan (that is option B, which Orel's distinct-colours rule rules out).
4. **One open call for MAX:** whether to change the red left rim in town (BOB 2). I recommend changing it. The arena keeps Orel's preview look exactly.

---

## 8. מה כאן משנה בחירה: אומץ (המתאם, 12-05)

**עדכון (אורל, 12-05 11:19):** כל הסטים נבנים מחדש מאפס, בלי צביעה מחדש ובלי שימוש בחלקים הישנים. השורות למטה מתארות את המראה של הבנייה החדשה.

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

---

## 10. Design review fixes (plan-design-review, 12-05)

**Read order (what the eye reads first, second, third, at 150 px):** 1) the gauntlets and rods (anchor); 2) the purple #C06BFF seams; 3) the solid red runes and the cyan chest rune. Anything that out-reads #1 is a FAIL (x1.2).

**States the build must cover (each one is filmed in Studio):**
| State | What the player sees |
|---|---|
| Town, daylight | dark set separates from the grass by value; rim per HeroRimConfig town values |
| Arena, dark | rim edge all around; seams read without blooming into bands |
| Low graphics / VfxLibTier 1 | no rim lights, no sparkles; seams and value bands alone still carry the read |
| Seen by another player | no rim (lights are local only): the purple seams plus the barrel outline must read |
| Hit / low HP | the hit flash never hides the outline for more than 0.15 s |
| Grades Common to Legendary | per grades-visual-ladder.md |

**Material layer added (Orel's pro bar = the Warrior normal-map retrofit):** every new piece ships a 1024 tangent-space **NormalMap** (plate bevels, rivets, leather grain or cloth weave), baked from a high-poly or a painted height pass, strength readable at gameplay distance and never noisy at 150 px. Shared 1024 set (ColorMap, RoughnessMap, MetalnessMap, NormalMap, EmissiveMask).

**Added checks:**
| # | Check | Pass when |
|---|---|---|
| T4.1 | Class line-up | All 5 heroes at Legendary, side by side, rendered black (silhouette only): this class is told apart at a glance. Also in greyscale with seams on |
| T4.2 | Other-player view | Seen from a second client (no rim), the class still reads at 150 px |
| T4.3 | Normal map | Bevels and material grain read in the close-up; no shimmer or noise at gameplay distance |
