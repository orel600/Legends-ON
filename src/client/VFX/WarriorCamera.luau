--!strict
-- The Warrior's camera presentation (Warrior AAA Phase 6, cutscene-designer; Orel's pick 9A).
-- Directional camera KICKS instead of noise shake: each blow throws the camera the way the blade travelled, swings
-- back past its mark once and settles (a damped spring, the cutscene-designer engine's Timeline.kick). Small on a
-- combo hit; strong, with a lens punch and a ground rumble, only on the finisher and the abilities.
-- Skyfall gets a "move" cut-in beat (kind = "move": controls stay with the player, no bars, no lock): the view
-- tips up toward the sword of light during the windup and is driven down on the impact. It only ADDS an offset to
-- the game camera, for less than the clip's 1.5 s, so it never takes control and needs no skip.
-- Presentation only: no damage, timing, cooldown or hitbox is read or changed. The player's camera-shake setting
-- off = no kicks and no beat. Only WarriorFX (Warrior-owned actions) calls this module.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CameraNudge = require(script.Parent.Parent.CameraNudge)
local Settings = require(script.Parent.Parent.Settings)

local WarriorCamera = {}

type Kick = { t: number, push: Vector3, turn: Vector3, fov: number, weight: number, rumble: number, rumbleTime: number }

-- Beat timings follow the WAAA Skyfall clip markers (Windup 0.025, Swing 0.525, Hit 0.6; length 1.5).
local SKYFALL = {
	{ t = 0.0, pitch = 0, fov = 0 },
	{ t = 0.45, pitch = 7, fov = -5 }, -- look up at the sword of light, lens pulls in (the hush)
	{ t = 0.58, pitch = 8, fov = -6 }, -- held a breath before the drop
	{ t = 0.66, pitch = 0, fov = 0 }, -- driven down with the blade
}
local SKYFALL_LENGTH = 0.66
local SKYFALL_HIT = 0.6

local STEP = "WarriorCameraKicks"
local kicks: { Kick } = {}
local beatStart: number? = nil
local bound = false
local rollSign = 1

local function enabled(): boolean
	return Settings.get().Shake ~= false
end

local function near(at: Vector3, studs: number): boolean
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return root ~= nil and root:IsA("BasePart") and (root.Position - at).Magnitude <= studs
end

-- The kick spring (cutscene-designer Timeline.kick, same constants): thrown in ~50 ms, one clear overshoot.
local function evaluate(now: number): (Vector3, number, number, number, number, boolean)
	local offset, pitch, yaw, roll, fov = Vector3.zero, 0, 0, 0, 0
	local alive = false
	for i = #kicks, 1, -1 do
		local k = kicks[i]
		local age = now - k.t
		local life = 1.1 * k.weight
		if age >= math.max(life * 2, k.rumbleTime) then
			table.remove(kicks, i)
			continue
		end
		alive = true
		if age < life * 2 then
			local swing = (1 - math.exp(-age / 0.028))
				* math.exp(-age * 4.6 / life)
				* math.cos(age * math.pi * 2 * 2.6 / k.weight)
			offset += k.push * swing
			pitch += k.turn.X * swing
			yaw += k.turn.Y * swing
			roll += k.turn.Z * swing
			fov += k.fov * (1 - math.exp(-age / 0.02)) * math.exp(-age * 5 / life)
		end
		if k.rumble > 0 and age < k.rumbleTime then
			local left = 1 - age / k.rumbleTime
			local power = k.rumble * left * left
			local f = now * 9
			offset += Vector3.new(math.noise(f, i * 3.7, 1.5), math.noise(f, i * 9.1, 6.5), 0) * power * 0.5
			pitch += math.noise(f * 0.8, i * 2.3, 3.5) * power * 0.9
			roll += math.noise(f * 0.6, i * 6.1, 2.5) * power * 0.8
		end
	end
	return offset, pitch, yaw, roll, fov, alive
end

local function beat(now: number): (number, number, boolean)
	if not beatStart then
		return 0, 0, false
	end
	local t = now - beatStart
	if t >= SKYFALL_LENGTH then
		beatStart = nil
		return 0, 0, false
	end
	for i = 1, #SKYFALL - 1 do
		local a, b = SKYFALL[i], SKYFALL[i + 1]
		if t <= b.t then
			local u = (t - a.t) / (b.t - a.t)
			u = u * u * (3 - 2 * u) -- ease in-out
			return a.pitch + (b.pitch - a.pitch) * u, a.fov + (b.fov - a.fov) * u, true
		end
	end
	return 0, 0, true
end

local function bind()
	if bound then
		return
	end
	bound = true
	CameraNudge.start()
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 2, function()
		local camera = workspace.CurrentCamera
		local now = os.clock()
		local offset, pitch, yaw, roll, fov, alive = evaluate(now)
		local bp, bf, beating = beat(now)
		if not camera or (not alive and not beating) then
			RunService:UnbindFromRenderStep(STEP)
			bound = false
			return
		end
		-- FieldOfView is never written (WarriorFX's lens punch owns it, and two writers drift it): the lens
		-- punch and the Skyfall pull-in are a dolly along the view, 0.12 studs per degree.
		-- Through CameraNudge: the camera scripts build each frame from camera.CFrame, so an offset written on top
		-- piles up (measured: the Skyfall beat left the view tipped up 43 degrees). CameraNudge takes it back off
		-- before they run.
		CameraNudge.add(
			CFrame.new(offset + Vector3.new(0, 0, (fov + bf) * 0.12))
				* CFrame.Angles(math.rad(pitch + bp), math.rad(yaw), math.rad(roll))
		)
	end)
end

-- A blow at `at`, from `from` (the attacker). strength: the recipe's Strength (0.35 combo .. 1.3 Skyfall);
-- heavy: the finisher / an ability (lens punch + rumble). Only within `studs` of the local character.
function WarriorCamera.kick(at: Vector3, from: Vector3?, strength: number, heavy: boolean, studs: number)
	if not enabled() or not near(at, studs) then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local last = kicks[#kicks]
	if last and os.clock() - last.t < 0.06 then
		return -- one blow hitting several targets is one kick, not a stack
	end
	-- the blade's travel, in the camera's own space (+X right, +Y up, +Z back toward the viewer)
	local dir = if from then (at - from) else camera.CFrame.LookVector
	dir = if dir.Magnitude > 1e-3 then dir.Unit else camera.CFrame.LookVector
	local localDir = camera.CFrame:VectorToObjectSpace(dir)
	rollSign = -rollSign -- alternate the lean so close blows never all tip one way
	local s = math.clamp(strength, 0, 1.5)
	if heavy then
		table.insert(kicks, {
			t = os.clock(),
			push = Vector3.new(localDir.X * 0.35, -0.45, 0.9) * s,
			turn = Vector3.new(-2.2, localDir.X * 1.2, 1.8 * rollSign) * s,
			fov = 5 * s,
			weight = 0.9 + 0.4 * s,
			rumble = 0.55 * s,
			rumbleTime = 0.5 + 0.4 * s,
		})
	else
		-- 9A: a small knock on a combo hit, no rumble, no lens
		table.insert(kicks, {
			t = os.clock(),
			push = Vector3.new(localDir.X * 0.12, -0.06, 0.08) * s,
			turn = Vector3.new(-0.35, localDir.X * 0.3, 0.45 * rollSign) * s,
			fov = 0,
			weight = 0.55,
			rumble = 0,
			rumbleTime = 0,
		})
	end
	bind()
end

-- The Skyfall cut-in beat, started with the local Warrior's Skyfall clip (frame 0).
function WarriorCamera.skyfallBeat()
	if not enabled() then
		return
	end
	beatStart = os.clock()
	bind()
end

WarriorCamera.SkyfallHit = SKYFALL_HIT

return WarriorCamera
