# שלב 1: ארבעה חדרים, עשרה גלים, גרסה 1

**מה זה:** שלב 1 כארבעה חדרים ועשרה גלים, ועשרה סוגי יצורים שונים.
**למי:** אורל וניר.
**מה מאושר ומה לא:** **המבנה מאושר** (ארבעה חדרים, עשרה גלים, חדר חדש כל שלושה גלים, קפיצה וגובה, והמראה של לילה וערפל). **כל המספרים וסדר הסוגים הם הצעה**, וניחוש ראשון בלבד, ו-QUINN יבדוק אותם במשחק.

**כלל גישה (הכיוון של אורל, 20.11, טעון אישור שלו ושל ניר):** **שלב 1 חייב להיות אפשרי לבד. משלב 2 והלאה — רק עם שחקנים אחרים.** הפרטים והשאלות הפתוחות: `stage-access-rule.md`.

*Access rule: Stage 1 must be beatable solo; Stage 2 and later are multiplayer-only (Orel 20.11, pending Orel + Nir confirmation). See `stage-access-rule.md`.*

## מה אורל כבר החליט (16.11.2026, דרך NOVA)

- לשלב 1 יש **10 גלים**.
- כל גל הוא **סוג יצור אחר**, כלומר 10 סוגים שונים: תערובת של חיות ויצורים יחד עם מפלצות.
- בגלים הראשונים יש **הרבה** יצורים מעצבנים שמתים מהר אבל מכים חזק. בגלים המאוחרים יש **פחות** יצורים, רציניים וקשים יותר.
- **ארבעה חדרים עצומים:** גלים 1–3 בחדר הראשון, 4–6 בשני, 7–9 בשלישי, וגל 10 בחדר הרביעי. **כל שלושה גלים נפתח חדר חדש.**
- **המראה:** לילה כהה ומפחיד, שטח גדול מאוד, עצים יבשים וחשופים, וערפל נמוך.
- **קפיצה:** השחקנים חייבים לדעת לקפוץ, והחדרים צריכים להיות מעניינים לתזוזה, "כמו ב-Rakion": מפלסים, במות אבן, וחיבורים שקופצים עליהם.
- **עשרת הסוגים של NOVA קיימים כקונספט** (מספרי זיהוי, ולא סדר הגלים): 1 מטרד קטן, 2 מסתער עם קרניים, 3 ארבע-רגליים משוריין, 4 סירנה מעופפת, 5 רץ קוצים, 6 קופץ לסתות, 7 נחש, 8 ליבה מרחפת, 9 זרועות שורש, 10 בריון לוחות.
- **"יאללה תטמיעו":** **המבנה מאושר לבנייה.** המספרים המדויקים וסדר הסוגים נשארים הצעה.

## מה המסמך הזה לא עושה

- **הוא לא מעצב מראה.** כל המראה והקונספט החזותי של היצורים הם של עובד הדמויות של NOVA. כאן יש רק **מקומות ריקים** בשמות W1 עד W10, ואיך הם מתנהגים. גם כיוון הלילה, העצים היבשים והערפל הוא של NOVA: כאן רק כתוב מה הוא מחייב בעיצוב הקרב.
- הוא לא קובע מידות: גודל החדרים, גובה הבמות ואורך הקפיצה לא נקבעו, והם יבואו מ-NOVA ומ-ARI.
- התפקידים נבחרו כך שחלקם מתאימים באופן טבעי לחיה (נשיכה בלהק, הסתערות, מעופף, תופס) וחלקם למפלצת (משוריין, מחזק, בריון). **מי חיה ומי מפלצת: החלטה של NOVA.**
- הוא לא משנה את `first-playable-v1.md`. איפה שהוא מציע תיקון למסמך ההוא, זה כתוב במפורש, ו-MAX מחזיק רשימת תיאום.

---

## 1. המבנה: ארבעה חדרים ועשרה גלים

### 1.1 ארבעת החדרים

| חדר | גלים | מה קורה בסוף |
|---|---|---|
| חדר 1 | W1, W2, W3 | בסוף W3 נפתח המעבר לחדר 2 |
| חדר 2 | W4, W5, W6 | בסוף W6 נפתח המעבר לחדר 3 |
| חדר 3 | W7, W8, W9 | בסוף W9 נפתח המעבר לחדר 4 |
| חדר 4 | W10 | סוף השלב |

**כללים (הצעה, המספרים ניחוש ראשון):**

- **מעבר בין חדרים:** בסוף הגל השלישי בחדר נפתח מעבר. ההפסקה שם ארוכה יותר: **25 שניות** במקום 15, וכולם מתרפאים במלואם. הגל הבא מתחיל כשכל השחקנים החיים נכנסו לחדר, או אחרי 25 שניות.
- **אף אחד לא נשאר מאחור:** ברגע שהגל הבא מתחיל, כל מי שעוד לא נכנס לחדר הפעיל **מועבר אוטומטית לפתח שלו**. גם מי שמת וחוזר בתחילת גל מופיע בחדר הפעיל, ולא בחדר שבו מת. בלי הכלל הזה, שחקן אחד שנשאר בחדר הקודם תוקע את כולם: הוא לא נלחם, הוא לא מת, והגל לא נגמר.
- **אין חזרה אחורה:** המעבר נסגר מאחור, כדי שלא יברחו מהקרב לחדר ריק. (אם אורל יעדיף שאפשר לחזור, זה שינוי של שורה אחת.)
- **יצורים לא עוברים חדר:** כל יצור קשור לחדר שלו. יצור שנשאר בחדר הקודם נעלם בסוף הגל.
- **לקפוץ ולזוז:** כל חדר צריך לפחות שני מפלסים ובמה אחת גבוהה שאפשר להילחם עליה. התפקידים שמנצלים גובה: **W2 (יורק)** יושב על במה ומאלץ לטפס או לעקוף, **W4 (מעופף)** נח על במות גבוהות, ו-**W9 (בריון)** מחכה במפלס הגבוה.
- **נפילה:** אין בורות מוות בגרסה הזו. **קפיצה רגילה בין במות היא לא נפילה ולא עולה כלום.** רק מי שיורד מתחת לגובה ההצלה של החדר, או יוצא מגבולות החדר, מקבל **10 נזק** וחוזר לרצפת החדר. יצור שנפל חוזר בעצמו למפלס שלו, ואם הוא נתקע הוא נעלם אחרי 15 שניות (זה גם מונע גל שלא נגמר).
- **תפיסה וזריקה ליד קצה:** התפיסה של הטנק והזריקה **לא** מעיפות שחקן או יצור מעל קצה. המסלול נחתך לפי הקרקע, בדיוק כמו שכבר כתוב ב-`tank-kit-v1.md`.

**מה הלילה והערפל מחייבים בעיצוב (ל-NOVA ול-ARI, דרך MAX):**

- **הסימון לפני מכה חייב להאיר.** בחדר כהה עם ערפל, סימון כהה פשוט לא נראה. כל סימון (ההסתערות של W3, הצלילה של W4, המכה הכבדה של W9) צריך להיות בוהק, ובצבע אחד קבוע לכל היצורים. **את הצבע בוחרת NOVA**, וכאן רק נקבע שהוא אחד ושהוא בוהק.
- **טווח הראייה קובע את טווח הקרב:** יצור שיורה מרחוק (W2) או צולל מלמעלה (W4) חייב להיות **נראה** כשהוא מתחיל לתקוף. לכן טווח הנעילה שלהם צריך להיות קטן מטווח הערפל, ולא להיפך.
- **המגן של W8 חייב להיראות** על כל יצור שמוגן, אחרת שחקן לא מבין למה הנזק שלו נמוך.

### 1.2 הגלים: תפקיד ומה הם מלמדים

| גל | התפקיד בקרב | מה זה בודק בשחקן | אילו מהלכים של הטנק זורחים כאן |
|---|---|---|---|
| W1 | **נשיכה בלהק.** קטנים ומהירים, מגיעים בצרורות מכמה כיוונים, מתים ממכה אחת-שתיים אבל נושכים חזק | תזוזה, לא להיתקע באמצע, מכות שפוגעות בכמה ביחד | הקומבו הבסיסי, ו"שובר האדמה" כשהם מקיפים |
| W2 | **יורק מרחוק.** זז לאט, עוצר ויורה. מעצבן בדיוק כי הוא לא בא אליך | לסגור מרחק, להשתמש בכיסוי, לא לעמוד בשורה פתוחה | ההגנה (מוטות מוצלבים) כדי להתקדם מתחת לאש, ו"וו השרשרת" כדי לשלוף אחד מהם |
| W3 | **מסתער.** עומד, מסמן, ואז רץ בקו ישר ומפיל. מחטיא אם זזים | תזמון, קריאת סימון לפני מכה | **הגנה בתזמון:** השרשרת מצליפה והמסתער מוהם. זה הגל שמלמד את המהלך הזה |
| W4 | **מעופף.** מרחף מעל הראש, צולל, עולה בחזרה. קשה למכות קרקע | סבלנות, עבודה עם מי שיורה מרחוק | **"וו השרשרת"** מוריד מעופף אחד לקרקע. הקומבו הבסיסי גומר אותו שם |
| W5 | **מתפצל.** יצור בינוני שבמוות שלו מתפצל לשני קטנים ומהירים | לנקות עד הסוף, לא לעזוב חצאים מאחור | "שובר האדמה": מכה אחת מפילה את כל החצאים ביחד |
| W6 | **משוריין.** איטי, שריון חוסם כמעט את כל הנזק עד שמכה טעונה שוברת אותו | להחליף למכה טעונה, להתחייב למכה כבדה | **המכה הטעונה.** זה היצור שבגללו הטנק הוא הדמות הנכונה לגל הזה |
| W7 | **תופס.** מתקרב בשקט, תופס שחקן ומחזיק אותו. חבר צריך לשחרר | עבודה ביחד, לא להתרחק מהקבוצה | הטנק הוא המשחרר: הקומבו הבסיסי שלו עוצר את התופס במקום |
| W8 | **מחזק.** כמעט לא מכה. כל מחזק נותן מגן לשאר המחזקים שקרובים אליו, ולכן הם מגיעים כצביר: מחזק לבד הוא בלי מגן | סדר יעדים: להפריד אותם במקום לדפוק באחד מוגן | **"וו השרשרת"**: שולף מחזק אחד מתוך הצביר, והמגן שלו נופל. זה המהלך שפותר את הגל |
| W9 | **בריון עילית.** שניים בלבד, הרבה חיים, מכה כבדה, ו**גם הוא חוסם ומגן בתזמון** כמו שחקן | סבלנות, לפתות מכה, לשבור הגנה | **התפיסה והזריקה:** אויב מורם לא חוסם. זה המקום של הקומבו השיתופי |
| W10 | **שאלה של אורל** (שאלה 1 בסעיף 6). אפשרות א: הבוס מ-`first-playable-v1.md`. אפשרות ב: גל אחרון מעורב מכל מה שהיה | הכול | הכול |

**הערה על שאר הדמויות:** הטבלה מדגישה את הטנק כי הוא הדמות הראשונה שנבנית. כל גל עובד גם בלעדיו: W2 ו-W4 הם הגלים של הקשת והקוסם, W7 ו-W9 הם של המתנקש (דקירה מאחור על אויב תפוס), ו-W3 הוא של לוחם החרב (הגנה בתזמון).

### 1.3 הצעת שיבוץ: עשרת הסוגים של NOVA בעשרת הגלים

**זו הצעה בלבד,** והיא נגזרת מהתנהגות ולא ממראה. אם NOVA או אורל רוצים להחליף שניים, זה שינוי של שורה. כל סוג מופיע פעם אחת בדיוק.

| גל | התפקיד | הסוג של NOVA | למה |
|---|---|---|---|
| W1 | נשיכה בלהק | 1 מטרד קטן | קטן, מעצבן, בא בהמון |
| W2 | יורק מרחוק | 7 נחש | מתכרבל ויורק מרחוק, ולא רץ אליך |
| W3 | מסתער | 2 מסתער עם קרניים | הקרניים הן הסימון וגם המכה |
| W4 | מעופף | 4 סירנה מעופפת | מרחפת, צוללת, חוזרת לגובה |
| W5 | מתפצל | 5 רץ קוצים | נשבר במוות, והקוצים ממשיכים לרוץ |
| W6 | משוריין | 3 ארבע-רגליים משוריין | איטי וכבד, והשריון נשבר ממכה טעונה |
| W7 | תופס | 9 זרועות שורש | זרועות ארוכות שתופסות ומחזיקות |
| W8 | מחזק | 8 ליבה מרחפת | מרחפת, לא נלחמת, ומגנה על מי שקרוב |
| W9 | בריון עילית | 6 קופץ לסתות | קופץ פנימה, כבד, ואפשר לפתות אותו |
| W10 | הגל האחרון | 10 בריון לוחות | הכי גדול מכולם. אם התשובה לשאלה 1 היא "כן, בוס", זה הבוס |

**שתי ההחלפות ששקלנו, אם משהו לא מסתדר:** W2 מול W7 (הנחש כתופס שמתכרבל, והרץ קוצים כיורק), ו-W9 מול W10 (בריון הלוחות כעילית, והקופץ כגל האחרון).

**מה זה אומר על הבוס:** אם W10 הוא בוס, הבוס הוא בריון הלוחות, ואז "שומר החורש העתיק" מ-`first-playable-v1.md` הוא או שם אחר לאותו יצור, או בוס של שלב אחר. זה חלק משאלה 1.

---

## 2. מספרים: ניחוש ראשון בלבד

**מהירות** כתובה ביחס למהירות ההליכה של שחקן רגיל (1.0 = כמו שחקן).

| גל | חיים | נזק | מהירות | כמה: שחקן אחד | 2 | 3 | 4 |
|---|---|---|---|---|---|---|---|
| W1 נשיכה בלהק | 25 | 10 לנשיכה (כל 0.9 שניות) | 1.25 | 6 | 9 | 12 | 15 |
| W2 יורק | 35 | 12 ליריה (כל 2 שניות) | 0.5 | 5 | 7 | 9 | 11 |
| W3 מסתער | 50 | 20 בהסתערות | 0.8 בהליכה, 1.7 בהסתערות | 5 | 7 | 9 | 11 |
| W4 מעופף | 45 | 14 בצלילה | 1.35 באוויר | 5 | 7 | 8 | 10 |
| W5 מתפצל | 90, וכל חצי 30 | 14 למכה, החצי 8 | 0.95, החצי 1.2 | 3 | 4 | 5 | 6 |
| W6 משוריין | 120 ועוד שריון שחוסם 85% | 18 למכה | 0.65 | 3 | 4 | 4 | 5 |
| W7 תופס | 80 | 8 לשנייה כשהוא מחזיק, עד 3 שניות | 0.9 | 3 | 4 | 4 | 5 |
| W8 מחזק | 90 | 10 למכה, ומגן של 50% לכל **מחזק אחר** במרחק 15 ממנו. מחזק לבד הוא בלי מגן | 0.8 | 3 | 4 | 4 | 5 |
| W9 בריון עילית | 300, חוסם 60% מקדימה | 32 למכה כבדה | 0.9 | 2 | 2 | 3 | 3 |
| W10 (א) בוס | 1500 | 25 למכה כבדה, 15 לתפיסה | 0.7 | 1 | 1 | 1 | 1 |
| W10 (ב) גל מעורב | לפי הסוגים | לפי הסוגים | לפי הסוגים | 1 בריון, 8 מ-W1, 2 מ-W2 | 1, 12, 3 | 2, 16, 4 | 2, 20, 5 |

**הכמויות כתובות במספרים מלאים, ולא כמכפיל.** אין עיגול ואין חישוב: BOB קורא את המספר מהטבלה. בגל המעורב (W10 ב) שלושת המספרים הם לפי הסדר: בריון, W1, W2.

**W8 הוא גל נקי:** המחזקים מגנים זה על זה, ולכן אין צורך בלהק שישמור עליהם, והגל נשאר "סוג אחד לגל" כמו שאורל החליט. אם התשובה לשאלה 2 תהיה ב' (גלים מעורבים מ-W5), מצטרפים ל-W8 גם 6–12 מ-W1, והמחזקים מגנים גם עליהם.

### 2.1 העיקום: הרבה ושבירים ← מעט וחזקים

העיקום יושב עכשיו בדיוק על ארבעת החדרים: כל חדר הוא שלב אחר בקושי.

| חדר | גלים | הכמות | החיים | התחושה |
|---|---|---|---|---|
| 1 | W1–W3 | **הרבה:** 5–6 לשחקן אחד, ועד 15 בארבעה | נמוכים: 25–50, מתים ממכה-שתיים | לחץ, רעש, הקפה. העונש הוא צביטות קטנות שמצטברות |
| 2 | W4–W6 | **בינוני:** 3–5 לשחקן אחד, עד 10 | 45–120, וחלקם דורשים מכה טעונה | כל יצור דורש החלטה: לשבור שריון, לנקות חצאים, להוריד מעופף |
| 3 | W7–W9 | **מעט:** 2–3 לשחקן אחד, עד 5 | 80–300 | טעות אחת עולה ביוקר. עבודה ביחד וקומבו שיתופי |
| 4 | W10 | **אחד גדול,** או גל אחרון מעורב | 300–1500 | סיום |

### 2.2 כמה שחקנים: הכלל שעובדים לפיו

ב-`first-playable-v1.md` סעיף 1.7 כתוב: "על כל שחקן נוסף, החיים של היצורים והבוס עולים ב-60%". אם מפעילים את הכלל הזה **וגם** מגדילים את הכמות, הקושי עולה כפול-כפול, וארבעה שחקנים ייתקעו. לכן:

> **הכלל שלמטה הוא הכלל שעובדים לפיו עבור יצורי הגלים, והוא מחליף את "ועוד 60% לכל שחקן נוסף" שכתוב ב-`first-playable-v1.md` סעיף 1.7.** (החלטת MAX, 16.11.2026.) התיאום של המסמך ההוא עצמו ייעשה אחר כך, ו-MAX מחזיק רשימת תיאום.

- **גלים של כמות (W1–W5, וגם הלהק מ-W1 שמצטרף ל-W8 רק אם התשובה לשאלה 2 היא ב'):** הכמות עולה לפי הטבלה, והחיים **לא משתנים**.
- **גלים כבדים (W6–W9):** הכמות כמעט לא עולה, והחיים עולים ב-**40%** לכל שחקן נוסף.
- **בוס (W10 א):** נשאר 60% לכל שחקן נוסף, כמו שכתוב.
- הנזק לא מוכפל לפי מספר השחקנים באף מקרה.

**חמישה שחקנים:** שאלה 3 ב-`first-playable-v1.md` (1–4 או 1–5) עוד לא נענתה. אם התשובה תהיה 1–5, הטור של 5 שחקנים הוא טור ה-4 ועוד 25% כמות, ובגלים הכבדים גם ועוד 40% חיים.

---

## 3. מה קורה בין גל לגל

הצעה אחת, כל המספרים ניחוש ראשון:

| מה | ההצעה |
|---|---|
| **מתי גל נגמר** | כששלושת הדברים נכונים ביחד: אין יצור חי, אין יצור שממתין להופיע, וכל ההשהיות של הקבוצות בגל חלפו. אחרת גל נגמר "מוקדם" בזמן שעוד יצור עומד להופיע |
| **הפסקה** | 15 שניות בין גל לגל. בסוף גל 3, 6 ו-9 (מעבר חדר): 25 שניות. על המסך: מספר הגל הבא וספירה לאחור |
| **לדלג** | אם כל השחקנים החיים לוחצים Y, הגל הבא מתחיל מיד. ככה אורל וניר לא מחכים בבדיקות |
| **ריפוי** | בסוף כל גל: ועוד 20% מהחיים המלאים לכל מי שעומד. בסוף גל 3, 6 ו-9: **ריפוי מלא** לכולם, בדיוק במעבר לחדר החדש. אין ריפוי מתחדש בתוך גל |
| **זמני המתנה** | כל זמני ההמתנה של המהלכים המיוחדים מתאפסים בתחילת גל, כדי שכל גל יתחיל נקי |
| **ניקוי** | יצורים שנשארו מהגל הקודם נעלמים בסוף הגל. גל חדש לא מתחיל לפני שהקודם נקי |

### 3.1 מי קם, מתי: שלושה מצבים שונים

זה החלק שמחליט אם הפסד בכלל קורה, ולכן הוא מפורט.

**הגדרה אחת שממנה הכול נגזר: "חי" = לא נפול ולא מת.** אם בשנייה מסוימת כל השחקנים נפולים או מתים, אין מי שירים אף אחד, ולכן זה **הפסד מיד** ולא מחכים לכלום.

| המצב | מה קורה |
|---|---|
| **נפול** (אפשר להרים אותו) | חבר יכול להרים אותו בתוך הגל: עומד לידו (עד 8 יחידות) 3 שניות. בלי עזרה, אחרי 20 שניות הוא **מת** |
| **נפול כשהגל נגמר** | הספירה של 20 השניות **נעצרת** ברגע שהגל נגמר, והוא **קם מיד בסוף הגל** עם 50% חיים. ככה שחקן לא מת בגלל שההפסקה התחילה שנייה לפני שחבר הגיע אליו |
| **מת** (הספירה נגמרה) | הוא **לא קם באמצע הגל, ולא קם לבד.** הוא צופה, וחוזר למשחק **בתחילת הגל הבא** עם 50% חיים. בלי נקודות שמירה: גם בניסיון חוזר מנקודת ציון, וגם ביציאה מהשלב |
| **אין אף שחקן חי** | כלומר כולם נפולים או מתים, בכל צירוף. **הפסד מיד.** לא מחכים לסוף הגל, לא להפסקה, ולא לספירה של 20 השניות |

**למה זה חשוב:** אם מת היה קם לבד, שחקן שמשחק לבד לעולם לא היה מפסיד, והשלב היה חסר משמעות. ובכיוון השני: **בשחקן יחיד, נפילה היא הפסד מיד,** כי אין מי שירים. ספירת 20 השניות קיימת רק כשיש עוד שחקן חי שיכול להגיע.

---

## 4. הפסד וניסיון חוזר

**מה נחשב הפסד:** אין אף שחקן חי, כלומר כולם נפולים או מתים באותו רגע. הפירוט המלא הוא בסעיף 3.1.

**הערה למה שכבר כתוב במקום אחר:** ב-`first-playable-v1.md` כתוב שחבר מרים מ-6 יחידות, ובקוד שכבר נבנה המספר הוא **8**. כאן כתוב 8, כדי שהמסמך יתאים למה שקיים. התיאום של המסמך ההוא ברשימה של MAX.

**הניסיון החוזר תלוי בשאלה 2 של `first-playable-v1.md`,** שאורל עוד לא ענה עליה. כך זה מתורגם לגלים:

| התשובה שם | מה זה אומר כאן |
|---|---|
| א. כל השלב מההתחלה | חוזרים ל-W1, בחדר 1. 10 גלים בניסיון אחד זה הרבה, ולא מתאים ליעד של 2–3 ניסיונות |
| **ב. נקודת שמירה (ההצעה של DANA)** | **נקודת ציון בכל חדר:** W1, W4, W7, W10. מי שהפסיד ב-W9 חוזר ל-W7 בחדר 3, ולא ל-W1 |
| ג. 3 חיים לכל השלב | 3 הפסדים קבוצתיים, ואחריהם חוזרים ל-W1 |

**למה ב':** 10 גלים הם ריצה ארוכה. בלי נקודות ציון, כל טעות בגל 9 מוחקת עשר דקות משחק, ואף אחד לא ינסה פעם שלישית. עכשיו כשיש ארבעה חדרים, נקודות הציון יושבות בדיוק על פתח כל חדר, וזה גם מה שהשחקן מרגיש: "התקדמתי חדר".

**בניסיון חוזר מנקודת ציון:** כולם חוזרים עם חיים מלאים, כולל מי שמת, וחוזרים לחדר של אותה נקודה. החדרים שנפתחו נשארים פתוחים.

---

## 5. בדיקה עצמית (DANA)

1. **זה עונה על מה שאורל ביקש?** כן, ולא על גרסה קלה יותר: 10 גלים, 10 תפקידים שונים לגמרי (ולא אותו יצור בצבע אחר), ארבעה חדרים עצומים עם חדר שנפתח כל שלושה גלים, גובה וקפיצה בכל חדר, עיקום מ"הרבה ושבירים שמכים חזק" ל"מעט ורציניים" שיושב בדיוק על החדרים, ושיבוץ מוצע לעשרת הסוגים של NOVA בלי לגעת במראה. W10 לא הוכרע כאן, כמו שהתבקש.
2. **מה חסר?** (א) **הפעם העשירית ולא הראשונה:** 10 גלים של "להרוג כל מה שמופיע" משעממים בפעם השלישית. ארבעת החדרים עוזרים, כי כל שלושה גלים מחליפים מקום. הצעה נוספת: מגל W5 הסוג החדש מגיע **יחד עם** מעט מהסוגים הקודמים (שאלה 2). (ב) **שחקן שמתנתק או מצטרף באמצע** (שאלה 5). (ג) **מידות:** גודל חדר, גובה במה ואורך קפיצה לא נקבעו כאן, וזה בכוונה. אורל אישר את תמונת הפריסה של ארבעת החדרים, ו-BOB בונה ממנה גריבוקס שמכויל לקפיצה אמיתית במשחק. **המידות ונקודות ההופעה יוצאות מהגריבוקס הזה,** ולא ממסמך עיצוב. (ד) אין כאן פרסים או התקדמות בין גלים. (ה) מה רואים בזמן שצופים (מי שמת מחכה עד הגל הבא): מצלמה חופשית או מצלמה שעוקבת אחרי חבר. לא הוכרע.
3. **האם זה כבר קיים, ומה הסיכון?** בקוד יש כרגע רק בובות אימון שעומדות במקום (`NpcConfig`), ולכן אין מערכת גלים בכלל. **סיכונים:** (א) ביצועים: 15 יצורים שרצים ביחד על טלפון יכולים להוריד את קצב התמונות, ולכן יש תקרת יצורים חיים בחלק של BOB, ו-QUINN בודק את זה על סימולטור טלפון. (ב) **גובה וערפל ביחד זה הסיכון החדש:** יצור שנתקע על במה או נופל מתחת לרצפה עוצר גל שלא נגמר, ולכן יש בסעיף 1.1 חזרה למפלס והיעלמות אחרי 15 שניות, ובצד של BOB יש גם שעון ביטחון לכל הגל. (ג) 10 גלים בארבעה חדרים יכולים לקחת 15 דקות בניסיון אחד, וזה הרבה לשרת אחד ולסבלנות של שחקן. אורך הגל ואורך הריצה הם הדבר הראשון ש-QUINN ימדוד. (ד) W8 (מחזק) מבלבל שחקן שלא מבין למה הנזק שלו נמוך, ולכן המגן חייב להיראות, וזה תלוי ב-NOVA וב-ARI. (ה) חדר כהה עם ערפל יכול להסתיר סימון לפני מכה, ואז הקרב מרגיש לא הוגן. לכן הסימונים בוהקים, וטווח התקיפה קטן מטווח הראייה (סעיף 1.1).

---

## 6. שאלות לאורל (5)

1. **האם W10 הוא בוס?** א. כן, הבוס מ-`first-playable-v1.md` (שומר החורש, 1500 חיים, שני שלבים). ב. לא: גל אחרון מעורב מכל מה שהיה, והבוס מגיע כשלב נפרד אחרי שלב 1. **זו ההחלטה שלך, לא שלנו.**
2. **גל נקי או מעורב?** א. כל גל הוא סוג אחד בלבד, עד הסוף: נקי וקל להבין, וזה מה שהחלטת. ב. W1–W4 נקיים, ומ-W5 הסוג החדש מגיע יחד עם מעט מהקודמים: פחות משעמם בפעם השלישית.
3. **ההפסקה בין גלים:** א. 15 שניות קבועות (ו-25 במעבר חדר). ב. מחכים שכל השחקנים לוחצים "מוכן", בלי הגבלת זמן. ג. 15 ו-25 שניות, ואפשר לדלג אם כולם לוחצים.
4. **ריפוי:** א. ועוד 20% בסוף כל גל, וריפוי מלא בכל מעבר חדר (אחרי W3, W6 ו-W9). ב. בלי ריפוי בכלל: 10 גלים הופכים למבחן סיבולת, וקשה הרבה יותר.
5. **שחקן שמצטרף באמצע:** א. יכול להיכנס רק בהפסקה בין גלים. ב. רק צופה עד סוף הניסיון. ג. לא יכול להיכנס בכלל ברגע שהגלים התחילו.

---

## Wave director: data format and server rules (English, for BOB)

**Nothing here is approved yet.** Build only after Orel answers §6 and MAX hands this over. Every number in §2 and §3 is a placeholder and lives in data, not in logic. **BOB must not invent any number: anything missing comes back to DANA.**

**Approved structure (Orel, via NOVA, 16.11.2026):** four rooms, waves 1-3 / 4-6 / 7-9 / 10, a room unlocking every three waves; players can jump and the rooms are vertical (levels, stone platforms, jumpable links); ten creature concepts exist. Exact stats, the type → slot mapping and the wave order remain proposals.

### Data: `src/shared/Config/WaveConfig.luau`

Same shape as the existing `NpcConfig`: one table, `--!strict`, `PLACEHOLDER` comments on every number, deep-frozen at the bottom. Four layers: creature types → rooms → waves made of spawn groups → named spawn points.

1. **`CreatureTypes`** — keyed by the neutral slot ids `W1`..`W10`. These are behaviour slots, not names; NOVA owns the names and the visuals, and a later rename must not touch logic. Per type:
   - `Role`: one of `"SwarmBiter" | "Spitter" | "Charger" | "Flyer" | "Splitter" | "Armored" | "Grabber" | "Buffer" | "Elite" | "Boss"` — selects the brain, nothing else.
   - `MaxHealth`, `Damage`, `AttackInterval`, `MoveSpeedScale` (× player walk speed), `AggroRange`, `LeashRange`.
   - Role-specific fields: `ArmorPercent` + `ArmorBreaksOnCharged` (W6), `AuraShieldPercent` + `AuraRadius` + `AuraAffectsOwnTypeOnly` (W8 — the buffers shield each other, so a lone buffer has no shield), `SplitInto` = `{ Type, Count }` (W5), `HoldSeconds` (W7), `GuardPercent` + `GuardArcDegrees` (W9), `HoverHeight` + `PerchHeightMax` + `DiveCooldown` (W4), `ChargeTelegraphSeconds` + `ChargeSpeedScale` (W3).
   - Immunity flags, negative and in the style the combat core already uses: `CannotBeGrabbed`, `CannotBeLifted`, `CannotBeStaggered`, `CannotBeKnockedDown`, plus `GrabImmunitySeconds` (reuse the ~3 s rule from `tank-kit-v1.md`). The boss is `CannotBeGrabbed = true`.
   - `TelegraphColor` / `TelegraphBrightness`: the dark-and-misty room makes telegraphs the readability risk (§1.1). One shared bright colour for every creature's telegraph, in data, not per role in code; the **colour is chosen by NOVA**, and the rule here is only that it is one colour and that it is bright.
   - `BodySize`, `HeadSize`, `Color` as greybox placeholders only, replaced later by NOVA/ARI models behind the same slot id.
2. **`Rooms`** — an ordered array of 4: `{ Id, Waves = { 1, 2, 3 }, UnlockedAfterWave, EntryPauseSeconds }`. Room 1 is open at stage start; each later room unlocks when the last wave of the previous room ends. A room is the leash boundary: a creature never follows players into another room.
3. **`Waves`** — an ordered array, one entry per wave, index 1..10:
   - `RoomId`: which room this wave runs in. A wave never spawns outside its room.
   - `SpawnGroups`: `{ { Type: string, CountByPlayers: { number }, SpawnPointTag: string, DelaySeconds: number, HealthScalePerExtraPlayer: number? } }`. `CountByPlayers` holds the literal counts from §2 indexed by live player count (index 1 = solo); clamp above the array length to the last entry. No multiplier and no rounding anywhere: BOB reads the number. `DelaySeconds` lets a wave trickle in instead of popping all at once.
   - `HealthScalePerExtraPlayer` is **per spawn group**, with the wave-level value as the default when a group omits it. Per §2.2: `0` for count-scaled groups, `0.40` for heavy groups, `0.60` for the boss. This matters where one wave mixes a heavy group with a swarm group (W8 under Q2 = B, and W10 option B). Damage never scales with player count.
   - `IsMilestone`: true on waves 1, 4, 7 and 10 — the first wave of each room (used only if Orel's answer to `first-playable-v1.md` Q2 is B).
   - `MaxAliveOverride`: optional per-wave cap.
4. **`SpawnPoints`** — `{ [tag: string]: { { Position: Vector3, Radius: number } } }`, in the style of `NpcConfig.Spawns`: a point plus a radius the server scatters within. The wave table references tags, never coordinates, so a room can be rebuilt without touching waves. **The positions come from BOB's greybox of the approved layout image, calibrated to real jump arcs — not from this doc and not from NOVA.** That is what lets the rooms be built and the jumps tuned before any number in the wave table is final. Tags are namespaced per room, and the rooms are vertical, so each room needs floor, platform and air points: `Room1FloorNorth/East/South/West`, `Room1Platform`, `Room1Air`, `Room1Edge`, and the same for rooms 2-4 (`Room4Center` for W10). Every tag a wave names must exist for that wave's room, and BOB asserts that at load.
5. **`BetweenWaves`** — `PauseSeconds` (15), `RoomTransitionPauseSeconds` (25), `SkipWhenAllReady`, `HealPercentPerWave` (0.20), `FullHealAfterWaves = { 3, 6, 9 }` (the room transitions), `ReviveDownedAtWaveEnd`, `ReviveHealthPercent` (0.50), `DeadReturnAtNextWaveStart`, `DeadReturnHealthPercent` (0.50), `ResetCooldownsOnWaveStart`.
6. **`Limits`** — `MaxAliveTotal` (start at 24), `MaxSpawnsPerTick` (start at 3), `SpawnTickSeconds`, `MinSpawnDistanceFromPlayer` (start at 20 studs), `CorpseDespawnSeconds`, `StuckDespawnSeconds` (15 — a creature off its level or unreachable), `PlayerFallDamage` (10), `WaveTimeoutSeconds` (300).

### Server rules

- **Server-authoritative, one director.** Exactly one wave director per stage instance, on the server. Wave index, room id, alive count and the between-wave timer live on the server. The client never advances a wave or opens a room: "all ready" and the Y skip are intents sent over a validated remote with a `RateLimiter` entry in `NetworkConfig`, and the server decides.
- **Wave end, all three conditions together:** alive count is 0 **and** the spawn queue for that wave is empty **and** every spawn group's `DelaySeconds` has elapsed. Checking only "alive == 0" ends a wave early while a delayed group is still pending. W5 halves spawned on death belong to the same wave and must be counted before the wave can end.
- **On wave end, in this order:** stop the bleedout timer of every Downed player and revive them at `ReviveHealthPercent`; despawn leftovers and clear their tags; apply the heal rule (`HealPercentPerWave`, or a full heal after waves 3, 6, 9); unlock the next room if this was the last wave of a room; then start the pause (`PauseSeconds`, or `RoomTransitionPauseSeconds` at a transition).
- **Downed, Dead and losing — the rule that makes a solo loss possible:**
  - Downed is revivable by an ally: ally within 8 studs for 3 s (the code's 8, not the 6 printed in `first-playable-v1.md`; on MAX's reconcile list). The bleedout is 20 s.
  - A bleedout that is still running when the wave ends is **cancelled**, and that player is revived at wave end.
  - When a bleedout expires the player becomes **Dead**. A Dead player **never auto-respawns during a run**: they spectate and re-enter at the **start of the next wave** at `DeadReturnHealthPercent`, or at a milestone retry, or on stage exit.
  - **Living = not Downed and not Dead.** The fail check runs on every state change, not on wave boundaries: the moment every player is Downed or Dead, in any combination, nobody is able to revive anybody, so **the run fails immediately** — it does not wait for a bleedout, a wave end or the pause. Solo therefore ends correctly: one player going Downed is already "no living player", and the run fails there. The 20 s bleedout only ever matters while at least one other player is still living.
- **Network ownership:** every spawned creature calls `SetNetworkOwner(nil)` on its **unanchored** parts (the call errors on anchored parts). Re-check after a split (W5) and after any server-applied movement (pull, throw, dive).
- **Spawn caps and pacing:** never exceed `MaxAliveTotal`; a group that would exceed it queues until something dies, and the queue is part of the wave-end test above. Spawn at most `MaxSpawnsPerTick` per `SpawnTickSeconds`, so 15 creatures never instantiate in one frame. Never spawn within `MinSpawnDistanceFromPlayer` of any living player, and raycast to the surface of the named spawn point (floor or platform, or to `HoverHeight` for W4) before parenting — the rooms are vertical, so a spawn point's Y cannot be assumed to be the room floor.
- **Verticality:** a creature that leaves its level recovers to it; one that is stuck or unreachable for `StuckDespawnSeconds` despawns and stops counting toward the wave. A player who falls takes `PlayerFallDamage` and is placed back on the room floor; there are no death pits. Server-applied movement (the tank's pull and throw, knockback) stays raycast-clamped and never pushes a target over an edge, exactly as `tank-kit-v1.md` already specifies.
- **Wave timeout:** when `WaveTimeoutSeconds` elapses the director logs the reason, despawns every creature still alive in that wave, and **ends the wave normally** (heal, revive and room unlock all apply). It never fails the run and never skips a wave. In Studio it also prints what was still alive or queued.
- **Rooms:** opening a room is a server event; the client only plays the effect. A creature's leash is its room. Creatures from wave N never carry into wave N+1. Rooms already unlocked stay unlocked across a milestone retry.
- **No one is left behind (soft-lock guard):** at each wave start the server moves every player who is not inside the active room to that room's entry point, and a Dead player returning at wave start spawns in the **active** room, never where they died. Without this, one player idling in the previous room is neither fighting nor dying, and the wave can never end.
- **Falling:** normal hops between platforms cost nothing. Fall damage and recovery apply only below a per-room recover Y, or outside the room bounds. A legal drop inside a room must stay under the 3 s airborne flag; if a room's geometry makes a longer drop possible, or recovery teleports a player, that path calls `MovementService.exempt` so the anti-cheat does not fire on a legitimate fall.
- **Cleanup:** on stage reset, retry, boss death, the last player leaving, or the director being destroyed — destroy every tagged creature, disconnect every per-creature connection, and clear the folder. One director loop, not one heartbeat per creature.
- **Tagging:** every creature carries the run id, room id and wave index as attributes, and the whole set lives under one Workspace folder (the `NpcConfig.FolderName` pattern), so cleanup and tests can find them.
- **Replication to clients:** wave index, room id, alive count, pause countdown, the heal event and the room-unlock event only — a small periodic state push, not per-creature streaming. Creature health already replicates through the existing health bars.
- **Scaling input:** player count is read on the server when a wave starts and stays fixed for that wave; a mid-wave join or leave never re-scales creatures already alive. Spectating Dead players still count as players for scaling.
- **Milestone restart:** if Q2 = B, the server stores the last milestone wave per run and restarts there at full health for everyone including the Dead, in that wave's room, clearing the alive set first.
- **Studio-only debug** (per the testability section of `first-playable-v1.md`): skip to wave N, jump to room N, kill all, freeze the director, force one spawn group, and one log line per wave (index, room, count per type, scaled health, duration).

### Numbers that disagree with another doc (for MAX's reconcile list, not for BOB to resolve)

- Revive range: 8 studs here and in the code, 6 in `first-playable-v1.md` §1.7.
- W6 armour blocks 85% here; the Stoneback in `first-playable-v1.md` §1.7 blocks 80%. One number, two docs.
- Per-player health scaling: §2.2 here replaces the flat +60% in `first-playable-v1.md` §1.7 for wave creatures.
- W10 identity: if W10 is a boss it is NOVA's plated brute (§1.3), while `first-playable-v1.md` names the Ancient Grove Warden. Same creature renamed, or a boss for another stage — not decided, and part of Orel's question 1.

### QUINN, when it is built

1. Each of the 10 roles alone: aggro, telegraph → attack → recovery, leash to its room, and server ownership after death, split and respawn.
2. The caps: force a 4-player W1 and check `MaxAliveTotal` and the per-tick pacing. Frame rate with 15+ creatures alive, measured on the **phone simulator**, not only on desktop.
3. **Wave end with work still pending:** a group with a `DelaySeconds` that has not elapsed, and a queue held back by `MaxAliveTotal` — the wave must not end early in either case.
4. **Downed across the pause:** a player downed 2 s before the last creature dies is revived at wave end and not killed by the bleedout.
5. **Dead during a run, and the fail rule:** a Dead player does not respawn mid-wave and returns at the next wave start; a solo player who goes **Downed** loses the run immediately (no bleedout wait); in a party, all players Downed, all Dead, and a mix of the two each fail immediately.
6. Wave transition and rooms: leftovers despawn, heal and revive apply, the pause (15 s and 25 s) and the all-ready skip both work, cooldowns reset, the next room opens after waves 3, 6 and 9, and creatures do not follow between rooms.
7. **Soft-lock guard:** one player stays behind in the previous room (and a second stays behind while Dead) — at wave start both are moved to the active room's entry, and the wave can end.
8. **Verticality:** a creature stuck on a platform or below the floor despawns after `StuckDespawnSeconds` and the wave still ends; normal platform hops cost no health and raise no airborne flag; only a drop below the recover Y or outside the room bounds damages and recovers a player; a throw or pull near an edge never puts anyone over it.
9. **The timeout path:** force `WaveTimeoutSeconds` with one unreachable creature and confirm the wave ends normally, the room unlocks, and the run does not fail.
10. **W10 option B counts** at 3 and 4 players: the literal numbers from §2 spawn, with the per-group health scaling applied to the bruisers and not to the swarm.
11. A full 10-wave solo run and a 2-player run: measure each wave's duration and the whole run's, and count attempts to clear.
12. Cleanup: the last player leaves mid-wave, and a retry from a milestone — no leftover creatures, no leaked connections.
