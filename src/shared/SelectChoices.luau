--!strict
-- The character-select picks in force: CharacterSelectConfig.Choices, plus (Studio only) runtime
-- overrides from ReplicatedStorage attributes "SelectChoice_<Pick>" set by "/dbg select <Pick> <value>".
-- Server and client both read through here, so a Studio override applies everywhere at once.
-- Live servers always use the config.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CharacterSelectConfig = require(script.Parent.Config.CharacterSelectConfig)

export type Choices = {
	WhenChoose: string,
	Duplicates: string,
	WhereSwitch: string,
	Remember: boolean,
}

local SelectChoices = {}

SelectChoices.AttributePrefix = "SelectChoice_"

-- Allowed values per pick (Remember is stored as "true" / "false").
SelectChoices.Options = table.freeze({
	WhenChoose = table.freeze({ "EachRun", "Once", "EachRunRemember" }),
	Duplicates = table.freeze({ "AllowedWithWarning", "Forbidden" }),
	WhereSwitch = table.freeze({ "StartAreaOnly", "BetweenRooms" }),
	Remember = table.freeze({ "true", "false" }),
}) :: { [string]: { string } }

local function override(pick: string): string?
	if not RunService:IsStudio() then
		return nil
	end
	local value = ReplicatedStorage:GetAttribute(SelectChoices.AttributePrefix .. pick)
	local options = SelectChoices.Options[pick]
	if type(value) == "string" and options and table.find(options, value) then
		return value
	end
	return nil
end

function SelectChoices.get(): Choices
	local base = CharacterSelectConfig.Choices
	local remember = override("Remember")
	return {
		WhenChoose = override("WhenChoose") or base.WhenChoose,
		Duplicates = override("Duplicates") or base.Duplicates,
		WhereSwitch = override("WhereSwitch") or base.WhereSwitch,
		Remember = if remember then remember == "true" else base.Remember,
	}
end

return SelectChoices
