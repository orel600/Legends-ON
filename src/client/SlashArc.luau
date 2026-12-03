--!strict
-- A smooth slash crescent that follows a blade tip (Asta 2.12: the Trail is angular and the VFX
-- Studio slash sprite hung on the hero's body for a second). Client only, purely visual.
--
-- Each frame of the strike the tip is sampled together with a pivot (the hero's chest). A fast
-- swing gives only 5-6 samples, often 60-100 degrees apart, so two samples are joined by a true
-- circular arc round the pivot: one curved Beam whose Bezier handles (CurveSize0/1, the classic
-- 4/3 tan(angle/4) circle fit) bend it round, Segments smooth it. No straight pieces, no corners,
-- no gaps between blocks (Asta 2.12 on the first version). Arc points closer to the pivot than
-- MinRadius are pushed out to it, so the crescent never crosses the hero's chest or face.
--
-- Two beams per gap: a wide coloured glow and a thin white-hot core, both camera-facing, widest at
-- the blade, thinning and fading towards the tail; each sample fades `Life` seconds after it was laid.

local RunService = game:GetService("RunService")

local SlashArc = {}

export type Style = {
	Color: Color3, -- the glow
	CoreColor: Color3, -- the thin bright centre line
	Width: number, -- studs, the glow at the blade
	CoreWidth: number,
	Life: number, -- seconds a sample stays before it is gone
	MinRadius: number, -- studs from the chest: the arc stays at least this far out (off the body)
	HeadRadius: number, -- studs from the head: the arc stays off the face
	Segments: number, -- beam segments per gap (smoothness)
	MaxGaps: number, -- safety cap per arc
}

type Sample = { at: Vector3, born: number }
export type Ball = { centre: Vector3, radius: number }
type Gap = { a0: Attachment, a1: Attachment, glow: Beam, core: Beam }

local holder: Part? = nil

local function anchor(): Part
	if holder and holder.Parent then
		return holder
	end
	local part = Instance.new("Part")
	part.Name = "SlashArcAnchor" -- attachments live in world space on this invisible part at the origin
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = CFrame.identity
	part.Parent = workspace
	holder = part
	return part
end

local function beam(a0: Attachment, a1: Attachment, color: Color3, segments: number, parent: Instance): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(color)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = segments
	b.Parent = parent
	return b
end

-- Tangent at `b` of the circle through a, b, c (unit, pointing the way the blade travels a -> c).
-- `way`: the direction of travel near that point (orients the tangent; a 3-point chord can flip
-- when the samples span more than half a circle).
local function circleTangent(a: Vector3, b: Vector3, c: Vector3, atEnd: boolean, way: Vector3): Vector3
	local u, v = a - b, c - b
	local n = u:Cross(v)
	local chord = c - a
	local fallback = if chord.Magnitude > 1e-4 then chord.Unit else Vector3.xAxis
	if n.Magnitude < 1e-4 then
		return fallback -- (nearly) a straight line
	end
	-- centre of the circle, relative to b
	local o = ((v * u:Dot(u) - u * v:Dot(v)):Cross(n)) / (2 * n:Dot(n))
	local at = if atEnd then o - v else o -- radius vector to the point we want the tangent at
	local t = n.Unit:Cross(at)
	if t.Magnitude < 1e-4 then
		return fallback
	end
	t = t.Unit
	return if t:Dot(way) < 0 then -t else t
end

-- One gap p -> q as a cubic Bezier with the given end tangents: handles fitted to a circle arc
-- (4/3 tan(angle/4) r), so neighbouring gaps share tangents and the band has no kinks.
local function fit(gap: Gap, p: Vector3, q: Vector3, tp: Vector3, tq: Vector3)
	local chord = (q - p).Magnitude
	local angle = math.acos(math.clamp(tp:Dot(tq), -1, 1))
	local handle = if angle < 1e-3 then chord / 3 else 4 / 3 * math.tan(angle / 4) * chord / (2 * math.sin(angle / 2))
	handle = math.min(handle, chord) -- a near-reversal must not loop
	local function frame(at: Vector3, t: Vector3): CFrame
		local up = if math.abs(t.Y) < 0.95 then Vector3.yAxis else Vector3.zAxis
		return CFrame.fromMatrix(at, t, (up - t * up:Dot(t)).Unit)
	end
	-- Beam control points: Attachment0 + CurveSize0 * X0 and Attachment1 - CurveSize1 * X1
	gap.a0.CFrame = frame(p, tp)
	gap.a1.CFrame = frame(q, tq)
	gap.glow.CurveSize0, gap.glow.CurveSize1 = handle, handle
	gap.core.CurveSize0, gap.core.CurveSize1 = handle, handle
end

-- Keeps a point off the hero: out of the chest cylinder-ish ball and the head ball.
local function clear(at: Vector3, avoid: { { centre: Vector3, radius: number } }): Vector3
	for _, ball in avoid do
		local off = at - ball.centre
		if off.Magnitude < ball.radius and off.Magnitude > 1e-3 then
			at = ball.centre + off.Unit * ball.radius
		end
	end
	return at
end

-- Follows `sample()` (tip, chest and head in world space, nil = stop) for `seconds`, starting now.
-- restartBefore: seconds from the start in which a reversal of the tip STARTS the arc again instead
-- of ending it (an attack clip draws its back-swing first, then the cut; Asta 3, 3.12: the arc died
-- at the reversal and the real cut of hits 2-3 drew nothing). nil = a reversal always ends it.
function SlashArc.follow(
	sample: () -> (Vector3?, Vector3?, Vector3?),
	seconds: number,
	style: Style,
	restartBefore: number?
)
	local root = anchor()
	local folder = Instance.new("Folder")
	folder.Name = "SlashArc"
	folder.Parent = root
	local samples: { Sample } = {}
	local gaps: { Gap } = {}
	local started = os.clock()
	local sampling = true
	local connection: RBXScriptConnection? = nil

	local tangents: { Vector3 } = {}
	local function tangentAt(i: number): Vector3
		local n = #samples
		local here = samples[i].at
		if n < 2 then
			return Vector3.xAxis
		elseif n == 2 then
			local d = samples[2].at - samples[1].at
			return if d.Magnitude > 1e-4 then d.Unit else Vector3.xAxis
		elseif i == 1 then
			local way = samples[2].at - here
			return -circleTangent(samples[3].at, samples[2].at, here, true, -way) -- at the first point, forwards
		elseif i == n then
			return circleTangent(samples[n - 2].at, samples[n - 1].at, here, true, here - samples[n - 1].at)
		end
		return circleTangent(samples[i - 1].at, here, samples[i + 1].at, false, samples[i + 1].at - samples[i - 1].at)
	end

	local function addPoint(at: Vector3, now: number)
		local last = samples[#samples]
		if last and (last.at - at).Magnitude < 0.05 then
			return
		end
		table.insert(samples, { at = at, born = now })
		local n = #samples
		if n < 2 or #gaps >= style.MaxGaps then
			return
		end
		local a0 = Instance.new("Attachment")
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Parent = root
		table.insert(gaps, {
			a0 = a0,
			a1 = a1,
			glow = beam(a0, a1, style.Color, style.Segments, folder),
			core = beam(a0, a1, style.CoreColor, style.Segments, folder),
		})
		-- tangents from the circle through neighbouring samples; refit the last two gaps
		for i = math.max(1, n - 2), n do
			tangents[i] = tangentAt(i)
		end
		for g = math.max(1, n - 2), n - 1 do
			local gap = gaps[g]
			if gap then
				fit(gap, samples[g].at, samples[g + 1].at, tangents[g], tangents[g + 1])
			end
		end
	end

	-- The raw tip path: when the blade turns back on itself (the wrist flick of the follow-through)
	-- the arc ends there, or it folds back into a hook (Asta 2.12, hit 1 from behind).
	local lastRaw: Vector3? = nil
	local lastStep: Vector3? = nil
	local function addSample(at: Vector3, chest: Vector3, head: Vector3, now: number): boolean
		if lastRaw then
			local step = at - lastRaw
			if step.Magnitude < 0.05 then
				return true
			end
			if lastStep and step:Dot(lastStep) < 0 then
				if restartBefore and now - started < restartBefore then
					-- the back-swing is over: drop it and draw the cut from here
					for _, gap in gaps do
						gap.a0:Destroy()
						gap.a1:Destroy()
						gap.glow:Destroy()
						gap.core:Destroy()
					end
					table.clear(gaps)
					table.clear(samples)
					table.clear(tangents)
					step = Vector3.zero -- the next step starts the new direction
				elseif #samples >= 3 then
					return false
				end
			end
			lastStep = if step.Magnitude > 0 then step else nil
		end
		lastRaw = at
		local avoid = { { centre = chest, radius = style.MinRadius }, { centre = head, radius = style.HeadRadius } }
		local cleared = clear(at, avoid)
		-- between two samples the band can still cut through the face (both ends cleared, the chord
		-- not): put cleared points in between where the straight path dips into a ball (Asta 2.12)
		local prev = samples[#samples]
		if prev then
			for k = 1, 3 do
				local mid = prev.at:Lerp(cleared, k / 4)
				local pushed = clear(mid, avoid)
				if (pushed - mid).Magnitude > 0.05 then
					addPoint(pushed, now)
				end
			end
		end
		addPoint(cleared, now)
		return true
	end

	local function draw(now: number)
		for i, gap in gaps do
			local p, q = samples[i], samples[i + 1]
			local fadeA = math.clamp((now - p.born) / style.Life, 0, 1)
			local fadeB = math.clamp((now - q.born) / style.Life, 0, 1)
			local keepA, keepB = 1 - fadeA, 1 - fadeB
			local on = keepB > 0
			gap.glow.Enabled = on
			gap.core.Enabled = on
			if not on then
				continue -- gone: no new sequences for it
			end
			gap.glow.Width0, gap.glow.Width1 = style.Width * keepA, style.Width * keepB
			gap.core.Width0, gap.core.Width1 = style.CoreWidth * keepA, style.CoreWidth * keepB
			gap.glow.Transparency = NumberSequence.new(0.35 + 0.65 * fadeA, 0.35 + 0.65 * fadeB)
			gap.core.Transparency = NumberSequence.new(0.05 + 0.95 * fadeA, 0.05 + 0.95 * fadeB)
		end
	end

	local function finish()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		for _, gap in gaps do
			gap.a0:Destroy()
			gap.a1:Destroy()
		end
		folder:Destroy()
	end

	connection = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if sampling then
			local at, chest, head = nil, nil, nil
			if folder.Parent then
				at, chest, head = sample()
			end
			if not (at and chest and head and now - started <= seconds and addSample(at, chest, head, now)) then
				sampling = false
			end
		end
		draw(now)
		local newest = samples[#samples]
		if not sampling and (not newest or now - newest.born > style.Life) then
			finish()
		end
	end)
end

return SlashArc
