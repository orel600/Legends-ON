#!/bin/bash
# post_v3.sh : side-by-sides (sbs.py, contact-aligned, burnt-in counters), qa.py (thresholds unmoved), hero film. Ours.
L="/c/Orel claude/outbox/eclipse-descent/v3/layer"; T="/c/Orel claude/scratch/eclipse-descent-v3/takes"; O="/c/Orel claude/outbox/eclipse-descent/v3"
cd "$O"; mkdir -p media qa sheets
r(){ echo "\$ $*"; "$@" 2>&1 | tail -4; echo "exit=${PIPESTATUS[0]}"; }
r python "$L/sbs.py" "$T/bench/A2" "$T/bench/B1" media bench --labels "A baseline (kit)" "B baseline + descent v3"
r python "$L/sbs.py" "$T/daylight/A1" "$T/daylight/B2" media daylight --labels "A baseline (kit)" "B baseline + descent v3"
for p in bench daylight; do for v in gameplay rear elevated; do
  r python "$L/sbs.py" "$T/$p/A_$v" "$T/$p/B_$v" media ${p}_$v --labels "A $v" "B $v + descent v3"
done; done
r python "$L/sbs.py" "$T/hero/A_gameplay" "$T/hero/gameplay" media hero_gameplay --labels "A in game, layer off" "B in game, descent v3" --clip E.mp4 --from 1.5
r python "$L/sbs.py" "$T/hero/A_hero" "$T/hero/hero" media hero_closeup --labels "A in game, layer off" "B in game, descent v3" --clip E.mp4 --from 1.5
PA=A2 PB=B1 r "$L/qa_phase.sh" bench
PA=A1 PB=B2 r "$L/qa_phase.sh" daylight "0,75"
r python "$L/assemble_hero.py" "$T/hero" media/hero_left_layers_right.mp4
SK="/c/Orel claude/scratch/eclipse-descent-v3/vfx-designer"; Q="$O/qa/qa_hero.txt"; : > "$Q"
for d in A_gameplay gameplay hero A_hero; do
  (cd "$SK"; echo "\$ qa.py motion/picture $d" >> "$Q"; python scripts/tools/qa.py motion "$T/hero/$d/E.mp4" --until 7 >> "$Q" 2>&1; echo "exit=$?" >> "$Q"; python scripts/tools/qa.py picture "$T/hero/$d/E.mp4" --hue 0,75 >> "$Q" 2>&1; echo "exit=$?" >> "$Q")
done
(cd "$SK"; python scripts/tools/qa.py compare "$T/hero/A_gameplay/E.mp4" "$T/hero/gameplay/E.mp4" --align peak --times=-0.9,-0.6,-0.4,-0.25,-0.12,-0.05,0,0.1,0.3,0.6,1.5,3.0 --out "$O/sheets/hero_qa_compare_Agameplay_vs_gameplay_peak.jpg" >> "$Q" 2>&1; echo "exit=$?" >> "$Q")
FF=ffmpeg
r $FF -v error -y -i "$T/hero/side/E.mp4" -i "$T/hero/gameplay/E.mp4" -i "$T/hero/rear/E.mp4" -i "$T/hero/elevated/E.mp4" -filter_complex "[0:v]scale=960:540,drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text='side':x=12:y=10:fontsize=26:fontcolor=white:borderw=2[a];[1:v]scale=960:540,drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text='gameplay':x=12:y=10:fontsize=26:fontcolor=white:borderw=2[b];[2:v]scale=960:540,drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text='rear':x=12:y=10:fontsize=26:fontcolor=white:borderw=2[c];[3:v]scale=960:540,drawtext=fontfile='C\:/Windows/Fonts/arial.ttf':text='elevated':x=12:y=10:fontsize=26:fontcolor=white:borderw=2[d];[a][b][c][d]xstack=inputs=4:layout=0_0|w0_0|0_h0|w0_h0:shortest=1[o]" -map "[o]" -c:v libx264 -crf 20 -pix_fmt yuv420p -r 60 media/hero_4angles.mp4
r $FF -v error -y -i "$T/hero/gameplay/E.mp4" -c:v libx264 -crf 18 -pix_fmt yuv420p media/hero_gameplay_camera.mp4
echo ALLDONE
