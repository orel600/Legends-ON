--!strict
-- Cutscene Designer, client: plays a scene. One engine for three uses, chosen by scene.kind:
--   "story"    a boss intro or story moment: takes the player's controls and HUD, letterbox, can be skipped,
--              then blends back to the game camera
--   "move"     a short cut-in for a skill or ultimate: nothing is locked, no bars, a quick blend in and out
--   "trailer"  a film of the game: HUD hidden, no skip, for recording
-- A scene is a table of data (see references/scene-file.md): camera keys, actors and their clips, shake, events.
-- Everything is sampled from one clock, so the scene can be skipped, joined late or frozen on any frame.
--
--   local Cutscene = require(ReplicatedStorage.Cutscene)
--   Cutscene.on("spineOut", function(run, event) ... end)         -- a game's own moment in a scene
--   local run = Cutscene.play("helhest_intro", { stage = cf, actors = { Boss = model } })
--   run.Ended:Connect(function(skipped) ... end)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Timeline = require(script.Timeline)
local Stage = require(script.Stage)
local Screen = require(script.Screen)
local Actors = require(script.Actors)

local Cutscene = {}
Cutscene.Timeline = Timeline
Cutscene.theme = {} :: { [string]: any } -- fonts, colours and sizes for Screen; set once by the game
-- ScreenGuis (or their names) that stay on while a story scene hides the HUD, such as a boss bar the scene brings
-- in; set once by the game. A context's own `keep` wins.
Cutscene.keep = {} :: { Instance | string }
Cutscene.current = nil :: any

local KINDS = {
	story = { controls = true, hud = true, bars = 0.12, skippable = true, blendOut = 0.9 },
	move = { controls = false, hud = false, bars = 0, skippable = false, blendOut = 0.25 },
	trailer = { controls = true, hud = true, bars = 0, skippable = false, blendOut = 0 },
}
local SKIP_HOLD = 0.8 -- seconds a key or finger must stay down, so nobody skips by accident
local SKIP_KEYS = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.ButtonB] = true,
	[Enum.KeyCode.ButtonX] = true,
}
local DRIFT = 0.12 -- seconds a sound may wander from the scene clock before it is put back

local handlers: { [string]: (run: any, event: any) -> () } = {}
local warned: { [string]: boolean } = {}

function Cutscene.on(name: string, fn: (run: any, event: any) -> ())
	handlers[name] = fn
end

function Cutscene.scene(name: string): any
	local folder = ReplicatedStorage:FindFirstChild("Cutscenes")
	local module = folder and folder:FindFirstChild(name)
	if not module or not module:IsA("ModuleScript") then
		error(`Cutscene: no scene named "{name}" in ReplicatedStorage.Cutscenes`, 2)
	end
	return require(module) :: any
end

local function makeSound(def: any, name: string): Sound
	local sound = Instance.new("Sound")
	sound.Name = "Cutscene_" .. name
	sound.SoundId = if type(def.id) == "number" then "rbxassetid://" .. def.id else def.id
	sound.Volume = def.volume or 0.8
	sound.Looped = def.loop == true
	sound.Parent = SoundService
	return sound
end

function Cutscene.play(sceneOrName: any, context: { [string]: any }?): any
	local scene = if type(sceneOrName) == "string" then Cutscene.scene(sceneOrName) else sceneOrName
	local problems = Timeline.check(scene)
	if #problems > 0 then
		error("Cutscene: the scene cannot play:\n  " .. table.concat(problems, "\n  "), 2)
	end
	local ctx = context or {}
	local kind = KINDS[scene.kind or "story"] or KINDS.story
	local stage: CFrame = ctx.stage or CFrame.identity
	local camera = workspace.CurrentCamera
	if Cutscene.current then
		Cutscene.current:Skip()
	end

	local ended = Instance.new("BindableEvent")
	local run = { scene = scene, stage = stage, context = ctx, time = 0, ended = false, Ended = ended.Event } :: any
	Cutscene.current = run
	-- A game's own moving things (debris, lights, a door) ride the scene's clock: fn(t, ended) runs every frame while
	-- the scene plays, and once more with the scene's last second when it ends or is skipped, so they land where
	-- they would have.
	local steppers: { (t: number, ended: boolean) -> () } = {}
	function run:onStep(fn: (t: number, ended: boolean) -> ())
		table.insert(steppers, fn)
	end

	local actors = Actors.new(ctx.actors or {}, scene.actors, ctx.clips)
	run.actors = actors
	for _, text in actors.missing do
		warn("Cutscene: " .. text)
	end
	local screen = Screen.new(Cutscene.theme)
	run.screen = screen
	local lock = Stage.lock({
		controls = kind.controls and scene.lock ~= false,
		hud = kind.hud,
		keep = ctx.keep or Cutscene.keep,
	})
	local bars = if scene.bars ~= nil then scene.bars else kind.bars
	if bars > 0 then
		screen:bars(bars, 0.7)
	end

	local function resolve(point: any): Vector3
		if typeof(point) == "Vector3" then
			return stage:PointToWorldSpace(point)
		end
		return actors:point(point.actor, point.part, point.offset) or stage.Position
	end
	run.resolve = resolve

	-- The clock. startedAt is the server's time for scene second 0: a late joiner starts part-way in, and a client
	-- told about a start slightly in the future holds the first frame until then.
	local t0 = os.clock()
	if ctx.startedAt then
		t0 += ctx.startedAt - workspace:GetServerTimeNow()
	end
	local handled = -math.huge
	local sounds: { { sound: Sound, def: any, started: boolean?, paused: boolean? } } = {}
	if scene.music then
		table.insert(sounds, { sound = makeSound(scene.music, "Music"), def = scene.music })
		run.music = sounds[1].sound
	end

	local function fire(event: any)
		if event.line then
			screen:say(event.line, event.who, event.hold or math.max(1.6, #event.line / 16), event.t)
		end
		if event.card then
			screen:card(event.card.name, event.card.line, event.card.time)
		end
		if event.clearCard then
			screen:clearCard(event.clearCard)
		end
		if event.fade then
			screen:fade(event.fade.to, event.fade.time, event.fade.colour)
		end
		if event.bars then
			screen:bars(event.bars, event.time)
		end
		if event.sound then
			local def = { id = event.sound, volume = event.volume, at = event.t, from = event.from }
			table.insert(sounds, { sound = makeSound(def, "Cue"), def = def })
		end
		if event.call then
			local fn = handlers[event.call]
			if fn then
				task.spawn(fn, run, event)
			elseif not warned[event.call] then
				warned[event.call] = true
				warn(`Cutscene: the scene calls "{event.call}" but nothing handles it (Cutscene.on)`)
			end
		end
	end

	local function stepSounds(t: number, frozen: boolean)
		for _, entry in sounds do
			local def, sound = entry.def, entry.sound
			-- a frozen frame (CutsceneFreezeAt) holds the sound too, so a still is silent rather than stuttering
			if frozen then
				if sound.IsPlaying then
					sound:Pause()
					entry.paused = true
				end
				continue
			end
			local age = t - (def.at or 0)
			if age < 0 then
				continue
			end
			local want = (def.from or 0) + age
			if entry.paused then
				entry.paused = nil
				if want < sound.TimeLength or sound.TimeLength == 0 then
					sound.TimePosition = want
					sound:Resume()
				end
			elseif not sound.IsPlaying and not entry.started then
				entry.started = true
				sound.TimePosition = want
				sound:Play()
			elseif
				sound.IsPlaying
				and sound.TimeLength > 0
				and math.abs(sound.TimePosition - want) > DRIFT
				and want < sound.TimeLength
			then
				sound.TimePosition = want
			end
		end
	end

	-- Depth of field, only when the scene asks for it (a camera key with `focus`). On low graphics levels Roblox
	-- does not draw it; the scene still plays, only sharper.
	local lens: DepthOfFieldEffect? = nil
	for _, key in scene.camera do
		if key.focus ~= nil then
			local made = Instance.new("DepthOfFieldEffect")
			made.Name = "CutsceneLens"
			made.FarIntensity, made.NearIntensity = 0, 0
			made.Parent = camera
			lens = made
			break
		end
	end
	run.lens = lens

	local function focusOf(key: any, from: Vector3): (number, number, number)
		if key.focus == nil then
			return 60, 0, 40
		end
		local distance = if type(key.focus) == "number" then key.focus else (resolve(key.focus) - from).Magnitude
		return distance, key.blur or 0.6, key.depth or 6
	end

	local lastLook = stage.Position
	local function stepCamera(t: number)
		local keys = scene.camera
		local a, b, u, i = Timeline.span(keys, t)
		local posA, posB = resolve(a.pos), resolve(b.pos)
		local pos = posA:Lerp(posB, u)
		local look = resolve(a.look):Lerp(resolve(b.look), u)
		if a ~= b then
			-- a shot whose cut key says curve = true flies an arc through its keys
			local first = i
			while first > 1 and not keys[first].cut do
				first -= 1
			end
			if keys[first].curve then
				local before = if i > first then keys[i - 1] else a
				local after = keys[i + 2]
				if not after or after.cut then
					after = b
				end
				pos = Timeline.arc(resolve(before.pos), posA, posB, resolve(after.pos), u)
				look = Timeline.arc(resolve(before.look), resolve(a.look), resolve(b.look), resolve(after.look), u)
			end
		end
		local fovA, fovB = a.fov or 40, b.fov or a.fov or 40
		local rollA, rollB = a.roll or 0, b.roll or a.roll or 0
		local handA, handB = a.hand or 0, b.hand or a.hand or 0
		local pitch, yaw, roll = Timeline.shake(scene.shake, t)
		local push, kp, ky, kr, lensPunch = Timeline.kick(scene.kicks, t)
		local drift, hp, hy, hr = Timeline.hand(handA + (handB - handA) * u, t)
		lastLook = look
		camera.CFrame = CFrame.lookAt(pos, look)
			* CFrame.new(push + drift)
			* CFrame.Angles(
				math.rad(pitch + kp + hp),
				math.rad(yaw + ky + hy),
				math.rad(rollA + (rollB - rollA) * u + roll + kr + hr)
			)
		camera.FieldOfView = math.clamp(fovA + (fovB - fovA) * u + lensPunch, 1, 120)
		-- a scripted camera does not move the focus by itself: without this, lights and detail far from the
		-- character drop out
		camera.Focus = CFrame.new(look)
		if lens then
			local dA, blurA, depthA = focusOf(a, posA)
			local dB, blurB, depthB = focusOf(b, posB)
			local blur = blurA + (blurB - blurA) * u
			lens.FocusDistance = dA + (dB - dA) * u
			lens.InFocusRadius = depthA + (depthB - depthA) * u
			lens.FarIntensity = blur
			lens.NearIntensity = blur
		end
	end

	-- Skip: any press shows the prompt, holding a skip key (or a finger on the prompt) fills the line, then skips.
	local skippable = if scene.skippable ~= nil then scene.skippable else kind.skippable
	local holdSince: number? = nil
	local promptUntil = 0
	local inputs: { RBXScriptConnection } = {}
	if skippable then
		table.insert(
			inputs,
			UserInputService.InputBegan:Connect(function(input)
				promptUntil = os.clock() + 2.5
				screen:skipPrompt(true)
				if SKIP_KEYS[input.KeyCode] then
					holdSince = os.clock()
				end
			end)
		)
		table.insert(
			inputs,
			UserInputService.InputEnded:Connect(function(input)
				if SKIP_KEYS[input.KeyCode] or input.UserInputType == Enum.UserInputType.Touch then
					holdSince = nil
					screen:skipProgress(0)
				end
			end)
		)
		table.insert(
			inputs,
			screen.skip.InputBegan:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				then
					holdSince = os.clock()
				end
			end)
		)
		table.insert(
			inputs,
			screen.skip.InputEnded:Connect(function()
				holdSince = nil
				screen:skipProgress(0)
			end)
		)
	end

	local oldType, oldFov, oldSubject = camera.CameraType, camera.FieldOfView, camera.CameraSubject
	camera.CameraType = Enum.CameraType.Scriptable
	local id = "CutsceneDesigner_" .. tostring(os.clock())
	local finish: (skipped: boolean) -> ()

	RunService:BindToRenderStep(id, Enum.RenderPriority.Camera.Value + 1, function()
		local t = math.max(0, os.clock() - t0)
		-- director's tool: workspace attribute CutsceneFreezeAt holds the playing scene on that second, to look at
		-- or photograph one frame with everything in it (camera, acting, the game's own moments)
		local freeze = workspace:GetAttribute("CutsceneFreezeAt")
		local frozen = type(freeze) == "number" and t >= freeze
		if frozen then
			t = freeze
		end
		run.time = t
		if t >= scene.length then
			-- the last frame can step past events in the scene's final moments: fire them before it ends
			for _, event in Timeline.due(scene.events, handled, scene.length) do
				fire(event)
			end
			handled = scene.length
			finish(false)
			return
		end
		for _, event in Timeline.due(scene.events, handled, t) do
			fire(event)
		end
		handled = t
		actors:step(t)
		stepSounds(t, frozen)
		stepCamera(t)
		for _, fn in steppers do
			fn(t, false)
		end
		screen:step(t)
		if scene.showPlayer then
			Stage.showOwnBody()
		end
		if skippable then
			if holdSince then
				local share = (os.clock() - holdSince) / SKIP_HOLD
				screen:skipProgress(share)
				if share >= 1 then
					holdSince = nil
					if ctx.onSkip then
						ctx.onSkip() -- the server decides (a vote in a party) and tells every client to skip
					else
						finish(true)
					end
				end
			elseif os.clock() > promptUntil then
				screen:skipPrompt(false)
			end
		end
	end)

	finish = function(skipped: boolean)
		if run.ended then
			return
		end
		run.ended = true
		run.skipped = skipped
		RunService:UnbindFromRenderStep(id)
		for _, connection in inputs do
			connection:Disconnect()
		end
		if Cutscene.current == run then
			Cutscene.current = nil
		end
		task.spawn(function()
			if skipped then
				-- a skip never shows a half-finished move: black, jump the world to its end, then back in
				screen:fade(1, 0.12)
				task.wait(0.12)
				for _, event in Timeline.due(scene.events, handled, math.huge) do
					if event.always then
						fire(event)
					end
				end
			end
			actors:step(scene.length)
			for _, fn in steppers do
				task.spawn(fn, scene.length, true)
			end
			if lens then
				lens:Destroy()
			end
			if scene.finish and handlers[scene.finish] then
				handlers[scene.finish](run, { t = scene.length, skipped = skipped })
			end
			for _, entry in sounds do
				if not entry.def.keep then
					entry.sound:Stop()
					entry.sound:Destroy()
				elseif not entry.started then
					-- skipped before the music came in: start it where the scene's end would have had it
					entry.sound.TimePosition = (entry.def.from or 0) + math.max(0, scene.length - (entry.def.at or 0))
					entry.sound:Play()
				end
			end
			actors:stop(0.25)
			actors:release(scene.keepPoses ~= false)
			lock.release() -- controls come back as the camera starts home, not after it arrives

			local blend = if skipped then 0 else (if scene.blendOut ~= nil then scene.blendOut else kind.blendOut)
			local goal = if oldType == Enum.CameraType.Scriptable then nil else Stage.gameplayCamera(lastLook)
			if goal and blend > 0 then
				local from, fromFov, started = camera.CFrame, camera.FieldOfView, os.clock()
				while os.clock() - started < blend do
					local u = Timeline.ease("inout", (os.clock() - started) / blend)
					camera.CFrame = from:Lerp(goal, u)
					camera.FieldOfView = fromFov + (oldFov - fromFov) * u
					RunService.RenderStepped:Wait()
				end
			elseif goal then
				camera.CFrame = goal
			end
			camera.FieldOfView = oldFov
			camera.CameraType = oldType
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			-- the subject from before the scene may belong to a body that has since respawned
			camera.CameraSubject = if oldSubject and oldSubject.Parent then oldSubject else humanoid
			screen:destroy(if skipped then 0.35 else 0.6)
			ended:Fire(skipped)
			ended:Destroy()
		end)
	end

	function run:Skip()
		finish(true)
	end

	return run
end

-- Freezes a scene on one frame (for a photograph or a storyboard). Returns a function that lets go.
function Cutscene.still(sceneOrName: any, context: { [string]: any }?, t: number): () -> ()
	local scene = if type(sceneOrName) == "string" then Cutscene.scene(sceneOrName) else sceneOrName
	local ctx = context or {}
	local stage: CFrame = ctx.stage or CFrame.identity
	local camera = workspace.CurrentCamera
	local actors = Actors.new(ctx.actors or {}, scene.actors, ctx.clips)
	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	local id = "CutsceneDesignerStill_" .. tostring(os.clock())
	RunService:BindToRenderStep(id, Enum.RenderPriority.Camera.Value + 1, function()
		actors:step(t)
		local a, b, u = Timeline.span(scene.camera, t)
		local function resolve(point: any): Vector3
			if typeof(point) == "Vector3" then
				return stage:PointToWorldSpace(point)
			end
			return actors:point(point.actor, point.part, point.offset) or stage.Position
		end
		local look = resolve(a.look):Lerp(resolve(b.look), u)
		camera.CFrame = CFrame.lookAt(resolve(a.pos):Lerp(resolve(b.pos), u), look)
			* CFrame.Angles(0, 0, math.rad((a.roll or 0) + ((b.roll or a.roll or 0) - (a.roll or 0)) * u))
		camera.FieldOfView = (a.fov or 40) + ((b.fov or a.fov or 40) - (a.fov or 40)) * u
		camera.Focus = CFrame.new(look)
	end)
	return function()
		RunService:UnbindFromRenderStep(id)
		actors:stop(0)
		actors:release(false)
		camera.CameraType, camera.FieldOfView = oldType, oldFov
	end
end

return Cutscene
