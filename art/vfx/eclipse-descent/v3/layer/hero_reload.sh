#!/bin/bash
# hero_reload.sh : stop Play in the MeteorV4Game TEST COPY, reinstall the layer + hero driver (Edit), Play again.
# The title/class/play clicks and the HUD move are done after this with Studio MCP (user_mouse_input, prep in hero_prep.luau). Ours.
SK="/c/Orel claude/scratch/eclipse-descent-v3/vfx-designer"; L="/c/Orel claude/outbox/eclipse-descent/v3/layer"
cd "$SK"; export STUDIO_NAME=MeteorV4Game
node scripts/studio.mjs stop | tail -1
python "$L/install_hero.py" "$SK" --driver-only | tail -1
node scripts/studio.mjs play | tail -1; sleep 15
