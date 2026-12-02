--!strict
-- The Legends Book (BookConfig): fills as a player defeats each kind of wild creature, visits places
-- and finds gear / trophies. A full page gives its title (ShopService titles) and coins.
-- Saved: data.Collection = { Found = { [entryId] = count }, Done = { [pageId] = true } } (made on load).
-- Client reads player attributes BookFound ("id=count;...") and BookDone ("pageId;..."); the only
-- client input is the BookTitle remote (wear an owned title), validated here.
-- Server-authoritative: kills come from HealthService / WildEliteService, places and gear are read
-- from the server's own state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BookConfig = require(ReplicatedStorage.Shared.Config.BookConfig)
local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local WildConfig = require(ReplicatedStorage.Shared.Config.WildConfig)
local ZoneMonsterConfig = require(ReplicatedStorage.Shared.Config.ZoneMonsterConfig)
local HealthService = require(script.Parent.HealthService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)
local ShopService = require(script.Parent.ShopService)
local WildEliteService = require(script.Parent.WildEliteService)

type Entry = BookConfig.Entry
type Page = BookConfig.Page
type Book = { Found: { [string]: number }, Done: { [string]: boolean } }

local BookService = {}

-- Kind -> key -> entries it fills (one key may fill several entries).
local byKey: { [string]: { [string]: { Entry } } } = {}
local pageOf: { [string]: Page } = {}
for _, page in BookConfig.Pages do
	for _, entry in page.Entries do
		pageOf[entry.Id] = page
		local keys = byKey[entry.Kind]
		if not keys then
			keys = {}
			byKey[entry.Kind] = keys
		end
		for _, key in entry.Keys do
			local list = keys[key]
			if not list then
				list = {}
				keys[key] = list
			end
			table.insert(list, entry)
		end
	end
end

local campIdByRoom: { [number]: string } = {}
for i, def in WildConfig.Camps do
	campIdByRoom[WildConfig.FirstRoomId + i] = def.Id
end

local function fill(text: string, values: { [string]: any }): string
	return (
		string.gsub(text, "{(%w+)}", function(key: string)
			local value = values[key]
			return if value ~= nil then tostring(value) else ""
		end)
	)
end

local function book(player: Player): Book?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.Collection) ~= "table" then
		data.Collection = {}
	end
	local c = data.Collection
	if type(c.Found) ~= "table" then
		c.Found = {}
	end
	if type(c.Done) ~= "table" then
		c.Done = {}
	end
	return c :: Book
end

local function publish(player: Player)
	local b = book(player)
	if not b then
		return
	end
	local found = {}
	for id, count in b.Found do
		if pageOf[id] and type(count) == "number" then
			table.insert(found, `{id}={math.floor(count)}`)
		end
	end
	table.sort(found)
	local done = {}
	for id in b.Done do
		table.insert(done, id)
	end
	table.sort(done)
	player:SetAttribute(BookConfig.Attribute, table.concat(found, ";"))
	player:SetAttribute(BookConfig.DoneAttribute, table.concat(done, ";"))
end

local function pageFull(b: Book, page: Page): boolean
	for _, entry in page.Entries do
		if not b.Found[entry.Id] then
			return false
		end
	end
	return true
end

local function grantTitle(player: Player, titleId: string)
	-- A title the player already owns (an older save) still counts: nothing more to give.
	ShopService.grantTitle(player, titleId)
end

-- Checks the page of a newly found entry, then the whole book.
local function checkPages(player: Player, b: Book, page: Page)
	if b.Done[page.Id] or not pageFull(b, page) then
		return
	end
	b.Done[page.Id] = true
	grantTitle(player, page.Title)
	RewardService.addCoins(player, page.Coins, "book page")
	local title = BookConfig.Titles[page.Title]
	RewardService.notify(
		player,
		fill(BookConfig.Text.PageDone, { page = page.Name, title = title and title.Text or "", coins = page.Coins })
	)
	for _, other in BookConfig.Pages do
		if not b.Done[other.Id] then
			return
		end
	end
	if not b.Done.Master then
		b.Done.Master = true
		grantTitle(player, BookConfig.MasterTitle)
		RewardService.addCoins(player, BookConfig.MasterCoins, "book complete")
		local master = BookConfig.Titles[BookConfig.MasterTitle]
		RewardService.notify(
			player,
			fill(BookConfig.Text.MasterDone, { title = master and master.Text or "", coins = BookConfig.MasterCoins })
		)
	end
end

-- Records one find. count = true adds 1 (kills), false only marks it found once.
local function record(player: Player, kind: string, key: string, count: boolean)
	local entries = byKey[kind] and byKey[kind][key]
	if not entries then
		return
	end
	local b = book(player)
	if not b then
		return
	end
	local changed = false
	for _, entry in entries do
		local before = b.Found[entry.Id]
		if not before then
			b.Found[entry.Id] = 1
			changed = true
			RewardService.notify(player, fill(BookConfig.Text.NewEntry, { name = entry.Name }))
			checkPages(player, b, pageOf[entry.Id])
		elseif count then
			b.Found[entry.Id] = before + 1
			changed = true
		end
	end
	if changed then
		publish(player)
	end
end

-- The book key of a wild camp creature: its 3D zone monster id, else its creature type.
local function creatureKey(model: Model): string?
	local room = model:GetAttribute("Room")
	local typeId = model:GetAttribute("Creature")
	local campId = if type(room) == "number" then campIdByRoom[room] else nil
	if not campId or type(typeId) ~= "string" then
		return nil
	end
	local byType = ZoneMonsterConfig.Camps[campId]
	local mapped = if byType then byType[typeId] else nil
	return if mapped then mapped.Monster else typeId
end

local function rootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function onDied(target: HealthService.Combatant, info: HealthService.DamageInfo?)
	if target.team ~= "Creatures" or target.model:GetAttribute("WildBoss") then
		return -- the boss is counted through onEliteKilled
	end
	local key = creatureKey(target.model)
	if not key then
		return
	end
	local at = target.model:GetPivot().Position
	local credited: { [Player]: boolean } = {}
	local killer = if info then info.attackerPlayer else nil
	if killer then
		credited[killer] = true
	end
	for _, player in Players:GetPlayers() do
		local p = rootPosition(player)
		if p and (p - at).Magnitude <= BookConfig.ShareRadius then
			credited[player] = true
		end
	end
	for player in credited do
		record(player, "Creature", key, true)
	end
end

-- Places, gear, trophies and secrets: read from the server's own saved state and the Zone attribute.
local function poll(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local zone = player:GetAttribute("Zone")
	if type(zone) == "string" then
		record(player, "Zone", zone, false)
	end
	local p = rootPosition(player)
	if p then
		local r = BookConfig.CampVisitRadius
		for _, def in WildConfig.Camps do
			local d = p - def.Position
			if d.X * d.X + d.Z * d.Z <= r * r then
				record(player, "Camp", def.Id, false)
			end
		end
	end
	local gear = data.Gear
	if type(gear) == "table" and type(gear.Owned) == "table" then
		for id, owned in gear.Owned do
			if owned and type(id) == "string" then
				record(player, "Gear", id, false)
				local item = GearConfig.Items[id]
				if item and item.Loot then
					record(player, "Loot", item.Rarity, false)
				end
			end
		end
	end
	if type(data.WildGear) == "table" then
		for id, owned in data.WildGear do
			if owned and type(id) == "string" then
				record(player, "Gear", id, false)
			end
		end
	end
	local discovery = data.Discovery
	if type(discovery) == "table" and type(discovery.Secrets) == "table" then
		for id, found in discovery.Secrets do
			if found and type(id) == "string" then
				record(player, "Secret", id, false)
			end
		end
	end
	if type(data.WildTrophies) == "table" then
		for id, n in data.WildTrophies do
			if type(id) == "string" and type(n) == "number" and n > 0 then
				record(player, "Trophy", id, false)
			end
		end
	end
end

local function validTitle(id: any): boolean
	return type(id) == "string" and #id <= 40
end

-- Call after ShopService and WildEliteService start, before PlayerData.start() and
-- Remotes.publish() (registers onLoaded and the BookTitle remote).
function BookService.start()
	PlayerData.onLoaded(function(player: Player)
		local b = book(player)
		if not b then
			return
		end
		-- pages filled by an older version of the book (or newly added entries) are checked again
		for _, page in BookConfig.Pages do
			checkPages(player, b, page)
		end
		publish(player)
	end)

	HealthService.onDied(onDied)
	WildEliteService.onEliteKilled(function(player: Player, affixId: string, isBoss: boolean)
		if player.Parent and affixId ~= "WorldBoss" then -- the "Boss" entry is Gnarlhorn
			record(player, "Elite", if isBoss then "Boss" else affixId, true)
		end
	end)

	Remotes.onEvent("BookTitle", validTitle, function(player: Player, id: any)
		if ShopService.equipTitle(player, id) then
			local text = ShopService.titleText(id)
			RewardService.notify(
				player,
				if id == "" then BookConfig.Text.TitleOff else fill(BookConfig.Text.TitleOn, { title = text or "" })
			)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(BookConfig.PollSeconds)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(poll, player)
				if not ok then
					warn(`BookService: poll failed for {player.Name}: {err}`)
				end
			end
		end
	end)
end

return BookService
