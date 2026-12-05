--!strict
-- The Assassin's Dagger C hold, as the sample draws it (DaggerCConfig.Hold; assassin.js placeWeapons +
-- engine.js placeWeapon @1ccd946d). Client only, every client, purely visual; nothing is sent.
-- Every frame, for each rigged hero carrying the daggers: blade (+Y) = the forearm (LowerArm -> Hand
-- bone, animated) bent toward the hero's forward by the bend; +Z = -up made square to the blade;
-- +X = Y x Z; the grip PastHand along the forearm past the hand. The server's grip proxy rides the hand
-- Bone through its RigidConstraint (proxy * BoneGrip = the Bone), so re-posing = rewriting BoneGrip.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AssassinFXConfig = require(ReplicatedStorage.Shared.Config.AssassinFXConfig)
local DaggerCConfig = require(ReplicatedStorage.Shared.Config.DaggerCConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)

local Hold = DaggerCConfig.Hold

local DaggerHold = {}

type Side = { hand: string, lower: string, weapon: string, key: "R" | "L" }
local SIDES: { Side } = {
	{ hand = "RightHand", lower = "RightLowerArm", weapon = DaggerCConfig.RightName, key = "R" },
	{ hand = "LeftHand", lower = "LeftLowerArm", weapon = DaggerCConfig.LeftName, key = "L" },
}

type Grip = { grip: Attachment, hand: Bone, lower: Bone, key: "R" | "L", bend: number }
type Hero = { grips: { Grip }?, move: string?, moveUntil: number, nextLook: number }
local heroes: { [Model]: Hero } = {}

local function findBone(visual: Instance, name: string): Bone?
	for _, item in visual:GetDescendants() do -- Bones only (same-named Attachments exist)
		if item:IsA("Bone") and item.Name == name then
			return item
		end
	end
	return nil
end

-- The character's two dagger grips, or nil while it has no rigged visual / proxies yet.
local function resolve(character: Model, hero: Hero): { Grip }?
	local grips = hero.grips
	if grips then
		local ok = true
		for _, g in grips do
			if not (g.grip.Parent and g.hand.Parent and g.lower.Parent) then
				ok = false
			end
		end
		if ok then
			return grips
		end
		hero.grips = nil
	end
	if os.clock() < hero.nextLook then
		return nil -- (not a dagger hero yet: look again in a second, not every frame)
	end
	hero.nextLook = os.clock() + 1
	if not character:FindFirstChild(`GripProxy_RightHand_{DaggerCConfig.RightName}`) then
		return nil
	end
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not visual or visual:GetAttribute(ModelSwapConfig.RiggedAttribute) ~= true then
		return nil
	end
	local found: { Grip } = {}
	for _, side in SIDES do
		local proxy = character:FindFirstChild(`GripProxy_{side.hand}_{side.weapon}`)
		local grip = if proxy then proxy:FindFirstChild("BoneGrip") else nil
		local hand = findBone(visual, side.hand)
		local lower = findBone(visual, side.lower)
		if grip and grip:IsA("Attachment") and hand and lower then
			table.insert(found, { grip = grip, hand = hand, lower = lower, key = side.key, bend = Hold.Idle[side.key] })
		end
	end
	if #found == 0 then
		return nil
	end
	hero.grips = found
	return found
end

local function wanted(hero: Hero, key: "R" | "L"): number
	if hero.move and os.clock() < hero.moveUntil then
		local move = Hold.Moves[hero.move]
		if move then
			return move[key]
		end
	end
	return Hold.Idle[key]
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	for character, hero in heroes do
		if not character.Parent then
			heroes[character] = nil
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end
		if camera and (root.Position - camera.CFrame.Position).Magnitude > Hold.MaxDistance then
			continue
		end
		local grips = resolve(character, hero)
		if not grips then
			continue
		end
		local forward = root.CFrame.LookVector
		local up = root.CFrame.UpVector
		local rate = if Hold.BlendSeconds > 0 then dt / Hold.BlendSeconds else 1
		for _, g in grips do
			local target = wanted(hero, g.key)
			g.bend += (target - g.bend) * math.clamp(rate, 0, 1)
			local handCf = g.hand.TransformedWorldCFrame
			local hp = handCf.Position
			local along = hp - g.lower.TransformedWorldCFrame.Position
			if along.Magnitude < 1e-3 then
				continue
			end
			local fa = along.Unit
			local perp = forward - fa * forward:Dot(fa)
			if perp.Magnitude < 1e-2 then
				perp = up
			end
			perp = perp.Unit
			local y = (fa * math.cos(g.bend) + perp * math.sin(g.bend)).Unit
			local z = -up - y * (-up):Dot(y)
			if z.Magnitude < 1e-3 then
				z = Vector3.zAxis
			end
			z = z.Unit
			local x = y:Cross(z)
			local proxyCf = CFrame.fromMatrix(hp + fa * Hold.PastHand, x, y, z)
			g.grip.CFrame = proxyCf:Inverse() * handCf -- proxy * BoneGrip = the Bone
		end
	end
end

local function watch(character: Model)
	if heroes[character] == nil then
		heroes[character] = { grips = nil, move = nil, moveUntil = 0, nextLook = 0 }
	end
end

function DaggerHold.start()
	if not (DaggerCConfig.Enabled and Hold.Enabled) or ModelSwapConfig.RiggedGrip ~= "Constraint" then
		return -- the daggers off, or the grip is not a BoneGrip constraint: the server's weld stays
	end
	-- every hero is watched; only one carrying the daggers' grip proxies is re-posed
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(watch)
		if player.Character then
			watch(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "AttackStarted" or type(payload) ~= "table" then
			return
		end
		local attacker = payload.attacker
		local hero = if typeof(attacker) == "Instance" and attacker:IsA("Model") then heroes[attacker] else nil
		local move = if hero and type(payload.actionId) == "string"
			then AssassinFXConfig.Moves[payload.actionId]
			else nil
		if hero and move then
			hero.move = move
			hero.moveUntil = os.clock() + Hold.MoveSeconds
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return DaggerHold
