# ARI 4.12.2026: run kfs_despike.py over every Warrior v2 and Tank v2 attack/state clip (MAX: "all clips with roll
# flips"). Usage: .\despike_all.ps1 [-Report]   Paths assume the sibling worktrees on Orel's PC.
param([switch]$Report)
$py = "C:\Orel claude\tools-lab\.venv\Scripts\python.exe"
$tool = Join-Path $PSScriptRoot "kfs_despike.py"
$W = "C:\Orel claude\roblox-game-ari-warrior-fx\art\char\warrior\anims\kfs"
$T = "C:\Orel claude\roblox-game-ari-tank-anims\art\char\tank\anims\kfs_v2"
$r = @(); if ($Report) { $r = @('--report') }
$spin = '--skip=LowerTorso'   # whole-body spins turn LowerTorso 24-30 deg per frame on purpose
$attacks = @(
    @("$W\Warrior_Combo3_Hit1_Full.rbxmx", 0.15, 0.25, ''), @("$W\Warrior_Combo3_Hit2_Full.rbxmx", 0.15, 0.25, ''),
    @("$W\Warrior_Combo3_Hit3_Full.rbxmx", 0.25, 0.35, ''), @("$W\Warrior_Lunge_Full.rbxmx", 0.25, 0.35, ''),
    @("$W\Warrior_Whirlwind_Release_Full.rbxmx", 0.10, 0.20, $spin), @("$W\Warrior_Parry_Full.rbxmx", 0.05, 0.08, ''),
    @("$W\Warrior_Skill_Whirlwind_Full.rbxmx", 0.12, 0.62, $spin), @("$W\Warrior_Skill_BattleCry_Full.rbxmx", 0.20, 0.25, ''),
    @("$W\Warrior_Skill_Skyfall_Full.rbxmx", 0.60, 0.70, ''),
    @("$T\Tank_Combo1_Full.rbxmx", 0.20, 0.30, ''), @("$T\Tank_Combo2_Full.rbxmx", 0.20, 0.30, ''),
    @("$T\Tank_Combo3_Full.rbxmx", 0.35, 0.45, ''), @("$T\Tank_EarthBreaker_Release_Full.rbxmx", 0.15, 0.25, ''),
    @("$T\Tank_Parry_Full.rbxmx", 0.05, 0.10, ''), @("$T\Tank_Hook_Full.rbxmx", 0.30, 0.40, ''),
    @("$T\Tank_Throw_Full.rbxmx", 0.10, 0.50, ''), @("$T\Tank_Skill_QuakeStomp_Full.rbxmx", 0.35, 0.45, ''),
    @("$T\Tank_Skill_IronBulwark_Full.rbxmx", 0.15, 0.20, ''), @("$T\Tank_Skill_TitanSlam_Full.rbxmx", 0.55, 0.65, $spin)
)
foreach ($a in $attacks) {
    $extra = @($r); if ($a[3]) { $extra += $a[3] }
    & $py $tool $a[0] $a[1] $a[2] 18 @extra
}
$states = @('Warrior_Whirlwind_ChargeStart', 'Warrior_Whirlwind_ChargeHold', 'Warrior_Guard_Raise', 'Warrior_Guard_Loop',
            'Warrior_Idle', 'Warrior_Run') | ForEach-Object { "$W\$_.rbxmx" }
$states += @('Tank_Idle', 'Tank_Walk', 'Tank_Run', 'Tank_EarthBreaker_ChargeStart', 'Tank_EarthBreaker_ChargeHold',
             'Tank_Guard_Raise', 'Tank_Guard_Loop') | ForEach-Object { "$T\$_.rbxmx" }
foreach ($s in $states) { & $py $tool $s @r }
