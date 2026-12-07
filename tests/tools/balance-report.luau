--!nocheck
-- Prints the numbers that decide how a new player progresses: level curve, XP/coins per source,
-- class power, creature strength per camp and the shop prices. Read-only, changes nothing.
-- Usage (project folder): lune run tests/tools/balance-report
local T = require("../harness")

local Level = T.require("src/shared/Config/LevelConfig")
local Wave = T.require("src/shared/Config/WaveConfig")
local Wild = T.require("src/shared/Config/WildConfig")
local Stats = T.require("src/shared/Config/StatsConfig")
local Story = T.require("src/shared/Config/StoryConfig")
local Shop = T.require("src/shared/Config/ShopConfig")

local function line(...)
	print(table.concat({ ... }, "  "))
end

print("== Level curve (XP to next, total so far, kills of 10 XP for that level)")
local total = 0
for level = 1, 50 do
	local need = Level.need(level)
	if level <= 15 or level % 5 == 0 then
		line(`Lv{level}`, `need {need}`, `total {total}`, `kills {math.ceil(need / Level.Xp.CreatureKill)}`)
	end
	total += need
end

print("\n== Story chapters (MinLevel, chapter reward XP, cumulative story XP)")
local storyXp = 0
for _, ch in Story.Chapters do
	local stepXp = 0
	for _, step in ch.Steps or {} do
		stepXp += step.Xp or 0
	end
	local r = ch.Reward or {}
	storyXp += stepXp + (r.Xp or 0)
	line(ch.Id, `MinLevel {ch.MinLevel}`, `steps {stepXp}`, `reward {r.Xp or 0}xp {r.Coins or 0}c`, `cum {storyXp}`)
end

print("\n== Classes")
for _, class in { "Warrior", "Tank", "Archer", "Mage", "Assassin" } do
	local ok, kit = pcall(T.require, `src/shared/Kits/{class}`)
	if ok and type(kit) == "table" then
		local def = kit.definition or kit.Definition or kit
		local hp = def.MaxHealth or (kit.get and kit.get().MaxHealth)
		local actions = def.Actions or def.actions or {}
		local dmg, time = 0, 0
		for id, a in actions do
			if type(a) == "table" and a.Cooldown == 0 and (a.Damage or 0) > 0 then
				dmg += a.Damage
				time += (a.Windup or 0) + (a.Active or a.ActiveSeconds or 0) + (a.Recovery or 0)
			end
		end
		line(class, `HP {hp}`, `combo dmg {dmg}`, `combo dps ~{time > 0 and math.floor(dmg / time) or "?"}`)
	else
		line(class, "could not load kit: " .. tostring(kit))
	end
end

print("\n== Creature types (HP, damage, armor)")
local ids = {}
for id in Wave.CreatureTypes do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	return (tonumber(a:match("%d+")) or 0) < (tonumber(b:match("%d+")) or 0)
end)
for _, id in ids do
	local c = Wave.CreatureTypes[id]
	line(id, `HP {c.MaxHealth}`, `dmg {c.Damage}`, `armor {c.ArmorPercent or 0}`, `interval {c.AttackInterval or "?"}`)
end

print("\n== Wild camps (pack HP, scaled; clear coins; XP = kills x10 + clear 40)")
for _, camp in Wild.Camps do
	local hp, count = 0, 0
	for _, g in camp.Groups do
		hp += Wave.CreatureTypes[g.Type].MaxHealth * g.Count
		count += g.Count
	end
	hp *= camp.HealthScale
	line(
		camp.Id,
		`creatures {count}`,
		`pack HP {math.floor(hp)}`,
		`dmgScale {camp.DamageScale or 1}`,
		`coins {camp.ClearCoins + count * Wild.KillCoins}`,
		`xp {count * Level.Xp.CreatureKill + Level.Xp.CampClear}`
	)
end

print("\n== Hero stat caps")
for _, s in Stats.Stats do
	line(s.Id, `+{s.PerPoint * 100}%/pt`, `cap {s.MaxPoints} = +{s.PerPoint * s.MaxPoints * 100}%`)
end

print("\n== Shop")
for id, item in Shop.Items do
	line(id, `{item.Price}c`)
end
