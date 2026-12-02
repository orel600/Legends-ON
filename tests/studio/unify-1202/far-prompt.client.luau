--!nocheck
-- QUINN, 2.12.2026. Exploit probe: trigger a ProximityPrompt from far away (execute_luau, "Client",
-- solo Play, in town). The client raises its own copy's MaxActivationDistance, turns off line of
-- sight, and holds the prompt with InputHoldBegin/End, like an exploit's "fire prompt" would.
-- Target: the Honey Bread shop (15 coins), so every success is visible as coins -15 / bread +1.
-- Results on fix/unify-1202 @be41bd6 (BEFORE BOB's prompt-distance fix):
--   control 4.0 studs:  557 -> 542 coins, bread 0 -> 1  (bought, as it should)
--   hack 18.2 studs:    no change
--   hack 40.4 studs:    no change
--   hack 72.9 studs:    no change
-- The engine already refuses the far triggers here. Studio cannot run an executor's own
-- fireproximityprompt, so a server-side distance check is still worth having as defence in depth.

local Players = game:GetService("Players")

local me = Players.LocalPlayer
local prompt = workspace.Town.Shops.Shop_HoneyBread.Loaf.ShopItemPrompt
local normalMax = prompt.MaxActivationDistance
local promptPos = prompt.Parent.Position

local function attempt(position: Vector3, label: string, hacked: boolean): string
	me.Character:PivotTo(CFrame.new(position))
	task.wait(1)
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return label .. ": no root"
	end
	prompt.MaxActivationDistance = if hacked then 100000 else normalMax
	if hacked then
		prompt.RequiresLineOfSight = false
	end
	local coins0, bread0 = me:GetAttribute("Coins"), me:GetAttribute("Item_HoneyBread")
	local ok = pcall(function()
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.2)
		prompt:InputHoldEnd()
	end)
	task.wait(1.2)
	return string.format(
		"%s dist %.1f ok=%s: coins %d->%d bread %d->%d",
		label,
		(root.Position - promptPos).Magnitude,
		tostring(ok),
		coins0,
		me:GetAttribute("Coins"),
		bread0,
		me:GetAttribute("Item_HoneyBread")
	)
end

local results = {
	attempt(Vector3.new(promptPos.X - 4, 3.3, promptPos.Z), "control near", false),
	attempt(Vector3.new(4, 3.3, promptPos.Z), "hack ~18", true),
	attempt(Vector3.new(2, 3.3, promptPos.Z - 35), "hack ~40", true),
	attempt(Vector3.new(2, 3.3, promptPos.Z + 70), "hack ~75", true),
}
prompt.MaxActivationDistance = normalMax
return results
