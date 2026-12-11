--!strict
-- The Fire Mage's Inferno sprites in the game: the images uploaded to the LegendsOn group (InfernoAssets.Sprites),
-- already coloured through the inferno ramps exactly as the kit's own decoder did (creative-work/fire-mage/upload/
-- export_png.py). Nothing is decoded on the player's device and no editable image is used. Same API as the kit's
-- Sprites module (get / has / prepare / layout), so Inferno.luau runs unchanged.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InfernoAssets = require(ReplicatedStorage.Shared.Config.InfernoAssets)

local Sprites = {}

local function entry(name: string, rampName: string?): { any }?
	local short = string.gsub(name, "^inferno_", "")
	local sprites = InfernoAssets.Sprites
	-- the ramp asked for, else whichever ramp this sprite was exported in (each sprite ships in its own ramp)
	return sprites[short .. "__" .. (rampName or "ramp")]
		or sprites[short .. "__ramp"]
		or sprites[short .. "__smoke"]
		or sprites[short .. "__char"]
end

-- The texture of sprite `name` (e.g. "inferno_fire_sun") in ramp `rampName`, and its flipbook grid (1, 2 or 4).
local warned: { [string]: boolean } = {}
function Sprites.get(name: string, _element: string?, rampName: string?): (Content, number)
	local e = entry(name, rampName)
	if e == nil then
		-- not uploaded yet: draw nothing for this sprite (one warning), never stop the cast
		if not warned[name] then
			warned[name] = true
			warn("[Inferno] no uploaded sprite " .. name .. " / " .. tostring(rampName))
		end
		return Content.none, 1
	end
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
