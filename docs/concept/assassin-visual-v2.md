# Assassin: מפרט מראה v2 (אותו תקן, אותו סולם)

**למי:** MAX, ARI, BOB ו-QUINN. ההסבר בעברית, והוראות הבנייה והבדיקה באנגלית.
**מבוסס על:** `docs/art/art-direction.md`, `docs/concept/grades-visual-ladder.md` (התצוגה B, 1:1), `tank/archer/mage-visual-v2.md`, `AssassinFXConfig` (colourway crimson), `art/char/assassin/armor_nightfang/README.md`, `docs/concept/armor-tiers-mapping.md` (ההכרעה מ-2.12 על המסכה), `docs/concept/picks-final.md`.
**מה לא משתנה (הבחירות):** AS1-AS7 כולם C. פגיון C. סט crimson. סגנון אנימה C. ההערה של ניר: כל שלושת הסגנונות כהים מדי בטלפון.
**תור:** אחרי המכשף.

---

## 1. הכיוון במשפט אחד

**"להב בחושך, עם קצה לבן."** המתנקשת צרה, חדה ואסימטרית (משולשים הפוכים). עור כהה, בד ארגמן מוצק, וקווים לבנים דקים שזוהרים על הקצוות. **אדום אף פעם לא זוהר** (art-direction 4.2), ולכן הזוהר לבן. ומכיוון שניר אמר שזה כהה מדי בטלפון, כל השכבות מורמות שלב אחד מהסט הנוכחי.

## 2. שלוש אפשרויות שבדקתי (brainstorming)

| | אפשרות | יתרון | חיסרון |
|---|---|---|---|
| **A (ההמלצה)** | עור כהה מורם, ארגמן מוצק כפס ביניים, זוהר לבן #F2F4FF, תאורת קצה לבנה | עונה להערה של ניר. אדום מוצק כמו בכלל. שונה מכל השאר (אף אחד אחר לא אדום) | צריך להוציא את פסי התכלת של Nightfang |
| B | Nightfang כמו שנבנה (כמעט שחור, פסי תכלת) | אפס עבודה | כהה מדי בטלפון (ניר), והתכלת הוא של הלוחם |
| C | ארגמן זוהר | הכי בולט | אדום זוהר נראה ורוד-קרם על דשא (QUINN 3.12). כבר נפסל פעמיים, בבנצ'מרק ובכתפייה של הלוחם |

**ההמלצה: A.**

## 3. חלוקת צבעים ובהירות

| שכבה | חלק מהגוף | צבע | הערה |
|---|---|---|---|
| כהה | 55-65% | עור #2A2228 (מורם מכמעט-שחור), #1E1A20 (בגד תחתון) | מעט פחות מהשאר, בגלל ההערה של ניר |
| ביניים | 25-35% | ארגמן #8A1424 (צעיף, כרך, ריפוד הכתפייה), פלדה #5A5E68 (קצוות), עור הפנים | ארגמן מט, roughness 0.6 |
| זוהר | מתחת ל-8% | קווים לבנים #F2F4FF | הליבה הלבנה של המתקפות (`crimson.Core`) |
| אקסנט | מתחת ל-3% | ארגמן בהיר #FF1A2E על להבי הפגיונות בלבד, מוצק | אותו hex כמו `crimson.Main` |

סה"כ: ארגמן, פלדה ולבן. **אין תכלת, אין סגול, ואין אדום זוהר.**

## 4. צללית ועוגן, ומה קורה למסכה

- **העוגן:** הכתפייה הימנית הנועזת (גדולה, מתרחבת, פלדה על ארגמן) והפגיונות. **אחד משניהם תמיד נראה**, גם כשקסדה משלל מסתירה את המסכה.
- **המסכה:** חצי מסכה על הפנים התחתונות, במשבצת הקסדה, ב-Legendary. **לפי ההכרעה מ-2.12, אין חריג לסט: קסדה משלל מנצחת את המסכה.** לכן הקריאה של המתנקשת לא נשענת עליה.
- **הצעיף:** פס ארגמן שנגרר מהצוואר לגב, במשבצת הגלימה. גלימה משלל מחליפה גם אותו.
- **מה שאף פריט שלל לא מכסה:** הכתפייה הימנית (Epic, שריון גוף, אלא אם נמצא חלק כתף משלל, ואז הוא בצבעי הסט שלה ממילא) והפגיונות ביד. **כלומר, גם עם קסדה וגלימה משלל, מתנקשת Legendary עדיין נראית כמו מתנקשת.**
- **רוחב:** 2.6-2.8, צר. כתפייה שמאלית קטנה, ימנית גדולה.

## 5. מה זוהר ומה מוצק

| זוהר (emissive mask, לא Neon) | מוצק |
|---|---|
| קווים לבנים דקים על המגנים, הרתמה וקצה הכתפייה (במקום פסי התכלת והטבעת) | כל הארגמן, כולל הצעיף והלהבים |
| קצה לבן דק על המסכה (Legendary) | העור, הפלדה, הפנים |

## 5א. הסולם

לפי `grades-visual-ladder.md` (התצוגה B, 1:1), המסמך הזה הוא **Legendary**. בלי הקטנה:
- **Common:** הגוף עם הבגד התחתון. הפגיונות ביד.
- **Uncommon:** + מגני זרוע ומגפיים.
- **Rare:** + רתמה (חזה), שוקיים וכרך, והקווים צבועים.
- **Epic:** הסט המלא (שתי הכתפיות, כולל הימנית הנועזת), והקווים זוהרים בחצי עוצמה. **כאן העוגן נכנס.**
- **Legendary:** + מסכה (משבצת הקסדה) וצעיף (משבצת הגלימה), עיטורי זהב דקים, עוצמה מלאה, והניצוצות.

**אין מגן**, כי יש פגיון בכל יד. מגן שנופל למתנקשת נותן רק נתונים.

---

## 6. Build notes (English)

### ARI (art): FULL NEW BUILD
**Rule (Orel, 12-05 11:19, binding):** a FULL NEW BUILD to the Stormguard V2 standard. New clean body-fitted pieces, a real silhouette change, layered materials (never one flat colour), glowing seams in the class colour, big rounded plates, no holes, sane shoulders, a real headpiece. **No retint, no decimated or recoloured old set meshes** (Nightfang is reference only). Gate: an in-game screenshot beside the Warrior benchmark, same camera, must read as the same quality tier, or it goes back to ARI (never to Orel).

**General build rules:** every piece is fitted to the rig at rest (0% poke, no gaps to the body, no open back faces). Plates have a 2-segment bevel minimum with a painted light edge on top and a dark line under. Shoulders: the outer edge sits at most 0.6 studs past the upper arm at rest and never rises above the ear line. Anything that crosses a joint is split per bone or pivots from the joint. One MeshPart per piece, grouped by grade (below).

**Silhouette vs the Warrior:** the Warrior is broad and square. The Assassin is small, sharp and asymmetric: inverted triangles, a heavy flared right pauldron against a tiny left one, a close hood and mask, a scarf trailing behind. Pointed plate tips, nothing round and soft.

**Colours (3 + seam):** leather #2A2228 (shell, lifted for phones), crimson #8A1424 (mid: scarf, sash, pad lining), steel #5A5E68 (edges). **Seam white #F2F4FF.** Blades #FF1A2E solid. Red never glows.

**Material layers:** L1 undersuit #1E1A20, rough 0.85. L2 crimson cloth #8A1424, rough 0.6. L3 leather shell #2A2228, rough 0.75. L4 steel plates and edges #5A5E68, metal 0.8, rough 0.35. L5 white seams, emissive mask, with a steel gap from any crimson.

**Pieces (new):**
| Piece | Shape | Grade |
|---|---|---|
| Bracers L/R | sharp leather bracers with a steel spine; stop short of the wrist (reverse grip) | Uncommon |
| Boots L/R | close-fitting, pointed toe | Uncommon |
| Harness vest (chest) | fitted plated vest with crossed straps, one white seam per side | Rare |
| Greaves L/R | pointed steel shin plates | Rare |
| Wrap + sash tails | waist wrap with 2 crimson tails, split per leg | Rare |
| Pauldron_R | the anchor: big, flared, steel over crimson, pointed tips, white edge seam | Epic |
| Pauldron_L | small, tight | Epic |
| Hood + mask (headpiece) | close hood with a lower-face mask, eyes and brows clear | Legendary |
| Scarf | crimson, from the neck down the back, 2 segments | Legendary |

**Weapon (pick, keep 1:1):** Dagger C (Twin Hooks), crimson set.

- Seams: thin lines in the seam colour, never panels; `Mask_Seams` (Epic) and `Mask_Full` (Legendary). Each piece looks finished without its higher-grade neighbours.
- Legendary: ColorMap swap to a dark bronze shell #2A2014 plus thin #B8862E edge lines, under 3%, no extra parts.
- Budgets: set 3,000 tris for the new build.

### BOB (code/config)
1. `HeroRimConfig.ByClass.Assassin`: white `{ Color = #F2F4FF, Brightness = 3, Side = 1 }`, `{ Color = #F2F4FF, Brightness = 1.8, Side = -1, LowDrop = true }`. White rims lift the dark hero on a phone (Nir) without red light on grass. Behind `BenchmarkLook` first.
2. `ArmorSetConfig`: the NEW Assassin set as `BenchmarkWorn.Assassin`; grade groups per the ladder.
3. Loot rule unchanged (2.12): a loot helmet wins over the Mask, and a loot cloak wins over the Scarf. No set exception.
4. Set sparkles (Legendary only): at most 8/s, white, off at graphics 1-3.

---

## 7. QUINN checklist (in-game, BEFORE next to AFTER)

**Shots:** (1) idle and run, town grass, gameplay camera, **on the phone tier** (Nir's note); (2) the same in the arena; (3) AS1 Stab x4; (4) AS7 Death Mark x1 plus 0.25x; (5) AS5 Shadow Step and AS4 Latch at 0.25x; (6) front close-up; (7) VfxLibTier 1-3; (8) `ArmorGradeOverride` Common..Legendary; (9) Legendary with a loot helmet AND a loot cloak equipped. Townsfolk and HUD hidden. **Every shot is Studio Play in the real game place, on the real hero rig with its set, weapon, VFX and sound. No phone device, no test place.** "Phone tier" means the graphics level and `VfxLibTier` forced inside Studio.

| # | Check | Pass when | Fix if it fails |
|---|---|---|---|
| SV0.2 | Benchmark tier | In-game screenshot beside the Warrior StormguardV2, same camera and spot: reads as the same quality tier (new fitted pieces, layered materials, no holes, real headpiece) | Back to ARI, never to Orel |
| SV0.1 | Pick / spec match | Picked items not changed here (moves, VFX, kit) match their picks-page preview; the section 8 items match THIS v2 spec. **Any visible difference = FAIL** | Revert to the pick / the spec |
| SV1.1 | Anchor | Right pauldron (Epic+) and the daggers read in a still at about 150 px | Pad_R x1.1 |
| SV1.2 | Survives loot | With a loot helmet and a loot cloak, the hero still reads as the Assassin (pauldron + daggers) | Pad_R bolder; dagger edge line brighter one step |
| SV1.3 | Not too dark (Nir) | On the phone tier in town, the body shows two values (leather vs crimson), not one black shape | Leather #2A2228 -> #352B32 |
| SV1.4 | Value bands | Dark 55-65%, mid 25-35%, glow under 8% | Crimson areas larger |
| SV1.5 | No bare skin | Only the face and hands | Undersuit on the body map |
| SV1.6 | Face | Eyes and brows readable, also with the Legendary mask (lower face only) | Mask lower; eye whites at least 6 px |
| SV1.7 | Deformation | No pad, scarf or skirt-flap clipping in Shadow Step, Latch and the stab chain, at 0.25x | Pivot from the joint |
| SV2.1 | Hues | Leather, crimson, steel, white. **No cyan, no purple** | Name the piece; ARI fixes its texture |
| SV2.2 | Red solid | No red or pink glow anywhere, blades included | Out of the emissive mask |
| SV2.3 | Seams | Thin white lines with a steel gap from the crimson; no panels | Emissive down one step; widen the gap |
| SV3.1 | Town rim | White edge visible against the grass | Rim brightness up one step |
| SV3.2 | Arena rim | White edge all around in the dark arena | Left rim 1.8 -> 2.4 |
| SV3.3 | Smoke (AS3) | The hero's outline reappears within 0.15 s after the smoke peak (art-direction 9) | AS3 smoke opacity down |
| SV3.4 | Grades | G1-G8 from grades-visual-ladder.md pass for the Assassin | Per the G line |
| SV3.5 | Budgets | Set under 3,000 tris; hero under 12,500; 60 fps on PC, no drop at tier 1 | ARI decimates the heaviest piece |

**Must-pass four:** SV1.2, SV1.3, SV2.2, SV3.1.

---

## Self-check (DANA)

1. **Does it answer the ask?** Yes: the crimson set, Dagger C, the AS picks kept, the ladder 1:1, and the Nightfang mask question answered: the mask is not what holds the read. The pauldron and the daggers are, and no loot piece covers both.
2. **What's missing?** I haven't seen the Assassin in game with Nightfang (never imported). Colours are from the configs and ARI's README. A QUINN BEFORE take, on the phone tier, comes first.
3. **Risk:** (a) The anchor only arrives at Epic, so a Common or Uncommon Assassin reads only by the daggers and its narrow outline (G1 and SV1.1 watch this). (b) Lifting the leather can make it look brown on a phone; if so, lift toward grey (#33303A), not brown.

---

## 8. מה כאן משנה בחירה: אומץ (המתאם, 12-05)

**עדכון (אורל, 12-05 11:19):** כל הסטים נבנים מחדש מאפס, בלי צביעה מחדש ובלי שימוש בחלקים הישנים. השורות למטה מתארות את המראה של הבנייה החדשה.

**אורל (12-05 10:03): אין סבב בחירות למראה v2 של המחלקות.** הוא אישר את תקן הבנצ'מרק לכל המחלקות, והחלטות העיצוב מואצלות. לכן כל השורות למטה **אומצו כמו שהן במפרט**, ונבנות לפי סעיף 6. אין צורך באפשרות משולבת.

- **סט חדש בגוונים מורמים** (בגלל ההערה של ניר), זוהר לבן במקום תכלת: הבחירה היא "set crimson". 
- **הפגיון (C):** להב אדום מוצק עם קו לבן. אומץ.
- **תאורת קצה לבנה:** חדשה, לא הייתה בבחירה.

---

## 9. Shot list: Orel's before/after sample video (30-45 s)

Studio Play, real game place, real rig + set + weapon + VFX + sound. Townsfolk and HUD hidden. One fixed camera (benchmark cam, FOV 55, town spot), identical for BEFORE (`BenchmarkLook` false) and AFTER (true, Legendary). Output: BEFORE | AFTER side by side, full uncropped view, game audio, frame-checked.

| Time | Shot | Notes |
|---|---|---|
| 0-5 s | Idle | 3/4 front, full body |
| 5-12 s | Run | Run across the frame and back, same path both takes |
| 12-20 s | AS1 Stab x4 | On the training dummy |
| 20-30 s | AS7 Death Mark | On the dummy group; the impact is fully in frame |
| 30-40 s | Grade strip (AFTER only, BEFORE side shows the old look still) | `ArmorGradeOverride` Common -> Legendary, 2 s each, idle front, the grade name on screen |

---

## 10. Design review fixes (plan-design-review, 12-05)

**Read order (what the eye reads first, second, third, at 150 px):** 1) the right pauldron and daggers (anchor); 2) the white #F2F4FF seams; 3) the solid crimson scarf and sash. Anything that out-reads #1 is a FAIL (x1.2).

**States the build must cover (each one is filmed in Studio):**
| State | What the player sees |
|---|---|
| Town, daylight | dark set separates from the grass by value; rim per HeroRimConfig town values |
| Arena, dark | rim edge all around; seams read without blooming into bands |
| Low graphics / VfxLibTier 1 | no rim lights, no sparkles; seams and value bands alone still carry the read |
| Seen by another player | no rim (lights are local only): the asymmetric outline plus the daggers must read |
| Hit / low HP | the hit flash never hides the outline for more than 0.15 s |
| Grades Common to Legendary | per grades-visual-ladder.md |
| Smoke (AS3) / Shadow Step | the outline returns within 0.15 s after the smoke peak; seams fade with the body, never float alone |

**Material layer added (Orel's pro bar = the Warrior normal-map retrofit):** every new piece ships a 1024 tangent-space **NormalMap** (plate bevels, rivets, leather grain or cloth weave), baked from a high-poly or a painted height pass, strength readable at gameplay distance and never noisy at 150 px. Shared 1024 set (ColorMap, RoughnessMap, MetalnessMap, NormalMap, EmissiveMask).

**Added checks:**
| # | Check | Pass when |
|---|---|---|
| SV4.1 | Class line-up | All 5 heroes at Legendary, side by side, rendered black (silhouette only): this class is told apart at a glance. Also in greyscale with seams on |
| SV4.2 | Other-player view | Seen from a second client (no rim), the class still reads at 150 px |
| SV4.3 | Normal map | Bevels and material grain read in the close-up; no shimmer or noise at gameplay distance |
