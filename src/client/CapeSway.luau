--!strict
-- Legend-set capes (thread "Luck 5"): every cape hangs from a hinge Weld (GearWorn, tag
-- GearConfig.CapeTag). This leans it back as its hero moves, plus a gentle idle sway, so it never
-- cuts through the legs on a stride and reads as cloth. Local look only (each client sways all
-- capes it sees); the server never moves them. Far capes stop (GearConfig.Cape.MaxDistance).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)

local CapeSway = {}

type State = { weld: Weld, rest: CFrame, root: BasePart?, tilt: number, phase: number }

local states: { [Weld]: State } = {}

local function rootOf(weld: Weld): BasePart?
	local node: Instance? = weld.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			local root = node:FindFirstChild("HumanoidRootPart")
			return if root and root:IsA("BasePart") then root else nil
		end
		node = node.Parent
	end
	return nil
end

local function add(instance: Instance)
	if not instance:IsA("Weld") then
		return
	end
	local rest = instance:GetAttribute("RestC0")
	states[instance] = {
		weld = instance,
		rest = if typeof(rest) == "CFrame" then rest else instance.C0,
		root = rootOf(instance),
		tilt = GearConfig.Cape.RestTilt,
		phase = math.random() * math.pi * 2,
	}
end

function CapeSway.start()
	local look = GearConfig.Cape
	CollectionService:GetInstanceAddedSignal(GearConfig.CapeTag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(GearConfig.CapeTag):Connect(function(instance: Instance)
		states[instance :: Weld] = nil
	end)
	for _, instance in CollectionService:GetTagged(GearConfig.CapeTag) do
		add(instance)
	end
	local clock = 0
	RunService.PreSimulation:Connect(function(dt: number)
		clock += dt
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local follow = math.min(1, dt * look.Smooth)
		for weld, state in states do
			if not weld.Parent then
				states[weld] = nil
				continue
			end
			local root = state.root or rootOf(weld)
			state.root = root
			if not root or (root.Position - eye).Magnitude > look.MaxDistance then
				continue
			end
			-- forward speed only: walking backwards does not throw the cape forward
			local v = root.AssemblyLinearVelocity
			local flat = Vector3.new(v.X, 0, v.Z)
			local speed = math.max(0, flat:Dot(root.CFrame.LookVector))
			local target = look.RestTilt + look.RunTilt * math.min(1, speed / look.RunSpeed)
			state.tilt += (target - state.tilt) * follow
			local sway = math.sin(clock * look.SwaySpeed + state.phase) * look.SwayDegrees
			-- negative X turn swings the hanging cape out BEHIND the hero (+Z)
			weld.C0 = state.rest * CFrame.Angles(math.rad(-(state.tilt + sway)), 0, 0)
		end
	end)
end

return CapeSway
