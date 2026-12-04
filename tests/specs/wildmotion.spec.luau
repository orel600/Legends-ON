--!nocheck
-- WildMotion (Secre 5): the code motion of the free CC0 wild rigs. Reads the REAL skeletons from
-- models/Creatures.rbxm and checks the bone maths the way Roblox applies it (parent * rest * Transform):
-- every bone lands where the motion meant, a neutral pose changes nothing, planted feet stay put on
-- the ground while the body moves on, and nothing turns NaN in any motion.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local CFrame = roblox.CFrame
local Vector3 = roblox.Vector3

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect
	local WildMotion = T.require("src/shared/WildMotion")
	local Cfg = T.require("src/shared/Config/WildMotionConfig")

	local MODELS = { Thornfang = "Wolf", BogToad = "Toad", RotCrawler = "Blob", RotSprout = "Blob", Swooper = "Bird" }

	-- name -> { rig, restCF = { [bone] = CFrame } } (template frame = model frame: front -Z)
	local rigs = {}
	local okFile, tree = pcall(function()
		return roblox.deserializeModel(fs.readFile("models/Creatures.rbxm"))
	end)
	if okFile then
		for _, top in tree do
			for _, model in top:GetChildren() do
				if MODELS[model.Name] then
					-- Meshy rigs keep their bones under "RootPart"; the Swooper (FBX import) under its one mesh
					local root = model:FindFirstChild("RootPart")
					if not root then
						for _, part in model:GetDescendants() do
							if part:IsA("BasePart") and part:FindFirstChildWhichIsA("Bone") then
								root = part
								break
							end
						end
					end
					local all, names, restCF = {}, {}, {}
					local function walk(parent, parentCF, parentName)
						for _, bone in parent:GetChildren() do
							if bone.ClassName == "Bone" then
								local world = parentCF * bone.CFrame
								restCF[bone.Name] = world
								table.insert(all, {
									name = bone.Name,
									parent = parentName,
									rot = world.Rotation,
									pos = world.Position,
								})
								names[bone.Name] = true
								walk(bone, world, bone.Name)
							end
						end
					end
					walk(root, root.CFrame, nil)
					local kind = WildMotion.kindOf(names)
					rigs[model.Name] = { kind = kind, rig = kind and WildMotion.build(kind, all), restCF = restCF }
				end
			end
		end
	end

	-- Where Roblox would put every bone with these transforms.
	local function apply(entry, transforms)
		local world = {}
		for _, bone in entry.rig.bones do
			local parentWorld = if bone.parent then world[bone.parent] else CFrame.new()
			local parentRest = if bone.parent then entry.restCF[bone.parent] else CFrame.new()
			local localRest = parentRest:Inverse() * entry.restCF[bone.name]
			world[bone.name] = parentWorld * localRest * (transforms[bone.name] or CFrame.new())
		end
		return world
	end

	local function state(overrides)
		local s = {
			t = 3.7,
			phase = 0,
			speed = 0,
			moving = 0,
			turn = 0,
			lag = 0,
			side = 1,
			beat = 0.25,
		}
		for key, value in overrides or {} do
			s[key] = value
		end
		return s
	end

	local function finite(cf)
		for _, n in { cf:GetComponents() } do
			if n ~= n or math.abs(n) == math.huge then
				return false
			end
		end
		return true
	end

	describe("wild motion rigs", function()
		it("the four CC0 skeletons are found and recognised", function()
			expect(okFile).toBe(true)
			for name, kind in MODELS do
				expect(rigs[name] ~= nil and rigs[name].kind).toBe(kind)
				expect(rigs[name].rig ~= nil).toBe(true)
			end
		end)

		it("a neutral pose leaves every bone exactly at rest", function()
			for _, entry in rigs do
				local pose = { rot = {}, move = {}, feet = {}, about = {}, whole = CFrame.new() }
				local transforms = WildMotion.solve(entry.rig, pose)
				for _, cf in transforms do
					expect(cf.Position.Magnitude < 1e-3).toBe(true)
					expect(cf.LookVector:Dot(Vector3.new(0, 0, -1)) > 0.99999).toBe(true)
					expect(cf.UpVector:Dot(Vector3.new(0, 1, 0)) > 0.99999).toBe(true)
				end
			end
		end)

		it("Roblox's bone chain lands every bone where the motion meant (all motions)", function()
			local worst = 0
			for _, entry in rigs do
				for _, s in
					{
						state({ moving = 1, speed = 1.5, phase = 0.3 }),
						state({ moving = 1, speed = 9, phase = 0.7, turn = 150, lag = -25 }),
						state({ attack = 0.6 }),
						state({ flinch = 0.15 }),
						state({ roar = 0.5 }),
						state({ death = 0.5 }),
						state({ death = 1, side = -1 }),
					}
				do
					local transforms, posOf = WildMotion.solve(entry.rig, WildMotion.pose(entry.rig, s))
					local world = apply(entry, transforms)
					for name, cf in world do
						expect(finite(cf)).toBe(true)
						worst = math.max(worst, (cf.Position - posOf[name]).Magnitude)
					end
				end
			end
			expect(worst < 1e-3).toBe(true)
		end)

		it("planted feet do not slide: they move back exactly as far as the body moves on", function()
			for _, name in { "Thornfang", "BogToad" } do
				local entry = rigs[name]
				local rig = entry.rig
				local c = WildMotion.config(rig.kind)
				local speed = 1.5
				local stride = WildMotion.stride(c, speed)
				local dt = 0.01
				local dPhase = dt * speed / stride
				local checked = 0
				for i = 0, 99 do
					local p0 = i / 100
					local _, posA =
						WildMotion.solve(rig, WildMotion.pose(rig, state({ moving = 1, speed = speed, phase = p0 })))
					local _, posB = WildMotion.solve(
						rig,
						WildMotion.pose(rig, state({ moving = 1, speed = speed, phase = p0 + dPhase }))
					)
					for _, leg in rig.legs do
						local restY = rig.byName[leg.foot].pos.Y
						local onGround = math.abs(posA[leg.foot].Y - restY) < 1e-4
							and math.abs(posB[leg.foot].Y - restY) < 1e-4
						if onGround and not (name == "BogToad" and not leg.front) then
							-- body moves forward speed * dt * unit (-Z), so the foot must move +Z by that much
							local moved = (posB[leg.foot] - posA[leg.foot]).Z
							local expected = speed * dt * rig.unit
							local planted = math.abs(moved - expected) < expected * 0.05 + 1e-4
							if not planted then
								T.fail(`{name} {leg.foot} slides at phase {p0}: moved {moved}, body {expected}`)
							end
							checked += 1
						end
					end
				end
				expect(checked > 40).toBe(true)
			end
		end)

		it("attacks land the blow with the server's windup", function()
			for kind, hitAt in Cfg.HitAt do
				local windup = 0.45
				local total = WildMotion.attackSeconds(kind, windup)
				expect(math.abs(total * hitAt - windup) < 1e-6 or total == Cfg.AttackMinSeconds).toBe(true)
			end
		end)
	end)
end
