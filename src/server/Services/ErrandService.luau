--!strict
-- Town errands (ErrandConfig): shopkeepers in town hand out small favours that send players into
-- the wild lands. Server only; all progress is counted here, never taken from the client.
--   - Each giver's Talk prompt becomes an "ErrandPrompt" (one button, like Hunter Bram).
--   - Kill: HealthService deaths of wild creatures (RunId = WildConfig.RunId) the player finished.
--   - Camp: WildService.onCampCleared.  Gather: what the player carries (GatherService), handed in.
--   - Find: an item model out in the wild with its own prompt; counts only while that errand is active.
--   - Deliver: tap the receiving giver.
-- Saved as data.Errands = { Active, Progress, Done } (created on load if missing, no schema bump).
-- Player attributes for the client (client Errands):
--   Errand        = "line text|progress|goal" (nil = no active errand)
--   ErrandFind    = the Finds key of the active Find errand (nil otherwise)
--   ErrandTurnIn  = giver Id to go back to (or deliver to); ErrandReady = true once it can be handed in
--   ErrandOffers  = comma list of giver Ids with a new errand for you

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ErrandConfig = require(ReplicatedStorage.Shared.Config.ErrandConfig)
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)
local TownClock = require(ReplicatedStorage.Shared.TownClock)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local GatherService = require(script.Parent.GatherService)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local ShopService = require(script.Parent.ShopService)
local TownProps = require(script.Parent.TownProps)
local WildService = require(script.Parent.WildService)
local PromptGuard = require(script.Parent.PromptGuard)

type Errand = ErrandConfig.Errand
type Giver = ErrandConfig.Giver
type Saved = { Active: string, Progress: number, Done: { [string]: boolean } }

local Text = ErrandConfig.Text
local Pal = TownConfig.Palette
local part = TownProps.part
local DECOR: TownProps.PartOpts = { decor = true }

local ErrandService = {}

-- Errand-done listeners (GameAnalytics): called after an errand is paid.
type DoneListener = (player: Player, errandId: string) -> ()
local doneListeners: { DoneListener } = {}

function ErrandService.onDone(listener: DoneListener)
	table.insert(doneListeners, listener)
end

-- Hero XP (LevelService, Asta 2's PR #13): optional, so this works merged before or after it.
local levelModule = script.Parent:FindFirstChild("LevelService")
local LevelService: any = if levelModule and levelModule:IsA("ModuleScript") then require(levelModule) :: any else nil

local giverById: { [string]: Giver } = {}
local giverOfErrand: { [string]: Giver } = {}
for _, giver in ErrandConfig.Givers do
	giverById[giver.Id] = giver
	for _, id in giver.Errands do
		assert(ErrandConfig.Errands[id], `ErrandConfig: giver {giver.Id} lists unknown errand {id}`)
		giverOfErrand[id] = giver
	end
end

local function fill(template: string, values: { [string]: string }): string
	local out = template
	for key, value in values do
		out = string.gsub(out, "{" .. key .. "}", function()
			return value
		end)
	end
	return out
end

local function shortName(giver: Giver): string
	-- "Barkeep Hilda" -> "Hilda"
	return string.match(giver.Name, "(%S+)$") or giver.Name
end

local function saved(player: Player): Saved?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local e = data.Errands
	if type(e) ~= "table" then
		e = { Active = "", Progress = 0, Done = {} }
		data.Errands = e
	end
	if type(e.Active) ~= "string" or (e.Active ~= "" and not ErrandConfig.Errands[e.Active]) then
		e.Active = "" -- an errand that no longer exists
	end
	if type(e.Progress) ~= "number" then
		e.Progress = 0
	end
	if type(e.Done) ~= "table" then
		e.Done = {}
	end
	return e :: Saved
end

-- The giver's next errand for this player (first not done), or nil when their chain is finished.
local function nextOf(s: Saved, giver: Giver): Errand?
	for _, id in giver.Errands do
		if not s.Done[id] then
			return ErrandConfig.Errands[id]
		end
	end
	return nil
end

local function progressOf(player: Player, s: Saved, errand: Errand): number
	if errand.Kind == "Gather" and errand.Gather then
		return GatherService.count(player, errand.Gather)
	end
	return s.Progress
end

-- Where the active errand is handed in: the receiver for Deliver, else the giver.
local function turnInOf(errand: Errand): Giver
	if errand.Kind == "Deliver" and errand.To and giverById[errand.To] then
		return giverById[errand.To]
	end
	return giverOfErrand[errand.Id]
end

local function mirror(player: Player)
	local s = saved(player)
	if not s then
		return
	end
	local active = if s.Active ~= "" then ErrandConfig.Errands[s.Active] else nil
	if active then
		local giver = giverOfErrand[active.Id]
		local p = math.min(progressOf(player, s, active), active.Goal)
		player:SetAttribute(
			"Errand",
			`{fill(Text.Line, { giver = shortName(giver), text = active.Text })}|{p}|{active.Goal}`
		)
		player:SetAttribute("ErrandFind", if active.Kind == "Find" then active.Find else nil)
		player:SetAttribute("ErrandTurnIn", turnInOf(active).Id)
		player:SetAttribute("ErrandReady", active.Kind == "Deliver" or p >= active.Goal)
	else
		player:SetAttribute("Errand", nil)
		player:SetAttribute("ErrandFind", nil)
		player:SetAttribute("ErrandTurnIn", nil)
		player:SetAttribute("ErrandReady", nil)
	end
	local offers = {}
	if not active then
		for _, giver in ErrandConfig.Givers do
			if nextOf(s, giver) then
				table.insert(offers, giver.Id)
			end
		end
	end
	player:SetAttribute("ErrandOffers", if #offers > 0 then table.concat(offers, ",") else nil)
end

local function pay(player: Player, s: Saved, errand: Errand, by: Giver)
	s.Done[errand.Id] = true
	s.Active = ""
	s.Progress = 0
	RewardService.addCoins(player, errand.Coins, "errand")
	RewardService.report(player, "Errand", 1) -- daily quests
	if LevelService then
		LevelService.reward(player, "Quest") -- same XP as a daily quest
	end
	local reward = fill(Text.Paid, { coins = tostring(errand.Coins) })
	if errand.Item and ShopService.give(player, errand.Item) then
		local item = ShopConfig.Items[errand.Item]
		reward ..= fill(Text.ItemGot, { item = if item then item.Label else errand.Item })
	end
	RewardService.notify(player, `{shortName(by)}: "{errand.Thanks}"  {reward}`)
	for _, listener in doneListeners do
		task.spawn(listener, player, errand.Id)
	end
end

local lastBusyTap: { [Player]: { giver: string, at: number } } = {}

local function onGiverPrompt(player: Player, giver: Giver)
	local s = saved(player)
	if not s then
		return
	end
	local active = if s.Active ~= "" then ErrandConfig.Errands[s.Active] else nil

	if active then
		local turnIn = turnInOf(active)
		if turnIn == giver then
			local done = progressOf(player, s, active) >= active.Goal
			if active.Kind == "Deliver" then
				done = true
			end
			if done and active.Kind == "Gather" and active.Gather then
				done = GatherService.take(player, active.Gather, active.Goal)
			end
			if done then
				pay(player, s, active, giver)
			else
				local p = math.min(progressOf(player, s, active), active.Goal)
				RewardService.notify(
					player,
					fill(Text.Hint, { text = active.Text, progress = tostring(p), goal = tostring(active.Goal) })
				)
			end
			mirror(player)
			return
		end
		if giverOfErrand[active.Id] == giver then
			-- the giver of a Deliver errand: remind where it goes
			RewardService.notify(player, fill(Text.DeliverHint, { to = turnIn.Name }))
			return
		end
		local offer = nextOf(s, giver)
		if not offer then
			RewardService.notify(player, `{shortName(giver)}: "{Text.AllDone}"`)
			return
		end
		-- Busy with someone else: a second tap here soon after switches.
		local last = lastBusyTap[player]
		if not (last and last.giver == giver.Id and os.clock() - last.at <= ErrandConfig.SwitchSeconds) then
			lastBusyTap[player] = { giver = giver.Id, at = os.clock() }
			RewardService.notify(
				player,
				fill(Text.Busy, { giver = shortName(giverOfErrand[active.Id]), other = shortName(giver) })
			)
			return
		end
		lastBusyTap[player] = nil
		RewardService.notify(player, fill(Text.Dropped, { giver = shortName(giverOfErrand[active.Id]) }))
		s.Active = ""
		s.Progress = 0
	end

	local offer = nextOf(s, giver)
	if not offer then
		RewardService.notify(player, `{shortName(giver)}: "{Text.AllDone}"`)
		mirror(player)
		return
	end
	s.Active = offer.Id
	s.Progress = 0
	RewardService.notify(player, `{shortName(giver)}: "{offer.Ask}"`)
	mirror(player)
end

---------------------------------------------------------------------------------------------------
-- Progress events

local function addProgress(player: Player, s: Saved, errand: Errand)
	if s.Progress >= errand.Goal then
		return
	end
	s.Progress += 1
	local giver = turnInOf(errand)
	if s.Progress >= errand.Goal then
		RewardService.notify(player, fill(Text.Ready, { giver = shortName(giver) }))
	else
		RewardService.notify(
			player,
			fill(Text.Progress, { text = errand.Text, progress = tostring(s.Progress), goal = tostring(errand.Goal) })
		)
	end
	mirror(player)
end

local function activeOf(player: Player): (Saved?, Errand?)
	local s = saved(player)
	if not s or s.Active == "" then
		return s, nil
	end
	return s, ErrandConfig.Errands[s.Active]
end

-- A wild kill for one credited player (the killer or a helper, see KillCredit).
local function creditKill(player: Player, target: HealthService.Combatant)
	local s, errand = activeOf(player)
	if not s or not errand or errand.Kind ~= "Kill" or not errand.Creatures then
		return
	end
	local kind = target.model:GetAttribute("Creature")
	if table.find(errand.Creatures, kind) then
		addProgress(player, s, errand)
	end
end

local function onDied(target: HealthService.Combatant, info: HealthService.DamageInfo?)
	if target.team ~= "Creatures" or target.model:GetAttribute("RunId") ~= WildConfig.RunId then
		return -- arena kills belong to the stages
	end
	for _, player in KillCredit.credited(target, info) do
		creditKill(player, target)
	end
end

local function onCampCleared(player: Player, campId: string, _night: boolean)
	local s, errand = activeOf(player)
	if s and errand and errand.Kind == "Camp" and errand.Camp == campId then
		addProgress(player, s, errand)
	end
end

local readyBag: { [Player]: boolean } = {}
local function onBagChanged(player: Player)
	local s, errand = activeOf(player)
	if not (s and errand and errand.Kind == "Gather" and errand.Gather) then
		readyBag[player] = nil
		return
	end
	mirror(player)
	local enough = progressOf(player, s, errand) >= errand.Goal
	if enough and not readyBag[player] then
		local item = GatherConfig.Items[errand.Gather]
		RewardService.notify(
			player,
			fill(Text.GatherReady, {
				item = if item then string.lower(item.Name) else errand.Gather,
				giver = shortName(turnInOf(errand)),
			})
		)
	end
	readyBag[player] = enough
end

local function onFindPrompt(player: Player, findId: string)
	local s, errand = activeOf(player)
	if not s or not errand or errand.Kind ~= "Find" or errand.Find ~= findId or s.Progress >= errand.Goal then
		return -- not your errand (the client hides this prompt then anyway)
	end
	local find = ErrandConfig.Finds[findId]
	if find.NightOnly and not TownClock.isNight(Lighting.ClockTime) then
		RewardService.notify(player, Text.NotNight)
		return
	end
	s.Progress = errand.Goal
	RewardService.notify(player, fill(Text.Found, { name = find.Name, giver = shortName(turnInOf(errand)) }))
	mirror(player)
end

---------------------------------------------------------------------------------------------------
-- Building

local function buildFind(parent: Instance, id: string, find: ErrandConfig.Find)
	local m = Instance.new("Model")
	m.Name = `Find_{id}`
	local g = CFrame.new(find.Position + Vector3.new(0, TownConfig.Ground.GrassTop, 0))
	local base: BasePart
	if find.Look == "Basket" then
		base = part(m, "Basket", Vector3.new(2.2, 1.2, 1.6), g * CFrame.new(0, 0.6, 0), Pal.Wood, Enum.Material.Wood)
		for i, x in { -0.6, 0, 0.6 } do
			part(
				m,
				"Apple",
				Vector3.one * 0.6,
				g * CFrame.new(x, 1.35, (i % 2) * 0.3 - 0.15),
				Color3.fromRGB(196, 48, 52),
				nil,
				{ decor = true, shape = Enum.PartType.Ball }
			)
		end
		part(
			m,
			"Handle",
			Vector3.new(0.2, 1.2, 0.2),
			g * CFrame.new(0, 1.8, 0),
			Pal.WoodDark,
			Enum.Material.Wood,
			DECOR
		)
	elseif find.Look == "Net" then
		base = part(
			m,
			"Net",
			Vector3.new(3, 0.3, 2.4),
			g * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, math.rad(20), 0),
			Color3.fromRGB(150, 130, 96),
			Enum.Material.Fabric
		)
		part(m, "Float", Vector3.one * 0.5, g * CFrame.new(1.1, 0.4, 0.8), Pal.Banner, nil, DECOR)
		part(m, "Float", Vector3.one * 0.5, g * CFrame.new(-1.2, 0.4, -0.6), Pal.Banner, nil, DECOR)
	elseif find.Look == "Flower" then
		base =
			part(m, "Stem", Vector3.new(0.25, 2.2, 0.25), g * CFrame.new(0, 1.1, 0), Color3.fromRGB(70, 140, 80), nil)
		local bloom = part(
			m,
			"Bloom",
			Vector3.new(1.4, 0.5, 1.4),
			g * CFrame.new(0, 2.3, 0) * CFrame.Angles(0, math.rad(45), 0),
			Color3.fromRGB(170, 200, 255),
			Enum.Material.Neon,
			DECOR
		)
		local light = Instance.new("PointLight")
		light.Color = bloom.Color
		light.Range = 10
		light.Brightness = 1.2
		light.Parent = bloom
	else -- Spindle
		base = part(
			m,
			"Spindle",
			Vector3.new(0.35, 2.4, 0.35),
			g * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(80)),
			Pal.Gold,
			Enum.Material.Metal
		)
		part(
			m,
			"Whorl",
			Vector3.new(1, 0.3, 1),
			g * CFrame.new(0.5, 0.3, 0) * CFrame.Angles(0, 0, math.rad(80)),
			Pal.Gold,
			Enum.Material.Metal,
			DECOR
		)
	end
	m.PrimaryPart = base
	m:SetAttribute("FindId", id)
	CollectionService:AddTag(m, "ErrandFind")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ErrandFindPrompt"
	prompt.ObjectText = find.Name
	prompt.ActionText = "Pick up"
	prompt.MaxActivationDistance = ErrandConfig.FindPromptDistance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Enabled = true -- the client turns it off locally unless this is your active find
	prompt.Parent = base
	prompt.Triggered:Connect(function(player: Player)
		if not PromptGuard.allow(player, prompt) then
			return
		end
		onFindPrompt(player, id)
	end)
	m.Parent = parent
end

-- Turn a keeper's Talk prompt into the errand prompt (one button: Asta 25.11).
local function hookGiver(giver: Giver): boolean
	for _, m in CollectionService:GetTagged("TownTalker") do
		if m:IsA("Model") and m.Name == giver.Name then
			local body = m.PrimaryPart
			if not body then
				return false
			end
			for _, child in m:GetDescendants() do
				if child:IsA("ProximityPrompt") and child.Name == "TalkPrompt" then
					child:Destroy()
				end
			end
			CollectionService:RemoveTag(m, "TownTalker")
			m:SetAttribute("GiverId", giver.Id)
			CollectionService:AddTag(m, "ErrandGiver")
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "ErrandPrompt"
			prompt.ObjectText = giver.Name
			prompt.ActionText = "Talk" -- the client shows "Quest" when this giver has something for you
			prompt.MaxActivationDistance = ErrandConfig.PromptDistance
			prompt.RequiresLineOfSight = false
			prompt.HoldDuration = 0
			prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton -- one E button at a time
			prompt.Parent = body
			prompt.Triggered:Connect(function(player: Player)
				if not PromptGuard.allow(player, prompt) then
					return
				end
				onGiverPrompt(player, giver)
			end)
			return true
		end
	end
	return false
end

-- Call after TownService, WildService, GatherService and ShopService start; before PlayerData.start().
-- Studio test hook (StudioTestHooks): as if the player tapped this giver's Quest/Talk prompt.
function ErrandService.debugTalk(player: Player, giverId: string): boolean
	for _, giver in ErrandConfig.Givers do
		if giver.Id == giverId then
			onGiverPrompt(player, giver)
			return true
		end
	end
	return false
end

function ErrandService.start()
	-- The trader keeps back what the active Gather errand still needs.
	GatherService.onReserve(function(player: Player, item: string): number
		local _, errand = activeOf(player)
		if errand and errand.Kind == "Gather" and errand.Gather == item then
			return errand.Goal
		end
		return 0
	end)
	for _, giver in ErrandConfig.Givers do
		if not hookGiver(giver) then
			warn(`ErrandService: no townsperson named "{giver.Name}" for giver {giver.Id}`)
		end
	end
	local wild = workspace:FindFirstChild(WildConfig.FolderName) or workspace
	local folder = Instance.new("Folder")
	folder.Name = ErrandConfig.FolderName
	folder.Parent = wild
	for id, find in ErrandConfig.Finds do
		buildFind(folder, id, find)
	end

	HealthService.onDied(onDied)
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
		readyBag[player] = nil
		lastBusyTap[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		watchBag(player)
		mirror(player)
	end
end

return ErrandService
