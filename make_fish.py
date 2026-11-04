"""
make_fish.py - builds a simple, low-poly cartoon fish in Blender 4.x.

How to use:
    1. Open Blender and switch to the "Scripting" tab.
    2. Click "Open", choose this file, then press "Run Script" (or Alt+P).
    3. A single object named "Fish" appears at the centre of the scene.

The shape copies the outline of the reference drawing: a big round oval body,
a triangle tail, a dome-shaped fin on top, a small fin underneath, a leaf-shaped
fin on each side, and two bulging eyes. No colours or materials are added.

Directions used in this script:
    +X = the way the fish faces (nose)
    +Z = up
    +Y / -Y = the fish's left / right side
Size: 1 Blender unit is about 100 pixels of the reference drawing,
so the whole fish is about 4.1 units long and 2.9 units tall.
"""

import math
import bpy


# ---------------------------------------------------------------------------
# Settings you can change
# ---------------------------------------------------------------------------

BODY_LENGTH = 3.0      # nose to back of body (X)
BODY_HEIGHT = 2.2      # top to bottom of body (Z)
BODY_WIDTH = 1.4       # side to side (Y); smaller = flatter fish

LOW_POLY_SEGMENTS = 16  # around the body; lower = chunkier, higher = rounder
LOW_POLY_RINGS = 10     # top to bottom of the body

ADD_EYES = True          # little bumps where the eyes are
ADD_BOTTOM_FIN = True    # the small fin under the belly
SMOOTH_SHADING = False   # False = faceted low-poly look, True = smooth


# ---------------------------------------------------------------------------
# Helper functions
# ---------------------------------------------------------------------------

def remove_old_fish():
    """Delete a "Fish" from an earlier run so we don't stack copies."""
    old = bpy.data.objects.get("Fish")
    if old is not None:
        bpy.data.objects.remove(old, do_unlink=True)


def add_sphere(name, location, scale, rotation=(0, 0, 0), segments=12, rings=8):
    """Add a UV sphere, then squash/stretch it with `scale`.

    A sphere with one tiny scale value becomes a flat, rounded disc,
    which is how most of the fins are made.
    """
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segments,
        ring_count=rings,
        radius=1.0,
        location=location,
        rotation=rotation,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    return obj


def add_tapered_cube(name, location, scale, front_taper):
    """Add a cube and pinch its front end (+X side) to make a wedge.

    front_taper = how tall the front end stays compared with the back end
    (1.0 = plain box, 0.2 = narrow point). Used for the triangle tail.
    """
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=location)
    obj = bpy.context.active_object
    obj.name = name

    # The cube's corners sit at -1 or +1 on each axis before scaling.
    # Squeeze the corners on the +X end towards the middle in Z.
    for vertex in obj.data.vertices:
        if vertex.co.x > 0:
            vertex.co.z *= front_taper

    obj.scale = scale
    return obj


# ---------------------------------------------------------------------------
# Fish parts (positions measured from the reference drawing)
# ---------------------------------------------------------------------------

def make_body():
    """Big oval body, a stretched UV sphere."""
    return add_sphere(
        "Body",
        location=(0, 0, 0),
        scale=(BODY_LENGTH / 2, BODY_WIDTH / 2, BODY_HEIGHT / 2),
        segments=LOW_POLY_SEGMENTS,
        rings=LOW_POLY_RINGS,
    )


def make_tail():
    """Triangle tail: thin at the body, tall and flat at the back."""
    return add_tapered_cube(
        "Tail",
        location=(-1.95, 0, 0),      # starts just inside the body, ends at x = -2.55
        scale=(0.6, 0.06, 0.98),     # 1.2 long, 0.12 thick, 1.95 tall at the back
        front_taper=0.18,            # front end pinched where it joins the body
    )


def make_top_fin():
    """Dome-shaped dorsal fin. The lower half hides inside the body."""
    return add_sphere(
        "TopFin",
        location=(0.05, 0, 0.95),
        scale=(0.7, 0.06, 0.6),      # top of the fin reaches z = 1.55
    )


def make_bottom_fin():
    """Small rounded fin under the belly, a little towards the front."""
    return add_sphere(
        "BottomFin",
        location=(0.2, 0, -1.05),
        scale=(0.3, 0.05, 0.26),     # bottom of the fin reaches z = -1.31
    )


def make_side_fins():
    """Two leaf-shaped pectoral fins, tilted so the front tip points up."""
    fins = []
    for side, label in ((1, "Left"), (-1, "Right")):
        fin = add_sphere(
            f"SideFin{label}",
            location=(-0.26, side * 0.6, -0.58),
            scale=(0.45, 0.04, 0.16),
            rotation=(
                0,
                math.radians(-35),          # front tip up, like the drawing
                math.radians(side * -12),   # back tip leans away from the body
            ),
            segments=8,
            rings=6,
        )
        fins.append(fin)
    return fins


def make_eyes():
    """Two half-buried spheres that bulge out of the face."""
    eyes = []
    for side, label in ((1, "Left"), (-1, "Right")):
        eye = add_sphere(
            f"Eye{label}",
            location=(0.73, side * 0.5, 0.25),
            scale=(0.28, 0.16, 0.28),
            segments=10,
            rings=6,
        )
        eyes.append(eye)
    return eyes


# ---------------------------------------------------------------------------
# Put it all together
# ---------------------------------------------------------------------------

def join_parts(parts, name):
    """Join a list of objects into one mesh object called `name`."""
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)

    # The active object is the one the others get merged into.
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()

    fish = bpy.context.active_object
    fish.name = name
    fish.data.name = name

    # Bake the scale/rotation into the mesh so the object itself has
    # scale 1 and rotation 0. Game engines prefer this.
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return fish


def build_fish():
    # Blender's add-object tools need Object Mode.
    if bpy.context.object and bpy.context.object.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    remove_old_fish()

    parts = [make_body(), make_tail(), make_top_fin()]
    parts += make_side_fins()
    if ADD_BOTTOM_FIN:
        parts.append(make_bottom_fin())
    if ADD_EYES:
        parts += make_eyes()

    fish = join_parts(parts, "Fish")

    if SMOOTH_SHADING:
        bpy.ops.object.shade_smooth()
    else:
        bpy.ops.object.shade_flat()

    print(f"Made '{fish.name}' with {len(fish.data.polygons)} faces.")
    return fish


build_fish()
