--!strict
-- MG10 "funny runes" (docs/concept/mg10-funny-runes.md; picks-final: MG10 C, a rare look of MG6): now and
-- then an Arcane Missiles cast shows a clean Hebrew phrase that pops in letter by letter on a rune circle,
-- flashes, flies in and smashes, instead of MG6's own pictures. The frames are the sample's own MG10
-- (art/vfx/class-preview-3d mage.js, style C), one recording per phrase (tools/mage-render, MG10_PHRASE),
-- drawn by MageFX on the same world-locked panels as every Mage move (an upright panel along the cast and
-- a flat one on the floor). Purely cosmetic: damage, cooldown, timing and sounds are MG6's.
--
-- Which casts: MageRunesConfig.Chance, decided from the server clock and the caster, so every client that
-- sees the cast picks the same (not a client random).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cfg = require(ReplicatedStorage.Shared.Config.MageRunesConfig)
local Phrases = require(ReplicatedStorage.Shared.Config.MageRunesData)
local MageFX = require(script.Parent.MageFX)

local MageRunesFX = {}

local function phraseReady(phrase: Phrases.Phrase): boolean
	for _, layer in phrase.Layers do
		for _, id in layer.Images do
			if id == "" then
				return false
			end
		end
	end
	return next(phrase.Layers) ~= nil
end

-- The phrases whose sheets are all uploaded.
local function readyPhrases(): { number }
	local list = {}
	for i, phrase in Phrases do
		if phraseReady(phrase) then
			table.insert(list, i)
		end
	end
	return list
end

-- Same answer on every client: from the server's clock (per Window seconds) and the caster's id. The
-- phrase steps on with the slot, so two casts in a row only repeat one when their slots are a whole number
-- of phrase lists apart (no per-client history that a client who missed a cast lacks).
local function roll(caster: Model): (number, number)
	local player = Players:GetPlayerFromCharacter(caster)
	local who = if player then player.UserId else #caster.Name
	local slot = math.floor(workspace:GetServerTimeNow() / Cfg.Window)
	local rng = Random.new(slot * 7919 + who)
	return rng:NextNumber(), slot + who
end

-- Studio QA switch: true = every cast, a number = that phrase.
local function forced(): (boolean, number?)
	if not RunService:IsStudio() then
		return false, nil
	end
	local value = workspace:GetAttribute(Cfg.ForceAttribute)
	if value == true then
		return true, nil
	elseif type(value) == "number" and value >= 1 then
		return true, math.floor(value)
	end
	return false, nil
end

local function look(cast: any): MageFX.LookData?
	local caster = cast.caster
	if typeof(caster) ~= "Instance" or not caster:IsA("Model") then
		return nil
	end
	local ready = readyPhrases()
	if #ready == 0 then
		return nil
	end
	local chance, pick = roll(caster)
	local force, which = forced()
	local index: number
	if force and which and Phrases[which] and phraseReady(Phrases[which]) then
		index = which
	elseif force or chance < Cfg.Chance then
		index = ready[pick % #ready + 1]
	else
		return nil
	end
	local phrase = Phrases[index]
	if workspace:GetAttribute("MageFXDebug") == true then
		print(`[MageRunes] {cast.actionId}: phrase {phrase.Id}{if force then " (forced)" else ""}`)
	end
	return {
		Layers = phrase.Layers,
		Post = phrase.Post,
		Invert = phrase.Invert,
		Shift = phrase.Smash - Cfg.SmashAt,
	}
end

function MageRunesFX.start()
	MageFX.addLook("MG6", look)
end

return MageRunesFX
