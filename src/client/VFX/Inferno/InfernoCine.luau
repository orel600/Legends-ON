--!strict
-- InfernoCine: the Fire Mage's camera (cutscene-designer, feel (c) "skill or ultimate cut-in", references/feels.md).
--
-- Two parts, both on the cutscene engine's own clock and maths (ReplicatedStorage.Cutscene):
--   kick(at, s, heavy)  a directional blow to WHATEVER camera is live (the game's, the film's or a cut-in's), never
--                       noise shake (scene-file.md "Kicks"): thrown away from the blast, one overshoot, settle; a
--                       ground rumble after the heavy ones. Applied after every camera (RenderPriority Camera + 2) and
--                       taken off again before the next frame's camera runs (Camera - 2), so the game camera never
--                       drifts.
--   solar / meteors     the two cut-ins (kind "move": the player keeps control and the HUD, no bars, no skip, a
--                       0.3 s blend home). Built at cast time as scene tables in stage space (origin under the caster,
--                       caster facing -Z), so they frame the real aim. Lengths stay under 10 % of the cooldown
--                       (Solar 25 s -> 1.7 s, Meteors 22 s -> 2.0 s). Eruption (6 s) and Tsunami (9 s) get kicks
--                       only: a cut-in on a short cooldown takes the camera from the player too often.
-- Impacts are kicked by the move recipes (H.kick) on the real event, so a cut-in carries only camera keys and lens
-- punches; the blows land the same with or without it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local InfernoCine = {}

local V = Vector3.new

local function engine(): (any, any)
	-- the game ships the engine beside this module; the Baseplate has it in ReplicatedStorage (push.py engine)
	local root = script.Parent:FindFirstChild("Cutscene") or ReplicatedStorage:FindFirstChild("Cutscene")
	if not root then
		return nil, nil
	end
	local ok, Cutscene = pcall(require, root)
	local okT, Timeline = pcall(require, root:WaitForChild("Timeline"))
	return if ok then Cutscene else nil, if okT then Timeline else nil
end

-- ------------------------------------------------------------------ kicks on any camera
local kicks: { any } = {}
-- drifts: slow eased camera moves layered on the live camera the same way as kicks (a pull back, a lens widening),
-- for a spell whose scale needs the frame to open without taking the camera from the player
local drifts: { any } = {}
local clock0 = os.clock()
local applied = CFrame.identity
local appliedFov = 0
local setCFrame = CFrame.identity
local setFov = 0
local bound = false
local roll = 1

local function bind()
	if bound then
		return
	end
	bound = true
	local camera = workspace.CurrentCamera
	-- take last frame's blow off before any camera runs, so the game camera reads its own frame
	RunService:BindToRenderStep("InfernoKickUndo", Enum.RenderPriority.Camera.Value - 2, function()
		-- only where nothing has set the camera since (a cut-in ending, a script placing it): never undo twice
		local cam = workspace.CurrentCamera
		-- (near-equal, not ==: a camera script that took its own offset off again leaves a float error, and an
		-- exact test then skipped the undo every frame and the blow piled up into the game camera's own state)
		local same = (cam.CFrame.Position - setCFrame.Position).Magnitude < 0.02
			and cam.CFrame.LookVector:Dot(setCFrame.LookVector) > 0.99999
		if applied ~= CFrame.identity and same then
			cam.CFrame = cam.CFrame * applied:Inverse()
		end
		if appliedFov ~= 0 and math.abs(cam.FieldOfView - setFov) < 1e-3 then
			cam.FieldOfView -= appliedFov
		end
		applied, appliedFov = CFrame.identity, 0
	end)
	-- applied after CameraNudge's offset (Camera + 10) and taken off before its undo (Camera - 1), so the two nest:
	-- the other way round our undo found the nudge on top, skipped, and the blow stayed in the game camera
	RunService:BindToRenderStep("InfernoKick", Enum.RenderPriority.Camera.Value + 11, function()
		local _, Timeline = engine()
		if not Timeline or (#kicks == 0 and #drifts == 0) then
			return
		end
		local t = os.clock() - clock0
		local push, pitch, yaw, rl, lens = V(), 0, 0, 0, 0
		if #kicks > 0 then
			push, pitch, yaw, rl, lens = Timeline.kick(kicks, t)
		end
		for i = #drifts, 1, -1 do
			local d = drifts[i]
			local a = t - d.t
			local k
			if a < d.rise then
				local x = math.max(a, 0) / d.rise
				k = x * x * (3 - 2 * x)
			elseif a < d.rise + d.hold then
				k = 1
			elseif a < d.rise + d.hold + d.fall then
				local x = (a - d.rise - d.hold) / d.fall
				k = 1 - x * x * (3 - 2 * x)
			else
				k = 0
				table.remove(drifts, i)
			end
			push += d.push * k
			pitch += d.pitch * k
			lens += d.fov * k
		end
		local cam = workspace.CurrentCamera or camera
		applied = CFrame.new(push) * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(rl))
		cam.CFrame = cam.CFrame * applied
		appliedFov = math.clamp(lens, -20, 20)
		cam.FieldOfView += appliedFov
		setCFrame, setFov = cam.CFrame, cam.FieldOfView
		-- forget the blows that have settled (a heavy one lives about 2.2 x its weight)
		for i = #kicks, 1, -1 do
			local k = kicks[i]
			if t - k.t > 2.4 * (k.weight or 1) + (k.rumbleTime or 1.2) then
				table.remove(kicks, i)
			end
		end
	end)
end

-- a blow from `at` of strength s (0..1); heavy adds the lens punch and the ground rumble
function InfernoCine.kick(at: Vector3, s: number, heavy: boolean?)
	local _, Timeline = engine()
	local cam = workspace.CurrentCamera
	if not Timeline or not cam then
		return
	end
	bind()
	local from = cam.CFrame.Position - at
	local away = if from.Magnitude > 1e-3 then cam.CFrame:VectorToObjectSpace(from.Unit) else V(0, 0, 1)
	local near = math.clamp(1.4 - from.Magnitude / 60, 0.5, 1.2) -- a blast near the lens hits harder
	local k = s * near
	roll = -roll -- blows close together alternate their lean
	table.insert(kicks, {
		t = os.clock() - clock0,
		push = (away * V(0.6, 0.4, 1) + V(0, if heavy then 0.25 else 0.1, 0)) * (2.2 * k),
		turn = V((if heavy then 3.2 else 1.4) * k, -away.X * 1.2 * k, roll * (if heavy then 2.4 else 1) * k),
		fov = if heavy then 7 * k else 2 * k,
		weight = 0.6 + 1.0 * s,
		rumble = if heavy then 0.9 * s else 0.25 * s,
		rumbleTime = if heavy then 1.1 else 0.5,
	})
end

-- a slow eased camera move on whatever camera is live: push (camera space, studs: +Z = back), pitch (degrees, +
-- looks up), fov (degrees wider); eased in over rise, held, eased home over fall. The player keeps full control.
function InfernoCine.drift(push: Vector3, pitch: number, fov: number, rise: number, hold: number, fall: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	bind()
	table.insert(drifts, {
		t = os.clock() - clock0,
		push = push,
		pitch = pitch,
		fov = fov,
		rise = rise,
		hold = hold,
		fall = fall,
	})
end

-- ------------------------------------------------------------------ cut-ins
-- A cut-in is shot in the live world: a villager, a tree or a wall can walk between the lens and the caster. While a
-- cut-in runs, whatever stands between the camera and the caster's chest fades locally (Invisicam), and comes back
-- when it ends. Local only: nobody else's view changes.
local FADE = 0.8
-- the person a part belongs to: the nearest model holding a Humanoid or an AnimationController, or a client-built
-- townsperson (plain models straight under the Townsfolk folder, TownsfolkConfig.FolderName)
local TOWNSFOLK = require(ReplicatedStorage.Shared.Config.TownsfolkConfig).FolderName
local function personOf(part: Instance): Model?
	local at = part.Parent
	while at and at ~= workspace do
		if
			at:IsA("Model")
			and (
				at:FindFirstChildOfClass("Humanoid")
				or at:FindFirstChildOfClass("AnimationController")
				or (at.Parent ~= nil and at.Parent.Name == TOWNSFOLK and at.Parent.Parent == workspace)
			)
		then
			return at
		end
		at = at.Parent
	end
	return nil
end

local function clearLens(model: Model, run: any)
	local faded: { [BasePart]: boolean } = {}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local name = "InfernoCineLens" .. tostring(os.clock())
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 2, function()
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		local cam = workspace.CurrentCamera
		if not root or not cam then
			return
		end
		local from = cam.CFrame.Position
		local to = root.Position + Vector3.yAxis * 1.5
		local seen: { [BasePart]: boolean } = {}
		local skip: { Instance } = { model }
		-- a ray started inside a part never hits it: what the lens sits in is found by overlap
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { model }
		local blockers: { BasePart } = workspace:GetPartBoundsInRadius(from, 1.2, overlap)
		-- people (villagers, the quest guide, other players) nearer the lens than the caster and in the frame: they are
		-- in the shot even off the line; the fight's own targets (Combatant-tagged) stay solid
		local reach = (to - from).Magnitude
		local look = cam.CFrame.LookVector
		-- and props (a stall's posts and awning, a lamp, a fence) standing in the middle of the frame nearer than the
		-- caster: off the chest line they still cover the shot (the town film, 12-11). Floors stay: a part whose top
		-- is under the caster's feet is ground.
		local feetY = root.Position.Y - 2.5
		for _, p in workspace:GetPartBoundsInRadius(from, reach, overlap) do
			local owner = personOf(p)
			local dot = (p.Position - from).Unit:Dot(look)
			if owner then
				if not CollectionService:HasTag(owner, "Combatant") and dot > 0.35 then
					table.insert(blockers, p)
				end
			elseif
				p.Position.Y + p.Size.Y * 0.5 > feetY + 0.6
				and (
					(dot > 0.8 and (p.Position - from).Magnitude < reach - 2)
					-- right by the lens a part fills a corner of the frame even well off its middle (a stall's awning
					-- edge read as a black slab in the Solar wide, the town film 12-11)
					or (dot > 0 and (p.Position - from).Magnitude < 7)
				)
			then
				table.insert(blockers, p)
			end
		end
		for _ = 1, 6 do
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(from, to - from, params)
			if not hit then
				break
			end
			table.insert(blockers, hit.Instance :: BasePart)
			table.insert(skip, hit.Instance)
		end
		for _, part in blockers do
			-- (never the ground: terrain and big floor slabs stay)
			if
				part:IsA("BasePart")
				and part ~= workspace.Terrain
				and part.Size.Magnitude < 60
				and part.Transparency < 0.95
			then
				-- the whole villager, not one limb
				local owner = personOf(part)
				local group: { BasePart } = { part }
				if owner then
					group = {}
					for _, d in owner:GetDescendants() do
						if d:IsA("BasePart") then
							table.insert(group, d)
						end
					end
				end
				for _, p in group do
					seen[p] = true
					p.LocalTransparencyModifier = math.max(p.LocalTransparencyModifier, FADE)
				end
			end
		end
		for p in faded do
			if not seen[p] then
				p.LocalTransparencyModifier = 0
			end
		end
		faded = seen
	end)
	local function finish()
		RunService:UnbindFromRenderStep(name)
		for p in faded do
			p.LocalTransparencyModifier = 0
		end
		faded = {}
	end
	if run and run.Ended then
		run.Ended:Once(finish)
	end
	task.delay(6, finish) -- a run that never reports its end still lets the world back
end

local function playMove(scene, model: Model, stage: CFrame)
	local Cutscene = engine()
	if not Cutscene then
		return nil
	end
	local ok, run = pcall(Cutscene.play, scene, { stage = stage, actors = { Mage = model } })
	if not ok then
		warn("InfernoCine: " .. tostring(run))
		return nil
	end
	clearLens(model, run)
	return run
end

-- the stage: on the ground under the caster, facing the aim (the caster looks down -Z in stage space)
local function stageFor(model: Model, aim: Vector3): (CFrame, number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pivot = if root then root.CFrame else model:GetPivot()
	local hum = model:FindFirstChildOfClass("Humanoid")
	local down = if hum and root then hum.HipHeight + root.Size.Y / 2 else 3
	local feet = pivot.Position - V(0, down, 0)
	local flat = V(aim.X - feet.X, 0, aim.Z - feet.Z)
	local dist = flat.Magnitude
	local look = if dist > 0.5 then flat.Unit else V(pivot.LookVector.X, 0, pivot.LookVector.Z).Unit
	-- CFrame.lookAt faces -Z toward the target, which is the stage convention
	return CFrame.lookAt(feet, feet + look), math.max(dist, 6)
end

-- Solar Cataclysm, 0.12 s after the Release marker (the release flash is seen on the game camera first; clip: Release
-- 0.048, Hit 0.15, Impact 0.698 -> scene -0.12, -0.02, 0.53)
--   0.00  low on her face and the staff as the sun leaves it (lens pulled in: a sting); the clip's own stop holds
--   0.22  cut: high on the side, the ground filling the frame, the sun's arc to the target; a slow push
--   0.53  the landing (kicked by the recipe), the wide held while the dome burns
--   1.58  the camera settles toward the game camera's place; 0.3 s blend home
function InfernoCine.solar(model: Model, aim: Vector3, focus: Vector3?)
	if not InfernoCine.allowed(model) then
		return nil
	end
	local stage, d = stageFor(model, aim)
	-- the staff's crystal, where the sun is born (a stage point: a rig's saved poses can share the hand's name)
	local hand = stage:PointToObjectSpace(focus or (stage.Position + V(0, 4, 0))) + V(0, 0.8, 0)
	local target = V(0, 1.5, -d)
	local mid = V(0, 4, -d * 0.5)
	-- the wide goes on the side with open air: in the town a stall or a wall can stand where a fixed side would put
	-- the lens (the town film, 12-11). Both sides are tried from the arc's middle; the clearer one wins.
	local side = 1
	do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model }
		local function clearance(sx: number): number
			local from = stage:PointToWorldSpace(mid)
			local to = stage:PointToWorldSpace(mid + V(sx * (d * 0.7 + 10), 10, d * 0.25 + 3))
			local hit = workspace:Raycast(from, to - from, params)
			local clear = if hit then (hit.Position - from).Magnitude else (to - from).Magnitude + 1
			-- and the lens's own spot: a side whose camera stands among stalls and roofs loses
			local near = OverlapParams.new()
			near.FilterType = Enum.RaycastFilterType.Exclude
			near.FilterDescendantsInstances = { model }
			local crowd = 0
			for _, part in workspace:GetPartBoundsInRadius(to, 8, near) do
				if part ~= workspace.Terrain and part.Transparency < 0.95 and part.Size.Magnitude < 60 then
					crowd += 1
				end
			end
			return clear - crowd * 4
		end
		if clearance(-1) > clearance(1) then
			side = -1
		end
	end
	local function S(x: number, y: number, z: number): Vector3
		return V(side * x, y, z)
	end
	-- the landing is framed whole: the look rides down to the target and the lens opens, so the sun stays in frame
	return playMove({
		name = "fm_solar",
		kind = "move",
		length = 1.58,
		blendOut = 0.3,
		camera = {
			-- low on her face and the staff, the sun's birth at the top edge of the frame (centred, its flash whites out)
			{ t = 0, cut = true, pos = hand + S(-3.8, -1.4, -6.4), look = hand + S(0.6, -1.3, 0), fov = 38, hand = 0 },
			{ t = 0.22, pos = hand + S(-3.5, -1.3, -5.8), look = hand + S(0.6, -1.2, 0), fov = 35, ease = "out" },
			-- high on the side, the ground filling the frame behind the arc and the landing
			{
				t = 0.22,
				cut = true,
				pos = mid + S(d * 0.7 + 10, 10, d * 0.25 + 3),
				look = mid + V(0, -1.5, 0),
				fov = 62,
				hand = 0.15,
			},
			{
				t = 0.53,
				pos = mid + S(d * 0.66 + 9.4, 9.4, d * 0.2 + 2.5),
				look = mid:Lerp(target, 0.55) + V(0, -0.5, 0),
				fov = 62,
				ease = "linear",
			},
			{
				t = 1.18,
				pos = mid + S(d * 0.62 + 8.8, 9, d * 0.15 + 2),
				look = mid:Lerp(target, 0.7) + V(0, 0, 0),
				fov = 60,
				ease = "linear",
			},
			{ t = 1.58, pos = V(2, 5.5, 11), look = V(0, 3, -12), fov = 70, ease = "settle" },
		},
		kicks = {
			{ t = 0.0, fov = -5, weight = 0.7 }, -- the zoom punch on the sun leaving the staff
			{ t = 0.22, push = V(0, 0, 0.6), fov = 4, weight = 0.6 }, -- the wide arrives moving, not parked
		},
	}, model, stage)
end

-- Meteor Barrage, from the Release marker (clip: Release 0.288, Hit 0.5; the first stone lands 0.9 after Hit, then
-- one every 0.35: scene 1.11, 1.46, 1.81, 2.16, 2.51)
--   0.00  low behind her, looking up at the rift opening 18 studs over the target, wide lens
--   0.95  the camera tilts and drops with the first stone, landing on the impact field at 1.11
--   2.00  the blend home; the last two stones land on the game camera (kicked by the recipe)
function InfernoCine.meteors(model: Model, aim: Vector3)
	if not InfernoCine.allowed(model) then
		return nil
	end
	local stage, d = stageFor(model, aim)
	local field = V(0, 0.5, -d)
	local rift = V(0, 18, -d)
	return playMove({
		name = "fm_meteors",
		kind = "move",
		length = 2.0,
		blendOut = 0.3,
		camera = {
			{ t = 0, cut = true, pos = V(3.4, 1.2, 7.5), look = rift, fov = 66, hand = 0.2 },
			{ t = 0.95, pos = V(3.6, 1.6, 6.8), look = rift:Lerp(field, 0.15), fov = 62, ease = "linear" },
			{ t = 1.15, pos = V(4.2, 5.5, 8), look = field:Lerp(rift, 0.2), fov = 58, ease = "out" },
			{ t = 2.0, pos = V(2.4, 5.6, 10.5), look = V(0, 3, -12), fov = 70, ease = "settle" },
		},
		kicks = {
			{ t = 0.0, fov = -4, weight = 0.6 },
		},
	}, model, stage)
end

-- Inferno Tsunami V4, from the Hit marker (the crest forms at the scrape, its lip runs the path in `travel` s on the
-- server's clock, then breaks). A short side beat the ability never depends on (cinematics off = kicks only): one
-- continuous move, no cut, no shake, no zoom punch, the player keeps control.
--   0.00  over her shoulder, where the game camera is
--   0.35  swung out to three-quarter side (14 studs off the path, behind her), the curl in profile as it throws its lip
--   travel  wide of the lip at the break (17 studs off), the crash framed whole
--   +0.10  hand back over a 0.35 s blend
function InfernoCine.tsunami(model: Model, aim: Vector3, travel: number, len: number)
	if not InfernoCine.allowed(model) then
		return nil
	end
	local stage = stageFor(model, aim)
	-- the open side, as Solar does: the side whose arc has air wins (a stall or a wall can stand where a fixed side
	-- would put the lens)
	local side = 1
	do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model }
		local function clearance(sx: number): number
			local from = stage:PointToWorldSpace(V(0, 4, -len * 0.45))
			local to = stage:PointToWorldSpace(V(sx * 17, 7, -len * 0.3))
			local hit = workspace:Raycast(from, to - from, params)
			return if hit then (hit.Position - from).Magnitude else (to - from).Magnitude + 1
		end
		if clearance(-1) > clearance(1) then
			side = -1
		end
	end
	local function S(x: number, y: number, z: number): Vector3
		return V(side * x, y, z)
	end
	local endT = travel + 0.1
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local fx = workspace:FindFirstChild("MageInfernoFx")
	params.FilterDescendantsInstances = if fx then { model, fx } else { model }
	-- a lens never stands inside a stall or a wall, and never gets pulled into the wave (the 12-12 film: a lens
	-- clamped toward its look point ended inside the barrel). The side swing is used only when every one of its
	-- lens spots has a clear line to what it looks at; with neither side clear the camera stays behind her and
	-- rises (three-quarter from behind and above, the curl seen over her shoulder).
	local function blocked(pos: Vector3, look: Vector3): boolean
		local a = stage:PointToWorldSpace(look)
		local b = stage:PointToWorldSpace(pos)
		return workspace:Raycast(a, b - a, params) ~= nil
	end
	-- V4 (12-12): one continuous move, no cut away from the player's view. It starts where the game camera sits
	-- (over her shoulder), swings out to a three-quarter side spot while the crest forms, rides beside the lip to
	-- the break and hands back. 0.9 s of scene (10 % of the 9 s cooldown) plus a 0.35 s blend; fov stays 62-70
	-- (no zoom punch), the lens stays 14+ studs off the path, clear of the flames, the player keeps control.
	local function plan(sx: number)
		local function P(x: number, y: number, z: number): Vector3
			return V(sx * x, y, z)
		end
		return {
			{ 0.35, P(14, 7.5, 6), V(0, 4, -len * 0.4), 66, "inout" },
			{ travel, P(17, 8, -2), V(0, 3, -len * 0.8), 64, "linear" },
			{ endT, P(17, 8.1, -2.5), V(0, 3, -len * 0.9), 64, "out" },
		}
	end
	local function ok(keys): boolean
		for _, k in keys do
			if blocked(k[2], k[3]) then
				return false
			end
		end
		return true
	end
	local mid = nil
	for _, sx in { side, -side } do
		local keys = plan(sx)
		if ok(keys) then
			mid = keys
			side = sx
			break
		end
	end
	if mid == nil then
		-- no clear side: stay behind her and rise, the curl seen over her shoulder
		mid = {
			{ 0.35, S(3, 10, 15), V(0, 3, -len * 0.4), 68, "inout" },
			{ travel, S(3.5, 12, 12), V(0, 2.5, -len * 0.8), 66, "linear" },
			{ endT, S(3.5, 12.1, 11.6), V(0, 2, -len), 66, "out" },
		}
	end
	local camera = { { t = 0, cut = true, pos = S(3, 7, 15), look = V(0, 3.5, -10), fov = 70, hand = 0.2 } }
	for _, k in mid do
		table.insert(camera, { t = k[1], pos = k[2], look = k[3], fov = k[4], ease = k[5] })
	end
	return playMove({
		name = "fm_tsunami",
		kind = "move",
		length = endT,
		blendOut = 0.35,
		camera = camera,
		kicks = {
			{ t = 0.0, push = V(0, 0, 0.3), weight = 0.35 },
			{ t = travel, push = S(0.35, -0.2, 0), weight = 0.5 },
		},
	}, model, stage)
end

-- only the caster's own camera turns; a hidden-bodies layer pass (the kit's Layer attribute) or a player who turned
-- the camera moments off ("FireMageCineOff") gets kicks only
function InfernoCine.allowed(model: Model): boolean
	local player = Players.LocalPlayer
	if player and player:GetAttribute("FireMageCineOff") then
		return false
	end
	local owner = Players:GetPlayerFromCharacter(model)
	if owner and owner ~= player then
		return false
	end
	return true
end

return InfernoCine
