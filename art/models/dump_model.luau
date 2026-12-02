-- Route B of art/models/EXPORT_PLAN.md: READ-ONLY dump of one model under ServerStorage.Models, printed
-- as JSON lines (paste into a read-only execute_luau with the Studio lock; set TARGETS first).
-- It changes nothing in the place: no writes, no Parent changes, no save. Output -> art/models/dump/<Group>/<Name>.json,
-- then art/models/rbxmx_from_dump.py turns it into .rbxmx and rojo packs models/Orel_<Group>.rbxm.
-- Every value is tagged with its type so the converter needs no guessing. Unknown classes are reported
-- (with their property list left empty) so nothing is lost silently.
local TARGETS = { { "Creatures", "W1" } } -- each = path under ServerStorage.Models
local SIZE_ONLY = false -- true: return only the JSON length per model (to plan the read)

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")

local function dumpOne(TARGET: { string }): any
local node: Instance = game:GetService("ServerStorage"):WaitForChild("Models")
for _, n in TARGET do
	node = node:FindFirstChild(n) :: Instance
	assert(node, "not found: " .. table.concat(TARGET, "."))
end

local PART = {
	"CFrame", "Size", "Color", "Material", "MaterialVariant", "Transparency", "Reflectance", "Anchored",
	"CanCollide", "CanQuery", "CanTouch", "CastShadow", "Massless", "Locked",
}
local CLASS_PROPS = {
	Model = { "PrimaryPart", "WorldPivot" },
	MeshPart = { "MeshContent", "TextureContent", "MeshSize", "CollisionFidelity", "RenderFidelity", "DoubleSided" },
	Part = { "Shape" },
	WedgePart = {},
	Bone = { "CFrame" },
	Attachment = { "CFrame", "Visible" },
	Weld = { "Part0", "Part1", "C0", "C1", "Enabled" },
	Motor6D = { "Part0", "Part1", "C0", "C1", "Enabled" },
	WeldConstraint = { "Part0", "Part1", "Enabled" },
	SurfaceAppearance = { "ColorMapContent", "NormalMapContent", "MetalnessMapContent", "RoughnessMapContent", "AlphaMode", "Color" },
	SpecialMesh = { "MeshType", "MeshId", "TextureId", "Scale", "Offset", "VertexColor" },
	Decal = { "Texture", "Face", "Color3", "Transparency" },
	Texture = { "Texture", "Face", "Color3", "Transparency", "StudsPerTileU", "StudsPerTileV" },
	PointLight = { "Brightness", "Range", "Color", "Shadows", "Enabled" },
	SpotLight = { "Brightness", "Range", "Color", "Shadows", "Enabled", "Angle", "Face" },
	Humanoid = { "RigType", "HipHeight", "DisplayDistanceType" },
	AnimationController = {},
	Animator = {},
	Folder = {},
	Configuration = {},
	StringValue = { "Value" }, NumberValue = { "Value" }, BoolValue = { "Value" }, IntValue = { "Value" },
	Vector3Value = { "Value" }, CFrameValue = { "Value" },
}

local list: { Instance } = { node }
for _, d in node:GetDescendants() do
	table.insert(list, d)
end
local index: { [Instance]: number } = {}
for i, inst in list do
	index[inst] = i
end

local function cf(c: CFrame)
	return { c:GetComponents() }
end
local function enc(v: any): any
	local t = typeof(v)
	if t == "CFrame" then
		return { t = "CFrame", v = cf(v) }
	elseif t == "Vector3" then
		return { t = "Vector3", v = { v.X, v.Y, v.Z } }
	elseif t == "Color3" then
		return { t = "Color3", v = { v.R, v.G, v.B } }
	elseif t == "EnumItem" then
		return { t = "Enum", v = v.Value, n = tostring(v) }
	elseif t == "Instance" then
		return { t = "Ref", v = index[v] or 0 }
	elseif t == "Content" then
		return { t = "Content", v = v.Uri or "" }
	elseif t == "boolean" or t == "number" or t == "string" then
		return { t = t, v = v }
	end
	return { t = "unsupported:" .. t }
end

local out, unknown = {}, {}
for i, inst in list do
	local props: { [string]: any } = {}
	local names = CLASS_PROPS[inst.ClassName]
	if names == nil then
		unknown[inst.ClassName] = true
		names = {}
	end
	if inst:IsA("BasePart") then
		for _, p in PART do
			props[p] = enc((inst :: any)[p])
		end
	end
	for _, p in names do
		local ok, value = pcall(function()
			return (inst :: any)[p]
		end)
		if ok and value ~= nil then
			props[p] = enc(value)
		end
	end
	local attrs = {}
	for k, v in inst:GetAttributes() do
		attrs[k] = enc(v)
	end
	table.insert(out, {
		i = i,
		parent = if i == 1 then 0 else index[inst.Parent :: Instance],
		class = inst.ClassName,
		name = inst.Name,
		props = props,
		attrs = attrs,
		tags = CollectionService:GetTags(inst),
	})
end
local unknownList = {}
for k in unknown do
	table.insert(unknownList, k)
end
return {
	path = table.concat(TARGET, "."),
	count = #list,
	unknownClasses = unknownList,
	items = out,
}
end

local results = {}
for _, t in TARGETS do
	local d = dumpOne(t)
	if SIZE_ONLY then
		table.insert(results, d.path .. " " .. #HttpService:JSONEncode(d))
	else
		table.insert(results, HttpService:JSONEncode(d))
	end
end
return table.concat(results, string.char(10)) -- one JSON object per line
