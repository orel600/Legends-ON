"""ARI (2.12.2026): build the assassin clips headless from the repo pipeline (read-only on the repo), export KeyframeSequences,
check the round trip, render strips. args: repo (worktree root), out (tools-lab/out/assassin_anims), blend (tools-lab/work/...)"""
import bpy
import traceback

# One shared namespace: the MCP runner keeps separate globals/locals, so functions from exec'd files could not see
# each other. Everything (helpers + this body) runs in G.
G = {"bpy": bpy, "args": args, "__name__": "assassin_anims"}
BODY = r'''

REPO, OUTDIR, BLEND = args["repo"], args["out"], args["blend"]
exec(open("C:/Orel claude/tools-lab/scripts/common.py", encoding="utf-8").read())
reset()
for f in ("art/char/warrior/anims/anim_tools.py", "art/char/warrior/anims/warrior_clips.py",
          "art/char/warrior/anims/export_kfs.py", "art/char/assassin/anims/assassin_clips.py"):
    exec(open(REPO + "/" + f, encoding="utf-8").read())
bpy.ops.import_scene.fbx(filepath=REPO + "/assets/char/assassin/char_assassin_rig.fbx")
REST.clear()
blade_proxies()
measure_rest()
built = {n: build_action(n)["frames"] for n in CLIPS}
rest_path = REPO + "/art/char/assassin/anims/rest_frames_AssassinRig.json"
rest = json.load(open(rest_path, encoding="utf-8"))
checks = {}
for n in CLIPS:
    f = round(CLIPS[n]["keys"][len(CLIPS[n]["keys"]) // 2][0] * FPS)
    checks[n] = roundtrip_check(rest, n, f)
splits = export_assassin(rest_path, OUTDIR + "/kfs")

# strips: 6 evenly spaced frames per clip, front three-quarter, Workbench (fast, headless)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"
sc.display.shading.background_type = "VIEWPORT"
sc.display.shading.background_color = (0.55, 0.57, 0.62)
sc.render.resolution_x = sc.render.resolution_y = 320
sc.view_settings.view_transform = "Standard"
camd = bpy.data.cameras.new("StripCam"); camd.lens = 50
c = bpy.data.objects.new("StripCam", camd); sc.collection.objects.link(c); sc.camera = c
target = Vector((0, 0, 0.2))
c.location = target + Vector((-0.8, -1.0, 0.25)).normalized() * 13.0
c.rotation_euler = (target - c.location).to_track_quat("-Z", "Y").to_euler()
strips = {}
for n in CLIPS:
    arm().animation_data.action = bpy.data.actions[n]
    paths = []
    times = [k[0] for k in CLIPS[n]["keys"]]   # the authored key poses (windup end, strike, settle...)
    for view, d in (("front", Vector((-0.8, -1.0, 0.25))), ("side", Vector((-1.0, 0.0, 0.12)))):
        c.location = target + d.normalized() * 13.0
        c.rotation_euler = (target - c.location).to_track_quat("-Z", "Y").to_euler()
        for i, t in enumerate(times):
            sc.frame_set(round(t * FPS))
            sc.render.filepath = OUTDIR + "/frames/%s_%s_%02d.png" % (n, view, i)
            bpy.ops.render.render(write_still=True)
            paths.append(sc.render.filepath)
    strips[n] = sheet(paths, OUTDIR + "/strip_%s.png" % n, len(times))
bpy.ops.wm.save_as_mainfile(filepath=BLEND, copy=True)
RESULT = {"frames": built, "roundtrip": checks, "splits": splits, "strips": list(strips.values()), "blend": BLEND}
'''
try:
    exec(BODY, G)
    __result__ = G["RESULT"]
except Exception:
    __result__ = {"error": traceback.format_exc()[-3000:]}
