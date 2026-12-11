--!strict
-- Cutscene Designer, client: takes the player out of the game for a scene and puts everything back afterwards.
-- Every change is recorded when it is made and undone from that record, so a scene that is skipped, cut short by a
-- respawn or stacked on another scene still leaves the game exactly as it found it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Stage = {}

export type Lock = { release: () -> () }

local function controls(): any
	local ok, result = pcall(function()
		local scripts = Players.LocalPlayer:WaitForChild("PlayerScripts", 2)
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		return module and (require(module) :: any):GetControls()
	end)
	return if ok then result else nil
end

-- options.controls = false keeps movement (a move cinematic); options.hud = false keeps the game's own screens.
function Stage.lock(options: { controls: boolean?, hud: boolean?, keep: { Instance | string }? }?): Lock
	local opt = options or {}
	local undo: { () -> () } = {}
	local player = Players.LocalPlayer

	if opt.controls ~= false then
		local c = controls()
		if c then
			c:Disable()
			table.insert(undo, function()
				c:Enable()
			end)
		end
		-- The control module's Disable does not reliably take the touch jump button with it.
		local touch = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
		table.insert(undo, function()
			GuiService.TouchControlsEnabled = touch
		end)
		local icon = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = false
		table.insert(undo, function()
			UserInputService.MouseIconEnabled = icon
		end)
	end

	if opt.hud ~= false then
		for _, kind in Enum.CoreGuiType:GetEnumItems() do
			if kind ~= Enum.CoreGuiType.All then
				local ok, was = pcall(StarterGui.GetCoreGuiEnabled, StarterGui, kind)
				if ok and was then
					pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
					table.insert(undo, function()
						pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, true)
					end)
				end
			end
		end
		-- kept guis are named or given: a name survives the respawn that rebuilds a ScreenGui
		local keep: { [any]: boolean } = {}
		for _, gui in opt.keep or {} do
			keep[gui] = true
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		if playerGui then
			for _, gui in playerGui:GetChildren() do
				if gui:IsA("ScreenGui") and gui.Enabled and not keep[gui] and not keep[gui.Name] then
					gui.Enabled = false
					table.insert(undo, function()
						if gui.Parent then
							gui.Enabled = true
						end
					end)
				end
			end
		end
	end

	local released = false
	return {
		release = function()
			if released then
				return
			end
			released = true
			for i = #undo, 1, -1 do
				undo[i]()
			end
		end,
	}
end

-- A first-person game leaves the player's own body invisible to them. A scene that shows the player calls this
-- every frame while it runs.
function Stage.showOwnBody()
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part.LocalTransparencyModifier ~= 0 then
			part.LocalTransparencyModifier = 0
		end
	end
end

-- Where the game camera will want to be once it gets control back: behind the character, looking the way the
-- scene's last shot was looking if that is roughly in front of them. The scene blends to this, so the switch to the
-- game camera is a move and not a snap.
function Stage.gameplayCamera(lookAt: Vector3?): CFrame?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local focus = root.Position + Vector3.new(0, 2, 0)
	local forward = root.CFrame.LookVector
	if lookAt then
		local flat = (lookAt - focus) * Vector3.new(1, 0, 1)
		if flat.Magnitude > 1 then
			forward = flat.Unit
		end
	end
	local eye = focus - forward * 12.5 + Vector3.new(0, 3, 0)
	return CFrame.lookAt(eye, focus + forward * 4)
end

return Stage
