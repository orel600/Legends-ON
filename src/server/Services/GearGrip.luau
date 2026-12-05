--!strict
-- Finds where a sword's handle is from the mesh itself, so no sword needs a hand-tuned grip number
-- (Nir 4.12: "is there a way we don't have to fit every sword one by one?").
-- Reads the mesh's vertices once (EditableMesh, then freed), cuts it into slices along its longest
-- side and measures how wide each slice is. The handle is the long narrow run at one end, the guard
-- is where it suddenly gets wide; the hand sits just below the guard (GearConfig.AutoGrip). The
-- narrower half is the pommel end, which also tells which way is up. Anything that does not look
-- like a clear handle is flagged in the output and the item keeps its GearConfig.Looks numbers.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)

local Cfg = GearConfig.AutoGrip

export type Grip = { share: number, flip: boolean?, handle: number, guard: number }

local GearGrip = {}

local function axis(v: Vector3, i: number): number
	return if i == 1 then v.X elseif i == 2 then v.Y else v.Z
end

local function load(mesh: MeshPart): any?
	local ok, result = pcall(function()
		return (AssetService :: any):CreateEditableMeshAsync(Content.fromUri(mesh.MeshId))
	end)
	if ok and result then
		return result
	end
	ok, result = pcall(function()
		return (AssetService :: any):CreateEditableMeshAsync(mesh.MeshId)
	end)
	return if ok then result else nil
end

-- The grip for this mesh, or nil and the reason. length = the sword's length in game (studs).
function GearGrip.measure(mesh: MeshPart, length: number): (Grip?, string?)
	local editable = load(mesh)
	if not editable then
		return nil, "mesh could not be read (EditableMesh refused)"
	end
	local positions: { Vector3 } = {}
	local ok = pcall(function()
		for _, id in editable:GetVertices() do
			table.insert(positions, editable:GetPosition(id))
		end
	end)
	pcall(function()
		editable:Destroy()
	end)
	if not ok or #positions < 12 then
		return nil, "no vertices"
	end
	-- the longest side, the same rule GearModels.upright stands the mesh up by
	local size = mesh.MeshSize
	local order = { 1, 2, 3 }
	table.sort(order, function(a, b)
		return axis(size, a) > axis(size, b)
	end)
	local long, mid, thin = order[1], order[2], order[3]
	local lo, hi = math.huge, -math.huge
	for _, p in positions do
		local t = axis(p, long)
		lo, hi = math.min(lo, t), math.max(hi, t)
	end
	if hi - lo <= 0 then
		return nil, "flat mesh"
	end
	local bins = Cfg.Bins
	local minA, maxA, minB, maxB = {}, {}, {}, {}
	for i = 1, bins do
		minA[i], maxA[i], minB[i], maxB[i] = math.huge, -math.huge, math.huge, -math.huge
	end
	for _, p in positions do
		local i = math.clamp(math.floor((axis(p, long) - lo) / (hi - lo) * bins) + 1, 1, bins)
		local a, b = axis(p, mid), axis(p, thin)
		minA[i], maxA[i] = math.min(minA[i], a), math.max(maxA[i], a)
		minB[i], maxB[i] = math.min(minB[i], b), math.max(maxB[i], b)
	end
	local width: { number } = {}
	local widest = 0
	for i = 1, bins do
		local w = if maxA[i] >= minA[i] then math.max(maxA[i] - minA[i], maxB[i] - minB[i]) else 0
		width[i] = w
		widest = math.max(widest, w)
	end
	if widest <= 0 then
		return nil, "no width"
	end
	-- which end is the pommel: compare the typical (median) width of the last EndShare of each end.
	-- The handle end is mostly narrow grip; the tip end is mostly blade. (A sum over each half was
	-- fooled by a wide guard sitting in the handle half: Asta 3, 4.12, 3 swords read upside down.)
	local span = math.max(2, math.floor(bins * Cfg.EndShare))
	local function median(from: number, to: number): number
		local list = {}
		for k = from, to do
			table.insert(list, width[k])
		end
		table.sort(list)
		return list[math.ceil(#list / 2)]
	end
	local low, high = median(1, span), median(bins - span + 1, bins)
	local flip = low > high
	local sure = math.max(low, high) / math.max(math.min(low, high), 1e-6) >= Cfg.SureRatio
	local w: { number } = {}
	for i = 1, bins do
		w[i] = width[if flip then bins + 1 - i else i] / widest
	end
	-- the longest narrow run in the pommel half = the handle; the bin after it = the guard
	local limit = math.floor(bins * Cfg.MaxGuardShare)
	local bestStart, bestEnd = 0, 0
	local i = 1
	while i <= limit do
		if w[i] < Cfg.NarrowShare then
			local j = i
			while j <= limit and w[j] < Cfg.NarrowShare do
				j += 1
			end
			if j - i > bestEnd - bestStart then
				bestStart, bestEnd = i, j
			end
			i = j
		else
			i += 1
		end
	end
	local handle = (bestEnd - bestStart) / bins
	local guard = (bestEnd - 1) / bins
	if handle < Cfg.MinHandleShare then
		return nil, `no clear handle (narrow run {math.floor(handle * 100)}% of the length)`
	end
	if bestEnd > limit then
		return nil, "the narrow part runs past the lower half: no guard found"
	end
	local middle = (bestStart - 1 + bestEnd - 1) / 2 / bins
	local share = math.max(guard - Cfg.GripBelowGuard / length, middle)
	return { share = share, flip = if sure then flip else nil, handle = handle, guard = guard }, nil
end

return GearGrip
