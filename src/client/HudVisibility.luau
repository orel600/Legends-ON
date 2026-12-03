--!strict
-- HUD visibility (Gauche): while a full-screen panel is up (title screen, class select, settings),
-- the HUD ScreenGuis in UiConfig.Hud.HideWhileModal are switched off, so nothing overlaps the
-- panel on small screens. They come back when the panel closes. The only writer of their Enabled.
-- Every other ScreenGui is also switched off while the modal is up, and back on after.
-- Phones also hide UiConfig.Tutorial.HideOnPhoneUntilDone until the first-time tutorial is done.
-- Quest lines (Hud.HideUnderTopBanner) step aside while the boss bar or a chapter banner shows,
-- and (Hud.HideUnderSideCard) while the forge or shop card is open.
-- The Menu / Class / Skills / Book / Gear / Map buttons (Hud.HideUnderDailyCard) step aside while
-- the daily reward card is open.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit)

local HudVisibility = {}

local function shown(gui: Instance, guiName: string, childName: string): boolean
	local screen = gui:FindFirstChild(guiName)
	local child = if screen then screen:FindFirstChild(childName) else nil
	return child ~= nil and child:IsA("GuiObject") and child.Visible
end

-- Playtest 3.12: "DOUBLE KILL" (KillJuice) landed on the quest lines on a phone. Its banners fade by
-- text transparency, so "showing" = not (nearly) see-through.
local function juiceBannerShown(gui: Instance, name: string): boolean
	local screen = gui:FindFirstChild("KillJuice")
	local label = if screen then screen:FindFirstChild(name) else nil
	return label ~= nil and label:IsA("TextLabel") and label.Text ~= "" and label.TextTransparency < 0.9
end

-- The "NEW SKILL!" card (SkillLoadout): its holder frame stays on screen, empty, between toasts, so
-- look for the card itself.
local function skillToastUp(gui: Instance): boolean
	local screen = gui:FindFirstChild("SkillToast")
	local holder = if screen then screen:FindFirstChild("NewSkillHolder") else nil
	return holder ~= nil and holder:FindFirstChild("NewSkill") ~= nil
end

-- True while a panel that should have the screen to itself is open.
function HudVisibility.modalOpen(): boolean
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return false
	end
	return gui:FindFirstChild("TitleScreen") ~= nil
		or shown(gui, "CharacterSelect", "Panel")
		or shown(gui, "SettingsPanel", "Panel")
		or shown(gui, "SkillLoadout", "Panel")
		or shown(gui, "LegendsBook", "Panel")
		or shown(gui, "GearBag", "Panel")
		or shown(gui, "StatsPanel", "Panel")
		or shown(gui, "WorldMap", "Panel")
end

-- Guis that stay on while a modal is up: the modal itself (any ScreenGui whose "Panel" is showing),
-- the title screen, and the settings gui while the title is up (its button sits on the title).
local function keepDuringModal(gui: Instance, screen: ScreenGui): boolean
	if screen.Name == "TitleScreen" then
		return true
	end
	if screen.Name == "SettingsPanel" and gui:FindFirstChild("TitleScreen") then
		return true
	end
	local panel = screen:FindFirstChild("Panel")
	return panel ~= nil and panel:IsA("GuiObject") and panel.Visible
end

local started = false

-- Safe to call more than once (TitleScreen calls it early, so nothing shows over the title while
-- the rest of the client is still starting).
function HudVisibility.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui")
	local underBanner: { [string]: boolean } = {}
	for _, name in UiConfig.Hud.HideUnderTopBanner do
		underBanner[name] = true
	end
	local underCard: { [string]: boolean } = {}
	for _, name in UiConfig.Hud.HideUnderSideCard do
		underCard[name] = true
	end
	local function sideCardOpen(): boolean
		-- only the card frame itself (named "SideCard"): the ShopCard gui also holds the always-on pocket
		-- tiles (Healing Draught, Honey Bread), which must not count (Asta 3, PR #141)
		for _, name in UiConfig.Hud.SideCards do
			if shown(gui, name, "SideCard") then
				return true
			end
		end
		return false
	end
	local underStory: { [string]: boolean } = {}
	for _, name in UiConfig.Hud.HideUnderStoryLine do
		underStory[name] = true
	end
	local storyHeldUntil = 0
	local hideUntilDone: { [string]: boolean } = {}
	for _, name in UiConfig.Tutorial.HideOnPhoneUntilDone do
		hideUntilDone[name] = true
	end
	-- Everything else this hid while a modal was up (touch combat buttons, the camera toggle, Roblox's
	-- jump button, the Menu button, any new HUD), switched back on when it closes (audit 30.11: the
	-- buttons drew over the class cards on phones).
	local hiddenByModal: { [ScreenGui]: boolean } = {}
	-- The menu-button guis switched off under the daily card, switched back on when it closes.
	local hiddenByDaily: { [ScreenGui]: boolean } = {}
	RunService.RenderStepped:Connect(function()
		local modal = HudVisibility.modalOpen()
		local step = player:GetAttribute("TutorialStep")
		local learning = UiKit.compact() and type(step) == "number" and step < UiConfig.Tutorial.DoneStep
		local banner = UiKit.guiShown("BossBar")
			or shown(gui, "StoryCard", "Banner")
			or juiceBannerShown(gui, "StreakBanner")
			or juiceBannerShown(gui, "SlainBanner")
		local card = sideCardOpen()
		-- the "NEW SKILL!" toast wins too (Asta 3, v138: it sat on the shop card's title)
		if shown(gui, "StoryCard", "Line") or shown(gui, "StoryCard", "Banner") or skillToastUp(gui) then
			storyHeldUntil = os.clock() + UiConfig.Hud.StoryHoldSeconds
		end
		local storyLine = os.clock() < storyHeldUntil
		local shopGui = gui:FindFirstChild("ShopCard")
		local supplies = if shopGui then shopGui:FindFirstChild("Supplies") else nil
		if supplies and supplies:IsA("GuiObject") and supplies.Visible == card then
			supplies.Visible = not card
		end
		for _, name in UiConfig.Hud.HideWhileModal do
			local wanted = not modal
				and not (learning and hideUntilDone[name])
				and not (banner and underBanner[name])
				and not (card and underCard[name])
				and not (storyLine and underStory[name])
			local screen = gui:FindFirstChild(name)
			if screen and screen:IsA("ScreenGui") and screen.Enabled ~= wanted then
				screen.Enabled = wanted
			end
		end
		if not modal and shown(gui, "DailyCard", "Card") then
			for _, name in UiConfig.Hud.HideUnderDailyCard do
				local screen = gui:FindFirstChild(name)
				if screen and screen:IsA("ScreenGui") and screen.Enabled and not keepDuringModal(gui, screen) then
					screen.Enabled = false
					hiddenByDaily[screen] = true
				end
			end
		elseif next(hiddenByDaily) then
			for screen in hiddenByDaily do
				if screen.Parent then
					screen.Enabled = true
				end
			end
			table.clear(hiddenByDaily)
		end
		if modal then
			for _, child in gui:GetChildren() do
				if child:IsA("ScreenGui") and child.Enabled and not keepDuringModal(gui, child) then
					child.Enabled = false
					hiddenByModal[child] = true
				end
			end
		elseif next(hiddenByModal) then
			for screen in hiddenByModal do
				if screen.Parent then
					screen.Enabled = true
				end
			end
			table.clear(hiddenByModal)
		end
	end)
end

return HudVisibility
