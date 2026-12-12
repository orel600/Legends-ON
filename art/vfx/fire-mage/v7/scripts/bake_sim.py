# Bake the domain's cache (data + noise). Usage: blender -b SIM.blend --python bake_sim.py
import bpy, time
dom = bpy.data.objects["FireDomain"]
for o in bpy.context.view_layer.objects:
    o.select_set(o == dom)
bpy.context.view_layer.objects.active = dom
t = time.time()
with bpy.context.temp_override(object=dom, active_object=dom, selected_objects=[dom]):
    r = bpy.ops.fluid.bake_all()
print("BAKE", r, round(time.time() - t, 1), "s")
bpy.ops.wm.save_mainfile()
