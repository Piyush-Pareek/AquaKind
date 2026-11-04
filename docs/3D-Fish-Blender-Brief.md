# AquaKind: 3D Bubbles brief (Blender → iPad)

**Goal:** a 3D version of Bubbles that wears the child's own painting.
The child colours the 2D fish in Aqua Art. The app turns that painting into an image, and
that image becomes the 3D fish's skin. When the child lets the fish go, the fish they
painted swims in 3D (and later in AR on their table).

This is the same idea as Disney Research's *"Live Texturing of Augmented Reality
Characters from Colored Drawings"* (2015) and the Quiver app. It's worth citing in the pitch.

The one rule that makes it work:
> **The 3D fish's UV map must be exactly the 2D drawing box**, so a colour at point
> (x, y) on the 2D fish lands on the same spot on the 3D fish.

---

## 1. The 2D fish you are matching

Open `docs/bubbles-outline.svg`. It has the exact paths the app draws.

| Thing | Value (SVG units, **y points down**) |
|---|---|
| Drawing box (= UV square) | x **-165 … 105**, y **-120 … 110** (270 × 230) |
| Fish centre (origin) | (0, 0) = centre of the body ellipse |
| Body | ellipse, centre (0, 0), rx 95, ry 70 |
| Tail | tip from x -160, joins body at (-80, 0) |
| Top fin | from (-44, -58) to (46, -60), peaks near y -101 |
| Bottom fin | from (-14, 60) to (40, 62), lowest near y 82 |
| Side (pectoral) fin | (6, 18) to (-40, 50) |
| Eye | circle, centre (45, -18), r 21 |
| Mouth | small "o" at (68, 30) |
| Faces | **right** (+x). Mouth at the right |

Exact path data (also in `AquaKind/Scene/FishDrawings.swift`):

```
tail       M-80 0 C-110 -20 -140 -62 -160 -58 C-150 -20 -150 20 -160 58 C-140 62 -110 20 -80 0 Z
fin-top    M-44 -58 C-24 -118 30 -112 46 -60 Z
fin-bottom M-14 60 Q6 104 40 62 Z
body       ellipse cx 0 cy 0 rx 95 ry 70
fin-side   M6 18 C-14 22 -32 36 -40 50 C-18 52 0 42 6 18 Z
```

## 2. Scale and axes in Blender

- **1 SVG unit = 1 mm.** The fish is about **270 mm long**: a toy-sized fish that looks
  right in AR on a table. Set Scene › Units › Length = Millimeters (unit scale 0.001).
- Model in the **Front view (numpad 1)** so the fish looks *exactly* like the drawing:
  - **+X** = towards the mouth (head on the right)
  - **+Z** = up. Careful: SVG y points down, so **Blender Z = −SVG y**
  - **Y** = thickness. The painted side faces the Front view camera (−Y side)
- **Origin** at the body centre (SVG 0, 0), so the fish rotates and swims around its middle.

So the SVG point (x, y) becomes the Blender point (x mm, 0, −y mm).

## 3. The mesh

Keep it chunky and cartoony, like the 2D art.

| Part | Object name | Shape | Thickness (Y) |
|---|---|---|---|
| Body | `Fish_Body` | Rounded, egg-like volume from the ellipse outline | ~70 mm at the middle, tapering to the edges |
| Tail | `Fish_Tail` | Flat fin from the tail outline | ~4 mm, slightly thicker at the base |
| Top fin | `Fish_FinTop` | Flat fin | ~3 mm |
| Bottom fin | `Fish_FinBottom` | Flat fin | ~3 mm |
| Side fin | `Fish_FinSide` | Thin fin sitting just *on* the body surface on **both** sides (mirror) | ~2 mm |
| Eyes | `Fish_EyeL`, `Fish_EyeR` | Half-spheres on both sides at (45, −18) | — |
| Mouth | `Fish_Mouth` | Small dark oval at (68, 30), both sides | — |

- The **silhouette seen from the Front view must stay inside the SVG outline.** If the
  mesh pokes outside it, that spot gets a transparent or wrong colour.
- About **3,000 to 6,000 triangles** in total. Smooth shading. Apply Subdivision before export.
- The body's thickness is what makes it 3D. Bulge it in Y (sculpt or shrink-wrap), but
  **don't move vertices in X/Z** after setting UVs, or the painting won't line up.
- The tail's front edge tucks *inside* the body (as in 2D, the tail tip at x −80 hides under the body).

## 4. UVs: the important part

Do **not** unwrap by hand. Set every UV **from the vertex position** with this formula
(the Front view projection, but exact):

```
u = (x_mm + 165) / 270
v = (z_mm + 110) / 230        # because z = −SVG y, and the box's bottom is SVG y = 110
```

- **Front and back faces use the same formula.** The back shows the mirror image of the
  painting, which looks natural for a fish.
- Fins, tail and body all share **one UV space and one texture**.
- Eyes and mouth are **not** textured. They get their own plain materials.

Python to set it exactly (run in Blender's Scripting tab on each skin object):

```python
import bpy, bmesh

def set_fish_uvs(obj):
    me = obj.data
    bm = bmesh.new(); bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            co = obj.matrix_world @ loop.vert.co   # world position, in metres
            x_mm, z_mm = co.x * 1000, co.z * 1000
            loop[uv].uv = ((x_mm + 165) / 270, (z_mm + 110) / 230)
    bm.to_mesh(me); bm.free()

for name in ["Fish_Body", "Fish_Tail", "Fish_FinTop", "Fish_FinBottom", "Fish_FinSide"]:
    set_fish_uvs(bpy.data.objects[name])
```

**Check:** put `docs/bubbles-outline.svg`, exported as a 1080 × 920 PNG, on the skin as a
test texture. In the Front view, the drawn lines must sit exactly on the mesh edges.

## 5. Materials

| Material | Used by | Setup |
|---|---|---|
| `FishSkin` | body, tail, all fins | Principled BSDF, Base Color = Image Texture (`skin.png` placeholder, **RGBA**), Roughness 0.5. This is the texture the app swaps for the child's painting |
| `EyeWhite` | eyes | white, roughness 0.3 |
| `EyePupil` | pupils (small dark disc on each eye) | `#0B3954` |
| `Mouth` | mouth | `#0B3954` |

Keep it to "Principled BSDF + one image texture". The USD exporter turns that into
`UsdPreviewSurface`, which RealityKit reads directly.

## 6. Rig and animation

Keep it simple, because the app will do most of the motion in code (swimming paths, turns, the happy flip).

- Armature `Fish_Rig`: `root` (at origin) → `body` → `tail_1` (at x −80) → `tail_2` (at x −130).
  Optional: `fin_side`.
- Weight paint: body to `body`, tail to `tail_1`/`tail_2`, side fins to `fin_side`.
- **One looping action: `Swim`**, 30 fps, about 1.2 s (36 frames). The tail wags ±15°
  (`tail_1` ±8°, `tail_2` ±12°, offset in time), the body sways ±3°, and the side fins flap a little.
- Optional second action: `Happy`, a quick tail flutter (0.6 s).

## 7. Export to the app (USDZ)

File › Export › **Universal Scene Description**, saved as **`Bubbles.usdz`**:
- Selection only (the fish, eyes, mouth and rig)
- ✅ UV Maps ✅ Normals ✅ Materials (USD Preview Surface) ✅ **Armatures** ✅ **Animation**
- ✅ Convert orientation: **Y up**, **−Z forward** (RealityKit's axes)
- Textures: export (copy) so `skin.png` is packed inside the .usdz

Then **double-click `Bubbles.usdz` on the Mac**. Quick Look should show the fish
swimming. Also check it in Apple's **Reality Composer Pro** (comes with Xcode).

## 8. What to hand over

Put these in `AquaKind/Assets3D/` (or send them to me):
1. `Bubbles.blend`: the source file
2. `make_bubbles.py`: if you build it by script, so it can be re-run
3. `Bubbles.usdz`: the export
4. A screenshot of the Front view with the UV test texture lined up

## 9. How the app will use it (my side)

1. Render the child's painting (fills + brush strokes + outlines) into an image of the
   270 × 230 box. The app already stores strokes in exactly this box.
2. Load `Bubbles.usdz` in RealityKit and swap `FishSkin`'s base colour for that image.
3. Play `Swim` on loop, and move and turn the fish in code (it swims to your finger, the
   jump-in scene, and later the AR tank).

## 10. Order of work (suggested)

1. Import the SVG as a reference and set up the axes and units (section 2)
2. Model the body volume, then the flat fins and tail
3. Run the UV script and check with the test texture  ← **don't skip**
4. Eyes, mouth, materials
5. Rig and the `Swim` loop
6. Export the USDZ and check it in Quick Look
