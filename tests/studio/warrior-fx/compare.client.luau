--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 3.12.2026. Same combat script on main and on feat/warrior-fx, for a numbers-unchanged check.
-- Client (execute_luau "Client"), solo Play, after: /dbg kit warrior, /dbg stage start 1, /dbg freeze,
-- /dbg killall, /dbg dummy, and _G.dummy set to the TrainingDummy, the player 4.5 studs from it.
-- Counts every CombatEvent kind the client receives, and keeps the first Hit / Parried payload keys.
-- Result in _G.cmp when _G.cmp.done.

local RS = game:GetService("ReplicatedStorage")
local remotes = RS:WaitForChild("CoreRemotes")
local me = game:GetService("Players").LocalPlayer
local ch = game:GetService("TextChatService").TextChannels.RBXGeneral
local function dbg(t)
	task.spawn(function()
		pcall(ch.SendAsync, ch, t)
	end)
end

local cmp = { kinds = {}, keys = {}, phases = {}, done = false }
_G.cmp = cmp
local phase = "start"
local conn = remotes.CombatEvent.OnClientEvent:Connect(function(kind, payload)
	local k = phase .. ":" .. tostring(kind)
	cmp.kinds[k] = (cmp.kinds[k] or 0) + 1
	if (kind == "Hit" or kind == "Parried") and type(payload) == "table" and not cmp.keys[kind] then
		local list = {}
		for key, value in payload do
			table.insert(list, key .. "=" .. (if typeof(value) == "Instance" then value.Name else tostring(value)))
		end
		table.sort(list)
		cmp.keys[kind] = table.concat(list, " ")
	end
end)

local function dir()
	local r = me.Character.HumanoidRootPart
	return ((_G.dummy:GetPivot().Position - r.Position) * Vector3.new(1, 0, 1)).Unit
end

task.spawn(function()
	dbg("/dbg hp 120")
	task.wait(1)
	phase = "combo"
	for _ = 1, 3 do
		remotes.AttackRequest:FireServer("WarriorCombo1", dir())
		task.wait(0.8)
	end
	task.wait(1)
	phase = "charge"
	remotes.ChargeRequest:FireServer("Start", "WarriorCharge", dir())
	task.wait(1.1)
	remotes.ChargeRequest:FireServer("Release", dir())
	task.wait(2)
	-- the dummy swings W10_Attack: one plain hit, one guarded hit, one parry
	phase = "taken"
	dbg("/dbg dummyloop W10_Attack 3")
	task.wait(2.9) -- one plain hit lands about 0.8 s after each loop start
	phase = "guarded"
	remotes.GuardRequest:FireServer("Start")
	task.wait(3)
	remotes.GuardRequest:FireServer("Stop")
	phase = "parry"
	local d = _G.dummy
	local c = d:GetAttributeChangedSignal("ActionState"):Connect(function()
		if d:GetAttribute("ActionState") == "Windup" then
			task.delay(0.5, function()
				remotes.GuardRequest:FireServer("Start")
				task.delay(0.6, function()
					remotes.GuardRequest:FireServer("Stop")
				end)
			end)
		end
	end)
	task.wait(3.2)
	c:Disconnect()
	dbg("/dbg dummystop")
	task.wait(1)
	conn:Disconnect()
	cmp.done = true
end)

return "compare running"
