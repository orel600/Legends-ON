--!strict
-- Cutscene Designer: the pure maths of a scene. No instances, no services, so the same code samples a scene on the
-- client (camera), on the server (actor moves) and in the unit tests. Everything is a function of the scene's
-- time in seconds: a scene can be sampled at any moment, in any order, which is what makes skipping, late joining
-- and photographs of single frames work.
local Timeline = {}

export type Point = Vector3 | { actor: string, part: string?, offset: Vector3? }
export type CameraKey = {
	t: number,
	cut: boolean?,
	pos: Point,
	look: Point,
	fov: number?,
	roll: number?,
	ease: string?,
	curve: boolean?, -- on a cut key: the camera flies a smooth arc through this shot's keys, not straight lines
	hand: number?, -- 0 to 1: how much a person is holding this camera (slow breathing drift)
	focus: (Point | number)?, -- what is sharp: a point, or a distance in studs. No focus = everything sharp
	blur: number?, -- 0 to 1: how soft the rest is
	depth: number?, -- studs around the focus that stay sharp
}
export type MoveKey = { t: number, pos: Vector3, face: number?, ease: string? }
export type Shake = { t: number, amount: number, time: number, freq: number?, roll: number? }
-- A blow to the camera. push is in the camera's own space, in studs (+X right, +Y up, +Z back toward the viewer);
-- turn is pitch, yaw, roll in degrees. weight 1 is a shoulder camera, 2 a heavy crane: heavier swings slower and
-- longer. rumble is what the ground does afterwards (0 to 1) for rumbleTime seconds. fov is a lens punch in degrees.
export type Kick = {
	t: number,
	push: Vector3?,
	turn: Vector3?,
	fov: number?,
	weight: number?,
	rumble: number?,
	rumbleTime: number?,
}

local EASES: { [string]: (number) -> number } = {
	linear = function(u)
		return u
	end,
	["in"] = function(u)
		return u * u * u
	end,
	out = function(u)
		local v = 1 - u
		return 1 - v * v * v
	end,
	inout = function(u)
		if u < 0.5 then
			return 4 * u * u * u
		end
		local v = -2 * u + 2
		return 1 - v * v * v / 2
	end,
	-- a move that settles: fast away, long soft landing (good for a camera coming to rest; the default is inout)
	settle = function(u)
		local v = 1 - u
		return 1 - v * v * v * v * v
	end,
	hold = function(_u)
		return 0
	end,
}

function Timeline.ease(name: string?, u: number): number
	local fn = EASES[name or "inout"] or EASES.inout
	return fn(math.clamp(u, 0, 1))
end

-- The two keys around time t and how far between them, never blending across a cut. Keys must be sorted by t.
-- A key with cut = true starts a shot; the keys after it, up to the next cut, move the camera inside that shot.
-- The last key of a shot holds until the next cut.
function Timeline.span<K>(keys: { K & { t: number, cut: boolean?, ease: string? } }, t: number): (K, K, number, number)
	local n = #keys
	if n == 0 then
		error("a scene needs at least one camera key", 2)
	end
	if t <= keys[1].t then
		return keys[1], keys[1], 0, 1
	end
	for i = n, 1, -1 do
		local a = keys[i]
		if t >= a.t then
			local b = keys[i + 1]
			if not b or b.cut then
				return a, a, 0, i
			end
			local length = b.t - a.t
			if length <= 0 then
				return b, b, 0, i + 1
			end
			return a, b, Timeline.ease(b.ease, (t - a.t) / length), i
		end
	end
	return keys[1], keys[1], 0, 1
end

-- Index of the shot (1 = the first cut) that time t falls in, and the time that shot started.
function Timeline.shotAt(keys: { CameraKey }, t: number): (number, number)
	local shot, started = 0, 0
	for _, key in keys do
		if key.t > t then
			break
		end
		if key.cut or shot == 0 then
			shot += 1
			started = key.t
		end
	end
	return math.max(shot, 1), started
end

-- Camera shake as trauma (Squirrel Eiserloh's model): every entry adds trauma that dies away over its `time`,
-- the shake is trauma squared, and the offsets come from smooth noise so the camera trembles and never teleports.
-- Returns pitch, yaw, roll in degrees.
function Timeline.shake(list: { Shake }?, t: number): (number, number, number)
	if not list then
		return 0, 0, 0
	end
	local pitch, yaw, roll = 0, 0, 0
	for i, s in list do
		local age = t - s.t
		if age >= 0 and age < s.time then
			local trauma = s.amount * (1 - age / s.time)
			local power = trauma * trauma
			local f = (s.freq or 22) * t
			pitch += power * math.noise(f, i * 7.3, 0.5) * 2.4
			yaw += power * math.noise(f, i * 3.1, 9.5) * 2.4
			roll += power * math.noise(f, i * 5.7, 4.5) * (s.roll or 0.6)
		end
	end
	return pitch, yaw, roll
end

-- A point on the smooth arc through four points, between p1 and p2 (Catmull-Rom).
function Timeline.arc(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, u: number): Vector3
	local u2, u3 = u * u, u * u * u
	return 0.5 * ((2 * p1) + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2 + (3 * p1 - p0 - 3 * p2 + p3) * u3)
end

-- Camera kicks: each is a blow that throws the camera one way, after which it swings back past its mark once and
-- settles, like a mass on a spring; a low ground rumble can follow. Unlike shake this has a direction and a weight,
-- which is what tells the eye where the blow came from and how big the thing that made it is.
-- Returns the offset in camera space (studs), pitch, yaw, roll (degrees) and the lens punch (degrees of fov).
function Timeline.kick(list: { Kick }?, t: number): (Vector3, number, number, number, number)
	local offset, pitch, yaw, roll, fov = Vector3.zero, 0, 0, 0, 0
	if not list then
		return offset, pitch, yaw, roll, fov
	end
	for i, k in list do
		local age = t - k.t
		if age < 0 then
			continue
		end
		local weight = k.weight or 1
		local life = 1.1 * weight
		if age < life * 2 then
			-- thrown in about 50 ms, then a damped swing: one clear overshoot, a small second one, rest
			local swing = (1 - math.exp(-age / 0.028))
				* math.exp(-age * 4.6 / life)
				* math.cos(age * math.pi * 2 * 2.6 / weight)
			if k.push then
				offset += k.push * swing
			end
			if k.turn then
				pitch += k.turn.X * swing
				yaw += k.turn.Y * swing
				roll += k.turn.Z * swing
			end
			if k.fov then
				fov += k.fov * (1 - math.exp(-age / 0.02)) * math.exp(-age * 5 / life)
			end
		end
		local rumble, rumbleTime = k.rumble or 0, k.rumbleTime or 1.2
		if rumble > 0 and age < rumbleTime then
			local left = 1 - age / rumbleTime
			local power = rumble * left * left
			local f = t * 9
			offset += Vector3.new(math.noise(f, i * 3.7, 1.5), math.noise(f, i * 9.1, 6.5), 0) * power * 0.5
			pitch += math.noise(f * 0.8, i * 2.3, 3.5) * power * 0.9
			yaw += math.noise(f * 0.8, i * 4.9, 8.5) * power * 0.7
			roll += math.noise(f * 0.6, i * 6.1, 2.5) * power * 0.8
		end
	end
	return offset, pitch, yaw, roll, fov
end

-- A held camera: slow drift, as of someone breathing behind it. amount 0 to 1.
function Timeline.hand(amount: number, t: number): (Vector3, number, number, number)
	if amount <= 0 then
		return Vector3.zero, 0, 0, 0
	end
	local f = t * 0.42
	local offset = Vector3.new(math.noise(f, 11.5, 0.5), math.noise(f, 21.5, 3.5), 0) * 0.16 * amount
	return offset,
		(math.noise(f * 1.3, 31.5, 7.5) + 0.35 * math.noise(f * 4.1, 3.5, 1.5)) * 0.7 * amount,
		(math.noise(f * 1.1, 41.5, 5.5) + 0.35 * math.noise(f * 3.7, 8.5, 2.5)) * 0.8 * amount,
		math.noise(f * 0.9, 51.5, 9.5) * 0.5 * amount
end

-- A value keyed over time: { { t = 0, v = 0 }, { t = 2, v = 1, ease = "out" } }.
function Timeline.value(keys: { any }?, t: number, default: number): number
	if not keys or #keys == 0 then
		return default
	end
	local a, b, u = Timeline.span(keys, t)
	return a.v + (b.v - a.v) * u
end

-- Where an actor's mark is at time t (stage space) and which way it faces, in degrees.
function Timeline.move(moves: { MoveKey }?, t: number): (Vector3?, number?)
	if not moves or #moves == 0 then
		return nil, nil
	end
	local a, b, u = Timeline.span(moves :: any, t)
	local ka, kb = a :: MoveKey, b :: MoveKey
	local fa, fb = ka.face or 0, kb.face or ka.face or 0
	local turn = (fb - fa + 180) % 360 - 180
	return ka.pos:Lerp(kb.pos, u), fa + turn * u
end

-- Every event whose time lies in (from, to], in order. `from` is the last time already handled.
function Timeline.due<E>(events: { E & { t: number } }?, from: number, to: number): { E }
	local out = {}
	if events then
		for _, ev in events do
			if ev.t > from and ev.t <= to then
				table.insert(out, ev)
			end
		end
		table.sort(out, function(x, y)
			return x.t < y.t
		end)
	end
	return out
end

-- Checks a scene before it plays, so a typo fails with a sentence and not with a nil error on frame 300.
function Timeline.check(scene: any): { string }
	local problems = {}
	local function bad(text: string)
		table.insert(problems, text)
	end
	if type(scene) ~= "table" then
		return { "the scene is not a table" }
	end
	if type(scene.length) ~= "number" or scene.length <= 0 then
		bad("length must be a number of seconds above 0")
	end
	local keys = scene.camera
	if type(keys) ~= "table" or #keys == 0 then
		bad("camera needs at least one key")
	else
		if not keys[1].cut then
			bad("the first camera key must have cut = true")
		end
		local last = -math.huge
		for i, key in keys do
			if type(key.t) ~= "number" then
				bad(`camera key {i} has no time t`)
			elseif key.t < last then
				bad(`camera key {i} (t = {key.t}) comes before the key in front of it: keys must be in time order`)
			else
				last = key.t
			end
			if key.pos == nil or key.look == nil then
				bad(`camera key {i} needs both pos and look`)
			end
			if key.fov and (key.fov < 1 or key.fov > 120) then
				bad(`camera key {i}: fov {key.fov} is outside Roblox's 1 to 120`)
			end
		end
	end
	for _, list in { scene.events or {}, scene.shake or {}, scene.kicks or {} } do
		for i, ev in list do
			if type(ev.t) ~= "number" then
				bad(`event or shake {i} has no time t`)
			end
		end
	end
	return problems
end

return Timeline
