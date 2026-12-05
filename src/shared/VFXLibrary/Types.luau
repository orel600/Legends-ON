--!strict
-- The shape of a library effect (vfx-library/Documentation/ARCHITECTURE.md). An effect is pure data: a list
-- of layers on one clock (seconds after Play). The runtime (src/client/VFX/Library) draws each layer with the
-- Roblox system its Kind names, so every effect mixes several of the five systems by construction.
--
-- Kinds and their system:
--   Burst    (1) ParticleEmitter:Emit           sparks, shards, smoke, flipbook sheets (Grid textures)
--   Flash    (2) camera-facing billboard image  core flash / star / impact lines, scaled and faded
--   Streaks  (3) Trails on flying motes          energy trails that arc out of the impact
--   Bolts    (3) Beams on jittering joints        jagged lightning bolts along the floor, flickering
--   Shell    (4) Ball parts                      the main burst volume: black core inside a neon rim shell
--   Ring     (4) MeshPart / disc, tweened        shockwaves on the floor or facing the camera
--   Spikes   (4) wedge parts radiating out       the anime spike burst, real 3D volumes
--   Debris   (4) chunks on ballistic arcs        rocks thrown out of the floor, bounce and fade
--   Decal    (4) flat mesh on the floor          ground crack / scorch that lingers
--   Light    (5) one PointLight pulse            counts against the global light budget
--   Post     (5) ColorCorrection pulse + invert frames (local screen, near the camera only)
--   Sound        a 3D sound at the effect
--   Shake        camera shake through CameraNudge (near the camera only)
--
-- Colour roles: "Dark" (black core), "Rim" (effect colour), "Core" (white-hot), "Accent", and "Floor" (the
-- floor's own colour, lightened), "Smoke" -> "Haze" (dark dust ramp; palettes without them use Dark and
-- Dark mixed with a little Rim). Sizes are in studs
-- at Scale 1; counts are at tier scale 1 (the runtime multiplies by the tier's Scale and the Intensity).

export type Layer = {
	Kind: string,
	At: number?, -- start, seconds after Play (default 0)
	Life: number, -- seconds this layer lives
	Tier: number?, -- lowest quality tier that draws it (default 1 = always, also on phones)
	Role: string?, -- colour role
	Role2: string?, -- second colour role (end of life / outline)
	-- Kind-specific fields (all optional; see the runtime for defaults)
	Texture: string?,
	Count: number?,
	Size: number?,
	Size2: number?,
	From: number?,
	To: number?,
	Speed: number?,
	Speed2: number?,
	Spread: number?, -- degrees from the normal (180 = all round)
	Drag: number?,
	Gravity: number?,
	Rise: number?,
	Spin: number?,
	Height: number?,
	Thickness: number?,
	Face: string?, -- "Ground" (flat on the normal's plane) / "Camera" (faces the camera) / "Random"
	Mesh: string?, -- VFXLibraryConfig.Meshes key; a neon disc is used if it is missing
	Emission: number?, -- LightEmission
	Brightness: number?,
	Range: number?,
	Strength: number?,
	Frames: number?, -- invert frames
	Sound: string?, -- VFXLibraryConfig.Sounds key
	Volume: number?,
	Hold: number?, -- seconds a value holds before it fades
	Offset: number?, -- studs along the normal
	Segments: number?, -- Bolts: joints per bolt
	Fade0: number?, -- Burst / Flash: transparency at birth (default 0)
	Sky: boolean?, -- Bolts: one bolt straight down from Size studs above onto the effect
	Disc: boolean?, -- Burst: a flat ring of particles flying outward
	Ground: boolean?, -- Burst: emitted from the floor under the effect
	Sat: number?, -- Post: saturation offset held after the hit (negative = desaturate)
	Tint: string?, -- Debris: colour role for the chunks (default: the floor colour mixed with Role)
}

export type Effect = {
	Name: string,
	Category: string, -- one of the ten library categories
	Doc: string, -- one line: what it is, where it is used
	Palette: string?, -- default palette (VFXLibraryConfig.Palettes)
	Priority: number?, -- higher evicts lower when the active cap is full (default 1)
	Layers: { Layer },
}

return {}
