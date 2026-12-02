--!strict
-- The "Start over" card: the client half of the test-place save reset (StartOverService).
-- It decides nothing. The server says whether the button may show at all, issues a one-time token
-- for the first tap, and refuses anything it did not allow; this module only shows what is about to
-- be lost and sends the second tap back with that token.
-- Opened from the Settings panel's "Fresh save" row, which is hidden unless the server allows it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StartOverConfig = require(ReplicatedStorage.Shared.Config.StartOverConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local WIDTH = 380

local StartOver = {}

type Card = { gui: ScreenGui, dim: Frame, body: TextLabel, yes: TextButton, no: TextButton }

local listeners: { (boolean) -> () } = {}
local request: RemoteEvent? = nil
local card: Card? = nil
local token: string? = nil -- the one the server just issued; cleared the moment it is used
local expiryThread: thread? = nil

local function button(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
	b.AutoButtonColor = true
	b.Font = Theme.Font
	b.TextSize = 18
	b.TextColor3 = Theme.TextColor
	b.Text = text
	b.TextWrapped = true
	UiKit.corner(b, 8)
	b.Parent = parent
	return b
end

function StartOver.close()
	if card then
		card.dim.Visible = false
	end
end

-- Built once, on the first open: one panel, one connection per button, reused after that.
local function panel(): Card
	local made = card
	if made then
		return made
	end
	local gui = UiKit.screen("StartOverCard", 60) -- above the settings panel (25)
	local dim = Instance.new("Frame")
	-- "Panel", because that is the name HudVisibility looks for to leave a gui alone while a modal
	-- (the title screen, the settings panel) is up. Without it the card was switched off from the
	-- title screen: the server had issued its token and nothing appeared (QUINN).
	dim.Name = "Panel"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Visible = false
	dim.Parent = gui

	local p = UiKit.panel(dim, UDim2.fromOffset(WIDTH, 352), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	p.BackgroundTransparency = 0.02
	UiKit.scaler(p)

	local title = UiKit.label(p, StartOverConfig.CardTitle, 26)
	title.Size = UDim2.new(1, 0, 0, 40)
	title.Position = UDim2.fromOffset(0, 12)
	title.TextColor3 = Theme.Gold

	local body = UiKit.label(p, StartOverConfig.CardBody, 16, Theme.BodyFont)
	body.Size = UDim2.new(1, -32, 0, 184)
	body.Position = UDim2.fromOffset(16, 56)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top

	local yes = button(p, StartOverConfig.YesText, UDim2.new(1, -32, 0, 48), UDim2.fromOffset(16, 248))
	yes.BackgroundColor3 = Color3.fromRGB(150, 60, 50)
	local no = button(p, StartOverConfig.NoText, UDim2.new(1, -32, 0, 40), UDim2.fromOffset(16, 304))

	-- The second tap. The token is spent here, so a card left open can never send it twice.
	yes.Activated:Connect(function()
		local spent = token
		token = nil
		StartOver.close()
		if spent and request then
			request:FireServer("Confirm", spent)
		end
	end)
	no.Activated:Connect(function()
		token = nil
		StartOver.close()
	end)

	made = { gui = gui, dim = dim, body = body, yes = yes, no = no }
	card = made
	return made
end

local function show(text: string, withYes: boolean)
	local made = panel()
	made.body.Text = text
	made.yes.Visible = withYes
	made.no.Text = if withYes then StartOverConfig.NoText else "Close"
	made.dim.Visible = true
	-- HudVisibility switches every other gui off while a modal is up and only switches them back
	-- when the modal closes, so making the frame visible is not enough: the gui itself has to come
	-- back on here. From the next frame "Panel" above keeps it on.
	made.gui.Enabled = true
	MusicDirector.playUi("Whoosh")
end

-- True when the server has allowed this player the button (a Player attribute it sets after the
-- save loads; nil before that).
local function allowed(): boolean
	return Players.LocalPlayer:GetAttribute(StartOverConfig.AllowedAttribute) == true
end

local function broadcast()
	local now = allowed()
	for _, callback in listeners do
		callback(now)
	end
end

-- Called with the answer now, and again whenever the server changes it.
function StartOver.onAvailable(callback: (boolean) -> ())
	table.insert(listeners, callback)
	callback(allowed())
end

-- First tap: ask the server for a token. The card opens when the server answers.
function StartOver.ask()
	if request then
		request:FireServer("Ask")
	end
end

function StartOver.start()
	local state = Net.getEvent("StartOverState")
	request = Net.getEvent("StartOverRequest")

	state.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		if payload.kind == "Token" and type(payload.token) == "string" then
			token = payload.token
			show(StartOverConfig.CardBody, true)
			if expiryThread then
				task.cancel(expiryThread)
			end
			local seconds = if type(payload.seconds) == "number"
				then payload.seconds
				else StartOverConfig.ConfirmSeconds
			expiryThread = task.delay(seconds, function()
				expiryThread = nil
				if token then
					-- The server has dropped it by now; one more tap starts again.
					token = nil
					StartOver.close()
				end
			end)
		elseif payload.kind == "Refused" then
			token = nil
			show(if type(payload.message) == "string" then payload.message else "Not available.", false)
		end
	end)

	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal(StartOverConfig.AllowedAttribute):Connect(broadcast)
	-- The server may have set it already, before this connection existed (it sets it when the save
	-- loads, which races client startup): say what it is now, so the row is never missed.
	broadcast()

	player.CharacterAdded:Connect(function()
		StartOver.close() -- never leave the card up over a fresh character
	end)
end

return StartOver
