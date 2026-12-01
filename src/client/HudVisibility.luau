--!strict
-- HUD visibility (Gauche): while a full-screen panel is up (title screen, class select, settings),
-- the HUD ScreenGuis in UiConfig.Hud.HideWhileModal are switched off, so nothing overlaps the
-- panel on small screens. They come back when the panel closes. The only writer of their Enabled.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)

local HudVisibility = {}

local function shown(gui: Instance, guiName: string, childName: string): boolean
	local screen = gui:FindFirstChild(guiName)
	local child = if screen then screen:FindFirstChild(childName) else nil
	return child ~= nil and child:IsA("GuiObject") and child.Visible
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
end

function HudVisibility.start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	RunService.RenderStepped:Connect(function()
		local wanted = not HudVisibility.modalOpen()
		for _, name in UiConfig.Hud.HideWhileModal do
			local screen = gui:FindFirstChild(name)
			if screen and screen:IsA("ScreenGui") and screen.Enabled ~= wanted then
				screen.Enabled = wanted
			end
		end
	end)
end

return HudVisibility
