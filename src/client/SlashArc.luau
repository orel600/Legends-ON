--!strict
-- A smooth slash crescent that follows a blade tip (Asta 2.12: the Trail is angular and the VFX
-- Studio slash sprite hung on the hero's body for a second). Client only, purely visual.
--
-- Each frame of the strike the tip is sampled; between samples the path is filled in with a
-- Catmull-Rom curve, so even a 0.09 s, 140 degree swing (5-6 frames) reads as a round arc. The arc is
-- drawn with camera-facing Beams: a wide coloured glow and a thin white-hot core, widest at the
-- blade and thinning / fading towards the tail. Every point fades out `Life` seconds after it was
-- laid, so the crescent chases the blade and is gone right after the swing.

local RunService = game:GetService("RunService")

local SlashArc = {}

export type Style = {
	Color: Color3, -- the glow
	CoreColor: Color3, -- the thin bright centre line
	Width: number, -- studs, the glow at the blade
	CoreWidth: number,
	Life: number, -- seconds a point stays before it is gone
	Substeps: number, -- curve points between two frame samples
	MaxPoints: number, -- safety cap per arc
}

type Point = { at: Vector3, born: number }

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

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

local function beam(a0: Attachment, a1: Attachment, color: Color3, parent: Instance): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(color)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = 1
	b.Parent = parent
	return b
end

-- Follows `sample()` (the tip in world space, nil = stop) for `seconds`, starting now.
function SlashArc.follow(sample: () -> Vector3?, seconds: number, style: Style)
	local root = anchor()
	local folder = Instance.new("Folder")
	folder.Name = "SlashArc"
	folder.Parent = root
	local samples: { Point } = {} -- raw frame samples
	local points: { Point } = {} -- the smoothed curve
	local attachments: { Attachment } = {}
	local glows: { Beam } = {}
	local cores: { Beam } = {}
	local started = os.clock()
	local sampling = true
	local connection: RBXScriptConnection? = nil

	local function addSample(at: Vector3, now: number)
		local last = samples[#samples]
		if last and (last.at - at).Magnitude < 0.05 then
			return
		end
		table.insert(samples, { at = at, born = now })
		local n = #samples
		if n < 2 then
			table.insert(points, { at = at, born = now })
			return
		end
		-- fill the segment samples[n-1] -> samples[n] (the end tangent uses a mirrored next point)
		local p1, p2 = samples[n - 1], samples[n]
		local p0 = if n >= 3 then samples[n - 2].at else p1.at - (p2.at - p1.at)
		local p3 = p2.at + (p2.at - p1.at)
		for i = 1, style.Substeps do
			local t = i / style.Substeps
			table.insert(points, {
				at = catmull(p0, p1.at, p2.at, p3, t),
				born = p1.born + (p2.born - p1.born) * t,
			})
		end
		-- the previous segment's end tangent can now use the real next point: refit it
		if n >= 3 then
			local q0 = if n >= 4 then samples[n - 3].at else samples[n - 2].at - (samples[n - 1].at - samples[n - 2].at)
			local q1, q2 = samples[n - 2], samples[n - 1]
			local first = #points - 2 * style.Substeps + 1
			for i = 1, style.Substeps do
				local point = points[first + i - 1]
				if point then
					point.at = catmull(q0, q1.at, q2.at, p2.at, i / style.Substeps)
				end
			end
		end
		while #points > style.MaxPoints do
			table.remove(points, 1)
		end
	end

	local function draw(now: number)
		-- one attachment per point, one glow + one core beam per gap
		while #attachments < #points do
			local a = Instance.new("Attachment")
			a.Parent = root
			table.insert(attachments, a)
		end
		while #glows < #points - 1 do
			local i = #glows + 1
			table.insert(glows, beam(attachments[i], attachments[i + 1], style.Color, folder))
			table.insert(cores, beam(attachments[i], attachments[i + 1], style.CoreColor, folder))
		end
		for i, point in points do
			attachments[i].WorldPosition = point.at
		end
		for i = 1, #glows do
			local a, b = points[i], points[i + 1]
			local glow, core = glows[i], cores[i]
			if not a or not b then
				glow.Enabled = false
				core.Enabled = false
				continue
			end
			local fadeA = math.clamp((now - a.born) / style.Life, 0, 1)
			local fadeB = math.clamp((now - b.born) / style.Life, 0, 1)
			local keepA, keepB = 1 - fadeA, 1 - fadeB
			glow.Enabled = keepB > 0
			core.Enabled = keepB > 0
			if keepB <= 0 then
				continue -- gone: no new sequences for it
			end
			glow.Width0, glow.Width1 = style.Width * keepA, style.Width * keepB
			core.Width0, core.Width1 = style.CoreWidth * keepA, style.CoreWidth * keepB
			glow.Transparency = NumberSequence.new(0.35 + 0.65 * fadeA, 0.35 + 0.65 * fadeB)
			core.Transparency = NumberSequence.new(0.05 + 0.95 * fadeA, 0.05 + 0.95 * fadeB)
		end
	end

	local function finish()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		for _, a in attachments do
			a:Destroy()
		end
		folder:Destroy()
	end

	connection = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if sampling then
			local at = if folder.Parent then sample() else nil
			if at and now - started <= seconds then
				addSample(at, now)
			else
				sampling = false
			end
		end
		draw(now)
		local newest = points[#points]
		if not sampling and (not newest or now - newest.born > style.Life) then
			finish()
		end
	end)
end

return SlashArc
