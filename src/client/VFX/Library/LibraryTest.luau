--!strict
-- Studio-only QA hook for the VFX library: plays an effect in front of the local hero on the real map, so it
-- is filmed in-game on the real rig with its set, weapon and the game's lighting (Orel's 3D check rule).
-- Not loaded outside Studio. Driven by attributes on the local Player (set them from the server in Play, e.g.
-- the Studio MCP:  game.Players:GetPlayers()[1]:SetAttribute("VfxLibPlay", "EnergyImpact#1") ):
--
--   VfxLibPlay   "EnergyImpact#<n>"                      play it 9 studs in front of the hero (#n re-triggers)
--                "compare:EnergyImpact_Raw,EnergyImpact#<n>" both at once, left and right of the view line
--                "seq:EnergyImpact_Raw,EnergyImpact#<n>"     one after the other, same spot, 2.5 s apart
--                "loop:EnergyImpact#<n>"                     every 2 s, 6 times (perf probe)
--   VfxLibColor  palette name (Storm, Void, Sapphire, Frost, Crimson)        optional
--   VfxLibScale  number                                                       optional
--   VfxLibTier   1..3 forces the quality tier (1 = phone / lite)              optional
--
-- Each play prints one line: tier, live effects, lights, particles in flight.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cfg = require(ReplicatedStorage.Shared.Config.VFXLibraryConfig)

local LibraryTest = {}

local function heroFrame(): CFrame?
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	return CFrame.lookAt(root.Position, root.Position + look)
end

function LibraryTest.start(lib: any)
	local player = Players.LocalPlayer
	local function options(seed: number): { [string]: any }
		local color = player:GetAttribute("VfxLibColor")
		local scale = player:GetAttribute("VfxLibScale")
		return {
			Color = if type(color) == "string" and color ~= "" then color else nil,
			Scale = if type(scale) == "number" then scale else nil,
			Seed = seed,
		}
	end
	local function playAt(name: string, at: Vector3, seed: number)
		local handle = lib.Play(name, at, options(seed))
		task.delay(0.15, function()
			local s = lib.stats()
			print(
				`[VfxLibTest] {name} {if handle then "played" else "SKIPPED (budget / range)"}`
					.. ` tier {if handle then handle.tier else "-"} active {s.active} lights {s.lights} particles {s.particles}`
			)
		end)
	end
	local function run(value: string)
		local body = string.split(value, "#")[1]
		local mode, list = string.match(body, "^(%a+):(.+)$")
		local names = string.split(list or body, ",")
		local frame = heroFrame()
		if not frame then
			warn("[VfxLibTest] no hero")
			return
		end
		local ahead = frame.Position + frame.LookVector * 9 - Vector3.yAxis * 2.5
		local seed = 4242
		if mode == "compare" then
			for i, name in names do
				local side = if i == 1 then -7 else 7
				playAt(name, ahead + frame.RightVector * side + frame.LookVector * 4, seed)
			end
		elseif mode == "seq" then
			task.spawn(function()
				for _, name in names do
					playAt(name, ahead, seed)
					task.wait(2.5)
				end
			end)
		elseif mode == "loop" then
			task.spawn(function()
				for _ = 1, 6 do
					playAt(names[1], ahead, seed)
					task.wait(2)
				end
			end)
		else
			playAt(names[1], ahead, seed)
		end
	end
	player:GetAttributeChangedSignal(Cfg.TestAttribute):Connect(function()
		local value = player:GetAttribute(Cfg.TestAttribute)
		if type(value) == "string" and value ~= "" then
			run(value)
		end
	end)
	print("[VfxLibTest] ready: set Player attribute " .. Cfg.TestAttribute .. ` ({#lib.names()} effects)`)
end

return LibraryTest
