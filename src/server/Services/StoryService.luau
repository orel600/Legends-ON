--!strict
-- The main story (StoryConfig: all text, order, goals, rewards). Server only: every step is counted
-- here from server events, never taken from the client. One chapter at a time, one step at a time.
--   Talk: the story NPC's prompt.  Reach: distance check every CheckSeconds.  Camp: WildService.
--   Kill: HealthService deaths (wild only).  Discover / Lore: WorldDiscovery's saved data.
--   Bring / Use / Boss: the story object's prompt (distance re-checked). Boss: WildEliteService.
-- Saved as data.Story = { V, Chapters = { [Id] = true }, Steps = { [Id] = true }, Seen = { [Id] = true },
-- StepId, Progress } (made on load if missing, no schema bump). Everything is keyed by Id, so
-- editing StoryConfig never breaks a save (see the rules at the top of StoryConfig).
-- Player attributes for the client (client Story):
--   StoryLine   = "chapter n|chapter title|step text|progress|goal" (nil once the story is done)
--   StoryLocked = hero level the next chapter needs (nil when not waiting for a level)
--   StoryTarget = Vector3 where the arrow points (nil = no arrow)
--   StoryNpc    = Npcs key to mark with "!"    StoryObject = Objects key whose prompt is yours now
-- Remote StoryEvent (server -> one client): ("Chapter", n, title) | ("Say", who, text, voice?, anywhere) |
-- ("Done", n, title, rewardText) | ("End", text).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.StoryConfig)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local WeaponSkillConfig = require(ReplicatedStorage.Shared.Config.WeaponSkillConfig)
local CustomAudioIds = require(ReplicatedStorage.Shared.Config.CustomAudioIds)
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local WildEliteConfig = require(ReplicatedStorage.Shared.Config.WildEliteConfig)
local WildLooksConfig = require(ReplicatedStorage.Shared.Config.WildLooksConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local WorldDiscoveryConfig = require(ReplicatedStorage.Shared.Config.WorldDiscoveryConfig)
local AttackService = require(script.Parent.AttackService)
local GatherService = require(script.Parent.GatherService)
local HealthService = require(script.Parent.HealthService)
local KillCredit = require(script.Parent.KillCredit)
local KitService = require(script.Parent.KitService)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local PrefsService = require(script.Parent.PrefsService)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)
local ShopService = require(script.Parent.ShopService)
local TownProps = require(script.Parent.TownProps)
local WildEliteService = require(script.Parent.WildEliteService)
local WildGearService = require(script.Parent.WildGearService)
local WildService = require(script.Parent.WildService)
local PromptGuard = require(script.Parent.PromptGuard)

type Chapter = Cfg.Chapter
type Step = Cfg.Step
type Saved = {
	V: number,
	Chapters: { [string]: boolean },
	Steps: { [string]: boolean },
	Seen: { [string]: boolean },
	StepId: string,
	Progress: number,
}

local part = TownProps.part
local Pal = TownConfig.Palette
local DECOR: TownProps.PartOpts = { decor = true }

local StoryService = {}

local npcModels: { [string]: Model } = {}
local objectAt: { [string]: Vector3 } = {}
local campAt: { [string]: Vector3 } = {}
local campNames: { [string]: string } = {}
for _, camp in WildConfig.Camps do
	campNames[camp.Id] = camp.Name
end
local placeAt: { [string]: Vector3 } = {}
local loreAt: { [string]: Vector3 } = {}
local lastCall: { [Player]: number } = {}
local busy: { [Player]: boolean } = {} -- a chain of instant steps is playing out

local function fill(template: string, values: { [string]: any }): string
	return (
		string.gsub(template, "{(%w+)}", function(key: string)
			local v = values[key]
			return if v ~= nil then tostring(v) else ""
		end)
	)
end

-- ── saved data ─────────────────────────────────────────────────────────

local function renamed(set: { [string]: boolean })
	for old, new in Cfg.Renamed do
		if set[old] then
			set[old] = nil
			set[new] = true
		end
	end
end

local function saved(player: Player): Saved?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local s = data.Story
	if type(s) ~= "table" then
		s = {}
		data.Story = s
	end
	for _, key in { "Chapters", "Steps", "Seen" } do
		if type(s[key]) ~= "table" then
			s[key] = {}
		end
	end
	if type(s.StepId) ~= "string" then
		s.StepId = ""
	end
	if type(s.Progress) ~= "number" then
		s.Progress = 0
	end
	-- cheap, so always: a Renamed entry works even if Version was not bumped
	renamed(s.Chapters)
	renamed(s.Steps)
	renamed(s.Seen)
	s.StepId = Cfg.Renamed[s.StepId] or s.StepId
	s.V = Cfg.Version
	return s :: Saved
end

-- The chapter being played (first one not finished) and its index, or nil once the story is done.
local function currentChapter(s: Saved): (Chapter?, number)
	for i, chapter in Cfg.Chapters do
		if not s.Chapters[chapter.Id] then
			return chapter, i
		end
	end
	return nil, 0
end

local function currentStep(s: Saved, chapter: Chapter): Step?
	for _, step in chapter.Steps do
		if not s.Steps[step.Id] then
			return step
		end
	end
	return nil
end

-- The step a player is on right now (nil while gated by level, or when the story is done).
local function activeStep(player: Player, s: Saved): (Step?, Chapter?)
	local chapter = currentChapter(s)
	if not chapter or LevelService.getLevel(player) < chapter.MinLevel then
		return nil, chapter
	end
	local step = currentStep(s, chapter)
	if step and s.StepId ~= step.Id then
		s.StepId = step.Id -- progress belongs to one step only
		s.Progress = 0
	end
	return step, chapter
end

-- Where a Reach step goes (Hunter Bram's live config spot, or At).
local function atOf(step: Step): Vector3?
	return if step.AtHunter then WildConfig.Hunter.Position else step.At
end

local function goalOf(step: Step): number
	return step.Goal or 1
end

-- ── what the player sees ───────────────────────────────────────────────

local function hasIn(attribute: any, id: string): boolean
	if type(attribute) ~= "string" then
		return false
	end
	for item in string.gmatch(attribute, "[^,]+") do
		if item == id then
			return true
		end
	end
	return false
end

local function progressOf(player: Player, s: Saved, step: Step): number
	if step.Kind == "Bring" and step.Item then
		return math.min(GatherService.count(player, step.Item), goalOf(step))
	end
	return math.min(s.Progress, goalOf(step))
end

local function targetOf(step: Step): Vector3?
	local kind = step.Kind
	if kind == "Talk" and step.Npc then
		local npc = Cfg.Npcs[step.Npc]
		return if npc then npc.Position else nil
	elseif kind == "Reach" then
		return atOf(step)
	elseif (kind == "Camp" or kind == "Kill") and step.Camp then
		return campAt[step.Camp]
	elseif kind == "Discover" and step.Place then
		return placeAt[step.Place]
	elseif kind == "Lore" and step.Lore then
		return loreAt[step.Lore]
	elseif kind == "Boss" then
		return WildEliteService.bossPosition() or (if step.Object then objectAt[step.Object] else nil)
	elseif step.Object then
		return objectAt[step.Object]
	end
	return nil
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Zora 2 (2.12): waiting for a hero level is a goal too. The tracker names the nearest ready camp from
-- the chapter's GrindCamps and the XP still to go, and the arrow points at that camp (no dead end).
-- The nearest ready camp from the chapter's GrindCamps (skipping `except`), from where `from` is
-- (default: the hero). Returns its id, name and position.
local function nearestGrindCamp(
	player: Player,
	chapter: Chapter,
	except: string?,
	from: Vector3?
): (string?, string?, Vector3?)
	local root = rootOf(player)
	local here = from or (if root then root.Position else nil)
	local bestId: string?, best: Vector3?, bestName: string?, bestStuds = nil, nil, nil, math.huge
	for _, campId in chapter.GrindCamps or {} do
		local at = if campId ~= except then WildService.readyCampAt(campId) else nil
		local name = campNames[campId]
		if at and name then
			local studs = if here then (Vector3.new(at.X - here.X, 0, at.Z - here.Z)).Magnitude else 0
			if studs < bestStuds then
				bestId, best, bestName, bestStuds = campId, at, name, studs
			end
		end
	end
	return bestId, bestName, best
end

local function lockedGoal(player: Player, chapter: Chapter, level: number?): (string, Vector3?)
	local need = level or chapter.MinLevel
	local _, bestName, best = nearestGrindCamp(player, chapter)
	if not best or not bestName then
		return fill(Cfg.Text.Locked, { level = need }), nil
	end
	local xp = LevelService.xpTo(player, need)
	return fill(Cfg.Text.LockedGoal, { level = need, xp = xp, camp = bestName }), best
end

-- A step with its own MinLevel the hero hasn't reached yet (new-player audit 5.12: the Grove).
local function stepLocked(player: Player, step: Step): boolean
	return step.MinLevel ~= nil and LevelService.getLevel(player) < step.MinLevel
end

-- Zora 2: died near the camp your story step sends you to? After the respawn, name an easier camp
-- from the chapter's GrindCamps (the first one that is ready: the list goes easiest first).
local tooToughHint: { [Player]: string } = {}
-- New-player audit 5.12: after that tip, the tracker line and arrow point at the named camp (not the
-- camp that just killed you) until it is cleared, the hero levels up, or the story step changes.
local tooToughGoal: { [Player]: { step: string, camp: string } } = {}

local function onHeroDied(player: Player, at: Vector3)
	local s = saved(player)
	if not s then
		return
	end
	local step, chapter = activeStep(player, s)
	if not step or not chapter or not step.Camp or not (step.Kind == "Camp" or step.Kind == "Kill") then
		return
	end
	local target = campAt[step.Camp]
	if not target or (Vector3.new(at.X - target.X, 0, at.Z - target.Z)).Magnitude > Cfg.Text.TooToughRange then
		return
	end
	-- The nearest ready camp to where you fell (new-player audit 5.12: the first camp in the list, the
	-- Biter Den, was 400 m back with nothing pointing at it; a level 4 hero beat the Spitter Bog there)
	local bestId, bestName = nearestGrindCamp(player, chapter, step.Camp, at)
	if bestId and bestName then
		tooToughHint[player] = fill(Cfg.Text.TooTough, { camp = bestName })
		tooToughGoal[player] = { step = step.Id, camp = bestId }
	end
end

local mirror: (player: Player) -> () -- defined below (watchHero redraws the tracker after a death)

local function hookHero(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(function()
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				onHeroDied(player, root.Position)
			end
		end)
	end
end

local function watchHero(player: Player)
	if player.Character then
		task.spawn(hookHero, player, player.Character)
	end
	player.CharacterAdded:Connect(function(character: Model)
		local hint = tooToughHint[player]
		tooToughHint[player] = nil
		if hint then
			task.delay(3, function() -- after the respawn's own notices
				if player.Parent then
					RewardService.notify(player, hint)
					-- recheck 5.12 (Asta): nothing re-drew the tracker after a death, so the line and
					-- arrow stayed on the camp that killed you. Draw the redirect now.
					mirror(player)
				end
			end)
		end
		task.spawn(hookHero, player, character)
	end)
end

-- Asta's #160 run: the Watcher's Beacon already burned before anyone brought the wood. The fire is
-- drawn per player (client Story): lit only once YOUR Bring step for it is done. "Id,Id" or "".
local function litObjects(s: Saved): string
	local ids = {}
	for _, chapter in Cfg.Chapters do
		for _, step in chapter.Steps do
			local object = if step.Object then Cfg.Objects[step.Object] else nil
			if step.Kind == "Bring" and object and object.Look == "Beacon" and s.Steps[step.Id] then
				table.insert(ids, step.Object :: string)
			end
		end
	end
	return table.concat(ids, ",")
end

mirror = function(player: Player)
	local s = saved(player)
	if not s then
		return
	end
	player:SetAttribute("StoryLit", litObjects(s))
	local step, chapter = activeStep(player, s)
	local _, index = currentChapter(s)
	-- go-live run 2 (5.12): the Daily Reward card covered the Menu "+N" badge on the Points step.
	-- DailyCard reads this to wait (for a short while) while the player is told to spend points.
	player:SetAttribute("StoryKind", if step and not stepLocked(player, step) then step.Kind else nil)
	if not chapter then
		player:SetAttribute("StoryLine", nil)
		player:SetAttribute("StoryLocked", nil)
		player:SetAttribute("StoryTarget", nil)
		player:SetAttribute("StoryNpc", nil)
		player:SetAttribute("StoryObject", nil)
		return
	end
	if not step then
		local text, target = lockedGoal(player, chapter)
		player:SetAttribute("StoryTarget", target) -- before the line, so the client never flashes it muted
		player:SetAttribute("StoryLocked", chapter.MinLevel)
		player:SetAttribute("StoryLine", `{index}|{chapter.Title}|{text}|0|1`)
		player:SetAttribute("StoryNpc", nil)
		player:SetAttribute("StoryObject", nil)
		return
	end
	-- Asta 3.12: the Elder step that the tutorial completes showed "Talk to Elder Maren 290m" for ~9 s
	-- after "You're ready", then finished by itself (players walked off the wrong way). Until then the
	-- tutorial owns the goal: show no story line.
	local tutorial = player:GetAttribute("TutorialStep")
	if step.DoneByTutorial and (type(tutorial) ~= "number" or tutorial <= UiConfig.Tutorial.DoneStep) then
		player:SetAttribute("StoryLine", nil)
		player:SetAttribute("StoryLocked", nil)
		player:SetAttribute("StoryTarget", nil)
		player:SetAttribute("StoryNpc", nil)
		player:SetAttribute("StoryObject", nil)
		return
	end
	if stepLocked(player, step) then
		local text, target = lockedGoal(player, chapter, step.MinLevel)
		player:SetAttribute("StoryTarget", target)
		player:SetAttribute("StoryLocked", step.MinLevel)
		player:SetAttribute("StoryLine", `{index}|{chapter.Title}|{text}|0|1`)
		player:SetAttribute("StoryNpc", nil)
		player:SetAttribute("StoryObject", nil)
		return
	end
	local redirect = tooToughGoal[player]
	if redirect and (redirect.step ~= step.Id or not WildService.readyCampAt(redirect.camp)) then
		tooToughGoal[player] = nil
		redirect = nil
	end
	if redirect then
		local text = fill(Cfg.Text.TooToughGoal, { camp = campNames[redirect.camp] or redirect.camp })
		player:SetAttribute("StoryTarget", WildService.readyCampAt(redirect.camp))
		player:SetAttribute("StoryLocked", nil)
		player:SetAttribute("StoryLine", `{index}|{chapter.Title}|{text}|0|1`)
		player:SetAttribute("StoryNpc", nil)
		player:SetAttribute("StoryObject", nil)
		return
	end
	local p = progressOf(player, s, step)
	local target = targetOf(step)
	if step.Kind == "Skill" then
		local _, _, at = nearestGrindCamp(player, chapter)
		target = at
	end
	player:SetAttribute("StoryLine", `{index}|{chapter.Title}|{step.Text}|{p}|{goalOf(step)}`)
	player:SetAttribute("StoryLocked", nil)
	player:SetAttribute("StoryTarget", target)
	player:SetAttribute("StoryNpc", if step.Kind == "Talk" then step.Npc else nil)
	player:SetAttribute(
		"StoryObject",
		if step.Kind == "Bring" or step.Kind == "Use" or step.Kind == "Boss" then step.Object else nil
	)
end

local function say(player: Player, lines: { Cfg.Line }?)
	for _, line in lines or {} do
		Remotes.fireClient("StoryEvent", player, "Say", line.Who, line.Text, line.Voice, line.Near == false)
	end
end

-- ── rewards ────────────────────────────────────────────────────────────

local function pay(player: Player, reward: Cfg.Reward): string
	local parts = {}
	if reward.Coins > 0 then
		RewardService.addCoins(player, reward.Coins, "story")
		table.insert(parts, `+{reward.Coins} coins`)
	end
	if reward.Xp > 0 then
		LevelService.addXp(player, reward.Xp, "Story")
		table.insert(parts, `+{reward.Xp} XP`)
	end
	for id, count in reward.Items or {} do
		local given = 0
		for _ = 1, count do
			if ShopService.give(player, id) then
				given += 1
			end
		end
		local item = ShopConfig.Items[id]
		if given > 0 then
			table.insert(parts, `+{given} {if item then item.Label else id}`)
		end
		-- bag full (MaxCarry): pay the item's price instead, so nothing is lost
		local missing = count - given
		local price = if item and type(item.Price) == "number" then item.Price else 0
		if missing > 0 and price > 0 then
			RewardService.addCoins(player, missing * price, "story")
			table.insert(parts, `+{missing * price} coins (bag full)`)
		end
	end
	for id, count in reward.Trophies or {} do
		if WildEliteService.grant(player, id, count) then
			local trophy = WildEliteConfig.Trophies[id]
			table.insert(parts, `+{count} {if trophy then trophy.Name else id}`)
		end
	end
	if reward.Gear then
		local name = WildGearService.grant(player, reward.Gear)
		if name then
			table.insert(parts, name)
		end
	end
	return table.concat(parts, "   ")
end

-- ── moving the story on ────────────────────────────────────────────────

-- Zora 2 (2.12): os.clock() of this player's last clear of each camp (see onCampCleared).
local recentClears: { [Player]: { [string]: number } } = {}

local advance: (player: Player) -> ()

-- Steps already true when they start (a landmark found, a stone read before the story got there).
local function alreadyDone(player: Player, step: Step): boolean
	if step.DoneByTutorial and player:GetAttribute("TutorialStep") == UiConfig.Tutorial.DoneStep then
		return true
	end
	if step.Kind == "Discover" and step.Place then
		return hasIn(player:GetAttribute("DiscPlaces"), step.Place)
	elseif step.Kind == "Lore" and step.Lore then
		return hasIn(player:GetAttribute("DiscLore"), step.Lore)
	elseif step.Kind == "Points" then
		-- HeroStatsService mirrors the unspent count; nil = not loaded yet (wait)
		return player:GetAttribute("StatPoints") == 0
	end
	return false
end

local function completeStep(player: Player, s: Saved, step: Step)
	if s.Steps[step.Id] then
		return
	end
	s.Steps[step.Id] = true
	s.StepId = ""
	s.Progress = 0
	if step.Xp and step.Xp > 0 then
		LevelService.addXp(player, step.Xp, "Story") -- before advance(): a MinLevel step can open at once
	end
	-- before the lines: the client holds them back while the Beacon flares (Asta's #165 run)
	player:SetAttribute("StoryLit", litObjects(s))
	local lines = step.Say
	local ifCleared = step.SayIfCleared
	local clears = recentClears[player]
	local clearedAt = if ifCleared and clears then clears[ifCleared.Camp] else nil
	if ifCleared and clearedAt and os.clock() - clearedAt < Cfg.RecentClearSeconds then
		lines = ifCleared.Say
	end
	say(player, lines)
	advance(player)
end

advance = function(player: Player)
	if busy[player] then
		return
	end
	local s = saved(player)
	if not s then
		return
	end
	for _ = 1, 64 do -- never loops forever, whatever the config says
		local chapter, index = currentChapter(s)
		if not chapter then
			break
		end
		if LevelService.getLevel(player) < chapter.MinLevel then
			break
		end
		if not s.Seen[chapter.Id] then
			s.Seen[chapter.Id] = true
			Remotes.fireClient("StoryEvent", player, "Chapter", index, chapter.Title)
			say(player, chapter.Intro)
		end
		local step = currentStep(s, chapter)
		if not step then
			s.Chapters[chapter.Id] = true
			s.StepId = ""
			s.Progress = 0
			local text = pay(player, chapter.Reward)
			Remotes.fireClient("StoryEvent", player, "Done", index, chapter.Title, text)
			if not currentChapter(s) then
				Remotes.fireClient("StoryEvent", player, "End", Cfg.Text.StoryDone)
			end
			continue
		end
		if alreadyDone(player, step) then
			-- give each instant step a beat on screen instead of skipping through them all at once
			busy[player] = true
			mirror(player)
			task.delay(Cfg.ChainDelay, function()
				busy[player] = nil
				if player.Parent then
					local again = saved(player)
					if again and not again.Steps[step.Id] then
						completeStep(player, again, step)
					end
				end
			end)
			return
		end
		break
	end
	mirror(player)
end

local function addProgress(player: Player, s: Saved, step: Step)
	s.Progress += 1
	if s.Progress >= goalOf(step) then
		completeStep(player, s, step)
	else
		mirror(player)
	end
end

local function stepFor(player: Player, kind: string): (Saved?, Step?)
	local s = saved(player)
	if not s or busy[player] then
		return s, nil
	end
	local step = activeStep(player, s)
	if step and step.Kind == kind then
		return s, step
	end
	return s, nil
end

-- ── events ─────────────────────────────────────────────────────────────

local function within(player: Player, at: Vector3, range: number): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local flat = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
	return flat.Magnitude <= range
end

local lastChat: { [Player]: number } = {}

local function onNpc(player: Player, npcId: string)
	local npc = Cfg.Npcs[npcId]
	if not npc or not within(player, npc.Position, Cfg.PromptDistance + Cfg.ServerReachSlack) then
		return
	end
	local s, step = stepFor(player, "Talk")
	if s and step and step.Npc == npcId then
		completeStep(player, s, step)
		return
	end
	-- nothing from this NPC right now: a hint, or one of their idle lines (not spammable)
	local now = os.clock()
	if now - (lastChat[player] or -math.huge) < Cfg.ChatCooldown then
		return
	end
	lastChat[player] = now
	local chapter = if s then currentChapter(s) else nil
	if chapter and LevelService.getLevel(player) < chapter.MinLevel then
		Remotes.fireClient(
			"StoryEvent",
			player,
			"Say",
			npc.Name,
			fill(Cfg.Text.LockedHint, { level = chapter.MinLevel })
		)
	else
		Remotes.fireClient("StoryEvent", player, "Say", npc.Name, npc.Lines[math.random(1, #npc.Lines)])
	end
end

local function onObject(player: Player, objectId: string)
	local at = objectAt[objectId]
	if not at or not within(player, at, Cfg.PromptDistance + Cfg.ServerReachSlack) then
		return
	end
	local s = saved(player)
	if not s or busy[player] then
		return
	end
	local step = activeStep(player, s)
	if not step or step.Object ~= objectId then
		RewardService.notify(player, Cfg.Text.NotYet)
		return
	end
	if step.Kind == "Use" then
		completeStep(player, s, step)
	elseif step.Kind == "Bring" and step.Item then
		local goal = goalOf(step)
		local have = GatherService.count(player, step.Item)
		local item = GatherConfig.Items[step.Item]
		local itemName = if item then string.lower(item.Name) else step.Item
		if have < goal or not GatherService.take(player, step.Item, goal) then
			RewardService.notify(player, fill(Cfg.Text.NeedItem, { goal = goal, item = itemName, have = have }))
			return
		end
		RewardService.notify(player, fill(Cfg.Text.Brought, { goal = goal, item = itemName }))
		completeStep(player, s, step)
	elseif step.Kind == "Boss" and step.Lair then
		local now = os.clock()
		if now - (lastCall[player] or -math.huge) < Cfg.BossCallCooldown then
			RewardService.notify(player, Cfg.Text.BossWait)
			return
		end
		local result = WildEliteService.callBoss(step.Lair, Cfg.BossCallDelay, {
			HealthScale = Cfg.BossCall.HealthScale,
			DamageScale = Cfg.BossCall.DamageScale,
			Affixes = table.clone(Cfg.BossCall.Affixes),
			MinionCount = Cfg.BossCall.MinionCount,
		}, player)
		if result == "Awake" then
			RewardService.notify(player, Cfg.Text.BossAwake)
		elseif result == "Blocked" then
			RewardService.notify(player, Cfg.Text.BossBlocked)
		elseif result == "Called" then
			lastCall[player] = now
			RewardService.notify(player, Cfg.Text.BossCalled)
			say(player, Cfg.BossCallLines)
		else
			warn(`StoryService: step {step.Id} calls the boss to unknown lair "{step.Lair}"`)
		end
	end
end

-- A wild kill for one credited player (the killer or a helper, see KillCredit).
local function creditKill(player: Player, target: HealthService.Combatant)
	local s, step = stepFor(player, "Kill")
	if s and step and step.Creatures and table.find(step.Creatures, target.model:GetAttribute("Creature")) then
		addProgress(player, s, step)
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

-- Zora 2 (2.12): os.clock() of this player's last clear of each camp. A camp step that starts while
-- that camp is still in its cleared cooldown (RespawnSeconds) counts the recent clear, so a new hero
-- isn't sent to an empty campfire to wait: the tutorial kill usually clears the Biter Den ~1 min
-- before Rowan asks for it (Ch1Den), and level-gate grinding can clear Ch3's Charger Ridge.
-- (declared near the top: completeStep reads it too)

local function onCampCleared(player: Player, campId: string, _night: boolean)
	local redirect = tooToughGoal[player]
	if redirect and redirect.camp == campId then
		tooToughGoal[player] = nil
		task.defer(mirror, player) -- back to the story's own camp
	end
	local s, step = stepFor(player, "Camp")
	if s and step and step.Camp == campId then
		addProgress(player, s, step)
		return
	end
	local clears = recentClears[player] or {}
	recentClears[player] = clears
	clears[campId] = os.clock() -- not counted for a step yet: a camp step that starts soon may use it
end

local function onEliteKilled(player: Player, affix: string, isBoss: boolean)
	if not isBoss or affix ~= "Boss" then -- the story's boss step is Gnarlhorn (not the hourly world boss)
		return
	end
	local s, step = stepFor(player, "Boss")
	if s and step then
		completeStep(player, s, step)
	end
end

local lastTarget: { [Player]: Vector3 } = {}

local function tick()
	for _, player in Players:GetPlayers() do
		local s = saved(player)
		local step = if s and not busy[player] then activeStep(player, s) else nil
		if
			s
			and (not step or stepLocked(player, step))
			and not busy[player]
			and player:GetAttribute("StoryLocked") ~= nil
		then
			mirror(player) -- the level-gate goal follows XP and the nearest ready camp (Zora 2)
		elseif s and step then
			local at = if step.Kind == "Reach" then atOf(step) else nil
			local clearedAt = if step.Kind == "Camp"
					and step.Camp
					and recentClears[player]
				then recentClears[player][step.Camp]
				else nil
			if at and within(player, at, step.Radius or 12) then
				completeStep(player, s, step)
			elseif clearedAt and (step.Goal or 1) <= 1 and os.clock() - clearedAt < Cfg.RecentClearSeconds then
				recentClears[player][step.Camp :: string] = nil -- one clear counts once
				completeStep(player, s, step)
			elseif step.Kind == "Boss" then
				-- the arrow follows the boss while it is awake; just after a call it points at the lair
				-- it is about to wake at; otherwise at the altar
				local target = WildEliteService.bossPosition()
				if
					not target
					and step.Lair
					and os.clock() - (lastCall[player] or -math.huge) < Cfg.BossCallDelay + 5
				then
					for _, lair in WildEliteConfig.Boss.Lairs do
						if lair.Name == step.Lair then
							target = lair.Position
						end
					end
				end
				target = target or targetOf(step)
				local last = lastTarget[player]
				if target and (not last or (last - target).Magnitude > 4) then
					lastTarget[player] = target
					player:SetAttribute("StoryTarget", target)
				end
			end
		end
	end
end

-- ── building ───────────────────────────────────────────────────────────

local function addPrompt(parent: BasePart, name: string, object: string, action: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ObjectText = object
	prompt.ActionText = action
	prompt.MaxActivationDistance = Cfg.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = parent
	return prompt
end

local function buildNpc(folder: Instance, id: string, npc: Cfg.Npc)
	local m = TownProps.person(
		folder,
		npc.Name,
		TownProps.yawCFrame(npc.Position, npc.Yaw),
		"Townsfolk",
		npc.Clothes,
		npc.Lines,
		7
	)
	-- the town's talk prompt becomes the story prompt (one button, like the errand givers)
	for _, child in m:GetDescendants() do
		if child:IsA("ProximityPrompt") then
			child:Destroy()
		end
	end
	CollectionService:RemoveTag(m, "TownTalker")
	-- a long elder's robe over the apron, and a staff
	local cf = TownProps.yawCFrame(npc.Position, npc.Yaw)
	part(m, "Robe", Vector3.new(2.3, 3.2, 1.3), cf * CFrame.new(0, 2.1, 0), npc.Clothes, Enum.Material.Fabric, DECOR)
	part(m, "Beard", Vector3.new(1, 0.9, 0.3), cf * CFrame.new(0, 5.05, -0.62), Pal.Plaster, nil, DECOR)
	part(
		m,
		"Staff",
		Vector3.new(0.3, 7, 0.3),
		cf * CFrame.new(1.95, 3.5, -0.3),
		Pal.WoodDark,
		Enum.Material.Wood,
		DECOR
	)
	local gem = part(
		m,
		"StaffGem",
		Vector3.one * 0.6,
		cf * CFrame.new(1.95, 7.2, -0.3),
		Color3.fromRGB(110, 255, 140),
		Enum.Material.Neon,
		{ decor = true, shape = Enum.PartType.Ball }
	)
	local light = Instance.new("PointLight")
	light.Color = gem.Color
	light.Range = 8
	light.Brightness = 0.8
	light.Parent = gem
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the client gets body + prompt together
	m:SetAttribute("StoryNpc", id)
	CollectionService:AddTag(m, "StoryNpc")
	local body = m.PrimaryPart :: BasePart
	local prompt = addPrompt(body, "StoryNpcPrompt", npc.Name, "Talk")
	prompt.Triggered:Connect(function(player: Player)
		if not PromptGuard.allow(player, prompt) then
			return
		end
		onNpc(player, id)
	end)
	npcModels[id] = m
end

local GREEN = Color3.fromRGB(110, 255, 140)

local function glowLight(p: BasePart, color: Color3, range: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = 1.4
	light.Parent = p
end

local function buildObject(folder: Instance, id: string, object: Cfg.Object)
	local m = Instance.new("Model")
	m.Name = `Story_{id}`
	local g = TownProps.yawCFrame(object.Position + Vector3.new(0, TownConfig.Ground.GrassTop, 0), object.Yaw)
	local stone = Color3.fromRGB(118, 116, 128)
	local base: BasePart
	if object.Look == "Beacon" then
		base = part(m, "Pillar", Vector3.new(2.4, 4, 2.4), g * CFrame.new(0, 2, 0), stone, Enum.Material.Slate)
		part(m, "Bowl", Vector3.new(3.6, 0.8, 3.6), g * CFrame.new(0, 4.4, 0), Pal.Iron, Enum.Material.Metal, DECOR)
		for i = 0, 3 do
			part(
				m,
				"Log",
				Vector3.new(0.5, 0.5, 2.6),
				g * CFrame.new(0, 5, 0) * CFrame.Angles(0, math.rad(i * 45), math.rad(12)),
				Pal.WoodDark,
				Enum.Material.Wood,
				DECOR
			)
		end
		local flame = part(
			m,
			"Ember",
			Vector3.new(1.4, 0.6, 1.4),
			g * CFrame.new(0, 5.2, 0),
			Color3.fromRGB(255, 140, 50),
			Enum.Material.Neon,
			DECOR
		)
		local fire = Instance.new("Fire")
		fire.Size = 4
		fire.Heat = 6
		fire.Parent = flame
		glowLight(flame, Color3.fromRGB(255, 170, 90), 18)
	elseif object.Look == "Anvil" then
		base = part(m, "Block", Vector3.new(3, 2, 2.4), g * CFrame.new(0, 1, 0), stone, Enum.Material.Slate)
		part(m, "Anvil", Vector3.new(3.4, 0.9, 1.4), g * CFrame.new(0, 2.45, 0), Pal.Iron, Enum.Material.Metal, DECOR)
		part(
			m,
			"Horn",
			Vector3.new(1.2, 0.7, 1),
			g * CFrame.new(2.2, 2.55, 0) * CFrame.Angles(0, 0, math.rad(-90)),
			Pal.Iron,
			Enum.Material.Metal,
			{ decor = true, wedge = true }
		)
		local mould =
			part(m, "Mould", Vector3.new(2.2, 0.15, 0.4), g * CFrame.new(0, 2.95, 0), GREEN, Enum.Material.Neon, DECOR)
		glowLight(mould, GREEN, 12)
	else -- Altar
		base = part(m, "Slab", Vector3.new(6, 1, 6), g * CFrame.new(0, 0.5, 0), stone, Enum.Material.Slate)
		for i = 0, 3 do
			local a = math.rad(45 + i * 90)
			part(
				m,
				"Standing",
				Vector3.new(1.2, 5, 1.2),
				g * CFrame.new(math.cos(a) * 4.2, 2.5, math.sin(a) * 4.2),
				stone,
				Enum.Material.Slate,
				DECOR
			)
		end
		local rune = part(
			m,
			"Rune",
			Vector3.new(3, 0.12, 3),
			g * CFrame.new(0, 1.06, 0) * CFrame.Angles(0, math.rad(45), 0),
			GREEN,
			Enum.Material.Neon,
			DECOR
		)
		glowLight(rune, GREEN, 14)
	end
	m.PrimaryPart = base
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("StoryObject", id)
	CollectionService:AddTag(m, "StoryObject")
	local prompt = addPrompt(base, "StoryObjectPrompt", object.Name, object.Action)
	prompt.Triggered:Connect(function(player: Player)
		if not PromptGuard.allow(player, prompt) then
			return
		end
		onObject(player, id)
	end)
	m.Parent = folder
	objectAt[id] = object.Position
end

-- ── Studio-only test hooks ─────────────────────────────────────────────
-- In Studio (server view), set the string attribute "TestStory" on a Player:
--   "chapter 6"  -> chapters before 6 count as done (no rewards), hero level raised to its MinLevel
--   "reset"      -> story progress cleared (starts at chapter 1 again)
--   "lines"      -> fake bounty + errand lines on screen, to check the story line stacks under them
--   "nolines"    -> removes the fake lines
-- The attribute clears itself after use. Does nothing in a live game.
local function testHook(player: Player, command: string)
	local s = saved(player)
	if not s then
		return
	end
	local chapterNumber = tonumber(string.match(command, "^chapter%s+(%d+)$"))
	if chapterNumber then
		table.clear(s.Chapters)
		table.clear(s.Steps)
		table.clear(s.Seen)
		for i, chapter in Cfg.Chapters do
			if i < chapterNumber then
				s.Chapters[chapter.Id] = true
				s.Seen[chapter.Id] = true
			end
		end
		local target = Cfg.Chapters[chapterNumber]
		local guard = 0
		while target and LevelService.getLevel(player) < target.MinLevel and guard < 100 do
			guard += 1
			if LevelService.addXp(player, 1000, "StoryTest") <= 0 then
				break
			end
		end
	elseif command == "reset" then
		table.clear(s.Chapters)
		table.clear(s.Steps)
		table.clear(s.Seen)
	elseif command == "lines" then
		player:SetAttribute("Bounty", "Test bounty line|1|3")
		player:SetAttribute("Errand", "Test: errand line|0|5")
		return
	elseif command == "nolines" then
		player:SetAttribute("Bounty", nil)
		player:SetAttribute("Errand", nil)
		return
	else
		warn(`StoryService: unknown TestStory command "{command}"`)
		return
	end
	s.StepId = ""
	s.Progress = 0
	busy[player] = nil
	print(`[StoryTest] {player.Name}: {command}`)
	advance(player)
end

-- Every id the story names must exist: a typo in StoryConfig shows up as one warning at start.
local function check()
	local seen: { [string]: boolean } = {}
	local lairs: { [string]: boolean } = {}
	for _, lair in WildEliteConfig.Boss.Lairs do
		lairs[lair.Name] = true
	end
	for _, chapter in Cfg.Chapters do
		if seen[chapter.Id] then
			warn(`StoryConfig: duplicate Id {chapter.Id}`)
		end
		seen[chapter.Id] = true
		for _, step in chapter.Steps do
			if seen[step.Id] then
				warn(`StoryConfig: duplicate Id {step.Id}`)
			end
			seen[step.Id] = true
			local bad: string? = nil
			if step.Kind == "Talk" and not (step.Npc and Cfg.Npcs[step.Npc]) then
				bad = "Npc"
			elseif step.Kind == "Reach" and not atOf(step) then
				bad = "At"
			elseif step.Kind == "Camp" and not (step.Camp and campAt[step.Camp]) then
				bad = "Camp"
			elseif step.Kind == "Kill" and not step.Creatures then
				bad = "Creatures"
			elseif step.Kind == "Discover" and not (step.Place and placeAt[step.Place]) then
				bad = "Place"
			elseif step.Kind == "Lore" and not (step.Lore and loreAt[step.Lore]) then
				bad = "Lore"
			elseif
				(step.Kind == "Bring" or step.Kind == "Use" or step.Kind == "Boss")
				and not (step.Object and Cfg.Objects[step.Object])
			then
				bad = "Object"
			elseif step.Kind == "Bring" and not (step.Item and GatherConfig.Items[step.Item]) then
				bad = "Item"
			elseif step.Kind == "Boss" and not (step.Lair and lairs[step.Lair]) then
				bad = "Lair"
			end
			if bad then
				warn(`StoryConfig: step {step.Id} ({step.Kind}) has a missing or unknown {bad}`)
			end
		end
		local lines = table.clone(chapter.Intro or {})
		for _, step in chapter.Steps do
			for _, l in step.Say or {} do
				table.insert(lines, l)
			end
		end
		for _, l in lines do
			if l.Voice and CustomAudioIds.All[l.Voice] == nil then
				warn(`StoryConfig: chapter {chapter.Id} line voice {l.Voice} is not in CustomAudioIds`)
			end
		end
		local gear = chapter.Reward.Gear
		if gear and not WildLooksConfig.Gear[gear] then
			warn(`StoryConfig: chapter {chapter.Id} rewards unknown gear {gear}`)
		end
	end
end

-- Call after TownService, WildService, WildEliteService, GatherService, ShopService and
-- WorldDiscoveryService start; before PlayerData.start() (registers onLoaded).
function StoryService.start()
	for _, camp in WildConfig.Camps do
		campAt[camp.Id] = camp.Position
	end
	for _, place in WorldDiscoveryConfig.Places do
		placeAt[place.Id] = place.Center
	end
	for _, lore in WorldDiscoveryConfig.Lore do
		loreAt[lore.Id] = lore.Position
	end

	local folder = Instance.new("Folder")
	folder.Name = Cfg.FolderName
	folder.Parent = workspace
	for id, npc in Cfg.Npcs do
		buildNpc(folder, id, npc)
	end
	for id, object in Cfg.Objects do
		buildObject(folder, id, object)
	end
	check()

	HealthService.onDied(onDied)
	Players.PlayerAdded:Connect(watchHero)
	for _, player in Players:GetPlayers() do
		watchHero(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		tooToughHint[player] = nil
	end)
	WildService.onCampCleared(onCampCleared)
	WildService.setStoryCheck(function(player: Player, stepId: string): boolean
		local s = saved(player)
		return s == nil or s.Steps[stepId] == true -- not loaded: no special treatment
	end)
	WildEliteService.onEliteKilled(onEliteKilled)
	-- Skill steps: any skill-button move counts (Special, Charge, a class skill, a weapon skill)
	local weaponActions: { [string]: boolean } = {}
	for _, def in WeaponSkillConfig.Skills :: any do
		weaponActions[def.ActionId] = true
	end
	AttackService.onActionStarted(function(model: Model, actionId: string)
		local player = Players:GetPlayerFromCharacter(model)
		if not player then
			return
		end
		local s, step = stepFor(player, "Skill")
		if not s or not step then
			return
		end
		local kit = KitService.getKit(player)
		local bindings = kit and kit.Bindings
		local isSkill = weaponActions[actionId] == true
			or SkillSlots.get(actionId) ~= nil
			or (bindings ~= nil and (actionId == bindings.Special or actionId == bindings.Charge))
		if isSkill then
			completeStep(player, s, step)
		end
	end)
	-- deferred: a chapter reward can level you up while advance is still paying it out
	LevelService.onLevelUp(function(player: Player)
		tooToughGoal[player] = nil -- stronger now: back to the story's camp
		task.defer(advance, player)
	end)
	-- Asta 5: a finished tutorial completes DoneByTutorial steps; wait until its "You're ready" card is gone
	PrefsService.onTutorialStep(function(player: Player, _old: number, new: number)
		if new == UiConfig.Tutorial.DoneStep then
			task.delay(UiConfig.Tutorial.StoryHandoffSeconds, function()
				if player.Parent then
					advance(player)
				end
			end)
		end
	end)
	for i, chapter in Cfg.Chapters do
		if chapter.MinLevel > 1 then
			LevelService.addUnlock(chapter.MinLevel, fill(Cfg.Text.Unlock, { n = i, title = chapter.Title }))
		end
	end
	-- a moment after load, so the client's StoryEvent handler is listening for the first cards
	PlayerData.onLoaded(function(player: Player)
		task.delay(Cfg.FirstCheckDelay, function()
			if player.Parent then
				advance(player)
			end
		end)
	end)

	local function watch(player: Player)
		if RunService:IsStudio() then
			player:GetAttributeChangedSignal("TestStory"):Connect(function()
				local command = player:GetAttribute("TestStory")
				if type(command) == "string" and command ~= "" then
					player:SetAttribute("TestStory", nil)
					testHook(player, string.lower(command))
				end
			end)
		end
		-- Discover / Lore steps: WorldDiscovery saves first, then mirrors these. Points steps: the
		-- unspent hero points (HeroStatsService).
		for _, name in { "DiscPlaces", "DiscLore", "StatPoints" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				advance(player)
			end)
		end
		-- Bring steps: the tracker counts what you carry
		for _, item in GatherConfig.ItemOrder do
			player:GetAttributeChangedSignal(item):Connect(function()
				local s = saved(player)
				local step = if s and not busy[player] then activeStep(player, s) else nil
				if step and step.Kind == "Bring" then
					mirror(player)
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastCall[player] = nil
		lastChat[player] = nil
		busy[player] = nil
		lastTarget[player] = nil
		recentClears[player] = nil
		tooToughGoal[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(Cfg.CheckSeconds)
			local ok, err = pcall(tick)
			if not ok then
				warn(`StoryService: tick failed: {err}`)
			end
		end
	end)
end

return StoryService
