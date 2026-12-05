# Mage: מפרט מראה v2 (אותו תקן, אותו סולם)

**למי:** MAX, ARI, BOB ו-QUINN. ההסבר בעברית, והוראות הבנייה והבדיקה באנגלית.
**מבוסס על:** `docs/art/art-direction.md`, `docs/concept/grades-visual-ladder.md` (התצוגה B, 1:1), `tank-visual-v2.md` ו-`archer-visual-v2.md` (אותו מבנה), `MageFXConfig` (colourway frost = לבן קר), `art/char/mage/armor_starmantle/README.md`, `docs/concept/picks-final.md`.
**מה לא משתנה (הבחירות):** MG1-MG8 כולם A. MG9 A. MG10 = מראה נדיר של MG6 (הרונות המצחיקות). מטה C. סט frost. סגנון אנימה C.
**תור:** אחרי הקשתית.

---

## 1. הכיוון במשפט אחד

**"לילה קפוא."** המכשף גבוה, צר למעלה ורחב בשולי הגלימה (משולש גבוה). גלימה כחול-לילה כמעט שחורה, פאנלים של כסף קר, וקווים זוהרים לבנים-קפואים #E7F4FF. זה הצבע הכי לבן והכי קר מבין כל המחלקות, ולכן הוא לא נוגע בספיר של הקשתית או בתכלת של הלוחם.

## 2. שלוש אפשרויות שבדקתי (brainstorming)

| | אפשרות | יתרון | חיסרון |
|---|---|---|---|
| **A (ההמלצה)** | כחול-לילה כהה, כסף קר כפס הביניים, זוהר לבן-קפוא #E7F4FF, בלי זהב | זהה לאפקטים (נרנדרו ב-frost, לבן קר). נבדל מכולם. הזהב נשאר שמור ל-Legendary | צריך להוציא את הזהב ואת פסי התכלת מ-Starmantle |
| B | כמו ב-`art-direction` 4.2: frost blue לבד ועיטור זהב | נאמן לטבלה המקורית | כחול בינוני לבד = כמעט אותו כחול כמו הקשתית. **וזהב על כל מכשף נראה כמו Legendary**, וזה שובר את החריג היחיד של הסולם |
| C | גלימה לבנה (המכשף "בהיר") | הכי שונה מכולם | שובר את כלל הבהירות: גיבור בהיר נבלע בשמיים ובאבן ומאבד את הניגוד עם האפקטים הלבנים שלו |

**ההמלצה: A.** **הערה ל-MAX:** זה מחליף שתי מילים בטבלה 4.2 של `art-direction.md` למכשף ("frost blue" ב-"silver frost", ו-"gold trim" יוצא), כמו שעשינו עם הירוק של הקשתית.

## 3. חלוקת צבעים ובהירות

| שכבה | חלק מהגוף | צבע | הערה |
|---|---|---|---|
| כהה | 60-70% | כחול-לילה #161B26 (גלימה, שריון קל), #12151E (בגד תחתון) | בד מט, שריון קל מתכתי |
| ביניים | 20-30% | כסף קר #8C9BB0 (פאנלים פנימיים של הגלימה, צווארון, שרוולים), עור הפנים | פס ביניים אפור-כחלחל, לא כחול רווי |
| זוהר | מתחת ל-8% | קווים #E7F4FF | הלבן הקר של ה-frost |
| אקסנט | מתחת ל-3% | קרח #BFEAFF בגביש המטה בלבד | אותו צבע כמו אור הפגיעה (`MageFXConfig.Light`) |

סה"כ: כחול (לילה וקרח), כסף ולבן. **אין זהב (חוץ מ-Legendary), אין ספיר רווי, אין תכלת #4DE8FF, אין סגול.**

## 4. צללית ועוגן

- **העוגן:** הצווארון הגבוה והמטה. המטה ביד תמיד, ולכן הוא העוגן מהדרגה הראשונה. הצווארון נכנס ב-Epic.
- **הצורה:** משולש גבוה. צר בכתפיים, רחב בשולי הגלימה. המעטפת על הכתפיים נשארת צרה, בלי כתפיות רחבות שיהפכו את המשולש.
- **אין שריון רגליים:** הגלימה מכסה אותן (כמו ש-ARI בנה).
- **הגלימה:** עד הקרסול, עם שני פנלים לפחות ועובי. נבדקת בתנועות הגדולות (MG5 Blink, MG8 Meteor).
- **השרוול הימני** נעצר לפני היד, כדי שאחיזת המטה תישאר נקייה (כמו היום).

## 5. מה זוהר ומה מוצק

| זוהר (emissive mask, לא Neon) | מוצק |
|---|---|
| קווים דקים #E7F4FF על השרוולים, החזה ושולי הצווארון | הגלימה, השריון הקל, העור |
| גביש המטה: לב #BFEAFF | הפאנלים הכסופים |
| | הרונות על הגלימה (צבועות, כסף, לא זוהרות. הרונות הזוהרות שייכות ל-MG10 ולאפקטים) |

## 5א. הסולם

לפי `grades-visual-ladder.md` (התצוגה B, 1:1), המסמך הזה הוא **Legendary**. בלי הקטנה:
- **Common:** הגוף והגלימה הבסיסית עם הבגד התחתון. המטה ביד (העוגן כבר שם).
- **Uncommon:** + השרוולים המשוריינים (אין מגפיים, כי הגלימה מכסה).
- **Rare:** + חזה ואבנט, והקווים צבועים.
- **Epic:** הסט המלא (המעטפת על הכתפיים, הצווארון הגבוה), והקווים זוהרים בחצי עוצמה.
- **Legendary:** + ברדס או נזר (משבצת הקסדה) וגלימה ארוכה (משבצת הגלימה), עיטורי זהב דקים, עוצמה מלאה, לב הגביש, הילת המטה והניצוצות.

**אין מגן**, כי המטה תופס את היד העיקרית והשנייה מטילה לחשים. מגן שנופל למכשף נותן רק נתונים.

---

## 6. Build notes (English)

### ARI (art): FULL NEW BUILD
**Rule (Orel, 12-05 11:19, binding):** a FULL NEW BUILD to the Stormguard V2 standard. New clean body-fitted pieces, a real silhouette change, layered materials (never one flat colour), glowing seams in the class colour, big rounded plates, no holes, sane shoulders, a real headpiece. **No retint, no decimated or recoloured old set meshes** (Starmantle is reference only). Gate: an in-game screenshot beside the Warrior benchmark, same camera, must read as the same quality tier, or it goes back to ARI (never to Orel).

**General build rules:** every piece is fitted to the rig at rest (0% poke, no gaps to the body, no open back faces). Plates have a 2-segment bevel minimum with a painted light edge on top and a dark line under. Shoulders: the outer edge sits at most 0.6 studs past the upper arm at rest and never rises above the ear line. Anything that crosses a joint is split per bone or pivots from the joint. One MeshPart per piece, grouped by grade (below).

**Silhouette vs the Warrior:** the Warrior's mass is at the shoulders. The Mage is a tall triangle: a tall headpiece and high collar on narrow shoulders, widening into a long segmented robe. The staff is the vertical line.

**Colours (3 + seam):** night navy #161B26 (shell and robe), silver frost #8C9BB0 (mid: inlays, collar face, lining), ice #BFEAFF (staff crystal only). **Seam #E7F4FF.** No gold below Legendary.

**Material layers:** L1 undersuit #12151E, rough 0.85. L2 robe cloth #161B26, rough 0.85, painted embroidery in silver. L3 light shell plates #161B26, metal 0.6, rough 0.45. L4 silver inlay #8C9BB0, metal 0.8, rough 0.3. L5 seams, emissive mask.

**Pieces (new):**
| Piece | Shape | Grade |
|---|---|---|
| Cuffs L/R | long flared cuffs with a silver inlay; the right cuff stops before the hand (staff grip) | Uncommon |
| Chest plate | light, rounded, silver frost inlay, one seam | Rare |
| Sash + front tabard | sash with a hanging tabard panel, split per leg | Rare |
| Robe skirt panels | 4 panels, split per leg (no clipping in Blink or Meteor) | Rare |
| Mantle | narrow layered shoulder capelet, rounded (keeps the triangle) | Epic |
| High collar | the anchor: tall, flared, rounded, silver inner face, seam on the rim | Epic |
| Headpiece | tall cowl with a silver circlet, face fully clear | Legendary |
| Long cape | to the ankle, 2+ panels with thickness | Legendary |

**Weapon (pick, keep 1:1):** Staff C.

- Seams: thin lines in the seam colour, never panels; `Mask_Seams` (Epic) and `Mask_Full` (Legendary). Each piece looks finished without its higher-grade neighbours.
- Legendary: ColorMap swap to a dark bronze shell #2A2014 plus thin #B8862E edge lines, under 3%, no extra parts.
- Budgets (art-direction 11): set 3,000 tris for the new build.

### BOB (code/config)
1. `HeroRimConfig.ByClass.Mage`: `{ Color = #E7F4FF, Brightness = 2.6, Side = 1 }`, `{ Color = #BFEAFF, Brightness = 1.4, Side = -1, LowDrop = true }`. Behind `BenchmarkLook` first.
2. `ArmorSetConfig`: the NEW Mage set as `BenchmarkWorn.Mage` for the before/after; grade groups per the ladder.
3. Set sparkles (Legendary only): at most 8/s, #E7F4FF, off at graphics 1-3.
4. **MG10 funny runes stay an effect,** never painted on the armour. The robe runes are solid silver.

---

## 7. QUINN checklist (in-game, BEFORE next to AFTER)

**Shots:** (1) idle and run, town grass; (2) the same in the arena; (3) MG1 Staff Shock x2; (4) MG8 Meteor x1 plus 0.25x; (5) MG5 Blink at 0.25x (robe); (6) front close-up; (7) VfxLibTier 1-3; (8) `ArmorGradeOverride` Common..Legendary. Townsfolk and HUD hidden. **Every shot is Studio Play in the real game place, on the real hero rig with its set, weapon, VFX and sound. No phone device, no test place.** "Phone tier" below means the graphics level and `VfxLibTier` forced inside Studio.

| # | Check | Pass when | Fix if it fails |
|---|---|---|---|
| MV0.2 | Benchmark tier | In-game screenshot beside the Warrior StormguardV2, same camera and spot: reads as the same quality tier (new fitted pieces, layered materials, no holes, real headpiece) | Back to ARI, never to Orel |
| MV0.1 | Pick / spec match | Picked items not changed here (moves, VFX, kit) match their picks-page preview; the section 8 items match THIS v2 spec. **Any visible difference = FAIL** | Revert to the pick / the spec |
| MV1.1 | Anchor | Staff (always) and high collar (Epic+) read in a still at about 150 px | Collar height x1.15 |
| MV1.2 | Tall triangle | Narrow shoulders, wide hem; no wide shoulder shape | Mantle width x0.85 |
| MV1.3 | Value bands | Dark 60-70%, mid 20-30%, glow under 8% | Silver panels larger if there is no mid band |
| MV1.4 | No bare skin | Only the face and hands | Undersuit on the body map |
| MV1.5 | Face | Eyes and brows readable, also under the Legendary hood | Hood brim back; eye whites at least 6 px |
| MV1.6 | Deformation | No robe or cape clipping in Blink, Meteor and the cast poses, at 0.25x | Split at the hips / pivot from the joint |
| MV1.7 | Staff grip | Right sleeve clear of the staff hand | Shorten the right cuff |
| MV2.1 | Hues | Night navy, silver, frost white, ice core. **No gold below Legendary, no saturated sapphire, no #4DE8FF cyan, no purple** | Name the piece; ARI fixes its texture |
| MV2.2 | Distinct from the Archer | Side by side, the Mage reads white-cold and the Archer reads blue | Glow whiter (#F2F8FF); silver greyer |
| MV2.3 | Seams | Thin #E7F4FF lines, no panels, no bloom bands | Emissive down one step; line width x0.5 |
| MV2.4 | White on white | The frost-white MG attacks still read over the hero (the hero stays dark) | Robe darker, not the FX |
| MV3.1 | Town rim | Outline visible against the grass and the sky | Rim brightness up one step |
| MV3.2 | Arena rim | Cold white edge all around | Left rim 1.4 -> 2 |
| MV3.3 | MG10 runes | The funny-rune look plays as an effect and never lands on the armour | (design rule) |
| MV3.4 | Grades | G1-G8 from grades-visual-ladder.md pass for the Mage | Per the G line |
| MV3.5 | Budgets | Set under 3,000 tris; hero under 12,500; 60 fps on PC, no drop at tier 1 | ARI decimates the heaviest piece |

**Must-pass four:** MV1.1, MV2.1, MV2.2, MV2.4.

---

## Self-check (DANA)

1. **Does it answer the ask?** Yes: whiter and colder (#E7F4FF), the frost set, all MG picks kept, the ladder 1:1, and the same checklist shape.
2. **What's missing?** I haven't seen the Mage in game with Starmantle (never imported, per its README). The colours are read from the configs and ARI's README. A QUINN BEFORE take comes first.
3. **Risk:** (a) A white-cold hero with white-cold attacks can lose the attack read (MV2.4); the fix is a darker robe, never weaker FX. (b) Removing gold from the base Mage changes art-direction 4.2, so MAX should confirm it. It's needed because gold is now the Legendary signal.

---

## 8. מה כאן משנה בחירה: אומץ (המתאם, 12-05)

**עדכון (אורל, 12-05 11:19):** כל הסטים נבנים מחדש מאפס, בלי צביעה מחדש ובלי שימוש בחלקים הישנים. השורות למטה מתארות את המראה של הבנייה החדשה.

**אורל (12-05 10:03): אין סבב בחירות למראה v2 של המחלקות.** הוא אישר את תקן הבנצ'מרק לכל המחלקות, והחלטות העיצוב מואצלות. לכן כל השורות למטה **אומצו כמו שהן במפרט**, ונבנות לפי סעיף 6. אין צורך באפשרות משולבת.

- **סט חדש ב-frost כסוף, בלי זהב ובלי תכלת:** הבחירה היא "set frost".
- **המטה (C):** הצבעים שכתבתי אומצו.
- **ברדס/נזר וגלימה ארוכה** (לסולם): חלקים שלא היו בתצוגה.

---

## 9. Shot list: Orel's before/after sample video (30-45 s)

Studio Play, real game place, real rig + set + weapon + VFX + sound. Townsfolk and HUD hidden. One fixed camera (benchmark cam, FOV 55, town spot), identical for BEFORE (`BenchmarkLook` false) and AFTER (true, Legendary). Output: BEFORE | AFTER side by side, full uncropped view, game audio, frame-checked.

| Time | Shot | Notes |
|---|---|---|
| 0-5 s | Idle | 3/4 front, full body |
| 5-12 s | Run | Run across the frame and back, same path both takes |
| 12-20 s | MG1 Staff Shock x2 | On the training dummy |
| 20-30 s | MG8 Meteor | On the dummy group; the impact is fully in frame |
| 30-40 s | Grade strip (AFTER only, BEFORE side shows the old look still) | `ArmorGradeOverride` Common -> Legendary, 2 s each, idle front, the grade name on screen |

---

## 10. Design review fixes (plan-design-review, 12-05)

**Read order (what the eye reads first, second, third, at 150 px):** 1) the staff and the high collar (anchor); 2) the frost-white #E7F4FF seams; 3) the ice #BFEAFF crystal core. Anything that out-reads #1 is a FAIL (x1.2).

**States the build must cover (each one is filmed in Studio):**
| State | What the player sees |
|---|---|
| Town, daylight | dark set separates from the grass by value; rim per HeroRimConfig town values |
| Arena, dark | rim edge all around; seams read without blooming into bands |
| Low graphics / VfxLibTier 1 | no rim lights, no sparkles; seams and value bands alone still carry the read |
| Seen by another player | no rim (lights are local only): the tall triangle plus the staff must read |
| Hit / low HP | the hit flash never hides the outline for more than 0.15 s |
| Grades Common to Legendary | per grades-visual-ladder.md |

**Material layer added (Orel's pro bar = the Warrior normal-map retrofit):** every new piece ships a 1024 tangent-space **NormalMap** (plate bevels, rivets, leather grain or cloth weave), baked from a high-poly or a painted height pass, strength readable at gameplay distance and never noisy at 150 px. Shared 1024 set (ColorMap, RoughnessMap, MetalnessMap, NormalMap, EmissiveMask).

**Added checks:**
| # | Check | Pass when |
|---|---|---|
| MV4.1 | Class line-up | All 5 heroes at Legendary, side by side, rendered black (silhouette only): this class is told apart at a glance. Also in greyscale with seams on |
| MV4.2 | Other-player view | Seen from a second client (no rim), the class still reads at 150 px |
| MV4.3 | Normal map | Bevels and material grain read in the close-up; no shimmer or noise at gameplay distance |
