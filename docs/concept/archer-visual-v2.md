# Archer: מפרט מראה v2 (אותו תקן, אותו סולם)

**למי:** MAX, ARI, BOB ו-QUINN. ההסבר בעברית, והוראות הבנייה והבדיקה באנגלית.
**מבוסס על:** `docs/art/art-direction.md`, `docs/concept/grades-visual-ladder.md`, `docs/concept/tank-visual-v2.md` (אותו מבנה), `docs/concept/benchmark-a-b-review.md` (הלקחים), `ArcherFXConfig` (colourway sapphire), `art/char/archer/armor_wildwatch/README.md` (הסט ש-ARI בנה), `docs/concept/picks-final.md`.
**מה לא משתנה (הבחירות של אורל וניר):** AR1-AR8 כולם B. חץ B (Shard). קשת C (Wyvern). סט sapphire. המיוחדת AR4 (גשם חצים). סגנון אנימה C. ההבדלים שאושרו במשחק (גודל משחקי, בלי תזוזות מצלמה, Sapphire כברירת מחדל).
**תור:** אחרי הטנק.

---

## 1. הכיוון במשפט אחד

**"צל ארוך עם קצה ספיר."** הקשתית קלה וצרה, ובנויה מקווים אלכסוניים ארוכים. עור כהה, ברדס וגלימה קצרה בכחול ספיר עמוק, וקווים דקים של ספיר בהיר שזוהרים לאורך הקשת והאמות. לבן רק בנוצות החצים ובמיתר.

## 2. שלוש אפשרויות שבדקתי (brainstorming)

| | אפשרות | יתרון | חיסרון |
|---|---|---|---|
| **A (ההמלצה)** | עור כהה, בד ספיר עמוק, קווים זוהרים בספיר בהיר #7FA6FF, לבן כאקסנט | אותו hex כמו המתקפות (`ArcherFXConfig` sapphire Acc), אז השריון והחצים באותו צבע. נבדל מהלוחם (תכלת), מהטנק (סגול) ומהמכשף (לבן-תכלת קר) | צריך לצבוע מחדש את Wildwatch: ירוק יוצא, ותכלת יוצא |
| B | ירוק יער לבד (כמו ב-`art-direction` 4.2) עם קווי ספיר | נאמן לטבלה המקורית | ירוק נבלע בדשא של העיר (audit C8), וירוק הוא גם הצבע של Uncommon אצל ניר. קשתית ירוקה תיראה כמו "דרגה" ולא כמו מחלקה |
| C | Wildwatch כמו שנבנה (ירוק יער ופסי תכלת ב-T3) | אפס עבודה | פסי תכלת = הצבע של הלוחם. שני גוונים קרים שמתחרים, ולא מתאים לסט sapphire שנבחר |

**ההמלצה: A.** הסט sapphire כבר נבחר, ו-A פשוט עושה גם לשריון את מה שהמתקפות כבר עושות. **הערה ל-MAX:** זה מחליף את "forest green" בטבלה 4.2 של `art-direction.md` לקשתית. זו שורה אחת שם, והבעלים של המסמך צריכים לעדכן אותה.

## 3. חלוקת צבעים ובהירות

| שכבה | חלק מהגוף | צבע | הערה |
|---|---|---|---|
| כהה | 60-70% | עור כהה #1C1A1F (שריון עור), #161C2E (בגד תחתון) | עור מט, שריון דק (0.05, כמו ש-ARI בנה) |
| ביניים | 20-30% | ספיר עמוק #2E4C9E (ברדס, גלימה, אפוד). רצועות עור #6B4A2E. עור הפנים | הפס הבינוני נבנה מראש, לא כמו בסיבוב הראשון של הלוחם |
| זוהר | מתחת ל-8% | קווים #7FA6FF | אותו hex כמו `ArcherFXConfig.Colorways.sapphire.Acc` |
| אקסנט | מתחת ל-3% | לבן #FFFFFF: נוצות, מיתר, קצה הקשת | הליבה הלבנה של המתקפות (Hot/Core) |

סה"כ שלושה גוונים: ספיר, חום העור ולבן, ועוד השחור. **אין ירוק ואין תכלת.** הכחול הכהה #1F4BFF (Main של המתקפות) לא מופיע על הגוף, כי הוא כהה מדי לזוהר וכמעט שחור כבד.

## 4. צללית ועוגן

- **העוגן:** הקשת Wyvern. ביד בקרב, ועל הגב באלכסון מחוץ לקרב. היא החלק הכי גדול והכי מזהה.
- **אסימטריה:** כתפייה אחת בלבד, על כתף הקשת (שמאל), כמו ש-ARI בנה. בלי כתפייה ימנית.
- **ברדס:** שייך למשבצת הקסדה בסולם. הוא לא מכסה את העיניים ולא מטיל צל על הפנים (כלל 1.6).
- **גלימה:** קצרה, עד הירך, כדי שהרגליים ייקראו קלות ומהירות. שני פנלים ועובי (art-direction 8), לא פנל שטוח כמו היום.
- **אשפה:** אופציונלית, על הגב באלכסון, חוזרת על הקו של הקשת. אם היא נכנסת, היא אחד משלושת האביזרים (גלימה, ברדס, אשפה).
- **רוחב:** 2.6-2.8 סטאדס, צר (art-direction 2).

## 5. מה זוהר ומה מוצק

| זוהר (emissive mask, לא Neon) | מוצק |
|---|---|
| קו #7FA6FF לאורך שתי זרועות הקשת | כל העור, הבד והפנים |
| קווים דקים על האמות ועל האפוד (בסט החדש) | הכתפייה |
| נקודת לב לבנה בקצה הקשת ובאבזם החגורה (מ-Epic) | הרצועות החומות |
| | המיתר (לבן מוצק, לא זוהר, כדי שלא יפרח לקו עבה) |

## 5א. הסולם

לפי `grades-visual-ladder.md` (התצוגה B, 1:1), המסמך הזה הוא **Legendary**. הדרגות הנמוכות מורידות חלקים וגימור, בלי הקטנה:
- **Common:** הגוף עם הבגד התחתון, והקשת ביד (העוגן כבר שם, כי הוא הנשק).
- **Uncommon:** + מגיני זרוע ומגפיים.
- **Rare:** + אפוד, מגיני ירך ושוקיים, והקווים צבועים.
- **Epic:** הסט המלא (כתפייה, חגורה), והקווים זוהרים בחצי עוצמה.
- **Legendary:** + ברדס (משבצת הקסדה) וגלימה, עיטורי זהב דקים, הנקודות הלבנות, הילת הקשת והניצוצות.

**אין מגן**, כי שתי הידיים על הקשת: מגן שנופל לקשתית נותן רק נתונים.

---

## 6. Build notes (English)

### ARI (art): FULL NEW BUILD
**Rule (Orel, 12-05 11:19, binding):** a FULL NEW BUILD to the Stormguard V2 standard. New clean body-fitted pieces, a real silhouette change, layered materials (never one flat colour), glowing seams in the class colour, big rounded plates, no holes, sane shoulders, a real headpiece. **No retint, no decimated or recoloured old set meshes** (Wildwatch is reference only). Gate: an in-game screenshot beside the Warrior benchmark, same camera, must read as the same quality tier, or it goes back to ARI (never to Orel).

**General build rules:** every piece is fitted to the rig at rest (0% poke, no gaps to the body, no open back faces). Plates have a 2-segment bevel minimum with a painted light edge on top and a dark line under. Shoulders: the outer edge sits at most 0.6 studs past the upper arm at rest and never rises above the ear line. Anything that crosses a joint is split per bone or pivots from the joint. One MeshPart per piece, grouped by grade (below).

**Silhouette vs the Warrior:** the Warrior is broad and square. The Archer is narrow and built from long diagonals: a pointed hood, the quiver and the bow crossing the back, one pad on the bow shoulder, a short split cloak. Light legs.

**Colours (3 + seam):** leather #1C1A1F (shell), sapphire cloth #2E4C9E (mid), brown straps #6B4A2E; white accent on fletching and string. **Seam #7FA6FF** (= sapphire.Acc).

**Material layers:** L1 undersuit #161C2E, rough 0.85. L2 sapphire cloth #2E4C9E, rough 0.85. L3 leather shell #1C1A1F, rough 0.8, painted stitching. L4 steel edges and buckles #3A3D46, metal 0.8, rough 0.35. L5 seams, emissive mask.

**Pieces (new):**
| Piece | Shape | Grade |
|---|---|---|
| Bracers L/R | long leather bracers; the bow-arm (left) bracer larger with a steel plate | Uncommon |
| Boots L/R | soft, light, rounded toe | Uncommon |
| Jerkin (chest) | fitted leather jerkin, sapphire side panels, steel collar plate, one seam down each side | Rare |
| Greaves L/R + knee pads | leather greaves with a narrow steel shin plate | Rare |
| Pauldron_L | one layered leather + steel pad on the bow shoulder, flared (no right pad) | Epic |
| Belt + quiver strap + short tassets | diagonal strap over the chest to the quiver | Epic |
| Quiver | on the back, diagonal, matches the bow line; arrows with white fletching | Epic |
| Hood (headpiece) | deep sapphire hood with a leather brim, pointed back, never over the eyes | Legendary |
| Cloak | short, hip length, 2 split panels with thickness | Legendary |

**Weapon (pick, keep 1:1):** Wyvern bow C, arrow B (Shard).

- Seams: thin lines in the seam colour, never panels; `Mask_Seams` (Epic) and `Mask_Full` (Legendary). Each piece looks finished without its higher-grade neighbours.
- Legendary: ColorMap swap to a dark bronze shell #2A2014 plus thin #B8862E edge lines, under 3%, no extra parts.
- Budgets (art-direction 11): set 3,000 tris for the new build, bow inside the 1,500 weapon budget.

### BOB (code/config)
1. `HeroRimConfig.ByClass.Archer`: `{ Color = #7FA6FF, Brightness = 3, Side = 1 }`, `{ Color = #7FA6FF, Brightness = 1.6, Side = -1, LowDrop = true }`. Behind `BenchmarkLook` first (`BenchmarkOnly.Archer = true`).
2. `ArmorSetConfig`: add the NEW Archer set as `BenchmarkWorn.Archer` for the before/after.
3. Set sparkles (Legendary only): at most 8/s, #7FA6FF, off at graphics 1-3.
4. Wire Archer into the grade table and loot mapping from grades-visual-ladder.md after the Tank.

---

## 7. QUINN checklist (in-game, BEFORE next to AFTER)

**Shots:** (1) idle and run, town grass, gameplay camera; (2) the same in the arena; (3) AR1 Quick Shot x3; (4) AR4 arrow rain x1 plus 0.25x; (5) AR5 Roll/Backflip at 0.25x (cloak); (6) front close-up (face under the hood); (7) VfxLibTier 1-3; (8) `ArmorGradeOverride` Common..Legendary. Townsfolk and HUD hidden. **Every shot is Studio Play in the real game place, on the real hero rig with its set, weapon, VFX and sound. No phone device, no test place.** "Phone tier" below means the graphics level and `VfxLibTier` forced inside Studio.

| # | Check | Pass when | Fix if it fails |
|---|---|---|---|
| AV0.2 | Benchmark tier | In-game screenshot beside the Warrior StormguardV2, same camera and spot: reads as the same quality tier (new fitted pieces, layered materials, no holes, real headpiece) | Back to ARI, never to Orel |
| AV0.1 | Pick / spec match | Picked items not changed here (moves, VFX, kit) match their picks-page preview; the section 8 items match THIS v2 spec. **Any visible difference = FAIL** | Revert to the pick / the spec |
| AV1.1 | Anchor | The Wyvern bow reads in a still at about 150 px, in hand and on the back | Bow scale x1.1 |
| AV1.2 | One dominant feature | Nothing competes with the bow (the cloak stays short, one pauldron only) | Cloak length to the hip; pauldron x0.9 |
| AV1.3 | Value bands | Dark 60-70%, mid 20-30%, glow under 8% | Cloth lighter (#3A5BB0) if there is no mid band |
| AV1.4 | Narrow | Visibly narrower than the Warrior and the Tank side by side | Pauldron x0.9 |
| AV1.5 | No bare skin | Only the face and hands show skin | Undersuit on the body map |
| AV1.6 | Face under the hood | Eyes and brows readable; no hood shadow over the eyes | Hood brim up and back; eye whites at least 6 px |
| AV1.7 | Deformation | No cloak or pauldron clipping in the Roll, Backflip and draw, at 0.25x | Split the cloak at the hips / pivot from the joint |
| AV1.8 | Feet | Boot soles on the floor in idle, run and the Roll landing | Offset per art-direction |
| AV2.1 | Hues | Dark leather, sapphire, brown straps, white. **No green, no cyan, no purple** | Name the piece; ARI fixes its texture |
| AV2.2 | Shell | Leather reads matte, metal edges read metal, nothing reads grey plastic | Rough 0.8 leather, metal 0.8 edges |
| AV2.3 | Seams | Thin #7FA6FF lines on the bow, bracers and vest; no panels, no bloom bands | Emissive strength down one step; line width x0.5 |
| AV2.4 | String | White solid, thin, no bloom line | Out of the emissive mask |
| AV3.1 | Town rim | Outline visible against the grass | Rim brightness up one step |
| AV3.2 | Arena rim | Light sapphire edge all around the outline | Left rim 1.6 -> 2.2 |
| AV3.3 | Hero vs VFX | AR attacks and the armour seams share one colour (#7FA6FF) | Seam colour = `sapphire.Acc` |
| AV3.4 | Telegraph safety | AR4 rain on the floor never hides a red enemy telegraph (hierarchy 1) | AR4 floor decal alpha down |
| AV3.5 | Grades | G1-G8 from grades-visual-ladder.md pass for the Archer | Per the G line |
| AV3.6 | Budgets | Set under 3,000 tris; hero under 12,500; 60 fps on PC, no drop at tier 1 | ARI decimates the heaviest piece |

**Must-pass four** (if time is short): AV1.1, AV2.1, AV1.6, AV3.1.

---

## Self-check (DANA)

1. **Does it answer the ask?** Yes: the same structure and standard as Tank v2 (palette, anchor, glowing vs solid, build notes and a numbered checklist), mapped onto the grade ladder. All Archer picks are kept.
2. **What's missing?** I haven't seen the Archer in game with Wildwatch (it was never imported, per its README), or the Wyvern bow's current colours. I read them from the configs and ARI's README. A QUINN BEFORE take comes first, as with the Tank.
3. **Risk:** (a) Light sapphire #7FA6FF is close to the Mage's frost white-cyan. When the Mage spec comes, the Mage moves whiter and colder (closer to #E7F4FF), not the Archer. (b) The hood is the most likely place for the face to vanish (AV1.6). (c) Dropping forest green changes a line in art-direction 4.2, so MAX should confirm it, since it was in the original table.

---

## 8. מה כאן משנה בחירה: אומץ (המתאם, 12-05)

**עדכון (אורל, 12-05 11:19):** כל הסטים נבנים מחדש מאפס, בלי צביעה מחדש ובלי שימוש בחלקים הישנים. השורות למטה מתארות את המראה של הבנייה החדשה.

**אורל (12-05 10:03): אין סבב בחירות למראה v2 של המחלקות.** הוא אישר את תקן הבנצ'מרק לכל המחלקות, והחלטות העיצוב מואצלות. לכן כל השורות למטה **אומצו כמו שהן במפרט**, ונבנות לפי סעיף 6. אין צורך באפשרות משולבת.

- **סט חדש בספיר, בלי ירוק ובלי תכלת:** הבחירה היא "set sapphire".
- **הקשת Wyvern (C):** הצבעים שכתבתי (זרועות כהות, קו ספיר, אחיזה חומה) אומצו.
- **ברדס וגלימה חדשה** (לסולם): חלקים שלא היו בתצוגה.

---

## 9. Shot list: Orel's before/after sample video (30-45 s)

Studio Play, real game place, real rig + set + weapon + VFX + sound. Townsfolk and HUD hidden. One fixed camera (benchmark cam, FOV 55, town spot), identical for BEFORE (`BenchmarkLook` false) and AFTER (true, Legendary). Output: BEFORE | AFTER side by side, full uncropped view, game audio, frame-checked.

| Time | Shot | Notes |
|---|---|---|
| 0-5 s | Idle | 3/4 front, full body |
| 5-12 s | Run | Run across the frame and back, same path both takes |
| 12-20 s | AR1 Quick Shot x3 | On the training dummy |
| 20-30 s | AR4 arrow rain | On the dummy group; the impact is fully in frame |
| 30-40 s | Grade strip (AFTER only, BEFORE side shows the old look still) | `ArmorGradeOverride` Common -> Legendary, 2 s each, idle front, the grade name on screen |

---

## 10. Design review fixes (plan-design-review, 12-05)

**Read order (what the eye reads first, second, third, at 150 px):** 1) the Wyvern bow (anchor); 2) the light sapphire #7FA6FF seams; 3) the white fletching and string. Anything that out-reads #1 is a FAIL (x1.2).

**States the build must cover (each one is filmed in Studio):**
| State | What the player sees |
|---|---|
| Town, daylight | dark set separates from the grass by value; rim per HeroRimConfig town values |
| Arena, dark | rim edge all around; seams read without blooming into bands |
| Low graphics / VfxLibTier 1 | no rim lights, no sparkles; seams and value bands alone still carry the read |
| Seen by another player | no rim (lights are local only): the bow plus the hood point must read |
| Hit / low HP | the hit flash never hides the outline for more than 0.15 s |
| Grades Common to Legendary | per grades-visual-ladder.md |

**Material layer added (Orel's pro bar = the Warrior normal-map retrofit):** every new piece ships a 1024 tangent-space **NormalMap** (plate bevels, rivets, leather grain or cloth weave), baked from a high-poly or a painted height pass, strength readable at gameplay distance and never noisy at 150 px. Shared 1024 set (ColorMap, RoughnessMap, MetalnessMap, NormalMap, EmissiveMask).

**Added checks:**
| # | Check | Pass when |
|---|---|---|
| AV4.1 | Class line-up | All 5 heroes at Legendary, side by side, rendered black (silhouette only): this class is told apart at a glance. Also in greyscale with seams on |
| AV4.2 | Other-player view | Seen from a second client (no rim), the class still reads at 150 px |
| AV4.3 | Normal map | Bevels and material grain read in the close-up; no shimmer or noise at gameplay distance |
