--!strict
-- The class picker's 3D hero (CharacterSelect): the player's OWN avatar holding the class weapon in
-- the class's carry pose (HeroPoseConfig Hold, the same numbers HeroPose uses in the world), in a
-- ViewportFrame, slowly turning and breathing. After a pick it strikes the class's charge pose.
--
-- Since 4.12 live heroes wear Orel's hero bodies (ModelSwapConfig.HeroVisuals), which this hand-posed
-- clone cannot pose: it shows the player's own R15 avatar again (TODO: the class's hero body). The clone is anchored and posed by hand (forward kinematics over its
-- joints), so nothing here depends on physics or the Animator. Weapons come from
-- ReplicatedStorage.<ReplicatedAssets>.<WeaponsFolder> (server ModelSwap copies them); without them,
-- or without a character, the preview shows what it can (weapons alone, or the avatar alone).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CharacterSelectConfig = require(ReplicatedStorage.Shared.Config.CharacterSelectConfig)
local GearConfig = require(ReplicatedStorage.Shared.Config.GearConfig)
local HeroPoseConfig = require(ReplicatedStorage.Shared.Config.HeroPoseConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)

local Look = CharacterSelectConfig.Look

local ClassPreview = {}
ClassPreview.__index = ClassPreview

type WeldLink = { a: BasePart, b: BasePart, offset: CFrame } -- b = a * offset
-- A joint copied out of the clone (the clone's own joints are switched off: between anchored parts a
-- live joint drags its neighbours whenever one part's CFrame is set).
type JointLink = { part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame, name: string, motor: boolean }
type Mount = { weapon: Model, part: BasePart?, local_: CFrame } -- weapon pivot = part * local_ (nil part = stage)

export type Preview = typeof(setmetatable(
	{} :: {
		viewport: ViewportFrame,
		world: WorldModel,
		camera: Camera,
		hero: Model?,
		root: BasePart?,
		joints: { JointLink },
		welds: { WeldLink },
		rest: { [BasePart]: CFrame }, -- every part relative to the root, as cloned
		parts: { BasePart },
		mounts: { Mount },
		classId: string?,
		hold: { [string]: CFrame },
		power: { [string]: CFrame }?,
		powerUntil: number,
		clock: number,
		focus: Vector3,
	},
	ClassPreview
))

local function degrees(v: Vector3?): CFrame
	local d = v or Vector3.zero
	return CFrame.Angles(math.rad(d.X), math.rad(d.Y), math.rad(d.Z))
end

local function toPose(pose: HeroPoseConfig.Pose?): { [string]: CFrame }
	local out = {}
	if pose then
		for name, v in pose do
			out[name] = degrees(v)
		end
	end
	return out
end

-- Things a still preview must not carry: scripts, sounds, name tags, effects, the old weapon.
local STRIP = { "BaseScript", "Sound", "BillboardGui", "SurfaceGui", "ForceField", "Highlight", "ProximityPrompt" }

local function strip(model: Model)
	-- the hero body (SwappedVisual) and what rides its bones (worn gear, weapons) do not survive a
	-- clone's hand posing: the preview shows the plain avatar with the class weapon instead
	local hadHeroBody = model:FindFirstChild(ModelSwapConfig.VisualName) ~= nil
	for _, name in { "KitWeapon", ModelSwapConfig.VisualName, GearConfig.WornFolder, "KitArmor" } do
		local found = model:FindFirstChild(name)
		if found then
			found:Destroy()
		end
	end
	if hadHeroBody then
		-- ModelSwap hid the avatar under the hero body (Transparency 1): show it again in the clone
		-- (Asta 3, 4.12: the picker showed no body, only floating loot)
		for _, item in model:GetDescendants() do
			local isBodyPart = item:IsA("BasePart")
				and item.Name ~= "HumanoidRootPart"
				and not string.find(item.Name, "Proxy", 1, true) -- grip / worn / mount proxies stay hidden
			if isBodyPart or item:IsA("Decal") then
				(item :: any).Transparency = 0
			end
		end
	end
	for _, item in model:GetDescendants() do
		for _, class in STRIP do
			if item:IsA(class) then
				item:Destroy()
				break
			end
		end
	end
end

local function weaponTemplate(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild(ModelSwapConfig.ReplicatedAssets)
	local folder = if assets then assets:FindFirstChild(ModelSwapConfig.WeaponsFolder) else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	return if found and found:IsA("Model") then found else nil
end

local function findGrip(part: BasePart, grip: string?): Attachment?
	if not grip or grip == "" then
		return nil
	end
	for _, name in { grip, (string.gsub(grip, "Attachment$", "")) } do
		local found = part:FindFirstChild(name)
		if found and found:IsA("Attachment") then
			return found
		end
	end
	return nil
end

local function anchorAll(model: Instance)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		elseif part:IsA("JointInstance") or part:IsA("WeldConstraint") or part:IsA("RigidConstraint") then
			(part :: WeldConstraint).Enabled = false -- every part is placed by hand (see JointLink)
		end
	end
end

function ClassPreview.new(viewport: ViewportFrame): Preview
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = Look.CameraFov
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.BackgroundTransparency = 1
	viewport.Ambient = Color3.fromRGB(150, 140, 130)
	viewport.LightColor = Color3.fromRGB(255, 244, 228)
	viewport.LightDirection = Vector3.new(-0.6, -1, 0.8)
	local self = setmetatable({
		viewport = viewport,
		world = world,
		camera = camera,
		hero = nil :: Model?,
		root = nil :: BasePart?,
		joints = {} :: { JointLink },
		welds = {} :: { WeldLink },
		rest = {} :: { [BasePart]: CFrame },
		parts = {} :: { BasePart },
		mounts = {} :: { Mount },
		classId = nil :: string?,
		hold = {} :: { [string]: CFrame },
		power = nil :: { [string]: CFrame }?,
		powerUntil = 0,
		clock = 0,
		focus = Vector3.zero,
	}, ClassPreview)
	return self
end

-- (Re)clones the local player's avatar. Call on open: it picks up a new avatar or outfit.
function ClassPreview.refreshAvatar(self: Preview)
	if self.hero then
		self.hero:Destroy()
		self.hero = nil
		self.root = nil
	end
	self.joints, self.welds, self.rest, self.parts = {}, {}, {}, {}
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local wasArchivable = character.Archivable
	character.Archivable = true
	local ok, clone = pcall(function(): Model
		return character:Clone()
	end)
	character.Archivable = wasArchivable
	if not ok or not clone then
		return
	end
	strip(clone)
	local humanoid = clone:FindFirstChildOfClass("Humanoid")
	if humanoid then -- kept: 2D clothing (Shirt / Pants) only draws on a humanoid
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.RequiresNeck = false
		humanoid.BreakJointsOnDeath = false
	end
	local cloneRoot = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cloneRoot then
		clone:Destroy()
		return
	end
	anchorAll(clone)
	local rootFrame = cloneRoot.CFrame
	for _, item in clone:GetDescendants() do
		if item:IsA("BasePart") then
			self.rest[item] = rootFrame:ToObjectSpace(item.CFrame)
			table.insert(self.parts, item)
		elseif item:IsA("JointInstance") then
			local joint = item :: JointInstance
			local p0, p1 = joint.Part0, joint.Part1
			if p0 and p1 then
				table.insert(self.joints, {
					part0 = p0,
					part1 = p1,
					c0 = joint.C0,
					c1 = joint.C1,
					name = joint.Name,
					motor = joint:IsA("Motor6D"),
				})
			end
		elseif item:IsA("WeldConstraint") or item:IsA("RigidConstraint") then
			local a: BasePart?, b: BasePart? = nil, nil
			if item:IsA("WeldConstraint") then
				a, b = item.Part0, item.Part1
			else
				local rigid = item :: RigidConstraint
				a = if rigid.Attachment0 then rigid.Attachment0.Parent :: BasePart? else nil
				b = if rigid.Attachment1 then rigid.Attachment1.Parent :: BasePart? else nil
			end
			if a and b and a:IsA("BasePart") and b:IsA("BasePart") then
				table.insert(self.welds, { a = a, b = b, offset = a.CFrame:ToObjectSpace(b.CFrame) })
			end
		end
	end
	clone.Name = "Hero"
	clone.Parent = self.world
	self.hero = clone
	self.root = cloneRoot
end

-- Places every part for this root frame and pose (joint name -> Transform).
function ClassPreview._solve(self: Preview, rootFrame: CFrame, pose: { [string]: CFrame }): { [BasePart]: CFrame }
	local placed: { [BasePart]: CFrame } = {}
	local root = self.root
	if not root then
		return placed
	end
	placed[root] = rootFrame
	local changed = true
	local guard = 0
	while changed and guard < 32 do
		changed = false
		guard += 1
		for _, joint in self.joints do
			local p0, p1 = joint.part0, joint.part1
			local c0, c1 = joint.c0, joint.c1
			local t = if joint.motor then pose[joint.name] or CFrame.identity else CFrame.identity
			local f0, f1 = placed[p0], placed[p1]
			if f0 and not f1 then
				placed[p1] = f0 * c0 * t * c1:Inverse()
				changed = true
			elseif f1 and not f0 then
				placed[p0] = f1 * c1 * t:Inverse() * c0:Inverse()
				changed = true
			end
		end
		for _, link in self.welds do
			local fa, fb = placed[link.a], placed[link.b]
			if fa and not fb then
				placed[link.b] = fa * link.offset
				changed = true
			elseif fb and not fa then
				placed[link.a] = fb * link.offset:Inverse()
				changed = true
			end
		end
	end
	for part, rest in self.rest do
		if not placed[part] then
			placed[part] = rootFrame * rest
		end
	end
	return placed
end

local function clearMounts(self: Preview)
	for _, mount in self.mounts do
		mount.weapon:Destroy()
	end
	self.mounts = {}
end

-- Shows this class: weapons, carry pose, camera framing.
function ClassPreview.show(self: Preview, classId: string, tint: Color3)
	if self.classId ~= classId then -- a new avatar for the same class keeps a running power pose
		self.power = nil
		self.powerUntil = 0
	end
	self.classId = classId
	local kit = (HeroPoseConfig.Kits :: { [string]: HeroPoseConfig.KitPoses })[classId]
	self.hold = toPose(if kit then kit.Hold else nil)
	self.viewport.Ambient = Color3.fromRGB(120, 112, 104):Lerp(tint, 0.25)

	clearMounts(self)
	local entries = (ModelSwapConfig.WeaponAttach :: { [string]: { ModelSwapConfig.WeaponEntry } })[classId] or {}
	local loose = 0
	for _, entry in entries do
		local template = weaponTemplate(entry.Weapon)
		if not template then
			continue
		end
		local weapon = template:Clone()
		anchorAll(weapon)
		weapon.Parent = self.world
		local hero = self.hero
		local part: BasePart? = nil
		local local_ = CFrame.identity
		if hero and entry.Hand then
			local hand = hero:FindFirstChild(entry.Hand)
			if hand and hand:IsA("BasePart") then
				part = hand
				local grip = findGrip(hand, entry.Grip)
				local turn = if entry.R15GripRotationDegrees
					then degrees(entry.R15GripRotationDegrees)
					else degrees(ModelSwapConfig.GripCorrectionDegrees)
				local_ = if grip then grip.CFrame * turn else CFrame.identity
			end
		elseif hero and entry.Attach then
			local holder = hero:FindFirstChild(entry.Attach)
			if holder and holder:IsA("BasePart") then
				part = holder
				local_ = CFrame.new(entry.Offset or Vector3.zero) * degrees(entry.RotationDegrees)
			end
		end
		if not part then
			-- No avatar: the weapons stand side by side, leaning out a little.
			local side = if loose % 2 == 0 then 1 else -1
			local_ = CFrame.new(side * 0.7 * math.min(loose, 1), 0, 0) * CFrame.Angles(0, 0, math.rad(-side * 15))
			loose += 1
		end
		table.insert(self.mounts, { weapon = weapon, part = part, local_ = local_ })
	end
	self:_frame()
end

-- After a pick: the class's charge pose (the "ready to fight" moment), then back to the hold.
function ClassPreview.powerPose(self: Preview)
	local kit = if self.classId
		then (HeroPoseConfig.Kits :: { [string]: HeroPoseConfig.KitPoses })[self.classId]
		else nil
	local states = if kit then kit.HoldStates else nil
	local charging = if states then states.Charging else nil
	if not charging then
		return
	end
	local pose = table.clone(self.hold)
	for name, cframe in toPose(charging) do
		pose[name] = cframe
	end
	self.power = pose
	self.powerUntil = self.clock + Look.PowerPoseSeconds
end

local function poseAt(self: Preview, yaw: number, breathe: number): { [BasePart]: CFrame }
	local pose = if self.power and self.clock < self.powerUntil then self.power else self.hold
	local live = table.clone(pose)
	local waist = live.Waist or CFrame.identity
	live.Waist = waist * CFrame.Angles(math.rad(breathe), 0, 0) -- X+ = leans back: the chest rises
	return self:_solve(CFrame.Angles(0, math.rad(yaw), 0), live)
end

local function place(self: Preview, placed: { [BasePart]: CFrame }, spin: number)
	for part, frame in placed do
		part.CFrame = frame
	end
	for _, mount in self.mounts do
		local base = if mount.part then placed[mount.part] else nil
		if base then
			mount.weapon:PivotTo(base * mount.local_)
		else
			mount.weapon:PivotTo(CFrame.Angles(0, math.rad(spin), 0) * mount.local_)
		end
	end
end

-- Fits the camera to the hero (at rest, both sway extremes) and its weapons.
function ClassPreview._frame(self: Preview)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, yaw in { Look.HeroYawDegrees - Look.HeroSwayDegrees, Look.HeroYawDegrees + Look.HeroSwayDegrees } do
		place(self, poseAt(self, yaw, 0), yaw * 4)
		for _, item in self.world:GetDescendants() do
			if item:IsA("BasePart") and item.Transparency < 1 then
				local half = item.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local p = item.CFrame:PointToWorldSpace(Vector3.new(sx * half.X, sy * half.Y, sz * half.Z))
							lo = lo:Min(p)
							hi = hi:Max(p)
						end
					end
				end
			end
		end
	end
	if lo.X == math.huge then
		return
	end
	local center = (lo + hi) / 2
	local size = hi - lo
	local view = self.viewport.AbsoluteSize
	local aspect = if view.Y > 0 then view.X / view.Y else 0.7
	local tanHalf = math.tan(math.rad(Look.CameraFov / 2))
	local fitHeight = math.max(size.Y, size.X / math.max(aspect, 0.1)) * Look.FrameMargin
	-- leave the top of the view free for the picker's message line: aim higher, the hero sits lower
	fitHeight /= 1 - Look.HeroTopRoom
	center += Vector3.new(0, fitHeight * Look.HeroTopRoom / 2, 0)
	local distance = fitHeight / 2 / tanHalf + size.Z / 2
	self.focus = center
	-- The hero faces -Z: the camera stands in front, a touch above the middle, looking slightly down.
	local eye = center + Vector3.new(0, size.Y * 0.06, -distance)
	self.camera.CFrame = CFrame.lookAt(eye, center)
end

-- Each frame while visible.
function ClassPreview.step(self: Preview, dt: number)
	self.clock += dt
	local sway = math.sin(self.clock * 2 * math.pi / Look.HeroSwaySeconds) * Look.HeroSwayDegrees
	local breathe = (math.sin(self.clock * 2 * math.pi / Look.BreatheSeconds) + 1) / 2 * Look.BreatheDegrees
	place(self, poseAt(self, Look.HeroYawDegrees + sway, breathe), self.clock * 40)
end

function ClassPreview.reframe(self: Preview)
	self:_frame()
end

return ClassPreview
