--!strict
-- The hunter's bounties (WildConfig.Hunter / Bounties): a townsperson by the road outside the gate.
-- Tap "Bounty" on him: take the next bounty, see its progress, or get paid when it is done.
-- Progress comes only from WildService's camp-clear event (server side); no remote, no client trust.
-- Saved per player as data.WildBounty = { Index, Progress, Accepted } (created on load if missing).
-- The current bounty is mirrored on the player attribute "Bounty" = "text|progress|goal" (BountyLine).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local TownProps = require(script.Parent.TownProps)
local WildGearService = require(script.Parent.WildGearService)
local WildService = require(script.Parent.WildService)

local Hunter = WildConfig.Hunter
local Bounties = WildConfig.Bounties
local Text = WildConfig.Text

type Saved = { Index: number, Progress: number, Accepted: boolean }

local WildBountyService = {}

local function saved(player: Player): Saved?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local b = data.WildBounty
	if type(b) ~= "table" or type(b.Index) ~= "number" then
		b = { Index = 1, Progress = 0, Accepted = false }
		data.WildBounty = b
	end
	return b :: Saved
end

local function fill(template: string, bounty: WildConfig.Bounty, progress: number): string
	local out = template
	for key, value in
		{
			text = bounty.Text,
			coins = tostring(bounty.Coins),
			progress = tostring(math.min(progress, bounty.Goal)),
			goal = tostring(bounty.Goal),
		}
	do
		out = string.gsub(out, "{" .. key .. "}", value)
	end
	return out
end

local function mirror(player: Player)
	local b = saved(player)
	local bounty = if b then Bounties[b.Index] else nil
	if b and bounty and b.Accepted then
		-- "text|progress|goal" (client BountyLine)
		player:SetAttribute("Bounty", `{bounty.Text}|{math.min(b.Progress, bounty.Goal)}|{bounty.Goal}`)
	else
		player:SetAttribute("Bounty", nil)
	end
end

local function onPrompt(player: Player)
	local b = saved(player)
	if not b then
		return
	end
	local bounty = Bounties[b.Index]
	if not bounty then
		RewardService.notify(player, Text.BountyAllDone)
		return
	end
	if not b.Accepted then
		b.Accepted = true
		b.Progress = 0
		RewardService.notify(player, fill(Text.BountyNew, bounty, 0))
	elseif b.Progress >= bounty.Goal then
		RewardService.addCoins(player, bounty.Coins, "bounty")
		b.Index += 1
		b.Progress = 0
		local nextBounty = Bounties[b.Index]
		b.Accepted = nextBounty ~= nil -- hand out the next one at once: one tap less
		local paid = fill(Text.BountyPaid, bounty, 0)
		local gearName = if bounty.Gear then WildGearService.grant(player, bounty.Gear) else nil
		if gearName then
			paid ..= ".  " .. (string.gsub(Text.GearEarned, "{gear}", gearName))
		end
		RewardService.notify(
			player,
			if nextBounty then `{paid}.  Next: {nextBounty.Text}` else `{paid}.  {Text.BountyAllDone}`
		)
	else
		RewardService.notify(player, fill(Text.BountyProgress, bounty, b.Progress))
	end
	mirror(player)
end

local function onCampCleared(player: Player, campId: string, night: boolean)
	local b = saved(player)
	local bounty = if b then Bounties[b.Index] else nil
	if not b or not bounty or not b.Accepted or bounty.Camp ~= campId or b.Progress >= bounty.Goal then
		return
	end
	if bounty.Night and not night then
		return
	end
	b.Progress += 1
	RewardService.notify(
		player,
		if b.Progress >= bounty.Goal then Text.BountyReady else fill(Text.BountyProgress, bounty, b.Progress)
	)
	mirror(player)
end

local function buildHunter(parent: Instance)
	local cf = TownProps.yawCFrame(Hunter.Position, Hunter.Yaw)
	local m = TownProps.person(parent, Hunter.Name, cf, "Townsfolk", Color3.fromRGB(78, 98, 58), Hunter.Lines, 7)
	-- his post: a bounty board behind him
	local board = TownProps.sign(parent, cf * CFrame.new(0, 4.5, 2.8), "BOUNTIES", 5)
	TownProps.part(
		parent,
		"BoardPost",
		Vector3.new(0.4, 4, 0.4),
		cf * CFrame.new(0, 2, 3.2),
		TownConfig.Palette.WoodDark,
		Enum.Material.Wood
	)
	board:SetAttribute("Label", "Hunter")
	board:SetAttribute("Kind", "Quest")
	CollectionService:AddTag(board, "Landmark")

	-- One button only (Asta 25.11: F clashed with the kits' Basic attack, two prompts crowded phones):
	-- his Talk prompt is replaced by Bounty on the same key; the bounty notice is what he "says".
	for _, child in m:GetDescendants() do
		if child:IsA("ProximityPrompt") and child.Name == "TalkPrompt" then
			child:Destroy()
		end
	end
	CollectionService:RemoveTag(m, "TownTalker")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BountyPrompt"
	prompt.ObjectText = Hunter.Name
	prompt.ActionText = "Bounty"
	prompt.MaxActivationDistance = Hunter.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = m.PrimaryPart
	prompt.Triggered:Connect(onPrompt)
end

function WildBountyService.start()
	local folder = workspace:FindFirstChild(WildConfig.FolderName) or workspace
	buildHunter(folder)
	WildService.onCampCleared(onCampCleared)
	PlayerData.onLoaded(mirror)
	for _, player in Players:GetPlayers() do
		mirror(player)
	end
end

return WildBountyService
