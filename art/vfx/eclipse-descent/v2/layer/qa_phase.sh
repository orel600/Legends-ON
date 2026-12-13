#!/bin/bash
# qa_phase.sh PHASE [HUE] : the skill's own qa.py on a phase's takes (thresholds unmoved) -> qa/qa_PHASE.txt. Ours.
SK="/c/Orel claude/scratch/vfx-baseline-2026-12-13/vfx-designer"; W="/c/Orel claude/scratch/eclipse-descent-v2/takes/$1"
O="/c/Orel claude/outbox/eclipse-descent/v2/qa/qa_$1.txt"; : > "$O"; HUE=${2:-}; PA=${PA:-A1}; PB=${PB:-B1}  # compare pair = the contact-matched SBS pair
cd "$SK"
q(){ echo "\$ python scripts/tools/qa.py $*" >> "$O"; python scripts/tools/qa.py "$@" >> "$O" 2>&1; echo "exit=$?" >> "$O"; }
for d in $PA $PB A1 B1 B2 B3 B_gameplay A_gameplay B_rear B_elevated; do
  [ -f "$W/$d/V.mp4" ] || continue
  q motion "$W/$d/V.mp4" --until 6.5
  if [ -n "$HUE" ]; then q picture "$W/$d/V.mp4" --hue $HUE; else q picture "$W/$d/V.mp4"; fi
done
q compare "$W/$PA/V.mp4" "$W/$PB/V.mp4" --align peak --times=-0.9,-0.6,-0.4,-0.25,-0.12,-0.05,0,0.1,0.3,0.6,1.5,3.0 --out "/c/Orel claude/outbox/eclipse-descent/v2/sheets/$1_qa_compare_${PA}_vs_${PB}_peak.jpg"
echo done >> "$O"
