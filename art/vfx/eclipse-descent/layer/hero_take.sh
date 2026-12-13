#!/bin/bash
# hero_take.sh VIEW OUT [LAYER] : one take with the real Fire Mage in the MeteorV4Game TEST COPY (Stage1Arena, game
# lighting, ClockTime 14 as V4), cue "E" (EclipseDescentHero). Camera = the V4 take.sh / dark-fire views (QA_V5Cam via
# workspace QACam). Films with the skill's shoot.py. Ours.
SK="/c/Orel claude/scratch/vfx-baseline-2026-12-13/vfx-designer"
cd "$SK"; export STUDIO_NAME=MeteorV4Game
VIEW=$1; OUT=$2; LAYER=${3:-}
f=$(mktemp --suffix=.luau)
cat > "$f" <<LU
local fm = game.Players.LocalPlayer.PlayerGui:FindFirstChild("FilmMarker") if fm then fm:Destroy() end
local kit = game.ReplicatedStorage:WaitForChild("CrimsonKit")
kit:SetAttribute("Layer", "$LAYER")
game:GetService("UserInputService").MouseIconEnabled = false
workspace:SetAttribute("QAClean", true)
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false) end)
local S = workspace:GetAttribute("MV4_Stage") or Vector3.new(1010, 3.1, 25)
local hrp = game.Players.LocalPlayer.Character.HumanoidRootPart
hrp.CFrame = CFrame.lookAt(S, S + Vector3.new(0, 0, -1))
hrp.AssemblyLinearVelocity = Vector3.zero
local T = S + Vector3.new(0, -3, -24)
local views = {
	gameplay = { S + Vector3.new(0, 8, 17), S + Vector3.new(0, 9, -22), 70 },
	side = { (S + T) / 2 + Vector3.new(46, 14, 0), (S + T) / 2 + Vector3.new(0, 20, 0), 70 }, -- 62 is inside Room1.Wall
	rear = { S + Vector3.new(-4, 5, 22), T + Vector3.new(0, 14, 0), 70 },
	elevated = { S + Vector3.new(34, 56, 30), T + Vector3.new(0, 8, 0), 60 },
	hero = { S + Vector3.new(11, 4, 9), S + Vector3.new(-5, 11, -14), 78 },
}
local v = views["$VIEW"]
workspace:SetAttribute("QACam", ("%f,%f,%f,%f,%f,%f,%d"):format(v[1].X, v[1].Y, v[1].Z, v[2].X, v[2].Y, v[2].Z, v[3]))
return "view $VIEW layer $LAYER"
LU
node scripts/studio.mjs luau "$f" Client | tail -1
sleep 2
mkdir -p "$OUT"
python scripts/tools/shoot.py E 7.0 "$OUT" --pre 0.3 --times 0.1,0.45,0.8,1.0,1.3,1.5,1.7,1.85,1.95,2.03,2.1,2.3,2.6,3.2,4.5,6.0 2>&1 | grep -E "frames|clip"
rm -f "$f"
