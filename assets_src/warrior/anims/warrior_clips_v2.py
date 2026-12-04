# Warrior clips v2 (ARI, 3.12.2026): the full Warrior set for Orel's "everything new" demo.
# Built on the v1 pipeline (art/char/warrior/anims: anim_tools.py + warrior_clips.py + export_kfs.py), whose CLIPS,
# P(), legs() etc. must be exec'd first. Everything here only REPLACES or ADDS entries in CLIPS.
# Game timing is untouched: every attack keeps WarriorKitConfig / ClassSkillConfig's Windup / Active / Recovery as
# its phase split, so the server's hit moment and the "Hit" marker (frame 0 of each *_Strike) never move.
# Punch recipe for the attacks: a deeper ANTICIPATION (coil further back, a held beat at the end of the windup),
# a faster strike (linear segments), an OVERSHOOT past the contact pose, then a settle into a ready stance.

def amp(p, k=1.25, keys=('hip', 'chest', 'lean', 'head', 'tilt', 'hlean')):
    """exaggerate a pose's body twist/lean by k (directions of arms and blade are kept)."""
    q = dict(p)
    for n in keys:
        q[n] = p[n] * k
    q['dip'] = p['dip'] * min(k, 1.2); q['bend'] = p['bend'] * min(k, 1.15)
    return q


def punch(keys, windup_end, strike_end, k=1.25, hold=0.03, over=1.12):
    """v1 keys -> v2: amplified body, a held coil before the strike, an overshoot key right after the contact."""
    out = []
    for i, key in enumerate(keys):
        t, p = key[0], key[1]; lin = len(key) > 2
        q = amp(p, k) if 0 < t < keys[-1][0] else p
        if abs(t - windup_end) < 1e-6 and hold:
            # reach the coil a beat early and hold it (the anticipation reads on phones)
            out.append((t - hold, q)); out.append((t, q, 'lin') if lin else (t, q)); continue
        out.append((t, q, 'lin') if lin else (t, q))
    # overshoot: the first key after the strike end gets pushed further along its twist
    for i, key in enumerate(out):
        if key[0] > strike_end + 1e-6:
            t, p = key[0], key[1]
            out[i] = (t, amp(p, over, keys=('hip', 'chest', 'head', 'tilt')),) + tuple(key[2:])
            break
    return out


# ------------------------------------------------------------------ combo v2 (same phases as v1)
CLIPS['Combo3_Hit1'] = dict(keys=punch(H1, 0.15, 0.25), phases=(0.15, 0.25, 0.40))
CLIPS['Combo3_Hit2'] = dict(keys=punch(H2, 0.15, 0.25), phases=(0.15, 0.25, 0.40))
CLIPS['Combo3_Hit3'] = dict(keys=punch(H3, 0.25, 0.35, k=1.3, hold=0.05, over=1.0), phases=(0.25, 0.35, 0.70))
CLIPS['Lunge'] = dict(keys=punch(LUNGE, 0.25, 0.35, k=1.2, hold=0.0, over=1.0), phases=(0.25, 0.35, 0.65))
CLIPS['Whirlwind_Release'] = dict(keys=SPIN, phases=(0.10, 0.20, 0.70))

# ------------------------------------------------------------------ idle (loop 2.0 s): ready stance, sword low forward
READY = dict(dip=-0.06, bend=0.7, stance=0.3, hip=-8, chest=-6, head=6,
             rua=(-0.30, -0.55, -0.78), rla=(-0.10, -0.80, -0.59), blade=(0.05, -0.72, -0.69), wmax=45,
             lua=(0.35, -0.10, -0.93), lla=(0.30, -0.35, -0.89))
IDLE = [
    (0.00, P(**READY)),
    (1.00, P(**dict(READY, dip=-0.09, chest=-8, lean=2, head=8))),   # the breath in: shoulders and chest settle
    (2.00, P(**READY)),
]
CLIPS['Idle'] = dict(keys=IDLE, phases=None, loop=True, priority='Idle')

# Nir 4.12: the combo hits started and ended at the bind pose (arms hanging) while the idle holds READY, so the first
# hit opened with a big snap. Every combo hit now starts and ends on the idle's READY pose (they still chain).
for _n in ('Combo3_Hit1', 'Combo3_Hit2', 'Combo3_Hit3'):
    _k = CLIPS[_n]['keys']
    _k[0] = (_k[0][0], P(**READY)) + tuple(_k[0][2:])
    _k[-1] = (_k[-1][0], P(**READY)) + tuple(_k[-1][2:])
# MAX 4.12: the Whirlwind charge also enters from the idle (it ends on COIL, which ChargeHold loops)
_k = CLIPS['Whirlwind_ChargeStart']['keys']
_k[0] = (_k[0][0], P(**READY)) + tuple(_k[0][2:])

# ------------------------------------------------------------------ run (loop 0.6 s, two steps): sword arm held,
# off arm pumping, body leaning into the run. legs(): stance > 0 = right foot back.
def run_pose(s, up):
    return P(stance=s * 1.1, bend=0.9 + 0.3 * abs(s), dip=-0.04 - 0.06 * up, hlean=8, lean=4, hip=6 * s, chest=-10 * s,
             head=4 * s, rua=(-0.25, -0.65, -0.70), rla=(-0.05, -0.85, -0.52), blade=(0.0, -0.70, -0.71), wmax=45,
             lua=(0.30, -0.45 * s, -0.84), lla=(0.25, -0.75 * s, -0.40))
RUN = [(0.00, run_pose(1, 0)), (0.15, run_pose(0, 1)), (0.30, run_pose(-1, 0)), (0.45, run_pose(0, 1)), (0.60, run_pose(1, 0))]
CLIPS['Run'] = dict(keys=RUN, phases=None, loop=True, priority='Movement')

# ------------------------------------------------------------------ parry (0.35 s, upper body): from the guard, the
# blade snaps OUT and up across the attacker's line (a sharp deflect), a held beat, then back toward the guard.
PARRY = [
    (0.00, P(**GUARD)),
    (0.05, P(**dict(GUARD, chest=12, lean=-4, head=-6, rua=(0.20, -0.85, 0.40), rla=(0.75, -0.40, 0.55),
                    blade=(0.55, -0.35, 0.76))), 'lin'),
    (0.08, P(**dict(GUARD, chest=20, lean=-6, head=-10, rua=(0.35, -0.80, 0.50), rla=(0.85, -0.25, 0.47),
                    blade=(0.70, -0.20, 0.69)))),
    (0.20, P(**dict(GUARD, chest=16, lean=-4, head=-8, rua=(0.30, -0.82, 0.45), rla=(0.80, -0.30, 0.52),
                    blade=(0.65, -0.25, 0.72)))),
    (0.35, P(**GUARD)),
]
CLIPS['Parry'] = dict(keys=PARRY, phases=(0.05, 0.08, 0.35), bones=UPPER)

# ------------------------------------------------------------------ skill: Whirlwind (Windup 0.12, Active 0.5, Recovery
# 0.25): two full turns with the blade level and the arm straight out (the 3 pulses ride on it).
SKILL_WHIRL = [
    (0.00, P()),
    (0.12, P(**COIL), 'lin'),
    (0.37, P(**dict(OUT, spin=360)), 'lin'),
    (0.62, P(**dict(OUT, spin=720))),
    (0.70, P(**dict(OUT, spin=750, dip=-0.24, bend=1.3))),
    (0.87, P()),
]
CLIPS['Skill_Whirlwind'] = dict(keys=SKILL_WHIRL, phases=(0.12, 0.62, 0.87))

# ------------------------------------------------------------------ skill: Battle Cry (Windup 0.2, Active 0.05,
# Recovery 0.25): hunch in, then chest out, head back, both arms flung wide (sword up and out) on the roar.
CRY_IN = dict(dip=-0.18, bend=1.2, lean=16, hlean=6, head=0, chest=0,
              rua=(-0.45, -0.60, -0.66), rla=(-0.20, -0.90, -0.38), blade=(0.0, -0.80, -0.60),
              lua=(0.45, -0.60, -0.66), lla=(0.20, -0.90, -0.38))
CRY_OUT = dict(dip=-0.10, bend=1.0, lean=-14, hlean=-4, head=0, chest=0,
               rua=(-0.80, -0.20, 0.56), rla=(-0.70, -0.10, 0.71), blade=(-0.40, -0.20, 0.89), wmax=50,
               lua=(0.85, -0.20, 0.49), lla=(0.75, -0.10, 0.65))
CRY = [(0.00, P()), (0.17, P(**CRY_IN)), (0.20, P(**CRY_IN), 'lin'), (0.25, P(**CRY_OUT)),
       (0.38, P(**dict(CRY_OUT, lean=-12))), (0.50, P())]
CLIPS['Skill_BattleCry'] = dict(keys=CRY, phases=(0.20, 0.25, 0.50))

# ------------------------------------------------------------------ skill: Skyfall Blade (Windup 0.6 = the leap,
# Active 0.1, Recovery 0.4): both hands raise the sword high overhead, tip up, body arched back through the air,
# then drives it straight down into the ground in a deep crouch on landing.
SKY_UP = dict(dip=-0.05, bend=0.6, lean=-14, hlean=-6, head=-8,
              rua=(-0.20, 0.10, 0.97), rla=(-0.05, 0.20, 0.98), blade=(0.0, 0.25, 0.97), wmax=50,
              lua=(0.20, 0.10, 0.97), lla=(0.05, 0.20, 0.98))
SKY_DOWN = dict(dip=-0.45, bend=2.0, stance=0.4, lean=26, hlean=14, head=-8,
                rua=(-0.15, -0.85, -0.50), rla=(-0.05, -0.55, -0.83), blade=(0.0, -0.20, -0.98), wmax=55,
                lua=(0.15, -0.85, -0.50), lla=(0.05, -0.55, -0.83))
SKYFALL = [(0.00, P()), (0.20, P(**SKY_UP)), (0.55, P(**dict(SKY_UP, lean=-18))), (0.60, P(**dict(SKY_UP, lean=-20)), 'lin'),
           (0.70, P(**SKY_DOWN)), (0.85, P(**dict(SKY_DOWN, dip=-0.40))), (1.10, P())]
CLIPS['Skill_Skyfall'] = dict(keys=SKYFALL, phases=(0.60, 0.70, 1.10))

# ------------------------------------------------------------------ shoulder carry (Nir 4.12): the right hand holds the
# grip near the right shoulder, the blade resting on it pointing up and back (reads from the normal behind camera);
# the left arm does what it does in the idle / run. Same length and feel as Idle (2.0 s) and Run (0.6 s), looped.
# Blender frame: right = -X, forward = -Y, up = +Z.
SHOULDER = dict(rua=(-0.38, -0.32, -0.87), rla=(0.10, -0.42, 0.90), blade=(-0.10, 0.72, 0.69), wmax=60)
IDLE_SH = [(t, dict(p, **SHOULDER)) + tuple(rest) for t, p, *rest in IDLE]
IDLE_SH[1] = (IDLE_SH[1][0], dict(IDLE_SH[1][1], rla=(0.10, -0.40, 0.91)))      # the breath lifts the hand a touch
CLIPS['Idle_Shoulder'] = dict(keys=IDLE_SH, phases=None, loop=True, priority='Idle')


def run_pose_sh(s, up):
    p = run_pose(s, up)
    p.update(SHOULDER)
    p['rla'] = (0.10, -0.42 - 0.04 * up, 0.90)          # the sword hand bobs a little with each step
    return p


RUN_SH = [(0.00, run_pose_sh(1, 0)), (0.15, run_pose_sh(0, 1)), (0.30, run_pose_sh(-1, 0)), (0.45, run_pose_sh(0, 1)),
          (0.60, run_pose_sh(1, 0))]
CLIPS['Run_Shoulder'] = dict(keys=RUN_SH, phases=None, loop=True, priority='Movement')

V2_NAMES = ['Combo3_Hit1', 'Combo3_Hit2', 'Combo3_Hit3', 'Lunge', 'Whirlwind_ChargeStart', 'Whirlwind_ChargeHold',
            'Whirlwind_Release', 'Guard_Raise', 'Guard_Loop', 'Idle', 'Run', 'Parry', 'Skill_Whirlwind',
            'Skill_BattleCry', 'Skill_Skyfall']
