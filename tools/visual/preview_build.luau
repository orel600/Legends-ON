--!strict
-- Visual preview station: builds a "VisualPreview" folder with one test pad per asset kind (mesh + texture,
-- flipbook ParticleEmitter, Beam, Trail, an optional character model) so a new asset can be looked at in
-- Studio Edit / Play without touching any gameplay system.
-- Run it in the Studio command bar or through Studio MCP execute_luau (Edit). It needs plugin-level access
-- for InsertService:LoadAsset (the asset must belong to the place's creator, e.g. the LegendsOn group).
--
-- Where it goes:
--   * the preview place (tools/visual/preview.project.json, `rojo build tools/visual/preview.project.json
--     -o preview.rbxl`): straight into Workspace;
--   * the game place: ServerStorage.VisualPreview (inert; drag it into Workspace by hand to look at it,
--     and never save the place with it).
-- Edit ASSETS below, then run. Re-running replaces the folder. Mobile check: Studio's Device emulator
-- (Test > Device) plus the counts this script prints (emitters, rate x lifetime, beams, trails, lights).

local ASSETS = {
	MeshModel = 0, -- Model asset id of an uploaded FBX (Open Cloud Model); its first MeshPart is used
	MeshTexture = 0, -- Image id for the mesh's TextureID
	Flipbook = 0, -- Image id of a flipbook sheet
	FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
	CharacterModel = 0, -- optional Model id (a rigged character) to stand on the character pad
}
local IN_WORKSPACE = game.PlaceId == 0 or workspace:FindFirstChild("ScaleRef_5studs") ~= nil -- the preview place

local InsertService = game:GetService("InsertService")
local parent: Instance = if IN_WORKSPACE then workspace else game:GetService("ServerStorage")
local old = parent:FindFirstChild("VisualPreview")
if old then
	old:Destroy()
end
local root = Instance.new("Folder")
root.Name = "VisualPreview"

local function pad(name: string, x: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Size = Vector3.new(6, 0.2, 6)
	p.Position = Vector3.new(x, 0.1, -12)
	p.Color = Color3.fromRGB(40, 44, 52)
	p.Parent = root
	return p
end

local function load(id: number): Instance?
	if id == 0 then
		return nil
	end
	local ok, res = pcall(function()
		return InsertService:LoadAsset(id)
	end)
	if not ok then
		warn(`[VisualPreview] LoadAsset {id} failed: {res}`)
		return nil
	end
	return res
end

-- 1. mesh + texture
local meshPad = pad("Pad_Mesh", -12)
local model = load(ASSETS.MeshModel)
if model then
	local mp = model:FindFirstChildWhichIsA("MeshPart", true)
	if mp then
		mp.Anchored = true
		mp.Parent = root
		mp:PivotTo(CFrame.new(meshPad.Position + Vector3.new(0, mp.Size.Y / 2 + 0.2, 0)))
		if ASSETS.MeshTexture ~= 0 then
			mp.TextureID = `rbxassetid://{ASSETS.MeshTexture}`
		end
	end
	model:Destroy()
end

-- 2. flipbook particles
local fbPad = pad("Pad_Flipbook", -4)
local att = Instance.new("Attachment")
att.Position = Vector3.new(0, 3, 0)
att.Parent = fbPad
local pe = Instance.new("ParticleEmitter")
pe.Name = "FlipbookTest"
pe.Texture = if ASSETS.Flipbook ~= 0
	then `rbxassetid://{ASSETS.Flipbook}`
	else "rbxasset://textures/particles/sparkles_main.dds"
pe.FlipbookLayout = if ASSETS.Flipbook ~= 0 then ASSETS.FlipbookLayout else Enum.ParticleFlipbookLayout.None
pe.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
pe.Lifetime = NumberRange.new(0.6)
pe.Rate = 4
pe.Speed = NumberRange.new(0)
pe.Size = NumberSequence.new(4)
pe.LightEmission = 1
pe.Parent = att

-- 3. beam between two attachments
local beamPad = pad("Pad_Beam", 4)
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Position, a1.Position = Vector3.new(-2.5, 1, 0), Vector3.new(2.5, 4, 0)
a0.Parent, a1.Parent = beamPad, beamPad
local beam = Instance.new("Beam")
beam.Attachment0, beam.Attachment1 = a0, a1
beam.Width0, beam.Width1 = 0.6, 0.2
beam.LightEmission = 1
beam.Color = ColorSequence.new(Color3.fromRGB(140, 60, 255))
beam.Parent = beamPad

-- 4. trail on a spinning part (spins only in Play: a LocalScript-free tween on the server is enough)
local trailPad = pad("Pad_Trail", 12)
local spinner = Instance.new("Part")
spinner.Name = "TrailSpinner"
spinner.Anchored = true
spinner.CanCollide = false
spinner.Size = Vector3.new(0.4, 0.4, 0.4)
spinner.Position = trailPad.Position + Vector3.new(2, 2, 0)
spinner.Parent = root
local t0, t1 = Instance.new("Attachment"), Instance.new("Attachment")
t0.Position, t1.Position = Vector3.new(0, 0.5, 0), Vector3.new(0, -0.5, 0)
t0.Parent, t1.Parent = spinner, spinner
local trail = Instance.new("Trail")
trail.Attachment0, trail.Attachment1 = t0, t1
trail.Lifetime = 0.35
trail.LightEmission = 1
trail.Parent = spinner

-- 5. character pad
local charPad = pad("Pad_Character", 20)
local char = load(ASSETS.CharacterModel)
if char then
	local m = char:FindFirstChildWhichIsA("Model") or char
	m.Parent = root
	m:PivotTo(CFrame.new(charPad.Position + Vector3.new(0, 3, 0)))
	if m ~= char then
		char:Destroy()
	end
end

root.Parent = parent

-- mobile-oriented counts for whatever is in the folder
local emitters, ratexlife, beams, trails, lights, meshes = 0, 0, 0, 0, 0, 0
for _, d in root:GetDescendants() do
	if d:IsA("ParticleEmitter") then
		emitters += 1
		ratexlife += d.Rate * d.Lifetime.Max
	elseif d:IsA("Beam") then
		beams += 1
	elseif d:IsA("Trail") then
		trails += 1
	elseif d:IsA("Light") then
		lights += 1
	elseif d:IsA("MeshPart") then
		meshes += 1
	end
end
print(
	`[VisualPreview] built in {parent:GetFullName()}: meshes {meshes}, emitters {emitters} (~{math.round(ratexlife)} live particles), beams {beams}, trails {trails}, lights {lights}`
)
return `{parent:GetFullName()}.VisualPreview meshes={meshes} emitters={emitters} live~{math.round(ratexlife)} beams={beams} trails={trails}`
