"""Render Sýna's case art from a model this script builds itself.

The case, lid and earbuds are made here from curves, metaballs and booleans;
no outside model is read. Front view, case landscape (lid on top), one shared
orthographic camera 12 deg above the front, so every output can crossfade:

  case-open.png     lid open, earbuds seated
  case-closed.png   lid closed, yellow status light lit
  case-pointer.png  closed case turned a quarter CLOCKWISE about the camera's
                    viewing axis (object rotated, camera and lights fixed)
  lid/lid-NN.png    12 frames easing the lid from open (00) to closed (11)
  lid/lid.json      camera, lid angle and light level per frame
  review/           each still over a light and a dark stage, lid frame strip

/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
  --python Scripts/render-case-art.py
Optional, after a "--": --only open,closed,pointer,lid,review   --preview
"""
import bpy
import bmesh
import json
import math
import sys
import time
import numpy as np
from pathlib import Path
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from bpy_extras.object_utils import world_to_camera_view

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
only = set(args[args.index('--only') + 1].split(',')) if '--only' in args else \
    {'open', 'closed', 'pointer', 'lid', 'review'}
preview = '--preview' in args

# Renders land in work/ (ignored); the app bundles the copies in Assets/ (see Assets/README.md).
root = Path(__file__).resolve().parent.parent
out = root / 'work' / 'case-art' / ('preview' if preview else '')
for sub in ('lid', 'review'):
    (out / sub).mkdir(parents=True, exist_ok=True)

STILL_SIZE, STILL_SAMPLES = (300, 48) if preview else (1200, 256)
FRAME_SIZE, FRAME_SAMPLES = (200, 32) if preview else (600, 128)
ELEVATION = 12.0          # degrees above the front face
ORTHO_SCALE = 4.4         # one framing for every output
FRAMES = 12
LID_OPEN = 112.0          # degrees, lid fully open

# Case size in scene units (about 19 units per 1 cm of a real case).
W, H, D = 3.10, 2.30, 1.18     # width (x), height (z), depth (y)
CENTER = Vector((0, 0, -0.48))  # centre of the closed case, and the camera target
TARGET = CENTER
TOP = CENTER.z + H / 2
SEAM = TOP - 0.64              # where the lid meets the body
GAP = 0.010                    # the hairline between lid and body
WALL = 0.075                   # shell thickness
CAVITY = 1.05                  # how deep the earbud well goes below the seam
HINGE = Vector((0, D / 2 - 0.07, SEAM))   # the lid turns about x through here
SQUIRCLE = 4.2                 # exponent of the front outline (2 is an ellipse)
EDGE = 0.44                    # radius of the rounded front and back edges

# Heyra palette, as linear RGB for Cycles.
def linear(hex_color):
    c = [int(hex_color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c) + (1.0,)


SHELL = linear('#F5F2EC')      # warm white, a touch of cream
INSIDE = linear('#D3CABD')     # sand, so the well reads as depth
TIP = linear('#F1EEE8')        # matte white silicone ear tips
LASER = '#FFBC00'              # Heyra yellow: the status light

# ------------------------------------------------------------- building ----
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
scene = bpy.context.scene


def material(name, color, roughness, coat=0.0, coat_roughness=0.05, sss=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']
    p.inputs['Base Color'].default_value = color
    p.inputs['Roughness'].default_value = roughness
    p.inputs['Coat Weight'].default_value = coat
    p.inputs['Coat Roughness'].default_value = coat_roughness
    p.inputs['Subsurface Weight'].default_value = sss
    p.inputs['Subsurface Radius'].default_value = (0.08, 0.06, 0.04)
    p.inputs['Subsurface Scale'].default_value = 0.05
    return m


shell_mat = material('Shell', SHELL, 0.32, coat=0.75, coat_roughness=0.06, sss=0.15)
inside_mat = material('Inside', INSIDE, 0.55, sss=0.1)
tip_mat = material('Ear tip', TIP, 0.55, sss=0.35)
bud_mat = material('Earbud', SHELL, 0.28, coat=0.8, coat_roughness=0.05, sss=0.15)


def activate(obj):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)


def slab(name, w, h, d, edge):
    """A squircle outline w x h in the front (xz) plane, extruded to depth d
    with its front and back edges rounded by `edge`. Centred on CENTER."""
    def build(pw, ph, extrude):
        curve = bpy.data.curves.new(name, 'CURVE')
        curve.dimensions = '2D'
        curve.fill_mode = 'BOTH'
        curve.extrude = extrude
        curve.bevel_depth = edge
        curve.bevel_resolution = 14
        curve.resolution_u = 1
        spline = curve.splines.new('POLY')
        n = 360
        spline.points.add(n - 1)
        for i, p in enumerate(spline.points):
            t = 2 * math.pi * i / n
            c, s = math.cos(t), math.sin(t)
            x = pw / 2 * math.copysign(abs(c) ** (2 / SQUIRCLE), c)
            y = ph / 2 * math.copysign(abs(s) ** (2 / SQUIRCLE), s)
            p.co = (x, y, 0, 1)
        spline.use_cyclic_u = True
        obj = bpy.data.objects.new(name, curve)
        scene.collection.objects.link(obj)
        obj.rotation_euler = (math.radians(90), 0, 0)   # outline in xz, extrude along y
        obj.location = CENTER
        activate(obj)
        bpy.ops.object.convert(target='MESH')
        obj = bpy.context.view_layer.objects.active
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
        return obj

    first = build(w, h, d / 2 - edge)
    dw, dh = first.dimensions.x - w, first.dimensions.z - h
    bpy.data.objects.remove(first)
    obj = build(w - dw, h - dh, d / 2 - edge)
    obj.name = name
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def cut(obj, z, keep_above):
    """Slices obj at height z, keeps one side and caps the cut flat."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    res = bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=(0, 0, z), plane_no=(0, 0, 1),
                                 clear_inner=keep_above, clear_outer=not keep_above)
    edges = [e for e in res['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
    bmesh.ops.holes_fill(bm, edges=edges)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def subtract(obj, cutter):
    mod = obj.modifiers.new('cut', 'BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.solver = 'EXACT'
    mod.object = cutter
    mod.use_self = False
    activate(obj)
    bpy.ops.object.modifier_apply(modifier=mod.name)


def finish(obj, mats):
    """Sets the materials (faces deeper than most of the wall get the inside
    one), rounds the cut rims a little and smooths the shading."""
    obj.data.materials.clear()
    for m in mats:
        obj.data.materials.append(m)
    for p in obj.data.polygons:
        _, _, _, depth = OUTER.find_nearest(p.center)
        p.material_index = 1 if depth > WALL * 0.7 else 0
    activate(obj)
    bevel = obj.modifiers.new('rim', 'BEVEL')
    bevel.limit_method = 'ANGLE'
    bevel.angle_limit = math.radians(50)
    bevel.width = 0.014
    bevel.segments = 3
    bevel.harden_normals = False
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))


def inner_shell():
    """The outer shell shrunk by WALL on every side: what is carved out."""
    s = slab('Inner', W - 2 * WALL, H - 2 * WALL, D - 2 * WALL, EDGE - WALL)
    s.data.materials.append(inside_mat)
    return s


# The uncut shell, to tell inside faces from outside ones.
reference = slab('Reference', W, H, D, EDGE)
OUTER = BVHTree.FromObject(reference, bpy.context.evaluated_depsgraph_get())
bpy.data.objects.remove(reference)

# Body: the shell below the seam, with the earbud well carved out of its top.
body = slab('Body', W, H, D, EDGE)
body.data.materials.append(shell_mat)
cut(body, SEAM - GAP / 2, keep_above=False)
well = inner_shell()
cut(well, SEAM - CAVITY, keep_above=True)
subtract(body, well)
bpy.data.objects.remove(well)
finish(body, [shell_mat, inside_mat])

# Lid: the shell above the seam, hollow.
lid = slab('Lid', W, H, D, EDGE)
lid.data.materials.append(shell_mat)
cut(lid, SEAM + GAP / 2, keep_above=True)
hollow = inner_shell()
subtract(lid, hollow)
bpy.data.objects.remove(hollow)
finish(lid, [shell_mat, inside_mat])

# A floor for the well, in sand, so nothing looks through to the shell below.
floor_z = SEAM - CAVITY


# Earbuds, laid out the way they sit in an open case seen from the front: a
# glossy round head at each side with a dark vent on its upper front, the
# silicone ear tip on the inner side so the two tips nearly meet in the middle,
# and a thin stem going down into the well. Heads and tips are metaballs, so
# every join is smooth; they are separate objects so each keeps its finish.
HEAD_X, HEAD_Z = 0.92, SEAM + 0.13     # centre of the right head
TIP_X, TIP_Z = 0.30, SEAM + 0.12       # centre of the right ear tip
MB_UNIT = 0.237                        # half extent of a size-1, radius-0.4 element


def metaballs(name, elements, mat):
    data = bpy.data.metaballs.new(name)
    data.resolution = 0.016
    data.render_resolution = 0.010
    data.threshold = 0.6
    for kind, co, half, rotation in elements:
        e = data.elements.new(type=kind)
        e.co = co
        e.radius = 0.4
        e.stiffness = 2.2
        if kind == 'CAPSULE':
            e.radius, e.size_x = half
        elif kind == 'CUBE':
            # A soft block: the box plus about 0.18 of rounding on each side.
            e.radius = 0.3
            e.size_x, e.size_y, e.size_z = (max(0.01, h - 0.179) for h in half)
        else:
            e.size_x, e.size_y, e.size_z = (h / MB_UNIT for h in half)
        e.rotation = rotation
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    activate(obj)
    bpy.ops.object.convert(target='MESH')
    mesh = next(o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith(name))
    mesh.data.materials.clear()
    mesh.data.materials.append(mat)
    activate(mesh)
    bpy.ops.object.shade_smooth()
    return mesh


upright = Matrix.Rotation(math.radians(90), 4, 'Y').to_quaternion()
level = Matrix.Identity(4).to_quaternion()
head_parts, tip_parts = [], []
for side in (-1, 1):
    head_parts += [
        ('ELLIPSOID', (HEAD_X * side, -0.02, HEAD_Z), (0.36, 0.31, 0.33),
         Matrix.Rotation(math.radians(8 * side), 4, 'Y').to_quaternion()),
        # The neck the tip sits on, pulling the head toward the middle.
        ('ELLIPSOID', ((HEAD_X - 0.30) * side, -0.03, HEAD_Z - 0.03), (0.20, 0.22, 0.22), level),
        ('CAPSULE', ((HEAD_X + 0.04) * side, 0.0, HEAD_Z - 0.55), (0.16, 0.28), upright),
    ]
    tip_parts += [
        ('CUBE', (TIP_X * side, -0.04, TIP_Z), (0.20, 0.21, 0.23), level),
    ]
heads = metaballs('Earbud heads', head_parts, bud_mat)
tips_mesh = metaballs('Ear tips', tip_parts, tip_mat)

# A dark vent on the upper front of each head, toward the middle, set flush on
# the surface: found by casting a ray from the head's centre.
grille_mat = material('Vent', linear('#0B0B0A'), 0.9)
grille_mat.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = 0.1
surface = BVHTree.FromObject(heads, bpy.context.evaluated_depsgraph_get())
vents = []
for side in (-1, 1):
    centre = Vector((HEAD_X * side, -0.02, HEAD_Z))
    hit, normal, _, _ = surface.ray_cast(centre, Vector((-0.38 * side, -0.62, 0.72)).normalized())
    mesh = bpy.data.meshes.new(f'Vent {side}')
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=20, radius=1)
    bmesh.ops.scale(bm, vec=(0.095, 0.048, 0.010), verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()
    for f in mesh.polygons:
        f.use_smooth = True
    vent = bpy.data.objects.new(f'Vent {side}', mesh)
    scene.collection.objects.link(vent)
    vent.data.materials.append(grille_mat)
    vent.location = hit + normal * 0.003
    vent.rotation_euler = (normal.to_track_quat('Z', 'Y').to_matrix().to_4x4()
                           @ Matrix.Rotation(math.radians(28 * side), 4, 'Z')).to_euler()
    vents.append(vent)
buds = [heads, tips_mesh] + vents

# Status light: where it sits on the front, under the seam (see paint_led).
light_mesh = bpy.data.meshes.new('Status light')
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=True, radius=0.04, segments=48)
bm.to_mesh(light_mesh)
bm.free()
status = bpy.data.objects.new('Status light', light_mesh)
scene.collection.objects.link(status)
status.rotation_euler = (math.radians(90), 0, 0)
status.location = (0, -D / 2 - 0.0015, SEAM - 0.36)
status.hide_render = True
LED_RADIUS = 0.040


# AgX cannot show Heyra yellow from rendered light: anything bright enough
# drifts to cream. So the light is painted onto the finished PNG instead, at
# the disc's projected position, in exact #FFBC00 with a soft halo.
led_level = 0.0


def set_led(level):
    global led_level
    led_level = level


def paint_led(path, size):
    if led_level <= 0:
        return
    import OpenImageIO as oiio
    inp = oiio.ImageInput.open(str(path))
    img = inp.read_image(0, 0, 0, 4, 'float')
    inp.close()
    centre = status.matrix_world.translation
    p = world_to_camera_view(scene, camera, centre)
    cx, cy = p.x * size, (1 - p.y) * size
    r = LED_RADIUS / ORTHO_SCALE * size
    ys, xs = np.mgrid[0:size, 0:size]
    d = np.hypot(xs + 0.5 - cx, ys + 0.5 - cy)
    disc = np.clip(r + 0.5 - d, 0, 1)
    halo = 0.22 * np.exp(-((d / (r * 2.6)) ** 2))
    yellow = np.array([int(LASER[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    a = np.clip(disc + halo * (1 - disc), 0, 1)[..., None] * led_level
    img[..., :3] = img[..., :3] * (1 - a) + yellow * a
    o = oiio.ImageOutput.create(str(path))
    o.open(str(path), oiio.ImageSpec(size, size, 4, 'uint8'))
    o.write_image(img)
    o.close()


# Everything hangs off one empty, so the quarter turn moves the whole case.
case = bpy.data.objects.new('Case', None)
scene.collection.objects.link(case)
pivot = bpy.data.objects.new('Lid hinge', None)
scene.collection.objects.link(pivot)
pivot.location = HINGE
pivot.parent = case
lid.parent = pivot
lid.matrix_parent_inverse = Matrix.Translation(-HINGE)
for obj in [body, status] + buds:
    obj.parent = case


def set_lid(angle):
    pivot.rotation_euler = (math.radians(-angle), 0, 0)
    bpy.context.view_layer.update()


def bvh(objs):
    verts, polys = [], []
    for o in objs:
        dg = bpy.context.evaluated_depsgraph_get()
        mesh = o.evaluated_get(dg).to_mesh()
        base = len(verts)
        verts.extend(o.matrix_world @ v.co for v in mesh.vertices)
        polys.extend([base + i for i in p.vertices] for p in mesh.polygons)
        o.evaluated_get(dg).to_mesh_clear()
    return BVHTree.FromPolygons(verts, polys)


def overlaps():
    parts = buds
    return len(bvh([lid]).overlap(bvh(parts))) + len(bvh([body]).overlap(bvh(parts)))


# ---------------------------------------------------------------- scene ----
scene.render.engine = 'CYCLES'
device = 'CPU'
try:
    prefs = bpy.context.preferences.addons['cycles'].preferences
    prefs.compute_device_type = 'METAL'
    prefs.get_devices()
    metal = [d for d in prefs.devices if d.type == 'METAL']
    for d in prefs.devices:
        d.use = d.type == 'METAL'
    if metal:
        scene.cycles.device = 'GPU'
        device = 'METAL ' + metal[0].name
except (TypeError, ValueError, KeyError):
    pass
scene.cycles.use_denoising = True
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.film_transparent = True
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.view_settings.exposure = 0.35
world = bpy.data.worlds.new('Studio')
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes['Background']
# A dim warm room: the gloss reflects dark at grazing angles, so the strip
# lights read as crisp highlight bands, like a product shot.
background.inputs['Color'].default_value = (0.035, 0.032, 0.03, 1)
background.inputs['Strength'].default_value = 1.0


def aim(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat('-Z', 'Y').to_euler()


def softbox(name, location, power, width, height, color=(1, 1, 1)):
    light = bpy.data.lights.new(name, 'AREA')
    light.energy = power
    light.color = color
    light.shape = 'RECTANGLE'
    light.size, light.size_y = width, height
    obj = bpy.data.objects.new(name, light)
    scene.collection.objects.link(obj)
    obj.location = location
    aim(obj, TARGET)


# A big soft key from the upper left, a gentle fill, thin strips for the gloss
# to reflect, a top light that lifts the rim and the well, and a warm rim.
softbox('Key', (-4.5, -6, 5.5), 1500, 4, 4, (1.0, 0.98, 0.95))
softbox('Fill', (5.5, -6, 0.5), 420, 4.5, 4.5, (0.95, 0.97, 1.0))
softbox('Left strip', (-6, -1.8, 0), 600, 0.4, 7)
softbox('Right strip', (6, -1.8, 0), 600, 0.4, 7)
softbox('Top', (0, -1.5, 7), 700, 6, 2.5)
softbox('Front strip', (-2.2, -7, 0.3), 220, 0.5, 6)
softbox('Rim', (0, 6, 3.5), 650, 5, 1.2, (1.0, 0.93, 0.82))

camera = bpy.data.objects.new('Front camera', bpy.data.cameras.new('Front camera'))
scene.collection.objects.link(camera)
camera.data.type = 'ORTHO'
camera.data.ortho_scale = ORTHO_SCALE
camera.data.clip_end = 100
el = math.radians(ELEVATION)
camera.location = TARGET + Vector((0, -math.cos(el), math.sin(el))) * 12
forward = (TARGET - camera.location).normalized()
up = Vector((0, 0, 1))
right = forward.cross(up).normalized()
up = right.cross(forward).normalized()
camera.rotation_euler = Matrix((right, up, -forward)).transposed().to_euler()
scene.camera = camera

# A quarter turn CLOCKWISE as seen by the camera: +90 deg about the viewing
# direction, through TARGET. Image up maps onto image right, so the lid edge
# ends up on the right.
SPIN = Matrix.Translation(TARGET) @ Matrix.Rotation(math.radians(90), 4, forward) @ Matrix.Translation(-TARGET)
assert (SPIN.to_3x3() @ up - right).length < 1e-6


def set_spin(on):
    case.matrix_world = SPIN if on else Matrix.Identity(4)
    bpy.context.view_layer.update()


def silhouette(path):
    image = bpy.data.images.load(str(path), check_existing=False)
    width, height = image.size
    pixels = np.empty(width * height * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    ys, xs = np.nonzero(pixels.reshape(height, width, 4)[:, :, 3] > 0.05)
    cx = (xs.min() + xs.max() + 1) / (2 * width)
    cy = (ys.min() + ys.max() + 1) / (2 * height)
    radius = np.sqrt(((xs + 0.5) / width - cx) ** 2 + ((ys + 0.5) / height - cy) ** 2).max()
    return {'x': float(cx), 'y': float(cy), 'radius': float(radius)}


def render(path, size, samples):
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.cycles.samples = samples
    scene.render.filepath = str(path)
    start = time.time()
    bpy.ops.render.render(write_still=True)
    return time.time() - start


def camera_info():
    return {
        'type': 'orthographic',
        'location': [round(v, 6) for v in camera.location],
        'target': [round(v, 6) for v in TARGET],
        'up': [round(v, 6) for v in up],
        'elevationDegrees': ELEVATION,
        'orthoScale': ORTHO_SCALE,
        'note': 'Shared by every output; the case is 3.10 units wide.',
    }


def write_still(name, view, lid_angle, led, spun, size, samples):
    set_spin(False)
    set_lid(lid_angle)
    hits = overlaps()
    set_spin(spun)
    set_led(led)
    path = out / f'{name}.png'
    seconds = render(path, size, samples)
    paint_led(path, size)
    print(f'Rendered {path} in {seconds:.1f}s, silhouette {silhouette(path)}, overlaps {hits}')
    set_spin(False)


if 'open' in only:
    write_still('case-open', 'lid open, status light off', LID_OPEN, 0.0, False, STILL_SIZE, STILL_SAMPLES)
if 'closed' in only:
    write_still('case-closed', 'lid closed, status light on', 0.0, 1.0, False, STILL_SIZE, STILL_SAMPLES)
if 'pointer' in only:
    write_still('case-pointer', 'closed, turned 90 deg clockwise', 0.0, 1.0, True, STILL_SIZE, STILL_SAMPLES)

if 'lid' in only:
    frames = []
    for k in range(FRAMES):
        t = k / (FRAMES - 1)
        angle = LID_OPEN * (1 + math.cos(math.pi * t)) / 2     # ease in-out
        led = {FRAMES - 2: 0.5, FRAMES - 1: 1.0}.get(k, 0.0)
        set_spin(False)
        set_lid(angle)
        set_led(led)
        hits = overlaps()
        path = out / 'lid' / f'lid-{k:02d}.png'
        seconds = render(path, FRAME_SIZE, FRAME_SAMPLES)
        paint_led(path, FRAME_SIZE)
        frames.append({'file': path.name, 'lidAngleDegrees': round(angle, 3), 'statusLightLevel': led,
                       'silhouette': silhouette(path), 'lidEarbudOverlaps': hits})
        print(f'Rendered {path} lid {angle:.1f} deg in {seconds:.1f}s, overlaps {hits}')
    (out / 'lid' / 'lid.json').write_text(json.dumps({
        'source': 'Scripts/render-case-art.py (the model is built by the script)',
        'view': 'front, landscape, lid easing (cosine in-out) from open (00) to closed (11); '
                'status light fades in over the last two frames',
        'camera': camera_info(), 'statusLightColor': LASER,
        'size': [FRAME_SIZE, FRAME_SIZE], 'samples': FRAME_SAMPLES, 'frames': frames,
        'renderer': bpy.app.version_string,
    }, indent=2) + '\n')

# --------------------------------------------------------------- review ----
if 'review' in only:
    import OpenImageIO as oiio

    def read(path):
        inp = oiio.ImageInput.open(str(path))
        pixels = inp.read_image(0, 0, 0, 4, 'uint8')
        inp.close()
        return pixels.astype(np.float32) / 255

    def write(path, rgb):
        rgb = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
        o = oiio.ImageOutput.create(str(path))
        o.open(str(path), oiio.ImageSpec(rgb.shape[1], rgb.shape[0], 3, 'uint8'))
        o.write_image(rgb)
        o.close()

    def over(rgba, hex_color):
        bg = np.array([int(hex_color[i:i + 2], 16) / 255 for i in (1, 3, 5)], dtype=np.float32)
        a = rgba[:, :, 3:4]
        return rgba[:, :, :3] * a + bg * (1 - a)

    stages = ('#F6F4F0', '#2A2A2D')
    for name in ('case-open', 'case-closed', 'case-pointer'):
        if (out / f'{name}.png').exists():
            img = read(out / f'{name}.png')
            write(out / 'review' / f'{name}-stages.png', np.hstack([over(img, s) for s in stages]))
    lid_files = sorted((out / 'lid').glob('lid-*.png'))
    if lid_files:
        rows = []
        for s in stages:
            tiles = []
            for f in lid_files:
                rgb = over(read(f), s)
                h, w = rgb.shape[:2]
                tiles.append(rgb[:h // 2 * 2, :w // 2 * 2].reshape(h // 2, 2, w // 2, 2, 3).mean((1, 3)))
            rows.append(np.hstack(tiles))
        write(out / 'review' / 'lid-strip.png', np.vstack(rows))
    print('Wrote review composites to', out / 'review')
