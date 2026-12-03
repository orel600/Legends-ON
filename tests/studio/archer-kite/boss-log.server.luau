--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026. Server-side logger for the archer kite run (execute_luau, "Server").
-- Start it right after "/dbg wave 10"; it notes the moment wave 10 starts (Stage_State = "Wave",
-- Stage_Wave = 10), samples the boss's health every second, and counts every boss action start from
-- the "[State] W10: Idle -> Windup (<action>)" log lines (the leap and the charge show up there).
-- Poll _G.bossLog from later calls.

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local log = {
	waveStart = nil,
	samples = {},
	actions = {},
	actionTimes = {},
	combat = {},
	done = false,
}
_G.bossLog = log

local function now()
	return workspace:GetServerTimeNow()
end

LogService.MessageOut:Connect(function(message)
	local action = string.match(message, "%[State%] W10: %a+ %-> Windup %(([%w_]+)%)")
	if action then
		log.actions[action] = (log.actions[action] or 0) + 1
		if #log.actionTimes < 80 then
			table.insert(log.actionTimes, string.format("%.1f %s", now() - (log.waveStart or now()), action))
		end
	end
	if string.find(message, "attacker=W10", 1, true) or string.find(message, "net", 1, true) then
		if #log.combat < 60 then
			table.insert(
				log.combat,
				string.format("%.1f %s", now() - (log.waveStart or now()), string.sub(message, 1, 140))
			)
		end
	end
end)

task.spawn(function()
	while not log.done do
		if
			not log.waveStart
			and ReplicatedStorage:GetAttribute("Stage_State") == "Wave"
			and ReplicatedStorage:GetAttribute("Stage_Wave") == 10
		then
			log.waveStart = now()
		end
		local folder = workspace:FindFirstChild("Creatures")
		local boss = folder and folder:FindFirstChild("W10")
		if log.waveStart then
			local hp = boss and boss:GetAttribute("Health") or 0
			table.insert(log.samples, string.format("%d:%d", math.floor(now() - log.waveStart), hp))
			if (not boss or hp <= 0) and not log.deadAt then
				log.deadAt = now() - log.waveStart
			end
			if log.deadAt or now() - log.waveStart > 320 then
				log.done = true
			end
		end
		task.wait(1)
	end
end)

return "boss logger started"
