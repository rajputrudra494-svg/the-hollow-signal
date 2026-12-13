"""VS-0 beauty corner: builds the look-development assets in Blender and
exports one .glb per asset. Runs headless, needs no add-ons:

  blender --background --factory-startup --python blender/scripts/vs0_beauty_corner.py -- [out_dir]

Default out_dir: game/assets/models/vs0/

Conventions (see docs/visual/TECHNICAL_REQUIREMENTS.md section 6):
  * 1 unit = 1 m, Blender Z up (glTF export converts to Godot Y up).
  * UVs are in metres (one texture tile per material tile_m), projected per
    face: u = horizontal along the face, v = up the face.
  * Material names (M_*) are mapped to Godot master materials on import by
    res://scripts/editor/vesper_import.gd. Blender materials are placeholders.
  * Object suffix "-col" asks Godot to generate trimesh collision.
  * Empties (light_anchor, sound_anchor, wire_*) mark attachment points.

Layout (Blender coordinates): Main Street runs along X with the corner block
north of it (y >= 0); the side street runs along Y west of the corner
building (x < 0). Godot position = (x, z, -y).

This is a look-development scene, not the modular kit (VS-1 turns these
forms into reusable kit pieces).
"""
from __future__ import annotations

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv else os.path.join(ROOT, "game", "assets", "models", "vs0")

STOREY = 3.4  # "slightly too tall" Vesper storey (visual plan 1.2)


# ---------------------------------------------------------------------------
# Mesh building helpers
# ---------------------------------------------------------------------------
class Frame:
    """Local frame: point = origin + U*u + V*v + W*w."""

    def __init__(self, origin=(0, 0, 0), U=(1, 0, 0), V=(0, 0, 1), W=(0, 1, 0)):
        self.o, self.U, self.V, self.W = Vector(origin), Vector(U).normalized(), Vector(V).normalized(), Vector(W).normalized()

    def p(self, u, v, w=0.0) -> Vector:
        return self.o + self.U * u + self.V * v + self.W * w


WORLD = Frame((0, 0, 0), (1, 0, 0), (0, 1, 0), (0, 0, 1))  # u=x, v=y, w=z


class MB:
    """Accumulates faces into one bmesh with per-face materials."""

    def __init__(self, name: str):
        self.name = name
        self.bm = bmesh.new()
        self.mats: list[str] = []
        self.empties: list[tuple[str, Vector]] = []

    def _mi(self, m: str) -> int:
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def face(self, pts, m, center=None, facing=None, inward=False, smooth=False, verts=None):
        vs = verts or [self.bm.verts.new(Vector(p)) for p in pts]
        f = self.bm.faces.new(vs)
        f.material_index = self._mi(m)
        f.smooth = smooth
        f.normal_update()
        if facing is not None:
            if f.normal.dot(Vector(facing)) < 0:
                f.normal_flip()
        elif center is not None:
            c = sum((v.co for v in vs), Vector()) / len(vs)
            out = (c - Vector(center)).dot(f.normal) >= 0
            if out == inward:
                f.normal_flip()
        return f

    def hexa(self, c, m, inward=False, skip=()):
        """c(i,j,k) -> corner; builds the 6 faces, oriented away from centre."""
        corners = {(i, j, k): Vector(c(i, j, k)) for i in (0, 1) for j in (0, 1) for k in (0, 1)}
        center = sum(corners.values(), Vector()) / 8
        names = {(0, 0): "u0", (0, 1): "u1", (1, 0): "v0", (1, 1): "v1", (2, 0): "w0", (2, 1): "w1"}
        for axis in range(3):
            for side in (0, 1):
                if names[(axis, side)] in skip:
                    continue
                quad = []
                for a, b in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    idx = [0, 0, 0]
                    idx[axis] = side
                    others = [x for x in range(3) if x != axis]
                    idx[others[0]], idx[others[1]] = a, b
                    quad.append(corners[tuple(idx)])
                self.face(quad, m, center=center, inward=inward)

    def box(self, F: Frame, u0, u1, v0, v1, w0, w1, m, inward=False, skip=()):
        us, vs, ws = (u0, u1), (v0, v1), (w0, w1)
        self.hexa(lambda i, j, k: F.p(us[i], vs[j], ws[k]), m, inward=inward, skip=skip)

    def wbox(self, mn, mx, m, inward=False, skip=()):
        """Axis-aligned world box. skip uses u/v/w = x/y/z names."""
        self.box(WORLD, mn[0], mx[0], mn[1], mx[1], mn[2], mx[2], m, inward, skip)

    def quad_f(self, F: Frame, u0, u1, v0, v1, w, m, facing):
        self.face([F.p(u0, v0, w), F.p(u1, v0, w), F.p(u1, v1, w), F.p(u0, v1, w)], m, facing=facing)

    def prism(self, F: Frame, poly, w0, w1, m, skip_caps=False):
        """Extrude a convex 2D polygon (u,v list) along W."""
        bottom = [F.p(u, v, w0) for u, v in poly]
        top = [F.p(u, v, w1) for u, v in poly]
        center = sum(bottom + top, Vector()) / (2 * len(poly))
        if not skip_caps:
            self.face(bottom, m, center=center)
            self.face(top, m, center=center)
        n = len(poly)
        for i in range(n):
            j = (i + 1) % n
            self.face([bottom[i], bottom[j], top[j], top[i]], m, center=center)

    def cylinder(self, a, b, r0, r1, m, seg=12, caps=(True, True), smooth=True, phase=0.0):
        a, b = Vector(a), Vector(b)
        axis = (b - a).normalized()
        ref = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
        x = axis.cross(ref).normalized()
        y = axis.cross(x)
        ra, rb = [], []
        for i in range(seg):
            t = phase + 2 * math.pi * i / seg
            d = x * math.cos(t) + y * math.sin(t)
            ra.append(self.bm.verts.new(a + d * r0))
            rb.append(self.bm.verts.new(b + d * r1))
        center = (a + b) * 0.5
        for i in range(seg):
            j = (i + 1) % seg
            f = self.face(None, m, verts=[ra[i], ra[j], rb[j], rb[i]], smooth=smooth)
            mid = (ra[i].co + rb[j].co) * 0.5
            radial = mid - (a + axis * (mid - a).dot(axis))
            if f.normal.dot(radial) < 0:
                f.normal_flip()
        if caps[0]:
            f = self.face(None, m, verts=list(reversed(ra)))
            if f.normal.dot(-axis) < 0:
                f.normal_flip()
        if caps[1]:
            f = self.face(None, m, verts=list(rb))
            if f.normal.dot(axis) < 0:
                f.normal_flip()

    def ellipsoid(self, c, r, m, rings=8, seg=14, lower_only=False):
        c, (rx, ry, rz) = Vector(c), r
        lat0 = -math.pi / 2
        lat1 = 0.0 if lower_only else math.pi / 2
        grid = []
        for i in range(rings + 1):
            lat = lat0 + (lat1 - lat0) * i / rings
            row = []
            for j in range(seg):
                lon = 2 * math.pi * j / seg
                row.append(self.bm.verts.new(c + Vector((rx * math.cos(lat) * math.cos(lon), ry * math.cos(lat) * math.sin(lon), rz * math.sin(lat)))))
            grid.append(row)
        for i in range(rings):
            for j in range(seg):
                k = (j + 1) % seg
                vs = [grid[i][j], grid[i][k], grid[i + 1][k], grid[i + 1][j]]
                if i == 0:
                    vs = [grid[0][j], grid[1][k], grid[1][j]] if False else vs
                f = self.face(None, m, verts=vs, smooth=True)
                mid = sum((v.co for v in vs), Vector()) / 4
                if f.normal.dot(mid - c) < 0:
                    f.normal_flip()
        if lower_only:
            f = self.face(None, m, verts=list(grid[-1]))
            if f.normal.z < 0:
                f.normal_flip()

    def revolve_shell(self, origin, axis, profile, m, seg=16, thickness=0.008):
        """Thin shell of revolution (horn): outer + inner surface + lip.
        profile: list of (distance_along_axis, radius)."""
        o, axis = Vector(origin), Vector(axis).normalized()
        ref = Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((1, 0, 0))
        x = axis.cross(ref).normalized()
        y = axis.cross(x)

        def rings(offset):
            out = []
            for d, r in profile:
                row = []
                for j in range(seg):
                    t = 2 * math.pi * j / seg
                    row.append(self.bm.verts.new(o + axis * d + (x * math.cos(t) + y * math.sin(t)) * max(r + offset, 0.002)))
                out.append(row)
            return out

        outer, inner = rings(0.0), rings(-thickness)
        for grid, want_out in ((outer, True), (inner, False)):
            for i in range(len(profile) - 1):
                for j in range(seg):
                    k = (j + 1) % seg
                    vs = [grid[i][j], grid[i][k], grid[i + 1][k], grid[i + 1][j]]
                    f = self.face(None, m, verts=vs, smooth=True)
                    mid = sum((v.co for v in vs), Vector()) / 4
                    radial = mid - (o + axis * (mid - o).dot(axis))
                    if (f.normal.dot(radial) > 0) != want_out:
                        f.normal_flip()
        last = len(profile) - 1
        for j in range(seg):
            k = (j + 1) % seg
            f = self.face(None, m, verts=[outer[last][j], outer[last][k], inner[last][k], inner[last][j]])
            if f.normal.dot(axis) < 0:
                f.normal_flip()

    def empty(self, name, pos):
        self.empties.append((name, Vector(pos)))

    def finish(self, collision=False) -> bpy.types.Object:
        bm = self.bm
        uv = bm.loops.layers.uv.new("UVMap")
        up = Vector((0, 0, 1))
        for f in bm.faces:
            n = f.normal
            t = Vector((1, 0, 0)) if abs(n.z) > 0.999 else up.cross(n).normalized()
            b = n.cross(t)
            for loop in f.loops:
                co = loop.vert.co
                loop[uv].uv = (co.dot(t), co.dot(b))
        # sharp edges between faces that are not both smooth
        for e in bm.edges:
            fs = e.link_faces
            e.smooth = len(fs) == 2 and all(f.smooth for f in fs)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        for name in self.mats:
            me.materials.append(bpy.data.materials.get(name) or bpy.data.materials.new(name))
        obj = bpy.data.objects.new(self.name + ("-col" if collision else ""), me)
        bpy.context.scene.collection.objects.link(obj)
        for name, pos in self.empties:
            e = bpy.data.objects.new(name, None)
            e.empty_display_size = 0.2
            e.location = pos
            bpy.context.scene.collection.objects.link(e)
            e.parent = obj
        return obj


def export(obj: bpy.types.Object, filename: str) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    for c in obj.children:
        c.select_set(True)
    bpy.context.view_layer.objects.active = obj
    path = os.path.join(OUT, filename)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_materials="EXPORT", export_image_format="NONE", export_yup=True, export_apply=True,
                              export_cameras=False, export_lights=False, export_extras=False)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"  exported {filename:34s} {tris:6d} tris  mats: {', '.join(obj.data.materials.keys())}")


# ---------------------------------------------------------------------------
# Architectural pieces
# ---------------------------------------------------------------------------
def wall_with_openings(mb: MB, F: Frame, length, height, thick, openings, m, reveal_mat=None):
    """Façade slab in frame F (U along wall, V up, W inward; outer face at
    w = 0). openings: list of (u0, u1, v0, v1). Builds outer/inner faces and
    reveals; no end caps (walls meet at corners without z-fighting)."""
    reveal_mat = reveal_mat or m
    us = sorted({0.0, length, *[o[0] for o in openings], *[o[1] for o in openings]})
    vs = sorted({0.0, height, *[o[2] for o in openings], *[o[3] for o in openings]})

    def inside(u, v):
        return any(o[0] < u < o[1] and o[2] < v < o[3] for o in openings)

    out_dir, in_dir = -F.W, F.W
    for i in range(len(us) - 1):
        for j in range(len(vs) - 1):
            u0, u1, v0, v1 = us[i], us[i + 1], vs[j], vs[j + 1]
            if inside((u0 + u1) / 2, (v0 + v1) / 2):
                continue
            mb.quad_f(F, u0, u1, v0, v1, 0.0, m, out_dir)
            mb.quad_f(F, u0, u1, v0, v1, thick, m, in_dir)
    for u0, u1, v0, v1 in openings:
        mb.face([F.p(u0, v0, 0), F.p(u1, v0, 0), F.p(u1, v0, thick), F.p(u0, v0, thick)], reveal_mat, facing=F.V)
        mb.face([F.p(u0, v1, 0), F.p(u1, v1, 0), F.p(u1, v1, thick), F.p(u0, v1, thick)], reveal_mat, facing=-F.V)
        mb.face([F.p(u0, v0, 0), F.p(u0, v1, 0), F.p(u0, v1, thick), F.p(u0, v0, thick)], reveal_mat, facing=F.U)
        mb.face([F.p(u1, v0, 0), F.p(u1, v1, 0), F.p(u1, v1, thick), F.p(u1, v0, thick)], reveal_mat, facing=-F.U)
    # top cap (hidden under coping, but closes the slab)
    mb.face([F.p(0, height, 0), F.p(length, height, 0), F.p(length, height, thick), F.p(0, height, thick)], m, facing=F.V)


def sash_window(mb: MB, F: Frame, u0, u1, v0, v1, kind="glass", frame="M_frame_teal",
                recess=0.12, sill=True, lintel=True, trim=None):
    """Tall sash window set into an opening. kind: glass | boarded | broken | lit."""
    ft, fd = 0.06, 0.08
    w0, w1 = recess, recess + fd
    mb.box(F, u0, u1, v0, v0 + ft, w0, w1, frame)
    mb.box(F, u0, u1, v1 - ft, v1, w0, w1, frame)
    mb.box(F, u0, u0 + ft, v0 + ft, v1 - ft, w0, w1, frame)
    mb.box(F, u1 - ft, u1, v0 + ft, v1 - ft, w0, w1, frame)
    vm = v0 + (v1 - v0) * 0.52
    mb.box(F, u0 + ft, u1 - ft, vm - 0.035, vm + 0.035, w0 - 0.02, w1, frame)          # meeting rail
    um = (u0 + u1) / 2
    mb.box(F, um - 0.015, um + 0.015, vm, v1 - ft, w0 + 0.01, w0 + 0.04, frame)       # glazing bar
    gw = w0 + 0.045
    if kind in ("glass", "lit"):
        mb.quad_f(F, u0 + ft, u1 - ft, v0 + ft, v1 - ft, gw, "M_glass", -F.W)
    elif kind == "broken":
        mb.quad_f(F, u0 + ft, u1 - ft, v0 + ft, vm - 0.035, gw, "M_glass", -F.W)
        mb.face([F.p(u0 + ft, vm + 0.035, gw), F.p(u1 - ft, vm + 0.035, gw), F.p(u0 + ft, vm + 0.5, gw)], "M_glass", facing=-F.W)
    elif kind == "boarded":
        mb.box(F, u0 - 0.03, u1 + 0.03, v0 - 0.02, v1 + 0.02, 0.015, 0.035, "M_plywood")
        for k, vv in enumerate((v0 + 0.35, (v0 + v1) / 2, v1 - 0.35)):
            mb.box(F, u0 - 0.08, u1 + 0.08, vv - 0.05, vv + 0.05, -0.01, 0.015, "M_plywood")
    if sill:
        mb.box(F, u0 - 0.1, u1 + 0.1, v0 - 0.09, v0, -0.07, recess + 0.02, "M_trim_stone")
    if lintel:
        mb.box(F, u0 - 0.13, u1 + 0.13, v1, v1 + 0.26, -0.025, 0.1, "M_trim_stone")
    if trim:  # painted timber casing (clapboard houses)
        t = 0.12
        mb.box(F, u0 - t, u0, v0 - 0.02, v1 + t, -0.035, 0.0, trim)
        mb.box(F, u1, u1 + t, v0 - 0.02, v1 + t, -0.035, 0.0, trim)
        mb.box(F, u0 - t - 0.04, u1 + t + 0.04, v1 + t, v1 + t + 0.06, -0.06, 0.0, trim)  # head cap
        mb.box(F, u0 - 0.06, u1 + 0.06, v0 - 0.07, v0, -0.06, recess, trim)              # sill


def door(mb: MB, F: Frame, u0, u1, v0, v1, recess=0.16, leaf="M_door_oxblood", frame="M_frame_teal"):
    mb.box(F, u0, u0 + 0.07, v0, v1, recess, recess + 0.1, frame)
    mb.box(F, u1 - 0.07, u1, v0, v1, recess, recess + 0.1, frame)
    mb.box(F, u0, u1, v1 - 0.08, v1, recess, recess + 0.1, frame)
    lw0 = recess + 0.03
    mb.box(F, u0 + 0.07, u1 - 0.07, v0, v1 - 0.08, lw0, lw0 + 0.05, leaf)
    # raised panels
    for pv0, pv1 in ((v0 + 0.2, v0 + 1.05), (v0 + 1.25, v1 - 0.3)):
        mb.box(F, u0 + 0.2, u1 - 0.2, pv0, pv1, lw0 - 0.015, lw0, leaf)
    mb.cylinder(F.p(u1 - 0.2, v0 + 1.05, lw0 - 0.01), F.p(u1 - 0.2, v0 + 1.05, lw0 - 0.07), 0.025, 0.025, "M_metal_grey", seg=8)
    mb.box(F, u0 - 0.05, u1 + 0.05, v0 - 0.02, v0 + 0.02, -0.12, recess + 0.05, "M_trim_stone")   # step


# ---------------------------------------------------------------------------
# Assets
# ---------------------------------------------------------------------------
def build_ground() -> bpy.types.Object:
    mb = MB("SM_vs0_ground")
    # asphalt: one big slab (top only + edges hidden below the far fog)
    mb.face([(-45, -32, 0), (45, -32, 0), (45, 34, 0), (-45, 34, 0)], "M_asphalt", facing=(0, 0, 1))
    h = 0.15
    R = 2.6

    def arc(cx, cy, a0, a1, steps=10):
        return [(cx + R * math.cos(a0 + (a1 - a0) * i / steps), cy + R * math.sin(a0 + (a1 - a0) * i / steps)) for i in range(steps + 1)]

    ne = [(45, -3), (-3 + R, -3), *arc(-3 + R, -3 + R, -math.pi / 2, -math.pi)[1:-1], (-3, -3 + R), (-3, 34), (45, 34)]
    nw = [(-45, -3), (-45, 34), (-10.5, 34), (-10.5, -3 + R), *arc(-10.5 - R, -3 + R, 0, -math.pi / 2)[1:-1], (-10.5 - R, -3)]
    south = [(-45, -13.5), (45, -13.5), (45, -10.5), (-45, -10.5)]
    for poly in (ne, nw, south):
        mb.prism(WORLD, poly, 0.0, h, "M_pavement")
    # kerb stones along every road-facing edge: thin proud strip
    def kerb_along(pts):
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            d = Vector((x1 - x0, y1 - y0, 0))
            L = d.length
            if L < 1e-4:
                continue
            d.normalize()
            n = Vector((-d.y, d.x, 0))
            F = Frame((x0, y0, 0), d, n, (0, 0, 1))
            mb.box(F, -0.01, L + 0.01, -0.012, 0.22, 0.0, h + 0.006, "M_kerb")
    kerb_along([(45, -3), (-3 + R, -3), *arc(-3 + R, -3 + R, -math.pi / 2, -math.pi)[1:-1], (-3, -3 + R), (-3, 34)])
    kerb_along([(-10.5, 34), (-10.5, -3 + R), *arc(-10.5 - R, -3 + R, 0, -math.pi / 2)[1:-1], (-10.5 - R, -3), (-45, -3)])
    kerb_along([(-45, -10.5), (45, -10.5)])
    # faded centre line on Main Street (skips the junction)
    x = -44.0
    while x < 44:
        if not (-12.5 < x < -1.0):
            mb.wbox((x, -6.82, 0.0), (x + 3.0, -6.68, 0.004), "M_road_paint", skip=("w0",))
        x += 6.5
    # stop line on the side street
    mb.wbox((-10.3, -3.5, 0.0), (-6.9, -3.2, 0.004), "M_road_paint", skip=("w0",))
    # storm drain grates by the kerb
    for gx, gy in ((5.5, -3.25), (-10.25, 6.0)):
        mb.wbox((gx - 0.45, gy - 0.2, -0.02), (gx + 0.45, gy + 0.2, 0.006), "M_metal_grey", skip=("w0",))
    return mb.finish(collision=True)


def build_corner_building() -> bpy.types.Object:
    """Two-storey brick civic corner building with a hardware shopfront,
    plus the lower boarded-up neighbour to the east."""
    mb = MB("SM_vs0_corner_building")
    H, T = 7.9, 0.35
    main = Frame((0, 0, 0), (1, 0, 0), (0, 0, 1), (0, 1, 0))           # faces -Y (Main Street)
    side = Frame((0, 9, 0), (0, -1, 0), (0, 0, 1), (1, 0, 0))          # faces -X (side street)
    upper = (4.15, 6.4)
    main_open = [(0.75, 5.5, 0.0, 2.95)]                                 # shopfront
    main_open += [(c - 0.55, c + 0.55, *upper) for c in (1.5, 4.5, 7.5, 10.5)]
    main_open += [(c - 0.55, c + 0.55, 0.9, 2.95) for c in (7.5, 10.5)]
    wall_with_openings(mb, main, 12.0, H, T, main_open, "M_brick")
    side_open = [(1.0, 2.1, 0.0, 2.75)]                                  # side door
    side_open += [(c - 0.55, c + 0.55, *upper) for c in (1.5, 4.5, 7.0)]
    side_open += [(c - 0.55, c + 0.55, 0.9, 2.95) for c in (4.5, 7.0)]
    wall_with_openings(mb, side, 9.0, H, T, side_open, "M_brick")
    # back and east walls (closed)
    back = Frame((12, 9, 0), (-1, 0, 0), (0, 0, 1), (0, -1, 0))
    east = Frame((12, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0))
    wall_with_openings(mb, back, 12.0, H, T, [], "M_brick")
    wall_with_openings(mb, east, 9.0, H, T, [], "M_brick")

    for F, L, skip_u in ((main, 12.0, (0.75, 5.5)), (side, 9.0, None)):
        # plinth (stops at the shopfront), string course, cornice, coping
        segs = [(0, skip_u[0]), (skip_u[1], L)] if skip_u else [(0, L)]
        for a, b in segs:
            mb.box(F, a, b, 0.0, 0.45, -0.045, 0.0, "M_trim_stone")
        mb.box(F, 0, L, 3.28, 3.5, -0.07, 0.0, "M_trim_stone")
        mb.box(F, 0, L, 7.05, 7.22, -0.12, 0.0, "M_trim_stone")
        mb.box(F, 0, L, 7.22, 7.42, -0.22, 0.0, "M_trim_stone")
        mb.box(F, 0, L, H, H + 0.1, -0.06, T + 0.05, "M_trim_stone")
    # pilasters (brick, slightly proud): corner pair + bay divisions
    for F, us in ((main, (0.25, 6.0, 11.75)), (side, (8.75,))):
        for u in us:
            mb.box(F, u - 0.25, u + 0.25, 0.45, 7.05, -0.065, 0.0, "M_brick", skip=("v0",))
    for c in (1.5, 4.5, 10.5):
        sash_window(mb, main, c - 0.55, c + 0.55, *upper)
    sash_window(mb, main, 7.5 - 0.55, 7.5 + 0.55, *upper, kind="broken")
    sash_window(mb, main, 7.5 - 0.55, 7.5 + 0.55, 0.9, 2.95, kind="boarded")
    sash_window(mb, main, 10.5 - 0.55, 10.5 + 0.55, 0.9, 2.95)
    sash_window(mb, side, 1.5 - 0.55, 1.5 + 0.55, *upper, kind="boarded")
    for c in (4.5, 7.0):
        sash_window(mb, side, c - 0.55, c + 0.55, *upper)
        sash_window(mb, side, c - 0.55, c + 0.55, 0.9, 2.95)
    door(mb, side, 1.0, 2.1, 0.0, 2.75)

    # --- shopfront -------------------------------------------------------
    F = main
    u0, u1 = 0.75, 5.5
    db0, db1, dr = 2.45, 3.8, 1.05            # door bay and its recess depth
    for a, b in ((u0, db0), (db1, u1)):
        mb.box(F, a, b, 0.0, 0.5, 0.05, 0.28, "M_shop_paint")                # stall riser
        mb.box(F, a + 0.08, b - 0.08, 0.1, 0.42, 0.035, 0.05, "M_shop_paint")  # riser panel
        mb.box(F, a, b, 0.5, 0.58, 0.0, 0.28, "M_shop_paint")                # cill
        mb.quad_f(F, a + 0.05, b - 0.05, 0.58, 2.3, 0.14, "M_glass", -F.W)
        mid = (a + b) / 2
        mb.box(F, mid - 0.03, mid + 0.03, 0.58, 2.3, 0.1, 0.18, "M_shop_paint")  # mullion
    for uu in (u0, db0, db1, u1):
        mb.box(F, uu - 0.06, uu + 0.06, 0.0, 2.95, 0.02, 0.24, "M_shop_paint")   # pilasters
    mb.box(F, u0, u1, 2.3, 2.38, 0.04, 0.22, "M_shop_paint")                     # transom bar
    mb.box(F, u0, u1, 2.85, 2.95, 0.0, 0.3, "M_shop_paint")                      # head
    mb.quad_f(F, u0 + 0.05, u1 - 0.05, 2.38, 2.85, 0.15, "M_glass", -F.W)       # transom lights
    # recessed entrance: tiled floor, side returns, door
    mb.box(F, db0, db1, 0.15, 0.17, 0.0, dr, "M_concrete", skip=("v0",))   # entrance floor at pavement level
    for uu, nrm in ((db0 + 0.06, 1), (db1 - 0.06, -1)):
        mb.box(F, uu - 0.04, uu + 0.04, 0.0, 0.58, 0.24, dr, "M_shop_paint")
        mb.quad_f(F, uu - 0.01, uu + 0.01, 0.58, 2.3, 0.6, "M_glass", -F.W) if False else None
    mb.box(F, db0, db1, 2.3, 2.95, dr - 0.1, dr, "M_shop_paint")
    door(mb, F, db0 + 0.1, db1 - 0.1, 0.0, 2.3, recess=dr - 0.12, leaf="M_shop_paint", frame="M_shop_paint")
    # fascia sign board + cornice + rolled awning
    mb.box(F, 0.55, 5.7, 2.95, 3.28, -0.12, 0.0, "M_fascia")
    mb.box(F, 0.5, 5.75, 3.28, 3.34, -0.17, 0.0, "M_shop_paint")
    for uu in (0.55, 5.7):
        mb.box(F, uu - 0.09, uu + 0.09, 2.6, 3.28, -0.15, 0.0, "M_shop_paint")   # console brackets
    mb.cylinder(F.p(0.75, 2.84, -0.2), F.p(5.5, 2.84, -0.2), 0.1, 0.1, "M_canvas", seg=10)
    mb.box(F, 0.7, 5.55, 2.86, 2.95, -0.3, 0.0, "M_metal_grey")                   # awning box
    mb.empty("sign_anchor", F.p(3.125, 3.115, -0.125))

    # --- interiors (inward-facing voids) ----------------------------------
    # Floors sit at pavement level (the pavement slab runs under the building).
    FL = 0.15
    mb.wbox((0.35, 0.35, 3.5), (11.65, 8.65, 7.0), "M_plaster_dark", inward=True)
    mb.wbox((6.0, 0.35, FL), (11.65, 8.65, 3.28), "M_plaster_dark", inward=True, skip=("w0",))
    mb.wbox((0.35, 6.05, FL), (6.0, 8.65, 3.28), "M_plaster_dark", inward=True, skip=("w0",))
    mb.wbox((0.35, 0.35, FL), (6.0, 6.0, 3.28), "M_plaster", inward=True, skip=("w0",))
    mb.wbox((0.35, 0.35, FL), (11.65, 8.65, FL + 0.02), "M_floor_wood", skip=("w0",))
    # shop dressing: counter, shelving with stock boxes
    mb.wbox((3.6, 3.4, FL), (5.6, 4.1, FL + 1.0), "M_floor_wood", skip=("w0",))
    mb.wbox((3.55, 3.35, FL + 1.0), (5.65, 4.15, FL + 1.05), "M_shop_paint")
    for k, x0 in enumerate((0.5, 1.9, 3.3)):
        y0 = 5.45
        mb.wbox((x0, y0, FL), (x0 + 0.04, y0 + 0.5, FL + 2.4), "M_floor_wood")
        mb.wbox((x0 + 1.26, y0, FL), (x0 + 1.3, y0 + 0.5, FL + 2.4), "M_floor_wood")
        for s_, z in enumerate((0.15, 0.75, 1.35, 1.95)):
            z += FL
            mb.wbox((x0, y0, z), (x0 + 1.3, y0 + 0.5, z + 0.03), "M_floor_wood")
            if (k + s_) % 3 != 2:
                w = 0.3 + 0.15 * ((k * 7 + s_ * 3) % 3)
                mb.wbox((x0 + 0.1, y0 + 0.08, z + 0.03), (x0 + 0.1 + w, y0 + 0.42, z + 0.3), "M_plywood")
    # roof slab + roof aerial
    mb.wbox((0.35, 0.35, 7.42), (11.65, 8.65, 7.5), "M_asphalt", skip=("w0",))
    mb.cylinder((10.2, 7.2, 7.5), (10.2, 7.2, 10.6), 0.03, 0.025, "M_metal_grey", seg=6)
    for k, z in enumerate((9.4, 9.8, 10.2)):
        L = 1.4 - 0.25 * k
        mb.cylinder((10.2 - L / 2, 7.2, z), (10.2 + L / 2, 7.2, z), 0.012, 0.012, "M_metal_grey", seg=5)
    mb.cylinder((10.2, 7.2, 9.0), (10.2, 6.5, 7.5), 0.01, 0.01, "M_metal_grey", seg=4)
    # wall-mounted PA grille + wire bracket on the side façade
    mb.box(side, 5.6, 6.1, 5.5, 5.95, -0.12, 0.0, "M_metal_horn")
    mb.box(side, 5.65, 6.05, 5.55, 5.9, -0.125, -0.12, "M_metal_grey")
    mb.cylinder(side.p(3.0, 6.0, 0.0), side.p(3.0, 6.0, -0.35), 0.02, 0.02, "M_metal_grey", seg=6)
    mb.empty("wire_bracket", side.p(3.0, 6.0, -0.35))

    # --- boarded neighbour to the east ----------------------------------
    nb = Frame((12, 0, 0), (1, 0, 0), (0, 0, 1), (0, 1, 0))
    NH = 5.6
    nb_open = [(0.8, 6.7, 0.4, 3.0), (1.6, 2.6, 3.7, 4.8), (4.9, 5.9, 3.7, 4.8)]
    wall_with_openings(mb, nb, 7.5, NH, 0.3, nb_open, "M_brick")
    mb.box(nb, 0.8, 6.7, 0.4, 3.0, 0.03, 0.05, "M_plywood")
    for vv in (0.9, 1.7, 2.5):
        mb.box(nb, 0.6, 6.9, vv - 0.06, vv + 0.06, -0.01, 0.03, "M_plywood")
    for c in (2.1, 5.4):
        sash_window(mb, nb, c - 0.5, c + 0.5, 3.7, 4.8, kind="boarded" if c < 3 else "glass")
    mb.box(nb, 0, 7.5, 0.0, 0.4, -0.04, 0.0, "M_trim_stone")
    mb.box(nb, 0, 7.5, 3.15, 3.4, -0.1, 0.0, "M_fascia")
    mb.box(nb, 0, 7.5, NH, NH + 0.1, -0.06, 0.35, "M_trim_stone")
    mb.wbox((12.3, 0.3, 0.0), (19.2, 8.7, NH), "M_plaster_dark", inward=True, skip=("w0",))
    nbe = Frame((19.5, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0))
    wall_with_openings(mb, nbe, 9.0, NH, 0.3, [], "M_brick")
    return mb.finish(collision=True)


def build_clapboard_house() -> bpy.types.Object:
    """Two-storey timber house with a front gable, across the side street."""
    mb = MB("SM_vs0_clapboard_house")
    x0, x1, y0, y1 = -21.0, -13.0, 1.0, 10.0
    base, wall_h = 0.6, 2 * STOREY
    W, D = x1 - x0, y1 - y0
    T = 0.22
    mb.wbox((x0 - 0.05, y0 - 0.05, 0.0), (x1 + 0.05, y1 + 0.05, base), "M_concrete", skip=("w0",))
    front = Frame((x0, y0, base), (1, 0, 0), (0, 0, 1), (0, 1, 0))
    side = Frame((x1, y0, base), (0, 1, 0), (0, 0, 1), (-1, 0, 0))
    back = Frame((x1, y1, base), (-1, 0, 0), (0, 0, 1), (0, -1, 0))
    west = Frame((x0, y1, base), (0, -1, 0), (0, 0, 1), (1, 0, 0))
    g0, g1 = 0.95, 3.05          # ground-floor window sill/head (above base)
    u0_, u1_ = 3.75, 5.85        # upper
    front_open = [(5.6, 6.6, 0.0, 2.55), (1.4, 2.3, g0, g1), (3.4, 4.3, g0, g1),
                  (1.4, 2.3, u0_, u1_), (3.4, 4.3, u0_, u1_), (5.65, 6.55, u0_, u1_)]
    side_open = [(1.5, 2.4, g0, g1), (5.5, 6.4, g0, g1), (1.5, 2.4, u0_, u1_), (4.0, 4.9, u0_, u1_), (6.6, 7.5, u0_, u1_)]
    wall_with_openings(mb, front, W, wall_h, T, front_open, "M_clapboard", reveal_mat="M_trim_cream")
    wall_with_openings(mb, side, D, wall_h, T, side_open, "M_clapboard", reveal_mat="M_trim_cream")
    wall_with_openings(mb, back, W, wall_h, T, [], "M_clapboard")
    wall_with_openings(mb, west, D, wall_h, T, [], "M_clapboard")
    for (a, b, c, d) in front_open[1:]:
        kind = "lit" if (a, c) == (3.4, u0_) else "glass"
        sash_window(mb, front, a, b, c, d, kind=kind, frame="M_trim_cream", recess=0.08, sill=False, lintel=False, trim="M_trim_cream")
    for i, (a, b, c, d) in enumerate(side_open):
        sash_window(mb, side, a, b, c, d, kind="boarded" if i == 0 else "glass", frame="M_trim_cream",
                    recess=0.08, sill=False, lintel=False, trim="M_trim_cream")
    door(mb, front, 5.6, 6.6, 0.0, 2.55, recess=0.1, leaf="M_door_oxblood", frame="M_trim_cream")
    # door hood on brackets
    mb.box(front, 5.3, 6.9, 2.75, 2.85, -0.75, 0.0, "M_trim_cream")
    mb.box(front, 5.3, 6.9, 2.85, 2.9, -0.78, 0.0, "M_shingles")
    for uu in (5.38, 6.82):
        mb.box(front, uu - 0.04, uu + 0.04, 2.3, 2.75, -0.5, 0.0, "M_trim_cream")
    # front steps down to the pavement (pavement top is z = 0.15)
    for k in range(3):
        mb.wbox((x0 + 5.35, y0 - 0.32 * (k + 1), 0.0), (x0 + 6.85, y0 - 0.32 * k, base - 0.15 * k), "M_concrete", skip=("w0",))
    # corner boards, frieze
    for F, L in ((front, W), (side, D), (back, W), (west, D)):
        mb.box(F, 0.0, 0.14, 0.0, wall_h, -0.035, 0.0, "M_trim_cream")
        mb.box(F, L - 0.14, L, 0.0, wall_h, -0.035, 0.0, "M_trim_cream")
        mb.box(F, 0.0, L, wall_h - 0.28, wall_h, -0.04, 0.0, "M_trim_cream")
        mb.box(F, 0.0, L, STOREY - 0.08, STOREY + 0.06, -0.03, 0.0, "M_trim_cream")
    # gables (front + back) and roof
    rise = 2.8
    top = base + wall_h
    for F in (front, back):
        mb.prism(F, [(0, wall_h), (W, wall_h), (W / 2, wall_h + rise)], 0.0, T, "M_clapboard")
    mb.box(front, W / 2 - 0.3, W / 2 + 0.3, wall_h + 0.9, wall_h + 1.6, -0.06, 0.0, "M_trim_cream")   # gable vent
    for k in range(6):
        vv = wall_h + 0.98 + k * 0.1
        mb.box(front, W / 2 - 0.24, W / 2 + 0.24, vv, vv + 0.04, -0.09, -0.06, "M_trim_cream")
    pitch = math.atan2(rise, W / 2)
    over, ov_end, slab = 0.45, 0.4, 0.12
    L = (W / 2 + over) / math.cos(pitch)
    for sgn in (-1, 1):
        ex = (x0 - over) if sgn < 0 else (x1 + over)
        ez = top - over * math.tan(pitch)
        up_dir = Vector((-sgn * math.cos(pitch), 0, math.sin(pitch)))
        nrm = Vector((sgn * math.sin(pitch), 0, math.cos(pitch)))
        F = Frame((ex, y0 - ov_end, ez + 0.02), (0, 1, 0), up_dir, nrm)
        mb.box(F, 0.0, D + 2 * ov_end, 0.0, L + 0.06, 0.0, slab, "M_shingles")
        mb.box(F, 0.0, D + 2 * ov_end, -0.02, 0.18, -0.18, 0.0, "M_trim_cream")             # fascia
        for yy in (0.0, D + 2 * ov_end - 0.05):                                           # barge boards
            mb.box(F, yy, yy + 0.05, 0.0, L + 0.06, -0.2, slab, "M_trim_cream")
    # chimney + aerial
    mb.wbox((x0 + 5.8, y0 + 5.0, top - 1.0), (x0 + 6.6, y0 + 5.8, top + rise + 0.9), "M_brick")
    mb.wbox((x0 + 5.72, y0 + 4.92, top + rise + 0.9), (x0 + 6.68, y0 + 5.88, top + rise + 1.0), "M_trim_stone")
    ax, ay, az = x0 + 6.2, y0 + 5.4, top + rise + 1.0
    mb.cylinder((ax, ay, az), (ax, ay, az + 2.4), 0.025, 0.02, "M_metal_grey", seg=6)
    for k in range(4):
        z = az + 1.2 + 0.35 * k
        Lb = 1.2 - 0.18 * k
        mb.cylinder((ax, ay - Lb / 2, z), (ax, ay + Lb / 2, z), 0.01, 0.01, "M_metal_grey", seg=5)
    # interiors: lit upper room behind the "lit" window, dark elsewhere
    mb.wbox((x0 + T, y0 + T, base + STOREY + 0.1), (x1 - T, y1 - T, top - 0.05), "M_plaster", inward=True)
    mb.wbox((x0 + T, y0 + T, base), (x1 - T, y1 - T, base + STOREY - 0.05), "M_plaster_dark", inward=True)
    mb.empty("window_light", front.p(3.85, u0_ + 1.0, 1.6))
    return mb.finish(collision=True)


def build_streetlamp() -> bpy.types.Object:
    mb = MB("SM_vs0_streetlamp_sodium")
    mb.cylinder((0, 0, -0.05), (0, 0, 0.1), 0.24, 0.22, "M_concrete", seg=12)
    mb.cylinder((0, 0, 0.1), (0, 0, 0.62), 0.13, 0.1, "M_metal_grey", seg=12)
    mb.cylinder((0, 0, 0.6), (0, 0, 6.4), 0.085, 0.055, "M_metal_grey", seg=12)
    p0, p1, p2 = Vector((0, 0, 6.3)), Vector((0, -0.2, 7.0)), Vector((0, -1.7, 6.82))
    prev = p0
    for i in range(1, 11):
        t = i / 10
        p = (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2
        mb.cylinder(prev, p, 0.042, 0.04, "M_metal_grey", seg=8, caps=(False, i == 10))
        prev = p
    mb.ellipsoid((0, -2.0, 6.8), (0.17, 0.45, 0.12), "M_metal_grey")
    mb.ellipsoid((0, -2.04, 6.74), (0.13, 0.34, 0.08), "M_lamp_glass", lower_only=True)
    mb.empty("light_anchor", (0, -2.04, 6.62))
    return mb.finish()


def build_pa_horn_pole() -> bpy.types.Object:
    mb = MB("SM_vs0_pa_horn_pole")
    mb.cylinder((0, 0, -0.05), (0, 0, 0.12), 0.2, 0.18, "M_concrete", seg=10)
    mb.cylinder((0, 0, 0.1), (0, 0, 6.9), 0.075, 0.06, "M_metal_livery", seg=10)
    mb.cylinder((0, 0, 6.9), (0, 0, 7.0), 0.08, 0.08, "M_metal_livery", seg=10)
    profile = [(0.6 * (i / 10), 0.045 + 0.27 * (i / 10) ** 2.4) for i in range(11)]
    tilt = math.radians(14)
    for k, ang in enumerate((math.radians(-90), math.radians(30), math.radians(150))):
        d = Vector((math.cos(ang) * math.cos(tilt), math.sin(ang) * math.cos(tilt), -math.sin(tilt)))
        base = Vector((0, 0, 6.55)) + Vector((math.cos(ang), math.sin(ang), 0)) * 0.16
        mb.cylinder((0, 0, 6.55), base, 0.022, 0.022, "M_metal_livery", seg=6)
        mb.cylinder(base - d * 0.02, base + d * 0.16, 0.085, 0.07, "M_metal_horn", seg=10)
        mb.revolve_shell(base + d * 0.16, d, profile, "M_metal_horn")
    mb.box(Frame((0.07, -0.12, 2.6), (0, 1, 0), (0, 0, 1), (1, 0, 0)), 0.0, 0.24, 0.0, 0.36, 0.0, 0.16, "M_metal_grey")
    mb.cylinder((0.13, 0.0, 2.96), (0.13, 0.0, 6.5), 0.015, 0.015, "M_metal_grey", seg=5)
    mb.empty("sound_anchor", (0, 0, 6.5))
    return mb.finish()


def build_utility_pole() -> bpy.types.Object:
    mb = MB("SM_vs0_utility_pole")
    mb.cylinder((0, 0, -0.2), (0, 0, 9.6), 0.15, 0.115, "M_wood", seg=10, smooth=True)
    F = Frame((0, 0, 8.85), (1, 0, 0), (0, 0, 1), (0, 1, 0))
    mb.box(F, -1.2, 1.2, 0.0, 0.12, -0.06 - 0.12, -0.06 + 0.0, "M_wood")
    for x in (-1.05, -0.4, 0.4, 1.05):
        mb.cylinder((x, -0.12, 8.97), (x, -0.12, 9.12), 0.035, 0.03, "M_insulator", seg=8)
        mb.cylinder((x, -0.12, 9.08), (x, -0.12, 9.1), 0.05, 0.05, "M_insulator", seg=8)
        mb.empty(f"wire_{['a', 'b', 'c', 'd'][[-1.05, -0.4, 0.4, 1.05].index(x)]}", (x, -0.12, 9.12))
    for s in (-1, 1):  # crossarm braces
        mb.cylinder((0, -0.14, 8.2), (0.7 * s, -0.14, 8.85), 0.015, 0.015, "M_metal_grey", seg=4)
    mb.cylinder((0, 0.38, 7.0), (0, 0.38, 7.85), 0.27, 0.27, "M_metal_grey", seg=12)
    mb.cylinder((0, 0.38, 7.85), (0, 0.38, 7.95), 0.29, 0.22, "M_metal_grey", seg=12)
    mb.cylinder((0, 0.16, 7.5), (0, 0.0, 7.5), 0.03, 0.03, "M_metal_grey", seg=5)
    for k in range(7):  # step bolts
        z = 2.5 + k * 0.45
        a = (k % 2) * math.pi
        mb.cylinder((0, 0, z), (0.3 * math.cos(a), 0.3 * math.sin(a), z), 0.012, 0.012, "M_metal_grey", seg=4)
    mb.empty("wire_low", (0, -0.16, 7.2))
    mb.cylinder((0, -0.14, 7.2), (0, -0.2, 7.2), 0.02, 0.02, "M_insulator", seg=6)
    return mb.finish()


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    print(f"Building VS-0 beauty corner assets -> {OUT}")
    for builder, filename in (
        (build_ground, "SM_vs0_ground.glb"),
        (build_corner_building, "SM_vs0_corner_building.glb"),
        (build_clapboard_house, "SM_vs0_clapboard_house.glb"),
        (build_streetlamp, "SM_vs0_streetlamp_sodium.glb"),
        (build_pa_horn_pole, "SM_vs0_pa_horn_pole.glb"),
        (build_utility_pole, "SM_vs0_utility_pole.glb"),
    ):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        export(builder(), filename)
    print("done")


main()
