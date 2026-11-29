--!strict
-- Phone performance for the open world (Grey 2): one sweep over the open-world folders after they are
-- built, then every new part (regrown trees, respawned rocks, new zone pieces) on arrival.
--   * anchored parts: CanTouch off (nothing in the game uses .Touched)
--   * small anchored parts: CastShadow off
-- Character / creature / NPC models (anything with a Humanoid) are left alone. Arena folders are not
-- listed, so Orel's arena is untouched. Numbers: PerfConfig.World.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PerfConfig = require(ReplicatedStorage.Shared.Config.PerfConfig)

local Cfg = PerfConfig.World

local WorldPerf = {}

type Counts = { parts: number, shadows: number, lights: number, emitters: number }

local watched: { [Instance]: boolean } = {}

local function inHumanoidModel(part: BasePart, root: Instance): boolean
	local node: Instance? = part.Parent
	while node and node ~= root do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return true
		end
		node = node.Parent
	end
	return false
end

local function tune(part: BasePart, root: Instance)
	if not part.Anchored or inHumanoidModel(part, root) then
		return
	end
	if Cfg.NoTouchOnAnchored then
		part.CanTouch = false
	end
	local size = part.Size
	if math.max(size.X, size.Y, size.Z) < Cfg.SmallShadowStuds then
		part.CastShadow = false
	end
end

local function count(root: Instance): Counts
	local c: Counts = { parts = 0, shadows = 0, lights = 0, emitters = 0 }
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			c.parts += 1
			if d.CastShadow and d.Transparency < 1 then
				c.shadows += 1
			end
		elseif d:IsA("Light") then
			c.lights += 1
		elseif d:IsA("ParticleEmitter") then
			c.emitters += 1
		end
	end
	return c
end

local function watch(root: Instance)
	if watched[root] then
		return
	end
	watched[root] = true
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			tune(d, root)
		end
	end
	root.DescendantAdded:Connect(function(d: Instance)
		if d:IsA("BasePart") then
			-- Builders set Anchored / Size after parenting sometimes: tune on the next frame.
			task.defer(function()
				if d.Parent then
					tune(d, root)
				end
			end)
		end
	end)
end

local function isOpenWorld(child: Instance): boolean
	if not child:IsA("Folder") and not child:IsA("Model") then
		return false
	end
	if child:GetAttribute(Cfg.SweepAttribute) == true then
		return true
	end
	return table.find(Cfg.Folders, child.Name) ~= nil
end

local function report()
	local total: Counts = { parts = 0, shadows = 0, lights = 0, emitters = 0 }
	local lines = {}
	for root in watched do
		if root.Parent then
			local c = count(root)
			total.parts += c.parts
			total.shadows += c.shadows
			total.lights += c.lights
			total.emitters += c.emitters
			table.insert(
				lines,
				`{root.Name}: {c.parts} parts, {c.shadows} shadow, {c.lights} lights, {c.emitters} emitters`
			)
		end
	end
	table.sort(lines)
	print(
		`[WorldPerf] open world {total.parts} parts ({total.shadows} cast shadow), {total.lights} lights, {total.emitters} emitters | {table.concat(
			lines,
			" | "
		)}`
	)
end

function WorldPerf.start()
	if not Cfg.Enabled then
		return
	end
	for _, child in workspace:GetChildren() do
		if isOpenWorld(child) then
			watch(child)
		end
	end
	workspace.ChildAdded:Connect(function(child: Instance)
		task.defer(function()
			if child.Parent == workspace and isOpenWorld(child) then
				watch(child)
			end
		end)
	end)
	if Cfg.Report then
		task.delay(Cfg.ReportDelaySeconds, report)
	end
end

return WorldPerf
