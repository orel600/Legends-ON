# סולם הדרגות של המראה: תקן המראה החדש על הדרגות של ניר

**למי:** MAX, ARI, BOB ו-QUINN. ההסבר בעברית, והוראות הבנייה באנגלית. סעיף 5 הוא התשובה לשלוש השאלות של ניר, והמתאם יענה לו ממנו ב-Slack.
**הבקשה (אורל, 12-05 09:24):** "תתחשב ברעיון הגריידים של ניר", כך שהטנק v2 ייבנה כשלב אחד בסולם ולא כמבוי סתום.
**מבוסס על:**
- `RarityConfig.luau` (ניר, 1.12): Common, Uncommon, Rare, Epic, Legendary, Boss, סולם אחד למפלצות ולציוד
- הבחירה בדף הבחירות "מראה דרגות" = **B** אצל אורל וגם אצל ניר: "הציוד גדל בכל דרגה"
- ההודעה של ניר ב-#the_begining (12-04 18:26): 170 פריטי שלל, 7 סוגים × 5 דרגות
- `armor-tiers-mapping.md` (מפחה, `ArmorLevel`, T1-T3, "השלל מנצח במשבצת שלו")
- `art-direction.md`, `tank-visual-v2.md`

---

## 1. ההחלטה במשפט אחד

**יש סולם אחד של חמש דרגות (השמות והצבעים של ניר), והמראה עוקב 1:1 אחרי התצוגה B שאורל וניר בחרו: בכל דרגה נוספים חלקים והגימור משתפר. בלי הגדלה ובלי הקטנה של חלקים.** את המראה של כל חלק קובעים הסט של המחלקה **שלך** והדרגה של מה שממלא את המשבצת. כך פריט שלל לא צריך מודל משלו: "שריון Rare" נראה על טנק כמו סט void בדרגת Rare, ועל לוחם כמו Stormguard בדרגת Rare. שום דבר לא נבנה פעמיים.

## 2. שלוש אפשרויות שבדקתי (brainstorming)

| | אפשרות | יתרון | חיסרון |
|---|---|---|---|
| **A (ההמלצה)** | השלל לובש את הסט של המחלקה בדרגה שלו. המפחה נותנת את הדרגה לסט המלא | 170 פריטים בלי 170 מודלים. כל מחלקה נשארת בצבעים שלה. גם שחקן בלי שלל רואה שינוי מהמפחה | צריך שלכל סט יהיו גם קסדה וגלימה (סעיף 5ב) |
| B | לשלל יש מודלים משלו (הקוביות של ניר), והסטים רק במפחה | הכי מעט עבודה עכשיו | שני מראות על אותו גוף. קסדה ירוקה מקוביות על טנק שחור-סגול שוברת את התקן, וכל מודל נבנה פעמיים |
| C | צבע הדרגה צובע את הציוד (ירוק, כחול, סגול, כתום) | הכי ברור איזו דרגה זו | עד 5 גוונים על גיבור, ולוחם "Rare" כחול נראה כמו מחלקה אחרת. נפסל. החריג היחיד הוא עיטורי הזהב ב-Legendary (סעיף 3) |

## 3. מה משתנה בכל דרגה, ומה אף פעם לא

**אף פעם לא משתנה:** צבעי המחלקה (שלושה גוונים ועוד שחור ולבן), תאורת הקצה של הגיבור המקומי, הבגד התחתון הכהה, והנשק של המחלקה ביד. הדרגה מוסיפה חלקים וגימור, לא צבע.

**צבע הדרגה של ניר לא נוגע בגוף, חוץ מחריג אחד:** עיטורי זהב דקים ב-Legendary בלבד (כמו בתצוגה B). בכל השאר הצבע מופיע רק בממשק: מסגרת האייקון בתיק, שם הפריט, שלט המפחה ולוח השחקנים.

**התצוגה B, 1:1 (לפי הקריאה של ARI):**

| דרגה | חלקים | גימור | קווים זוהרים | נקודות לב ורונות | עוד |
|---|---|---|---|---|---|
| **Common** | הגוף בלבד (עם הבגד התחתון של המחלקה) | - | - | - | - |
| **Uncommon** | + אמות/מגיני זרוע ומגפיים | שריון פשוט | - | - | - |
| **Rare** | + חזה, ברכיים, שוקיים | שריון מלא | **צבועים**, לא זוהרים | - | - |
| **Epic** | הסט המלא (כתפיים, ירכיים, גב וכל השאר) | שריון מלא | זוהרים, מחצי עוצמה ועד עוצמה מלאה | - | ניצוצות הסט (נצנוצים על הלוחות) |
| **Legendary** | + קסדה, גלימה | + **גוון ברונזה כהה** על השריון וקווי זהב דקים | עוצמה מלאה | **המסכה המלאה** דולקת | ניצוצות, הילת הנשק |
| **Boss** | סטי האגדה של `GearConfig` (מיצורים בעולם), מעל הסולם | | | | |

**"מחצי עוצמה ועד מלאה" ב-Epic:** הקווים נדלקים ב-Epic בחצי עוצמה, ומגיעים לעוצמה מלאה ב-Legendary יחד עם המסכה המלאה (נקודות הלב והרונות).

**איך העוגן מסתדר בלי הגדלה:** העוגן מופיע בדרגה שבה החלק שלו נכנס. אצל הטנק (אמות) זה Uncommon, אצל הקשתית (הקשת) זה מההתחלה, כי זה הנשק. אצל הלוחם (כתפייה ימנית) זה רק Epic, כי הכתפיים נכנסות עם הסט המלא. ב-Common וב-Uncommon הלוחם נקרא מהחרב, מהגלימה החסרה ומתאורת הקצה. זה מחיר מודע של B, ו-QUINN בודק אותו (G1).

## 3א. המסע של השחקן לאורך הסולם (plan-design-review)

| רגע | מה השחקן עושה | מה הוא מרגיש | מה נותן את זה |
|---|---|---|---|
| 5 שניות | נולד, Common | "זה הטנק שלי" | הנשק, הצללית, תאורת הקצה |
| 5 דקות | קונה רמה במפחה בכסף של ההדרכה, Uncommon | "קיבלתי משהו" | חלקים חדשים על הגוף מיד, בלי מוות (הלבשה מחדש) |
| כמה סשנים | Rare, ואז Epic | "אני נראה רציני" | הקווים נצבעים, ואז זוהרים. הניצוצות מתחילים ב-Epic |
| שבועות | Legendary | "אני אגדה" | קסדה, גלימה, גוון ברונזה וזהב דק |

## 4. מי קובע את הדרגה של כל משבצת

**כל משבצת מראה את הדרגה של מה שממלא אותה.**
- **שריון הגוף** (חזה, כתפיים, ירכיים, רגליים, אמות, מגפיים): פריט שלל אם יש. אם אין, הסט לפי דרגת המפחה (`ArmorLevel` 1-5 = Common עד Legendary), עם החלקים של אותה דרגה בטבלה. כך מי שעוד לא מצא כלום רואה שינוי כבר מהקנייה הראשונה, ומהכסף של ההדרכה.
- **נשק, מגן, קסדה, גלימה:** משלל, בגימור של הדרגה של הפריט. מהמפחה, קסדה וגלימה מגיעות רק ב-Legendary (כמו בתצוגה B). בלי שלל, הנשק של המחלקה ב-Common.
- **פריט שלל תמיד מופיע במשבצת שלו, גם אם דרגת המפחה עוד לא "פתחה" אותה.** קסדה Rare משלל נראית על גיבור Uncommon, עם הגימור של Rare (קווים צבועים, בלי זהב).
- **קמע וטבעת:** לא נראים על הגוף (סעיף 5ב).
- ה-T1/T2/T3 של ARI הם פשוט קבוצות: T1 = Common-Uncommon, T2 = Rare-Epic, T3 = Legendary. זה מתאים ל-`armor-tiers-mapping.md`.

---

## 5. התשובות לניר

**(א) האם השלל יכול להשתמש בסטים של המחלקות לפי דרגה, במקום מודלים משלו?**
**כן, וזו ההמלצה.** הפריט שומר את מה שקבעת: סוג, דרגה ונתונים. **המראה** בא מהסט של המחלקה של מי שלובש אותו, בגימור של הדרגה. כלומר "קסדה Epic" על טנק היא קסדת void עם קווים זוהרים, ו-Legendary מוסיפה עיטורי זהב. על קשתית זו קסדת sapphire. 170 הפריטים שלך נשארים 170 פריטים, אבל צריך רק סט אחד לכל מחלקה. הקוביות שלך נשארות כגיבוי עד שהסט של אותה מחלקה מוכן, כך שאף פריט לא נעלם בינתיים.

**(ב) האם הסטים מכסים קסדה, גלימה, קמע וטבעת, או רק נשק ושריון?**
- **נשק ושריון גוף: כן,** כבר היום.
- **קסדה וגלימה: עוד לא בכל הסטים, וזה מה שנוסיף.** ללוחם יש גלימה ואין קסדה. לטנק אין אף אחת מהן. כל סט חדש יקבל את שתיהן.
- **מגן:** רק למחלקות שמחזיקות מגן. מחלקה שהידיים שלה תפוסות (המוטות של הטנק, הקשת, המטה, הפגיונות) מקבלת את הנתונים של המגן בלי מודל, כי מגן שלא מחזיקים לא נראה ביד.
- **קמע וטבעת: לא על הגוף.** הם קטנים מדי כדי להיראות בטלפון (התקן שלנו לא מאפשר חלק קטן מ-0.15 סטאדס, כי הוא הופך לרעש). הם מופיעים באייקון בתיק ובצבע הדרגה, וב-Legendary מוסיפים ניצוץ קטן אחד לניצוצות של הסט.

**(ג) מתי זה ב-main?**
סדר ריאלי, מחלקה אחת בכל פעם. BOB ו-ARI ייתנו תאריכים:
1. **הטנק v2** (בעבודה עכשיו) בגודל המלא, Legendary.
2. **מערכת הדרגות:** טבלה אחת וההלבשה מחדש כשמשהו משתנה (BOB), ואז הדרגות של הטנק כגרסאות קטנות של v2 (ARI), כולל קסדה וגלימה. **מכאן השלל של הטנק כבר לובש את void.**
3. **הלוחם** (Stormguard V2 כבר אושר): הוספת קסדה והדרגות.
4. **הקשת, המכשף, המתנקש** לפי הסדר הזה, אותו תהליך.
עד שמחלקה מגיעה לתור, השלל שלה מוצג בקוביות שבנית.

## 6. הסטים בחינם של אורל וניר

לחשבונות של אורל (11982446898) ושל ניר (11983118048) יש כל סט בחינם. **הוכרע (MAX, 12-05):** הבעלות נותנת את הסט, והדרגה עדיין באה מהמפחה ומהשלל, כמו לכל שחקן. כדי לראות את המראה המלא יש בורר דרגות ב-Studio (סעיף 7, BOB 6).

---

## 7. Build notes (English)

### ARI: author once at Legendary, grades drop pieces and finish (no scaling)
1. **Every set is a full new build (Orel 12-05 11:19): no retints, no reuse of old set meshes.** Every set is authored at Legendary (the class spec, e.g. `tank-visual-v2.md`), with **every slot's art:** body pieces, weapon, helmet, cloak, and a shield only for shield classes. No amulet or ring meshes.
2. **One MeshPart per piece**, grouped by the grade it enters: Uncommon = forearm/bracer + boots; Rare = chest, knee, shin; Epic = the rest of the body set (shoulders, hips, back...); Legendary = helmet + cloak + gold-trim pieces.
3. **No grade scaling.** Pieces are authored at one size. Each piece must look finished on its own, with no open edges or floating straps, when its neighbours from higher grades are absent.
4. **Gold trims are a Legendary-only ColorMap swap, never separate MeshParts** (Tank AFTER 5d083cb: separate gold parts became thick bands and loose slivers and cost about 18 parts). Per the B preview (G0, 12-05): the shell tints to dark bronze #2A2014 (instead of the class shell colour) plus thin painted edge lines #B8862E, metal 1, roughness 0.35, under 3% of the front, only on the anchor's rim, one chest edge and the helmet band. Never bright bands, never on boots, knees or shoulders.
5. **Seams painted in the ColorMap** in the class seam colour, so they read as flat lines with emissive off (Rare).
6. **Two emissive masks per set:** `Mask_Seams` (seams only: Epic, half then full) and `Mask_Full` (seams + core points + runes: Legendary).
7. Legendary is the budget worst case (art-direction 11), so passing it covers the lower grades.

### BOB: one table, no new system
1. `ArmorGradeConfig` keyed by Nir's `RarityConfig` ids: `{ Groups = {"Base"|"Uncommon"|"Rare"|"Epic"|"Legendary"...}, Mask = "None"|"Seams"|"Full", EmissiveStrength = 0|0.5|1, GoldTrim = bool, Sparkles = bool }`. Common `{}` / None / 0; Uncommon `{Uncommon}` / None / 0; Rare `{Uncommon, Rare}` / None / 0 (painted seams); Epic `{Uncommon, Rare, Epic}` / Seams / 0.5, Sparkles (B preview: glints start at Epic); Legendary all groups / Full / 1, GoldTrim (bronze shell + gold lines), Sparkles. **Class weapon details may be grade-gated too, per B** (e.g. the Tank rod checker from Rare): `WeaponDetailFrom = "Rare"` per class. If the preview shows Epic at full glow, set Epic to 1.
2. Each set lists its pieces per group (`ArmorSetConfig.<Set>.Grades.<Group> = { piece names }`).
3. **Per slot:** the look = (wearer's class set, grade of the item in the slot). Body slots without loot follow the forge grade (`ArmorLevel` 1-5). A loot item always shows in its slot, with its own grade's finish, even if the forge grade has not reached that slot. Weapon, helmet, cloak and shield come from loot (the forge adds the helmet and cloak only at Legendary). Amulet and ring are UI only.
4. Until a class has its set, loot keeps Nir's current models (fallback, no blank slots).
5. Re-dress when `ArmorLevel` or any equipped item changes (no respawn needed).
6. The grade colour goes on UI only (bag frame, item name, forge sign, player list), except the Legendary gold trims.
7. Owner accounts (Orel, Nir) follow the normal ladder. QA override: Studio-only workspace attribute `ArmorGradeOverride` = Common..Legendary.

### QUINN: grade checks (added to every class checklist)
| # | Check | Pass when |
|---|---|---|
| G0c | Class line-up | The 5 classes at the same grade, side by side as black silhouettes: each told apart at a glance (sameness risk: every class is dark shell + seams) |
| G0b | Benchmark tier (Orel 11:19) | Each class at Legendary, in-game screenshot beside the Warrior StormguardV2, same camera: same quality tier. Sets are full new builds; no retint or reuse of old set meshes. Else back to ARI, never to Orel |
| G0 | Studio only, pick match | Filmed in Studio Play in the real game on the real rigs (no phone device, no test place). Any difference from the picks-page B preview = FAIL |
| G1 | Readable at every grade | At Common the hero still reads as its class in a still at about 150 px (weapon, outline, rim); the anchor appears at the grade its piece enters |
| G2 | No rarity colour on the body | No grade colour on the hero at any grade, except Legendary: a dark bronze shell tint #2A2014 plus thin gold edge lines (under 3%), never bright bands |
| G3 | Visible growth (look B 1:1) | Each grade adds the pieces and finish in the table, matching the picks-page B preview side by side |
| G4 | Class set on loot | An Epic loot helmet on the Tank shows the void helmet with glowing seams, not a cube model |
| G5 | Loot wins its slot | A loot chest piece shows at its own grade; other slots keep theirs |
| G6 | Re-dress | Buying a forge level or equipping loot changes the look with no respawn |
| G7 | Pieces alone | At each grade, no open edges, gaps or floating straps where higher-grade pieces are missing, in idle, run and the class's biggest move |
| G8 | Budgets | Legendary under the class budgets; 60 fps on PC, no drop at tier 1 |

---

## Self-check (DANA)

1. **Does it answer the ask?** Yes: a 5-grade ladder that follows the B preview 1:1 (pieces and finish, no scaling), 7 slots mapped onto class sets and T1/T2/T3, what never changes, Tank v2 as the Legendary rung, ARI's authoring rules, and Nir's three questions in plain words.
2. **What's missing?** The grade table follows ARI's read of the B preview (12-05), not my own viewing of it. Timing in (c) is an order, not dates.
3. **Risk:** (a) Pieces shown without their higher-grade neighbours can leave open edges or floating straps. G7 checks it on the real rig. The Warrior's anchor only arrives at Epic, which G1 watches. (b) Five grades times five classes means 25 looks to film. If two grades look the same on video (G3), merge them in config instead of adding art. (c) Shield classes: only some classes hold one, so a shield drop is "stats only" for the others. Nir should know this is a choice, not a missing feature.
