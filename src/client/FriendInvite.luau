--!strict
-- Friends bonus HUD (Nir 30.11): Roblox's own "Invite friend" button (SocialService:PromptGameInvite)
-- and a small "Friend bonus +10%" badge while the server's FriendBonus attribute is on.
-- Numbers and text in FriendConfig. The button only shows where Roblox allows invites.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local FriendConfig = require(ReplicatedStorage.Shared.Config.FriendConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local player = Players.LocalPlayer

local FriendInvite = {}

local function canInvite(): boolean
	local ok, result = pcall(function()
		return SocialService:CanSendGameInvitePromptAsync(player)
	end)
	return ok and result == true
end

function FriendInvite.start()
	local gui = UiKit.screen("FriendInvite", 9)
	local cfg = FriendConfig.Button

	local button = Instance.new("TextButton")
	button.Name = "Invite"
	button.Size = cfg.Size
	button.Position = cfg.Position
	button.BackgroundColor3 = Theme.PanelColor
	button.BackgroundTransparency = 0.2
	button.Font = Theme.Font
	button.TextSize = 18
	button.TextColor3 = Theme.TextColor
	button.Text = cfg.Text
	button.Visible = false
	UiKit.corner(button, 6)
	UiKit.stroke(button)
	button.Parent = gui

	local badge = UiKit.label(gui, FriendConfig.Badge.Text, 14)
	badge.Name = "Badge"
	badge.AnchorPoint = Vector2.zero
	badge.Position = FriendConfig.Badge.Position
	badge.Size = FriendConfig.Badge.Size
	badge.TextColor3 = Theme.Gold
	badge.TextXAlignment = Enum.TextXAlignment.Left
	badge.Visible = false

	local busy = false
	button.Activated:Connect(function()
		if busy or not canInvite() then
			return
		end
		busy = true
		pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		task.delay(cfg.ClickCooldown, function()
			busy = false
		end)
	end)

	local function showBadge()
		badge.Visible = player:GetAttribute(FriendConfig.Attribute) == true
	end
	player:GetAttributeChangedSignal(FriendConfig.Attribute):Connect(showBadge)
	showBadge()

	task.spawn(function()
		button.Visible = canInvite()
	end)
end

return FriendInvite
