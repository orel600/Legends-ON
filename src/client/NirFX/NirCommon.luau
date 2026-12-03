--!strict
-- Shared pieces of the Nir effects (NirFX and NirMore): where on a model, who cast it, and the three
-- hit looks of the sample page (A: flash + dark star + sparks, B: shell + ring + shards,
-- C: crossed beams). Client only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.NirFxConfig)
local Kit = require(script.Parent.NirKit)
local HitFeedback = require(script.Parent.Parent.HitFeedback)

local NirCommon = {}

local clamp, lerp, eo = Kit.clamp, Kit.lerp, Kit.eo
local localPlayer = Players.LocalPlayer
local SHARD = Color3.fromHex("b0001a") -- the sample's shards: dark, glowing red (every palette)
NirCommon.SHARD = SHARD

-- ===================================================================== small helpers

function NirCommon.rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

function NirCommon.chestOf(model: Model): Vector3
	local root = NirCommon.rootOf(model)
	return if root then root.Position + Vector3.yAxis * 0.5 else model:GetPivot().Position
end

function NirCommon.topOf(model: Model): Vector3
	local cf, size = model:GetBoundingBox()
	return cf.Position + Vector3.yAxis * (size.Y / 2)
end

function NirCommon.feetOf(model: Model): Vector3
	local cf, size = model:GetBoundingBox()
	return cf.Position - Vector3.yAxis * (size.Y / 2)
end

function NirCommon.isModel(x: any): boolean
	return typeof(x) == "Instance" and x:IsA("Model")
end

function NirCommon.mine(character: any): boolean
	return character ~= nil and character == localPlayer.Character
end

function NirCommon.heroClass(character: Model): string?
	local player = Players:GetPlayerFromCharacter(character)
	local class = if player then player:GetAttribute("Class") else nil
	return if type(class) == "string" then class else nil
end

function NirCommon.cameraFacing(at: Vector3): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position - at else Vector3.zAxis
end

-- A point on the target's skin facing `from` (the sample draws the hit in front of the monster).
function NirCommon.impactPoint(target: Model, from: Vector3?, out: number): Vector3
	local chest = NirCommon.chestOf(target)
	if not from then
		return chest
	end
	local toward = from - chest
	local flat = Vector3.new(toward.X, 0, toward.Z)
	return if flat.Magnitude > 0.1 then chest + flat.Unit * out else chest
end

function NirCommon.shake(strength: number)
	if strength > 0.05 then
		HitFeedback.shake("Hit", strength)
	end
end

-- ===================================================================== the shared hits (A / B / C)

-- A: a flash (flipbook), a dark star behind, sparks; a light pulse.
function NirCommon.hitA(at: Vector3, pl: Cfg.Palette, seed: number, pw: number, own: boolean)
	local scope = Kit.scope()
	Kit.burst(
		scope,
		at,
		{ tex = "Flash", n = 1, speed = 0, life = 0.26, s0 = 1.6 * pw, s1 = 3.2 * pw, col = pl.Core, a = 0.9 }
	)
	Kit.burst(scope, at, {
		tex = "Smoke",
		n = 1,
		speed = 0,
		life = 0.3,
		s0 = 2.6 * pw,
		s1 = 3.6 * pw,
		col = pl.Dark,
		a = 0.55,
		additive = false,
	})
	Kit.burst(scope, at, {
		tex = "Ember",
		n = math.round(14 * pw),
		speed = 9,
		drag = 2,
		grav = -8,
		life = 0.5,
		s0 = 0.3,
		s1 = 0.06,
		col = pl.Hot,
		col2 = pl.Main,
		a = 1.4,
		stretch = 2.6,
		flipbook = false,
	})
	local light = Kit.light(scope)
	Kit.run(scope, 1.2, function(age: number)
		light:set(at, pl.Main, pw * math.exp(-age * 9))
		return nil
	end)
	if own then
		NirCommon.shake(0.5 * pw)
	end
	local _ = seed -- the sample's seed (A has no random layout of its own here)
end

-- B: a shell swelling and fading, a ring facing you, dark shards.
function NirCommon.hitB(at: Vector3, pl: Cfg.Palette, seed: number, pw: number, own: boolean)
	local scope = Kit.scope()
	local shell = Kit.shell(scope)
	local ring = Kit.ring(scope)
	local light = Kit.light(scope)
	Kit.throw(at, {
		n = math.round(6 * pw),
		seed = seed,
		speed = 6,
		size = 0.55 * 0.5,
		life = 0.55,
		color = SHARD,
		material = Enum.Material.Neon,
	})
	Kit.run(scope, 1.2, function(age: number)
		local k = clamp(age / 0.32)
		if k < 1 then
			shell:set(at, lerp(0.3, 1.5 * pw, eo(k)), pl.Main, 0.7 * (1 - k))
			ring:set(at, lerp(0.2, 2.2 * pw, eo(k)), pl.Core, 1.4 * (1 - k), 0.12, NirCommon.cameraFacing(at))
		else
			shell:set(at, 0, pl.Main, 0)
			ring:set(at, 0, pl.Core, 0, 0.12)
		end
		light:set(at, pl.Main, pw * math.exp(-age * 9))
		return nil
	end)
	if own then
		NirCommon.shake(0.5 * pw)
	end
end

-- C: three crossed beams of light snapping out and thinning.
function NirCommon.hitC(at: Vector3, pl: Cfg.Palette, seed: number, pw: number, own: boolean)
	local scope = Kit.scope()
	local r = Kit.rng(seed)
	local lines, dirs = {}, {}
	for i = 1, 3 do
		local a = r() * math.pi
		lines[i] = Kit.line(scope)
		dirs[i] = Vector3.new(math.cos(a) * 0.3, math.sin(a), math.cos(a)).Unit
	end
	local light = Kit.light(scope)
	Kit.run(scope, 1.2, function(age: number)
		local k = clamp(age / 0.3)
		for i = 1, 3 do
			local d = dirs[i] * lerp(0.6, 2.4 * pw, eo(k))
			lines[i]:set(at - d, at + d, lerp(0.9, 0.2, k) * pw, if i > 1 then pl.Main else pl.Core, 1.6 * (1 - k))
		end
		light:set(at, pl.Main, pw * math.exp(-age * 9))
		return nil
	end)
	if own then
		NirCommon.shake(0.5 * pw)
	end
end

return NirCommon
