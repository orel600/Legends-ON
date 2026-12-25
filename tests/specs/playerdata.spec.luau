--!nocheck
-- Player saves: schema upgrade, repair of unsaveable values, and the save -> leave -> rejoin round
-- trip through the real PlayerData service against a fake DataStore that behaves like Roblox's
-- (deep copies, refuses NaN / Instances / non-string keys).
local serde = require("@lune/serde")
local Vector3 = require("@lune/roblox").Vector3

-- A DataStore that only keeps what Roblox could keep, so a value that would fail live fails here.
local function fakeStore()
	local rows, userIdsByKey = {}, {}
	local function copy(value, path)
		local kind = type(value)
		if kind == "number" then
			if value ~= value or value == math.huge or value == -math.huge then
				error(`Cannot store {value} at {path}`)
			end
			return value
		elseif kind == "string" or kind == "boolean" then
			return value
		elseif kind == "table" and getmetatable(value) == nil then
			local out = {}
			for k, v in value do
				if type(k) ~= "string" and type(k) ~= "number" then
					error(`Cannot store a {type(k)} key at {path}`)
				end
				out[k] = copy(v, `{path}.{k}`)
			end
			return out
		end
		error(`Cannot store {kind} at {path}`)
	end
	local store = { rows = rows, userIdsByKey = userIdsByKey, writes = 0 }
	function store:GetAsync(key)
		return if rows[key] ~= nil then copy(rows[key], key) else nil
	end
	function store:UpdateAsync(key, transform)
		local old = if rows[key] ~= nil then copy(rows[key], key) else nil
		local new, userIds = transform(old)
		if new ~= nil then
			rows[key] = copy(new, key)
			userIdsByKey[key] = userIds
			store.writes += 1
		end
		return new
	end
	return store
end

return function(T)
	local describe, it, expect = T.describe, T.it, T.expect

	local function schema()
		T.reset()
		return T.require("src/server/Services/PlayerDataSchema")
	end

	-- Boots PlayerService + PlayerData against a fresh fake store. Returns the service and the store.
	local function boot(store)
		T.reset()
		store = store or fakeStore()
		T.services.DataStoreService = {
			GetDataStore = function()
				return store
			end,
		}
		T.services.HttpService = {
			JSONEncode = function(_, value)
				return serde.encode("json", value)
			end,
		}
		local PlayerService = T.require("src/server/Services/PlayerService")
		local PlayerData = T.require("src/server/Services/PlayerData")
		PlayerData.start()
		PlayerService.start()
		return PlayerData, store
	end

	describe("player data schema", function()
		it("upgrades a version 1 save and keeps what it had", function()
			local Schema = schema()
			local data = Schema.migrate({ LastClass = "Mage", Level = 7 }, 1)
			expect(data ~= nil).toBeTruthy()
			expect(data.LastClass).toBe("Mage")
			expect(data.Level).toBe(7)
			expect(data.Coins).toBe(0)
			for key in Schema.template() do
				expect(data[key] ~= nil).toBeTruthy()
			end
		end)

		it("fills a field a save is missing without touching the rest", function()
			local Schema = schema()
			local saved = Schema.template()
			saved.Coins = 321
			saved.Pets = nil
			local data = Schema.migrate(saved, Schema.VERSION)
			expect(data.Coins).toBe(321)
			expect(type(data.Pets)).toBe("table")
		end)

		it("refuses a save from a newer version and a broken record", function()
			local Schema = schema()
			expect(Schema.migrate(Schema.template(), Schema.VERSION + 1)).toBe(nil)
			expect(Schema.migrate(nil, 1)).toBe(nil)
			expect(Schema.migrate({}, nil)).toBe(nil)
		end)

		it("has a migration for every old version", function()
			local Schema = schema()
			for version = 1, Schema.VERSION do
				expect(Schema.migrate({}, version) ~= nil).toBeTruthy()
			end
		end)

		it("the template only holds values a DataStore can keep", function()
			local Schema = schema()
			local data = Schema.template()
			expect(#Schema.sanitize(data)).toBe(0)
			fakeStore():UpdateAsync("t", function()
				return data
			end)
		end)

		it("repairs NaN, infinity and values a DataStore cannot keep", function()
			local Schema = schema()
			local data = Schema.template()
			data.Coins = 0 / 0
			data.Xp = math.huge
			data.Items.Potion = -math.huge
			data.Gear.Equipped.Weapon = Vector3.new(1, 2, 3)
			data.Pets[{}] = 1
			data.Settings.Music = 0.5
			local fixes = Schema.sanitize(data)
			expect(#fixes).toBe(5)
			expect(data.Coins).toBe(0)
			expect(data.Xp).toBe(0)
			expect(data.Items.Potion).toBe(0)
			expect(data.Gear.Equipped.Weapon).toBe(nil)
			expect(data.Settings.Music).toBe(0.5)
			expect(next(data.Pets)).toBe(nil)
		end)
	end)

	describe("player data save and rejoin", function()
		it("a first join gets the template and takes the session lock", function()
			local PlayerData, store = boot()
			local player = T.addPlayer("New", 501)
			local data = PlayerData.get(player)
			expect(data ~= nil).toBeTruthy()
			expect(data.Level).toBe(1)
			expect(store.rows.player_501.lock.jobId).toBe("harness-job")
		end)

		it("progress is kept after leaving and rejoining", function()
			local PlayerData, store = boot()
			local player = T.addPlayer("Hero", 502)
			local data = PlayerData.get(player)
			data.Coins = 777
			data.Level, data.Xp = 9, 55
			data.Gear.Owned.IronSword = true
			data.Gear.Equipped.Weapon = "IronSword"
			data.Story.StepId = "Ch3Hollow"
			data.Errands.Active = "Hilda"
			data.Items.HealingDraught = 2
			T.removePlayer(player)
			expect(PlayerData.get(player)).toBe(nil)
			expect(store.rows.player_502.lock).toBe(nil) -- leaving gives the lock back
			expect(store.userIdsByKey.player_502[1]).toBe(502)

			local back = T.addPlayer("Hero", 502)
			local again = PlayerData.get(back)
			expect(again ~= nil).toBeTruthy()
			expect(again.Coins).toBe(777)
			expect(again.Level).toBe(9)
			expect(again.Xp).toBe(55)
			expect(again.Gear.Equipped.Weapon).toBe("IronSword")
			expect(again.Story.StepId).toBe("Ch3Hollow")
			expect(again.Errands.Active).toBe("Hilda")
			expect(again.Items.HealingDraught).toBe(2)
		end)

		it("a poisoned value is repaired and the save still goes through", function()
			local PlayerData, store = boot()
			local player = T.addPlayer("Poisoned", 503)
			local data = PlayerData.get(player)
			data.Coins = 40
			data.Xp = 0 / 0
			data.Gear.Equipped.Weapon = Vector3.new(0, 0, 0)
			T.removePlayer(player)
			expect(store.rows.player_503.data.Coins).toBe(40)
			expect(store.rows.player_503.data.Xp).toBe(0)
			expect(store.rows.player_503.data.Gear.Equipped.Weapon).toBe(nil)
		end)

		it("server shutdown saves everyone and releases their locks", function()
			local PlayerData, store = boot()
			local a = T.addPlayer("A", 504)
			local b = T.addPlayer("B", 505)
			PlayerData.get(a).Coins = 11
			PlayerData.get(b).Coins = 22
			for _, handler in T.closeHandlers do
				handler()
			end
			expect(store.rows.player_504.data.Coins).toBe(11)
			expect(store.rows.player_505.data.Coins).toBe(22)
			expect(store.rows.player_504.lock).toBe(nil)
			expect(store.rows.player_505.lock).toBe(nil)
		end)

		it("a save written by a newer server is never overwritten (the player is sent away)", function()
			local store = fakeStore()
			local PlayerData = boot(store)
			local Schema = T.require("src/server/Services/PlayerDataSchema")
			local newer = Schema.template()
			newer.Coins = 999
			store.rows.player_506 = { version = Schema.VERSION + 1, data = newer }
			local player = T.addPlayer("Future", 506)
			expect(PlayerData.get(player)).toBe(nil)
			expect(player.Kicked ~= nil).toBeTruthy()
			expect(store.rows.player_506.data.Coins).toBe(999)
		end)
	end)
end
