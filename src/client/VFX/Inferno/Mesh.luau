--!nocheck
-- The kit's meshes (modelled in Blender by scripts/blender/meshes.py, shipped as MeshData) built at runtime with
-- EditableMesh, then FROZEN: a client may hold only about 8 live editable meshes at once (Studio, 2026-11:
-- the 9th returns nil whatever its size), so nothing stays editable. Instead:
--   * static meshes (katana, hair, rocks) are built once and frozen into plain mesh content
--   * effects are baked as vertex animation: the same mesh, its per-vertex alpha / colour / shape set for each of
--     N moments of its life, each frozen into its own template ("stages"); a Flip plays them back by showing the
--     two stages around the current moment, crossfaded, while the part moves, turns and scales as a whole
-- Baking ~30 stages of a 650-vertex mesh takes about a quarter of a second at load and no budget afterwards.
--
-- Engine facts (tested in Studio, 2026-11): vertices render at part.CFrame * v and part.Size scales them about
-- the mesh's own origin; per-vertex alpha shows once part.Transparency > 0 (Mesh.T) and survives freezing; Neon
-- keeps its glow. Published games need Experience Settings > Security > Allow Mesh / Image APIs: Mesh.ok() says
-- whether meshes work here, and every caller has a fallback.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Legends ON (Fire Mage, 12-11): the static meshes also ship uploaded to the LegendsOn group (InfernoAssets.Meshes),
-- so they load as plain MeshParts with no editable mesh at all; only the crescent's baked sheet needs one.
local InfernoAssets = require(ReplicatedStorage.Shared.Config.InfernoAssets)

local Mesh = {}
Mesh.T = 0.02 -- the part transparency that switches on per-vertex alpha

local data = nil
local function D()
	data = data or {} -- (Inferno.prepare adds MeshDataInferno)
	return data
end

-- Another kit's meshes in the same format (its own stem, e.g. MeshDataLotus): merged in before it bakes them.
function Mesh.add(more)
	local d = D()
	for name, mesh in more do
		d[name] = mesh
	end
end

local available = nil
function Mesh.ok(): boolean
	if available == nil then
		available = pcall(function()
			local em = AssetService:CreateEditableMesh({})
			assert(em, "no budget")
			em:Destroy()
		end)
		if not available then
			warn(
				"[Inferno] editable meshes are off here (published games: Experience Settings > Security > Allow Mesh / Image APIs). 3D effects fall back to beams."
			)
		end
	end
	return available
end

local folder = nil
local function fxFolder()
	if folder == nil or folder.Parent == nil then
		folder = workspace:FindFirstChild("MageInfernoFx") or Instance.new("Folder")
		folder.Name = "MageInfernoFx"
		folder.Parent = workspace
	end
	return folder
end
Mesh.folder = fxFolder

-- ------------------------------------------------------------------ building (one editable at a time)
local Live = {}
Live.__index = Live

local function build(name: string)
	local d = D()[name]
	assert(d, "[Inferno] no mesh named " .. name)
	local em = AssetService:CreateEditableMesh({})
	assert(em, "[Inferno] no editable-mesh budget left")
	local n = #d.v // 3
	local vid, cid, nid, base, A, B, col =
		table.create(n),
		table.create(n),
		table.create(n),
		table.create(n),
		table.create(n),
		table.create(n),
		table.create(n)
	local hasC, hasN = d.c ~= nil, d.n ~= nil
	local v, a, c, nn = d.v, d.a, d.c, d.n
	for i = 1, n do
		local p = Vector3.new(v[3 * i - 2], v[3 * i - 1], v[3 * i]) / 1000
		base[i] = p
		vid[i] = em:AddVertex(p)
		local cc = if hasC
			then Color3.new(c[3 * i - 2] / 100, c[3 * i - 1] / 100, c[3 * i] / 100)
			else Color3.new(1, 1, 1)
		col[i] = cc
		cid[i] = em:AddColor(cc, 1)
		if hasN then
			nid[i] = em:AddNormal(Vector3.new(nn[3 * i - 2], nn[3 * i - 1], nn[3 * i]) / 100)
		end
		A[i], B[i] = a[2 * i - 1] / 1000, a[2 * i] / 1000
	end
	local t = d.t
	for k = 1, #t, 3 do
		local i, j, l = t[k], t[k + 1], t[k + 2]
		local f = em:AddTriangle(vid[i], vid[j], vid[l])
		em:SetFaceColors(f, { cid[i], cid[j], cid[l] })
		if hasN then
			em:SetFaceNormals(f, { nid[i], nid[j], nid[l] })
		end
		if d.two then
			local g = em:AddTriangle(vid[i], vid[l], vid[j])
			em:SetFaceColors(g, { cid[i], cid[l], cid[j] })
		end
	end
	return setmetatable(
		{ name = name, em = em, n = n, vid = vid, cid = cid, base = base, A = A, B = B, col = col },
		Live
	)
end

function Live:alpha(fn)
	local em, cid, A, B = self.em, self.cid, self.A, self.B
	for i = 1, self.n do
		em:SetColorAlpha(cid[i], math.clamp(fn(i, A[i], B[i]), 0, 1))
	end
end
function Live:color(fn)
	local em, cid, A, B, col = self.em, self.cid, self.A, self.B, self.col
	for i = 1, self.n do
		em:SetColor(cid[i], fn(i, A[i], B[i], col[i]))
	end
end
function Live:shape(fn)
	local em, vid, base, A, B = self.em, self.vid, self.base, self.A, self.B
	for i = 1, self.n do
		em:SetPosition(vid[i], fn(i, base[i], A[i], B[i]))
	end
end
-- The base centre of each piece of a set (spikes, needles): pieces are numbered by attribute B; the base is where
-- attribute A (height along the piece) is 0.
function Live:groups()
	if self.centres then
		return self.centres, self.groupOf
	end
	local sum, count, groupOf = {}, {}, table.create(self.n)
	for i = 1, self.n do
		local g = math.floor(self.B[i] * 1000 + 0.5)
		groupOf[i] = g
		if self.A[i] < 0.01 then
			sum[g] = (sum[g] or Vector3.zero) + self.base[i]
			count[g] = (count[g] or 0) + 1
		end
	end
	local centres = {}
	for g, s in sum do
		centres[g] = s / count[g]
	end
	self.centres, self.groupOf = centres, groupOf
	return centres, groupOf
end

local function partFor(content, props)
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = props and props.shadow == true
	part.Massless = true
	part.Color = Color3.new(1, 1, 1)
	part.Material = props and props.material or Enum.Material.Neon
	part.Transparency = props and props.transparency or Mesh.T
	part.Name = props and props.name or "Fx"
	return part
end

-- Freeze the editable's current state into a MeshPart (plain content: no editable budget kept).
local function freeze(em, props)
	local res, content = AssetService:CreateDataModelContentAsync(Content.fromObject(em))
	if res ~= Enum.CreateContentResult.Success then
		return nil, tostring(res)
	end
	return partFor(content, props)
end

-- Freeze a caller's own EditableMesh (built in code, e.g. the headband) into a MeshPart and release it.
function Mesh.freezeEditable(em, props)
	local p, err = freeze(em, props)
	em:Destroy()
	return p, err
end

-- Freeze an EditableImage (a painted face) into plain content and release it.
function Mesh.freezeImage(img)
	local res, content = AssetService:CreateDataModelContentAsync(Content.fromObject(img))
	img:Destroy()
	if res ~= Enum.CreateContentResult.Success then
		return nil
	end
	return content
end

-- ------------------------------------------------------------------ static meshes
local templates: { [string]: MeshPart } = {}
local building: { [string]: boolean } = {}

-- A frozen MeshPart template of a static mesh (baked colours). Clone it; never parent the template itself.
-- setup(live) may recolour or reshape before freezing. Yields the first time.
function Mesh.template(name: string, setup, key: string?): MeshPart?
	key = key or name
	while building[key] do
		task.wait()
	end
	if templates[key] then
		return templates[key]
	end
	local up = InfernoAssets.Meshes[name]
	if up and setup == nil then
		building[key] = true
		local ok, part = pcall(function()
			local p = partFor(
				Content.fromUri(up[1]),
				{ material = Enum.Material.SmoothPlastic, transparency = 0, name = name }
			)
			p.Size = up[2]
			return p
		end)
		building[key] = nil
		if ok and part then
			templates[key] = part
			return part
		end
		warn("[Inferno] uploaded mesh " .. name .. ": " .. tostring(part))
	end
	if not Mesh.ok() then
		return nil
	end
	building[key] = true
	local ok, part = pcall(function()
		local m = build(name)
		if setup then
			setup(m)
		end
		local p, err =
			freeze(m.em, { material = Enum.Material.SmoothPlastic, transparency = 0, shadow = true, name = name })
		m.em:Destroy()
		assert(p, err)
		return p
	end)
	building[key] = nil
	if not ok then
		warn("[Inferno] static mesh " .. key .. ": " .. tostring(part))
		return nil
	end
	templates[key] = part
	return part
end

-- ------------------------------------------------------------------ baked vertex animation (flipbooks of meshes)
local Flip = {}
Flip.__index = Flip
local flips: { [string]: any } = {}

-- Bake `stages` frozen snapshots of mesh `name`: setup(live) once (colours, rest shape), then step(live, x) for
-- x = 0 .. 1 across the effect's life. props: material. Returns a Flip (or nil). Yields; cached by key.
function Mesh.bake(key: string, name: string, stages: number, setup, step, props)
	while building[key] do
		task.wait()
	end
	if flips[key] then
		return flips[key]
	end
	if not Mesh.ok() then
		return nil
	end
	building[key] = true
	local ok, res = pcall(function()
		local m = build(name)
		if setup then
			setup(m)
		end
		local list, sizes, centres = {}, {}, {}
		for k = 1, stages do
			local x = (k - 1) / math.max(stages - 1, 1)
			step(m, x)
			local p, err = freeze(m.em, props)
			if p == nil then
				warn("[Inferno] bake " .. key .. " stage " .. k .. ": " .. tostring(err))
				break
			end
			p.Transparency = 1
			table.insert(list, p)
			-- a stage whose SHAPE changes (Live:shape) has its own bounds: each frozen part is centred on its own
			-- bbox, so Play:frame places and sizes each stage by its own centre and size (step sets m.box)
			sizes[#list] = p.Size
			centres[#list] = if m.box then m.box else nil
		end
		m.em:Destroy()
		assert(#list >= 2, "too few stages")
		local perStage = props ~= nil and props.shapes == true
		return setmetatable({
			key = key,
			stages = list,
			n = #list,
			rest = list[1].Size,
			sizes = if perStage then sizes else nil,
			centres = if perStage then centres else nil,
			pool = {},
		}, Flip)
	end)
	building[key] = nil
	if not ok then
		warn("[Inferno] bake " .. key .. ": " .. tostring(res))
		return nil
	end
	flips[key] = res
	return res
end

-- the mesh's bbox centre measured from its modelled origin (the exporter's o): where a part's pivot sits
function Mesh.offset(name: string): Vector3
	local d = D()[name]
	if d == nil or d.o == nil then
		return Vector3.zero
	end
	return Vector3.new(d.o[1], d.o[2], d.o[3]) / 1000
end

function Mesh.flip(key: string)
	return flips[key]
end

-- One playing copy of a flip: all its stages cloned (hidden), shown two at a time.
local Play = {}
Play.__index = Play

function Flip:spawn()
	local p = table.remove(self.pool)
	if p == nil then
		local parts = {}
		for i, t in self.stages do
			local c = t:Clone()
			c.Transparency = 1
			parts[i] = c
		end
		p = setmetatable({ flip = self, parts = parts, shown = {} }, Play)
	end
	for _, c in p.parts do
		c.Parent = fxFolder()
	end
	p.dead = false
	return p
end

-- Show the moment x (0..1 of the baked life) at cf, scaled by s (a number or a Vector3 of per-axis factors),
-- with an overall opacity k (0..1). Two neighbouring stages are crossfaded so the motion is continuous.
function Play:frame(x: number, cf: CFrame, s, k: number?)
	local n = self.flip.n
	local f = math.clamp(x, 0, 1) * (n - 1)
	local i = math.floor(f)
	local w = f - i
	if i >= n - 1 then
		i, w = n - 2, 1
	end
	local a, b = self.parts[i + 1], self.parts[i + 2]
	k = k or 1
	if self.solid and k >= 0.999 then
		-- an opaque body (a curl that overlaps itself): one stage at a time, fully opaque, so the depth test sorts
		-- its own surfaces; a crossfade makes both parts translucent and the far side shows through in triangles
		if w >= 0.5 then
			a, b = b, a
		end
		w = 0
	end
	for part in self.shown do
		if part ~= a and part ~= b then
			part.Transparency = 1
			self.shown[part] = nil
		end
	end
	local sv = if typeof(s) == "Vector3" then s else Vector3.one * math.max(s, 0.001)
	local size = self.flip.rest * sv
	local sizes, centres = self.flip.sizes, self.flip.centres
	local wa, wb = (1 - w) * k, w * k
	-- a part's own transparency multiplies its vertex alpha: opacity w -> transparency 1 - w (never under Mesh.T)
	for _, pair in { { a, wa, i + 1 }, { b, wb, i + 2 } } do
		local part, wgt, idx = pair[1], pair[2], pair[3]
		if wgt <= 0.004 then
			part.Transparency = 1
			self.shown[part] = nil
		else
			part.Transparency = if self.solid and wgt >= 0.999 then 0 else math.max(Mesh.T, 1 - wgt)
			if sizes then
				-- cf is the mesh's modelled origin; this stage's part sits at its own bbox centre
				part.CFrame = cf * CFrame.new((centres[idx] or Vector3.zero) * sv)
				part.Size = sizes[idx] * sv
			else
				part.CFrame = cf
				part.Size = size
			end
			self.shown[part] = true
		end
	end
end

function Play:color(c: Color3)
	for _, part in self.parts do
		part.Color = c
	end
end

function Play:free()
	if self.dead then
		return
	end
	self.dead = true
	for _, part in self.parts do
		part.Transparency = 1
		part.Color = Color3.new(1, 1, 1)
		part.Parent = nil
	end
	table.clear(self.shown)
	local pool = self.flip.pool
	if #pool < 6 then
		table.insert(pool, self)
	else
		for _, part in self.parts do
			part:Destroy()
		end
	end
end

return Mesh
