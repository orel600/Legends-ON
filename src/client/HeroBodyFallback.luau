--!strict
-- Safety net for hero bodies (Nir 4.12, live phone: the Mage showed only floating gear, no body).
-- On every client, each character wearing a swapped visual (ModelSwap) gets its visual's MeshParts
-- preloaded. If any of their meshes / textures fails to load on THIS client, the client shows the
-- normal avatar again (the server hid it with Transparency 1; a local Transparency 0 is not
-- replicated) and fades the visual's meshes out, so a player never walks around as floating gear.
-- Purely visual and local: nothing is sent to the server. Each failure is logged once (F9) with
-- the asset id, which is how the cause is found.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local HeroBodyFallback = {}

local checked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Undo the server's hide on this client: body parts and the face back, the visual's meshes gone.
local function showAvatar(character: Model, visual: Model)
	local weapon = character:FindFirstChild("KitWeapon")
	for _, descendant in character:GetDescendants() do
		if descendant:IsDescendantOf(visual) then
			if descendant:IsA("MeshPart") then
				descendant.LocalTransparencyModifier = 1
			end
			continue
		end
		if weapon and descendant:IsDescendantOf(weapon) then
			continue
		end
		local isBodyPart = descendant:IsA("BasePart")
			and descendant.Name ~= "HumanoidRootPart"
			and not string.find(descendant.Name, "Proxy", 1, true) -- grip / worn / mount proxies stay hidden
		if isBodyPart or descendant:IsA("Decal") then
			(descendant :: any).Transparency = 0
		end
	end
end

local function check(character: Model, visual: Model)
	if checked[visual] then
		return
	end
	checked[visual] = true
	local meshes: { Instance } = {}
	for _, descendant in visual:GetDescendants() do
		if descendant:IsA("MeshPart") then
			table.insert(meshes, descendant)
		end
	end
	if #meshes == 0 then
		return
	end
	task.spawn(function()
		local failed: { string } = {}
		pcall(function()
			ContentProvider:PreloadAsync(meshes, function(contentId: string, status: Enum.AssetFetchStatus)
				if status ~= Enum.AssetFetchStatus.Success then
					table.insert(failed, `{contentId} ({status.Name})`)
				end
			end)
		end)
		if #failed == 0 or not visual.Parent then
			return
		end
		warn(`[HeroBodyFallback] {character.Name}'s hero body did not load here: {table.concat(failed, ", ")}`)
		showAvatar(character, visual)
	end)
end

local function watch(character: Model)
	local function look(child: Instance)
		if child.Name == ModelSwapConfig.VisualName and child:IsA("Model") then
			-- let the visual's parts replicate first
			task.delay(1, check, character, child)
		end
	end
	for _, child in character:GetChildren() do
		look(child)
	end
	character.ChildAdded:Connect(look)
end

local function onPlayer(player: Player)
	if player.Character then
		watch(player.Character)
	end
	player.CharacterAdded:Connect(watch)
end

function HeroBodyFallback.start()
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
end

return HeroBodyFallback
