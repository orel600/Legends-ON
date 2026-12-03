--!nocheck
--# selene: allow(global_usage) -- _G is the hand-off between separate execute_luau calls
-- QUINN, 2.12.2026. Doorway "peek" kite on wave 5 (room 2, one W5, 90 HP), solo Archer.
-- Run from the CLIENT window (execute_luau, "Client") with a stage running (/dbg stage start 1).
-- It sends "/dbg wave 5" and "/dbg hp 90" itself, then runs this policy until the wave is clear:
--   "in":  stand at z -110 (10 studs inside room 2's south edge, z -100) and shoot the W5 when it
--          is within 58 studs; when it is within 24 studs, switch to "out".
--   "out": walk to z -92 (8 studs past the edge, in the corridor; the gate face is at z -86.5) and
--          shoot while it is within 58; once it is further, go back "in".
-- Result on integrate/unify-1202 @c377fd9: see results-2026-12-02.md. Poll _G.peek3.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local me = Players.LocalPlayer
local remotes = ReplicatedStorage.CoreRemotes
local channel = TextChatService.TextChannels.RBXGeneral

local IN_Z, OUT_Z, EDGE_SAFE_Z = -110, -92, -93
local SHOT_RANGE, STEP_OUT_AT = 58, 24

local function chat(text: string)
	task.spawn(function()
		channel:SendAsync(text)
	end)
end

chat("/dbg wave 5")
local t0 = os.clock()
repeat
	task.wait(0.05)
until (
		ReplicatedStorage:GetAttribute("Stage_State") == "Wave"
		and ReplicatedStorage:GetAttribute("Stage_Wave") == 5
		and workspace.Creatures:FindFirstChildWhichIsA("Model")
	) or os.clock() - t0 > 15
chat("/dbg hp 90")
task.wait(0.5)

local st = { log = {}, shotsIn = 0, shotsOut = 0, cycles = 0, stop = false, done = false }
_G.peek3 = st

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

task.spawn(function()
	local start = os.clock()
	local character = me.Character
	local h, root = character:FindFirstChildOfClass("Humanoid"), character.HumanoidRootPart
	st.hpStart, st.hpMin = h.Health, h.Health
	local mode = "in"
	local nextLog = 0
	while not st.stop do
		local m = workspace.Creatures:FindFirstChildWhichIsA("Model")
		if not m or (m:GetAttribute("Health") or 0) <= 0 then
			st.clearedAt = os.clock() - start
			break
		end
		if h.Health <= 0 then
			st.down = os.clock() - start
			break
		end
		st.hpMin = math.min(st.hpMin, h.Health)
		local now = os.clock() - start
		local mp = m:GetPivot().Position
		local d = flatDistance(mp, root.Position)
		if now >= nextLog then
			table.insert(
				st.log,
				string.format(
					"%.0fs %s me z%.0f hp%.0f | W5 d%.0f z%.0f hp%.0f",
					now,
					mode,
					root.Position.Z,
					h.Health,
					d,
					mp.Z,
					m:GetAttribute("Health") or -1
				)
			)
			nextLog = now + 3
		end
		if mode == "in" then
			if root.Position.Z > IN_Z + 1 then
				h:MoveTo(Vector3.new(1000, root.Position.Y, IN_Z))
				task.wait(0.2)
			elseif d <= STEP_OUT_AT then
				mode = "out"
				st.cycles += 1
			elseif d <= SHOT_RANGE then
				h:MoveTo(root.Position)
				remotes.AttackRequest:FireServer("ArcherShot1", (mp - root.Position).Unit, m)
				st.shotsIn += 1
				task.wait(0.5)
			else
				task.wait(0.2)
			end
		else
			if root.Position.Z < EDGE_SAFE_Z then
				h:MoveTo(Vector3.new(1000, root.Position.Y, OUT_Z))
				task.wait(0.2)
			elseif d <= SHOT_RANGE then
				h:MoveTo(root.Position)
				remotes.AttackRequest:FireServer("ArcherShot1", (mp - root.Position).Unit, m)
				st.shotsOut += 1
				task.wait(0.5)
			else
				mode = "in"
			end
		end
		if now > 200 then
			st.note = "gave up 200"
			break
		end
	end
	st.endedAt = os.clock() - start
	st.done = true
end)

return "peek kite started"
