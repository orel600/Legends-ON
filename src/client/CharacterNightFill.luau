--!strict
-- Night readability for DARK player characters (ARI: at night the tank body measured exactly as dark
-- as the floor). Client only, on every client, for every player's swapped visual of a listed kit.
-- Mode "Light" (default): a soft PointLight on the upper torso; no Highlight used.
-- Mode "Highlight": a soft fill Highlight on the visual (OutlineTransparency 1, Occluded). Roblox
--   draws at most 31 Highlights; creature rims (up to 20) plus hit flashes can already reach that in
--   a full wave, which is why Light is the default. In this mode the hit flash recolours this fill
--   instead of adding its own Highlight (CombatFeedback), so they never stack.
-- Data: ArenaConfig.Readability.CharacterNightFill, behind ArenaConfig.NightReadability (per stage).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.ArenaConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local Settings = ArenaConfig.Readability.CharacterNightFill
local FILL_NAME = "NightFill"

local CharacterNightFill = {}

local function clear(character: Model)
	for _, descendant in character:GetDescendants() do
		if descendant.Name == FILL_NAME and (descendant:IsA("Highlight") or descendant:IsA("PointLight")) then
			descendant:Destroy()
		end
	end
end

local function apply(character: Model)
	clear(character)
	local kit = character:GetAttribute("Kit")
	local look = if type(kit) == "string" then Settings.Kits[kit] else nil
	local visual = character:FindFirstChild(ModelSwapConfig.VisualName)
	if not look or not visual or not visual:IsA("Model") then
		return -- not a dark kit, or no swapped visual (the default avatar is lit normally)
	end
	if Settings.Mode == "Highlight" then
		local highlight = Instance.new("Highlight")
		highlight.Name = FILL_NAME
		highlight.FillColor = Settings.FillColor
		highlight.FillTransparency = look.FillTransparency
		highlight.OutlineTransparency = 1
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Adornee = visual
		highlight.Parent = visual
	else
		local holder = character:FindFirstChild("UpperTorso")
			or character:FindFirstChild("Torso")
			or visual.PrimaryPart
			or visual:FindFirstChildWhichIsA("BasePart", true)
		if not holder or not holder:IsA("BasePart") then
			return
		end
		local light = Instance.new("PointLight")
		light.Name = FILL_NAME
		light.Color = Settings.Light.Color
		light.Brightness = Settings.Light.Brightness
		light.Range = Settings.Light.Range
		light.Shadows = false
		light.Parent = holder
	end
end

local function watch(character: Model)
	apply(character)
	character:GetAttributeChangedSignal("Kit"):Connect(function()
		apply(character)
	end)
	-- The swapped visual is added by the server a moment after spawn (or on a kit change).
	character.ChildAdded:Connect(function(child: Instance)
		if child.Name == ModelSwapConfig.VisualName then
			apply(character)
		end
	end)
end

local function watchPlayer(player: Player)
	if player.Character then
		watch(player.Character)
	end
	player.CharacterAdded:Connect(watch)
end

function CharacterNightFill.start()
	if not ArenaConfig.NightReadability then
		return
	end
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
end

return CharacterNightFill
