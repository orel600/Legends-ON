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

**יש סולם אחד של חמש דרגות (השמות והצבעים של ניר), וכל דרגה מגדילה את הציוד (הבחירה B).** את המראה של כל חלק קובעים הסט של המחלקה **שלך** והדרגה של מה שממלא את המשבצת. כך פריט שלל לא צריך מודל משלו: "שריון Rare" נראה על טנק כמו סט void בדרגת Rare, ועל לוחם כמו Stormguard בדרגת Rare. שום דבר לא נבנה פעמיים.

## 2. שלוש אפשרויות שבדקתי (brainstorming)

| | אפשרות | יתרון | חיסרון |
|---|---|---|---|
| **A (ההמלצה)** | השלל לובש את הסט של המחלקה בדרגה שלו. המפחה נותנת דרגת בסיס לחלקי השריון | 170 פריטים בלי 170 מודלים. כל מחלקה נשארת בצבעים שלה. גם שחקן בלי שלל רואה שינוי מהמפחה | צריך שלכל סט יהיו גם קסדה וגלימה (סעיף 5ב) |
| B | לשלל יש מודלים משלו (הקוביות של ניר), והסטים רק במפחה | הכי מעט עבודה עכשיו | שני מראות על אותו גוף. קסדה ירוקה מקוביות על טנק שחור-סגול שוברת את התקן, וכל מודל נבנה פעמיים |
| C | צבע הדרגה צובע את הציוד (ירוק, כחול, סגול, כתום) | הכי ברור איזו דרגה זו | עד 5 גוונים על גיבור, ולוחם "Rare" כחול נראה כמו מחלקה אחרת. נפסל |

## 3. מה משתנה בכל דרגה, ומה אף פעם לא

**אף פעם לא משתנה:** צבעי המחלקה (שלושה גוונים ועוד שחור ולבן), העוגן של הצללית, תאורת הקצה של הגיבור המקומי, הבגד התחתון הכהה. **גיבור Common נקרא בטלפון בדיוק כמו גיבור Legendary.** הדרגה מוסיפה גודל ועושר, לא קריאות.

**צבע הדרגה של ניר לא נוגע בגוף.** הוא מופיע רק בממשק: מסגרת האייקון בתיק, שם הפריט, שלט המפחה ולוח השחקנים.

**B, "הציוד גדל":** כל חלק נבנה פעם אחת בגודל המלא (Legendary), והדרגות הנמוכות הן גרסה קטנה ופשוטה שלו.

| דרגה | גודל החלק | שכבות | קווים זוהרים | נקודות לב ורונות | ניצוצות והילה |
|---|---|---|---|---|---|
| **Common** | 0.80 | שכבה אחת (בלי לוחות עליונים) | צבועים, לא זוהרים | - | - |
| **Uncommon** | 0.85 | שכבה אחת | צבועים, לא זוהרים | - | - |
| **Rare** | 0.90 | שתי שכבות | חצי עוצמה | - | - |
| **Epic** | 0.95 | שתי שכבות | עוצמה מלאה | דולקות | - |
| **Legendary** | 1.00 | כל השכבות | עוצמה מלאה | דולקות | ניצוצות הסט, הילת הנשק |
| **Boss** | | סטי האגדה של `GearConfig` (מיצורים בעולם), מעל הסולם | | | |

**העוגן הוא חריג אחד:** החלק המזהה של המחלקה (האמות של הטנק, הכתפייה הימנית של הלוחם) לא יורד מתחת ל-0.90, גם ב-Common. אחרת טנק חדש נראה כמו כל גיבור אחר.

## 4. מי קובע את הדרגה של כל משבצת

**כל משבצת מראה את הדרגה של מה שממלא אותה.**
- **שריון הגוף** (חזה, כתפיים, ירכיים, רגליים, אמות): פריט שלל אם יש. אם אין, הדרגה מהמפחה (`ArmorLevel` 1-5 = Common עד Legendary). כך מי שעוד לא מצא כלום רואה שינוי כבר מהקנייה הראשונה, ומהכסף של ההדרכה.
- **נשק, מגן, קסדה, גלימה:** רק משלל. בלי שלל, הנשק של המחלקה ב-Common, ובלי קסדה, מגן או גלימה.
- **קמע וטבעת:** לא נראים על הגוף (סעיף 5ב).
- ה-T1/T2/T3 של ARI הם פשוט קבוצות: T1 = Common-Uncommon, T2 = Rare-Epic, T3 = Legendary. זה מתאים ל-`armor-tiers-mapping.md`.

---

## 5. התשובות לניר

**(א) האם השלל יכול להשתמש בסטים של המחלקות לפי דרגה, במקום מודלים משלו?**
**כן, וזו ההמלצה.** הפריט שומר את מה שקבעת: סוג, דרגה ונתונים. **המראה** בא מהסט של המחלקה של מי שלובש אותו, בגודל של הדרגה. כלומר "קסדה Epic" על טנק היא קסדת void בגודל Epic, ועל קשת היא קסדת sapphire. 170 הפריטים שלך נשארים 170 פריטים, אבל צריך רק סט אחד לכל מחלקה. הקוביות שלך נשארות כגיבוי עד שהסט של אותה מחלקה מוכן, כך שאף פריט לא נעלם בינתיים.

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

לחשבונות של אורל (11982446898) ושל ניר (11983118048) יש כל סט בחינם. **ההמלצה:** הבעלות נותנת את הסט, והדרגה עדיין באה מהמפחה ומהשלל, כמו לכל שחקן. כך הם רואים את הסולם עובד כמו ששחקן יראה אותו. כדי לראות את המראה המלא אפשר להשתמש בבורר הדרגות של QA (סעיף 7, BOB 6). זו החלטה של שורה אחת ל-MAX.

---

## 7. Build notes (English)

### ARI: author once at Legendary, cut down
1. Every set is authored at Legendary (the class spec, e.g. `tank-visual-v2.md`). Every set gets **7 slots' worth of art:** body armour pieces, weapon, helmet, cloak, and a shield only for shield classes. No amulet or ring meshes.
2. **One MeshPart per piece**, plus a separate **top-layer** MeshPart where a piece has extra layers (dropped below Rare, and the second layer dropped below Legendary).
3. **Grade size comes from config scale** (0.80 / 0.85 / 0.90 / 0.95 / 1.00), so author pieces so they still sit on the body when scaled from the joint (pivot at the joint, the art-direction 8 rule). Anchor floor is 0.90.
4. **Seams painted in the ColorMap** in the class seam colour, so they read as flat lines with emissive off (Common, Uncommon).
5. **Two emissive masks per set:** `Mask_Seams` (Rare) and `Mask_Full` with core points and runes (Epic, Legendary).
6. Legendary is the budget worst case (art-direction 11), so passing it covers the cuts.

### BOB: one table, no new system
1. `ArmorGradeConfig` keyed by Nir's `RarityConfig` ids: `{ Scale, AnchorFloor = 0.9, Layers = 1|2|3, Mask = "None"|"Seams"|"Full", EmissiveStrength = 0|0.5|1, Sparkles = bool }`.
2. **Per slot:** the look = (wearer's class set, grade of the item in the slot). Body-armour slots fall back to the forge grade (`ArmorLevel` 1-5). Weapon, helmet, cloak and shield come from loot only. Amulet and ring are UI only.
3. **Loot item -> set piece map per class** (slot -> piece names). Until a class has its set, loot keeps Nir's current models (fallback, no blank slots).
4. Re-dress when `ArmorLevel` or any equipped item changes (no respawn needed).
5. The grade colour goes on UI only (bag frame, item name, forge sign, player list).
6. QA override: Studio-only workspace attribute `ArmorGradeOverride` = Common..Legendary.

### QUINN: grade checks (added to every class checklist)
| # | Check | Pass when |
|---|---|---|
| G1 | Readable at every grade | Common and Legendary have the same anchor, outline and rim in a still at about 150 px |
| G2 | No rarity colour on the body | No grade colour anywhere on the hero, at any grade |
| G3 | Visible growth (look B) | Each grade is visibly bigger or richer than the one below, side by side |
| G4 | Class set on loot | An Epic loot helmet on the Tank shows the void helmet at 0.95, not a cube model |
| G5 | Loot wins its slot | A loot chest piece shows at its own grade; other slots keep theirs |
| G6 | Re-dress | Buying a forge level or equipping loot changes the look with no respawn |
| G7 | Joints | No floating or sunken pieces at 0.80 (Common) in idle, run and the class's biggest move |
| G8 | Budgets | Legendary under the class budgets; 60 fps on PC, no drop at tier 1 |

---

## Self-check (DANA)

1. **Does it answer the ask?** Yes: a 5-grade ladder with look B, 7 slots mapped onto class sets and T1/T2/T3, what never changes, Tank v2 as the Legendary rung, ARI's authoring rules, and Nir's three questions in plain words.
2. **What's missing?** I haven't seen the "מראה דרגות" B preview itself, only its label from the relay, so the scale steps (0.80-1.00) are my numbers for "grows", not Nir's. If the B preview shows other steps, use those. Timing in (c) is an order, not dates.
3. **Risk:** (a) Scaled pieces float or sink at 0.80. G7 checks it on the real rig. (b) Five grades times five classes means 25 looks to film. If two grades look the same on video (G3), merge them in config instead of adding art. (c) Shield classes: only some classes hold one, so a shield drop is "stats only" for the others. Nir should know this is a choice, not a missing feature.
