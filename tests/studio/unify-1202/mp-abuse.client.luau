--!nocheck
-- QUINN 2.12.2026, unify-1202 round. Server-authority probes, run from a CLIENT test window
-- (execute_luau, datamodel_type "Client") in a 2-player session (tools/studio-multiplayer-test.md).
-- Run it as Player2 with Player1 in the server. Test session only: it changes nothing in Edit.
-- Expected (measured 2.12 on fix/unify-1202 @07ff537): every forged call is rejected or ignored,
-- Player1's HP / coins / XP / party / stats stay the same, the far attack does 0 damage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("CoreRemotes")
local me = Players.LocalPlayer
local other = Players:FindFirstChild("Player1")
assert(other and other.Character, "needs Player1 in the server")

local function snapshot(player)
	return {
		hp = player.Character.Humanoid.Health,
		coins = player:GetAttribute("Coins"),
		xp = player:GetAttribute("Xp"),
		party = player:GetAttribute("PartyId"),
		might = player:GetAttribute("Stat_Might"),
	}
end

local before = snapshot(other)

-- 1. Forged attack ids and junk argument types at the other player.
local target = other.Character
local aim = Vector3.new(0, 0, -1)
for _, id in { "Light1", "Warrior.Light1", 12345, "../../x" } do
	pcall(function()
		remotes.AttackRequest:FireServer(id, aim, target)
	end)
	task.wait(0.3)
end
pcall(function()
	remotes.AttackRequest:FireServer(nil, "aim", {})
end)
pcall(function()
	remotes.AttackRequest:FireServer(string.rep("A", 5000), Vector3.new(0 / 0, 0, 0), target)
end)

-- 2. Acting on the other player's progress.
remotes.PartyRequest:FireServer("Accept", other.UserId)
remotes.PartyRequest:FireServer("Kick", other.UserId)
pcall(function()
	remotes.StatRequest:InvokeServer("Add", "Might", other.UserId)
end)
pcall(function()
	remotes.GearEquip:FireServer("Bloodfang") -- not owned
end)
remotes.SettingsSave:FireServer({ Music = 0 })
pcall(function()
	remotes.WaystoneTravel:FireServer("Nowhere")
end)
pcall(function()
	remotes.ReviveRequest:FireServer(target)
end)

-- 3. A real action id at a dummy 60 studs away (range check), then 4 studs away (control).
local dummy = workspace.Npcs.HeavyDummy
local hp0 = dummy:GetAttribute("Health")
me.Character:PivotTo(dummy:GetPivot() * CFrame.new(0, 0, 60))
task.wait(1)
local dir = (dummy:GetPivot().Position - me.Character:GetPivot().Position).Unit
for _ = 1, 3 do
	remotes.AttackRequest:FireServer("TankCombo1", dir, dummy)
	task.wait(1.2)
end
local hpFar = dummy:GetAttribute("Health")
me.Character:PivotTo(dummy:GetPivot() * CFrame.new(0, 0, 4))
task.wait(1)
dir = (dummy:GetPivot().Position - me.Character:GetPivot().Position).Unit
remotes.AttackRequest:FireServer("TankCombo1", dir, dummy)
task.wait(1.5)

task.wait(1)
return {
	other_before = before,
	other_after = snapshot(other),
	dummy = { start = hp0, afterFar = hpFar, afterNear = dummy:GetAttribute("Health") },
	myGearOwned = me:GetAttribute("GearOwned"),
}
