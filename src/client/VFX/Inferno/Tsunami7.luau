--!nocheck
-- Inferno Tsunami V7 (experimental, Orel 2026-12-12): the primary wave as SIMULATED fire.
-- A Blender Mantaflow fire simulation (creative-work/fire-mage/sim/v7, guided by the V5 WaveRig5 C and its rolling
-- life) is rendered offline into transparent flipbook atlases (TsunamiSimAtlas.luau). In the game the wave is a set of
-- world-locked flipbook planes that ride the V5 mover:
--   side  slices: planes across the width (normal = width axis), each holding one width band of the fire, seen from
--         the side they add up to the whole volume
--   back  slices: planes across the length (normal = forward axis), each holding one depth band, seen from behind
--         (the gameplay camera) they add up to the whole volume
-- Each set fades with the camera's angle to it, so the wave keeps its volume and silhouette from the side, from three
-- quarters and from the normal camera behind the caster. Additive (LightEmission 1): colour * alpha = the render.
-- Windup and Charge are V5's. Presentation only; the server's strike timing is unchanged (MageKitConfig.Fire.Tsunami).

local Tsunami7 = {}

local ATLAS = require(script.Parent.TsunamiSimAtlas)

local v = Vector3.new
local function clamp01(x)
	return math.clamp(x, 0, 1)
end
local function smooth(x)
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

local LIFE = 1.55 -- as V5: rise, curl, break, collapse
local O0 = 8 -- the wave frame starts this far ahead of her feet
local DRIFT = 13 -- and rolls forward at this speed

function Tsunami7.new(H, ctx)
	local Inferno, Fx, sfx = ctx.Inferno, ctx.Fx, ctx.sfx
	local run, floorY = Fx.run, Fx.floorY
	local kit = require(script.Parent.Tsunami5).new(H, ctx)

	kit.Hit = {
		function(model)
			local f = H.frame(model)
			local feet = H.feet(model)
			local look = v(f.LookVector.X, 0, f.LookVector.Z).Unit
			local aim = script.Parent:GetAttribute("QAAim") -- QA only: a fixed world direction for filming
			if typeof(aim) == "Vector3" then
				look = v(aim.X, 0, aim.Z).Unit
			end
			local gy = floorY(feet + look * 6)
			local base = CFrame.lookAt(v(feet.X, gy, feet.Z), v(feet.X, gy, feet.Z) + look)
			if sfx then
				sfx("FM_Tsunami_Rise", feet + look * 6, model)
			end
			if not (script.Parent:GetAttribute("Layer") == "wave" or Inferno.on("L2", "beams")) then
				return
			end

			local along = O0
			local mover = Fx.anchor(base * CFrame.new(0, 0, -along), "TsunamiSim")
			local segT = ATLAS.cells / ATLAS.fps -- seconds one atlas plays
			local streams = {}
			for _, s in ATLAS.streams do
				local att = Instance.new("Attachment")
				-- the plane's normal on the attachment's Y (EmissionDirection Top); mover-local axes: x = width,
				-- y = up, z = backward (her forward is -z)
				local n = if s.axis == "side" then Vector3.xAxis else Vector3.zAxis
				if s.flip then
					n = -n -- the plane seen from its other face: the render mirrored left-right
				end
				local up = Vector3.yAxis
				local right = up:Cross(n)
				att.CFrame = CFrame.fromMatrix(v(s.c[1], s.c[2], s.c[3]), right, n)
				att.Parent = mover
				local ems = {}
				for k, id in s.ids do
					local e = Instance.new("ParticleEmitter")
					e.Texture = id
					e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
					e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
					e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
					e.EmissionDirection = Enum.NormalId.Top
					e.Speed = NumberRange.new(0.001)
					e.SpreadAngle = Vector2.zero
					e.Rotation = NumberRange.new(s.rot or 0)
					e.RotSpeed = NumberRange.new(0)
					e.Lifetime = NumberRange.new(segT)
					e.Size = NumberSequence.new(s.s)
					e.Squash = NumberSequence.new(s.sq or 0)
					e.LightEmission = 1
					e.LightInfluence = 0
					e.Brightness = ATLAS.bright or 1
					e.LockedToPart = true
					e.Rate = 0
					e.ZOffset = 0
					e.Transparency = NumberSequence.new(1)
					e.Parent = att
					ems[k] = e
				end
				table.insert(streams, { axis = s.axis, ems = ems })
			end

			local cam = workspace.CurrentCamera
			local fired = 0
			run(ATLAS.cells * #ATLAS.streams[1].ids / ATLAS.fps + 0.05, function(t)
				along = O0 + DRIFT * math.min(t, LIFE)
				mover.CFrame = base * CFrame.new(0, 0, -along)
				-- fire the next atlas of every stream on its boundary (one particle each)
				local seg = math.floor(t / segT) + 1
				if seg > fired and seg <= #ATLAS.streams[1].ids then
					fired = seg
					for _, st in streams do
						st.ems[seg]:Emit(1)
					end
				end
				-- view weights: side planes face the width axis, back planes the forward axis
				local d = mover.CFrame:VectorToObjectSpace(cam.CFrame.LookVector)
				local ws, wb = d.X * d.X, d.Z * d.Z
				local sum = math.max(ws + wb, 1e-3)
				ws, wb = smooth(ws / sum * 1.25 - 0.125), smooth(wb / sum * 1.25 - 0.125)
				for _, st in streams do
					local w = if st.axis == "side" then ws else wb
					local tr = NumberSequence.new(1 - w)
					for _, e in st.ems do
						e.Transparency = tr
					end
				end
			end, function()
				task.delay(0.1, function()
					mover:Destroy()
				end)
			end)
		end,
	}
	return kit
end

return Tsunami7
