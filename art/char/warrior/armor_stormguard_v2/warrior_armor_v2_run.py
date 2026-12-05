"""Stormguard v2 runner (ARI 5.12): the v1 runner with build_armor_v2.py on top and the Benchmark A rig."""
"""ARI (2.12.2026): build the Warrior "Stormguard" armour set headless from the repo (read-only on the repo), check
budget + pokes, render tier sheets + poses, export FBX/palette/mounts to out. args: repo, out, blend"""
import bpy
import traceback

G = {"bpy": bpy, "args": args, "__name__": "warrior_armor"}
BODY = r'''
import math
from mathutils import Vector
REPO, OUTDIR = args["repo"], args["out"]
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
reset()
exec(open(REPO + "/art/char/warrior/anims/anim_tools.py", encoding="utf-8").read())
exec(open(REPO + "/art/char/warrior/armor_stormguard/build_armor.py", encoding="utf-8").read())
exec(open(REPO + "/art/char/warrior/armor_stormguard_v2/build_armor_v2.py", encoding="utf-8").read())
bpy.ops.import_scene.fbx(filepath=REPO + "/assets/char/warrior/benchmark_a/char_warrior_rig_benchA.fbx")
sample_body(); build_set()
per, cum = budget(); pokes = poke_check()
files, _ = export_set(OUTDIR + "/export")

sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"
sc.display.shading.background_type = "VIEWPORT"; sc.display.shading.background_color = (0.55, 0.57, 0.62)
sc.view_settings.view_transform = "Standard"; sc.render.resolution_x = 400; sc.render.resolution_y = 520
camd = bpy.data.cameras.new("C"); camd.lens = 60; c = bpy.data.objects.new("C", camd); sc.collection.objects.link(c); sc.camera = c
def shoot(path, d, target=Vector((0, 0, 0.15)), dist=15.0):
    c.location = target + d.normalized() * dist
    c.rotation_euler = (target - c.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = path; bpy.ops.render.render(write_still=True); return path
F34, BACK, SIDE = Vector((-0.55, -1.0, 0.15)), Vector((0.6, 1.0, 0.2)), Vector((-1.0, 0.0, 0.1))
tier_paths = []
for tag, tier in (("bare", 0), ("T1", 1), ("T2", 2), ("T3", 3)):
    for n, d in PIECES.items():
        d["obj"].hide_render = d["tier"] > tier
    tier_paths.append(shoot(OUTDIR + "/tier_%s.png" % tag, F34))
tier_paths.append(shoot(OUTDIR + "/tier_T3_back.png", BACK)); tier_paths.append(shoot(OUTDIR + "/tier_T3_side.png", SIDE))
sheet(tier_paths, OUTDIR + "/sheet_tiers.png", 6)
close = [shoot(OUTDIR + "/close_front.png", Vector((-0.3, -1.0, 0.1)), Vector((0, 0, 1.0)), 8.0),
         shoot(OUTDIR + "/close_back.png", Vector((0.3, 1.0, 0.1)), Vector((0, 0, 1.0)), 8.0)]
sheet(close, OUTDIR + "/sheet_close.png", 2)
# poses: arms up, stride / lunge, crouch (pauldrons shown at their cap-follow approximation = UpperTorso only)
a = bpy.data.objects["R15Rig"]
def rotb(b, axis, deg):
    pb = a.pose.bones[b]; bpy.context.view_layer.update()
    R = pb.matrix.to_3x3().normalized(); ax = (R.inverted() @ Vector(axis)).normalized()
    from mathutils import Quaternion
    pb.rotation_quaternion = (pb.rotation_quaternion @ Quaternion(ax, math.radians(deg))).normalized(); bpy.context.view_layer.update()
def rest():
    for pb in a.pose.bones:
        pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    bpy.context.view_layer.update()
pose_paths = []
for tag in ("armsup", "stride", "crouch"):
    rest()
    if tag == "armsup":
        rotb("LeftUpperArm", (0, 1, 0), -100); rotb("RightUpperArm", (0, 1, 0), 100)
        rotb("LeftLowerArm", (1, 0, 0), 60); rotb("RightLowerArm", (1, 0, 0), 60)
    elif tag == "stride":
        rotb("LeftUpperLeg", (1, 0, 0), -45); rotb("LeftLowerLeg", (1, 0, 0), 40)
        rotb("RightUpperLeg", (1, 0, 0), 30); rotb("RightLowerLeg", (1, 0, 0), 30)
        rotb("RightUpperArm", (1, 0, 0), -50); rotb("LeftUpperArm", (1, 0, 0), 40); rotb("UpperTorso", (0, 0, 1), 15)
    else:
        a.pose.bones["LowerTorso"].location = (0, 0, 0); rotb("LowerTorso", (1, 0, 0), 20)
        rotb("LeftUpperLeg", (1, 0, 0), -80); rotb("RightUpperLeg", (1, 0, 0), -80)
        rotb("LeftLowerLeg", (1, 0, 0), 100); rotb("RightLowerLeg", (1, 0, 0), 100)
        rotb("LeftFoot", (1, 0, 0), -20); rotb("RightFoot", (1, 0, 0), -20)
    pose_paths.append(shoot(OUTDIR + "/pose_%s.png" % tag, F34))
    pose_paths.append(shoot(OUTDIR + "/pose_%s_side.png" % tag, SIDE))
rest()
sheet(pose_paths, OUTDIR + "/sheet_poses.png", 6)
bpy.ops.wm.save_as_mainfile(filepath=args["blend"], copy=True)
RESULT = {"per_piece": per, "cumulative": cum, "pokes_pct": pokes, "files": files}
'''
try:
    exec(BODY, G)
    __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-3000:]}
