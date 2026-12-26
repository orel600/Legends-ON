# הצעה: פלטה אחת לכל המחלקות (LO-STAGE0 סעיף 8)

**סטטוס:** הצעה בלבד, עדיין לא החלטה. DANA, 25.12.2026, על branch. שום config לא משתנה לפני שאורל בוחר.
**נבדק מול main:** `7c729e86`. כל צבע קיים מצוטט עם קובץ ושורה.
**תלוי ב:** בחירת חוק הפלטה של אורל (סעיף 7: B08 זהוב-לבן, או Dark Fire). כל מה שתלוי בה מסומן **ממתין לבחירת הפלטה של אורל**.

## 1. הבעיה
היום כל מחלקה בוחרת צבע זוהר לבד: ציאן, כחול, סגול, אדום וסגול-כחול. האדום של הסכנה (`FF1A2E`) מופיע גם אצל הגיבורים:
- Assassin: `AssassinFXConfig.luau` L20.
- Tank blood: `TankFXConfig.luau` L22.
- הרים השמאלי של הטנק: `HeroRimConfig.luau` L25.
- המייג לבד מחזיקה שלושה מראות שונים: `MageSpellFXConfig.luau` L15 סגול, L39 כחול קרח; `MageFXConfig.luau` L116 תכלת; ובמדיניות 05 L38 היא Dark Fire.

כשכולם זוהרים בצבע אחר, אין משפחה אחת. וכשגיבור זוהר באדום של הסכנה, הסכנה כבר לא נקראת ראשונה, וזה סותר את סדר הקריאה ב-`docs/art/art-direction.md` סעיף 10.

## 2. הכלל: 60-30-10
| חלק | כמה מהתמונה | מה | צבע |
|---|---|---|---|
| העולם | 60% | רקע ניטרלי וכהה | פחם וחום-אפור, בלי זוהר |
| משני | 30% | גופי הגיבורים, השריון, הדיו והעשן של ההתקפות | אותה משפחה לכולם: פחם `141216`, אפר `5A5560`, פלדה חמה |
| הדגשה של המחלקה | 10% | הצבע של המחלקה | **נשמר לשיא**: ברגע הפגיעה הוא נראה הכי הרבה |

- בבנייה לשיא (Build-up) יש מעט הדגשה: לכל היותר שליש מההדגשה של השיא. זה מתאים ל-B08: שם הבנייה קטנה בערך פי 8 מהשיא (`docs/art/quality-bar-b08.md` 1.1).
- לבן-לוהט רק לרגע המגע, אצל כל המחלקות.
- אדום זוהר שמור **רק** לסימוני סכנה של אויבים.

## 3. ההדגשה לכל מחלקה (ההצעה)
| מחלקה | היום (main) | ההצעה | שינוי |
|---|---|---|---|
| Warrior | ציאן `4DE8FF` (`WarriorFXConfig.luau` L79), אדום `B0122A` לא זוהר (L80) | נשאר ציאן `4DE8FF` | אין (בחירה של אורל) |
| Tank | סגול `8A2BFF` (`TankFXConfig.luau` L20), רים אדום `FF1A2E` (`HeroRimConfig.luau` L25) | סגול `8A2BFF` לבד. הרים השמאלי עובר לסגול כהה, או לארגמן כהה שלא זוהר | הרים האדום יוצא מהגוון של הסכנה. **צריך את אורל:** זו הבחירה שלו (LOOK_SPEC) |
| Archer | ספיר `7FA6FF` (`ArcherFXConfig.luau` L28) | נשאר ספיר | אין |
| Mage | שלושה מראות (ראו 1) | כתום-גחלת ואדום עמוק (Dark Fire, אורל 26.12) לאפקטים חדשים | אפקטים קיימים לא נצבעים מחדש אלא אם אורל מבקש (נקודה פתוחה P1) |
| Assassin | ארגמן `FF1A2E` זוהר (`AssassinFXConfig.luau` L20) | ארגמן כהה מוצק, בלי זוהר, עם קצוות לבנים זוהרים (כמו הכלל "אדום לא זוהר" ב-art-direction 4.2) | הזוהר האדום עובר ללבן. האדום נשאר בגוף, לא באור |

**למה דווקא כך:** ציאן, ספיר וסגול כבר רחוקים זה מזה בגלגל הצבעים, ושלושתם בחירות של אורל. החמים (כתום או זהב) מגיעים למייג, כי זה הכיוון שכבר אושר לה (Dark Fire). הצבע האדום נשאר לסכנה בלבד.

## 4. מה ההצעה לא עושה
- לא משנה בחירה של אורל או של ניר בלי אישור שלהם (Tank, Assassin).
- לא נוגעת במספרי משחקיות.
- לא בונה כלום. אחרי שאורל בוחר, BOB משנה את ה-configs על branch, ו-QUINN מצלמת את חמש המחלקות זו לצד זו (בדיקת G0c ב-`docs/concept/grades-visual-ladder.md`, שנמצא על ה-branch הזה ולא ב-main).

## 5. שאלות לאורל (עם המלצה)
1. **חוק הפלטה** (סעיף 7): B08 או Dark Fire. **המלצה:** לבחור לפי שתי התמונות של ARI. ההחלטה קובעת את הצבע של המייג.
2. **האדום של הטנק והמתנקש**: להוציא אותם מהגוון של הסכנה? **המלצה:** כן. הסכנה צריכה להיקרא ראשונה.

---
## English summary (for BOB / ARI / QUINN, after Orel picks)
- 60 % dark neutral world, 30 % shared secondary (charcoal `141216`, ash `5A5560`, warm steel; bodies, armour, ink and smoke), 10 % class accent spent on the peak. Build-up accent is at most 1/3 of the peak's. White-hot only on the contact frame. Glowing red belongs to enemy telegraphs only.
- Warrior cyan `4DE8FF`, Tank violet `8A2BFF`, Archer sapphire `7FA6FF`: keep.
- Mage: ember orange + deep red (Dark Fire, Orel's law 2026-12-26) for new effects; existing configs are not recoloured unless Orel asks (OPEN P1).
- Assassin: crimson becomes a solid, unlit body colour with white glowing edges.
- Tank: the left red rim (`HeroRimConfig.luau` L25) moves off `FF1A2E`. Both need Orel's yes, because they are picks.
- Proposal only. No config change until Orel decides.

## Native Skill Preflight (Orel 2026-12-26 22:25Z rule; format `/mnt/project-files/mochi-proof/MANIFEST_SKILL_SECTION.md`)
| Skill (name, version or SKILL.md hash) | Files and lines read | What it decided here | Status |
|---|---|---|---|
| VFX Designer 2.2 (`vfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\vfx-designer`, unreachable from the cloud) | its art-direction references would inform class accents; pending a PC read | not opened |
| Rig Animator 1.0 (`rig-animator`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\rig-animator`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Blender 3D Modeler 1.4 (`blender-3d-modeler`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\blender-3d-modeler`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| SFX Designer 1.5.0 (`sfx-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\sfx-designer`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| Cutscene Designer 1.0 (`cutscene-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\cutscene-designer`, unreachable from the cloud) | N/A: does not apply to this doc | not opened |
| UI Designer 1.0 (`ui-designer`), version/hash unknown here | **not opened, PC-only** (`%USERPROFILE%\.claude\skills\ui-designer`, unreachable from the cloud) | N/A: no UI here | not opened |
| Project skills brainstorming / plan-design-review / humanizer (`/mnt/project-files/skills/`) | not opened for this delivery (only their headers, on 12-19, for another task) | nothing | not opened |

1. **Skills read:** none of the six. They exist only on Orel's PC and cannot be opened from DANA's cloud session. Nothing here is taken from them, and nothing is marked from memory.
2. **Sources checked:** repo @ `7c729e86`: WarriorFXConfig L79-80, TankFXConfig L20/L22, ArcherFXConfig L28, AssassinFXConfig L20, MageSpellFXConfig L15/L39, MageFXConfig L116, HeroRimConfig L25, `docs/art/art-direction.md` sections 4.2 and 10; `05_Creative_Pipeline.md` L38; Orel's palette ruling 12-26 (relayed). **Vault:** unavailable to DANA (no access from the cloud). **NOVA receipts:** none used.
3. **Deviations:** the order (policy 05 "Native Skill Preflight", `docs/production/nova/policies/05_Creative_Pipeline.md` @ `7c729e86`) says to inspect the original skill files before creative planning. Not done: they are PC-only. None beyond the skills not opened.
4. **Status per item:** current colours Inspected + Verified (self); the whole proposal Planned (needs Orel's yes).
