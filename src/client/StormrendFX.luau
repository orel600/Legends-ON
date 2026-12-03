--!strict
-- Stormrend sword motion (warrior). Purely visual and local: nothing here deals damage, sends
-- anything or changes the server. Driven by the server's AttackStarted events, so it works the same
-- for keyboard, touch and gamepad.
--   * Swings: the sword itself swings on its grip weld when no attack clip plays: Windup frames over
--     the action's windup, Strike frames over its active time, back.
--   * Clip grip: with Orel's clips on the plain avatar the blade is held the way they were authored.
--   * Charge hold: the blade winds back while the charge is held.
-- No effects live here: the old lightning arcs, surge light, trail, crescents, bursts and VFX Studio
-- emitters were removed with the pre-toolkit VFX (Orel 3.12). New Warrior effects: VFX/WarriorFX.
-- Flavours: WarriorCombo1..n-1 = Storm Slash, the last combo step = Skybreaker (the finisher),
-- WarriorSpecial = Thunder Lunge, WarriorCharge = Arc Cyclone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Actions = require(ReplicatedStorage.Shared.Combat.Actions)
local AnimationConfig = require(ReplicatedStorage.Shared.Config.AnimationConfig)
local CharacterAnimator = require(script.Parent.CharacterAnimator)
local HeroPose = require(script.Parent.HeroPose)
local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local ModelSwapConfig = require(ReplicatedStorage.Shared.Config.ModelSwapConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local StormrendConfig = require(ReplicatedStorage.Shared.Config.StormrendConfig)

local GRIP_WELD = "WeaponGrip"

type Sword = {
	model: Model,
	owner: Model,
	handle: BasePart,
	weld: Weld?,
	restC0: CFrame,
	swing: Tween?,
	swingToken: number,
	stopDebt: number, -- hit-stop seconds the swing's frame loop still has to wait out
	swingLive: number?, -- the token of the swing whose frame loop is running (nil = none)
	charging: boolean,
	stateConnection: RBXScriptConnection?,
}

local StormrendFX = {}

local swords: { [Model]: Sword } = {} -- by sword model
local byOwner: { [Model]: Sword } = {}
local gripTweens: { [Sword]: Tween } = setmetatable({}, { __mode = "k" }) :: any -- clip-grip blends
local chargeStateChanged: (Sword) -> ()

-- ── registry ───────────────────────────────────────────────────────────

local function register(model: Model, owner: Model)
	local handle = model.PrimaryPart
	if not handle or swords[model] then
		return
	end
	local weld = handle:FindFirstChild(GRIP_WELD)
	local sword: Sword = {
		model = model,
		owner = owner,
		handle = handle,
		weld = if weld and weld:IsA("Weld") then weld else nil,
		restC0 = if weld and weld:IsA("Weld") then weld.C0 else CFrame.identity,
		swing = nil,
		swingToken = 0,
		stopDebt = 0,
		swingLive = nil,
		charging = false,
		stateConnection = nil,
	}
	swords[model] = sword
	byOwner[owner] = sword
	-- The charge hold reads the replicated ActionState (no new remotes).
	sword.stateConnection = owner:GetAttributeChangedSignal(CombatConfig.ActionStateAttribute):Connect(function()
		chargeStateChanged(sword)
	end)
	chargeStateChanged(sword)
end

local function unregister(sword: Sword)
	if sword.stateConnection then
		sword.stateConnection:Disconnect()
	end
	swords[sword.model] = nil
	if byOwner[sword.owner] == sword then
		byOwner[sword.owner] = nil
	end
end

-- Finds Stormrends on every character (cheap: once a second).
local function scan()
	for model, sword in swords do
		if not model:IsDescendantOf(workspace) then
			unregister(sword)
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local weapons = if character then character:FindFirstChild("KitWeapon") else nil
		local model = if weapons then weapons:FindFirstChild(StormrendConfig.ModelName) else nil
		if character and model and model:IsA("Model") then
			register(model, character)
		end
	end
end

-- ── swings ─────────────────────────────────────────────────────────────

type Frame = { Rotation: Vector3, Offset: Vector3 }

local function frameCFrame(frame: Frame, mirror: boolean): CFrame
	local r = frame.Rotation
	local o = frame.Offset
	local sign = if mirror then -1 else 1
	return CFrame.new(o.X * sign, o.Y, o.Z) * CFrame.Angles(math.rad(r.X), math.rad(r.Y * sign), math.rad(r.Z * sign))
end

local function swing(sword: Sword, flavour: string, windup: number, strike: number, mirror: boolean)
	local weld = sword.weld
	local plan = (StormrendConfig.Swings :: { [string]: any })[flavour]
	if not weld or not plan then
		return
	end
	sword.swingToken += 1
	local token = sword.swingToken
	if sword.swing then
		sword.swing:Cancel()
	end
	sword.stopDebt = 0 -- a stale hit-stop from an earlier swing never delays this one
	sword.swingLive = token
	task.spawn(function()
		local function play(frames: { Frame }, total: number, linear: boolean): boolean
			local each = math.max(total / #frames, 1 / 60)
			local style = if linear then Enum.EasingStyle.Linear else Enum.EasingStyle.Quad
			for _, frame in frames do
				if sword.swingToken ~= token or not weld.Parent then
					return false
				end
				local tween = TweenService:Create(
					weld,
					TweenInfo.new(each, style, Enum.EasingDirection.Out),
					{ C0 = sword.restC0 * frameCFrame(frame, mirror) }
				)
				sword.swing = tween
				tween:Play()
				task.wait(each)
				-- A hit-stop paused this frame's tween: wait it out too, so the next frame (e.g. Arc
				-- Cyclone's spin) does not cut the pause short.
				if sword.stopDebt > 0 then
					local debt = sword.stopDebt
					sword.stopDebt = 0
					task.wait(debt)
				end
			end
			return true
		end
		if not play(plan.Windup, math.max(windup, 0.06), false) then
			if sword.swingLive == token then
				sword.swingLive = nil
			end
			return
		end
		local struck = play(plan.Strike, math.max(strike, StormrendConfig.StrikeMinSeconds), true)
		if sword.swingLive == token then
			sword.swingLive = nil
		end
		if struck and sword.swingToken == token and weld.Parent then
			local back = TweenService:Create(
				weld,
				TweenInfo.new(StormrendConfig.ReturnSeconds, Enum.EasingStyle.Sine),
				{ C0 = sword.restC0 }
			)
			sword.swing = back
			back:Play()
		end
	end)
end

-- Charging (held): wind the blade back; released or cancelled: back to rest
-- unless an attack swing took over (it cancels this by its own token).
function chargeStateChanged(sword: Sword)
	local weld = sword.weld
	local charging = sword.owner:GetAttribute(CombatConfig.ActionStateAttribute) == "Charging"
	if charging == sword.charging then
		return
	end
	sword.charging = charging
	if not weld then
		return
	end
	local hold = StormrendConfig.ChargeHold
	sword.swingToken += 1
	if sword.swing then
		sword.swing:Cancel()
	end
	if charging and (CharacterAnimator.playsState(sword.owner, "Charging") or HeroPose.drives(sword.owner)) then
		-- the charge clip moves the arm: no weld wind-back
		weld.C0 = sword.restC0
		return
	end
	if charging then
		local tween = TweenService:Create(
			weld,
			TweenInfo.new(hold.Seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ C0 = sword.restC0 * frameCFrame({ Rotation = hold.Rotation, Offset = hold.Offset }, false) }
		)
		sword.swing = tween
		tween:Play()
	else
		local token = sword.swingToken
		task.delay(0.05, function() -- the release's own swing (AttackStarted) usually arrives first
			if sword.swingToken == token and weld.Parent then
				local back =
					TweenService:Create(weld, TweenInfo.new(StormrendConfig.ReturnSeconds), { C0 = sword.restC0 })
				sword.swing = back
				back:Play()
			end
		end)
	end
end

-- ── attacks ────────────────────────────────────────────────────────────

local function flavourFor(actionId: string): (string?, boolean)
	if actionId == "WarriorSpecial" then
		return "ThunderLunge", false
	elseif actionId == "WarriorCharge" then
		return "ArcCyclone", false
	end
	local step = tonumber(string.match(actionId, "^WarriorCombo(%d+)$"))
	if step then
		local action = Actions.get(actionId)
		if action and action.ComboNext == nil then
			return "Skybreaker", false -- the finisher
		end
		return "StormSlash", step % 2 == 0
	end
	return nil, false
end

local function onAttack(attacker: Model, actionId: string)
	local sword = byOwner[attacker]
	local action = Actions.get(actionId)
	if not sword or not action then
		return
	end
	local flavour, mirror = flavourFor(actionId)
	if not flavour then
		return
	end
	local windup = action.Windup
	local strike = action.Active
	if CharacterAnimator.playsAttack(attacker, actionId) or HeroPose.drives(attacker, actionId) then
		-- The attack clip (or HeroPose on the plain R15 avatar) swings the arm (ARI: the clips assume no extra swing): the blade stays at its
		-- grip rest.
		sword.swingToken += 1
		sword.swingLive = nil
		if sword.swing then
			sword.swing:Cancel()
			sword.swing = nil
		end
		local weld = sword.weld
		local running = gripTweens[sword]
		if running then
			running:Cancel()
			gripTweens[sword] = nil
		end
		if weld then
			local clipGrip = AnimationConfig.PlainClipGrip[sword.owner:GetAttribute("Kit") :: string? or ""]
			if
				not clipGrip
				or sword.owner:FindFirstChild(ModelSwapConfig.VisualName) ~= nil
				or not CharacterAnimator.playsAttack(attacker, actionId)
			then
				weld.C0 = sword.restC0
			elseif clipGrip then
				-- (a chained clip swing eases on from the hold it is in: no snap to rest in between)
				-- Orel's clips on the plain avatar: hold the blade the way they were authored (blade
				-- forward and 45 deg down, edges front / back), not the R15 grip HeroPose swings with
				-- (Asta 3, 3.12: the tip pointed behind the back for the whole cut). Back after the swing.
				local blade, edge = clipGrip.Blade.Unit, clipGrip.Edge.Unit
				local held = CFrame.fromMatrix(sword.restC0.Position, edge, blade, edge:Cross(blade))
				local blend = AnimationConfig.PlainClipGripBlendSeconds
				local into = TweenService:Create(weld, TweenInfo.new(math.min(blend, windup * 0.5)), { C0 = held })
				gripTweens[sword] = into
				into:Play()
				local token = sword.swingToken
				-- Back only once the combo has stopped: the next hit's swing cancels this (token), so a
				-- chain stays in the hold instead of turning back and forth (Asta 3: hit 2's wrist flick).
				task.delay(windup + strike + action.Recovery + AnimationConfig.PlainClipGripHoldSeconds, function()
					if sword.swingToken == token and sword.weld == weld then
						-- eased back, not snapped (Asta 3, 3.12: the tip jumped 5 studs in one frame)
						local back = TweenService:Create(weld, TweenInfo.new(blend), { C0 = sword.restC0 })
						gripTweens[sword] = back
						back:Play()
					end
				end)
			end
		end
	else
		swing(sword, flavour, windup, strike, mirror) -- fallback: no clip for this action
	end
end

-- Hit-stop (HitFeedback, client only): freezes THIS owner's sword swing tween for `seconds`, then
-- resumes it. Cosmetic; nothing else is paused.
function StormrendFX.hitStop(owner: Model, seconds: number)
	local sword = byOwner[owner]
	if not sword then
		return
	end
	-- MAX 17.11: the hit often lands on a frame boundary (no tween Playing that instant), so the frame
	-- loop owes the pause whenever a swing is in progress, not only while a tween plays.
	if sword.swingLive ~= nil and sword.swingLive == sword.swingToken then
		sword.stopDebt += seconds
	end
	local tween = sword.swing
	if tween and tween.PlaybackState == Enum.PlaybackState.Playing then
		tween:Pause()
		task.delay(seconds, function()
			if sword.swing == tween and tween.PlaybackState == Enum.PlaybackState.Paused then
				tween:Play()
			end
		end)
	end
end

function StormrendFX.start()
	task.spawn(function()
		while true do
			scan()
			task.wait(1)
		end
	end)

	Net.getEvent("CombatEvent").OnClientEvent:Connect(function(kind: any, payload: any)
		if kind ~= "AttackStarted" or type(payload) ~= "table" then
			return
		end
		local attacker, actionId = payload.attacker, payload.actionId
		if typeof(attacker) == "Instance" and attacker:IsA("Model") and type(actionId) == "string" then
			if byOwner[attacker] == nil then
				scan() -- a sword attached since the last scan
			end
			onAttack(attacker, actionId)
		end
	end)
end

return StormrendFX
