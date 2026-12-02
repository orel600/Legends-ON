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
	MinRadius: number, -- studs from the pivot: the arc stays at least this far out (off the body)
	Segments: number, -- beam segments per gap (smoothness)
	MaxGaps: number, -- safety cap per arc
}

type Sample = { at: Vector3, pivot: Vector3, born: number }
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

-- Lays one gap from sample `p` to sample `q` as a circular arc round their mean pivot.
local function fit(gap: Gap, p: Sample, q: Sample, minRadius: number)
	local pivot = (p.pivot + q.pivot) / 2
	local ra, rb = p.at - pivot, q.at - pivot
	-- keep the arc off the body: push both ends out to MinRadius (same direction)
	if ra.Magnitude < minRadius and ra.Magnitude > 1e-3 then
		ra = ra.Unit * minRadius
	end
	if rb.Magnitude < minRadius and rb.Magnitude > 1e-3 then
		rb = rb.Unit * minRadius
	end
	local a, b = pivot + ra, pivot + rb
	local normal = ra:Cross(rb)
	local angle = if ra.Magnitude > 1e-3 and rb.Magnitude > 1e-3
		then math.acos(math.clamp(ra.Unit:Dot(rb.Unit), -1, 1))
		else 0
	if normal.Magnitude < 1e-4 or angle < math.rad(2) then
		-- (nearly) straight: a plain beam
		local along = b - a
		local x = if along.Magnitude > 1e-4 then along.Unit else Vector3.xAxis
		local up = if math.abs(x.Y) < 0.95 then Vector3.yAxis else Vector3.zAxis
		local y = (up - x * up:Dot(x)).Unit
		gap.a0.CFrame = CFrame.fromMatrix(a, x, y)
		gap.a1.CFrame = CFrame.fromMatrix(b, x, y)
		gap.glow.CurveSize0, gap.glow.CurveSize1 = 0, 0
		gap.core.CurveSize0, gap.core.CurveSize1 = 0, 0
		return
	end
	local n = normal.Unit
	local ta = n:Cross(ra).Unit -- turning from ra towards rb
	local tb = n:Cross(rb).Unit
	local radius = (ra.Magnitude + rb.Magnitude) / 2
	local handle = 4 / 3 * math.tan(angle / 4) * radius
	-- Beam control points: Attachment0 + CurveSize0 * Axis0 and Attachment1 - CurveSize1 * Axis1
	gap.a0.CFrame = CFrame.fromMatrix(a, ta, n)
	gap.a1.CFrame = CFrame.fromMatrix(b, tb, n)
	gap.glow.CurveSize0, gap.glow.CurveSize1 = handle, handle
	gap.core.CurveSize0, gap.core.CurveSize1 = handle, handle
end

-- Follows `sample()` (tip and pivot in world space, nil = stop) for `seconds`, starting now.
function SlashArc.follow(sample: () -> (Vector3?, Vector3?), seconds: number, style: Style)
	local root = anchor()
	local folder = Instance.new("Folder")
	folder.Name = "SlashArc"
	folder.Parent = root
	local samples: { Sample } = {}
	local gaps: { Gap } = {}
	local started = os.clock()
	local sampling = true
	local connection: RBXScriptConnection? = nil

	local function addSample(at: Vector3, pivot: Vector3, now: number)
		local last = samples[#samples]
		if last and (last.at - at).Magnitude < 0.05 then
			return
		end
		table.insert(samples, { at = at, pivot = pivot, born = now })
		if #samples < 2 or #gaps >= style.MaxGaps then
			return
		end
		local a0 = Instance.new("Attachment")
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Parent = root
		local gap: Gap = {
			a0 = a0,
			a1 = a1,
			glow = beam(a0, a1, style.Color, style.Segments, folder),
			core = beam(a0, a1, style.CoreColor, style.Segments, folder),
		}
		table.insert(gaps, gap)
		fit(gap, samples[#samples - 1], samples[#samples], style.MinRadius)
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
			local at, pivot = nil, nil
			if folder.Parent then
				at, pivot = sample()
			end
			if at and pivot and now - started <= seconds then
				addSample(at, pivot, now)
			else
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
