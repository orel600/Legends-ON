"""Tank flipbooks from free Blender Mantaflow sims (ARI 5.12; Orel declined paid EmberGen, MAX: go free).
  blender -b --factory-startup -P mantaflow_flipbook.py -- <slam|hook> <out_dir>
slam = TN8 Titan Slam landing: a ground-hugging dust / debris plume that rolls out and up, rock chunks flung out,
       and a hot shock ring + flash on the first frames (palette: dust browns, the set's void purple in the ring).
hook = TN5 hook impact: a small dust puff, a chain-snap spark burst and a short flash.
Each frame renders with a transparent background (EEVEE, volumes), the frames are tiled to one RGBA sheet:
slam 8x8 (64 frames) at 2048 px, hook 6x6 (36 frames) at 1024 px. Frame order: left to right, top to bottom."""
import math
import os
import sys

import bpy

kind, out = sys.argv[sys.argv.index('--') + 1:][:2]
os.makedirs(out, exist_ok=True)
SPEC = {'slam': dict(grid=8, sheet=2048, frames=64, dom=(7.0, 7.0, 4.0), res=96),
        'hook': dict(grid=6, sheet=1024, frames=36, dom=(3.0, 3.0, 2.4), res=72)}[kind]
N = SPEC['frames']; tile = SPEC['sheet'] // SPEC['grid']

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
sc = bpy.context.scene
sc.frame_start, sc.frame_end = 1, N
sc.render.fps = 30


def mat_emit(name, rgb, strength):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    e = nt.nodes.new('ShaderNodeEmission'); e.inputs['Color'].default_value = (*rgb, 1); e.inputs['Strength'].default_value = strength
    o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(e.outputs[0], o.inputs['Surface']); return m, e


def mat_rock():
    m = bpy.data.materials.new('rock'); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (0.09, 0.075, 0.06, 1)
    b.inputs['Roughness'].default_value = 0.9; return m


def mat_smoke(rgb, dens, fire=None):
    m = bpy.data.materials.new('smoke'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    v = nt.nodes.new('ShaderNodeVolumePrincipled'); v.inputs['Color'].default_value = (*rgb, 1)
    v.inputs['Density'].default_value = dens; v.inputs['Anisotropy'].default_value = 0.2
    if fire:
        v.inputs['Blackbody Intensity'].default_value = fire
        v.inputs['Emission Strength'].default_value = 0.0
    o = nt.nodes.new('ShaderNodeOutputMaterial'); nt.links.new(v.outputs[0], o.inputs['Volume']); return m


# ------------------------------------------------------------------ domain + flow
dx, dy, dz = SPEC['dom']
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, dz / 2 - 0.05)); dom = bpy.context.object
dom.scale = (dx, dy, dz); dom.name = 'Domain'
fm = dom.modifiers.new('Fluid', 'FLUID'); fm.fluid_type = 'DOMAIN'; ds = fm.domain_settings
ds.domain_type = 'GAS'; ds.resolution_max = SPEC['res']; ds.cache_frame_start = 1; ds.cache_frame_end = N
ds.cache_directory = os.path.join(out, 'cache'); ds.cache_type = 'ALL'
ds.use_dissolve_smoke = True; ds.dissolve_speed = 32 if kind == 'slam' else 16
ds.vorticity = 0.35; ds.alpha = -0.05 if kind == 'slam' else 0.2; ds.beta = 0.3   # dust is heavy: barely rises
ds.use_collision_border_bottom = True
dom.data.materials.append(mat_smoke((0.56, 0.47, 0.37), 30.0 if kind == 'slam' else 34.0, fire=2.0))

if kind == 'slam':
    bpy.ops.mesh.primitive_torus_add(major_radius=0.55, minor_radius=0.18, location=(0, 0, 0.12))
else:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.22, location=(0, 0, 0.55))
flow = bpy.context.object; flow.name = 'Flow'
ff = flow.modifiers.new('Fluid', 'FLUID'); ff.fluid_type = 'FLOW'; fs = ff.flow_settings
fs.flow_type = 'BOTH' if kind == 'slam' else 'SMOKE'; fs.flow_behavior = 'INFLOW'; fs.flow_source = 'MESH'
fs.smoke_color = (0.45, 0.37, 0.28); fs.temperature = 0.6; fs.density = 1.0; fs.fuel_amount = 0.6
fs.use_initial_velocity = True; fs.velocity_normal = 5.5 if kind == 'slam' else 3.6; fs.velocity_factor = 1.0
fs.subframes = 2
# the burst: inflow only on the first frames (the flow object drops out of the domain after that)
for f, z in ((1, flow.location.z), (4 if kind == 'slam' else 3, flow.location.z), (5 if kind == 'slam' else 4, -5.0)):
    flow.location.z = z; flow.keyframe_insert('location', index=2, frame=f)
for fc in flow.animation_data.action.fcurves if flow.animation_data and hasattr(flow.animation_data.action, 'fcurves') else []:
    for kp in fc.keyframe_points:
        kp.interpolation = 'CONSTANT'

# the blast: a short outward force field pushes the dust out (a burst, not a ball)
bpy.ops.object.effector_add(type='FORCE', location=(0, 0, 0.05 if kind == 'slam' else 0.55)); blast = bpy.context.object
blast.field.flow = 0.0; blast.field.falloff_type = 'SPHERE'; blast.field.use_max_distance = True
blast.field.distance_max = 3.0 if kind == 'slam' else 1.0
for f, s in ((1, 0.0), (2, 90.0 if kind == 'slam' else 22.0), (6, 0.0)):
    blast.field.strength = s; blast.field.keyframe_insert('strength', frame=f)

# ------------------------------------------------------------------ particles: rocks (slam) / sparks (hook)
bpy.ops.mesh.primitive_circle_add(radius=0.5 if kind == 'slam' else 0.15, fill_type='NGON', location=(0, 0, 0.08 if kind == 'slam' else 0.55))
em = bpy.context.object; em.name = 'Emitter'
em.show_instancer_for_render = False                  # the particles render, the emitter disc does not
ps = em.modifiers.new('P', 'PARTICLE_SYSTEM').particle_system; pp = ps.settings
pp.frame_start, pp.frame_end = 1, 2
if kind == 'slam':
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.07, location=(0, 0, -20)); chunk = bpy.context.object
    chunk.data.materials.append(mat_rock())
    pp.count = 70; pp.lifetime = N; pp.normal_factor = 3.5; pp.factor_random = 2.2; pp.object_align_factor = (0, 0, 4.0)
    pp.size_random = 0.7; pp.particle_size = 1.0; pp.use_rotations = True; pp.angular_velocity_factor = 6
else:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.03, location=(0, 0, -20)); chunk = bpy.context.object
    chunk.scale = (6.0, 1.0, 1.0)                           # a streak, aligned to its velocity
    m, _ = mat_emit('spark', (1.0, 0.72, 0.35), 45.0); chunk.data.materials.append(m)
    pp.count = 45; pp.lifetime = 12; pp.lifetime_random = 0.5; pp.normal_factor = 0.0; pp.factor_random = 7.0
    pp.object_align_factor = (0, 0, 1.5); pp.use_rotations = True; pp.rotation_mode = 'VEL'
    pp.effector_weights.gravity = 0.6
pp.render_type = 'OBJECT'; pp.instance_object = chunk
pp.emit_from = 'FACE'

# ------------------------------------------------------------------ the flash: a hot ring / ball, the first frames only
if kind == 'slam':
    bpy.ops.mesh.primitive_torus_add(major_radius=1.0, minor_radius=0.06, location=(0, 0, 0.06))
    ring = bpy.context.object; rm, re = mat_emit('ring', (0.78, 0.55, 1.0), 40.0); ring.data.materials.append(rm)
    for f, s, e in ((1, 0.35, 40.0), (4, 1.6, 22.0), (9, 2.9, 0.0)):
        ring.scale = (s, s, 1.0); ring.keyframe_insert('scale', frame=f)
        re.inputs['Strength'].default_value = e; re.inputs['Strength'].keyframe_insert('default_value', frame=f)
    for f, hide in ((1, False), (9, True)):              # gone once faded (a dark ring otherwise)
        ring.hide_render = hide; ring.keyframe_insert('hide_render', frame=f)
bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, location=(0, 0, 0.25 if kind == 'slam' else 0.55))
ball = bpy.context.object; bm, be = mat_emit('flash', (1.0, 0.9, 0.75), 30.0); ball.data.materials.append(bm)
for f, s, e in ((1, 0.6, 30.0), (2, 1.0, 18.0), (4, 1.3, 0.0)):
    ball.scale = (s, s, s * 0.6); ball.keyframe_insert('scale', frame=f)
    be.inputs['Strength'].default_value = e; be.inputs['Strength'].keyframe_insert('default_value', frame=f)
for f, hide in ((1, False), (4, True)):                 # gone once it has faded (a dark ball otherwise)
    ball.hide_render = hide; ball.keyframe_insert('hide_render', frame=f)

# ------------------------------------------------------------------ bake
bpy.context.view_layer.objects.active = dom; dom.select_set(True)
with bpy.context.temp_override(object=dom, active_object=dom, selected_objects=[dom]):
    bpy.ops.fluid.bake_all()
print('BAKED')

# ------------------------------------------------------------------ render
sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.cycles.device = 'CPU'
sc.cycles.volume_step_rate = 2.0
sc.render.film_transparent = True
sc.render.resolution_x = sc.render.resolution_y = tile * 2; sc.render.resolution_percentage = 50
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
try:
    sc.eevee.volumetric_tile_size = '4'; sc.eevee.volumetric_samples = 96; sc.eevee.use_bloom = True
except Exception:
    pass
sc.view_settings.view_transform = 'Standard'
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.6
bpy.ops.object.light_add(type='SUN', location=(3, -4, 6)); sun = bpy.context.object; sun.data.energy = 3.5
sun.rotation_euler = (math.radians(50), 0, math.radians(35))
camd = bpy.data.cameras.new('cam'); camd.type = 'ORTHO'; camd.ortho_scale = 6.9 if kind == 'slam' else 2.9      # the whole domain: nothing is cut at the tile edge
cam = bpy.data.objects.new('cam', camd); sc.collection.objects.link(cam); sc.camera = cam
aim = (0, 0, dz * (0.38 if kind == 'slam' else 0.3)); cam.location = (0, -12, aim[2] + 2.1)
cam.rotation_euler = (math.radians(90) - math.atan2(2.1, 12), 0, 0)
for f in range(1, N + 1):
    sc.frame_set(f); sc.render.filepath = os.path.join(out, 'f_%03d.png' % f)
    bpy.ops.render.render(write_still=True)
print('RENDERED', N, 'frames at', tile, 'px')
