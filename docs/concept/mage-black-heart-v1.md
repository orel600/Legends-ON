# הלב השחור: האולטימייט של המייג (שלב 0, מסמך עיצוב)

**לקוראים:** אורל (אישור כיוון), MAX, BOB, QUINN, ARI. עברית; סיכום בנייה באנגלית בסוף.
**מקור:** פקודת העבודה של אורל 12-19 דרך MAX (`/mnt/project-files/black-heart/PHASE0_DANA_BRIEF.md`).
**בדיקה מול main:** כל כלל שמצוטט כאן נבדק ב-commit `7c729e86` (main, 12-13). כל דבר שלא נבדק מסומן **מוחזק**.
**השלב הזה:** מסמך בלבד. בלי קוד, בנייה, Studio, העלאות או קרדיטים. עוצרים בשער שלב 0 עד שאורל מאשר את הכיוון.

## 1. מה השחקן מרגיש
המייג קורעת מהחזה לב שחור בוער וזורקת אותו לתוך קבוצת האויבים. הלב פועם פעמיים, וכל פעימה מושכת אותם צעד פנימה. אחר כך חצי פעימה של שקט, ואז הוא מתפוצץ מבפנים.
השחקן צריך להבין שלושה דברים: (1) המד מלא ויש לי משהו גדול; (2) הלב גורר אותם אליו, אז כדאי לזרוק אותו לאמצע הקבוצה; (3) השקט אומר "עכשיו זה יתפוצץ".
זה האולטימייט הראשון במשחק, ולכן הוא גם התבנית לשאר המחלקות: מד, אותו כפתור, ובלי כפתור שישי.

## 2. מה כבר קיים (REUSE / ADAPT / CREATE)
| דבר | מצב | איפה (main 7c729e86) |
|---|---|---|
| כפתור Special: לחיצה = Cold, החזקה = Collapse | **ADAPT** (כשהמד מלא, לחיצה מטילה את הלב) | `src/shared/Kits/Mage.luau` L153-154; `src/client/CombatInput.luau` L549-575 |
| שחרור מוקדם של ההחזקה מריץ את ה-Special בשרת | **ADAPT** (השרת בוחר Cold או לב לפי המד) | `CombatInput.luau` L549-550 (הערה); `AttackService.luau` L976 (ChargeRequest) |
| AttackRequest: בדיקת loadout ו-tryStartAction | **REUSE** (בלי remote חדש) | `src/server/Services/AttackService.luau` L948-975; `NetworkConfig.luau` L33 (10 בשנייה), L36 (14 בשנייה) |
| מד שהשרת כותב והלקוח קורא כ-attribute של השחקן | **REUSE** (התבנית) | `src/shared/Config/BookConfig.luau` L43-45 |
| נזק: כל המודיפיירים רצים לפי סדר ההרשמה, ו-onDamaged מקבל את הנזק שבאמת נכנס | **REUSE** (המד קורא את הנזק שנכנס בפועל) | `src/server/Services/HealthService.luau` L62, L195-225, L310-311, L319-323 |
| מכה הורגת לא מפעילה את onDamaged, רק את onDied (עם info) | **REUSE** (הריגה נספרת מ-onDied) | `HealthService.luau` L217-220, L323 |
| DamageInfo: attackerPlayer, actionId, lingering | **REUSE** | `HealthService.luau` L27-28 ואילך |
| גרירה והדיפה: MovementService.moveTo | **REUSE** | `AttackService.luau` L459 |
| כלל הגרירה של DANA: לא גוררים יצור באמצע מהלך (Active) | **REUSE** | `AttackService.luau` L469-473 |
| דגלים של יצורים: CanBeStaggered, CanBeKnockedDown | **REUSE** | `WaveConfig.luau` L79, L413-414 (W10) |
| תפקידי יצורים Elite / Boss | **REUSE** | `WaveConfig.luau` L17-18, L403 |
| חדרי עולם פתוח: Room 100 ומעלה | **REUSE** (כאן חלה ההפחתה נגד חקלאות) | `WildConfig.luau` L47; `KillJuiceConfig.luau` L12 |
| דרגות של יצורי עולם (Common..Boss, אליטה = Epic) | **REUSE** | `KillJuiceConfig.luau` L5-6, L15 |
| Collapse: 70 נזק, רדיוס 14, קירור 25 ש', ביטול חינם | **REUSE** (קנה המידה) | `src/shared/Config/MageKitConfig.luau` L89-100 |
| Cold: טווח 20 לאורך הכיוון | **REUSE** (כך גם הלב נוחת) | `MageKitConfig.luau` L73-81 |
| הבוס של שלב 1 בסולו: 350 חיים (1500 ל-2 שחקנים ומעלה) | אילוץ | `WaveConfig.luau` L404, L1113 |
| אפקטי המייג כבויים (`Enabled = false`) | אילוץ: ללב יש דגל משלו | `src/shared/Config/MageFXConfig.luau` L28 |
| אחרי כל שירות: PlayerData.start() | אילוץ: שירות חדש מתחיל לפני L259 | `src/server/init.server.luau` L145-146, L259 |
| מד, אולטימייט, טבעת על כפתור | **CREATE** (אין כזה במשחק; המד היחיד הוא רצף האיסוף) | `src/client/GatherJuice.luau` L213-245 (מד אחר, לא לשימוש חוזר) |

## 3. מספרים (הצעה של DANA; QUINN מודדת בשלב 2)
### המד (0-100, רק בשרת)
| מקור | נקודות |
|---|---|
| הריגה של יצור רגיל (זירה, או עולם פתוח מדרגת Uncommon ומעלה) | 3 |
| הריגה של אליטה (Role Elite, אליטה בעולם, מנהיג להקה) | 12 |
| הריגה של בוס | 0 (הקרב נגמר) |
| נזק רגיל שנכנס | 1 על כל 25 |
| נזק לבוס או לאליטה | 1 על כל 10 |
| יצור "זניח": חצי של מתפצל (W5Half), גוזל (W26), או יצור עולם מדרגת Common | 1 להריגה, ואין נקודות על נזק |
| נזק של הלב עצמו (actionId של הלב) | 0, כדי שהלב לא ימלא את עצמו |

**הפחתה נגד חקלאות (רק בעולם, Room 100 ומעלה):** בחלון של 60 ש', מההריגה התשיעית של יצור זניח והלאה ההריגה שווה 0.
**שיתוף בקבוצה:** לכל שחקן יש מד משלו. כל שחקן שפגע ביצור ב-5 השניות לפני מותו מקבל את נקודות ההריגה, כך שאין "גניבת" מכה אחרונה.
**קצב צפוי (סולו, שלב 1):** בערך 29 הריגות לפני הבוס (4+3+3+3+1+1+3+2+6+1, ועוד חצאים), כלומר כ-85 נקודות, ועוד כ-40 מנזק. **המד מתמלא בסביבות גל 8**, כלומר לב אחד לפני W9/W10. זה מתאים ל"פעם אחת לכל קטע של שלב". **מוחזק:** סכום החיים של כל הגלים לא נמדד, ו-QUINN מאמתת.

### ההטלה (3.4 ש' לפי הבריף)
| קטע | זמן | מה קורה בשרת |
|---|---|---|
| קריעה | 0-0.5 | Windup 0.5. המייג נעצרת וחשופה, בלי הגנה ובלי חסינות. אם היא נופלת (Downed) כאן, ההטלה מבוטלת **והמד נשאר מלא** (כמו ביטול חינם של Collapse) |
| זריקה | 0.5-0.9 | Active 0.4. הלב נוחת בנקודה שעד 22 סטאדס לאורך הכיוון (כמו Cold, טווח 20), או על הקיר הראשון שבדרך |
| התאוששות | 0.9-1.2 | Recovery 0.3. מכאן המייג חופשית, והלב ממשיך לבד |
| משיכה | 0.9-2.2 | שתי פעימות, ב-1.3 ש' וב-1.9 ש'. כל פעימה גוררת לכיוון הלב את כל מי שברדיוס 18: רגיל 3 סטאדס ב-0.24 ש' (כמו הגרירה של הטנק); אליטה 1 סטאד; בוס 0 (בלי גרירה, ורק Staggered 0.3 ש' אם CanBeStaggered). 0 נזק. יצור באמצע מהלך לא נגרר (כלל L469). CannotBeKnockedDown = בלי גרירה |
| שקט | 2.2-2.4 | כלום. חלק מהעיצוב, שלא ייחתך |
| פיצוץ | 2.4 | **110 נזק** ברדיוס 16 מהלב. רגילים נהדפים 4 סטאדס החוצה ונופלים לשנייה אחת (CanBeKnockedDown). השאר מקבלים Staggered 1 ש' אם CanBeStaggered |
| פיצוץ על בוס | 2.4 | לכל היותר **25% מהחיים המקסימליים** של הבוס. בוס שלב 1 בסולו (350) מקבל 87, ולא נמחק |
| שאריות | 2.8-3.4 | רק ויזואלי |

**קירור:** אין. המד הוא הקירור. אחרי ההטלה המד מתאפס ונעול עד סוף הפיצוץ (2.8 ש').
**הרגים של הלב** לא מוסיפים למד (actionId).
**שמירה:** המד נשמר בין גלים ובין חדרים, מתאפס במוות מלא (לא ב-Downed) או ביציאה מהריצה, ו**לא נשמר ב-DataStore**. אין שינוי בסכמה.

### למה המספרים האלה
- 110 = ‏Collapse ‏(70) כפול 1.6, וזה "Collapse-פלוס". זה מנקה יצורים של שלב 1 (25-90 חיים) שנאספו לגוש. **מוחזק:** חיים של יצורי שלב 2-3 לא נבדקו.
- התקרה של 25% שומרת על בוס שלב 1 בסולו, וגם אם יש שני לבבות בקרב הוא לא נמחק.
- כשהמייג חופשית כבר ב-1.2 ש', הסיכון נמצא בקריעה (0.5 ש'), כמו שהבריף ביקש.

## 4. כפתור ומצבי ממשק (בלי כפתור שישי)
| מצב | מה רואים על כפתור ה-Special | מה שומעים |
|---|---|---|
| ריק (0) | הכפתור כרגיל (Cold) | - |
| מתמלא (1-99) | טבעת דקה כהה סביב הכפתור, מתמלאת עם כיוון השעון; לב קטן בפינה מתמלא שחור | - |
| מלא (100) | האייקון מתחלף ללב (**צורה**, לא רק צבע); פעימה שחור-אדום כל 1.2 ש' | פעימת לב חלשה אחת, ברגע שהמד מתמלא |
| הטלה | הכפתור אפור; הלב באייקון פועם עם 2 הפעימות | הצלילים של ההטלה (שלב צליל נפרד) |
| אחרי ההטלה | הטבעת ב-0 ונעולה (אפורה) עד 2.8 ש', ואז מתמלאת שוב | - |

- **לחיצה כשהמד מלא = הלב. החזקה = Collapse** כמו היום (שאלה 3).
- בלי באנר ובלי טקסט באמצע המסך. הכול על הכפתור, כדי לא להתנגש בכלל הבאנרים בטלפון (`UiConfig.luau` L321-336).
- בטלפון זו שכבה על כפתור המגע הקיים (`src/client/ReadyFeedback.luau` L168, Special הוא intent עם sweep). **מוחזק:** גודל הטבעת על מסך קטן; ה-UI Designer קובע בשלב 1.

## 5. מה בשרת ומה בלקוח
| דבר | שרת | לקוח |
|---|---|---|
| המד (צבירה, הפחתה, איפוס) | הכול, ונכתב ל-attribute `UltMeter` | קורא את ה-attribute ומצייר |
| ההחלטה אם להטיל | בודק שהמד 100, המייג חיה, ובלי Downed או Grab | שולח כוונה בלבד |
| נקודת הנחיתה | מחשב מהכיוון, עם מקסימום 22 וקיר ראשון | שולח כיוון (aim) |
| המשיכה, הנזק, ההדיפה, התקרה לבוס | הכול | - |
| אפקטים וצלילים | שולח CombatEvent | מנגן, אם FX Enabled |

**נתיב:** בלי remote חדש. `MageBlackHeart` נכנס ל-Actions ול-Loadout של המייג. לחיצה כשהמד מלא שולחת AttackRequest עם המזהה הזה, והשרת דוחה עם `rejected:meter` אם המד לא מלא. לחיצה קצרה בנתיב ה-ChargeRequest (שחרור לפני 2 ש') מגיעה לשרת, שבוחר לב במקום Cold כשהמד מלא. מגבלות הקצב הקיימות (L33, L36) מספיקות.
**דגלים:** `MageKitConfig.BlackHeart.Enabled = false` (משחקיות) ו-`MageFXConfig.BlackHeart.Enabled = false` (אפקטים), בנפרד. בלי אפקטים הלב לא נראה, ולכן לא מדליקים משחקיות לפני שיש לפחות אפקט קריא אחד.

## 6. צימודים ידועים (ל-BOB)
1. **סדר המודיפיירים ב-HealthService** הוא סדר ההרשמה (L62, L310). המד קורא את הנזק *שנכנס* מ-onDamaged (אחרי כל המודיפיירים), אז הסדר לא משנה למד. התקרה לבוס מחושבת בתוך היכולת לפני applyDamage, ולא כמודיפייר.
2. **onDied ולא onDamaged** סופר הריגות (המכה ההורגת לא מפעילה את onDamaged, L217-220).
3. **שירות חדש** (UltimateService) מתחיל לפני `PlayerData.start()` (L259). הוא לא נרשם ל-onLoaded, כי אין שמירה.
4. **TutorialRewardService** מתחיל ב-L236 ואחריו באים עוד שירותים (BookService L240, PerfProbe L241). **מוחזק:** הטענה בבריף שהוא "אחרון" לא נכונה ב-main 7c729e86. מה שצריך לעשות עם זה לא ברור לי.
5. **StoryService** L1132 סופר צעד סקיל רק אם actionId == Special או Charge, אז לב לא ייספר. זה בסדר.
6. **Validator** L433 בודק את המשבצות Basic, Charge ו-Special. הלב לא יושב במשבצת, אז זה בסדר.
7. **Room 100:** ההפחתה חלה רק כש-Room של היצור הוא 100 ומעלה. בזירה (חדרים 1-12) אין הפחתה.
8. **הוגנות שלב 1:** המד לא משנה גלים, ספירות או את תיקוני הקייטינג (`WaveConfig.luau` L415-420, `docs/concept/archer-kite-fix-options.md`). הגרירה משתמשת ב-moveTo, שמכבד את הקירות. **מוחזק:** לא נבדק אם גרירה ליד דלת מוציאה יצור מהחדר.

## 7. שאלות פתוחות לאורל (3, כל אחת עם המלצה)
1. **קצב:** לב אחד בכל שלב (המד מלא בסביבות גל 8), או אחד בכל חדר? **המלצה:** אחד בכל שלב. זה הופך אותו לרגע מיוחד, וזה מתאים לבריף.
2. **שמירה:** המד נשמר בין גלים וחדרים, מתאפס במוות מלא, ולא נשמר בין כניסות למשחק. **המלצה:** כן, כמו בהצעה.
3. **מד מלא:** לחיצה = לב והחזקה = Collapse כמו היום, או שכל לחיצה על Special (גם החזקה) מטילה את הלב? **המלצה:** לחיצה = לב, החזקה = Collapse. ככה לא מאבדים את Collapse, והשחקן בוחר מתי להשתמש בלב.

## 8. בדיקת סקילים לפני העבודה (LO-R02 / Native Skill Preflight)
- **נבדק:** `docs/production/nova/policies/05_Creative_Pipeline.md` (main 7c729e86), הסעיף Native Skill Preflight; `skill_capability_index.md` v0.1.
- **מוחזק (חוסם לשלב 1, לא לשלב 0):** החבילות המקוריות (UI Designer 1.0, VFX Designer 2.2, Cutscene Designer 1.0, Rig Animator 1.0, SFX Designer 1.5.0) נמצאות רק במחשב של אורל, ב-`%USERPROFILE%\.claude\skills`. מהענן אין אליהן גישה, ובאינדקס, UI ו-Cutscene מסומנים "TO INDEX". לא נקראו, ולכן אף מספר כאן לא נשען עליהן. בשלב 1, MAX/ARI פותחים את הקבצים המקוריים: UI Designer בשביל הטבעת והאייקון, VFX Designer (Dark Fire) בשביל הלב, ו-Rig Animator בשביל הקריעה.
- **LO-R02 עצמו:** ההגדרה המילולית לא נמצאה ב-main או ב-project files. **מוחזק.** השתמשתי בסעיף ה-Preflight של 05.
- **סקילים של הפרויקט ששימשו:** brainstorming (שלוש גרסאות, ראו למטה), plan-design-review (סדר קריאה, מצבים, טלפון), humanizer (העברית).
- **brainstorming, שלוש אפשרויות:** (א, נבחרה) מד על אותו כפתור; (ב) כפתור שישי, נפסל בבריף; (ג) טעינה אוטומטית לפי זמן, נפסלה כי הבריף מבקש מד מנזק ומהריגות.

---

## English build summary (BOB / QUINN / ARI, Phase 1+ only after Orel's yes)
Verified on main `7c729e86`. Recommendations are marked (rec).
- **Meter (server):** 0-100, player attribute `UltMeter` (BookConfig L43 pattern).
  - Points: regular kill 3; elite kill 12; trivial kill (W5Half, W26, wild Common) 1 and no chip; chip 1/25 applied damage (boss or elite 1/10); the heart's own damage 0.
  - Wild only (Room >= 100, WildConfig L47): the 9th and later trivial kill in a 60 s window = 0.
  - Kill credit goes to every player who hit the creature in the last 5 s (onDied, HealthService L323). Chip comes from onDamaged's applied amount (post-modifier, L225).
  - Reset on full death or leaving the run; kept across waves and rooms; no DataStore.
- **Cast `MageBlackHeart`:** Windup 0.5 / Active 0.4 / Recovery 0.3; the heart lands at aim, max 22 studs (Cold Range pattern).
  - Pull: beats at 1.3 s and 1.9 s, radius 18. Regular 3 studs in 0.24 s via MovementService.moveTo (AttackService L459); elite 1; boss 0 + Stagger 0.3 s if CanBeStaggered. Skip Active targets (L469-473) and CannotBeKnockedDown.
  - Silence 2.2-2.4. Burst at 2.4: 110 damage, radius 16, push 4 + knockdown 1 s (CanBeKnockedDown), else Stagger 1 s. Boss cap = 25% MaxHealth (solo W10 350 -> 87).
  - No cooldown; the meter locks until 2.8 s.
  - Downed during the windup: cancel, meter kept.
- **Input:** no new remote. Full meter + tap -> AttackRequest("MageBlackHeart") (server rejects unless 100). The charge-path short release resolves to Black Heart server-side when full. Hold = Collapse unchanged (rec, Q3).
- **Flags:** `MageKitConfig.BlackHeart.Enabled=false`, `MageFXConfig.BlackHeart.Enabled=false`, separate. Gameplay stays off until at least one readable FX passes.
- **Couplings:**
  - The new service starts before `PlayerData.start()` (init L259).
  - The boss cap is computed in the ability, not as a modifier.
  - StoryService L1132 and Validator L433 are unaffected.
  - HELD: the brief says TutorialRewardService is "last"; on main it is at L236 with services after it.
- **QUINN later:** solo stage 1 fill wave (target ~8); W10 solo not deleted; a pull near a doorway does not move a creature out of its room; the burst clears gathered stage-1 trash; phone ring readability.
- **Preflight HELD:** the original creative skill packages are PC-only and were not read; Phase 1 must open UI/VFX/Rig sources first.
