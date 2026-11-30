--!strict
-- Pets (client, cosmetic): moves every pet model in workspace.Pets next to its owner each frame:
-- smooth catch-up to a spot behind-right of the owner, turning to face where it goes, hopping while
-- it moves and a gentle bob when standing. The server only creates the model (PetService);
-- nothing here is sent back. Numbers in PetConfig.Follow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local UiKit = require(script.Parent.UiKit)

local F = PetConfig.Follow

type State = { pos: Vector3, yaw: number, phase: number, ground: number }

local PetFollow = {}

local states: { [Model]: State } = {}

local function ownerRoot(model: Model): (BasePart?, Humanoid?)
	local ownerId = model:GetAttribute("OwnerId")
	local owner = if type(ownerId) == "number" then Players:GetPlayerByUserId(ownerId) else nil
	local character = owner and owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root, humanoid
end

-- The ground under the owner: root centre minus hip height and half the root.
local function groundY(root: BasePart, humanoid: Humanoid?): number
	local hip = if humanoid then humanoid.HipHeight else 2
	return root.Position.Y - hip - root.Size.Y / 2
end

local function step(dt: number)
	local folder = workspace:FindFirstChild("Pets")
	if not folder then
		return
	end
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero
	local draw = if UiKit.isTouch() then F.PhoneDrawDistance else F.DrawDistance
	local follow = 1 - math.exp(-F.Smoothing * dt)
	local turn = 1 - math.exp(-F.TurnSmoothing * dt)
	local now = os.clock()

	for _, child in folder:GetChildren() do
		if not child:IsA("Model") then
			continue
		end
		local model = child :: Model
		local root, humanoid = ownerRoot(model)
		if not root then
			continue
		end
		if (root.Position - camPos).Magnitude > draw then
			states[model] = nil -- snaps back in when it comes near again
			continue
		end
		local ground = groundY(root, humanoid)
		local target = (root.CFrame * CFrame.new(F.Offset)).Position
		target = Vector3.new(target.X, ground, target.Z)

		local s = states[model]
		if not s or (s.pos - target).Magnitude > F.SnapDistance then
			s = { pos = target, yaw = select(2, root.CFrame:ToOrientation()), phase = 0, ground = ground }
			states[model] = s
		end
		local state = s :: State
		local before = state.pos
		state.pos = before:Lerp(target, follow)
		state.ground += (ground - state.ground) * follow
		local moved = Vector3.new(state.pos.X - before.X, 0, state.pos.Z - before.Z)
		local speed = moved.Magnitude / math.max(dt, 1e-3)

		-- Face where it walks; when standing, face the same way as the owner.
		local wantYaw: number
		if speed > F.MovingSpeed then
			wantYaw = math.atan2(-moved.X, -moved.Z)
			state.phase += dt * F.HopSpeed
		else
			wantYaw = select(2, root.CFrame:ToOrientation())
			state.phase = 0
		end
		local diff = (wantYaw - state.yaw + math.pi) % (2 * math.pi) - math.pi
		state.yaw += diff * turn

		local lift: number
		if state.phase > 0 then
			lift = math.abs(math.sin(state.phase)) * F.HopHeight
		else
			lift = (math.sin(now * F.IdleBobSpeed) + 1) * 0.5 * F.IdleBob
		end
		local hover = model:GetAttribute("Hover")
		local y = state.ground + lift + (if type(hover) == "number" then hover else 0)
		model:PivotTo(CFrame.new(state.pos.X, y, state.pos.Z) * CFrame.Angles(0, state.yaw, 0))
	end
end

function PetFollow.start()
	RunService.RenderStepped:Connect(step)
	-- Forget pets that are gone.
	task.spawn(function()
		while true do
			task.wait(5)
			for model in states do
				if not model.Parent then
					states[model] = nil
				end
			end
		end
	end)
end

return PetFollow
