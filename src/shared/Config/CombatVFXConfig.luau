--!strict
-- VFX Studio emitters reused on every weapon (MAX 17.11; Orel: "VFX Studio ONLY for effects").
-- The emitters live verbatim in ReplicatedStorage.Shared.VFX.CombatKit (src/shared/VFX/
-- CombatKit.model.json); the client (CombatVFX) clones them onto the weapons' VFX_* hooks. Code never
-- changes an emitter property; only WHERE they go and HOW MANY are emitted is set here.
-- The warrior's Stormrend has its own wiring (StormrendConfig.VFX); its hits use Impact below.
-- Weapon names = the models in each character's KitWeapon folder (ModelSwapConfig.WeaponAttach).
-- BOB PLACEHOLDER counts.

export type ActionVFX = {
	Pattern: string, -- Lua pattern on the action id
	Emitter: string, -- a CombatKit emitter
	Weapons: { string }, -- weapon models it plays on
	Hook: string, -- the VFX_* attachment on those weapons
	Count: number, -- :Emit(Count) at the strike (the action's windup end)
	AlternateByStep: boolean?, -- combo steps alternate between the listed weapons (odd = first)
}

local CombatVFXConfig = {
	Kit = "CombatKit",
	ScanSeconds = 1, -- how often new characters' weapons are looked for (rest emitters)

	-- At the target of EVERY hit a player lands (any kit, any action).
	Impact = { Emitter = "VFXImpact", Count = 1 },

	-- Running at rest (Enabled, its authored rate) on these weapon hooks, plus a burst of StrikeCount
	-- on every damaging action of that weapon's owner (at the strike).
	RestSparks = {
		Emitter = "VFXSparks",
		StrikeCount = 4,
		Weapons = {
			Bow = { "VFX_ArrowRest" }, -- Stormstring
			Staff = { "VFX_CrystalCore" }, -- Crystal Staff (on the floating crystal)
			BladeR = { "VFX_EdgeTop" }, -- Twin Hooks (both blades)
			BladeL = { "VFX_EdgeTop" },
			MaceR = { "VFX_HeadCore" }, -- Storm Maces (both)
			MaceL = { "VFX_HeadCore" },
		} :: { [string]: { string } },
	},

	-- ARI's guard bubble (guard B) and lightning on hit (attack 2), 3.12.2026. The templates and all
	-- their timings live in assets/vfx (mounted as ReplicatedStorage.ArtVFX); the client
	-- (GuardHitFX) reads those attributes and only decides WHO gets WHAT here.
	GuardHit = {
		Folder = "ArtVFX", -- ReplicatedStorage child mounted from assets/vfx (default.project.json)
		Bubble = "GuardBubbleFX",
		Lightning = "HitLightningFX",
		-- Kits whose guard shows the bubble (README: "guard B ... Warrior and Tank").
		BubbleKits = { Warrior = true, Tank = true } :: { [string]: boolean },
		-- Kits whose landed hits throw lightning: every class (README: "attack 2 ... all classes").
		LightningKits = {
			Warrior = true,
			Tank = true,
			Archer = true,
			Mage = true,
			Assassin = true,
		} :: { [string]: boolean },
		-- Use a class tint only once Orel has approved it (Tints/<Class>.Approved); until then that
		-- class takes FallbackTint. false = every class shows its own draft tint.
		ApprovedTintsOnly = false,
		-- ARI's catalogue v4 "General" palette: a character with no kit, or a kit with no Tints entry.
		FallbackTint = "General",
		WobbleCycles = 3, -- BOB PLACEHOLDER: full wobbles inside the template's WobbleSeconds
		-- README budget: at most this many full lightning bursts alive per client; extra hits play
		-- only the HitBurst flash and sparks.
		MaxLightningBursts = 2,
		HitPointLifetime = 1, -- seconds a block's HitPoint stays before it is destroyed (README)
	},

	-- Named strikes.
	OnAction = {
		{ -- assassin stabs: at the striking blade (right hand first)
			Pattern = "^AssassinStab%d+$",
			Emitter = "VFXSlash",
			Weapons = { "BladeL", "BladeR" }, -- BladeL is in the RIGHT hand (ModelSwapConfig)
			Hook = "VFX_EdgeTop",
			Count = 1,
			AlternateByStep = true,
		},
		{ -- the archer's charged Pierce, on release
			Pattern = "^ArcherPierce$",
			Emitter = "VFXBolt",
			Weapons = { "Bow" },
			Hook = "VFX_ArrowRest",
			Count = 1,
		},
		{ -- the tank's Earth Breaker
			Pattern = "^TankEarthBreaker$",
			Emitter = "VFXBolt",
			Weapons = { "MaceR", "MaceL" },
			Hook = "VFX_HeadCore",
			Count = 1,
		},
	} :: { ActionVFX },
}

return CombatVFXConfig
