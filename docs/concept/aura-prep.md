# הילה ואפקטים סביב הדמויות: הכנה

**למי:** אורל וניר, ו-ARI.
**מה זה:** מה יש לנו כבר באפקטים, מה הדבר הקטן ביותר שכדאי לבנות ראשון, ואילו החלטות הן שלך **לפני** שבונים.
**מה אין כאן:** מספרים של משחק. זה מסמך מראה בלבד.
**איך עובדים:** מפרט → **תצוגה אחת אמיתית** → תיקונים קטנים עד שזה נראה נכון. הכול ב-VFX Studio, כמו שביקשת.

---

## 1. מה קיים היום, ומה זמני

יש לנו **שישה אפקטים** שנבנו ב-VFX Studio ומשותפים לכל הנשקים: ניצוצות, אובך, גחלים, חיתוך, ברק ופגיעה.

**שתי עובדות שכדאי לדעת לפני הכול:**

1. **כל השישה לבנים.** אין היום שום צבע שמייחד דמות אחת. זו הסיבה המרכזית שהאפקטים נראים "שטוחים".
2. **אין היום הילה על אף דמות.** האור הסגול הרך על הטנק ועל המתנקש הוא **כדי לראות אותם בחושך**, ולא אפקט. (ועל המתנקש הוא כמעט לא נראה — זו השאלה שחיכתה לך.)

| דמות | מה כבר קיים | מה זמני או ריק |
|---|---|---|
| **לוחם** | הכי עשיר: חיתוך על הלהב, ברק על החוד, ניצוצות על הלהב, **ועוד שלושה שכבר פועלים כל הזמן** — אובך על הלהב וגחלים בליבה ובידית. **והצבעים שלו כבר אושרו:** תכלת וסגול | **שלושת הערוצים האלה לבנים ופשוטים.** מה שחסר הוא צבע ועומק, ולא הדלקה. (ה-0 שרשום אצלם הוא רק ההתפרצות ברגע המכה, שעוד לא קיימת) |
| **טנק** | ניצוצות בראשי הפטישים, ברק במהלך הכבד | האור הסגול הוא קריאות, לא הילה. אין לו צבע משלו |
| **קשתית** | ניצוצות במקום החץ, ברק ביריית הקשת הטעונה | אין צבע משלה |
| **קוסמת** | ניצוצות בגביש המקל. הגביש תכלת | **"קריסה" — שלושת החיבורים קיימים וריקים:** כדור, אותיות, טבעת. מחכים לאפקטים |
| **מתנקש** | חיתוך מתחלף בין שתי הלהבות, ניצוצות | אין צבע משלו. האור בחושך כמעט לא נראה |

**מגבלה אחת שמשנה את התכנון:** הקוד לא נוגע באפקטים, בכוונה — הוא רק מחליט **איפה** הם וכמה. ולכן **צבע לכל דמות פירושו אפקטים חדשים שנבנים ב-VFX Studio,** ולא צביעה בקוד. זה בסדר, רק צריך לדעת שזו עבודה ב-Studio ולא שורת קוד.

---

## 2. ההמלצה: תצוגה אחת, על הלוחם

**דמות אחת, בלי שום דבר חדש בקוד.** למה דווקא הלוחם:

- **הצבעים שלו כבר אושרו** (תכלת וסגול של חרב הברק), ולכן אין מה להחליט כדי להתחיל.
- **שלושת הערוצים שלו כבר רצים במשחק,** פשוט לבנים ושטוחים. התצוגה היא **לעצב אותם מחדש ב-Studio** (צבע ושתי שכבות), ולהוסיף את ההתפרצות ברגע המכה. **אפס קוד חדש, אפס חיבורים חדשים.**
- **הם שלו בלבד:** האובך והגחלים משמשים רק את חרב הברק, ולכן אפשר לשנות אותם במקום בלי להשפיע על אף דמות אחרת. **לא כך הניצוצות** — הם משותפים לכל חמשת הנשקים, ולכן ניצוצות בצבע של דמות הם **אפקט חדש** לידם, ולא שינוי של הקיים.
- אם זה עובד עליו, אותו מבנה בדיוק חוזר על ארבע הדמויות האחרות עם הצבע שלהן.

**מה בתצוגה:**

| | **במנוחה** (עומד, הולך) | **בקרב** (ברגע המכה) |
|---|---|---|
| אובך על הלהב | שכבה רכה ורחבה, חלשה, **מאחור** | מתחזקת לרגע |
| גחלים בליבה ובידית | מעט, עולות לאט | התפרצות קצרה |
| ניצוצות | מעט, קרוב ללהב | מה שיש היום |

**השפה: סערה, לא חיה.** קשתות, ניצוצות, אובך וגחלים. **אין טפרים, אין קוצים, ואין מוטיב של חיה** — לא כי זה לא יפה, אלא כי זה לא המשחק שלנו.

**ומה הופך "שטוח" ל"תלת-ממדי":** שתי שכבות ולא אחת — משהו **רך ורחב מאחור** ומשהו **קטן ובהיר מלפנים** — ותנועה אחת איטית שלא נעצרת (גחלים שעולות). זה כל הסוד, ואת זה אפשר לראות בתצוגה אחת ולתקן.

---

## 3. מה שאתה צריך להחליט לפני שבונים

| # | ההחלטה | האפשרויות | ההמלצה שלי |
|---|---|---|---|
| 1 | **איפה ההילה יושבת** | על הנשק / סביב הגוף / טבעת על הרצפה | **על הנשק.** החיבורים קיימים, זה נקרא בחושך, וזה לא מתנגש עם המודל של הדמות. טבעת על הרצפה היא כבר השפה של "קריסה" |
| 2 | **גודל** | קטן וצמוד / הילה רחבה | **קטן וצמוד.** ארבעה שחקנים ו-15 יצורים על מסך אחד: הילה רחבה תתערבב עם הבזקי הפגיעה ועם המסגרות של היצורים |
| 3 | **מתי זה פועל** | תמיד חלש + התפרצות במכה / רק בקרב | **תמיד חלש + התפרצות.** ככה גם אין צורך בשום קוד חדש |
| 4 | **צבע לכל דמות** | אחד לכולם / אחד לכל דמות | **אחד לכל דמות.** ללוחם ולקוסמת כבר יש (תכלת-סגול, ותכלת); **לטנק, לקשתית ולמתנקש אין, וזו ההחלטה האמיתית שלך** |
| 5 | **המוטיב** | סערה / אותיות וסמלים / אלמנט לכל דמות | **סערה ללוחם, ואז מוטיב אחד לכל דמות מהנשק שלו.** זה גם מרחיק אותנו מהמוטיב של המדריך, וזה גם מה שהופך חמש דמויות לחמש |

---

## 4. For ARI and BOB (English)

**Read-only survey. Nothing here changes code or stats.**

| Source | What it holds today | Gap |
|---|---|---|
| `src/shared/VFX/CombatKit.model.json` | six VFX Studio emitters: `VFXSparks`, `VFXHaze`, `VFXEmbers` (rest, enabled) and `VFXSlash`, `VFXBolt`, `VFXImpact` (burst) | **all six are white**, same rate and lifetime: no per-character identity exists yet |
| `CombatVFXConfig.RestSparks` | rest sparks per weapon hook + `StrikeCount` burst on any damaging action | **this is already the idle-vs-combat pattern** an aura needs — no new code path |
| `CombatVFXConfig.OnAction` | assassin stabs (alternating blades), `ArcherPierce`, `TankEarthBreaker` | nothing for the warrior's or mage's named moves beyond Stormrend's own wiring |
| `StormrendConfig.VFX` | `Slash` → `VFX_Blade`, `Bolt` → `VFX_Tip`, `Sparks` → `VFX_Blade` (4), and **`Haze`, `CoreEmbers`, `PommelEmbers` running at rest** on `VFX_Blade`, `VFX_Core`, `VFX_Pommel` | those three are **already on, white and plain** — `Count 0` is only the **strike burst**, not an off switch. They need re-authoring, and raising `Count` adds the burst |
| Emitter sharing | `VFXHaze` and `VFXEmbers` are used **only by Stormrend**; `VFXSparks` is the **rest emitter on all five weapons** | Haze and Embers can be re-authored **in place**. Per-character **sparks** need a **new emitter** in `CombatKit` plus a name change in `CombatVFXConfig.RestSparks` — re-authoring `VFXSparks` would recolour all five characters at once |
| `StormrendConfig.Colors` | `Bolt` cyan, `Core` violet, `Plasma`, `White` | an **approved** palette — the only character that has one |
| `MageKitConfig.Collapse.Hooks` | `Collapse_Sphere`, `Collapse_Glyphs`, `Collapse_Ring` on the root | declared and empty: the move is in the game with no authored effect |
| `CrystalStaffConfig` | crystal colour, `VFX_CrystalCore` hook | rest sparks only |
| `ArenaConfig.Readability.CharacterNightFill` | a soft lavender `PointLight` on the tank and assassin | **readability, not aura** — and ARI measured it barely showing on the assassin |

**The constraint to design around:** both `CombatVFXConfig` and `StormrendConfig` state that code never changes an emitter property — only where it goes and how many are emitted. **Per-character colour therefore means new emitters authored in VFX Studio and re-dumped into `CombatKit`, not code tinting.**

**Recommended first preview — the warrior, and nothing else:** **re-author** `VFXHaze` and `VFXEmbers` in VFX Studio in the Stormrend palette (they are Stormrend-only, so this is safe in place), then raise `Haze`/`CoreEmbers`/`PommelEmbers` `Count` off 0 to add the strike burst. No new hook, no new config field, no code. **Leave `VFXSparks` alone** in this pass — it is shared, and giving the warrior his own sparks is a new emitter plus a config name, which belongs in the step after the look is agreed. Two layers per channel (a wide soft pass behind, a small bright pass in front) and one slow continuous motion are what read as dimensional rather than flat.

**Then, in order:** the mage's three Collapse hooks (the only move in the game with no effect at all), then the tank, assassin and archer once Orel picks their colours.

**Budget note:** an aura runs continuously on up to four characters at once, unlike every effect we have, which fires per hit. `CreatureRim` already caps at 20 outlines because Roblox renders 31 highlights; particles are a different budget, but the same wave is where it will be felt. **QUINN should measure the preview on a phone with a full wave before it is copied to five characters.**

---

## 5. בדיקה עצמית (DANA)

1. **זה עונה על מה שהתבקש?** כן: מה קיים לכל דמות ומה זמני, תצוגה אחת קטנה עם מנוחה מול קרב, וחמש החלטות שהן של אורל — ובלי שום מספר של משחק. **המוטיב של המדריך לא הועתק,** ובמקומו השפה שכבר אושרה על חרב הברק.
2. **מה חסר?** (א) **לא ראיתי את האפקטים בעיניים,** רק את הקבצים: ייתכן שמשהו שכתוב כאן "לבן" נראה אחרת במשחק, ולכן השלב הראשון הוא תצוגה ולא בנייה. (ב) הצבעים של הטנק, הקשתית והמתנקש לא קיימים, וזו החלטה של אורל ושל NOVA. (ג) לא נבדק מה הילה רצה עושה לטלפון.
3. **האם זה כבר קיים, ומה הסיכון?** **חצי מהתצוגה כבר רץ במשחק** (שלושת הערוצים של הלוחם, לבנים) — זה היתרון הגדול, ולכן ההמלצה היא הוא. **תיקון של QUINN:** בגרסה הראשונה כתבתי שהם "מכובים"; הם פועלים, וה-0 הוא רק ההתפרצות במכה. ההבדל חשוב, כי זה אומר ש**התצוגה היא עיצוב מחדש ולא הדלקה.** **סיכונים:** (א) **הילה היא האפקט הראשון שרץ כל הזמן,** ולא פעם במכה; זה הסיכון האמיתי לביצועים, ולכן דמות אחת לפני חמש. (ב) **הילה רחבה תילחם בקריאות שתיקנו הלילה** — הבזק הפגיעה, מסגרות היצורים והאור בחושך; לכן "קטן וצמוד". (ג) חמישה צבעים שנבחרים בנפרד יכולים לא להתחבר לסגנון אחד, ולכן כדאי שאורל ו-NOVA יבחרו את שלושת החסרים **ביחד**, בבת אחת.
