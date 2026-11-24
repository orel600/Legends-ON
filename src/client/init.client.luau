--!strict
-- Client entry point. The client only sends intents and shows results; the server decides.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local CameraOptions = require(script.CameraOptions)
local CombatInput = require(script.CombatInput)
local CombatFeedback = require(script.CombatFeedback)
local HealthBars = require(script.HealthBars)
local Spectate = require(script.Spectate)
local CharacterSelect = require(script.CharacterSelect)
local CreatureRim = require(script.CreatureRim)
local StageHud = require(script.StageHud)
local ForgePrompt = require(script.ForgePrompt)
local PlayerLight = require(script.PlayerLight)
local CharacterNightFill = require(script.CharacterNightFill)
local CharacterAnimator = require(script.CharacterAnimator)
local RigGripFollow = require(script.RigGripFollow)
local ArmorCapFollow = require(script.ArmorCapFollow)
local StormrendFX = require(script.StormrendFX)
local CombatVFX = require(script.CombatVFX)
local HitFeedback = require(script.HitFeedback)
local CrystalStaffSpin = require(script.CrystalStaffSpin)
local SoundFX = require(script.SoundFX)
-- Gauche HUD + game feel (cosmetic, client only)
local CoinCounter = require(script.CoinCounter)
local DamageVignette = require(script.DamageVignette)
local BossBar = require(script.BossBar)
local ComboCounter = require(script.ComboCounter)
local RunScreens = require(script.RunScreens)
local ControlsHints = require(script.ControlsHints)

-- Camera needs nothing from the server, so it starts first.
CameraOptions.start()
PlayerLight.start()
CharacterNightFill.start()
CharacterAnimator.start()
RigGripFollow.start()
ArmorCapFollow.start()

local ok, serverTime = pcall(function(): any
	return Net.getFunction("Ping"):InvokeServer()
end)

if ok and type(serverTime) == "number" then
	print(`Connected to server (server time {string.format("%.2f", serverTime)})`)
else
	warn(`Ping to server failed: {serverTime}`)
end

-- Ping returning means the server published its remotes, so these find them right away.
HealthBars.start()
CombatFeedback.start()
StormrendFX.start()
CombatVFX.start()
HitFeedback.start()
CrystalStaffSpin.start()
SoundFX.start()
CombatInput.start()
StageHud.start()
ForgePrompt.start()
Spectate.start()
CharacterSelect.start()
CreatureRim.start()
CoinCounter.start()
DamageVignette.start()
BossBar.start()
ComboCounter.start()
RunScreens.start()
ControlsHints.start()
