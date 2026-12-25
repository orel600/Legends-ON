--!strict
-- The Storm kit's sprites in the game: the images uploaded to the LegendsOn group (StormAssets.Sprites), already
-- coloured through the storm ramps exactly as the kit's own decoder did (creative-work/warrior-aaa/vfx/upload/
-- export_png.py). Nothing is decoded on the player's device and no editable image is used. Same API as the kit's
-- Sprites module (get / has / prepare / layout), so Storm.luau runs unchanged.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StormAssets = require(ReplicatedStorage.Shared.Config.StormAssets)

local Sprites = {}

local function entry(name: string, rampName: string?): { any }?
	local short = string.gsub(name, "^storm_", "")
	return StormAssets.Sprites[short .. "__" .. (rampName or "ramp")]
end

-- The texture of sprite `name` (e.g. "storm_bolts") in ramp `rampName`, and its flipbook grid (1, 2 or 4).
function Sprites.get(name: string, _element: string?, rampName: string?): (Content, number)
	local e = entry(name, rampName)
	assert(e, "[Storm] no uploaded sprite " .. name .. " / " .. tostring(rampName))
	return Content.fromUri(e[1]), e[2]
end

function Sprites.has(name: string): boolean
	return entry(name, "ramp") ~= nil or entry(name, "smoke") ~= nil or entry(name, "char") ~= nil
end

-- Preload every image this kit uses (in the background: a cast never waits on it).
function Sprites.prepare(_element: string, list: { { any } })
	local ids = {}
	for _, item in list do
		local e = entry(item[1], item[2])
		if e then
			local d = Instance.new("Decal")
			d.Texture = e[1]
			table.insert(ids, d)
		end
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(ids)
		end)
	end)
end

function Sprites.layout(grid: number): Enum.ParticleFlipbookLayout
	return if grid == 4
		then Enum.ParticleFlipbookLayout.Grid4x4
		elseif grid == 2 then Enum.ParticleFlipbookLayout.Grid2x2
		else Enum.ParticleFlipbookLayout.None
end

return Sprites
