--!strict
-- Controls card (Gauche): shown the first time you hold a kit this session, hides by itself after
-- Hints.ShowSeconds; the toggle key (H) brings it back. Keys come from CombatConfig.Client and
-- WaveConfig.Run, so the card stays right when keys change. Touch players get a short line instead.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Kits = require(ReplicatedStorage.Shared.Kits)
local WaveConfig = require(ReplicatedStorage.Shared.Config.WaveConfig)
local UiKit = require(script.Parent.UiKit)

local Config = UiConfig.Hints
local Theme = UiConfig.Theme
local Client = CombatConfig.Client
local localPlayer = Players.LocalPlayer

local ControlsHints = {}

local showNow: (() -> ())? = nil

-- Shows the card until the toggle key (or this again) hides it. Used by the settings panel.
function ControlsHints.show()
	if showNow then
		showNow()
	end
end

local function lines(hasEscape: boolean, canGuard: boolean): { { string } }
	local keys = Client.KitKeys
	local list = {
		{ "Click / " .. keys.Basic.Name, "Attack" },
		{ `Hold {keys.Charge.Name}`, "Charged attack (breaks armor)" },
		{ keys.Special.Name, "Special" },
	}
	if canGuard then
		table.insert(list, { `Hold {Client.GuardKey.Name}`, "Guard" })
	end
	if hasEscape then
		table.insert(list, { keys.Escape.Name, "Dodge" })
	end
	table.insert(list, { `Hold {Client.ReviveKey.Name}`, "Revive a friend" })
	table.insert(list, { WaveConfig.Run.ReadyKey.Name, "Ready for next wave" })
	table.insert(list, { Config.ToggleKey.Name, "Show / hide this" })
	return list
end

function ControlsHints.start()
	local gui = UiKit.screen("ControlsHints")
	-- Zora 2 (Asta Part B): any touch screen gets the short touch card, even one that also reports a
	-- keyboard (the phone view showed every keyboard key)
	local touch = UserInputService.TouchEnabled

	local panel = UiKit.panel(gui, UDim2.fromOffset(Config.Width, 40), UDim2.new(0, 16, 0.5, 0), Vector2.new(0, 0.5))
	panel.Visible = false
	panel.AutomaticSize = Enum.AutomaticSize.Y
	UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = panel

	local function row(order: number, key: string, action: string)
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, 0, 0, 22)
		frame.LayoutOrder = order
		frame.Parent = panel
		local keyLabel = UiKit.label(frame, key, 16)
		keyLabel.Size = UDim2.fromScale(0.4, 1)
		keyLabel.TextXAlignment = Enum.TextXAlignment.Left
		keyLabel.TextColor3 = Theme.Gold
		local actionLabel = UiKit.label(frame, action, 15, Theme.BodyFont)
		actionLabel.Size = UDim2.fromScale(0.6, 1)
		actionLabel.Position = UDim2.fromScale(0.4, 0)
		actionLabel.TextXAlignment = Enum.TextXAlignment.Left
	end

	local function build(hasEscape: boolean, canGuard: boolean)
		for _, child in panel:GetChildren() do
			if child:IsA("Frame") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local header = UiKit.label(panel, "CONTROLS", 18)
		header.Size = UDim2.new(1, 0, 0, 24)
		header.LayoutOrder = 0
		if touch then
			-- Zora 2: there is no Heavy button on phones; sliding up from the sword button charges it.
			local line = if canGuard
				then "Slide up from ⚔️ for a heavy hit, hold 🛡️ to guard."
				else "Slide up from ⚔️ for a heavy hit."
			local text = UiKit.label(panel, "Use the buttons on the right.\n" .. line, 15, Theme.BodyFont)
			text.Size = UDim2.new(1, 0, 0, 40)
			text.TextWrapped = true
			text.LayoutOrder = 1
			return
		end
		for index, pair in lines(hasEscape, canGuard) do
			row(index, pair[1], pair[2])
		end
	end

	local hideToken = 0
	local function showFor(seconds: number?)
		panel.Visible = true
		panel.Position = UDim2.new(0, -Config.Width, 0.5, 0)
		TweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Position = UDim2.new(0, 16, 0.5, 0) })
			:Play()
		hideToken += 1
		local token = hideToken
		if seconds then
			task.delay(seconds, function()
				if token == hideToken then
					panel.Visible = false
				end
			end)
		end
	end

	build(false, true) -- a default card until a kit arrives
	showNow = function()
		showFor(if touch then Config.TouchShowSeconds else Config.ShowSeconds)
	end
	-- Zora 2: on phones a tap on the card closes it (it sits over the left-side buttons).
	panel.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			hideToken += 1
			panel.Visible = false
		end
	end)

	local shownOnce = false
	local function onKit(character: Model)
		local kit = character:GetAttribute("Kit")
		if type(kit) ~= "string" or kit == "" then
			return
		end
		local def = Kits.get(kit) :: any
		local bindings = if def then def.Bindings else nil
		build(bindings ~= nil and bindings.Escape ~= nil, def == nil or def.CanGuard ~= false)
		-- Touch screens and phone-size screens show their own buttons: no automatic card there
		-- (it covered the Menu button; Menu > Settings > Show still opens it).
		if not shownOnce and not touch and not UiKit.isTouch() and not UiKit.compact() then
			shownOnce = true
			showFor(Config.ShowSeconds)
		end
	end
	local kitConnection: RBXScriptConnection? = nil
	local function bind(character: Model)
		if kitConnection then
			kitConnection:Disconnect()
		end
		kitConnection = character:GetAttributeChangedSignal("Kit"):Connect(function()
			onKit(character)
		end)
		onKit(character)
	end
	localPlayer.CharacterAdded:Connect(bind)
	if localPlayer.Character then
		bind(localPlayer.Character)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or input.KeyCode ~= Config.ToggleKey then
			return
		end
		if panel.Visible then
			hideToken += 1
			panel.Visible = false
		else
			showFor(nil)
		end
	end)
end

return ControlsHints
