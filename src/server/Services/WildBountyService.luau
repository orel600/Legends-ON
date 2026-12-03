--!strict
-- The hunter's bounties (WildConfig.Hunter / Bounties): a townsperson by the road outside the gate.
-- Tap "Bounty" on him: take the next bounty, see its progress, or get paid when it is done.
-- Camp bounties: progress comes only from WildService's camp-clear event (server side); no remote.
-- Gather bounties (Gather = "Wood"/"Stone"): progress is what you carry (GatherService); tapping him with
-- enough hands it in (taken from your bag) and pays.
-- Saved per player as data.WildBounty = { Id, Index, Progress, Accepted } (created on load if missing).
-- Id (WildConfig.Bounties[].Id, "Done" after the last) is the truth; Index is recomputed from it, so
-- inserting bounties never moves anyone. Old saves without Id map Index via LegacyBountyOrder once.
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
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local GatherService = require(script.Parent.GatherService)
local LevelService = require(script.Parent.LevelService)
local PromptGuard = require(script.Parent.PromptGuard)

local Hunter = WildConfig.Hunter
local Bounties = WildConfig.Bounties
local Text = WildConfig.Text

type Saved = { Id: string, Index: number, Progress: number, Accepted: boolean }

local DONE = "Done"

local function indexOfId(id: string): number
	for index, bounty in Bounties do
		if bounty.Id == id then
			return index
		end
	end
	return #Bounties + 1 -- "Done", or an Id that no longer exists: past the end
end

local function idAt(index: number): string
	local bounty = Bounties[index]
	return if bounty then bounty.Id else DONE
end

local WildBountyService = {}

local function saved(player: Player): Saved?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local b = data.WildBounty
	if type(b) ~= "table" or (type(b.Index) ~= "number" and type(b.Id) ~= "string") then
		b = { Id = idAt(1), Index = 1, Progress = 0, Accepted = false }
		data.WildBounty = b
	end
	if type(b.Id) ~= "string" then
		-- A save from before Ids: its Index counted in the old list.
		local legacy = WildConfig.LegacyBountyOrder
		b.Id = if b.Index >= 1 and b.Index <= #legacy then legacy[b.Index] else DONE
	end
	b.Index = indexOfId(b.Id)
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

-- Progress toward a bounty: camp clears so far, or the gathered item you carry now.
local function progressOf(player: Player, b: Saved, bounty: WildConfig.Bounty): number
	if bounty.Gather then
		return GatherService.count(player, bounty.Gather)
	end
	return b.Progress
end

local function mirror(player: Player)
	local b = saved(player)
	local bounty = if b then Bounties[b.Index] else nil
	if b and bounty and b.Accepted then
		-- "text|progress|goal" (client BountyLine)
		local progress = progressOf(player, b, bounty)
		player:SetAttribute("Bounty", `{bounty.Text}|{math.min(progress, bounty.Goal)}|{bounty.Goal}`)
	else
		player:SetAttribute("Bounty", nil)
	end
end

-- Playtest 3.12: os.clock() of this player's last clear of each camp. The tutorial clears the Biter
-- Den about a minute before Rowan hands out his first bounty, "Clear the Biter Den": a camp bounty
-- taken while that camp is still in its cleared cooldown counts the clear (one clear, once), so a new
-- hero is paid at once instead of being sent back to an empty campfire.
local recentClears: { [Player]: { [string]: number } } = {}

local function useRecentClear(player: Player, bounty: WildConfig.Bounty): boolean
	local clears = recentClears[player]
	local camp = bounty.Camp
	if not clears or not camp or bounty.Night or bounty.Goal > 1 then
		return false
	end
	local at = clears[camp]
	if not at or os.clock() - at >= WildConfig.RespawnSeconds then
		return false
	end
	clears[camp] = nil
	return true
end

local function onPrompt(player: Player)
	local b = saved(player)
	if not b then
		return
	end
	local bounty = Bounties[b.Index]
	if not bounty then
		RewardService.notify(player, Text.BountyAllDone)
		mirror(player) -- clears a stale bounty line
		return
	end
	if not b.Accepted then
		b.Accepted = true
		b.Progress = 0
		if useRecentClear(player, bounty) then
			b.Progress = bounty.Goal -- already done: paid by the branch below, in this same tap
		else
			RewardService.notify(player, fill(Text.BountyNew, bounty, 0))
			mirror(player)
			return
		end
	end
	if
		progressOf(player, b, bounty) >= bounty.Goal
		and (not bounty.Gather or GatherService.take(player, bounty.Gather, bounty.Goal))
	then
		RewardService.addCoins(player, bounty.Coins, "bounty")
		LevelService.reward(player, "Bounty")
		b.Index += 1
		b.Id = idAt(b.Index)
		b.Progress = 0
		local nextBounty = Bounties[b.Index]
		b.Accepted = nextBounty ~= nil -- hand out the next one at once: one tap less
		local paid = fill(Text.BountyPaid, bounty, 0)
		local gearName = if bounty.Gear then WildGearService.grant(player, bounty.Gear) else nil
		if gearName then
			paid ..= ".  " .. (string.gsub(Text.GearEarned, "{gear}", gearName))
		end
		-- #160 run: paid + trophy + next ran to 3 lines over the hero. The next bounty already shows on
		-- the bounty line under the compass, so the notice says only what was paid.
		RewardService.notify(player, if nextBounty then paid else `{paid}.  {Text.BountyAllDone}`)
	else
		RewardService.notify(player, fill(Text.BountyProgress, bounty, progressOf(player, b, bounty)))
	end
	mirror(player)
end

-- A gather bounty follows what you carry: refresh the line and say once when you have enough.
local ready: { [Player]: boolean } = {}
local function onBagChanged(player: Player)
	local b = saved(player)
	local bounty = if b then Bounties[b.Index] else nil
	if not (b and bounty and b.Accepted and bounty.Gather) then
		ready[player] = nil
		return
	end
	mirror(player)
	local enough = progressOf(player, b, bounty) >= bounty.Goal
	if enough and not ready[player] then
		local item = GatherConfig.Items[bounty.Gather]
		local name = if item then string.lower(item.Name) else bounty.Gather
		RewardService.notify(player, (string.gsub(Text.BountyGatherReady, "{item}", name)))
	end
	ready[player] = enough
end

local function onCampCleared(player: Player, campId: string, night: boolean)
	if not night then
		local clears = recentClears[player] or {}
		recentClears[player] = clears
		clears[campId] = os.clock()
	end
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
	prompt.Triggered:Connect(function(player: Player)
		if PromptGuard.allow(player, prompt) then
			onPrompt(player)
		end
	end)
end

function WildBountyService.start()
	-- The trader keeps back what the current gather bounty needs.
	GatherService.onReserve(function(player: Player, item: string): number
		local b = saved(player)
		local bounty = if b then Bounties[b.Index] else nil
		if b and b.Accepted and bounty and bounty.Gather == item then
			return bounty.Goal
		end
		return 0
	end)
	local folder = workspace:FindFirstChild(WildConfig.FolderName) or workspace
	buildHunter(folder)
	WildService.onCampCleared(onCampCleared)
	PlayerData.onLoaded(mirror)
	local function watchBag(player: Player)
		for _, item in GatherConfig.ItemOrder do
			player:GetAttributeChangedSignal(item):Connect(function()
				onBagChanged(player)
			end)
		end
	end
	Players.PlayerAdded:Connect(watchBag)
	Players.PlayerRemoving:Connect(function(player: Player)
		ready[player] = nil
		recentClears[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		watchBag(player)
		mirror(player)
	end
end

return WildBountyService
