--!strict
-- Promo cinematic, server half (Studio only). If Workspace holds a Model named PromoConfig.HeroName
-- (the imported Meshy character), this:
--   * scales it to PromoConfig.HeroHeight, anchors it and turns its collisions off;
--   * copies the imported animation clips (KeyframeSequences under ServerStorage.RBX_ANIMSAVES)
--     into ReplicatedStorage.PromoClips so the client can play them;
--   * removes the extra character copies that importing each clip FBX leaves in Workspace.
-- The client half (Client.PromoCinematic) moves the hero, plays the clips and films it.
-- Changes made here happen only in the running test; the place file itself is not touched.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local PromoConfig = require(ReplicatedStorage.Shared.Config.PromoConfig)

local PromoStage = {}

local function heightOf(model: Model): number
	local _, size = model:GetBoundingBox()
	return size.Y
end

function PromoStage.start()
	if not RunService:IsStudio() then
		return
	end
	local hero = workspace:FindFirstChild(PromoConfig.HeroName)
	if not hero or not hero:IsA("Model") then
		return
	end

	-- extra copies from clip imports are named after their files: PromoHero_Walk, PromoHero_Run, ...
	for _, child in workspace:GetChildren() do
		if
			child ~= hero
			and child:IsA("Model")
			and string.sub(child.Name, 1, #PromoConfig.HeroName + 1) == PromoConfig.HeroName .. "_"
		then
			child:Destroy()
		end
	end

	local h = heightOf(hero)
	if h > 0 then
		hero:ScaleTo(hero:GetScale() * PromoConfig.HeroHeight / h)
	end
	for _, d in hero:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = true
		end
	end
	hero:SetAttribute("PromoScale", hero:GetScale())

	local folder = Instance.new("Folder")
	folder.Name = "PromoClips"
	local saves = ServerStorage:FindFirstChild("RBX_ANIMSAVES")
	local count = 0
	if saves then
		for _, d in saves:GetDescendants() do
			if d:IsA("KeyframeSequence") then
				local copy = d:Clone()
				-- keep the owner's name too: the clip itself is often just "Animation"
				local owner = d.Parent
				copy.Name = string.lower((owner and owner.Name or "") .. "/" .. d.Name)
				copy.Parent = folder
				count += 1
			end
		end
	end
	folder.Parent = ReplicatedStorage
	local names = {}
	for _, c in folder:GetChildren() do
		table.insert(names, c.Name)
	end
	print(
		string.format(
			"[Promo] hero ready (%.1f studs), %d clips: %s",
			PromoConfig.HeroHeight,
			count,
			table.concat(names, ", ")
		)
	)
end

return PromoStage
