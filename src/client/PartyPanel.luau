--!strict
-- Party panel (PartyService on the server decides everything): a "Party" button opens a small list
-- of the players in this server with Invite buttons, your party with Leave, and an "Invite friends"
-- button (Roblox's own game-invite prompt). Invites to you pop up with Accept / Decline.
-- Placeholder look; the UI thread (Gauche) can restyle it. Player-facing text in English.

local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local Net = require(game:GetService("ReplicatedStorage").Shared.Net)

local PartyPanel = {}

type Entry = { userId: number, name: string }
type State = { members: { Entry }, invites: { Entry }, maxSize: number }

local localPlayer = Players.LocalPlayer
local state: State = { members = {}, invites = {}, maxSize = 4 }

local DARK = Color3.fromRGB(24, 22, 30)
local ACCENT = Color3.fromRGB(150, 80, 255)

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for key, value in props do
		(instance :: any)[key] = value
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

local function corner(parent: Instance)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, parent)
end

local function button(text: string, color: Color3, parent: Instance): TextButton
	local b = make("TextButton", {
		Size = UDim2.new(0, 76, 0, 28),
		BackgroundColor3 = color,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		Text = text,
		AutoButtonColor = true,
	}, parent)
	corner(b)
	return b
end

function PartyPanel.start()
	local request = Net.getEvent("PartyRequest")
	local gui = make("ScreenGui", { Name = "PartyPanel", ResetOnSpawn = false }, localPlayer:WaitForChild("PlayerGui"))

	local toggle = button("Party", ACCENT, gui)
	toggle.Position = UDim2.new(0, 12, 0, 60)

	local panel = make("Frame", {
		Position = UDim2.new(0, 12, 0, 96),
		Size = UDim2.new(0, 260, 0, 300),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.1,
		Visible = false,
	}, gui)
	corner(panel)
	local list = make("ScrollingFrame", {
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(1, -16, 1, -52),
		BackgroundTransparency = 1,
		ScrollBarThickness = 4,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local friends = button("Invite friends", Color3.fromRGB(60, 140, 90), panel)
	friends.Size = UDim2.new(0.5, -12, 0, 32)
	friends.Position = UDim2.new(0, 8, 1, -40)
	local leaveButton = button("Leave party", Color3.fromRGB(150, 50, 50), panel)
	leaveButton.Size = UDim2.new(0.5, -12, 0, 32)
	leaveButton.Position = UDim2.new(0.5, 4, 1, -40)

	-- Invite pop-up (top centre), one at a time.
	local popup = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 230),
		Size = UDim2.new(0, 300, 0, 80),
		BackgroundColor3 = DARK,
		Visible = false,
	}, gui)
	corner(popup)
	local popupText = make("TextLabel", {
		Size = UDim2.new(1, -16, 0, 34),
		Position = UDim2.new(0, 8, 0, 4),
		BackgroundTransparency = 1,
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextWrapped = true,
	}, popup)
	local acceptButton = button("Accept", Color3.fromRGB(60, 140, 90), popup)
	acceptButton.Position = UDim2.new(0.5, -84, 1, -36)
	local declineButton = button("Decline", Color3.fromRGB(150, 50, 50), popup)
	declineButton.Position = UDim2.new(0.5, 8, 1, -36)

	local function inParty(userId: number): boolean
		for _, member in state.members do
			if member.userId == userId then
				return true
			end
		end
		return false
	end

	local function row(text: string, order: number, action: string?, userId: number?)
		local frame = make("Frame", {
			Size = UDim2.new(1, 0, 0, 30),
			BackgroundTransparency = 1,
			LayoutOrder = order,
		}, list)
		make("TextLabel", {
			Size = UDim2.new(1, -84, 1, 0),
			BackgroundTransparency = 1,
			TextColor3 = Color3.new(1, 1, 1),
			Font = Enum.Font.Gotham,
			TextSize = 14,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = text,
		}, frame)
		if action and userId then
			local b = button(action, ACCENT, frame)
			b.Position = UDim2.new(1, -76, 0, 1)
			b.Activated:Connect(function()
				request:FireServer(action, userId)
				b.Text = "Sent"
				b.Active = false
			end)
		end
	end

	local function render()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local order = 0
		row(`Your party ({#state.members}/{state.maxSize})`, order)
		for i, member in state.members do
			order += 1
			row(`  {member.name}{if i == 1 and #state.members > 1 then " (leader)" else ""}`, order)
		end
		order += 1
		row("In this server", order)
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer and not inParty(player.UserId) then
				order += 1
				row(`  {player.DisplayName}`, order, "Invite", player.UserId)
			end
		end
		leaveButton.Visible = #state.members > 1
		local pending = state.invites[1]
		popup.Visible = pending ~= nil
		if pending then
			popupText.Text = `{pending.name} invites you to their party`
		end
	end

	toggle.Activated:Connect(function()
		panel.Visible = not panel.Visible
		render()
	end)
	leaveButton.Activated:Connect(function()
		request:FireServer("Leave")
	end)
	acceptButton.Activated:Connect(function()
		local pending = state.invites[1]
		if pending then
			request:FireServer("Accept", pending.userId)
		end
	end)
	declineButton.Activated:Connect(function()
		local pending = state.invites[1]
		if pending then
			request:FireServer("Decline", pending.userId)
		end
	end)
	friends.Activated:Connect(function()
		pcall(function()
			if SocialService:CanSendGameInviteAsync(localPlayer) then
				SocialService:PromptGameInvite(localPlayer)
			end
		end)
	end)

	Net.getEvent("PartyState").OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or type(payload.members) ~= "table" or type(payload.invites) ~= "table" then
			return
		end
		state = {
			members = payload.members,
			invites = payload.invites,
			maxSize = if type(payload.maxSize) == "number" then payload.maxSize else 4,
		}
		render()
	end)
	Players.PlayerAdded:Connect(render)
	Players.PlayerRemoving:Connect(function()
		task.defer(render)
	end)
	render()
	request:FireServer("Sync")
end

return PartyPanel
