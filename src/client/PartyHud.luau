--!strict
-- Party UI (Gauche) for Vanessa's PartyService. The server decides everything; this only shows
-- PartyState and sends PartyRequest intents:
--   ("Invite", userId) | ("Accept", inviterUserId) | ("Decline", inviterUserId) | ("Kick", userId)
--   | ("Leave") | ("Sync")
-- PartyState (server -> me): { members = {{userId, name}} leader first, invites = {{userId, name}},
-- maxSize }. Ready = standing on a stage pad: each player's "OnPad" attribute (> 0).
--   * "Party" button (top-left, next to Class) with a badge for pending invites.
--   * Party panel: your party (crown = leader, tick = on the pad, Kick for the leader), Leave,
--     the players in this server with Invite, and "Invite friends" (Roblox's own invite prompt).
--   * Invite popup with Accept / Decline.
--   * A small party list under the top-left buttons while you are in a party, out of runs.
-- Dormant if this build has no PartyRequest remote (so it never breaks a build without parties).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")

local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)
local RunView = require(script.Parent.RunView)

local Theme = UiConfig.Theme
local READY = Color3.fromRGB(110, 220, 120)
local WIDTH = 300

type Entry = { userId: number, name: string }
type State = { members: { Entry }, invites: { Entry }, maxSize: number }

local PartyHud = {}

local function button(parent: Instance, text: string, color: Color3, size: UDim2?): TextButton
	local b = Instance.new("TextButton")
	b.Size = size or UDim2.fromOffset(72, 28)
	b.BackgroundColor3 = color
	b.AutoButtonColor = true
	b.Font = Theme.BodyFont
	b.TextSize = 14
	b.TextColor3 = Theme.TextColor
	b.Text = text
	UiKit.corner(b, 6)
	b.Parent = parent
	return b
end

local function onPad(userId: number): boolean
	local player = Players:GetPlayerByUserId(userId)
	local value = if player then player:GetAttribute("OnPad") else nil
	return type(value) == "number" and value > 0
end

local function inLobby(): boolean
	local state = RunView.state()
	return state == nil or state == "Idle" or state == "Won"
end

-- Opens / closes the party panel (the phone Menu sheet calls this; set in start).
function PartyHud.toggle() end

function PartyHud.start()
	local remotes = NetworkConfig.Remotes :: any
	if not remotes.PartyRequest or not remotes.PartyState then
		return -- no party system in this build
	end
	local request = Net.getEvent("PartyRequest")
	local localPlayer = Players.LocalPlayer
	local state: State = { members = {}, invites = {}, maxSize = 4 }

	local function send(...: any)
		local args = table.pack(...)
		pcall(function()
			request:FireServer(table.unpack(args, 1, args.n))
		end)
	end

	local gui = UiKit.screen("PartyHud", 9)
	local compact = UiKit.compact()

	-- "Party" button with an invite badge (right of Menu 12..82 and Class 90..210).
	local open = button(gui, "Party", Theme.PanelColor, UDim2.fromOffset(100, 44))
	open.Position = UDim2.fromOffset(218, 60)
	open.Font = Theme.Font
	open.TextSize = 18
	open.BackgroundTransparency = 0.2
	UiKit.stroke(open)
	local badge = UiKit.label(open, "", 14)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -4, 0, 4)
	badge.Size = UDim2.fromOffset(22, 22)
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Theme.Red
	badge.Visible = false
	UiKit.corner(badge, 11)

	-- Panel.
	local panel = UiKit.panel(gui, UDim2.fromOffset(WIDTH, 40), UDim2.fromOffset(16, 112), Vector2.zero)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundTransparency = 0.08
	panel.Visible = false
	UiKit.scaler(panel)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 12)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = panel

	-- Invite popup.
	local popup = UiKit.panel(gui, UDim2.fromOffset(360, 110), UDim2.new(0.5, 0, 0, 120), Vector2.new(0.5, 0))
	popup.Visible = false
	popup.BackgroundTransparency = 0.05
	local popupStroke = popup:FindFirstChildOfClass("UIStroke")
	if popupStroke then
		popupStroke.Color = Theme.Gold
		popupStroke.Transparency = 0
	end
	local popupPop = UiKit.scaler(popup)
	local popupText = UiKit.label(popup, "", 18, Theme.BodyFont)
	popupText.Size = UDim2.new(1, -20, 0, 50)
	popupText.Position = UDim2.fromOffset(10, 6)
	popupText.TextWrapped = true
	local accept = button(popup, "Join", Color3.fromRGB(60, 140, 70), UDim2.fromOffset(120, 36))
	accept.Position = UDim2.new(0.5, -128, 1, -46)
	local decline = button(popup, "No thanks", Color3.fromRGB(110, 50, 50), UDim2.fromOffset(120, 36))
	decline.Position = UDim2.new(0.5, 8, 1, -46)
	local popupFor: number? = nil
	local seenInvites: { [number]: boolean } = {}

	-- Small party list (in a party, in the lobby, panel closed).
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Position = UDim2.fromOffset(16, 112)
	strip.Size = UDim2.fromOffset(200, 20)
	strip.AutomaticSize = Enum.AutomaticSize.Y
	strip.Visible = false
	strip.Parent = gui
	UiKit.scaler(strip)
	local stripLayout = Instance.new("UIListLayout")
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Padding = UDim.new(0, 2)
	stripLayout.Parent = strip

	local function clear(parent: Instance)
		for _, child in parent:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function header(text: string, order: number)
		local label = UiKit.label(panel, text, 15)
		label.Size = UDim2.new(1, 0, 0, 20)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = Theme.Gold
		label.LayoutOrder = order
	end

	local function row(order: number): Frame
		local frame = Instance.new("Frame")
		frame.BackgroundColor3 = Theme.RowColor
		frame.BackgroundTransparency = 0.2
		frame.BorderSizePixel = 0
		frame.Size = UDim2.new(1, 0, 0, 34)
		frame.LayoutOrder = order
		UiKit.corner(frame, 6)
		frame.Parent = panel
		return frame
	end

	local function rebuild()
		clear(panel)
		local members = state.members
		local leaderId = if members[1] then members[1].userId else nil
		local iLead = leaderId == localPlayer.UserId
		local memberIds: { [number]: boolean } = {}
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end

		-- Bug hunt 6.12: alone in a party it showed "[Leader] you" and a red "Leave party". One member
		-- (you) reads as playing solo: no member row, no Leave button.
		local solo = #members <= 1
		header(if solo then "YOUR PARTY" else `YOUR PARTY ({#members}/{state.maxSize})`, nextOrder())
		if solo then
			local solo = UiKit.label(panel, "Playing solo. Invite someone below!", 14, Theme.BodyFont)
			solo.Size = UDim2.new(1, 0, 0, 20)
			solo.TextXAlignment = Enum.TextXAlignment.Left
			solo.LayoutOrder = nextOrder()
		end
		for _, member in members do
			memberIds[member.userId] = true
			if solo then
				continue
			end
			local r = row(nextOrder())
			local isLeader = member.userId == leaderId
			local ready = onPad(member.userId)
			local name = UiKit.label(
				r,
				`{if isLeader then "[Leader] " else ""}{member.name}{if member.userId == localPlayer.UserId
					then " (you)"
					else ""}`,
				14,
				Theme.BodyFont
			)
			name.Size = UDim2.new(1, -110, 1, 0)
			name.Position = UDim2.fromOffset(10, 0)
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextColor3 = if isLeader then Theme.Gold else Theme.TextColor
			local tick = UiKit.label(r, if ready then "READY" else "in town", 12)
			tick.Size = UDim2.fromOffset(60, 34)
			tick.Position = UDim2.new(1, -100, 0, 0)
			tick.TextColor3 = if ready then READY else Theme.MutedText
			if iLead and member.userId ~= localPlayer.UserId then
				local kick = button(r, "Kick", Color3.fromRGB(110, 50, 50), UDim2.fromOffset(40, 24))
				kick.Position = UDim2.new(1, -44, 0, 5)
				kick.Activated:Connect(function()
					send("Kick", member.userId)
				end)
			end
		end
		if not solo then
			local leave = button(panel, "Leave party", Color3.fromRGB(110, 50, 50), UDim2.new(1, 0, 0, 30))
			leave.LayoutOrder = nextOrder()
			leave.Activated:Connect(function()
				send("Leave")
			end)
		end

		header("PLAYERS HERE", nextOrder())
		local full = #members >= state.maxSize
		local anyone = false
		for _, player in Players:GetPlayers() do
			if player ~= localPlayer and not memberIds[player.UserId] then
				anyone = true
				local r = row(nextOrder())
				local name = UiKit.label(r, player.DisplayName, 14, Theme.BodyFont)
				name.Size = UDim2.new(1, -90, 1, 0)
				name.Position = UDim2.fromOffset(10, 0)
				name.TextXAlignment = Enum.TextXAlignment.Left
				local invite = button(r, "Invite", Color3.fromRGB(150, 110, 30), UDim2.fromOffset(70, 24))
				invite.Position = UDim2.new(1, -76, 0, 5)
				invite.Visible = not full
				invite.Activated:Connect(function()
					send("Invite", player.UserId)
					invite.Text = "Sent"
					invite.AutoButtonColor = false
					MusicDirector.playUi("Whoosh")
				end)
			end
		end
		if not anyone then
			local none = UiKit.label(panel, "Nobody else in this server yet.", 14, Theme.BodyFont)
			none.Size = UDim2.new(1, 0, 0, 20)
			none.TextXAlignment = Enum.TextXAlignment.Left
			none.LayoutOrder = nextOrder()
		end
		local friends =
			button(panel, "Invite friends to this game", Color3.fromRGB(70, 90, 160), UDim2.new(1, 0, 0, 32))
		friends.LayoutOrder = nextOrder()
		friends.Activated:Connect(function()
			pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
		end)
		local close = button(panel, "Close", Theme.Buttons.Plain, UDim2.new(1, 0, 0, 30))
		close.LayoutOrder = nextOrder()
		close.Activated:Connect(function()
			panel.Visible = false
		end)

		-- Small list.
		clear(strip)
		for index, member in members do
			local ready = onPad(member.userId)
			local line = UiKit.label(
				strip,
				`{if ready then "+" else "-"} {member.name}{if index == 1 then " *" else ""}`,
				14,
				Theme.BodyFont
			)
			line.Size = UDim2.new(1, 0, 0, 18)
			line.TextXAlignment = Enum.TextXAlignment.Left
			line.TextColor3 = if ready then READY else Theme.TextColor
			line.LayoutOrder = index
		end

		-- Invites.
		badge.Text = tostring(#state.invites)
		badge.Visible = #state.invites > 0
		local stillPending: { [number]: boolean } = {}
		for _, invite in state.invites do
			stillPending[invite.userId] = true
		end
		if popupFor and not stillPending[popupFor] then
			popup.Visible = false
			popupFor = nil
		end
		if not popupFor then
			for _, invite in state.invites do
				if not seenInvites[invite.userId] then
					seenInvites[invite.userId] = true
					popupFor = invite.userId
					popupText.Text = `{invite.name} invited you to their party!`
					popup.Visible = true
					popupPop:pop(0.7, 0.3)
					MusicDirector.playUi("LevelUp")
					break
				end
			end
		end
		for userId in seenInvites do
			if not stillPending[userId] then
				seenInvites[userId] = nil -- a new invite from them later pops again
			end
		end
	end

	accept.Activated:Connect(function()
		if popupFor then
			send("Accept", popupFor)
		end
		popup.Visible = false
		popupFor = nil
	end)
	decline.Activated:Connect(function()
		if popupFor then
			send("Decline", popupFor)
		end
		popup.Visible = false
		popupFor = nil
	end)
	local function toggle()
		panel.Visible = not panel.Visible and inLobby()
		if panel.Visible then
			table.clear(seenInvites) -- a pending invite you closed pops again
			rebuild()
			MusicDirector.playUi("Whoosh")
		end
	end
	PartyHud.toggle = toggle
	open.Activated:Connect(toggle)

	Net.getEvent("PartyState").OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		state = {
			members = if type(payload.members) == "table" then payload.members else {},
			invites = if type(payload.invites) == "table" then payload.invites else {},
			maxSize = if type(payload.maxSize) == "number" then payload.maxSize else 4,
		}
		rebuild()
	end)
	Players.PlayerAdded:Connect(rebuild)
	Players.PlayerRemoving:Connect(function()
		task.defer(rebuild)
	end)

	-- Ready ticks follow OnPad: rebuild only when someone's tick changed.
	local lastTicks = ""
	local nextRefresh = 0
	RunService.Heartbeat:Connect(function()
		local lobby = inLobby()
		-- Phones: the Party button lives in the Menu sheet and the member strip stays hidden.
		open.Visible = lobby and not compact
		if not lobby then
			panel.Visible = false
		end
		strip.Visible = lobby and not compact and not panel.Visible and #state.members > 0
		if os.clock() >= nextRefresh and (panel.Visible or strip.Visible) then
			nextRefresh = os.clock() + 0.5
			local ticks = {}
			for _, member in state.members do
				table.insert(ticks, if onPad(member.userId) then "1" else "0")
			end
			local signature = table.concat(ticks)
			if signature ~= lastTicks then
				lastTicks = signature
				rebuild()
			end
		end
	end)

	send("Sync")
	rebuild()
end

return PartyHud
