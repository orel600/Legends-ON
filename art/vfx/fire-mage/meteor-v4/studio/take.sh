#!/bin/bash
# One filmed take of the V4 meteor in the running Play client (test place MeteorV4Game).
#   take.sh VIEW OUT_DIR [MOVE] [LAYER]     VIEW = gameplay | front | rear | side | elevated | trajectory | far
# The Mage stands at the stage point facing -Z; the camera is pinned with workspace QACam (QA_V5Cam harness);
# vfx-designer shoot.py records the viewport at 60 fps (rec.py, calibrated) and writes the contact sheet.
set -e
VIEW=$1; OUT=$2; MOVE=${3:-N}; LAYER=${4:-}
export STUDIO_NAME=${STUDIO_NAME:-MeteorV4Game}
TOOLS="C:/Users/orel6/.claude/skills/vfx-designer/scripts/tools"
STUDIO="C:/Users/orel6/.claude/skills/vfx-designer/scripts/studio.mjs"
f=$(mktemp --suffix=.luau)
cat > "$f" <<EOF
local kit = game.ReplicatedStorage:WaitForChild("CrimsonKit")
kit:SetAttribute("Layer", "$LAYER")
kit:SetAttribute("Sync", true)
game:GetService("UserInputService").MouseIconEnabled = false
local S = workspace:GetAttribute("MV4_Stage") or Vector3.new(1010, 3.1, 25)
local rig = workspace:FindFirstChild("MageRig")
if rig then -- daylight baseplate: the showcase Mage rig, turned to face -Z where it stands
	local p = rig:GetPivot().Position
	rig:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, -1)))
	S = p
	local c = game.Players.LocalPlayer.Character
	if c then c:PivotTo(CFrame.new(p + Vector3.new(40, 0, 40))) end
else
	local hrp = game.Players.LocalPlayer.Character.HumanoidRootPart
	hrp.CFrame = CFrame.lookAt(S, S + Vector3.new(0, 0, -1))
	hrp.AssemblyLinearVelocity = Vector3.zero
end
local T = S + Vector3.new(0, -3, -24) -- impact point (24 studs ahead, ~ground; the module ray-casts the real ground)
local M = require(game.ReplicatedStorage.MeteorV4)
local o = M.T.startOffset -- right, up, forward of the target in the caster's frame (+X right, -Z forward)
local P0 = T + Vector3.new(o.X, o.Y, -o.Z)
local d = (T - P0).Unit
local views = {
	gameplay = { S + Vector3.new(0, 8, 17), S + Vector3.new(0, 5, -22), 70 },
	front = { T + Vector3.new(6, 8, -40), S + Vector3.new(0, 6, 0), 70 },
	rear = { S + Vector3.new(-4, 5, 22), T + Vector3.new(0, 10, 0), 70 },
	side = { (S + T) / 2 + Vector3.new(60, 14, 0), (S + T) / 2 + Vector3.new(0, 16, 0), 60 },
	elevated = { S + Vector3.new(30, 52, 30), T + Vector3.new(0, 4, 0), 60 },
	trajectory = { P0 - d * 30 + Vector3.new(0, 4, 0), T, 60 },
	far = { S + Vector3.new(0, 18, 60), T + Vector3.new(0, 18, 0), 60 },
}
local v = views["$VIEW"]
workspace:SetAttribute("QACam", ("%f,%f,%f,%f,%f,%f,%d"):format(v[1].X, v[1].Y, v[1].Z, v[2].X, v[2].Y, v[2].Z, v[3]))
return "view $VIEW"
EOF
node "$STUDIO" luau "$f" Client | tail -1
sleep 1.5
python "$TOOLS/shoot.py" "$MOVE" 8.5 "$OUT" --pre 0.1 --times 0.2,0.5,0.75,0.95,1.2,1.5,1.75,1.95,2.03,2.12,2.3,2.6,3.0,3.6,4.5,6.0 2>&1 | tail -2
