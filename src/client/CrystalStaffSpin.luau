--!strict
-- The Crystal Staff's idle motion, as the design shows it: the floating crystal bobs and slowly
-- turns, five shards orbit it. Client only, every client, purely visual (it moves the staff's own
-- "CrystalFloat" / "ShardOrbit" Motor6D C0s locally; nothing is sent). Not an effect: no particles or
-- lights; VFX Studio effects attach to the staff's VFX_* Attachments later.
-- Data: Shared.Config.CrystalStaffConfig.Spin. Staffs farther than MaxDistance stay still.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CrystalStaffConfig = require(ReplicatedStorage.Shared.Config.CrystalStaffConfig)

local CrystalStaffSpin = {}

local Spin = CrystalStaffConfig.Spin
local rad = math.rad

type Staff = { model: Model, root: BasePart?, float: Motor6D?, shards: { Motor6D }, scale: number }
local staffs: { [Model]: Staff } = {}

local function register(instance: Instance)
	if not instance:IsA("Model") or not instance:IsDescendantOf(workspace) or staffs[instance] then
		return
	end
	local staff: Staff = { model = instance, root = instance.PrimaryPart, float = nil, shards = {}, scale = 1 }
	local scale = instance:GetAttribute("Scale")
	staff.scale = if type(scale) == "number" then scale else 1
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("Motor6D") then
			local joint = descendant:GetAttribute("Joint")
			if joint == "CrystalFloat" then
				staff.float = descendant
			elseif joint == "ShardOrbit" then
				table.insert(staff.shards, descendant)
			end
		end
	end
	staffs[instance] = staff
end

local function step()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local clock = os.clock()
	local s0 = CrystalStaffConfig.CrystalHeight
	local shardDef = CrystalStaffConfig.Shards
	for model, staff in staffs do
		if not model.Parent or not model:IsDescendantOf(workspace) then
			staffs[model] = nil
			continue
		end
		local root = staff.root
		if not root or (root.Position - camera.CFrame.Position).Magnitude > Spin.MaxDistance then
			continue
		end
		local s = staff.scale
		local float = staff.float
		if float then
			float.C0 = CFrame.new(0, (s0 + math.sin(clock * Spin.FloatBobRate) * Spin.FloatBob) * s, 0)
				* CFrame.Angles(0, clock * Spin.CrystalTurnRate, 0)
		end
		for _, weld in staff.shards do
			local i = weld:GetAttribute("Index")
			local n = weld:GetAttribute("Count")
			if type(i) ~= "number" or type(n) ~= "number" then
				continue
			end
			local a = clock * Spin.ShardOrbitRate + (i / n) * math.pi * 2
			-- The whole motion in C0 (C1, the rest offset for VFX Studio's Transform orbit, is cleared
			-- on this client while the fallback runs).
			weld.C1 = CFrame.identity
			weld.C0 = CFrame.new(0, (s0 + math.sin(clock * Spin.ShardBobRate + i * 1.7) * Spin.ShardBob) * s, 0)
				* CFrame.Angles(0, a, 0)
				* CFrame.new(shardDef.Radius * s, 0, 0)
				* CFrame.Angles(rad(18), clock * Spin.ShardSelfTurnRate + i, rad(12))
		end
	end
end

function CrystalStaffSpin.start()
	if not Spin.Enabled then
		return
	end
	for _, instance in CollectionService:GetTagged(CrystalStaffConfig.Tag) do
		register(instance)
	end
	CollectionService:GetInstanceAddedSignal(CrystalStaffConfig.Tag):Connect(function(instance: Instance)
		-- Tagged before its parts stream in: register on the next frame.
		task.defer(register, instance)
	end)
	CollectionService:GetInstanceRemovedSignal(CrystalStaffConfig.Tag):Connect(function(instance: Instance)
		if instance:IsA("Model") then
			staffs[instance] = nil
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return CrystalStaffSpin
