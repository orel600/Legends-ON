# תוספת כוונון: חלון ההקפאה של הקוסם

**מה זה:** תיקון קטן אחד, אחרי בדיקה של QUINN. **אין כאן החלטה חדשה על המשחק,** רק מספר שצריך להשתנות.
**למי:** אורל וניר, ו-BOB.

## מה נמצא בבדיקה

השרשרת של הקוסם היא: **קיר ← האויב נכנס ומתערער ← קור ← קפוא.** המצב "מעורער" נמשך **שנייה אחת**, ולכן צריך להספיק להטיל קור בתוך השנייה הזו.

QUINN מדד:

| ניסיון | התוצאה |
|---|---|
| להטיל קור 0.6 שניות אחרי הקיר | **נדחה.** הקוסם עוד לא סיים להתאושש מהקיר |
| להטיל קור 0.78 שניות אחרי הקיר | **עבד** |

כלומר החלון האמיתי הוא **בערך 0.78 עד 1.0 שניות: רבע שנייה בלבד.** צריך לא מוקדם מדי (הדמות עוד באמצע התנועה) וגם לא מאוחר מדי (המצב נגמר).

**למה זה בעיה:** רבע שנייה זה קשה גם בעכבר. **בטלפון זה כמעט בלתי אפשרי,** והשליטה במגע עוד לפנינו. זו גם השרשרת היחידה שנותנת לקוסם תשובה לשריון, ולכן אם היא לא עובדת, הקוסם לבד נתקע בגל 6.

---

## ההצעה

**להפריד בין שני דברים שהיום הם מספר אחד:** כמה זמן האויב *מעורער* (נעצר), וכמה זמן אפשר *להמיר* אותו לקפוא.

| מה | היום | ההצעה |
|---|---|---|
| כמה זמן האויב נעצר | 1 שנייה | **1 שנייה, בלי שינוי** |
| כמה זמן הקור עדיין יכול להקפיא אותו | אותה שנייה | **2 שניות** |

כלומר: האויב מתאושש וממשיך לזוז אחרי שנייה כמו היום, אבל עוד שנייה אחרי זה הוא עדיין "פגיע לקור". החלון גדל מרבע שנייה ל**יותר משנייה**, וזה מספיק גם למגע.

**למה דווקא ככה, ולא אחרת:**

| אפשרות | למה לא |
|---|---|
| להאריך את "מעורער" ל-1.5 שניות | זה מאריך את ההיתקעות של **כל** היצורים בכל המשחק. על להק של 15, חצי שנייה נוספת של שיתוק היא שינוי איזון גדול, שלא קשור לבעיה |
| לקצר את ההתאוששות של הקוסם | הופך את הקוסם למהיר יותר **בכל דבר**, כולל בהטלת קירות ברצף. תיקון של מהלך אחד לבעיה שהיא בין שני מהלכים |
| מצב חדש, "מצונן" | פותר, אבל מוסיף מצב שישי למערכת שיש בה חמישה. השרשרת כבר מורכבת מספיק |
| **ההצעה: חלון המרה נפרד** | משנה מספר אחד, לא נוגע באיזון של אף יצור אחר, ולא מזרז את הקוסם |

**מה שחייב להתלוות לזה:** אם האויב כבר קם וממשיך לזוז אבל עדיין אפשר להקפיא אותו, **השחקן צריך לראות את זה.** צריך סימן קטן שנשאר עליו עד סוף החלון. בלי הסימן, השחקן לא יידע מתי הוא עוד יכול לסגור את הקומבו, והתיקון לא ירגיש.

**מספר ראשון, לא חוק:** 2 שניות. אם בבדיקות יתברר שהקפאה נהיית קלה מדי, יורדים ל-1.5. הבלם האמיתי הוא ממילא זמן ההמתנה של הקור, 10 שניות.

---

## For BOB (English)

- **Split one field into two.** `StaggerSeconds` (today 1) keeps its meaning: how long the target is interrupted. Add **`StaggerConvertSeconds` (2)**: how long the mage's cold can still turn that target into `Frozen`. The same split applies to `MageKitConfig.EntryStaggerSeconds`.
- **The interrupt is unchanged** — no creature's crowd-control balance moves. Only the mage's conversion window widens, from the ~0.22 s QUINN measured (0.78 s earliest, 1.0 s latest) to over a second.
- **It applies to both sources of `Staggered`**, the mage's own wall entry and the warrior's final combo hit, so the warrior → mage chain gets the same relief.
- **The convert window is a tail on the existing state, not a new state.** Nothing else in the co-op system changes, and `Staggered` keeps its single definition.
- **The target must show it is still convertible** after the stumble ends — a small lingering marker for the remaining window. Without it the fix is invisible to the player and will not be used.
- Not a reason to shorten the mage's recovery: that would speed up wall spam too, and the problem is between two moves rather than inside one.
- **For QUINN:** re-run the 0.6 s and 0.78 s chains, then the slowest realistic touch input (about 1.5 s). If freezing starts to feel automatic, drop to 1.5 s; cold's 10 s cooldown is the real limiter either way.

---

## בדיקה עצמית (DANA)

1. **זה עונה על מה שהתבקש?** כן: הצעה אחת לתיקון, עם המספרים של QUINN, ועם הסיבה שבגללה נפסלו שלוש האפשרויות האחרות.
2. **מה חסר?** (א) לא נבדק מה קורה כששני קוסמים מטילים קור על אותו אויב בתוך החלון: הכלל "לא נערם" מכסה, אבל לא נמדד. (ב) הסימן הוויזואלי הוא של ARI ושל NOVA, וכאן רק נכתב שהוא חייב להיות.
3. **האם זה כבר קיים, ומה הסיכון?** `StaggerSeconds` קיים; מה שחסר הוא ההפרדה. **סיכונים:** (א) חלון של 2 שניות עלול להפוך הקפאה לזמינה מדי, ולכן זה מסומן כניחוש ראשון ש-QUINN מודד. (ב) **הסיכון הגדול יותר הוא לא לתקן:** רבע שנייה במגע פירושו שהקוסם לבד לא עובר את גל 6, וזו בדיוק התשובה לשריון שאורל מתבקש לאשר בשאלה 4 שלו.
