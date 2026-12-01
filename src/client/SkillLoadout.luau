--!strict
-- The Skills screen (Gauche 4): choose what goes on your 2 skill buttons.
--   * Top: your 2 buttons. Tap one to pick it (gold frame), then tap a skill below to put it there
--     (a skill already on the other button swaps over).
--   * Below: the equipped Armory weapon's skill (if any) and your class's 3 skills; locked ones are
--     dimmed with the level that unlocks them.
--   * Opened from Menu > Skills (phone), the Skills button or K (PC), or the "NEW SKILL" card that
--     pops up when a level unlocks one.
-- The server checks every choice (SkillLoadout remote) and answers with SkillSlot1/2 attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ClassSkillConfig = require(ReplicatedStorage.Shared.Config.ClassSkillConfig)
local LevelConfig = require(ReplicatedStorage.Shared.Config.LevelConfig)
local UiConfig = require(ReplicatedStorage.Shared.Config.UiConfig)
local SkillSlots = require(ReplicatedStorage.Shared.Combat.SkillSlots)
local Net = require(ReplicatedStorage.Shared.Net)
local MusicDirector = require(script.Parent.MusicDirector)
local UiKit = require(script.Parent.UiKit)

local Theme = UiConfig.Theme
local localPlayer = Players.LocalPlayer

local WIDTH = 440
local HEIGHT = 340
local CARD_HEIGHT = 66

local SkillLoadout = {}

local panel: Frame? = nil
local rebuild: (() -> ())? = nil

local function className(): string?
	local character = localPlayer.Character
	local kit = if character then character:GetAttribute("Kit") else nil
	return if type(kit) == "string" and kit ~= "" then kit else nil
end

local function heroLevel(): number
	local level = localPlayer:GetAttribute("Level")
	return if type(level) == "number" then level else 1
end

local function slotOf(id: string): number?
	for i = 1, ClassSkillConfig.Slots do
		if localPlayer:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. i) == id then
			return i
		end
	end
	return nil
end

function SkillLoadout.open()
	local p = panel
	if p then
		p.Visible = true
		if rebuild then
			rebuild()
		end
		MusicDirector.playUi("Whoosh")
	end
end

function SkillLoadout.close()
	if panel then
		panel.Visible = false
	end
end

function SkillLoadout.toggle()
	if panel and panel.Visible then
		SkillLoadout.close()
	else
		SkillLoadout.open()
	end
end

local function textButton(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = Color3.fromRGB(50, 50, 64)
	b.AutoButtonColor = true
	b.Font = Theme.Font
	b.TextSize = 18
	b.TextColor3 = Theme.TextColor
	b.Text = text
	UiKit.corner(b, 8)
	b.Parent = parent
	return b
end

local function label(parent: Instance, text: string, size: number, font: Enum.Font?): TextLabel
	local l = UiKit.label(parent, text, size, font)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	return l
end

-- "NEW SKILL" card when a level unlocks one; tap = open the Skills screen.
local toastHolder: Frame? = nil
local toastScaler: UiKit.Scaler? = nil
local function showUnlocked(gui: ScreenGui, id: string)
	local skill = SkillSlots.get(id)
	if not skill then
		return
	end
	local holder = toastHolder
	if not holder then
		local made = Instance.new("Frame")
		made.Name = "NewSkillHolder"
		made.AnchorPoint = Vector2.new(0.5, 0)
		made.Position = UDim2.new(0.5, 0, 0, 64)
		made.Size = UDim2.fromOffset(330, 70)
		made.BackgroundTransparency = 1
		made.Parent = gui
		toastHolder = made
		toastScaler = UiKit.scaler(made)
		holder = made
	end
	local old = (holder :: Frame):FindFirstChild("NewSkill")
	if old then
		old:Destroy()
	end
	local card = Instance.new("TextButton")
	card.Name = "NewSkill"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(20, 18, 28)
	card.BackgroundTransparency = 0.1
	card.AutoButtonColor = true
	card.Text = ""
	UiKit.corner(card, 12)
	UiKit.stroke(card, skill.Color, 0, 3)
	card.Parent = holder
	local icon = UiKit.label(card, skill.Icon, 40)
	icon.Size = UDim2.fromOffset(60, 60)
	icon.Position = UDim2.fromOffset(6, 5)
	local top = label(card, "NEW SKILL!", 16)
	top.TextColor3 = Theme.Gold
	top.Size = UDim2.new(1, -80, 0, 22)
	top.Position = UDim2.fromOffset(72, 6)
	local name = label(card, skill.DisplayName, 22)
	name.TextColor3 = skill.Color:Lerp(Color3.new(1, 1, 1), 0.4)
	name.Size = UDim2.new(1, -80, 0, 26)
	name.Position = UDim2.fromOffset(72, 26)
	local hint =
		label(card, if slotOf(skill.Id) then "On your skill button now" else "Tap to equip it", 13, Theme.BodyFont)
	hint.Size = UDim2.new(1, -80, 0, 16)
	hint.Position = UDim2.fromOffset(72, 50)
	if toastScaler then
		toastScaler:pop(0.6, 0.25)
	end
	card.Activated:Connect(function()
		card:Destroy()
		SkillLoadout.open()
	end)
	MusicDirector.playUi("Coins")
	task.delay(ClassSkillConfig.Fx.NewSkillToastSeconds, function()
		if card.Parent then
			card:Destroy()
		end
	end)
end

function SkillLoadout.start()
	local gui = UiKit.screen("SkillLoadout", 24) -- just under the settings panel (25)
	local remote = Net.getEvent("SkillLoadout")

	-- PC: a Skills button right of Class (phones use Menu > Skills), and K.
	if not UiKit.compact() then
		local open = textButton(gui, "Skills", UDim2.fromOffset(110, 44), UDim2.fromOffset(218, 60))
		open.Name = "OpenSkills"
		open.BackgroundColor3 = Theme.PanelColor
		open.BackgroundTransparency = 0.2
		UiKit.stroke(open)
		open.Activated:Connect(SkillLoadout.toggle)
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == ClassSkillConfig.OpenScreenKey then
			SkillLoadout.toggle()
		end
	end)

	local p = UiKit.panel(gui, UDim2.fromOffset(WIDTH, HEIGHT), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
	p.Name = "Panel" -- HudVisibility looks for it
	p.BackgroundTransparency = 0.05
	p.Visible = false
	UiKit.scaler(p)
	panel = p

	local title = label(p, "SKILLS", 26)
	title.TextColor3 = Theme.Gold
	title.Size = UDim2.new(1, -80, 0, 36)
	title.Position = UDim2.fromOffset(16, 8)
	local close = textButton(p, "X", UDim2.fromOffset(44, 36), UDim2.new(1, -52, 0, 8))
	close.BackgroundColor3 = Color3.fromRGB(110, 50, 50)
	close.Activated:Connect(SkillLoadout.close)

	-- The 2 buttons
	local selected = 1
	local slotButtons: { TextButton } = {}
	local slotStrokes: { UIStroke } = {}
	local slotWidth = (WIDTH - 16 * 2 - 10) / ClassSkillConfig.Slots
	for slot = 1, ClassSkillConfig.Slots do
		local b =
			textButton(p, "", UDim2.fromOffset(slotWidth, 56), UDim2.fromOffset(16 + (slot - 1) * (slotWidth + 10), 50))
		b.Name = `Slot{slot}`
		b.TextSize = 17
		b.TextWrapped = true
		slotButtons[slot] = b
		slotStrokes[slot] = UiKit.stroke(b, Theme.Gold, 1, 3)
		b.Activated:Connect(function()
			selected = slot
			if rebuild then
				rebuild()
			end
		end)
	end

	local hint = label(p, "", 13, Theme.BodyFont)
	hint.Size = UDim2.new(1, -32, 0, 18)
	hint.Position = UDim2.fromOffset(16, 110)
	hint.TextColor3 = Color3.fromRGB(200, 200, 210)

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(12, 132)
	list.Size = UDim2.new(1, -24, 1, -140)
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = p
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local function card(
		order: number,
		info: {
			id: string,
			icon: string,
			name: string,
			tag: string,
			text: string,
			color: Color3,
			locked: boolean,
		}
	)
		local c = Instance.new("TextButton")
		c.Name = info.id
		c.LayoutOrder = order
		c.Size = UDim2.new(1, -10, 0, CARD_HEIGHT)
		c.BackgroundColor3 = Color3.fromRGB(36, 34, 46)
		c.BackgroundTransparency = if info.locked then 0.5 else 0.1
		c.AutoButtonColor = not info.locked
		c.Text = ""
		UiKit.corner(c, 10)
		local on = slotOf(info.id)
		UiKit.stroke(c, if on then Theme.Gold else info.color, if info.locked then 0.8 else 0.2, if on then 3 else 2)
		c.Parent = list
		local icon = UiKit.label(c, if info.locked then "🔒" else info.icon, 34)
		icon.Size = UDim2.fromOffset(54, CARD_HEIGHT)
		icon.Position = UDim2.fromOffset(4, 0)
		local name = label(c, info.name, 18)
		name.Size = UDim2.new(1, -150, 0, 22)
		name.Position = UDim2.fromOffset(62, 5)
		name.TextColor3 = if info.locked
			then Color3.fromRGB(150, 150, 160)
			else info.color:Lerp(Color3.new(1, 1, 1), 0.4)
		local tag = UiKit.label(c, if on then `ON BUTTON {on}` else info.tag, 13, Theme.BodyFont)
		tag.TextXAlignment = Enum.TextXAlignment.Right
		tag.Size = UDim2.fromOffset(90, 20)
		tag.Position = UDim2.new(1, -98, 0, 6)
		tag.TextColor3 = if on then Theme.Gold else Color3.fromRGB(190, 190, 200)
		local text = label(c, info.text, 13, Theme.BodyFont)
		text.Size = UDim2.new(1, -70, 0, 36)
		text.Position = UDim2.fromOffset(62, 27)
		text.TextYAlignment = Enum.TextYAlignment.Top
		text.TextColor3 = if info.locked then Color3.fromRGB(140, 140, 150) else Color3.fromRGB(225, 225, 232)
		if not info.locked then
			c.Activated:Connect(function()
				remote:FireServer(selected, info.id)
				MusicDirector.playUi("Coins")
				-- the next tap fills the other button (handy right after unlocking)
				selected = selected % ClassSkillConfig.Slots + 1
			end)
		end
	end

	rebuild = function()
		for _, child in list:GetChildren() do
			if child:IsA("GuiButton") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local weapon = localPlayer:GetAttribute("Gear_Weapon")
		for slot = 1, ClassSkillConfig.Slots do
			local info = SkillSlots.info(localPlayer:GetAttribute(SkillSlots.ATTRIBUTE_PREFIX .. slot), weapon)
			local keyCode = ClassSkillConfig.Keys[slot]
			local key = if UiKit.isTouch() or not keyCode then `{slot}` else keyCode.Name
			slotButtons[slot].Text = if info then `[{key}]  {info.Icon} {info.DisplayName}` else `[{key}]  empty`
			slotStrokes[slot].Transparency = if slot == selected then 0 else 1
		end
		local class = className()
		if not class then
			hint.Text = "Pick a class first (Menu > Class)."
			return
		end
		hint.Text = `Button {selected} is picked. Tap a skill to put it there.`
		local order = 0
		local weaponDef = SkillSlots.weaponSkill(weapon)
		if weaponDef then
			order += 1
			card(order, {
				id = ClassSkillConfig.WeaponSlotId,
				icon = weaponDef.Icon,
				name = weaponDef.DisplayName,
				tag = "WEAPON",
				text = "The skill of your Armory weapon.",
				color = weaponDef.EdgeColor,
				locked = false,
			})
		end
		local level = heroLevel()
		for _, skill in SkillSlots.forClass(class) do
			order += 1
			local locked = level < skill.Level
			card(order, {
				id = skill.Id,
				icon = skill.Icon,
				name = skill.DisplayName,
				tag = if locked then `UNLOCKS LV {skill.Level}` else `LV {skill.Level}`,
				text = skill.Description,
				color = skill.Color,
				locked = locked,
			})
		end
	end

	local function refreshIfOpen()
		if p.Visible and rebuild then
			rebuild()
		end
	end
	for slot = 1, ClassSkillConfig.Slots do
		localPlayer:GetAttributeChangedSignal(SkillSlots.ATTRIBUTE_PREFIX .. slot):Connect(refreshIfOpen)
	end
	localPlayer:GetAttributeChangedSignal("Level"):Connect(refreshIfOpen)
	localPlayer:GetAttributeChangedSignal("Gear_Weapon"):Connect(refreshIfOpen)
	local function watchCharacter(character: Model)
		character:GetAttributeChangedSignal("Kit"):Connect(refreshIfOpen)
		refreshIfOpen()
	end
	if localPlayer.Character then
		watchCharacter(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(watchCharacter)

	-- A level-up unlocked a skill for this class.
	local toastGui = UiKit.screen("SkillToast", 23)
	local nextToastAt = 0
	Net.getEvent("StageEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind == "SkillUnlocked" and type(payload) == "table" and type(payload.id) == "string" then
			-- Wait for the "LEVEL UP" card to finish, and show several unlocks one after another
			-- (never on top of each other).
			local now = os.clock()
			local at = math.max(now + LevelConfig.Bar.PopupSeconds + 0.3, nextToastAt)
			nextToastAt = at + ClassSkillConfig.Fx.NewSkillToastSeconds + 0.2
			task.delay(at - now, showUnlocked, toastGui, payload.id)
		end
	end)
end

return SkillLoadout
