--!strict
-- Gathering in the open world (GatherConfig): Nir's training chop-and-mine, ported from roblox-learn.
-- Trees give Wood, rocks give Stone. Gathering is automatic: a player standing next to a node swings by
-- himself until it breaks (4 hits), unless he is busy fighting (ActionState not Idle) or walking past
-- (GatherConfig.MaxGatherSpeed).
-- Every hit cuts a big piece off the side facing the player. The last hit breaks the node: a tree creaks,
-- leans and falls away from the player; a rock rumbles and bursts. The pieces fly into the player
-- (the break bonus lands then), and the node grows back later.
-- The server decides everything that matters (who hits, when, how much, when it breaks) and only hides
-- and shows parts. Every client draws the show itself (client GatherFx, remote "GatherFx").
-- No Roblox Tool is used (our kits are not Tools): the clients draw a low-poly axe / pickaxe swinging.
-- Saved per player as data.Resources = { Wood, Stone }; mirrored on the player attributes "Wood"/"Stone".
-- The Timber Trader by the road buys them for coins (GatherConfig.Items[].PerCoin).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local GatherConfig = require(ReplicatedStorage.Shared.Config.GatherConfig)
local PetConfig = require(ReplicatedStorage.Shared.Config.PetConfig)
local GatherFun = require(script.Parent.GatherFun)
local GatherModels = require(script.Parent.GatherModels)
local LevelService = require(script.Parent.LevelService)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local RewardService = require(script.Parent.RewardService)
local TownProps = require(script.Parent.TownProps)
local Boosts = require(script.Parent.Boosts)
local PromptGuard = require(script.Parent.PromptGuard)

local DROP_SECONDS = 0.12 -- the fallen tree drops the last bit onto the ground (clients draw it)
local COOLDOWN_MARGIN = 0.02 -- seconds a swing may come early and still count
local FX = "GatherFx"

type Resource = GatherConfig.Resource

-- How a part looked before we hid it, so it can come back exactly the same.
type Original = {
	cframe: CFrame,
	transparency: number,
	canCollide: boolean,
	canQuery: boolean,
}

type Node = {
	kind: string, -- "Tree" or "Rock"
	config: Resource,
	model: Model,
	stump: BasePart,
	reach: number, -- studs from the stump centre to the node's outer edge
	slices: { BasePart }, -- cut pieces still standing
	allSlices: { BasePart },
	top: { BasePart }, -- everything above the cut (for trees, the trunk comes first)
	crown: BasePart,
	original: { [BasePart]: Original },
	busy: boolean, -- breaking or growing back: no hitting
	bar: BillboardGui,
	barFill: Frame,
}

local nodes: { Node } = {}
local lastSwing: { [Player]: number } = {}
local looping: { [Player]: boolean } = {}
local rootFolder: Folder = nil :: any

local GatherService = {}

-- ===== Saved resources =====

local function bag(player: Player): { [string]: number }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.Resources) ~= "table" then
		data.Resources = {}
	end
	return data.Resources
end

local function mirror(player: Player)
	local resources = bag(player)
	for _, item in GatherConfig.ItemOrder do
		player:SetAttribute(item, if resources then resources[item] or 0 else nil)
	end
end

-- Adds gathered items to a loaded player (nothing if the data is not loaded yet).
-- Answers how many went in (after the pet bonus).
-- `reason` is for giving items BACK (a failed purchase): a reason in PetConfig.NoBoostReasons gets
-- no pet bonus, because a refund that pays more than it took is a coin press (code review, 2.12).
function GatherService.add(player: Player, item: string, amount: number, reason: string?)
	local resources = bag(player)
	if not resources or not GatherConfig.Items[item] or amount <= 0 or not player.Parent then
		return 0
	end
	local whole = math.floor(amount)
	local gained = if reason and PetConfig.NoBoostReasons[reason] then whole else Boosts.apply(player, "Gather", whole)
	resources[item] = (resources[item] or 0) + gained
	mirror(player)
	return gained
end

function GatherService.count(player: Player, item: string): number
	local resources = bag(player)
	return if resources then resources[item] or 0 else 0
end

-- Takes `amount` of one item if the player has it. Returns true when taken. (Hunter Bram's bounties.)
function GatherService.take(player: Player, item: string, amount: number): boolean
	return GatherService.spend(player, { [item] = amount })
end

-- Takes every item in `costs` ({ Wood = 10, Stone = 5 }) only if the player has all of them.
-- Returns true when taken. (The forge.)
function GatherService.spend(player: Player, costs: { [string]: number }): boolean
	local resources = bag(player)
	if not resources then
		return false
	end
	for item, amount in costs do
		if (resources[item] or 0) < amount then
			return false
		end
	end
	for item, amount in costs do
		resources[item] = (resources[item] or 0) - amount
	end
	mirror(player)
	return true
end

-- What a player must keep for an errand or bounty they are on: the trader never sells it.
-- Errands and bounties register a function (they require this module, so it can't require them).
type Reserve = (player: Player, item: string) -> number
local reserves: { Reserve } = {}

function GatherService.onReserve(reserve: Reserve)
	table.insert(reserves, reserve)
end

local function reserved(player: Player, item: string): number
	local keep = 0
	for _, reserve in reserves do
		local ok, amount = pcall(reserve, player, item)
		if ok and type(amount) == "number" then
			keep += math.max(amount, 0)
		end
	end
	return keep
end

-- "10 wood, 5 stone" for a cost table, in the bag's order (player-facing).
function GatherService.describe(costs: { [string]: number }): string
	local parts: { string } = {}
	for _, item in GatherConfig.ItemOrder do
		local amount = costs[item]
		if amount and amount > 0 then
			table.insert(parts, `{amount} {string.lower(GatherConfig.Items[item].Name)}`)
		end
	end
	return table.concat(parts, ", ")
end

-- ===== Nodes =====

local function buildBar(stump: BasePart): (BillboardGui, Frame)
	local bar = Instance.new("BillboardGui")
	bar.Size = UDim2.fromOffset(120, 14)
	bar.StudsOffset = Vector3.new(0, 5, 0)
	bar.AlwaysOnTop = true
	bar.MaxDistance = 60
	bar.Enabled = false

	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	back.BorderSizePixel = 0
	back.Parent = bar
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = back

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(240, 180, 60)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local fillCorner = corner:Clone()
	fillCorner.Parent = fill

	bar.Parent = stump
	return bar, fill
end

local function updateBar(node: Node)
	local left = #node.slices / #node.allSlices
	node.bar.Enabled = left < 1 and not node.busy
	node.barFill.Size = UDim2.fromScale(left, 1)
end

-- What a part looks like, so the clients can draw a copy of it.
local function describe(part: BasePart, cframe: CFrame): { [string]: any }
	return {
		cframe = cframe,
		size = part.Size,
		color = part.Color,
		material = part.Material,
		ball = part:IsA("Part") and part.Shape == Enum.PartType.Ball,
		wedge = part:IsA("WedgePart"),
		chunk = part:GetAttribute("Chunk"), -- "Leaf" / "Skip" / nil (GatherModels)
	}
end

local function hide(part: BasePart)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
end

local function describeTop(node: Node): { { [string]: any } }
	local pieces = {}
	for _, part in node.top do
		table.insert(pieces, describe(part, node.original[part].cframe))
	end
	return pieces
end

-- The point the tree turns around when it falls: the far edge of the cut.
local function hingeFor(node: Node, away: Vector3): Vector3
	local stump = node.stump
	local cutTop = stump.Position.Y + stump.Size.Y / 2 + node.allSlices[1].Size.Y
	return Vector3.new(stump.Position.X, cutTop, stump.Position.Z) + away * (stump.Size.X / 2)
end

-- One piece comes off: the clients fling a copy, the real piece is only hidden (it grows back later).
local function cutSlice(node: Node, slice: BasePart, chopper: Player, toPlayer: Vector3, amount: number, crit: boolean)
	Remotes.fireAll(FX, "hit", {
		chopper = chopper,
		amount = amount,
		crit = crit, -- a lucky hit (GatherFun): bigger show
		quiet = false,
		item = node.config.Item,
		model = node.model,
		piece = describe(slice, slice.CFrame),
		toPlayer = toPlayer,
		away = -toPlayer,
		crown = node.crown.Position,
	})
	hide(slice)
end

-- The box around a node's solid parts (stump, cut pieces, top), turned with the node, without its
-- dressing (roots, grass, pebbles: GatherModels makes dressing that can't be queried).
local function coreBounds(model: Model): (CFrame, Vector3)
	local pivot = model:GetPivot()
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, part in model:GetDescendants() do
		if
			part:IsA("BasePart")
			and (part.CanQuery or part.Transparency >= 1)
			and part:GetAttribute("Chunk") ~= "Skip"
		then
			local half = part.Size / 2
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						local corner =
							pivot:PointToObjectSpace(part.CFrame:PointToWorldSpace(Vector3.new(x, y, z) * half))
						low = low:Min(corner)
						high = high:Max(corner)
					end
				end
			end
		end
	end
	return pivot * CFrame.new((low + high) / 2), high - low
end

-- The characters standing where the node will grow back.
local function inTheWay(node: Node): { Model }
	local characters: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	local found: { Model } = {}
	if #characters == 0 then
		return found
	end
	local onlyPlayers = OverlapParams.new()
	onlyPlayers.FilterType = Enum.RaycastFilterType.Include
	onlyPlayers.FilterDescendantsInstances = characters
	local box, size = coreBounds(node.model)
	for _, part in workspace:GetPartBoundsInBox(box, size, onlyPlayers) do
		local character = part:FindFirstAncestorOfClass("Model")
		while character and not Players:GetPlayerFromCharacter(character) do
			character = character:FindFirstAncestorOfClass("Model")
		end
		if character and not table.find(found, character) then
			table.insert(found, character)
		end
	end
	return found
end

-- Steps a character out to just beyond the node's edge, on the side it stands on.
local function nudge(node: Node, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local offset = root.Position - node.stump.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(1, 0, 0)
	local to = node.stump.Position + dir * (node.reach + GatherConfig.NudgeGap)
	character:PivotTo(
		CFrame.lookAt(
			Vector3.new(to.X, root.Position.Y, to.Z),
			Vector3.new(node.stump.Position.X, root.Position.Y, node.stump.Position.Z)
		)
	)
end

-- Never grows around a player: waits for them to step out, and after a while steps them out
-- (Asta 25.11: someone standing on a broken rock blocked its regrow forever).
local function regrow(node: Node, waited: number?)
	local blockers = inTheWay(node)
	if #blockers > 0 then
		local soFar = (waited or 0) + GatherConfig.RegrowRetry
		if soFar >= GatherConfig.RegrowNudgeSeconds then
			for _, character in blockers do
				nudge(node, character)
			end
		end
		task.delay(GatherConfig.RegrowRetry, regrow, node, soFar)
		return
	end
	for part, original in node.original do
		part.CFrame = original.cframe
		part.Transparency = original.transparency
		part.CanCollide = original.canCollide
		part.CanQuery = original.canQuery
	end
	node.slices = table.clone(node.allSlices)
	local growSeconds = node.config.GrowSeconds
	Remotes.fireAll(FX, "regrow", { model = node.model, growSeconds = growSeconds })
	task.delay(growSeconds, function()
		node.busy = false
		updateBar(node)
		GatherFun.rollGolden(node.model) -- maybe it grew back golden
	end)
end

-- The bonus lands when the pieces reach the player; later the node grows back.
local function finishBreak(node: Node, chopper: Player, showSeconds: number, bonus: number)
	local config = node.config
	task.delay(showSeconds + config.AbsorbSeconds, GatherService.add, chopper, config.Item, bonus)
	GatherFun.onBreak(node.model, node.kind, chopper, node.crown.Position, showSeconds + config.AbsorbSeconds)
	task.delay(showSeconds + config.RegrowSeconds, regrow, node)
end

local function fell(node: Node, chopper: Player, away: Vector3)
	local config = node.config
	local creakSeconds = config.CreakSeconds or 0
	local fallSeconds = config.FallSeconds or 0
	node.busy = true
	updateBar(node)
	local bonus = GatherFun.breakBonus(node.model, config.BreakBonus)
	Remotes.fireAll(FX, "fall", {
		chopper = chopper,
		model = node.model,
		hinge = hingeFor(node, away),
		away = away,
		creakSeconds = creakSeconds,
		fallSeconds = fallSeconds,
		shatterDelay = config.ShatterDelay,
		pieces = describeTop(node),
		bonus = bonus,
		item = config.Item,
	})
	for _, part in node.top do
		hide(part)
	end
	finishBreak(node, chopper, creakSeconds + fallSeconds + DROP_SECONDS + config.ShatterDelay, bonus)
end

local function crumble(node: Node, chopper: Player)
	local config = node.config
	local rumbleSeconds = config.RumbleSeconds or 0
	node.busy = true
	updateBar(node)
	local bonus = GatherFun.breakBonus(node.model, config.BreakBonus)
	Remotes.fireAll(FX, "crumble", {
		chopper = chopper,
		model = node.model,
		rumbleSeconds = rumbleSeconds,
		shatterDelay = config.ShatterDelay,
		pieces = describeTop(node),
		bonus = bonus,
		item = config.Item,
	})
	for _, part in node.top do
		hide(part)
	end
	finishBreak(node, chopper, rumbleSeconds + config.ShatterDelay, bonus)
end

-- The nearest standing node whose edge is within its range (distance from the edge, seen from above).
local function findNode(position: Vector3): Node?
	local best: Node? = nil
	local bestEdge = math.huge
	for _, node in nodes do
		if not node.busy then
			local offset = node.stump.Position - position
			local edge = Vector3.new(offset.X, 0, offset.Z).Magnitude - node.reach
			if edge <= node.config.Range and edge < bestEdge and math.abs(offset.Y) < 12 then
				best = node
				bestEdge = edge
			end
		end
	end
	return best
end

-- The strike: re-checked on the server after the wind-up.
local function strike(player: Player, node: Node, root: BasePart)
	if node.busy or #node.slices == 0 then
		return
	end
	local now = os.clock()
	if now - (lastSwing[player] or 0) < GatherFun.cooldown(player, node.config) - COOLDOWN_MARGIN then
		return
	end
	-- Still in reach (the player may have walked off during the wind-up).
	local offset = node.stump.Position - root.Position
	if Vector3.new(offset.X, 0, offset.Z).Magnitude - node.reach > node.config.Range + 1 then
		return
	end
	lastSwing[player] = now

	local toPlayer = Vector3.new(-offset.X, 0, -offset.Z)
	toPlayer = if toPlayer.Magnitude > 0.01 then toPlayer.Unit else Vector3.new(1, 0, 0)

	-- Cut the piece closest to the player, so the notch eats into the node.
	local bestIndex, bestScore = 1, -math.huge
	for index, slice in node.slices do
		local score = (slice.Position - node.stump.Position):Dot(toPlayer)
		if score > bestScore then
			bestIndex, bestScore = index, score
		end
	end
	local slice = table.remove(node.slices, bestIndex) :: BasePart

	local amount, crit = GatherFun.rollHit(player, node.config)
	local added = GatherService.add(player, node.config.Item, amount)
	RewardService.report(player, "Gathered", added) -- daily quests (what really went in the bag)
	LevelService.reward(player, "Gather", amount) -- hero XP per item gathered
	cutSlice(node, slice, player, toPlayer, amount, crit)

	if #node.slices == 0 then
		if node.kind == "Tree" then
			fell(node, player, -toPlayer)
		else
			crumble(node, player)
		end
	else
		updateBar(node)
	end
end

-- One look around. Returns how many seconds to wait before the next look.
local function gatherOnce(player: Player): number
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (character and humanoid and root) or humanoid.Health <= 0 or not PlayerData.get(player) then
		return GatherConfig.IdleWait
	end
	-- Busy fighting, guarding, downed ...: combat always wins.
	local state = character:GetAttribute(CombatConfig.ActionStateAttribute)
	if state ~= nil and state ~= "Idle" then
		return GatherConfig.IdleWait
	end
	-- walking past: no swing (the next look comes as soon as you stop)
	local v = root.AssemblyLinearVelocity
	if Vector3.new(v.X, 0, v.Z).Magnitude > GatherConfig.MaxGatherSpeed then
		return GatherConfig.IdleWait
	end
	local node = findNode(root.Position)
	if not node then
		return GatherConfig.IdleWait
	end
	local cooldown = GatherFun.cooldown(player, node.config)
	local early = (lastSwing[player] or 0) + cooldown - GatherConfig.WindupSeconds - os.clock()
	if early > 0 then
		return early
	end

	-- Wind up: every client raises the tool now, the hit lands as it comes down.
	Remotes.fireAll(FX, "swing", {
		player = player,
		target = node.stump.Position,
		windup = GatherConfig.WindupSeconds,
		tool = node.kind,
	})
	task.wait(GatherConfig.WindupSeconds)
	if player.Parent and humanoid.Health > 0 and player.Character == character then
		strike(player, node, root)
	end
	return math.max(cooldown - GatherConfig.WindupSeconds, 0)
end

local function gatherLoop(player: Player)
	while player.Parent and looping[player] do
		local ok, result = pcall(gatherOnce, player)
		if not ok then
			warn(`GatherService: gather failed: {result}`)
		end
		task.wait(if ok then result else 1)
	end
	looping[player] = nil
end

local function startLoop(player: Player)
	if looping[player] then
		return
	end
	looping[player] = true
	task.spawn(gatherLoop, player)
end

local function setupNode(model: Model, kind: string)
	local stump = model:FindFirstChild("Stump") :: BasePart
	local cut = model:FindFirstChild("Cut") :: Folder
	local topFolder = model:FindFirstChild("Top") :: Folder

	local slices: { BasePart } = {}
	for _, slice in cut:GetChildren() do
		if slice:IsA("BasePart") then
			table.insert(slices, slice)
		end
	end
	local top: { BasePart } = {}
	local trunk = topFolder:FindFirstChild("Trunk")
	if trunk and trunk:IsA("BasePart") then
		table.insert(top, trunk) -- a tree's trunk is always first
	end
	for _, part in topFolder:GetChildren() do
		if part:IsA("BasePart") and part ~= trunk then
			table.insert(top, part)
		end
	end
	local crown = topFolder:FindFirstChild("Crown") :: BasePart

	local original: { [BasePart]: Original } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			original[part] = {
				cframe = part.CFrame,
				transparency = part.Transparency,
				canCollide = part.CanCollide,
				canQuery = part.CanQuery,
			}
		end
	end

	-- How far the node sticks out from the stump centre (stump and cut pieces, seen from above).
	local reach = 0
	for _, part in { stump, table.unpack(slices) } do
		local half = part.Size / 2
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					local corner = part.CFrame:PointToWorldSpace(Vector3.new(x, y, z) * half) - stump.Position
					reach = math.max(reach, Vector3.new(corner.X, 0, corner.Z).Magnitude)
				end
			end
		end
	end

	local bar, fill = buildBar(stump)
	GatherFun.rollGolden(model)
	table.insert(nodes, {
		kind = kind,
		config = GatherConfig.Resources[kind],
		model = model,
		stump = stump,
		reach = reach,
		slices = table.clone(slices),
		allSlices = slices,
		top = top,
		crown = crown,
		original = original,
		busy = false,
		bar = bar,
		barFill = fill,
	})
end

-- Does anything taller than the ground stand in this box? (ground, streets and water are flat layers)
local function blocked(box: CFrame, size: Vector3, params: OverlapParams): boolean
	for _, part in workspace:GetPartBoundsInBox(box, size, params) do
		if part.Position.Y + part.Size.Y / 2 > 1.5 then
			return true
		end
	end
	return false
end

-- Scatter every cluster, the same way every server. A spot is skipped when it is too close to the
-- cluster's other nodes or would stand in a forest tree, a wall or anything else.
local function placeClusters()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain, rootFolder }

	local random = Random.new(GatherConfig.Seed)
	for _, cluster in GatherConfig.Clusters do
		local folder = Instance.new("Folder")
		folder.Name = `{cluster.Type}s`
		folder.Parent = rootFolder
		local spots: { Vector3 } = {}
		local tries = 0
		while #spots < cluster.Count and tries < cluster.Count * 40 do
			tries += 1
			local angle = random:NextNumber(0, math.pi * 2)
			local distance = cluster.Radius * math.sqrt(random:NextNumber())
			local spot = cluster.Center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
			local scale = random:NextNumber(cluster.Scale.Min, cluster.Scale.Max)
			local yaw = random:NextNumber(0, math.pi * 2)

			local crowded = false
			for _, other in spots do
				if (other - spot).Magnitude < cluster.Spacing then
					crowded = true
					break
				end
			end
			if crowded then
				continue
			end

			-- Each spot picks its own look from its own seed, so the layout stays as it was.
			local looks = Random.new(GatherConfig.Seed * 1000 + tries)
			local node = if cluster.Type == "Tree" then GatherModels.tree(looks) else GatherModels.rock(looks)
			node.WorldPivot = CFrame.new()
			node:ScaleTo(scale)
			node:PivotTo(CFrame.new(spot) * CFrame.Angles(0, yaw, 0))
			-- Only the bottom part (trunk / boulder) must be free; a crown may overlap a forest tree's leaves.
			-- The loose dressing (roots, grass, pebbles) never counts.
			local box, size = coreBounds(node)
			local footprint = Vector3.new(size.X * 0.6, 6, size.Z * 0.6)
			if blocked(CFrame.new(box.Position.X, 4, box.Position.Z), footprint, params) then
				node:Destroy()
				continue
			end
			table.insert(spots, spot)
			node.Name = `{cluster.Type}{#spots}`
			node.Parent = folder
			setupNode(node, cluster.Type)
		end
		if #spots < cluster.Count then
			warn(`GatherService: only {#spots} of {cluster.Count} {cluster.Type}s found room`)
		end

		-- A compass / map label for the area.
		local marker = Instance.new("Part")
		marker.Name = `{cluster.Type}Marker`
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
		marker.Transparency = 1
		marker.Size = Vector3.new(1, 1, 1)
		marker.Position = cluster.Center + Vector3.new(0, 1, 0)
		marker:SetAttribute("Label", cluster.Name)
		marker:SetAttribute("Kind", "Gather")
		marker.Parent = folder
		CollectionService:AddTag(marker, "Landmark")
	end
end

-- ===== The trader =====

local function fill(template: string, values: { [string]: string }): string
	local out = template
	for key, value in values do
		out = string.gsub(out, "{" .. key .. "}", value)
	end
	return out
end

local function onSell(player: Player)
	local resources = bag(player)
	if not resources then
		return
	end
	local coins = 0
	local sold: { string } = {}
	local short: { string } = {}
	local kept: { string } = {}
	for _, item in GatherConfig.ItemOrder do
		local info = GatherConfig.Items[item]
		local owned = resources[item] or 0
		-- Rare finds are kept for upgrades; what an active errand or bounty needs is kept too.
		local keep = if info.Keep then owned else math.min(owned, reserved(player, item))
		if keep > 0 and not info.Keep then
			table.insert(kept, `{keep} {info.Name}`)
		end
		local have = owned - keep
		local lots = have // info.PerCoin
		if lots > 0 then
			resources[item] = owned - lots * info.PerCoin -- the leftover and the kept part stay in the bag
			coins += lots
			table.insert(sold, `{lots * info.PerCoin} {info.Name}`)
		elseif have > 0 then
			table.insert(short, `{info.PerCoin} {info.Name} = 1 coin`)
		end
	end
	local keptNote = if #kept > 0
		then " " .. fill(GatherConfig.Text.Kept, { parts = table.concat(kept, " and ") })
		else ""
	if coins > 0 then
		mirror(player)
		RewardService.addCoins(player, coins, "trade")
		RewardService.notify(
			player,
			fill(GatherConfig.Text.Sold, { parts = table.concat(sold, " and "), coins = tostring(coins) }) .. keptNote
		)
	elseif #short > 0 then
		RewardService.notify(player, fill(GatherConfig.Text.TooFew, { need = table.concat(short, ", ") }) .. keptNote)
	elseif #kept > 0 then
		RewardService.notify(player, string.sub(keptNote, 2))
	else
		RewardService.notify(player, GatherConfig.Text.Nothing)
	end
end

local function buildTrader(parent: Instance)
	local trader = GatherConfig.Trader
	local cf = TownProps.yawCFrame(trader.Position, trader.Yaw)
	local m = TownProps.person(parent, trader.Name, cf, "Townsfolk", Color3.fromRGB(120, 84, 52), trader.Lines, 3)
	-- his stall: a sign, a log pile and a stone pile behind him
	TownProps.sign(parent, cf * CFrame.new(0, 4.5, 2.8), "WOOD & STONE", 6)
	TownProps.part(
		parent,
		"SignPost",
		Vector3.new(0.4, 4, 0.4),
		cf * CFrame.new(0, 2, 3.2),
		Color3.fromRGB(72, 50, 34),
		Enum.Material.Wood
	)
	for i = 0, 2 do
		TownProps.part(
			parent,
			"Log",
			Vector3.new(1.2, 1.2, 4),
			cf * CFrame.new(-3, 0.6 + i * 1.1, 2.6 + (i % 2) * 0.3),
			Color3.fromRGB(118, 80, 48),
			Enum.Material.Wood
		)
	end
	-- A lamp, so he can be found at night (Noelle 4: nearly invisible after dusk).
	TownProps.lampPost(parent, (cf * CFrame.new(-4.2, 0, -1.6)).Position)
	-- A pile of stones (one pale box read as a floating crate, Noelle 4).
	local pileAt = cf * CFrame.new(3.2, 0, 2.6)
	for i, stone in
		{
			{ Vector3.new(1.6, 1, 1.4), Vector3.new(-0.5, 0.45, 0.2), 0.4 },
			{ Vector3.new(1.4, 0.9, 1.3), Vector3.new(0.7, 0.4, -0.3), 1.3 },
			{ Vector3.new(1.3, 0.8, 1.1), Vector3.new(0.3, 0.35, 0.9), 2.1 },
			{ Vector3.new(1.1, 0.8, 1), Vector3.new(0.1, 1.15, 0.1), 0.9 },
		}
	do
		TownProps.part(
			parent,
			"StonePile",
			stone[1] :: Vector3,
			pileAt * CFrame.new(stone[2] :: Vector3) * CFrame.Angles(0.12, stone[3] :: number, -0.1),
			Color3.fromRGB(132, 126, 116):Lerp(Color3.fromRGB(96, 92, 86), (i - 1) / 4),
			Enum.Material.Slate,
			{ decor = true, collide = false }
		)
	end

	-- One button (like Hunter Bram): his Talk prompt is replaced by Sell.
	for _, child in m:GetDescendants() do
		if child:IsA("ProximityPrompt") and child.Name == "TalkPrompt" then
			child:Destroy()
		end
	end
	CollectionService:RemoveTag(m, "TownTalker")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SellPrompt"
	prompt.ObjectText = trader.Name
	prompt.ActionText = "Sell"
	prompt.MaxActivationDistance = trader.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
	prompt.Parent = m.PrimaryPart
	prompt.Triggered:Connect(function(player: Player)
		if PromptGuard.allow(player, prompt) then
			onSell(player)
		end
	end)
	GatherFun.addUpgradePrompt(m.PrimaryPart :: BasePart, trader.Name, trader.PromptDistance)
end

function GatherService.start()
	rootFolder = Instance.new("Folder")
	rootFolder.Name = GatherConfig.FolderName
	rootFolder.Parent = workspace

	GatherFun.init(GatherService)
	placeClusters()
	buildTrader(rootFolder)

	PlayerData.onLoaded(mirror)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastSwing[player] = nil
		looping[player] = nil
	end)
	Players.PlayerAdded:Connect(startLoop)
	for _, player in Players:GetPlayers() do
		startLoop(player)
		mirror(player)
	end

	if RunService:IsStudio() then
		print(`[Gather] {#nodes} trees and rocks placed`)
	end
end

return GatherService
