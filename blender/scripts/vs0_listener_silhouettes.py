"""VS-0: silhouette studies for THE LISTENER (visual plan 3.1, S1-S5).

Builds each pose as a skin-modifier figure (fast, organic, no sculpting) next
to a 1.8 m human for scale, renders flat silhouettes with Workbench, plus a
30 m readability test in fog. These are *design studies*, not game assets.

  blender --background --factory-startup --python blender/scripts/vs0_listener_silhouettes.py -- [out_dir]

Default out_dir: docs/visual/listener/
"""
from __future__ import annotations

import math
import os
import sys

import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv else os.path.join(ROOT, "docs", "visual", "listener")

# A figure = list of (name, parent, (x, y, z), (radius_x, radius_y)).
# Coordinates: metres, Z up, the figure faces -Y.


def human(x=0.0, y=0.0):
    """1.8 m human reference."""
    j = [
        ("pelvis", None, (0, 0, 0.98), (0.15, 0.11)),
        ("chest", "pelvis", (0, 0, 1.36), (0.17, 0.11)),
        ("neck", "chest", (0, 0, 1.56), (0.055, 0.055)),
        ("head", "neck", (0, -0.01, 1.68), (0.095, 0.11)),
        ("crown", "head", (0, 0, 1.8), (0.05, 0.05)),
        ("shL", "chest", (0.2, 0, 1.46), (0.055, 0.055)),
        ("elL", "shL", (0.24, 0.02, 1.18), (0.045, 0.045)),
        ("wrL", "elL", (0.25, -0.02, 0.92), (0.035, 0.03)),
        ("haL", "wrL", (0.25, -0.03, 0.82), (0.03, 0.02)),
        ("shR", "chest", (-0.2, 0, 1.46), (0.055, 0.055)),
        ("elR", "shR", (-0.24, 0.02, 1.18), (0.045, 0.045)),
        ("wrR", "elR", (-0.25, -0.02, 0.92), (0.035, 0.03)),
        ("haR", "wrR", (-0.25, -0.03, 0.82), (0.03, 0.02)),
        ("hiL", "pelvis", (0.1, 0, 0.92), (0.08, 0.08)),
        ("knL", "hiL", (0.11, -0.02, 0.5), (0.055, 0.055)),
        ("anL", "knL", (0.11, 0.02, 0.08), (0.04, 0.04)),
        ("toL", "anL", (0.11, -0.16, 0.03), (0.04, 0.025)),
        ("hiR", "pelvis", (-0.1, 0, 0.92), (0.08, 0.08)),
        ("knR", "hiR", (-0.11, -0.02, 0.5), (0.055, 0.055)),
        ("anR", "knR", (-0.11, 0.02, 0.08), (0.04, 0.04)),
        ("toR", "anR", (-0.11, -0.16, 0.03), (0.04, 0.025)),
    ]
    return [(n, p, (c[0] + x, c[1] + y, c[2]), r) for n, p, c, r in j]


def listener_listen():
    """S1 - signature: torso pitched ~35 deg, head cocked ear-first, one hand
    cupped at the ear fold, the other arm hanging to the knee. ~2.05 m tall."""
    return [
        ("pelvis", None, (0, 0.05, 1.25), (0.15, 0.12)),
        ("spine", "pelvis", (0, -0.02, 1.5), (0.13, 0.11)),
        ("chest", "spine", (0, -0.26, 1.86), (0.2, 0.15)),
        ("neck", "chest", (0.02, -0.44, 2.0), (0.05, 0.05)),
        ("head", "neck", (0.1, -0.56, 2.02), (0.085, 0.1)),
        ("jaw", "head", (0.04, -0.66, 1.96), (0.05, 0.04)),
        ("ear", "head", (0.21, -0.56, 2.12), (0.15, 0.05)),       # gramophone-like fold
        ("ear_rim", "ear", (0.27, -0.55, 2.25), (0.11, 0.03)),
        ("shL", "chest", (0.25, -0.32, 1.92), (0.06, 0.06)),
        ("elL", "shL", (0.42, -0.52, 1.66), (0.045, 0.045)),
        ("wrL", "elL", (0.4, -0.46, 1.98), (0.035, 0.03)),
        ("haL", "wrL", (0.38, -0.44, 2.1), (0.04, 0.02)),
        ("fL1", "haL", (0.44, -0.47, 2.3), (0.012, 0.012)),
        ("fL2", "haL", (0.39, -0.42, 2.33), (0.012, 0.012)),
        ("fL3", "haL", (0.33, -0.41, 2.3), (0.012, 0.012)),
        ("shR", "chest", (-0.25, -0.32, 1.92), (0.06, 0.06)),
        ("elR", "shR", (-0.33, -0.5, 1.45), (0.045, 0.045)),
        ("wrR", "elR", (-0.32, -0.6, 0.98), (0.035, 0.03)),
        ("haR", "wrR", (-0.31, -0.62, 0.84), (0.035, 0.02)),
        ("fR1", "haR", (-0.35, -0.66, 0.56), (0.012, 0.012)),
        ("fR2", "haR", (-0.3, -0.7, 0.53), (0.012, 0.012)),
        ("fR3", "haR", (-0.25, -0.66, 0.57), (0.012, 0.012)),
        ("hiL", "pelvis", (0.13, 0.05, 1.2), (0.08, 0.08)),
        ("knL", "hiL", (0.16, -0.2, 0.7), (0.05, 0.05)),
        ("anL", "knL", (0.14, 0.08, 0.1), (0.032, 0.032)),
        ("toL", "anL", (0.14, -0.08, 0.03), (0.03, 0.02)),
        ("hiR", "pelvis", (-0.13, 0.05, 1.2), (0.08, 0.08)),
        ("knR", "hiR", (-0.14, -0.08, 0.68), (0.05, 0.05)),
        ("anR", "knR", (-0.13, 0.02, 0.1), (0.032, 0.032)),
        ("toR", "anR", (-0.13, -0.15, 0.03), (0.03, 0.02)),
    ]


def listener_full_height():
    """S2 - rare: fully upright, 2.6 m, head still cocked, arms to the knees."""
    return [
        ("pelvis", None, (0, 0, 1.5), (0.15, 0.12)),
        ("spine", "pelvis", (0, 0, 1.8), (0.13, 0.11)),
        ("chest", "spine", (0, -0.04, 2.15), (0.2, 0.15)),
        ("neck", "chest", (0.02, -0.06, 2.35), (0.05, 0.05)),
        ("head", "neck", (0.12, -0.08, 2.44), (0.085, 0.1)),
        ("ear", "head", (0.23, -0.08, 2.55), (0.15, 0.05)),
        ("ear_rim", "ear", (0.28, -0.07, 2.66), (0.1, 0.03)),
        ("shL", "chest", (0.26, -0.03, 2.22), (0.06, 0.06)),
        ("elL", "shL", (0.33, 0.0, 1.72), (0.045, 0.045)),
        ("wrL", "elL", (0.35, -0.04, 1.2), (0.035, 0.03)),
        ("haL", "wrL", (0.35, -0.05, 1.05), (0.035, 0.02)),
        ("fL", "haL", (0.37, -0.08, 0.78), (0.013, 0.013)),
        ("shR", "chest", (-0.26, -0.03, 2.22), (0.06, 0.06)),
        ("elR", "shR", (-0.33, 0.0, 1.72), (0.045, 0.045)),
        ("wrR", "elR", (-0.35, -0.04, 1.2), (0.035, 0.03)),
        ("haR", "wrR", (-0.35, -0.05, 1.05), (0.035, 0.02)),
        ("fR", "haR", (-0.37, -0.08, 0.78), (0.013, 0.013)),
        ("hiL", "pelvis", (0.12, 0, 1.44), (0.08, 0.08)),
        ("knL", "hiL", (0.13, -0.05, 0.8), (0.05, 0.05)),
        ("anL", "knL", (0.13, 0.03, 0.1), (0.032, 0.032)),
        ("toL", "anL", (0.13, -0.13, 0.03), (0.03, 0.02)),
        ("hiR", "pelvis", (-0.12, 0, 1.44), (0.08, 0.08)),
        ("knR", "hiR", (-0.13, -0.05, 0.8), (0.05, 0.05)),
        ("anR", "knR", (-0.13, 0.03, 0.1), (0.032, 0.032)),
        ("toR", "anR", (-0.13, -0.13, 0.03), (0.03, 0.02)),
    ]


def listener_doorway():
    """S3 - folding itself through a 2.3 m Vesper doorway, head first,
    fingers wrapped round the frame."""
    return [
        ("pelvis", None, (0, 0.45, 1.3), (0.15, 0.12)),
        ("spine", "pelvis", (0, 0.2, 1.55), (0.13, 0.11)),
        ("chest", "spine", (0, -0.15, 1.7), (0.2, 0.15)),
        ("neck", "chest", (0.0, -0.38, 1.66), (0.05, 0.05)),
        ("head", "neck", (0.06, -0.5, 1.56), (0.085, 0.1)),
        ("ear", "head", (0.16, -0.52, 1.66), (0.15, 0.05)),
        ("ear_rim", "ear", (0.2, -0.53, 1.78), (0.1, 0.03)),
        ("shL", "chest", (0.25, -0.2, 1.76), (0.06, 0.06)),
        ("elL", "shL", (0.42, -0.1, 2.05), (0.045, 0.045)),
        ("wrL", "elL", (0.45, -0.02, 2.22), (0.035, 0.03)),
        ("fL", "wrL", (0.47, 0.12, 2.2), (0.013, 0.013)),
        ("shR", "chest", (-0.25, -0.2, 1.76), (0.06, 0.06)),
        ("elR", "shR", (-0.43, -0.12, 1.42), (0.045, 0.045)),
        ("wrR", "elR", (-0.46, -0.02, 1.15), (0.035, 0.03)),
        ("fR", "wrR", (-0.48, 0.12, 1.12), (0.013, 0.013)),
        ("hiL", "pelvis", (0.13, 0.45, 1.25), (0.08, 0.08)),
        ("knL", "hiL", (0.15, 0.1, 0.82), (0.05, 0.05)),
        ("anL", "knL", (0.13, 0.55, 0.12), (0.032, 0.032)),
        ("toL", "anL", (0.13, 0.4, 0.03), (0.03, 0.02)),
        ("hiR", "pelvis", (-0.13, 0.45, 1.25), (0.08, 0.08)),
        ("knR", "hiR", (-0.15, 0.25, 0.7), (0.05, 0.05)),
        ("anR", "knR", (-0.13, 0.7, 0.1), (0.032, 0.032)),
        ("toR", "anR", (-0.13, 0.56, 0.03), (0.03, 0.02)),
    ]


def listener_ceiling():
    """S4 - clinging to a 2.9 m ceiling, limbs folded, head hanging and turned
    upside down so the ear still points at the room."""
    c = 2.9
    return [
        ("pelvis", None, (0, 0.35, c - 0.28), (0.15, 0.12)),
        ("chest", "pelvis", (0, -0.15, c - 0.32), (0.2, 0.15)),
        ("neck", "chest", (0.02, -0.38, c - 0.45), (0.05, 0.05)),
        ("head", "neck", (0.06, -0.45, c - 0.66), (0.085, 0.1)),
        ("ear", "head", (0.18, -0.45, c - 0.74), (0.15, 0.05)),
        ("ear_rim", "ear", (0.22, -0.44, c - 0.86), (0.1, 0.03)),
        ("shL", "chest", (0.25, -0.2, c - 0.3), (0.06, 0.06)),
        ("elL", "shL", (0.5, -0.05, c - 0.55), (0.045, 0.045)),
        ("haL", "elL", (0.62, -0.45, c - 0.04), (0.035, 0.02)),
        ("shR", "chest", (-0.25, -0.2, c - 0.3), (0.06, 0.06)),
        ("elR", "shR", (-0.5, -0.05, c - 0.55), (0.045, 0.045)),
        ("haR", "elR", (-0.62, -0.45, c - 0.04), (0.035, 0.02)),
        ("hiL", "pelvis", (0.13, 0.4, c - 0.3), (0.08, 0.08)),
        ("knL", "hiL", (0.45, 0.6, c - 0.75), (0.05, 0.05)),
        ("anL", "knL", (0.35, 1.0, c - 0.05), (0.032, 0.032)),
        ("hiR", "pelvis", (-0.13, 0.4, c - 0.3), (0.08, 0.08)),
        ("knR", "hiR", (-0.45, 0.6, c - 0.75), (0.05, 0.05)),
        ("anR", "knR", (-0.35, 1.0, c - 0.05), (0.032, 0.032)),
    ]


def listener_booth():
    """S5 - Last Orders: sitting in the diner booth, listening to the room."""
    s = 0.48  # seat height
    return [
        ("pelvis", None, (0, 0.15, s + 0.1), (0.15, 0.12)),
        ("spine", "pelvis", (0, 0.08, s + 0.4), (0.13, 0.11)),
        ("chest", "spine", (0, -0.12, s + 0.82), (0.2, 0.15)),
        ("neck", "chest", (0.03, -0.26, s + 1.0), (0.05, 0.05)),
        ("head", "neck", (0.12, -0.33, s + 1.04), (0.085, 0.1)),
        ("ear", "head", (0.23, -0.33, s + 1.14), (0.15, 0.05)),
        ("ear_rim", "ear", (0.29, -0.32, s + 1.26), (0.1, 0.03)),
        ("shL", "chest", (0.25, -0.15, s + 0.9), (0.06, 0.06)),
        ("elL", "shL", (0.42, -0.36, s + 0.68), (0.045, 0.045)),
        ("wrL", "elL", (0.36, -0.46, s + 1.0), (0.035, 0.03)),
        ("haL", "wrL", (0.33, -0.45, s + 1.12), (0.04, 0.02)),
        ("fL", "haL", (0.33, -0.52, s + 1.3), (0.012, 0.012)),
        ("shR", "chest", (-0.25, -0.15, s + 0.9), (0.06, 0.06)),
        ("elR", "shR", (-0.36, -0.4, s + 0.55), (0.045, 0.045)),
        ("wrR", "elR", (-0.3, -0.72, s + 0.3), (0.035, 0.03)),
        ("fR", "wrR", (-0.26, -0.95, s + 0.29), (0.012, 0.012)),   # long fingers on the table
        ("hiL", "pelvis", (0.13, 0.12, s + 0.08), (0.08, 0.08)),
        ("knL", "hiL", (0.17, -0.55, s + 0.25), (0.05, 0.05)),
        ("anL", "knL", (0.15, -0.5, 0.08), (0.032, 0.032)),
        ("hiR", "pelvis", (-0.13, 0.12, s + 0.08), (0.08, 0.08)),
        ("knR", "hiR", (-0.17, -0.55, s + 0.3), (0.05, 0.05)),
        ("anR", "knR", (-0.15, -0.45, 0.08), (0.032, 0.032)),
    ]


def ear_horn(name, head, ear, color):
    """The Listener's signature: a flared, horn-like ear fold. Reads as a
    gramophone horn from the front and as a large dish in profile."""
    head, ear = Vector(head), Vector(ear)
    d = (ear - head).normalized()
    bpy.ops.mesh.primitive_cone_add(vertices=28, radius1=0.045, radius2=0.17, depth=0.16)
    o = bpy.context.active_object
    o.name = name
    o.location = head + d * 0.13
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.ops.object.shade_smooth()
    o.color = color
    return o


def build_figure(name, joints, color, offset=(0, 0, 0)):
    pos = {n: c for n, _, c, _ in joints}
    if "ear" in pos:
        ear_horn(name + "_ear", Vector(pos["head"]) + Vector(offset), Vector(pos["ear"]) + Vector(offset), color)
        joints = [j for j in joints if not j[0].startswith("ear")]
    idx = {n: i for i, (n, _, _, _) in enumerate(joints)}
    verts = [Vector(c) + Vector(offset) for _, _, c, _ in joints]
    edges = [(idx[p], idx[n]) for n, p, _, _ in joints if p]
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, edges, [])
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    skin = obj.modifiers.new("Skin", "SKIN")
    skin.use_smooth_shade = True
    for i, (_, _, _, r) in enumerate(joints):
        sv = me.skin_vertices[0].data[i]
        sv.radius = r
        sv.use_root = i == 0
    sub = obj.modifiers.new("Subsurf", "SUBSURF")
    sub.levels = sub.render_levels = 2
    obj.color = color
    return obj


def box(name, mn, mx, color):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.active_object
    o.name = name
    o.scale = [(b - a) for a, b in zip(mn, mx)]
    o.location = [(a + b) / 2 for a, b in zip(mn, mx)]
    o.color = color
    return o


def setup_render(res=(900, 1100), bg=(0.82, 0.82, 0.8)):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sh = sc.display.shading
    sh.light = "FLAT"
    sh.color_type = "OBJECT"
    sh.background_type = "VIEWPORT"
    sh.background_color = bg
    sh.show_object_outline = False
    sc.render.film_transparent = False
    sc.render.dither_intensity = 0.0   # flat silhouettes compress to a few KB
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"


def camera(loc, target, ortho_scale=None, lens=50):
    cam_data = bpy.data.cameras.new("cam")
    if ortho_scale:
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = ortho_scale
    else:
        cam_data.lens = lens
    cam = bpy.data.objects.new("cam", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = loc
    direction = Vector(target) - Vector(loc)
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("  rendered", os.path.relpath(path, ROOT))


BLACK = (0.02, 0.02, 0.02, 1)
GREY = (0.55, 0.55, 0.55, 1)
PROP = (0.7, 0.7, 0.68, 1)

STUDIES = [
    ("S1_listening", "S1  Listening hunch (signature, 90% of the time)", listener_listen, []),
    ("S2_full_height", "S2  Full height, 2.6 m (rare)", listener_full_height, []),
    ("S3_doorway", "S3  Through a 2.3 m doorway", listener_doorway,
     [((-0.6, 0.0, 0), (-0.48, 0.12, 2.42)), ((0.48, 0.0, 0), (0.6, 0.12, 2.42)), ((-0.6, 0.0, 2.3), (0.6, 0.12, 2.42))]),
    ("S4_ceiling", "S4  Ceiling crouch, head inverted", listener_ceiling, [((-1.2, -1.0, 2.9), (1.2, 1.4, 3.0))]),
    ("S5_booth", "S5  Last Orders: the corner booth", listener_booth,
     [((-0.6, 0.2, 0), (0.6, 0.75, 0.48)), ((-0.6, 0.55, 0.48), (0.6, 0.75, 1.35)), ((-0.7, -1.3, 0.72), (0.7, -0.6, 0.77)), ((-0.06, -1.0, 0), (0.06, -0.9, 0.72))]),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    for key, title, fn, props in STUDIES:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        setup_render()
        build_figure("listener", fn(), BLACK)
        h_front = build_figure("human_front", human(x=-1.15), GREY)
        h_side = build_figure("human_side", human(y=1.6), GREY)
        for i, (mn, mx) in enumerate(props):
            box(f"prop{i}", mn, mx, PROP)
        # three-quarter front view on the listening (ear) side ...
        h_side.hide_render = True
        camera((3.2, -5.6, 1.45), (-0.35, 0.0, 1.35), ortho_scale=3.6)
        render(os.path.join(OUT, key + ".png"))
        # ... and a profile, where the hunch and the cocked head read best
        h_side.hide_render, h_front.hide_render = False, True
        camera((6.2, 0.55, 1.45), (0.0, 0.55, 1.35), ortho_scale=3.6)
        render(os.path.join(OUT, key + "_profile.png"))
    # 30 m readability test: the hunch vs a human, in fog (flat values that
    # simulate the beauty corner's fog at 30 m on the Low preset).
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_render(res=(1280, 720), bg=(0.034, 0.038, 0.045))   # linear; ~ in-game fog at 30 m on Low
    build_figure("listener", listener_listen(), (0.013, 0.014, 0.017, 1))
    build_figure("human", human(x=-2.5), (0.013, 0.014, 0.017, 1))
    box("ground", (-60, -40, -0.02), (60, 80, 0.0), (0.02, 0.022, 0.026, 1))
    camera((0.0, -30.0, 1.65), (-1.2, 0.0, 1.2), lens=35)
    render(os.path.join(OUT, "readability_30m.png"))
    print("done")


main()
