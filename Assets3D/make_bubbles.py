"""
make_bubbles.py - builds the 3D Bubbles fish for AquaKind in Blender (4.2+ / 5.x).

How to run
    In Blender: Scripting tab > Open > make_bubbles.py > Run Script.
    Headless:   Blender -b --factory-startup --python make_bubbles.py

What it makes (all names match docs/3d-bubbles brief)
    Fish_Body, Fish_Tail, Fish_FinTop, Fish_FinBottom, Fish_FinSide   skin parts (FishSkin material)
    Fish_EyeL, Fish_EyeR, Fish_PupilL, Fish_PupilR, Fish_Mouth        plain-material parts
    Fish_Rig      armature that drives everything
    Swim          looping action: tail wag, body sway, fin flap,
                  mouth "o" gulps, eyes look around and blink once
    Happy         quick tail flutter (stored on the rig, not active)

And it writes, next to this script:
    skin.png       placeholder skin = the outline test texture (1080 x 920)
    Bubbles.blend  the source file
    Bubbles.usdz   the export for RealityKit / Quick Look

Coordinates
    The SVG point (x, y) becomes the Blender point (x mm, 0, -y mm).
    +X = towards the mouth, +Z = up, Y = thickness, painted side faces -Y (Front view).
    Blender units are metres, so the fish really is 0.27 m long in USD/RealityKit.
    The scene only *displays* millimetres; unit scale stays 1.0 so the brief's
    UV formula (metres x 1000) is exact.
"""

import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector


# ---------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------

MM = 0.001                       # 1 SVG unit = 1 mm = 0.001 m
BOX_X, BOX_Y, BOX_W, BOX_H = -165, -120, 270, 230   # SVG drawing box = UV square
SKIN_PX = (1080, 920)            # size of the test / placeholder skin image

BODY_RX, BODY_RY = 95, 70        # body ellipse (SVG units)
BODY_HALF_THICK = 35             # body is ~70 mm thick in the middle
BODY_SEGMENTS, BODY_RINGS = 36, 11

EYE_C, EYE_R = (45, -18), 21     # SVG eye circle
MOUTH_C, MOUTH_RX, MOUTH_RY = (68, 30), 7, 8

FPS = 30
BEAT = 36                        # one tail beat = 1.2 s
SWIM_FRAMES = BEAT * 4           # 4.8 s loop, long enough for a look-around and a blink
HAPPY_FRAMES = 18                # 0.6 s

EXPORT_USDZ = True


def out_dir():
    """Folder of this script, or the home folder if run from an unsaved text block."""
    path = globals().get("__file__", "")
    if path and os.path.isfile(path):
        return os.path.dirname(os.path.abspath(path))
    return os.path.expanduser("~")


# ---------------------------------------------------------------------------
# SVG outlines (the same paths the app draws, FishDrawings.swift)
# ---------------------------------------------------------------------------

def cubic(p0, p1, p2, p3, n):
    pts = []
    for i in range(n):
        t = i / n
        a, b, c, d = (1 - t) ** 3, 3 * (1 - t) ** 2 * t, 3 * (1 - t) * t ** 2, t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0],
                    a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts


def quad(p0, p1, p2, n):
    pts = []
    for i in range(n):
        t = i / n
        a, b, c = (1 - t) ** 2, 2 * (1 - t) * t, t ** 2
        pts.append((a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]))
    return pts


def line(p0, p1, n):
    return [(p0[0] + (p1[0] - p0[0]) * i / n, p0[1] + (p1[1] - p0[1]) * i / n) for i in range(n)]


# Each outline is a closed list of SVG points (last point is not repeated).
TAIL = (cubic((-80, 0), (-110, -20), (-140, -62), (-160, -58), 14)
        + cubic((-160, -58), (-150, -20), (-150, 20), (-160, 58), 12)
        + cubic((-160, 58), (-140, 62), (-110, 20), (-80, 0), 14))
FIN_TOP = cubic((-44, -58), (-24, -118), (30, -112), (46, -60), 18) + line((46, -60), (-44, -58), 6)
FIN_BOTTOM = quad((-14, 60), (6, 104), (40, 62), 14) + line((40, 62), (-14, 60), 4)
FIN_SIDE = cubic((6, 18), (-14, 22), (-32, 36), (-40, 50), 10) + cubic((-40, 50), (-18, 52), (0, 42), (6, 18), 10)


def svg_to_xz(p):
    """SVG (x, y) -> Blender (x, z) in metres."""
    return p[0] * MM, -p[1] * MM


# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------

def smoothstep(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def body_surface_y(x_mm, z_mm):
    """Half-thickness of the body (mm) at an X/Z point; 0 outside the ellipse."""
    k = 1 - (x_mm / BODY_RX) ** 2 - (z_mm / BODY_RY) ** 2
    return BODY_HALF_THICK * math.sqrt(k) if k > 0 else 0.0


def srgb(hex_code):
    """'#0B3954' -> linear RGBA for Principled BSDF."""
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    h = hex_code.lstrip("#")
    return (lin(int(h[0:2], 16)), lin(int(h[2:4], 16)), lin(int(h[4:6], 16)), 1.0)


def new_object(name, bm):
    """Turn a bmesh into a smooth-shaded object linked to the scene."""
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def set_fish_uvs(obj):
    """The brief's UV rule: front-view projection onto the 270 x 230 drawing box."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            co = obj.matrix_world @ loop.vert.co
            x_mm, z_mm = co.x * 1000, co.z * 1000
            loop[uv].uv = ((x_mm - BOX_X) / BOX_W, (z_mm + (BOX_Y + BOX_H)) / BOX_H)
    bm.to_mesh(me)
    bm.free()


# ---------------------------------------------------------------------------
# Meshes
# ---------------------------------------------------------------------------

def make_body():
    """Egg-like volume whose front-view silhouette is exactly the body ellipse."""
    bm = bmesh.new()
    rings = []
    for side in (-1, 1):                           # -1 = painted front, +1 = back
        centre = bm.verts.new((0, side * BODY_HALF_THICK * MM, 0))
        ring_list = [[centre]]
        for i in range(1, BODY_RINGS + 1):
            r = math.sin(0.5 * math.pi * i / BODY_RINGS)   # rings bunch up near the rim
            if i == BODY_RINGS and side == 1:
                ring_list.append(rings[0][-1])             # share the rim with the front
                continue
            ring = []
            for j in range(BODY_SEGMENTS):
                a = 2 * math.pi * j / BODY_SEGMENTS
                x, z = BODY_RX * r * math.cos(a), BODY_RY * r * math.sin(a)
                y = side * BODY_HALF_THICK * math.sqrt(max(0.0, 1 - r * r))
                ring.append(bm.verts.new((x * MM, y * MM, z * MM)))
            ring_list.append(ring)
        rings.append(ring_list)

    for ring_list in rings:
        n = BODY_SEGMENTS
        for j in range(n):
            bm.faces.new((ring_list[0][0], ring_list[1][j], ring_list[1][(j + 1) % n]))
        for i in range(1, BODY_RINGS):
            a, b = ring_list[i], ring_list[i + 1]
            for j in range(n):
                bm.faces.new((a[j], b[j], b[(j + 1) % n], a[(j + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_object("Fish_Body", bm)


def make_flat_part(name, outlines, half_thickness, centre_y=lambda x, z: 0.0, side=1):
    """A thin slab whose front-view silhouette is exactly the outline.

    outlines        list of SVG outlines (several = several islands, e.g. two side fins)
    half_thickness  f(x_mm, z_mm) -> mm
    centre_y        f(x_mm, z_mm) -> mm, the slab's mid-plane (0 = fish centre plane)
    side            per outline: +1/-1 multiplier for centre_y (mirroring)
    """
    bm = bmesh.new()
    sides = side if isinstance(side, (list, tuple)) else [side] * len(outlines)
    for outline, s in zip(outlines, sides):
        # 1. a flat, finely triangulated sheet in the X/Z plane
        sheet = bmesh.new()
        verts = []
        for p in outline:
            x, z = svg_to_xz(p)
            verts.append(sheet.verts.new((x, 0.0, z)))
        face = sheet.faces.new(verts)
        bmesh.ops.triangulate(sheet, faces=[face])
        bmesh.ops.subdivide_edges(sheet, edges=sheet.edges[:], cuts=2, use_grid_fill=True)
        bmesh.ops.triangulate(sheet, faces=sheet.faces[:])

        # 2. copy it into the main bmesh as a closed slab (front, back, rim walls)
        boundary = [e for e in sheet.edges if e.is_boundary]
        front, back = {}, {}
        for v in sheet.verts:
            x_mm, z_mm = v.co.x / MM, v.co.z / MM
            yc, ht = s * centre_y(x_mm, z_mm), half_thickness(x_mm, z_mm)
            front[v] = bm.verts.new((v.co.x, (yc - ht) * MM, v.co.z))
            back[v] = bm.verts.new((v.co.x, (yc + ht) * MM, v.co.z))
        for f in sheet.faces:
            bm.faces.new([front[v] for v in f.verts])
            bm.faces.new([back[v] for v in reversed(f.verts)])
        for e in boundary:
            loop = e.link_loops[0]
            a, b = loop.vert, loop.link_loop_next.vert
            bm.faces.new((front[b], front[a], back[a], back[b]))
        sheet.free()

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_object(name, bm)


def make_ellipsoid(bm, centre, radii, segments=16, rings=10):
    """Add an ellipsoid (radii in mm) to an existing bmesh."""
    geom = bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=1.0)
    m = Matrix.Translation(Vector(centre) * MM) @ Matrix.Diagonal((*(Vector(radii) * MM), 1.0))
    bmesh.ops.transform(bm, matrix=m, verts=geom["verts"])


def eye_layout(side):
    """Where an eye sits: centre (mm) and dome depth for side -1 (front) / +1 (back)."""
    ex, ez = EYE_C[0], -EYE_C[1]
    surface = body_surface_y(ex, ez)
    centre = Vector((ex, side * (surface - 4.0), ez))
    return centre, 9.5                               # eye dome sticks out ~5.5 mm


def pupil_rest(side, dx=5.0, dz=3.0):
    """Pupil centre on the eye dome, looking a little forward and up (like the 2D art)."""
    c, depth = eye_layout(side)
    k = max(0.0, 1 - (dx * dx + dz * dz) / EYE_R ** 2)
    return Vector((c.x + dx, c.y + side * (depth * math.sqrt(k) - 1.0), c.z + dz))


def make_eye(side):
    bm = bmesh.new()
    c, depth = eye_layout(side)
    make_ellipsoid(bm, c, (EYE_R, depth, EYE_R), 16, 10)
    return new_object("Fish_EyeL" if side > 0 else "Fish_EyeR", bm)


def make_pupil(side):
    bm = bmesh.new()
    p = pupil_rest(side)
    make_ellipsoid(bm, p, (10, 2.5, 10), 16, 8)
    sparkle_start = len(bm.faces)
    make_ellipsoid(bm, p + Vector((4, side * 2.0, 4)), (3, 1.2, 3), 8, 6)
    me = bpy.data.meshes.new("Fish_PupilL" if side > 0 else "Fish_PupilR")
    bm.to_mesh(me)
    for poly in me.polygons:
        poly.material_index = 1 if poly.index >= sparkle_start else 0
    bm.free()
    me.shade_smooth()
    obj = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def make_mouth():
    """Small dark "o" on both sides, sitting on the body surface."""
    bm = bmesh.new()
    mx, mz = MOUTH_C[0], -MOUTH_C[1]
    surface = body_surface_y(mx, mz)
    for side in (-1, 1):
        make_ellipsoid(bm, (mx, side * (surface - 1.0), mz), (MOUTH_RX - 0.6, 2.5, MOUTH_RY - 0.6), 14, 8)
    return new_object("Fish_Mouth", bm)


# ---------------------------------------------------------------------------
# Skin texture (placeholder = the outline test texture)
# ---------------------------------------------------------------------------

def inside_polygon(px, py, poly):
    """Even-odd point-in-polygon test for many points at once (numpy)."""
    inside = np.zeros(px.shape, dtype=bool)
    xs, ys = np.array([p[0] for p in poly]), np.array([p[1] for p in poly])
    xj, yj = np.roll(xs, 1), np.roll(ys, 1)
    for x0, y0, x1, y1 in zip(xs, ys, xj, yj):
        cross = ((y0 > py) != (y1 > py)) & (px < (x1 - x0) * (py - y0) / (y1 - y0 + 1e-12) + x0)
        inside ^= cross
    return inside


def make_skin_image(path):
    w, h = SKIN_PX
    jj, ii = np.mgrid[0:h, 0:w]                       # Blender rows go bottom -> top
    sx = BOX_X + (ii + 0.5) / w * BOX_W
    sy = (BOX_Y + BOX_H) - (jj + 0.5) / h * BOX_H     # SVG y (down)
    img = np.ones((h, w, 4), dtype=np.float32)

    def fill(mask, rgb):
        img[mask, :3] = rgb

    yellow, orange, fin = (1.0, 0.79, 0.24), (1.0, 0.45, 0.2), (1.0, 0.68, 0.2)
    ink = (0.043, 0.224, 0.329)
    body_mask = (sx / BODY_RX) ** 2 + (sy / BODY_RY) ** 2 <= 1
    fill(inside_polygon(sx, sy, TAIL), orange)
    fill(inside_polygon(sx, sy, FIN_TOP), fin)
    fill(inside_polygon(sx, sy, FIN_BOTTOM), fin)
    fill(body_mask, yellow)
    fill(inside_polygon(sx, sy, FIN_SIDE), fin)

    # outlines, stamped along each path (stroke width 2 SVG units)
    px_per_unit = w / BOX_W
    rad = max(1, int(round(px_per_unit)))
    ellipse = [(BODY_RX * math.cos(a), BODY_RY * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 400)]
    eye = [(EYE_C[0] + EYE_R * math.cos(a), EYE_C[1] + EYE_R * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 120)]
    mouth = [(MOUTH_C[0] + MOUTH_RX * math.cos(a), MOUTH_C[1] + MOUTH_RY * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 60)]
    for outline in (TAIL, FIN_TOP, FIN_BOTTOM, ellipse, FIN_SIDE, eye, mouth):
        pts = outline + [outline[0]]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            steps = max(1, int(math.hypot(x1 - x0, y1 - y0) * px_per_unit))
            for t in np.linspace(0, 1, steps + 1):
                cx = int((x0 + (x1 - x0) * t - BOX_X) * px_per_unit)
                cy = int(((BOX_Y + BOX_H) - (y0 + (y1 - y0) * t)) * px_per_unit)
                img[max(0, cy - rad):cy + rad + 1, max(0, cx - rad):cx + rad + 1, :3] = ink

    name = "skin.png"
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    image = bpy.data.images.new(name, w, h, alpha=True)
    image.pixels.foreach_set(img.ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    return image


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

def principled(name, color=None, roughness=0.5, image=None):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    if color:
        bsdf.inputs["Base Color"].default_value = color
    if image:
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = image
        tex.location = (-350, 250)
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


# ---------------------------------------------------------------------------
# Rig
# ---------------------------------------------------------------------------

def make_rig():
    arm = bpy.data.armatures.new("Fish_Rig")
    rig = bpy.data.objects.new("Fish_Rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def bone(name, head, tail, parent=None, connect=False):
        b = arm.edit_bones.new(name)
        b.head, b.tail = Vector(head) * MM, Vector(tail) * MM
        b.roll = 0
        if parent:
            b.parent = arm.edit_bones[parent]
            b.use_connect = connect
        return b

    bone("root", (0, 0, 0), (0, 0, 30))
    bone("body", (0, 0, 0), (-80, 0, 0), "root")
    bone("tail_1", (-80, 0, 0), (-130, 0, 0), "body", True)
    bone("tail_2", (-130, 0, 0), (-160, 0, 0), "tail_1", True)
    for side, sfx in ((1, "L"), (-1, "R")):
        fx, fz = 6, -18
        fy = side * body_surface_y(fx, fz)
        bone(f"fin_side.{sfx}", (fx, fy, fz), (-40, side * body_surface_y(-40, -50), -50), "body")
        c, _ = eye_layout(side)
        bone(f"eye.{sfx}", c, c + Vector((0, side * 15, 0)), "body")
        p = pupil_rest(side)
        bone(f"pupil.{sfx}", p, p + Vector((0, side * 10, 0)), f"eye.{sfx}")
    bone("mouth", (MOUTH_C[0], 0, -MOUTH_C[1]), (MOUTH_C[0], 0, -MOUTH_C[1] + 15), "body")

    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def skin_to_rig(obj, rig, weight_fn):
    """Parent obj to the rig with an Armature modifier. weight_fn(co_mm) -> {bone: weight}."""
    obj.parent = rig
    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = rig
    groups = {}
    for v in obj.data.vertices:
        for bone_name, wgt in weight_fn(v.co / MM).items():
            if wgt <= 0:
                continue
            if bone_name not in groups:
                groups[bone_name] = obj.vertex_groups.new(name=bone_name)
            groups[bone_name].add([v.index], wgt, "REPLACE")


def tail_weights(co):
    w2 = smoothstep(-112, -138, co.x)
    return {"tail_1": 1 - w2, "tail_2": w2}


# --- pose helpers: describe motion in world axes, convert to each bone's own axes

def rest_rot(rig, name):
    return rig.data.bones[name].matrix_local.to_3x3()


def set_rot(rig, name, axis_world, degrees):
    pb = rig.pose.bones[name]
    pb.rotation_mode = "QUATERNION"
    axis = (rest_rot(rig, name).inverted() @ Vector(axis_world)).normalized()
    pb.rotation_quaternion = Quaternion(axis, math.radians(degrees))


def set_loc(rig, name, delta_world_mm):
    pb = rig.pose.bones[name]
    pb.location = rest_rot(rig, name).inverted() @ (Vector(delta_world_mm) * MM)


def set_scale(rig, name, world_scale):
    """world_scale = (sx, sy, sz) along world X/Y/Z, mapped onto the bone's local axes."""
    pb = rig.pose.bones[name]
    m = rest_rot(rig, name)
    local = [1.0, 1.0, 1.0]
    for i in range(3):
        col = m.col[i]                                    # bone local axis i in world
        world_axis = max(range(3), key=lambda k: abs(col[k]))
        local[i] = world_scale[world_axis]
    pb.scale = local


def key(rig, frame, channels):
    for name, path in channels:
        rig.pose.bones[name].keyframe_insert(path, frame=frame)


def reset_pose(rig):
    for pb in rig.pose.bones:
        pb.rotation_mode = "QUATERNION"
        pb.location = (0, 0, 0)
        pb.rotation_quaternion = (1, 0, 0, 0)
        pb.scale = (1, 1, 1)


def ease(a, b, t):
    t = 0.5 - 0.5 * math.cos(math.pi * min(1.0, max(0.0, t)))
    return a + (b - a) * t


# pupil look-around: (frame, dx, dz) targets in mm, relative to rest; held between
LOOKS = [(0, 0, 0), (24, 0, 0), (32, 4, 3), (58, 4, 3), (66, -4, -2), (96, -4, -2),
         (104, 1, -4), (124, 1, -4), (134, 0, 0), (SWIM_FRAMES, 0, 0)]
BLINK_AT, BLINK_LEN = 78, 8


def pupil_offset(frame):
    for (f0, x0, z0), (f1, x1, z1) in zip(LOOKS, LOOKS[1:]):
        if f0 <= frame <= f1:
            t = (frame - f0) / max(1, f1 - f0)
            return ease(x0, x1, t), ease(z0, z1, t)
    return 0.0, 0.0


def pupil_delta(side, dx, dz):
    """World offset that keeps the pupil sitting on the curved eye dome."""
    rest = pupil_rest(side)
    moved = pupil_rest(side, 5.0 + dx, 3.0 + dz)
    return moved - rest


def make_swim(rig):
    reset_pose(rig)
    Z = (0, 0, 1)
    for f in range(SWIM_FRAMES + 1):
        ph = 2 * math.pi * f / BEAT
        set_rot(rig, "body", Z, 3 * math.sin(ph + math.pi))
        set_rot(rig, "tail_1", Z, 8 * math.sin(ph))
        set_rot(rig, "tail_2", Z, 12 * math.sin(ph - 0.9))
        flap = 7 * (1 - math.cos(2 * ph))                   # 0..14 deg, always outward
        set_rot(rig, "fin_side.L", Z, -flap)
        set_rot(rig, "fin_side.R", Z, flap)

        gulp = 0.75 + 0.27 * math.cos(ph)                   # mouth "o" opens and closes once a beat
        set_scale(rig, "mouth", (gulp, 1.0, 0.9 * gulp + 0.1))

        b = (f - BLINK_AT) / BLINK_LEN                      # quick blink
        lid = 1 - 0.92 * math.sin(math.pi * b) if 0 <= b <= 1 else 1.0
        dx, dz = pupil_offset(f)
        for side, sfx in ((1, "L"), (-1, "R")):
            set_scale(rig, f"eye.{sfx}", (1.0, 1.0, lid))
            set_loc(rig, f"pupil.{sfx}", pupil_delta(side, dx, dz))

        key(rig, f + 1, [("body", "rotation_quaternion"), ("tail_1", "rotation_quaternion"),
                         ("tail_2", "rotation_quaternion"), ("fin_side.L", "rotation_quaternion"),
                         ("fin_side.R", "rotation_quaternion"), ("mouth", "scale"),
                         ("eye.L", "scale"), ("eye.R", "scale"),
                         ("pupil.L", "location"), ("pupil.R", "location")])
    action = rig.animation_data.action
    action.name = "Swim"
    return action


def make_happy(rig):
    reset_pose(rig)
    rig.animation_data.action = None
    Z = (0, 0, 1)
    for f in range(HAPPY_FRAMES + 1):
        ph = 2 * math.pi * f / (HAPPY_FRAMES / 3)          # three fast flutters
        env = math.sin(math.pi * f / HAPPY_FRAMES)
        set_rot(rig, "tail_1", Z, 14 * env * math.sin(ph))
        set_rot(rig, "tail_2", Z, 20 * env * math.sin(ph - 0.9))
        key(rig, f + 1, [("tail_1", "rotation_quaternion"), ("tail_2", "rotation_quaternion")])
    action = rig.animation_data.action
    action.name = "Happy"
    action.use_fake_user = True
    return action


def use_action(rig, action):
    rig.animation_data.action = action
    ad = rig.animation_data
    if hasattr(ad, "action_slot") and action.slots and ad.action_slot is None:
        ad.action_slot = action.slots[0]


# ---------------------------------------------------------------------------
# Build everything
# ---------------------------------------------------------------------------

FISH_NAMES = ["Fish_Body", "Fish_Tail", "Fish_FinTop", "Fish_FinBottom", "Fish_FinSide",
              "Fish_EyeL", "Fish_EyeR", "Fish_PupilL", "Fish_PupilR", "Fish_Mouth", "Fish_Rig"]


def clear_old():
    """Remove a fish from an earlier run (only our own objects)."""
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")
    for name in FISH_NAMES:
        obj = bpy.data.objects.get(name)
        if obj:
            bpy.data.objects.remove(obj, do_unlink=True)
    for action_name in ("Swim", "Happy"):
        act = bpy.data.actions.get(action_name)
        if act:
            bpy.data.actions.remove(act)


def setup_scene():
    sc = bpy.context.scene
    sc.unit_settings.system = "METRIC"
    sc.unit_settings.scale_length = 1.0
    sc.unit_settings.length_unit = "MILLIMETERS"
    sc.render.fps = FPS
    sc.frame_start, sc.frame_end = 1, SWIM_FRAMES
    # zoom the viewport clip range for a 0.27 m model
    for area in getattr(bpy.context.screen, "areas", []):
        if area.type == "VIEW_3D":
            area.spaces.active.clip_start = 0.001


def build():
    folder = out_dir()
    clear_old()
    setup_scene()

    # --- meshes
    body = make_body()
    tail = make_flat_part("Fish_Tail", [TAIL], lambda x, z: 1.5 + 1.0 * smoothstep(-160, -85, x))
    fin_top = make_flat_part("Fish_FinTop", [FIN_TOP], lambda x, z: 1.5)
    fin_bottom = make_flat_part("Fish_FinBottom", [FIN_BOTTOM], lambda x, z: 1.5)
    fin_side = make_flat_part(
        "Fish_FinSide", [FIN_SIDE, FIN_SIDE], lambda x, z: 1.0,
        centre_y=lambda x, z: body_surface_y(x, z) + 1.6, side=[-1, 1])
    eyes = [make_eye(1), make_eye(-1)]
    pupils = [make_pupil(1), make_pupil(-1)]
    mouth = make_mouth()

    skin_parts = [body, tail, fin_top, fin_bottom, fin_side]
    for obj in skin_parts:
        set_fish_uvs(obj)

    # --- materials
    skin_img = make_skin_image(os.path.join(folder, "skin.png"))
    fish_skin = principled("FishSkin", roughness=0.5, image=skin_img)
    eye_white = principled("EyeWhite", srgb("#FFFFFF"), 0.3)
    eye_pupil = principled("EyePupil", srgb("#0B3954"), 0.3)
    mouth_mat = principled("Mouth", srgb("#0B3954"), 0.5)
    for obj in skin_parts:
        obj.data.materials.append(fish_skin)
    for obj in eyes:
        obj.data.materials.append(eye_white)
    for obj in pupils:
        obj.data.materials.append(eye_pupil)
        obj.data.materials.append(eye_white)            # the little sparkle
    mouth.data.materials.append(mouth_mat)

    # --- rig and skinning
    rig = make_rig()
    skin_to_rig(body, rig, lambda c: {"body": 1.0})
    skin_to_rig(fin_top, rig, lambda c: {"body": 1.0})
    skin_to_rig(fin_bottom, rig, lambda c: {"body": 1.0})
    skin_to_rig(tail, rig, tail_weights)
    skin_to_rig(fin_side, rig, lambda c: {"fin_side.L" if c.y > 0 else "fin_side.R": 1.0})
    skin_to_rig(eyes[0], rig, lambda c: {"eye.L": 1.0})
    skin_to_rig(eyes[1], rig, lambda c: {"eye.R": 1.0})
    skin_to_rig(pupils[0], rig, lambda c: {"pupil.L": 1.0})
    skin_to_rig(pupils[1], rig, lambda c: {"pupil.R": 1.0})
    skin_to_rig(mouth, rig, lambda c: {"mouth": 1.0})

    # --- animation
    swim = make_swim(rig)
    make_happy(rig)
    use_action(rig, swim)
    reset_pose(rig)
    bpy.context.scene.frame_set(1)

    tris = 0
    for obj in skin_parts + eyes + pupils + [mouth]:
        obj.data.calc_loop_triangles()
        tris += len(obj.data.loop_triangles)
    print(f"Bubbles built: {tris} triangles, Swim = {SWIM_FRAMES} frames at {FPS} fps")

    # --- save and export
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(folder, "Bubbles.blend"))
    if EXPORT_USDZ:
        export_usdz(os.path.join(folder, "Bubbles.usdz"), skin_parts + eyes + pupils + [mouth, rig])
    return rig


def export_usdz(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[-1]
    wanted = dict(
        filepath=path, selected_objects_only=True, export_animation=True,
        export_uvmaps=True, export_normals=True, export_materials=True,
        generate_preview_surface=True, export_armatures=True,
        convert_orientation=True, export_global_forward_selection="NEGATIVE_Z",
        export_global_up_selection="Y", export_textures_mode="NEW", overwrite_textures=True,
    )
    known = bpy.ops.wm.usd_export.get_rna_type().properties.keys()
    bpy.ops.wm.usd_export(**{k: v for k, v in wanted.items() if k in known})
    print(f"Exported {path}")


build()
