--!strict
-- Fire Mage (Orel 12-11): the LegendsOn group (1009357979) asset ids of the Inferno kit, uploaded with the group key by
-- art/vfx/fire-mage/upload/upload_group.py (results: art/vfx/fire-mage/upload/*.json). Sources: creative-work/fire-mage
-- (vfx-designer sprites coloured through Elements.inferno by upload/export_png.py; sfx-designer sounds later).

local InfernoAssets = {}

-- sprite -> { image id, flipbook grid (1, 2 or 4) }; the key is <name>__<ramp>
InfernoAssets.Sprites = {} :: { [string]: { any } }

-- static meshes as uploaded MeshParts (none: every Inferno solid is a baked vertex flipbook, VFX/Inferno/Mesh.bake)
InfernoAssets.Meshes = {} :: { [string]: { any } }

-- sound file -> its takes (sfx-designer, after Orel's yes on the sound estimate)
InfernoAssets.Sounds = {} :: { [string]: { string } }

return InfernoAssets
