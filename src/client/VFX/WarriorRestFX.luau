--!strict
-- The Stormrend sword at rest, rebuilt (Phase 2 step 4 of Orel's brief, 3.12.2026). Client only.
-- With WarriorFX on (WarriorFXConfig.UseNew, or the Studio /dbg wfx switch):
--   * the sword's server-built PointLights stay dark on this client (the builder no longer makes
--     them when UseNew is on), and one client light glows on the blade instead, for Warriors near
--     the camera only and never at quality <= 3;
--   * the VFX Studio rest emitters (StormrendFX puts them on the blade, core and pommel) run only on
--     Warriors near the camera, at a rate scaled by quality, tinted in the Warrior palette.
-- Never touches Enabled (StormrendFX owns that for the gear look): far = Rate 0. A strike's burst
-- (:Emit) still plays. Turning WarriorFX off puts every rate, colour and light back as it was.
-- Checked every Rest.ScanSeconds, not per frame.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.WarriorFXConfig)
local StormrendConfig = require(ReplicatedStorage.Shared.Config.StormrendConfig)
local WarriorFX = require(script.Parent.WarriorFX)

local WarriorRestFX = {}

-- The originals are kept on the instances themselves (attributes, this client only), so nothing is
-- lost if a table entry goes: WRFX_Rate / WRFX_Color on an emitter, WRFX_Dark on a light.
local RATE, COLOR, DARK = "WRFX_Rate", "WRFX_Color", "WRFX_Dark"
local LIGHT_NAME, HOLDER_NAME = "WarriorRestLight", "WarriorRestLightAt"
-- The builder's lights: named StormrendLight, or (an imported sword) on these holders.
local LEGACY_HOLDERS = { BladeLight = true, CoreAttachment = true, PommelCore = true }

local tracked: { [Model]: boolean } = {} -- swords we changed (pruned in step)

local function swordOf(character: Model): Model?
	local folder = character:FindFirstChild("KitWeapon")
	local sword = if folder then folder:FindFirstChild(StormrendConfig.ModelName) else nil
	return if sword and sword:IsA("Model") then sword else nil
end

local function isLegacyLight(item: Light): boolean
	local parent = item.Parent
	return item.Name == "StormrendLight" or (parent ~= nil and LEGACY_HOLDERS[parent.Name] == true)
end

local function restore(sword: Model)
	for _, item in sword:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			local rate, saved = item:GetAttribute(RATE), item:GetAttribute(COLOR)
			if type(rate) == "number" then
				item.Rate = rate
			end
			if typeof(saved) == "ColorSequence" then
				item.Color = saved
			end
			item:SetAttribute(RATE, nil)
			item:SetAttribute(COLOR, nil)
		elseif item:IsA("Light") and item:GetAttribute(DARK) then
			item:SetAttribute(DARK, nil)
			if item:GetAttribute("GearSavedOn") == nil then -- the gear look hides it: leave that
				item.Enabled = true
			end
		end
	end
	local holder = sword:FindFirstChild(HOLDER_NAME, true)
	if holder then
		holder:Destroy()
	end
end

local function apply(sword: Model, near: boolean, scale: number, lightsOn: boolean)
	for _, item in sword:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			local tint = Cfg.Rest.Tints[item.Name]
			local storm = if Cfg.Storm then Cfg.Rest.StormTints[item.Name] else nil
			if tint then
				local rate = item:GetAttribute(RATE)
				if type(rate) ~= "number" then
					rate = item.Rate
					item:SetAttribute(RATE, rate)
					item:SetAttribute(COLOR, item.Color)
					item.Color = if storm
						then ColorSequence.new(storm[1], storm[2] or storm[1])
						else ColorSequence.new(WarriorFX.color(tint[1]), WarriorFX.color(tint[2] or tint[1]))
				end
				item.Rate = if near then (rate :: number) * scale else 0
			end
		elseif item:IsA("Light") and item.Enabled and isLegacyLight(item) then
			item.Enabled = false -- the legacy server light (a sword built before the flag was on)
			item:SetAttribute(DARK, true)
		end
	end
	-- Its own attachment at BladeLight, so StormrendFX's cached surge light is never this one.
	local holder = sword:FindFirstChild(HOLDER_NAME, true)
	local wanted = near and lightsOn and sword:GetAttribute("GearLook") == nil
	if wanted and not holder then
		local spec = Cfg.Rest.Light
		local at = sword:FindFirstChild(spec.Attachment, true)
		if at and at:IsA("Attachment") and at.Parent then
			local made = Instance.new("Attachment")
			made.Name = HOLDER_NAME
			made.CFrame = at.CFrame
			local point = Instance.new("PointLight")
			point.Name = LIGHT_NAME
			point.Color = if Cfg.Storm then Cfg.Rest.StormLightColor else WarriorFX.color(spec.Color)
			point.Brightness = spec.Brightness
			point.Range = spec.Range
			point.Shadows = false
			point.Parent = made
			made.Parent = at.Parent
		end
	elseif not wanted and holder then
		holder:Destroy()
	end
end

local function step()
	local on = WarriorFX.useNew()
	local camera = workspace.CurrentCamera
	local scale, lightsOn = WarriorFX.quality()
	local seen: { [Model]: boolean } = {}
	if on and camera then
		local eye = camera.CFrame.Position
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local sword = if character and character:GetAttribute("Kit") == "Warrior" then swordOf(character) else nil
			if sword then
				local near = (sword:GetPivot().Position - eye).Magnitude <= Cfg.Rest.NearStuds
				apply(sword, near, scale, lightsOn)
				tracked[sword] = true
				seen[sword] = true
			end
		end
	end
	-- Switched off, or no longer a Warrior's sword: back to exactly what it was.
	for sword in tracked do
		if not seen[sword] then
			if sword.Parent then
				restore(sword)
			end
			tracked[sword] = nil
		end
	end
end

function WarriorRestFX.start()
	task.spawn(function()
		while true do
			local ok, err = pcall(step)
			if not ok then
				warn(`[WarriorRestFX] {err}`)
			end
			task.wait(Cfg.Rest.ScanSeconds)
		end
	end)
end

return WarriorRestFX
