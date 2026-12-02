--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026. Prompt pass for the PromptGuard batch (28e4f0e). Run once in the CLIENT window
-- (execute_luau, "Client", solo Play, after PLAY), then call _G.qaPrompt(path, toward[, nearDist])
-- per prompt from later calls. For each prompt it:
--   1. stands 70 studs away, raises the client copy's MaxActivationDistance and holds the prompt
--      (the "fire it from across the map" exploit); expected: no state change, no server notice;
--   2. stands near (MaxActivationDistance - 2, max 6 studs) on the ground and holds it honestly;
--      expected: a state change or a server notice (StageEvent Notice / StoryEvent).
-- `toward` is a point on open ground, used to choose the side to stand on. Close modal cards (the
-- Daily Reward) first: no prompt shows while one is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local me = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("CoreRemotes")
local WATCH = {
	"Coins",
	"Wood",
	"Stone",
	"Errand",
	"ErrandReady",
	"StoryLine",
	"Bounty",
	"Pet",
	"PetsOwned",
	"Perks",
	"ForgeLevel",
	"ArmorLevel",
	"GearOwned",
	"DiscLore",
	"Item_HoneyBread",
	"GatherTool",
	"Title",
}

local function snap()
	local s = {}
	for _, k in WATCH do
		s[k] = me:GetAttribute(k)
	end
	return s
end

local function diff(a, b)
	local d = {}
	for _, k in WATCH do
		if a[k] ~= b[k] then
			table.insert(d, k .. ":" .. string.sub(tostring(a[k]), 1, 30) .. "->" .. string.sub(tostring(b[k]), 1, 30))
		end
	end
	return table.concat(d, " ")
end

local function partPos(prompt)
	local p = prompt.Parent
	while p do
		if p:IsA("BasePart") then
			return p.Position
		elseif p:IsA("Attachment") then
			return p.WorldPosition
		elseif p:IsA("Model") then
			return p:GetPivot().Position
		end
		p = p.Parent
	end
	return nil
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function standNear(pos, toward, dist)
	params.FilterDescendantsInstances = { me.Character }
	local dir = Vector3.new(toward.X - pos.X, 0, toward.Z - pos.Z)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.new(0, 0, 1)
	local spot = pos + dir * dist
	-- ground probe starts just above the prompt, so it never lands on a roof
	local ray = workspace:Raycast(Vector3.new(spot.X, pos.Y + 4, spot.Z), Vector3.new(0, -30, 0), params)
	local y = if ray then ray.Position.Y + 3 else pos.Y + 1
	me.Character:PivotTo(CFrame.new(Vector3.new(spot.X, y, spot.Z), Vector3.new(pos.X, y, pos.Z)))
	task.wait(0.9)
	local root = me.Character:FindFirstChild("HumanoidRootPart")
	return if root then root.Position - pos else Vector3.zero
end

local function hold(prompt, hacked)
	local events, conns = {}, {}
	for _, r in remotes:GetChildren() do
		if r:IsA("RemoteEvent") and r.Name ~= "CombatEvent" then
			table.insert(
				conns,
				r.OnClientEvent:Connect(function(a, b)
					local text = r.Name
					if type(a) == "string" then
						text ..= "(" .. string.sub(a, 1, 12)
						if type(b) == "string" then
							text ..= ":" .. string.sub(b, 1, 50)
						end
						text ..= ")"
					end
					table.insert(events, text)
				end)
			)
		end
	end
	local normalMax = prompt.MaxActivationDistance
	local wasEnabled = prompt.Enabled
	if hacked then
		prompt.MaxActivationDistance = 100000
		prompt.RequiresLineOfSight = false
	end
	local before = snap()
	pcall(function()
		prompt:InputHoldBegin()
		task.wait(prompt.HoldDuration + 0.25)
		prompt:InputHoldEnd()
	end)
	task.wait(1.3)
	prompt.MaxActivationDistance = normalMax
	for _, c in conns do
		c:Disconnect()
	end
	local d = diff(before, snap())
	return (if d ~= "" then d else "no state change")
		.. " | events: "
		.. (if #events > 0 then table.concat(events, ",") else "none")
		.. (if wasEnabled then "" else " | PROMPT DISABLED")
end

_G.qaPrompt = function(path, toward, nearDist)
	local prompt = workspace
	for name in string.gmatch(path, "[^%.]+") do
		prompt = prompt and prompt:FindFirstChild(name)
	end
	if not prompt then
		return path .. ": NOT FOUND"
	end
	local pos = partPos(prompt)
	toward = toward or Vector3.new(0, 0, -100)
	standNear(pos, toward, 70)
	local far = hold(prompt, true)
	local nd = nearDist or math.clamp(prompt.MaxActivationDistance - 2, 2, 6)
	local off = standNear(pos, toward, nd)
	local near = hold(prompt, false)
	return string.format(
		"%s (max %.0f)\n   FAR 70: %s\n   NEAR flat %.1f dy %.1f: %s",
		path,
		prompt.MaxActivationDistance,
		far,
		Vector3.new(off.X, 0, off.Z).Magnitude,
		off.Y,
		near
	)
end

return "prompt pass driver ready"
