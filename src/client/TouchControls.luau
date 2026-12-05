--!strict
-- On-screen combat buttons for touch devices. Each button only calls an intent from CombatInput
-- (the same functions the keyboard and gamepad use); hold intents release when the finger lifts,
-- even if it slid off the button. Layout: ControlsConfig.Touch.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ControlsConfig = require(ReplicatedStorage.Shared.Config.ControlsConfig)
local IconConfig = require(ReplicatedStorage.Shared.Config.IconConfig)

-- drag: the finger's offset from where it pressed (screen pixels), while the press is held.
export type Handler = { press: () -> (), release: (() -> ())?, drag: ((Vector2) -> ())? }

local Touch = ControlsConfig.Touch
local localPlayer = Players.LocalPlayer

local TouchControls = {}

local function makeButton(spec: ControlsConfig.TouchButton, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button:SetAttribute("NoFeel", true) -- its own pressed look (setPressed); ButtonFeel leaves it alone
	button.Name = spec.Intent
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Offset = the button's centre, measured from the bottom-right corner (the cluster's origin).
	button.Position = UDim2.fromOffset(spec.Offset.X, spec.Offset.Y)
	button.Size = UDim2.fromOffset(spec.Size, spec.Size)
	button.AutoButtonColor = false
	button.BackgroundColor3 = Touch.Color
	button.BackgroundTransparency = Touch.BackgroundTransparency
	button.Text = spec.Label
	button.TextColor3 = Touch.TextColor
	button.Font = Touch.IconFont
	button.TextScaled = true
	button.Visible = false

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Touch.StrokeColor
	stroke.Transparency = Touch.StrokeTransparency
	stroke.Thickness = 2
	stroke.Parent = button
	local padding = Instance.new("UIPadding")
	local inset = UDim.new(0.18, 0)
	padding.PaddingLeft = inset
	padding.PaddingRight = inset
	padding.PaddingTop = inset
	padding.PaddingBottom = inset
	padding.Parent = button

	-- The painted medallion (IconConfig, Nir 4.12). It IS the button's face: it fills the whole
	-- circle (1 / (1 - 2 * 0.18) undoes the UIPadding), and the plain disc and ring hide behind it.
	local face = Instance.new("ImageLabel")
	face.Name = "Face"
	face.BackgroundTransparency = 1
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(1 / (1 - 2 * 0.18), 1 / (1 - 2 * 0.18))
	face.Visible = false
	face.Parent = button

	button.Parent = parent
	return button
end

-- Shows the painted icon for `label` when there is one, else the emoji text.
local function setFace(button: TextButton, label: string)
	local face = button:FindFirstChild("Face") :: ImageLabel?
	-- IconConfig.apply says no once the sheet failed to load (refused by moderation): emoji then.
	local painted = face ~= nil and IconConfig.apply(face, label)
	if face then
		face.Visible = painted
	end
	button.Text = if painted then "" else label
	button:SetAttribute("FaceLabel", label)
	button:SetAttribute("Painted", painted)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = not painted
	end
end

-- `shouldShow(intent)` decides per button (e.g. Dodge only for kits with an escape).
-- `labelFor(intent)` (optional) gives a button its current icon (the skill buttons, Gauche 4).
function TouchControls.start(
	intents: { [ControlsConfig.Intent]: Handler },
	shouldShow: (ControlsConfig.Intent) -> boolean,
	labelFor: ((ControlsConfig.Intent) -> string?)?
)
	if not Touch.Enabled or not UserInputService.TouchEnabled then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchCombat"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = Touch.DisplayOrder
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	-- A zero-size anchor in the bottom-right corner: the buttons hang off it, and the UIScale grows
	-- or shrinks the whole cluster around that corner.
	local cluster = Instance.new("Frame")
	cluster.Name = "Cluster"
	cluster.AnchorPoint = Vector2.new(1, 1)
	cluster.Position = UDim2.fromScale(1, 1)
	cluster.Size = UDim2.fromOffset(0, 0)
	cluster.BackgroundTransparency = 1
	cluster.ClipsDescendants = false
	cluster.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = cluster

	local function rescale()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local viewport = camera.ViewportSize
		local short = math.min(viewport.X, viewport.Y)
		scale.Scale = math.clamp(short / Touch.ReferenceShortSide, Touch.MinScale, Touch.MaxScale)
	end

	local buttons: { [ControlsConfig.Intent]: TextButton } = {}
	for _, spec in Touch.Buttons do
		local handler = intents[spec.Intent]
		if not handler then
			continue
		end
		local button = makeButton(spec, cluster)
		buttons[spec.Intent] = button
		setFace(button, spec.Label)

		local held: InputObject? = nil
		local function setPressed(pressed: boolean)
			local face = button:FindFirstChild("Face") :: ImageLabel?
			if button:GetAttribute("Painted") and face then
				-- painted: no disc behind it; the medallion darkens and shrinks a touch instead
				button.BackgroundTransparency = 1
				face.ImageColor3 = if pressed then IconConfig.PressedTint else Color3.new(1, 1, 1)
				local grow = 1 / (1 - 2 * 0.18) * (if pressed then 0.93 else 1)
				face.Size = UDim2.fromScale(grow, grow)
				return
			end
			button.BackgroundColor3 = if pressed then Touch.PressedColor else Touch.Color
			button.BackgroundTransparency = if pressed then Touch.PressedTransparency else Touch.BackgroundTransparency
			button.TextColor3 = if pressed then Touch.Color else Touch.TextColor
		end
		setPressed(false)
		local function finish()
			if not held then
				return
			end
			held = nil
			setPressed(false)
			local release = handler.release
			if release then
				release()
			end
		end

		button.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
				return
			end
			-- Only a press that STARTS here: a finger that began on empty screen (turning the camera)
			-- and slides onto a button reaches it as InputBegan in state Change (Asta 3 on #175: it
			-- started attacking, and the camera turned twice over).
			if input.UserInputState ~= Enum.UserInputState.Begin then
				return
			end
			-- A held input whose End never reached us leaves the button DEAD: every later tap used to
			-- return here. It happens (QUINN 2.12: the attack button latched on, and an emulated tap
			-- fired nothing afterwards while the F key still worked), so a stale hold is dropped
			-- before a new press instead of blocking it.
			local stale = held
			if
				stale
				and (
					stale.UserInputState == Enum.UserInputState.End
					or stale.UserInputState == Enum.UserInputState.Cancel
				)
			then
				finish()
			end
			if held then
				return
			end
			held = input
			setPressed(true)
			handler.press()
			local drag = handler.drag
			if drag then
				local start = input.Position
				local moved: RBXScriptConnection
				moved = input:GetPropertyChangedSignal("Position"):Connect(function()
					if held ~= input then
						moved:Disconnect()
						return
					end
					local delta = input.Position - start
					drag(Vector2.new(delta.X, delta.Y))
				end)
			end
			-- Release when THIS touch ends, wherever the finger is by then.
			local connection: RBXScriptConnection
			connection = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				local state = input.UserInputState
				if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
					connection:Disconnect()
					if held == input then
						finish()
					end
				end
			end)
		end)
		-- Fallback: an InputObject whose UserInputState change never fires (a reused mouse click in
		-- Studio, an emulated tap). It used to cover MouseButton1 only, which is why a click cleared
		-- a latched button and a tap did not.
		-- Only a REAL end: a finger sliding off the button fires InputEnded with state Change (Asta 3,
		-- 3.12: slide-up-to-charge left the 79 px button and was taken as a release, 0 of 8).
		local function ended(input: InputObject): boolean
			return input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel
		end
		button.InputEnded:Connect(function(input: InputObject)
			if held == input and ended(input) then
				finish()
			end
		end)
		-- And the one that does not depend on where the finger is: the GuiObject's own InputEnded
		-- only fires if the input ends OVER the button, so a finger dragged off and released
		-- elsewhere (or an emulated tap whose state never changes) never reached the two paths
		-- above. UserInputService sees every release, wherever it happens (QUINN 2.12: if the
		-- emulator leaves a hold at Begin and the button's InputEnded never fires, the button stays
		-- dead - this is that hole).
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if held == input and ended(input) then
				finish()
			end
		end)
	end

	-- Ask Roblox for the icon sheet up front (Asta 3 on #229: a timer started behind the title
	-- screen timed out, because a hidden image never loads). Only a real Failure (a refused sheet)
	-- turns the buttons back to emoji; a slow load just shows the medallions late.
	if IconConfig.Image ~= "" then
		task.spawn(function()
			-- Preload an ImageLabel, not the id string: a bare string reports Failure in Studio for
			-- every image (Asta 3 on #229 at b0fb08d).
			local probe = Instance.new("ImageLabel")
			probe.Image = IconConfig.Image
			ContentProvider:PreloadAsync({ probe }, function(_: string, status: Enum.AssetFetchStatus)
				if status == Enum.AssetFetchStatus.Success then
					IconConfig.sheetOk = true
				elseif status == Enum.AssetFetchStatus.Failure and IconConfig.sheetOk ~= false then
					IconConfig.sheetOk = false
					warn("[IconConfig] icon sheet failed to load; buttons use emoji")
					for _, button in buttons do
						local label = button:GetAttribute("FaceLabel")
						if type(label) == "string" then
							setFace(button, label)
						end
						button.BackgroundColor3 = Touch.Color
						button.BackgroundTransparency = Touch.BackgroundTransparency
					end
				end
			end)
		end)
	end

	-- Arc buttons: the visible ones take the arc's slots in list order (no gaps, no overlaps).
	local function refresh()
		local slot = 0
		for _, spec in Touch.Buttons do
			local button = buttons[spec.Intent]
			if button then
				local show = shouldShow(spec.Intent)
				if show and spec.Arc then
					slot += 1
					local angles = Touch.Arc.AnglesDegrees
					local angle = math.rad(angles[math.min(slot, #angles)])
					local centre = Touch.Arc.Center + Vector2.new(math.cos(angle), -math.sin(angle)) * Touch.Arc.Radius
					button.Position = UDim2.fromOffset(centre.X, centre.Y)
					show = slot <= #angles
				end
				button.Visible = show
				local label = if show and labelFor then labelFor(spec.Intent) else nil
				if label and button:GetAttribute("FaceLabel") ~= label then
					setFace(button, label)
				end
			end
		end
	end

	local kitConnection: RBXScriptConnection? = nil
	local function watch(character: Model)
		if kitConnection then
			kitConnection:Disconnect()
		end
		kitConnection = character:GetAttributeChangedSignal("Kit"):Connect(refresh)
		refresh()
	end
	if localPlayer.Character then
		watch(localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(watch)
	localPlayer.CharacterRemoving:Connect(function()
		for _, button in buttons do
			button.Visible = false
		end
	end)

	local viewportConnection: RBXScriptConnection? = nil
	local function watchCamera()
		if viewportConnection then
			viewportConnection:Disconnect() -- QUINN: one connection per camera, not one more each swap
			viewportConnection = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
		end
		rescale()
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
	watchCamera()

	-- Some buttons depend on the world (Revive: a Downed ally in range): re-check a few times a second.
	task.spawn(function()
		while gui.Parent do
			task.wait(Touch.RefreshSeconds)
			refresh()
		end
	end)
end

return TouchControls
