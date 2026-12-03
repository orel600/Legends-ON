"""ARI (2.12.2026): build the stage-3 crown on all 5 rigs headless (read-only on the repo): fit per rig, budget, poke,
close renders (front 3/4, side, back), game-distance silhouettes, export one FBX per rig. args: repo, out, blend"""
import bpy
import traceback

G = {"bpy": bpy, "args": args, "__name__": "crown"}
BODY = r'''
import math, os, json
from mathutils import Vector
REPO, OUTDIR = args["repo"], args["out"]
RIGS = [("Tank", "tank"), ("Warrior", "warrior"), ("Archer", "archer"), ("Mage", "mage"), ("Assassin", "assassin")]
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
res = {}; close = []; far = []
for cls, folder in RIGS:
    reset()
    exec(open(REPO + "/art/char/warrior/anims/anim_tools.py", encoding="utf-8").read())
    exec(open(REPO + "/art/char/warrior/armor_stormguard/build_armor.py", encoding="utf-8").read())
    exec(open(REPO + "/art/char/crown/build_crown.py", encoding="utf-8").read())
    CLASS_NAME = cls
    CLASS_BAND = args.get("band", {})
    ITEMS = {cls: (1, ["Crown_" + cls])}
    bpy.ops.import_scene.fbx(filepath=REPO + "/assets/char/%s/char_%s_rig.fbx" % (folder, folder))
    sample_body(); build_set()
    per, cum = budget(); pokes = {"Crown_" + cls: crown_poke("Crown_" + cls)}
    files, _ = export_set(OUTDIR + "/export/" + cls)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"; sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.background_type = "VIEWPORT"; sc.display.shading.background_color = (0.55, 0.57, 0.62)
    sc.view_settings.view_transform = "Standard"; sc.render.resolution_x = 360; sc.render.resolution_y = 360
    camd = bpy.data.cameras.new("C"); camd.lens = 60; c = bpy.data.objects.new("C", camd); sc.collection.objects.link(c); sc.camera = c
    hd = rig().matrix_world @ rig().data.bones["Head"].head_local
    tgt = hd + Vector((0, 0, 0.55))
    for tag, d in (("34", Vector((-0.6, -1.0, 0.35))), ("side", Vector((-1.0, 0.0, 0.2))), ("back", Vector((0.5, 1.0, 0.4)))):
        c.location = tgt + d.normalized() * 4.2
        c.rotation_euler = (tgt - c.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = OUTDIR + "/close_%s_%s.png" % (cls, tag); bpy.ops.render.render(write_still=True)
        close.append(sc.render.filepath)
    # game distance: full body, 160 px tall, front 3/4
    sc.render.resolution_x = 120; sc.render.resolution_y = 160
    tgt2 = Vector((0, 0, 0.3)); c.location = tgt2 + Vector((-0.6, -1.0, 0.25)).normalized() * 16.0
    c.rotation_euler = (tgt2 - c.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = OUTDIR + "/far_%s.png" % cls; bpy.ops.render.render(write_still=True); far.append(sc.render.filepath)
    res[cls] = {"tris": per, "poke_pct": pokes, "files": files}
sheet(close, OUTDIR + "/sheet_close.png", 3)
sheet(far, OUTDIR + "/sheet_far.png", 5)
RESULT = res
'''
try:
    exec(BODY, G)
    __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-3000:]}
