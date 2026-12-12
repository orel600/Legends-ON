# usage: take.sh NAME VIEW SECONDS TIMES [MOVE]
cd "C:/Users/orel6/.claude/skills/vfx-designer/scripts" && export STUDIO_NAME=FireMageBaseplate
python "C:/Orel claude/creative-work/fire-mage/meteor/studio/mkpush.py"
node studio.mjs stop >/dev/null; sleep 2
node studio.mjs luau "C:/Orel claude/creative-work/fire-mage/meteor/studio/push.luau" Edit
node studio.mjs play >/dev/null; sleep 12
python tools/film.py camera "$2" >/dev/null
python tools/shoot.py "${5:-M}" "$3" "C:/Orel claude/creative-work/fire-mage/meteor/film/$1" --pre 0.25 --times "$4" 2>&1 | tail -1
