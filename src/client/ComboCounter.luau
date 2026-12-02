--!strict
-- Hit combo (Gauche): your hits in a row, each within Combo.WindowSeconds of the last, shown on the
-- right side with a pop, plus a word at milestones. Also counts your kills and damage for the run
-- summary (RunScreens). Reads only the server's "Hit" CombatEvents. Cosmetic only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.Combo
local Theme = UiConfig.Theme
local localPlayer = Players.LocalPlayer

local ComboCounter = {
	-- Run stats, reset by RunScreens when a run starts.
	stats = { kills = 0, damage = 0, bestCombo = 0 },
}

function ComboCounter.resetStats()
	ComboCounter.stats.kills = 0
	ComboCounter.stats.damage = 0
	ComboCounter.stats.bestCombo = 0
end

function ComboCounter.start()
	local gui = UiKit.screen("ComboCounter")
	local holder = Instance.new("Frame")
	-- Phones: top-right, above the 1ST VIEW button, out of the centre lane (kill banners, name tags).
	local compact = UiKit.compact()
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.Position = if compact then Config.CompactPosition else Config.Position
	holder.Size = if compact then UDim2.fromOffset(150, 52) else UDim2.fromOffset(200, 80)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = gui
	local pop = UiKit.scaler(holder)

	local countSize = if compact then Config.CompactTextSize else 44
	local count = UiKit.label(holder, "", countSize)
	count.Size = UDim2.new(1, 0, 0, countSize + 4)
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.TextColor3 = Theme.Gold
	count.TextStrokeTransparency = 0.2
	local word = UiKit.label(holder, "", if compact then 16 else 22)
	word.Size = UDim2.new(1, 0, 0, if compact then 18 else 26)
	word.Position = UDim2.fromOffset(0, countSize + 4)
	word.TextXAlignment = Enum.TextXAlignment.Right

	local combo = 0
	local lastHit = -math.huge
	local wordUntil = 0

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "Hit" or type(payload) ~= "table" then
			return
		end
		local character = localPlayer.Character
		if not character or payload.attacker ~= character or payload.target == character then
			return
		end
		if typeof(payload.target) == "Instance" and Players:GetPlayerFromCharacter(payload.target) then
			return -- never count hits on players
		end
		local stats = ComboCounter.stats
		if type(payload.amount) == "number" then
			stats.damage += payload.amount
		end
		if type(payload.health) == "number" and payload.health <= 0 then
			stats.kills += 1
		end
		if payload.lingering then
			return -- burns and walls keep damage/kills but do not build the combo
		end
		local now = os.clock()
		combo = if now - lastHit <= Config.WindowSeconds then combo + 1 else 1
		lastHit = now
		stats.bestCombo = math.max(stats.bestCombo, combo)
		if combo >= Config.MinToShow then
			holder.Visible = true
			count.Text = `{combo} HITS`
			pop:pop(Config.PopScale, 0.18)
			local milestone = Config.Milestones[combo]
			if milestone then
				word.Text = milestone
				wordUntil = now + 1.5
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if holder.Visible and now - lastHit > Config.WindowSeconds then
			holder.Visible = false
			combo = 0
		end
		if now > wordUntil then
			word.Text = ""
		end
		-- Fade out over the last 40% of the window, so you see it about to drop.
		local left = 1 - (now - lastHit) / Config.WindowSeconds
		local alpha = math.clamp(left / 0.4, 0, 1)
		count.TextTransparency = 1 - alpha
	end)
end

return ComboCounter
