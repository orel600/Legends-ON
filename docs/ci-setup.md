# עדכון אוטומטי של מקום הבדיקה ובדיקות בענן

מה זה עושה, במילים פשוטות:

1. **כל פעם שקוד חדש נכנס לענף הבדיקה**, GitHub בונה את המשחק ושומר אותו במקום הבדיקה של ניר
   (RonRonNoa29, place 76422502174850). **רק שמירה, לא פרסום**: שחקנים לא רואים כלום.
   הדגמים שיובאו ב-Studio (מפלצות, נשקים, דמויות) נשמרים: מחליפים רק את תיקיות הקוד.
   אחרי השמירה רצה בדיקה קצרה בענן של רובלוקס: כל המודולים נטענים וכל השירותים עולים בלי שגיאה.
2. **בכל PR**: בדיקת קוד (Selene) ובניית המשחק. אם מגדירים מקום CI נפרד (שלב 4), גם בדיקה בענן.
3. **פרסום לשחקנים**: רק ידני. Actions > "publish live" > Run workflow, להקליד `PUBLISH`.
   הוא עובד רק עם מפתח פרסום נפרד (`ROBLOX_PUBLISH_API_KEY`), שלא קיים כרגע. כלומר כרגע אי אפשר לפרסם בטעות.

## שלב 1: ניר יוצר מפתח חדש רק ל-GitHub (5 דקות)

עדיף מפתח נפרד ולא המפתח שבמחשב: אם הוא דולף, מוחקים רק אותו.

1. נכנסים לחשבון RonRonNoa29: https://create.roblox.com/dashboard/credentials
2. **Create API Key**, שם: `LegendsON-github`.
3. מוסיפים הרשאות, כולן רק לחוויה "Legends ON - Nir test":
   - **Assets**: Read (כדי להוריד את המקום הנוכחי ולשמור את הדגמים).
   - **Legacy Assets** (אם מופיע): Manage. ייתכן שרובלוקס דורש את זה להורדת המקום.
   - **Universe Places**: Write, ואם אפשר לבחור מקום: רק מקום הבדיקה (ומקום ה-CI, אם תיצור).
   - **Luau Execution**: Read ו-Write.
   - **לא** להוסיף Publish.
4. **IP**: לכתוב `0.0.0.0/0` (השרתים של GitHub משתנים, הגבלת IP תחסום אותם).
5. **תפוגה**: 90 יום. לשים תזכורת להחליף.
6. Save, להעתיק את המפתח.

## שלב 2: אורל שם את המפתח ב-GitHub (2 דקות, רק בעל הריפו יכול)

1. ניר שולח לאורל את המפתח **בהודעה פרטית** (לא בקבוצה), ושניהם מוחקים אותה אחרי.
2. אורל נכנס ל: https://github.com/orel600/Legends-ON/settings/secrets/actions
3. **New repository secret**. Name: `ROBLOX_API_KEY`. Secret: להדביק. **Add secret**.

זהו. מהדחיפה הבאה לענף הבדיקה, מקום הבדיקה מתעדכן לבד.

## פרסום לשחקנים בעתיד (לא עכשיו)

כשתרצו לאפשר פרסום מ-GitHub, אורל עושה פעם אחת:
1. Settings > Environments > New environment, שם: `live`.
2. Required reviewers: ניר. Deployment branches: רק `main`.
3. בתוך ה-environment הזה (לא ב-Repository secrets): secret בשם `ROBLOX_PUBLISH_API_KEY` עם מפתח שיש לו הרשאת פרסום.
כך אף ענף או PR לא יכול לקרוא את מפתח הפרסום, וכל פרסום מחכה לאישור של ניר.

## שלב 3 (כשהבאנדל ממוזג ל-main): להחליף ענף

https://github.com/orel600/Legends-ON/settings/variables/actions > New repository variable:
Name `TEST_PLACE_BRANCH`, Value `main`.

## שלב 4 (רשות, מומלץ): מקום CI נפרד לבדיקת PR

כדי לבדוק כל PR בענן בלי לגעת במקום של ניר:
1. ב-Creator Hub, בחוויה של ניר: Places > Add place (ריק). להעתיק את ה-Place ID.
2. אורל מוסיף Variable: Name `ROBLOX_CI_PLACE_ID`, Value: המספר.

## טוב לדעת

- **Studio פתוח על מקום הבדיקה?** אם תשמור מ-Studio אחרי שהעדכון רץ, תדרוס אותו עם הגרסה הישנה.
  אחרי עדכון: לסגור ולפתוח מחדש את המקום.
- **בדיקה ראשונה**: אחרי הריצה הראשונה כדאי לפתוח את המקום ב-Studio ולוודא שהמפלצות והנשקים במקום.
  אם משהו חסר: Version History בדף המקום מחזיר גרסה קודמת בלחיצה.
- הבדיקה בענן לא מחליפה playtest: היא בודקת שהקוד עולה בלי שגיאות, לא איך המשחק נראה.
- תוצאות כל ריצה: https://github.com/orel600/Legends-ON/actions
- הקבצים: `.github/workflows/`, `tools/ci/`, `tests/cloud/smoke.luau`.
