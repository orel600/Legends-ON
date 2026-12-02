--!strict
-- "Was this player really standing at that prompt?" - the server's own answer.
--
-- A ProximityPrompt is a CLIENT thing. Roblox does NOT check MaxActivationDistance, HoldDuration,
-- RequiresLineOfSight or Enabled on the server, and fireproximityprompt(prompt) triggers any prompt
-- in the world from anywhere, instantly and as often as asked. So a Triggered handler that gives,
-- takes or changes anything has no proof of its own: before this, a wild Find errand could be
-- completed from inside town, the whole gather bag sold from the far side of the map, gear crafted
-- away from the Armory and the server's difficulty flipped for everyone from any corner of the world
-- (code review, 2.12). WorldDiscoveryService already did this right; this is that check, in one
-- place, for every other prompt.
--
-- Use it as the first line of every Triggered handler:
--   prompt.Triggered:Connect(function(player: Player)
--       if not PromptGuard.allow(player, prompt) then
--           return
--       end
--       ...
--   end)
-- A false is silent on purpose: an honest client never gets here, because it only shows the prompt
-- when it is genuinely in range.

local PromptGuard = {}

local Settings = {
	-- On top of the prompt's OWN MaxActivationDistance, which is the real range: enough slack for
	-- lag, a big prop whose pivot is not where it looks, and standing on a step beside it.
	ReachSlackStuds = 8,
	-- Height between the player's root and the prompt. Stops claiming something up a climb (a tower
	-- top, a chest on a ledge) from the ground below it, which flat distance alone allows.
	ReachHeightStuds = 10,
	-- A prompt whose MaxActivationDistance was never set (0) still gets a sane range.
	FallbackDistanceStuds = 10,
}

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function alive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Where the prompt actually is. A prompt parented to an Attachment or to something unexpected is
-- read through its nearest BasePart ancestor, so a sign or a model pivot still gives a position.
local function positionOf(prompt: ProximityPrompt): Vector3?
	local parent = prompt.Parent
	while parent do
		if parent:IsA("BasePart") then
			return parent.Position
		elseif parent:IsA("Attachment") then
			return parent.WorldPosition
		elseif parent:IsA("Model") then
			return parent:GetPivot().Position
		end
		parent = parent.Parent
	end
	return nil
end

-- May this player act on this prompt right now? Alive, and close enough to have used it.
function PromptGuard.allow(player: Player, prompt: ProximityPrompt): boolean
	local root = rootOf(player)
	local at = positionOf(prompt)
	if not root or not at or not alive(player) then
		return false
	end
	local range = if prompt.MaxActivationDistance > 0
		then prompt.MaxActivationDistance
		else Settings.FallbackDistanceStuds
	local offset = root.Position - at
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= range + Settings.ReachSlackStuds
		and math.abs(offset.Y) <= Settings.ReachHeightStuds
end

return PromptGuard
