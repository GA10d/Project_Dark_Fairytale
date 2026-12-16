# -*- coding: utf-8 -*-
"""
Low-poly model builder for Project Dark Fairytale (Godot 4 tactics demo).

Run headless:
    "F:/Blender/blender.exe" -b --factory-startup -P build_models.py            # all models
    "F:/Blender/blender.exe" -b --factory-startup -P build_models.py -- fire01  # subset

Conventions (game code depends on them):
  * meters, 1 tile = 1 m, origin = centre of feet on the ground
  * character front faces Blender -Y  (glTF/Godot +Z after export_yup)
  * rigid parts, each a separate mesh object whose origin sits at its pivot,
    parented in a hierarchy under a root EMPTY named exactly like the model
  * flat shaded, seeded vertex jitter, Principled BSDF base colour (+emission)
"""
import bpy
import bmesh
import math
import random
import zlib
import os
import sys
import json
from mathutils import Vector, Matrix, Euler

import numpy as np

OUT_DIR = "F:/Documents/GitHub/Project_Dark_Fairytale/Game/godot/assets/models"
PREV_DIR = OUT_DIR + "/_preview"
SHEET_DIR = os.environ.get("MODEL_SHEET_DIR", "")   # optional: contact sheets for review

pi = math.pi


def V(*a):
    return Vector(a)


def rad(d):
    return d * pi / 180.0


def lerp(a, b, t):
    return a + (b - a) * t


def interp(table, x):
    """piecewise linear interpolation over [(x, y), ...] sorted by x"""
    if x <= table[0][0]:
        return table[0][1]
    for (x0, y0), (x1, y1) in zip(table, table[1:]):
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            return y0 + (y1 - y0) * t
    return table[-1][1]


def poly_at(pts, t):
    """point + tangent at normalized arc length t along a polyline"""
    pts = [Vector(p) for p in pts]
    lens = [(b - a).length for a, b in zip(pts, pts[1:])]
    total = sum(lens)
    target = t * total
    acc = 0.0
    for i, L in enumerate(lens):
        if acc + L >= target or i == len(lens) - 1:
            u = (target - acc) / L if L > 0 else 0
            u = max(0.0, min(1.0, u))
            return pts[i].lerp(pts[i + 1], u), (pts[i + 1] - pts[i]).normalized()
        acc += L
    return pts[-1], (pts[-1] - pts[-2]).normalized()


# ----------------------------------------------------------------------------
# materials
# ----------------------------------------------------------------------------
def srgb(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple((x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c)


def mat(name, hexcol, emit=0.0, alpha=1.0, rough=0.85):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    col = srgb(hexcol) + (1.0,)
    b.inputs['Base Color'].default_value = col
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = 0.0
    if emit > 0:
        b.inputs['Emission Color'].default_value = col
        b.inputs['Emission Strength'].default_value = emit
    if alpha < 1.0:
        b.inputs['Alpha'].default_value = alpha
        for attr, val in (('surface_render_method', 'BLENDED'), ('blend_method', 'BLEND')):
            try:
                setattr(m, attr, val)
            except Exception:
                pass
    try:
        m.use_backface_culling = False
    except Exception:
        pass
    m.diffuse_color = col[:3] + (alpha,)
    return m


# ----------------------------------------------------------------------------
# part builder
# ----------------------------------------------------------------------------
PARTS = []


class Part:
    """One rigid mesh object. Geometry is authored in model (world) space,
    the origin is moved to `pivot` when the object is built."""

    def __init__(self, name, pivot=(0, 0, 0), parent=None, jit=0.006):
        self.name = name
        self.pivot = Vector(pivot)
        self.parent = parent
        self.jit = jit
        self.bm = bmesh.new()
        self.jl = self.bm.verts.layers.float.new('jit')
        self.mats = []
        self.obj = None
        PARTS.append(self)

    # -- helpers --------------------------------------------------------------
    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _newv(self, co, j):
        v = self.bm.verts.new(Vector(co))
        v[self.jl] = self.jit if j is None else j
        return v

    def _tagops(self, verts, m, j):
        idx = self.mi(m)
        for v in verts:
            v[self.jl] = self.jit if j is None else j
            for f in v.link_faces:
                f.material_index = idx

    def xf(self, verts, M, center=(0, 0, 0)):
        c = Vector(center)
        M3 = M.to_3x3() if len(M) == 4 else M
        for v in verts:
            v.co = c + M3 @ (v.co - c)
        return verts

    def dent(self, p, radius, depth, direction):
        p = Vector(p)
        d = Vector(direction).normalized()
        for v in self.bm.verts:
            dist = (v.co - p).length
            if dist < radius:
                v.co += d * depth * (1.0 - dist / radius)

    # -- primitives -----------------------------------------------------------
    def rings(self, rings, m, closed=True, cap0=False, cap1=False, fm=None, j=None,
              cap_mat=None, loop=False, tri=False):
        vr = [[self._newv(p, j) for p in ring] for ring in rings]
        out = []

        def add(vs, mm):
            if len(set(vs)) < 3:
                return
            try:
                f = self.bm.faces.new(vs)
            except ValueError:
                return
            f.material_index = self.mi(mm)
            out.append(f)

        nr = len(vr)
        pairs = [(i, i + 1) for i in range(nr - 1)]
        if loop:
            pairs.append((nr - 1, 0))
        for i, i2 in pairs:
            A, B = vr[i], vr[i2]
            if len(A) == 1 and len(B) == 1:
                continue
            n = max(len(A), len(B))
            rng = range(n if closed else n - 1)
            for k in rng:
                mm = fm(i, k) if fm else m
                if len(A) == 1:
                    add([A[0], B[k], B[(k + 1) % n]], mm)
                elif len(B) == 1:
                    add([A[k], A[(k + 1) % n], B[0]], mm)
                elif tri:
                    a0, a1, b0, b1 = A[k], A[(k + 1) % n], B[k], B[(k + 1) % n]
                    if (i + k) % 2 == 0:
                        add([a0, a1, b1], mm)
                        add([a0, b1, b0], fm(i, k + 0.5) if fm else m)
                    else:
                        add([a0, a1, b0], mm)
                        add([a1, b1, b0], fm(i, k + 0.5) if fm else m)
                else:
                    add([A[k], A[(k + 1) % n], B[(k + 1) % n], B[k]], mm)
        cm = cap_mat or m
        if cap0 and len(vr[0]) > 2:
            add(vr[0][::-1], cm)
        if cap1 and len(vr[-1]) > 2:
            add(vr[-1], cm)
        return [v for r in vr for v in r]

    def loft(self, pts, radii, m, sides=6, cap0=True, cap1=True, phase=0.0, fm=None, j=None,
             cap_mat=None):
        pts = [Vector(p) for p in pts]
        n = len(pts)
        tans = []
        for i in range(n):
            a = pts[max(i - 1, 0)]
            b = pts[min(i + 1, n - 1)]
            tans.append((b - a).normalized())
        frames = [tans[0].to_track_quat('Z', 'Y').to_matrix()]
        for i in range(1, n):
            q = tans[i - 1].rotation_difference(tans[i])
            frames.append(q.to_matrix() @ frames[-1])
        rings = []
        for i, p in enumerate(pts):
            r = radii[i]
            rx, ry = (r, r) if isinstance(r, (int, float)) else r
            if rx < 1e-6 and ry < 1e-6:
                rings.append([p])
                continue
            ring = []
            for k in range(sides):
                a = 2 * pi * k / sides + phase
                ring.append(p + frames[i] @ Vector((math.cos(a) * rx, math.sin(a) * ry, 0)))
            rings.append(ring)
        return self.rings(rings, m, True, cap0, cap1, fm, j, cap_mat)

    def lathe(self, prof, m, sides=8, phase=0.0, pfn=None, cap0=True, cap1=True, fm=None, j=None,
              cap_mat=None, center=(0, 0, 0), tri=False):
        """prof entries: (z, r) or (z, rx, ry, yoff, xoff); z absolute"""
        rings = []
        cen = Vector(center)
        for i, pr in enumerate(prof):
            z = pr[0]
            rx = pr[1]
            ry = pr[2] if len(pr) > 2 else rx
            yo = pr[3] if len(pr) > 3 else 0.0
            xo = pr[4] if len(pr) > 4 else 0.0
            c = Vector((cen.x + xo, cen.y + yo, z))
            if rx < 1e-6:
                rings.append([c])
                continue
            ring = []
            for k in range(sides):
                t = 2 * pi * k / sides + phase
                p = c + Vector((math.cos(t) * rx, math.sin(t) * ry, 0))
                if pfn:
                    p = pfn(i, k, t, p)
                ring.append(p)
            rings.append(ring)
        return self.rings(rings, m, True, cap0, cap1, fm, j, cap_mat, tri=tri)

    def ico(self, c, r, m, sub=1, rot=(0, 0, 0), j=None):
        s = Vector((r, r, r)) if isinstance(r, (int, float)) else Vector(r)
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0,
                                         matrix=Matrix.LocRotScale(Vector(c), Euler(rot), s))
        self._tagops(res['verts'], m, j)
        return res['verts']

    def box(self, c, size, m, rot=(0, 0, 0), j=None):
        res = bmesh.ops.create_cube(self.bm, size=1.0,
                                    matrix=Matrix.LocRotScale(Vector(c), Euler(rot), Vector(size)))
        self._tagops(res['verts'], m, j)
        return res['verts']

    def bar(self, a, b, w, m, sides=4, j=None):
        return self.loft([a, b], [w, w], m, sides=sides, phase=pi / sides, j=j)

    def cone(self, a, b, r, m, sides=4, j=None):
        return self.loft([a, b], [r, 0.0], m, sides=sides, j=j)

    def disc(self, c, nrm, r, m, sides=6, j=None, phase=0.0):
        q = Vector(nrm).normalized().to_track_quat('Z', 'Y').to_matrix()
        rx, ry = (r, r) if isinstance(r, (int, float)) else r
        ring = [Vector(c) + q @ Vector((math.cos(a) * rx, math.sin(a) * ry, 0))
                for a in [2 * pi * k / sides + phase for k in range(sides)]]
        return self.rings([ring], m, cap1=True, j=j)

    def torus(self, c, R, r, m, axis='Z', segs=8, sides=4, sa=1.0, sb=1.0, j=None):
        c = Vector(c)
        if axis == 'Z':
            a, b, n = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1)
        elif axis == 'Y':
            a, b, n = V(1, 0, 0), V(0, 0, 1), V(0, 1, 0)
        else:
            a, b, n = V(0, 1, 0), V(0, 0, 1), V(1, 0, 0)
        rings = []
        for i in range(segs):
            t = 2 * pi * i / segs
            q = c + a * math.cos(t) * R * sa + b * math.sin(t) * R * sb
            rd = (a * math.cos(t) * sa + b * math.sin(t) * sb).normalized()
            rings.append([q + rd * math.cos(u) * r + n * math.sin(u) * r
                          for u in [2 * pi * k / sides for k in range(sides)]])
        return self.rings(rings, m, closed=True, loop=True, j=j)


# ----------------------------------------------------------------------------
# build / export / render
# ----------------------------------------------------------------------------
def clean():
    for coll in (bpy.data.objects, bpy.data.meshes, bpy.data.materials, bpy.data.lights,
                 bpy.data.cameras, bpy.data.worlds, bpy.data.images):
        for x in list(coll):
            coll.remove(x)
    for c in list(bpy.data.collections):
        bpy.data.collections.remove(c)


def build(model):
    sc = bpy.context.scene
    root = bpy.data.objects.new(model, None)
    root.empty_display_type = 'PLAIN_AXES'
    root.empty_display_size = 0.2
    sc.collection.objects.link(root)
    meshes = []
    tris = 0
    for P in PARTS:
        bm = P.bm
        rng = random.Random(zlib.crc32((model + '/' + P.name).encode()))
        for v in bm.verts:
            a = v[P.jl]
            if a > 0:
                z0 = v.co.z
                v.co += Vector((rng.uniform(-a, a), rng.uniform(-a, a), rng.uniform(-a, a)))
                if z0 >= -1e-6 and v.co.z < 0:
                    v.co.z = 0.0
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        for f in bm.faces:
            f.smooth = False
        bmesh.ops.translate(bm, vec=-P.pivot, verts=bm.verts[:])
        me = bpy.data.meshes.new(P.name)
        bm.to_mesh(me)
        bm.free()
        for mm in P.mats:
            me.materials.append(mm)
        ob = bpy.data.objects.new(P.name, me)
        sc.collection.objects.link(ob)
        if P.parent is None:
            ob.parent = root
            ob.location = P.pivot
        else:
            ob.parent = P.parent.obj
            ob.location = P.pivot - P.parent.pivot
        P.obj = ob
        meshes.append(ob)
        tris += sum(len(p.vertices) - 2 for p in me.polygons)
    bpy.context.view_layer.update()
    pivots = {P.name: tuple(round(c, 4) for c in P.pivot) for P in PARTS}
    parents = {P.name: (P.parent.name if P.parent else model) for P in PARTS}
    return root, meshes, tris, pivots, parents


def export(model, root):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in [root] + list(root.children_recursive):
        o.select_set(True)
    bpy.context.view_layer.objects.active = root
    path = os.path.join(OUT_DIR, model + '.glb')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True,
                              export_apply=True, export_yup=True, export_animations=False,
                              export_cameras=False, export_lights=False)
    return path


def setup_render():
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    try:
        sc.eevee.taa_render_samples = 24
    except Exception:
        pass
    sc.view_settings.view_transform = 'Standard'
    sc.render.film_transparent = False
    w = bpy.data.worlds.new('PreviewWorld')
    sc.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND')
    bg.inputs[0].default_value = (0.16, 0.16, 0.17, 1)
    bg.inputs[1].default_value = 1.0
    for nm, d, e in (('Key', V(-0.55, -0.75, 0.9), 3.2), ('Rim', V(0.7, 0.8, 0.5), 1.4)):
        ld = bpy.data.lights.new(nm, 'SUN')
        ld.energy = e
        ld.angle = rad(8)
        lo = bpy.data.objects.new(nm, ld)
        lo.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        sc.collection.objects.link(lo)
    cd = bpy.data.cameras.new('PreviewCam')
    cd.type = 'ORTHO'
    cd.clip_end = 100
    cam = bpy.data.objects.new('PreviewCam', cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def render_views(model, meshes):
    cam = setup_render()
    sc = bpy.context.scene
    pts = []
    for o in meshes:
        mw = o.matrix_world
        pts += [mw @ v.co for v in o.data.vertices]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    center = (mn + mx) / 2

    def shoot(path, az, el, res):
        d = Vector((math.sin(rad(az)) * math.cos(rad(el)), -math.cos(rad(az)) * math.cos(rad(el)),
                    math.sin(rad(el))))
        q = (-d).to_track_quat('-Z', 'Y')
        R = q.to_matrix()
        Ri = R.transposed()
        cs = [Ri @ (p - center) for p in pts]
        xs = [c.x for c in cs]
        ys = [c.y for c in cs]
        cx = (max(xs) + min(xs)) / 2
        cy = (max(ys) + min(ys)) / 2
        cam.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * 1.12
        cam.location = center + R @ Vector((cx, cy, 0)) + d * 20
        cam.rotation_euler = q.to_euler()
        sc.render.resolution_x = res
        sc.render.resolution_y = res
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)

    os.makedirs(PREV_DIR, exist_ok=True)
    front = os.path.join(PREV_DIR, model + '.png')
    shoot(front, 35, 22, 800)
    if SHEET_DIR:
        os.makedirs(SHEET_DIR, exist_ok=True)
        back = os.path.join(SHEET_DIR, model + '_back.png')
        top = os.path.join(SHEET_DIR, model + '_top.png')
        side = os.path.join(SHEET_DIR, model + '_side.png')
        shoot(back, 215, 22, 400)
        shoot(top, 15, 60, 400)
        shoot(side, 90, 8, 400)
        make_sheet([front, back, top, side], os.path.join(SHEET_DIR, model + '_sheet.png'))
    return (tuple(round(c, 3) for c in mn), tuple(round(c, 3) for c in mx))


def make_sheet(paths, out, tile=400):
    tiles = []
    for p in paths:
        im = bpy.data.images.load(p)
        if im.size[0] != tile:
            im.scale(tile, tile)
        a = np.empty(tile * tile * 4, dtype=np.float32)
        im.pixels.foreach_get(a)
        tiles.append(a.reshape(tile, tile, 4))
        bpy.data.images.remove(im)
    sheet = np.concatenate(tiles, axis=1)
    oi = bpy.data.images.new('sheet', tile * len(tiles), tile, alpha=True)
    oi.pixels.foreach_set(sheet.ravel())
    oi.filepath_raw = out
    oi.file_format = 'PNG'
    oi.save()
    bpy.data.images.remove(oi)


# ----------------------------------------------------------------------------
# shared bits
# ----------------------------------------------------------------------------
def gothic_lantern(T, parent, frame_mat, core_mat, name='Lantern', core_name='LanternCore',
                   scale=1.0, square=False):
    """T = top hook/ring point (pivot). Hangs down ~0.3*scale."""
    s = scale
    lan = Part(name, T, parent, jit=0.0012 * s)
    X, Y, Z = T.x, T.y, T.z
    sides = 4 if square else 6
    ph = pi / 4 if square else 0.0
    lan.torus(T + V(0, 0, -0.018 * s), 0.016 * s, 0.0045 * s, frame_mat, axis='Y', segs=8, sides=4)
    lan.lathe([(Z - 0.036 * s, 0.0), (Z - 0.05 * s, 0.01 * s), (Z - 0.075 * s, 0.026 * s),
               (Z - 0.098 * s, 0.056 * s), (Z - 0.11 * s, 0.056 * s), (Z - 0.11 * s, 0.03 * s)],
              frame_mat, sides=sides, phase=ph, center=(X, Y, 0), cap1=True)
    rb = 0.05 * s
    zt, zb = Z - 0.11 * s, Z - 0.225 * s
    for k in range(sides):
        a = 2 * pi * k / sides + ph
        a2 = 2 * pi * (k + 1) / sides + ph
        p = V(X + math.cos(a) * rb, Y + math.sin(a) * rb, 0)
        p2 = V(X + math.cos(a2) * rb, Y + math.sin(a2) * rb, 0)
        lan.bar(p + V(0, 0, zt), p + V(0, 0, zb), 0.0045 * s, frame_mat)
        mid = (p + p2) / 2
        # gothic pointed arches (top) and inverted arches (bottom)
        lan.bar(p + V(0, 0, zt - 0.04 * s), mid + V(0, 0, zt - 0.006 * s), 0.0028 * s, frame_mat)
        lan.bar(mid + V(0, 0, zt - 0.006 * s), p2 + V(0, 0, zt - 0.04 * s), 0.0028 * s, frame_mat)
        lan.bar(p + V(0, 0, zb + 0.035 * s), mid + V(0, 0, zb + 0.004 * s), 0.0028 * s, frame_mat)
        lan.bar(mid + V(0, 0, zb + 0.004 * s), p2 + V(0, 0, zb + 0.035 * s), 0.0028 * s, frame_mat)
    lan.lathe([(zb, 0.03 * s), (zb, 0.056 * s), (zb - 0.012 * s, 0.056 * s), (zb - 0.035 * s, 0.03 * s),
               (zb - 0.06 * s, 0.01 * s), (zb - 0.085 * s, 0.0)],
              frame_mat, sides=sides, phase=ph, center=(X, Y, 0), cap0=True)
    cz = Z - 0.168 * s
    core = Part(core_name, (X, Y, cz), lan, jit=0.003 * s)
    core.lathe([(cz - 0.05 * s, 0.0), (cz - 0.012 * s, 0.03 * s), (cz + 0.02 * s, 0.027 * s),
                (cz + 0.048 * s, 0.0)], core_mat, sides=6, center=(X, Y, 0), phase=0.3)
    return lan, core


# ============================================================================
# 1. fire01 - moth-man
# ============================================================================
def m_fire01():
    BLK = mat('MothBlack', '#1c1917')
    GOLD = mat('Gold', '#bb8c36')
    FUR = mat('FurCream', '#ddd0b5')
    BR = mat('WingBrown', '#70492f')
    BRD = mat('WingDarkBrown', '#46291b')
    CRM = mat('WingCream', '#d9c6a2')
    LIN = mat('WingLiningRed', '#a5564a')
    SPOT = mat('EyeSpotDark', '#22140e')
    SPOTC = mat('EyeSpotOrange', '#c5532b')
    EYE = mat('EyeGlowRed', '#ff4a18', emit=5.0)
    GEM = mat('GemRed', '#a01822', emit=0.6)
    CORE = mat('LanternCoreGlow', '#ff7a24', emit=5.0)

    body = Part('Body', (0, 0, 0.80), None, jit=0.004)
    body.lathe([(0.74, 0.0), (0.76, 0.07, 0.05), (0.80, 0.10, 0.068), (0.86, 0.078, 0.058),
                (0.92, 0.086, 0.062), (0.99, 0.112, 0.072), (1.045, 0.13, 0.07),
                (1.085, 0.075, 0.052), (1.10, 0.04, 0.038), (1.17, 0.032, 0.032)],
               BLK, sides=8, cap1=True)
    # gold belt band
    body.lathe([(0.832, 0.083, 0.062), (0.838, 0.094, 0.073), (0.872, 0.094, 0.073), (0.878, 0.083, 0.062)],
               GOLD, sides=8, cap0=False, cap1=False, j=0.002)
    body.lathe([(0.893, 0.085, 0.062), (0.897, 0.092, 0.069), (0.909, 0.092, 0.069), (0.913, 0.085, 0.062)],
               GOLD, sides=8, cap0=False, cap1=False, j=0.002)
    # gold chest V-lines + buckle
    body.bar(V(-0.055, -0.073, 1.035), V(0, -0.067, 0.93), 0.0055, GOLD, j=0.001)
    body.bar(V(0.055, -0.073, 1.035), V(0, -0.067, 0.93), 0.0055, GOLD, j=0.001)
    body.bar(V(0, -0.067, 0.93), V(0, -0.072, 0.875), 0.0055, GOLD, j=0.001)
    body.box(V(0, -0.074, 0.855), (0.03, 0.012, 0.03), GOLD, rot=(0, rad(45), 0), j=0.001)

    # legs
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        leg = Part(nm, (0.065 * s, 0, 0.79), body, jit=0.003)
        leg.loft([V(0.062 * s, 0, 0.82), V(0.068 * s, -0.005, 0.62), V(0.074 * s, -0.012, 0.43),
                  V(0.078 * s, 0.0, 0.26), V(0.08 * s, 0.012, 0.10)],
                 [0.05, 0.042, 0.03, 0.027, 0.02], BLK, sides=6)
        leg.loft([V(0.08 * s, 0.012, 0.11), V(0.082 * s, -0.03, 0.045), V(0.085 * s, -0.10, 0.004)],
                 [0.022, 0.024, 0.0], BLK, sides=5)
        leg.cone(V(0.085 * s, -0.082, 0.014), V(0.086 * s, -0.115, 0.002), 0.009, GOLD, j=0.001)
        leg.cone(V(0.08 * s, 0.02, 0.075), V(0.08 * s, 0.032, 0.0), 0.011, GOLD, j=0.001)
        leg.loft([V(0.08 * s, 0.011, 0.112), V(0.08 * s, 0.011, 0.13)], [0.026, 0.025], GOLD, sides=6, j=0.001)

    # arms
    arms = {}
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.15 * s, -0.025, 1.035)
        E = V(0.265 * s, -0.045 if s > 0 else -0.07, 0.845)
        W = V(0.34 * s, -0.08 if s > 0 else -0.118, 0.668)
        arm = Part(nm, S, body, jit=0.003)
        arms[nm] = arm
        arm.loft([S + V(-0.035 * s, 0, 0.012), S, E, W], [0.042, 0.036, 0.026, 0.019], BLK, sides=6)
        arm.loft([E.lerp(W, 0.6), E.lerp(W, 0.8)], [0.026, 0.024], GOLD, sides=6, j=0.001)
        H = W + V(0.01 * s, -0.004, -0.03)
        arm.ico(H, (0.02, 0.016, 0.03), BLK, sub=1, j=0.002)
        for f in range(4):
            o = f - 1.5
            b = H + V(0.004 * s, -0.011 * o, -0.022)
            p1 = b + V(0.012 * s, -0.012 * o, -0.04)
            p2 = p1 + V(0.002 * s, -0.008 * o - 0.012, -0.035)
            p3 = p2 + V(-0.008 * s, -0.012, -0.012)
            arm.loft([b, p1, p2, p3], [0.0065, 0.0055, 0.004, 0.0], BLK, sides=4, j=0.001)
        tb = H + V(-0.004 * s, -0.016, -0.005)
        arm.loft([tb, tb + V(-0.004 * s, -0.03, -0.03), tb + V(-0.01 * s, -0.035, -0.055)],
                 [0.006, 0.004, 0.0], BLK, sides=4, j=0.001)

    # lantern hanging from right hand
    T = V(-0.362, -0.125, 0.585)
    armR = arms['ArmR']
    armR.loft([T + V(0.004, 0.0, 0.07), T + V(0.0, 0.0, 0.0)], [0.0025, 0.0025], GOLD, sides=3, j=0.0)
    gothic_lantern(T, armR, GOLD, CORE, scale=1.0)

    # collar ruff
    col = Part('Collar', (0, 0, 1.075), body, jit=0.007)
    col.torus(V(0, 0.005, 1.08), 0.085, 0.035, FUR, axis='Z', segs=10, sides=5, sb=0.85)

    def spike_ring(n, r0, z0, r1, z1, rad0, off, skip_front=0.0, shrink_front=1.0):
        for k in range(n):
            a = 2 * pi * k / n + off
            front = abs(math.atan2(math.sin(a + pi / 2), math.cos(a + pi / 2)))  # 0 at front (-Y)
            if front < skip_front:
                continue
            f = 1.0 if front > 0.9 else shrink_front
            d = V(math.cos(a), math.sin(a) * 0.85, 0)
            base = V(0, 0.005, z0) + d * r0
            tip = V(0, 0.005, lerp(z0, z1, f)) + d * lerp(r0, r1, f)
            mid = base.lerp(tip, 0.4) + V(0, 0, 0.012)
            col.loft([base, mid, tip], [rad0, rad0 * 0.8, 0.0], FUR, sides=4, phase=pi / 4 + k * 0.3)

    spike_ring(9, 0.10, 1.06, 0.21, 0.985, 0.035, 0.2)
    spike_ring(11, 0.09, 1.08, 0.205, 1.075, 0.034, 0.0, shrink_front=0.55)
    spike_ring(10, 0.075, 1.10, 0.165, 1.175, 0.03, 0.31, skip_front=0.55)
    col.lathe([(1.035, 0.0), (1.06, 0.016), (1.088, 0.0)], GEM, sides=4, center=(0, -0.112, 0), j=0.001)
    col.box(V(0, -0.104, 1.06), (0.03, 0.01, 0.04), GOLD, rot=(0, rad(45), 0), j=0.001)

    # head
    hd = Part('Head', (0, 0, 1.14), body, jit=0.0045)
    hd.ico(V(0, -0.004, 1.222), (0.074, 0.07, 0.092), BLK, sub=1)
    hd.loft([V(0, -0.02, 1.17), V(0, -0.05, 1.145)], [(0.035, 0.025), 0.0], BLK, sides=5)
    for s in (1, -1):
        hd.ico(V(0.034 * s, -0.056, 1.228), (0.025, 0.012, 0.016), EYE, sub=1,
               rot=(0, rad(-25 * s), rad(27 * s)), j=0.0015)
        pts = [V(0.022 * s, -0.02, 1.29), V(0.05 * s, -0.016, 1.35), V(0.095 * s, -0.006, 1.405),
               V(0.15 * s, 0.008, 1.448)]
        hd.loft(pts, [0.008, 0.006, 0.005, 0.0035], BLK, sides=4, j=0.001)
        for i in range(8):
            t = 0.18 + 0.1 * i
            p, tg = poly_at(pts, t)
            perp = tg.cross(V(0, 1, 0)).normalized()
            L = 0.05 * (1.0 - 0.65 * t)
            for sgn in (1, -1):
                d = (perp * sgn * 0.85 + tg * 0.55).normalized()
                hd.loft([p, p + d * L], [0.0045, 0.0], BLK, sides=3, j=0.0008)
        tip = pts[-1]
        tg = (pts[-1] - pts[-2]).normalized()
        hd.loft([tip - tg * 0.004, tip + tg * 0.026], [0.006, 0.0], GOLD, sides=4, j=0.0005)

    # moth-wing cloak
    TOP, YO = 1.085, 0.035
    Ltab = [(0.0, 0.80), (0.35, 0.87), (0.72, 0.95), (1.0, 0.76)]

    def CP(u, v):
        tt = max(0.0, min(1.0, (v - 0.42) / 0.5))
        th = u * rad(97 + 25 * tt * tt * (3 - 2 * tt))
        au = abs(u)
        rx = 0.165 + 0.245 * (v ** 0.85)
        ry = 0.10 + 0.12 * v
        return V(math.sin(th) * rx, math.cos(th) * ry + YO, TOP - v * interp(Ltab, au))

    def CN(u, v):
        e = 1e-3
        pu = CP(min(u + e, 1), v) - CP(max(u - e, -1), v)
        pv = CP(u, min(v + e, 1)) - CP(u, max(v - e, 0))
        n = pu.cross(pv).normalized()
        p = CP(u, v)
        if n.dot(V(p.x, p.y - YO, 0)) < 0:
            n = -n
        return n

    NU, NV = 16, 10
    us = [-1 + 2 * i / NU for i in range(NU + 1)]
    vs = [i / NV for i in range(NV + 1)]

    def pattern(i, k):
        vc = (i + 0.5) / NV
        uc = -1 + 2 * (k + 0.5) / NU
        au = abs(uc)
        if au < 0.07:
            return BRD
        w = vc - 0.17 * au
        if 0.17 < w < 0.27 or 0.63 < w < 0.73:
            return CRM
        if w < 0.06 or 0.27 <= w < 0.36 or w > 0.80:
            return BRD
        return BR

    ck = Part('Cloak', (0, YO, TOP), body, jit=0.006)
    outer = [[CP(u, v) for u in us] for v in vs]
    ck.rings(outer, BR, closed=False, fm=pattern, tri=True)
    inner = [[CP(u, v) - CN(u, v) * 0.009 for u in us] for v in vs]
    ck.rings(inner, LIN, closed=False, tri=True)
    for (u, v, r1, r2) in ((0.47, 0.60, 0.085, 0.035), (-0.47, 0.60, 0.085, 0.035),
                           (0.86, 0.56, 0.06, 0.024), (-0.86, 0.56, 0.06, 0.024)):
        p, n = CP(u, v), CN(u, v)
        ck.disc(p + n * 0.007, n, (r1, r1 * 1.25), SPOT, sides=8, j=0.002)
        ck.disc(p + n * 0.012, n, (r2, r2 * 1.2), SPOTC, sides=6, j=0.001)


# ============================================================================
# 2. poison01 - 噤声婆 (the hushing crone)
# ============================================================================
SK_PROF = [(0.13, 0.28), (0.17, 0.345), (0.26, 0.385), (0.38, 0.395), (0.50, 0.37), (0.60, 0.315),
           (0.68, 0.24), (0.74, 0.165), (0.785, 0.115)]


def m_poison01():
    PLUM = mat('PlumCloth', '#4a3040')
    PLUMD = mat('PlumDark', '#30202b')
    LIP = mat('MouthLipPlum', '#5c3a4c')
    STA = mat('MouthRibYellowGreen', '#b8c63c')
    STB = mat('MouthRibOlive', '#59661c')
    THR = mat('MouthThroat', '#141006')
    FRA = mat('FrillYellowGreen', '#a9b83a')
    FRB = mat('FrillDarkGreen', '#3d4a17')
    BONE = mat('BoneMask', '#d8ccb6')
    SKIN = mat('PaleSkin', '#cfc2ad')
    VOID = mat('HoodShadow', '#120b10')
    BLK = mat('BirdFootBlack', '#151214')

    sk = Part('Skirt', (0, 0, 0.13), None, jit=0.011)
    NS = 16

    def skirt_pfn(i, k, t, p):
        f = 1.0 if k % 2 == 0 else 0.915
        if i == len(SK_PROF) - 1:
            f = 1.0
        q = V(p.x * f, p.y * f, p.z)
        if i == 0:
            q.z += -0.025 if k % 2 == 0 else 0.012
        return q

    sk.lathe(SK_PROF, PLUM, sides=NS, pfn=skirt_pfn, cap0=True, cap1=True, cap_mat=PLUMD)
    # striped underskirt frill
    sk.lathe([(0.075, 0.235), (0.08, 0.26), (0.16, 0.28)], FRA, sides=24,
             pfn=lambda i, k, t, p: V(p.x * (1.0 if k % 2 else 0.93), p.y * (1.0 if k % 2 else 0.93), p.z),
             fm=lambda i, k: FRA if int(k) % 2 == 0 else FRB, cap0=True, cap1=False, cap_mat=PLUMD, j=0.004)

    def r_at(z):
        return interp(SK_PROF, z)

    mouths = [('Mouth_1', -90.0, 0.30, 1.0), ('Mouth_2', -45.0, 0.5, 0.85), ('Mouth_3', -135.0, 0.5, 0.85),
              ('Mouth_4', 22.5, 0.40, 0.82), ('Mouth_5', 157.5, 0.40, 0.82)]
    for nm, ang, z, s in mouths:
        t = rad(ang)
        r = r_at(z)
        dr = (r_at(z + 0.01) - r_at(z - 0.01)) / 0.02
        p = V(math.cos(t) * r, math.sin(t) * r, z)
        n = V(math.cos(t), math.sin(t), -dr).normalized()
        R = n.to_track_quat('Z', 'Y').to_matrix()
        mp = Part(nm, p, sk, jit=0.004 * s)
        prof = [(-0.065, 0.15, PLUM), (0.0, 0.135, PLUM), (0.042, 0.112, LIP), (0.052, 0.098, LIP),
                (0.046, 0.085, STA), (0.036, 0.06, STA), (0.026, 0.036, STA), (0.019, 0.014, THR),
                (0.017, 0.0, THR)]
        rings = []
        for zi, (zz, rr, _m) in enumerate(prof):
            if rr < 1e-6:
                rings.append([p + R @ V(0, 0, zz * s)])
                continue
            ring = []
            for k in range(12):
                a = 2 * pi * k / 12
                jag = 0.022 * s if (zi in (2, 3) and k % 4 == 1) else (0.008 * s if zi in (2, 3) and k % 2 else 0.0)
                fl = 1.0 + (0.12 if (zi == 2 and k % 4 == 1) else 0.0)
                lo = V(math.cos(a) * rr * s * fl, math.sin(a) * rr * s * 0.82 * fl, zz * s + jag)
                ring.append(p + R @ lo)
            rings.append(ring)

        def mfm(i, k, prof=prof):
            if i == 1:
                return LIP
            if i >= 3:
                if i == len(prof) - 2:
                    return THR
                return STA if int(k) % 2 == 0 else STB
            return prof[i][2]

        mp.rings(rings, PLUM, closed=True, fm=mfm, cap0=True)

    # torso / head
    to = Part('Torso', (0, 0, 0.76), None, jit=0.006)
    to.lathe([(0.72, 0.13, 0.12), (0.80, 0.12, 0.10), (0.88, 0.115, 0.09), (0.93, 0.07, 0.06), (0.95, 0.03)],
             PLUMD, sides=8)

    hd = Part('Head', (0, -0.01, 0.93), to, jit=0.012)
    hood = [(0.83, 0.205, 0.185, 0.03), (0.90, 0.19, 0.175, 0.025), (0.98, 0.15, 0.145, 0.02),
            (1.06, 0.128, 0.13, 0.03), (1.14, 0.1, 0.105, 0.05), (1.20, 0.065, 0.075, 0.08),
            (1.255, 0.0, 0.0, 0.115)]
    hd.lathe(hood, PLUM, sides=9, phase=0.17, cap0=True, cap_mat=PLUMD)
    # back drape folds of the hood
    hd.loft([V(0, 0.12, 1.12), V(0, 0.19, 0.98), V(0, 0.2, 0.84)], [(0.06, 0.03), (0.09, 0.035), (0.1, 0.03)],
            PLUM, sides=5, j=0.01)
    hd.ico(V(0, -0.118, 1.005), (0.074, 0.022, 0.092), VOID, sub=1, j=0.004)
    hd.ico(V(0, -0.132, 1.0), (0.054, 0.024, 0.074), BONE, sub=1, j=0.003)
    hd.loft([V(0, -0.151, 1.035), V(0, -0.163, 0.985)], [0.012, 0.004], BONE, sides=3, phase=pi / 2, j=0.001)
    for s in (1, -1):
        hd.ico(V(0.022 * s, -0.149, 1.018), (0.014, 0.007, 0.01), VOID, sub=1, rot=(0, rad(-12 * s), 0), j=0.001)

    # arms: finger to lips
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.12 * s, -0.04, 0.885)
        E = V(0.185 * s, -0.165, 0.775)
        W = V(0.06 * s, -0.205, 0.905) if s > 0 else V(0.045 * s, -0.215, 0.915)
        arm = Part(nm, S, to, jit=0.003)
        arm.loft([S + V(-0.03 * s, 0.01, 0.01), S, E, W], [0.03, 0.024, 0.019, 0.014], SKIN, sides=6)
        if s > 0:
            # left hand: long fingers laid across the lower mask
            arm.ico(W + V(-0.012, 0.004, 0.018), (0.02, 0.012, 0.025), SKIN, sub=1, j=0.002)
            for f in range(4):
                b = W + V(-0.02, 0.006, 0.006 + 0.011 * f)
                arm.loft([b, b + V(-0.05, 0.016, 0.004), b + V(-0.09, 0.03, 0.002)],
                         [0.0055, 0.0045, 0.0], SKIN, sides=4, j=0.001)
        else:
            # right hand: index finger raised to the lips, others curled
            Hc = W + V(0.008, 0.0, 0.025)
            arm.ico(Hc, (0.018, 0.014, 0.024), SKIN, sub=1, j=0.002)
            b = Hc + V(0.012, -0.004, 0.018)
            arm.loft([b, b + V(0.003, 0.004, 0.035), b + V(0.005, 0.007, 0.068)], [0.0065, 0.005, 0.0],
                     SKIN, sides=4, j=0.001)
            for f in range(3):
                c = Hc + V(0.012 - 0.008 * f, -0.012, 0.006 - 0.01 * f)
                arm.loft([c, c + V(0.004, -0.016, -0.006), c + V(0.002, -0.012, -0.02)],
                         [0.006, 0.005, 0.0], SKIN, sides=4, j=0.001)
            arm.loft([Hc + V(0.01, 0.0, -0.01), Hc + V(0.022, -0.012, 0.012)], [0.006, 0.0], SKIN, sides=4,
                     j=0.001)

    for s, nm in ((1, 'FootL'), (-1, 'FootR')):
        A = V(0.085 * s, -0.03, 0.10)
        ft = Part(nm, A, None, jit=0.002)
        ft.loft([A + V(0, 0.01, 0.02), A + V(0, 0, -0.07)], [0.012, 0.009], BLK, sides=5)
        base = A + V(0, 0, -0.075)
        for d in (V(0, -0.075, -0.024), V(0.04 * s, -0.06, -0.024), V(-0.04 * s, -0.06, -0.024),
                  V(0, 0.04, -0.024)):
            mid = base + d * 0.6 + V(0, 0, 0.012)
            ft.loft([base, mid, base + d], [0.008, 0.006, 0.0], BLK, sides=4, j=0.001)


# ============================================================================
# 3. water01 - drowned jellyfish-bell child
# ============================================================================
def m_water01():
    TEAL = mat('DrownedTeal', '#86c2bb')
    TEALD = mat('DrownedTealDark', '#4f8f8c')
    FACE = mat('PaleFace', '#d7e8e3')
    EYE = mat('EyeDark', '#0a161d')
    HAIR = mat('WetHair', '#1f3a40')
    BELL = mat('JellyBell', '#6fb6ea', emit=1.2, alpha=0.42)
    TENT = mat('TentacleBlue', '#8cc8e6', emit=0.8)
    TIP = mat('TentacleTipGlow', '#b8f0ff', emit=3.5)

    body = Part('Body', (0, 0, 0.62), None, jit=0.006)

    def ripple(i, k, t, p):
        z = p.z
        w = 0.012 * math.sin(t * 3 + z * 14)
        d = V(p.x, p.y, 0)
        if d.length > 1e-6:
            d.normalize()
        return p + d * w * (1.0 if z < 0.6 else 0.3)

    body.lathe([(0.10, 0.0), (0.15, 0.04), (0.24, 0.09, 0.085, 0.01), (0.36, 0.125, 0.11, 0.005),
                (0.48, 0.125, 0.105), (0.57, 0.088, 0.075), (0.64, 0.068, 0.058), (0.72, 0.08, 0.062),
                (0.80, 0.092, 0.066), (0.85, 0.082, 0.06), (0.87, 0.035), (0.905, 0.028)],
               TEAL, sides=8, pfn=ripple, phase=0.2)
    # dress hem frills (darker) wrapping the lower body
    bprof = [(0.15, 0.04), (0.24, 0.09), (0.36, 0.123), (0.48, 0.12)]
    for k in range(7):
        a = 2 * pi * k / 7 + 0.4
        d = V(math.cos(a), math.sin(a), 0)
        tg = V(-math.sin(a), math.cos(a), 0)
        rows = []
        for i in range(6):
            t = i / 5
            z = lerp(0.47, 0.17 - 0.03 * (k % 2), t)
            c = d * (interp(bprof, z) + 0.012 + 0.03 * t * t) + V(0, 0, z) + tg * 0.02 * math.sin(t * 4 + k)
            w = 0.032 * (1 - t) + 0.004
            rows.append([c - tg * w, c + tg * w])
        body.rings(rows, TEALD, closed=False, j=0.004)

    hd = Part('Head', (0, 0, 0.89), body, jit=0.004)
    hd.ico(V(0, -0.005, 0.965), (0.08, 0.075, 0.088), FACE, sub=2, j=0.002)
    hd.ico(V(0, -0.035, 0.91), (0.045, 0.04, 0.03), FACE, sub=1, j=0.002)
    for s in (1, -1):
        hd.ico(V(0.031 * s, -0.066, 0.965), (0.019, 0.009, 0.024), EYE, sub=1, rot=(0, rad(10 * s), rad(22 * s)),
               j=0.001)
        for h in range(2):
            top = V((0.05 + 0.02 * h) * s, 0.01 + 0.03 * h, 1.02)
            hd.loft([top, top + V(0.025 * s, 0.0, -0.09), top + V(0.02 * s, 0.01, -0.2)],
                    [0.016, 0.012, 0.0], HAIR, sides=4, j=0.003)

    bell = Part('Bell', (0, 0.0, 1.0), hd, jit=0.006)
    NB = 12

    def bell_pfn(i, k, t, p):
        if i == 5:
            p = p + V(0, 0, 0.03 if k % 2 == 0 else -0.005)
        return p

    bv = bell.lathe([(1.215, 0.0), (1.205, 0.07), (1.17, 0.14), (1.11, 0.185), (1.03, 0.205), (0.955, 0.195)],
                    BELL, sides=NB, pfn=bell_pfn, cap0=False, cap1=False, phase=pi / NB)
    bell.xf(bv, Euler((rad(-18), 0, 0)).to_matrix(), center=(0, 0, 1.0))
    # inner glowing "gonad" ring marks
    for k in range(4):
        a = 2 * pi * k / 4 + pi / 4
        c = V(math.cos(a) * 0.07, math.sin(a) * 0.07, 1.16)
        vv = bell.ico(c, (0.028, 0.028, 0.01), TIP, sub=1, j=0.002)
        bell.xf(vv, Euler((rad(-18), 0, 0)).to_matrix(), center=(0, 0, 1.0))

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.085 * s, 0.0, 0.83)
        E = V(0.17 * s, -0.012, 0.675)
        W = V(0.235 * s, -0.03, 0.52)
        arm = Part(nm, S, body, jit=0.003)
        arm.loft([S + V(-0.02 * s, 0, 0.01), S, E, W], [0.03, 0.026, 0.019, 0.013], TEAL, sides=6)
        # fin membrane along the outside of the arm
        fin = [[S + V(0.012 * s, 0.01, 0), E + V(0.016 * s, 0.012, 0), W + V(0.012 * s, 0.01, 0)],
               [S + V(0.03 * s, 0.03, -0.04), E + V(0.06 * s, 0.035, 0.0), W + V(0.03 * s, 0.02, 0.01)]]
        arm.rings(fin, TEALD, closed=False, j=0.003)
        d = (W - E).normalized()
        side = d.cross(V(0, 1, 0)).normalized()
        prings = []
        for t, w, th in ((0.0, 0.02, 0.012), (0.2, 0.05, 0.015), (0.45, 0.068, 0.014), (0.7, 0.062, 0.01),
                         (0.9, 0.035, 0.006), (1.0, 0.0, 0.0)):
            c = W + d * (t * 0.17) + side * (0.012 * t)
            if w == 0:
                prings.append([c])
                continue
            prings.append([c + side * math.cos(a) * w + V(0, 1, 0) * math.sin(a) * th
                           for a in [2 * pi * k / 8 for k in range(8)]])
        arm.rings(prings, TEAL, closed=True, cap0=True, j=0.003)
        for f in range(3):
            o = (f - 1) * 0.026
            arm.bar(W + d * 0.04 + side * o * 0.6 + V(0, -0.015, 0), W + d * 0.15 + side * o * 1.5 + V(0, -0.008, 0),
                    0.0035, TEALD, sides=3, j=0.0)

    ten = Part('Tentacles', (0, 0.08, 0.95), body, jit=0.004)
    for k in range(5):
        th = rad(35 + 27.5 * k)
        rd = V(math.cos(th), math.sin(th), 0)
        tg = V(-math.sin(th), math.cos(th), 0)
        Lk = 0.55 + 0.1 * ((k * 7) % 3) / 2
        rows = []
        N = 9
        for i in range(N):
            t = i / (N - 1)
            c = V(0, 0.02, 0.95 - t * Lk) + rd * (0.13 + 0.07 * t) + tg * (0.03 * math.sin(t * 7 + k * 1.7))
            w = 0.022 * (1.0 - 0.75 * t)
            rows.append([c - tg * w, c + tg * w])
        ten.rings(rows, TENT, closed=False)
        ten.ico(rows[-1][0].lerp(rows[-1][1], 0.5), 0.011, TIP, sub=1, j=0.001)


# ============================================================================
# 4. elec01 - broken tin wind-up rabbit
# ============================================================================
def m_elec01():
    TIN = mat('TinBlueSilver', '#93a7b9')
    TIND = mat('TinDark', '#5f7385')
    RIV = mat('Rivet', '#c3ced6')
    RUST = mat('Rust', '#8a4a2a')
    PAINT = mat('ChippedPaintCream', '#cdbf9a')
    COP = mat('CopperCoil', '#b9673a')
    BRASS = mat('Brass', '#c9a043')
    BULB = mat('FilamentBulb', '#ffe9a0', emit=4.5)
    SOCK = mat('SocketBlack', '#1d1f22')
    NOSE = mat('NosePink', '#a8605e')
    TOOTH = mat('ToothWhite', '#e6e0cf')

    body = Part('Body', (0, 0, 0.22), None, jit=0.006)
    bv = body.lathe([(0.15, 0.09, 0.08), (0.19, 0.145, 0.13), (0.27, 0.17, 0.15), (0.37, 0.165, 0.147),
                     (0.45, 0.14, 0.125), (0.50, 0.09, 0.08)], TIN, sides=8, phase=pi / 8)
    body.dent(V(0.12, -0.11, 0.3), 0.08, 0.025, V(-0.6, 0.8, 0.0))
    body.dent(V(-0.1, 0.12, 0.42), 0.07, 0.02, V(0.5, -0.7, -0.2))
    body.lathe([(0.315, 0.168, 0.15), (0.318, 0.178, 0.16), (0.338, 0.178, 0.16), (0.341, 0.168, 0.15)],
               TIND, sides=8, phase=pi / 8, cap0=False, cap1=False, j=0.003)
    for k in range(10):
        a = 2 * pi * k / 10 + 0.15
        n = V(math.cos(a), math.sin(a) * 0.9, 0)
        p = V(math.cos(a) * 0.18, math.sin(a) * 0.162, 0.3)
        body.cone(p - n * 0.004, p + n * 0.007, 0.01, RIV, sides=4, j=0.0)
    for z in (0.22, 0.4):
        for s in (1, -1):
            n = V(0.35 * s, -0.94, 0)
            p = V(0.055 * s, -0.15 if z < 0.3 else -0.135, z)
            body.cone(p - n * 0.004, p + n * 0.007, 0.01, RIV, sides=4, j=0.0)
    # chipped belly paint plate + rust spots
    body.disc(V(-0.035, -0.143, 0.41), V(-0.2, -1, 0.15), (0.05, 0.04), PAINT, sides=7, j=0.005)
    body.disc(V(0.1, -0.128, 0.42), V(0.5, -0.85, 0.2), 0.025, RUST, sides=5, j=0.004)
    body.disc(V(-0.15, -0.05, 0.27), V(-1, -0.3, 0), 0.03, RUST, sides=5, j=0.004)

    hd = Part('Head', (0, 0, 0.5), body, jit=0.006)
    hd.ico(V(0, -0.005, 0.615), (0.135, 0.125, 0.115), TIN, sub=1)
    hd.dent(V(-0.1, -0.06, 0.7), 0.06, 0.02, V(0.6, 0.3, -0.6))
    hd.ico(V(0, -0.11, 0.575), (0.062, 0.04, 0.042), TIND, sub=1, j=0.004)
    hd.ico(V(0, -0.148, 0.595), (0.015, 0.01, 0.01), NOSE, sub=1, j=0.002)
    for s in (1, -1):
        hd.box(V(0.012 * s, -0.135, 0.528), (0.018, 0.01, 0.028), TOOTH, j=0.002)
        hd.loft([V(0.06 * s, -0.105, 0.665), V(0.06 * s, -0.125, 0.665)], [0.036, 0.036], SOCK, sides=8, j=0.002)
        hd.ico(V(0.06 * s, -0.135, 0.665), 0.03 if s > 0 else 0.027, BULB, sub=1, j=0.002)
        for w in range(2):
            b = V(0.04 * s, -0.135, 0.575 + 0.012 * w)
            hd.bar(b, b + V(0.11 * s, -0.01, 0.02 - 0.03 * w), 0.0025, TIND, sides=3, j=0.003)
        hd.loft([V(0.06 * s, -0.01, 0.705), V(0.062 * s, -0.01, 0.74)], [0.028, 0.022], TIND, sides=6, j=0.002)
        # rivets on the head seam
        hd.cone(V(0.128 * s, -0.01, 0.62), V(0.138 * s, -0.01, 0.62), 0.011, RIV, sides=4, j=0.0)

    for s, nm in ((1, 'EarL'), (-1, 'EarR')):
        B = V(0.062 * s, -0.01, 0.735)
        ear = Part(nm, B, hd, jit=0.0015)
        broken = (s < 0)
        pts = []
        N = 52
        for i in range(N + 1):
            t = i / N
            ax = B + V(0.035 * s * t, 0.0, 0.23 * t)
            if broken and t > 0.45:
                u = t - 0.45
                ax = ax + V(0.22 * s * u, -0.12 * u, -0.42 * u * u)
            r = 0.01 + 0.036 * math.sin(pi * min(t * 1.08, 1.0)) ** 0.7
            a = 2 * pi * 7.5 * t
            pts.append(ax + V(math.cos(a) * r, math.sin(a) * r * 0.38, 0))
        ear.loft(pts, [0.0055] * len(pts), COP, sides=4)
        ear.ico(pts[-1], 0.012, COP, sub=1, j=0.001)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.15 * s, -0.01, 0.43)
        arm = Part(nm, S, body, jit=0.003)
        Hn = V(0.225 * s, -0.06, 0.29)
        arm.loft([S + V(-0.03 * s, 0, 0), S + V(0.015 * s, -0.01, -0.02), Hn], [0.04, 0.036, 0.03], TIN, sides=6)
        arm.loft([S + V(-0.005 * s, 0, 0), S + V(0.012 * s, 0, 0)], [0.044, 0.044], TIND, sides=6, j=0.002)
        arm.ico(Hn + V(0.006 * s, -0.01, -0.03), (0.042, 0.038, 0.04), TIN, sub=1)
        arm.cone(S + V(0.012 * s, 0, 0), S + V(0.024 * s, 0, 0), 0.012, RIV, sides=4, j=0.0)

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.085 * s, 0.0, 0.22)
        leg = Part(nm, Hp, body, jit=0.003)
        leg.loft([Hp + V(0, 0, 0.03), V(0.095 * s, -0.01, 0.13), V(0.1 * s, -0.02, 0.06)], [0.05, 0.045, 0.04],
                 TIN, sides=6)
        leg.box(V(0.1 * s, -0.06, 0.03), (0.085, 0.18, 0.06), TIN, j=0.006)
        leg.box(V(0.1 * s, -0.06, 0.004), (0.09, 0.185, 0.01), TIND, j=0.002)

    key = Part('Key', (0, 0.14, 0.34), body, jit=0.0015)
    key.loft([V(0, 0.12, 0.34), V(0, 0.235, 0.34)], [0.013, 0.013], BRASS, sides=6)
    key.box(V(0, 0.245, 0.34), (0.04, 0.025, 0.035), BRASS, j=0.001)
    for s in (1, -1):
        key.torus(V(0.062 * s, 0.245, 0.34), 0.045, 0.011, BRASS, axis='Y', segs=10, sides=4, sa=1.0, sb=0.72)


# ============================================================================
# 5. crawler
# ============================================================================
def m_crawler():
    INK = mat('InkBlack', '#121014')
    INK2 = mat('InkPlate', '#1e1a1f')
    RED = mat('DullRedStripe', '#5a1514')
    EYE = mat('EyeDullRed', '#b3201a', emit=3.5)

    body = Part('Body', (0, 0.05, 0.22), None, jit=0.008)
    segs = [(V(0, -0.1, 0.22), (0.13, 0.11, 0.085)), (V(0, 0.05, 0.215), (0.145, 0.12, 0.09)),
            (V(0, 0.19, 0.2), (0.125, 0.1, 0.08)), (V(0, 0.3, 0.18), (0.095, 0.08, 0.065)),
            (V(0, 0.38, 0.165), (0.06, 0.06, 0.05))]
    for c, r in segs:
        body.ico(c, r, INK, sub=1)
        body.ico(c + V(0, 0.01, r[2] * 0.55), (r[0] * 0.8, r[1] * 0.75, r[2] * 0.5), INK2, sub=1, j=0.006)
        body.bar(c + V(0, -r[1] * 0.6, r[2] * 1.02), c + V(0, r[1] * 0.6, r[2] * 1.0), 0.012, RED, sides=3, j=0.003)
        for s in (1, -1):
            b = c + V(r[0] * 0.45 * s, 0, r[2] * 0.8)
            body.cone(b, b + V(0.05 * s, 0.03, 0.06) * (r[0] / 0.13), 0.016, INK, sides=4, j=0.003)
    tail = [V(0, 0.36, 0.17), V(0, 0.415, 0.22), V(0, 0.435, 0.31), V(0, 0.41, 0.39), V(0, 0.36, 0.44)]
    body.loft(tail, [0.045, 0.036, 0.028, 0.018, 0.0], INK, sides=5, j=0.003)
    for i in (1, 2, 3):
        p, tg = poly_at(tail, 0.2 * i + 0.05)
        body.cone(p, p + V(0, 0.04, 0.02), 0.01, RED, sides=3, j=0.001)

    hd = Part('Head', (0, -0.19, 0.22), body, jit=0.006)
    hd.ico(V(0, -0.27, 0.205), (0.095, 0.085, 0.07), INK, sub=1)
    hd.ico(V(0, -0.26, 0.245), (0.075, 0.07, 0.03), INK2, sub=1, j=0.004)
    for (x, y, z, r) in ((0.03, -0.345, 0.232, 0.014), (0.058, -0.33, 0.245, 0.011), (0.068, -0.31, 0.225, 0.008)):
        for s in (1, -1):
            hd.ico(V(x * s, y, z), r, EYE, sub=1, j=0.001)
    for s in (1, -1):
        b = V(0.04 * s, -0.31, 0.26)
        hd.loft([b, b + V(0.04 * s, -0.04, 0.08), b + V(0.09 * s, -0.02, 0.15)], [0.006, 0.004, 0.0], INK,
                sides=3, j=0.002)

    jaw = Part('Jaw', (0, -0.335, 0.175), hd, jit=0.003)
    for s in (1, -1):
        b = V(0.045 * s, -0.33, 0.175)
        jaw.loft([b, b + V(0.035 * s, -0.045, -0.005), b + V(0.02 * s, -0.085, -0.01), b + V(-0.03 * s, -0.1, -0.012)],
                 [0.017, 0.013, 0.008, 0.0], INK2, sides=5)
        jaw.cone(b + V(0.03 * s, -0.04, 0), b + V(0.0, -0.06, 0.0), 0.006, RED, sides=3, j=0.001)

    legdef = [(-0.10, -0.08, -0.16), (0.06, 0.0, 0.02), (0.2, 0.07, 0.15)]
    n = 1
    for (y, dk, df) in legdef:
        for s in (1, -1):
            Hp = V(0.1 * s, y, 0.22)
            leg = Part('Leg_%d' % n, Hp, body, jit=0.003)
            n += 1
            K = V(0.25 * s, y + dk, 0.33)
            A = V(0.37 * s, y + (dk + df) * 0.6, 0.16)
            F = V(0.41 * s, y + df, 0.0)
            leg.loft([Hp, K, A, F], [0.024, 0.018, 0.012, 0.0], INK, sides=5)
            leg.cone(K, K + V(0.0, 0.02, 0.055), 0.01, RED, sides=3, j=0.002)


# ============================================================================
# 6. spitter - spider
# ============================================================================
def m_spitter():
    INK = mat('InkBlack', '#121014')
    INK2 = mat('InkPlate', '#1f1b21')
    GRN = mat('SicklyGreenMark', '#7f9c3a')
    EYE = mat('EyeSicklyGreen', '#86f048', emit=3.0)
    VEN = mat('VenomGlow', '#a6e04a', emit=3.5)

    body = Part('Body', (0, -0.05, 0.3), None, jit=0.006)
    body.ico(V(0, -0.05, 0.3), (0.12, 0.13, 0.075), INK, sub=1)
    body.ico(V(0, -0.06, 0.34), (0.08, 0.09, 0.03), INK2, sub=1, j=0.004)

    hd = Part('Head', (0, -0.16, 0.31), body, jit=0.005)
    hd.ico(V(0, -0.215, 0.315), (0.075, 0.07, 0.062), INK, sub=1)
    eyes = [(0.024, -0.278, 0.335, 0.018), (0.045, -0.262, 0.362, 0.012), (0.017, -0.258, 0.37, 0.01),
            (0.058, -0.25, 0.33, 0.009)]
    for (x, y, z, r) in eyes:
        for s in (1, -1):
            hd.ico(V(x * s, y, z), r, EYE, sub=1, j=0.001)
    for s in (1, -1):
        b = V(0.025 * s, -0.27, 0.285)
        hd.loft([b, b + V(0.0, -0.025, -0.04), b + V(-0.01 * s, -0.01, -0.075)], [0.014, 0.01, 0.0], INK2,
                sides=4, j=0.002)

    ab = Part('Abdomen', (0, 0.07, 0.33), body, jit=0.008)
    ab.ico(V(0, 0.225, 0.39), (0.19, 0.21, 0.18), INK, sub=2)
    ab.bar(V(0, 0.06, 0.33), V(0, 0.1, 0.35), 0.03, INK, sides=5, j=0.002)
    # sickly chevron markings across the back
    for i, (y, z, w) in enumerate(((0.12, 0.55, 0.06), (0.2, 0.57, 0.08), (0.28, 0.555, 0.07), (0.35, 0.51, 0.05))):
        for s in (1, -1):
            ab.bar(V(0, y, z), V(w * s, y + 0.035, z - 0.02 - 0.008 * i), 0.011, GRN, sides=3, j=0.002)
    ab.loft([V(0, 0.39, 0.44), V(0, 0.425, 0.475), V(0, 0.44, 0.5)], [0.035, 0.025, 0.016], INK2, sides=6,
            cap1=False, j=0.002)
    ab.disc(V(0, 0.44, 0.5), V(0, 0.6, 0.8), 0.016, VEN, sides=6, j=0.0)
    ab.ico(V(0, 0.434, 0.49), 0.014, VEN, sub=1, j=0.0)

    legs = [(-0.12, 0.08, (0.25, -0.3, 0.52), (0.35, -0.41, 0.0)),
            (-0.07, 0.1, (0.3, -0.14, 0.56), (0.42, -0.17, 0.0)),
            (-0.02, 0.1, (0.3, 0.07, 0.56), (0.42, 0.15, 0.0)),
            (0.02, 0.08, (0.24, 0.22, 0.51), (0.33, 0.37, 0.0))]
    n = 1
    for (y, x, K, F) in legs:
        for s in (1, -1):
            Hp = V(x * s, y, 0.3)
            Kp = V(K[0] * s, K[1], K[2])
            Fp = V(F[0] * s, F[1], F[2])
            A = Kp.lerp(Fp, 0.5) + V(0.035 * s, 0, 0.03)
            leg = Part('Leg_%d' % n, Hp, body, jit=0.003)
            n += 1
            leg.loft([Hp, Kp, A, Fp], [0.022, 0.017, 0.011, 0.0], INK, sides=5)
            leg.loft([Kp.lerp(A, 0.1), Kp.lerp(A, 0.3)], [0.019, 0.015], GRN, sides=5, j=0.001)


# ============================================================================
# 7. roller - pill bug / armadillo
# ============================================================================
def m_roller():
    INK = mat('InkBlack', '#121014')
    BRZ = mat('ShellDarkBronze', '#5c4322')
    BRZ2 = mat('ShellBronzeEdge', '#7a5a2c')
    BRZD = mat('ShellBronzeDeep', '#3e2c16')
    EYE = mat('EyeSicklyAmber', '#e0a030', emit=3.5)

    C = V(0, 0, 0.3)
    body = Part('Body', C, None, jit=0.006)
    body.ico(C + V(0, 0, -0.01), (0.25, 0.262, 0.262), INK, sub=1)

    sh = Part('Shell', C, body, jit=0.004)
    R = 0.3
    NPL = 8
    p0, p1 = -128.0, 156.0
    dphi = (p1 - p0) / NPL

    def sp(phi, psi, r):
        return C + V(math.sin(rad(psi)) * r, math.cos(rad(psi)) * math.sin(rad(phi)) * r,
                     math.cos(rad(psi)) * math.cos(rad(phi)) * r)

    psis = [-84 + 168 * i / 10 for i in range(11)]
    for i in range(NPL):
        a = p0 + i * dphi - 3.0
        b = p0 + (i + 1) * dphi + 4.0
        r_out = R + (0.012 if i % 2 == 0 else 0.0)
        m = BRZ if i % 2 == 0 else BRZD
        sections = []
        for ps in psis:
            sections.append([sp(a, ps, r_out + 0.012), sp(b, ps, r_out), sp(b, ps, r_out - 0.03),
                             sp(a, ps, r_out - 0.03)])

        def pfm(si, k, m=m):
            return BRZ2 if int(k) == 3 else m

        sh.rings(sections, m, closed=True, cap0=True, cap1=True, fm=pfm)
    # spine ridge knobs
    for i in range(NPL):
        ph = p0 + (i + 0.5) * dphi
        p = sp(ph, 0, R + 0.02)
        n = (p - C).normalized()
        sh.cone(p - n * 0.01, p + n * 0.03, 0.02, BRZ2, sides=4, j=0.002)

    hd = Part('Head', (0, -0.22, 0.14), body, jit=0.004)
    hd.ico(V(0, -0.255, 0.115), (0.11, 0.06, 0.065), INK, sub=1)
    hd.ico(V(0, -0.24, 0.15), (0.1, 0.05, 0.03), BRZ, sub=1, j=0.003)
    for s in (1, -1):
        hd.ico(V(0.045 * s, -0.305, 0.125), 0.013, EYE, sub=1, j=0.001)
        b = V(0.03 * s, -0.3, 0.09)
        hd.loft([b, b + V(0.04 * s, -0.05, -0.02), b + V(0.08 * s, -0.07, -0.06)], [0.006, 0.004, 0.0], INK,
                sides=3, j=0.002)

    n = 1
    for y in (-0.1, 0.0, 0.1):
        for s in (1, -1):
            Hp = V(0.1 * s, y, 0.09)
            leg = Part('Leg_%d' % n, Hp, body, jit=0.002)
            n += 1
            leg.loft([Hp, V(0.165 * s, y - 0.01, 0.07), V(0.17 * s, y - 0.02, 0.0)], [0.02, 0.014, 0.0], INK,
                     sides=5)


# ============================================================================
# 8. lamplighter
# ============================================================================
def m_lamplighter():
    COAT = mat('CoatInk', '#17131a')
    COAT2 = mat('CoatPatch', '#242029')
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeEmberOrange', '#ff8a2a', emit=5.0)
    HAT = mat('HatBlack', '#1c181c')
    BAND = mat('HatBandRust', '#5a3020')
    IRON = mat('LanternIron', '#3a332c')
    WOOD = mat('PoleWood', '#3b2b20')
    CORE = mat('LanternCoreGlow', '#ff7a24', emit=5.5)
    SKIN = mat('GreyHand', '#4a4448')

    body = Part('Body', (0, 0, 0.6), None, jit=0.01)
    spine = [(0.14, 0.25, 0.21, 0.02), (0.35, 0.21, 0.18, 0.02), (0.6, 0.17, 0.145, 0.01),
             (0.82, 0.15, 0.13, 0.01), (0.96, 0.165, 0.15, -0.01), (1.04, 0.14, 0.12, -0.05),
             (1.08, 0.08, 0.075, -0.08), (1.12, 0.065, 0.06, -0.1)]

    def tatter(i, k, t, p):
        if i == 0:
            return p + V(0, 0, [-0.06, 0.02, -0.02, 0.05, -0.08, 0.0, 0.04, -0.04, 0.03, -0.05, 0.01, 0.06][k % 12])
        return p

    body.lathe(spine, COAT, sides=12, pfn=tatter, cap0=False, cap1=True, phase=0.1)
    # hunch: push the upper back out
    body.dent(V(0, 0.2, 0.98), 0.2, 0.06, V(0, 1, 0.3))
    # dangling coat strips
    for k, a in enumerate((-60, -20, 30, 80, 130, 200, 250)):
        t = rad(a)
        d = V(math.cos(t), math.sin(t), 0)
        top = V(math.cos(t) * 0.218, math.sin(t) * 0.183 + 0.02, 0.3)
        L = 0.14 + 0.06 * (k % 3)
        body.loft([top, top + d * 0.025 + V(0, 0, -L)], [(0.03, 0.008), 0.0], COAT2, sides=4, j=0.003)
    # upturned collar
    body.lathe([(1.04, 0.1, 0.09, -0.06), (1.13, 0.115, 0.1, -0.08)], COAT2, sides=8, cap0=False, cap1=False,
               j=0.006)
    for k in range(4):
        body.box(V(-0.01, -0.165 + 0.0, 0.88 - 0.12 * k), (0.022, 0.012, 0.022), BAND, j=0.002)
    # legs under the coat
    for s in (1, -1):
        body.loft([V(0.07 * s, 0.02, 0.4), V(0.075 * s, 0.0, 0.08), V(0.08 * s, -0.08, 0.0)], [0.028, 0.022, 0.0],
                  COAT, sides=5, j=0.003)
        body.box(V(0.078 * s, -0.025, 0.025), (0.06, 0.12, 0.05), COAT2, j=0.004)

    hd = Part('Head', (0, -0.1, 1.08), body, jit=0.006)
    hd.ico(V(0, -0.135, 1.13), (0.07, 0.068, 0.07), VOID, sub=1)
    for s in (1, -1):
        hd.ico(V(0.022 * s, -0.198, 1.12), (0.009, 0.005, 0.007), EYE, sub=1, j=0.0005)
    hv = hd.lathe([(1.17, 0.2, 0.19), (1.185, 0.205, 0.195), (1.192, 0.1, 0.095)], HAT, sides=10, center=(0, -0.12, 0),
                  j=0.012)
    hv += hd.lathe([(1.19, 0.09, 0.085), (1.21, 0.092, 0.087), (1.27, 0.082, 0.078, 0.01),
                    (1.315, 0.07, 0.066, 0.02)], HAT, sides=8, center=(0, -0.12, 0), cap0=False, j=0.008)
    hv += hd.lathe([(1.192, 0.094, 0.089), (1.215, 0.096, 0.091)], BAND, sides=8, center=(0, -0.12, 0), cap0=False,
                   cap1=False, j=0.002)
    hd.xf(hv, Euler((rad(-8), rad(6), 0)).to_matrix(), center=(0, -0.12, 1.17))

    arms = {}
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.14 * s, -0.06, 1.0)
        if s > 0:
            E, W = V(0.2 * s, -0.1, 0.76), V(0.215 * s, -0.14, 0.54)
        else:
            E, W = V(0.215 * s, -0.03, 0.8), V(0.225 * s, -0.155, 0.84)
        arm = Part(nm, S, body, jit=0.005)
        arms[nm] = arm
        arm.loft([S + V(-0.03 * s, 0.01, 0.0), S, E, W], [0.06, 0.055, 0.048, 0.05], COAT, sides=6, cap1=False)
        arm.loft([W.lerp(E, 0.1), W.lerp(E, -0.15)], [0.04, 0.03], SKIN, sides=5, j=0.003)
        if s > 0:
            Hn = W + V(0.005, -0.01, -0.06)
            arm.ico(Hn, (0.022, 0.016, 0.03), SKIN, sub=1, j=0.002)
            for f in range(4):
                b = Hn + V(0.0, -0.012 * (f - 1.5), -0.02)
                arm.loft([b, b + V(0.008, -0.01 * (f - 1.5), -0.06), b + V(-0.006, -0.02, -0.1)],
                         [0.0055, 0.004, 0.0], SKIN, sides=4, j=0.001)
        else:
            arm.ico(W + V(0.0, -0.01, 0.0), (0.03, 0.028, 0.032), SKIN, sub=1, j=0.002)

    Hh = V(-0.228, -0.17, 0.84)
    B = V(-0.205, 0.0, 0.2)
    d = (Hh - B).normalized()
    P1 = Hh + d * 0.47
    pole = Part('Pole', Hh, arms['ArmR'], jit=0.003)
    pole.loft([B, Hh, P1], [0.014, 0.013, 0.012], WOOD, sides=5)
    crook = [P1, P1 + V(0, -0.025, 0.06), P1 + V(0, -0.075, 0.085), P1 + V(0, -0.115, 0.06), P1 + V(0, -0.125, 0.02)]
    pole.loft(crook, [0.012, 0.011, 0.01, 0.009, 0.008], IRON, sides=4)
    K = crook[-1] + V(0, 0.0, -0.005)
    pole.loft([K, K + V(0, 0, -0.035)], [0.003, 0.003], IRON, sides=3, j=0.0)
    T = K + V(0, 0, -0.035)
    gothic_lantern(T, pole, IRON, CORE, scale=0.85, square=True)


# ============================================================================
# 9. globe - snow globe (protect target)
# ============================================================================
def m_globe():
    WOOD = mat('DarkWood', '#3a2418')
    WOOD2 = mat('DarkWoodTop', '#2c1a11')
    GOLD = mat('GoldTrim', '#bb8c36')
    GLASS = mat('GlobeGlass', '#d4ecf6', alpha=0.3, rough=0.1)
    SNOW = mat('Snow', '#eef2f5', emit=0.3)
    BEDW = mat('BedPaleWood', '#dcc9a5')
    BLAN = mat('BlanketPaleBlue', '#a9c0dc')
    PIL = mat('PillowWhite', '#f1ede4')
    SKIN = mat('ChildSkin', '#f0d6c4')
    CAP = mat('NightcapBlue', '#8aa6cf')

    base = Part('Base', (0, 0, 0), None, jit=0.004)
    base.lathe([(0.025, 0.3), (0.04, 0.305), (0.06, 0.292), (0.17, 0.25), (0.19, 0.255), (0.215, 0.235),
                (0.215, 0.0)], WOOD, sides=8, phase=pi / 8, cap0=True, cap1=False,
               fm=lambda i, k: WOOD2 if i >= 5 else WOOD)
    base.lathe([(0.035, 0.306), (0.04, 0.315), (0.058, 0.305), (0.06, 0.295)], GOLD, sides=8, phase=pi / 8,
               cap0=False, cap1=False, j=0.002)
    base.lathe([(0.178, 0.253), (0.185, 0.262), (0.2, 0.258), (0.205, 0.25)], GOLD, sides=8, phase=pi / 8,
               cap0=False, cap1=False, j=0.002)
    for k in range(4):
        a = 2 * pi * k / 4 + pi / 4
        base.ico(V(math.cos(a) * 0.25, math.sin(a) * 0.25, 0.018), 0.022, GOLD, sub=1, j=0.002)
    base.disc(V(0, -0.284, 0.11), V(0, -1, 0.35), (0.07, 0.03), GOLD, sides=6, j=0.002)
    # snow drift inside on the deck
    base.lathe([(0.215, 0.24), (0.235, 0.2), (0.25, 0.1), (0.255, 0.0)], SNOW, sides=10, cap0=False, j=0.008)

    gl = Part('Glass', (0, 0, 0.5), base, jit=0.0)
    gl.ico(V(0, 0, 0.5), 0.285, GLASS, sub=2)
    rng = random.Random(7)
    for i in range(14):
        while True:
            p = V(rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(0.38, 0.72))
            if (p - V(0, 0, 0.5)).length < 0.24 and not (abs(p.x) < 0.17 and abs(p.y) < 0.1 and p.z < 0.42):
                break
        gl.ico(p, 0.009, SNOW, sub=0, j=0.0)

    sl = Part('Sleeper', (0, 0, 0.245), base, jit=0.003)
    L, W = 0.30, 0.15
    sl.box(V(0, 0, 0.285), (L, W, 0.04), BEDW)
    for s in (1, -1):
        for t in (1, -1):
            sl.box(V(s * L / 2, t * W / 2, 0.29), (0.02, 0.02, 0.09 if s > 0 else 0.07), BEDW, j=0.002)
    sl.box(V(L / 2, 0, 0.335), (0.014, W, 0.07), BEDW)
    sl.ico(V(L / 2, 0, 0.375), (0.012, W * 0.5, 0.03), BEDW, sub=1)
    sl.box(V(-L / 2, 0, 0.32), (0.014, W, 0.04), BEDW)
    sl.ico(V(0.105, 0.0, 0.322), (0.035, 0.055, 0.018), PIL, sub=1)
    sl.ico(V(-0.03, 0.0, 0.318), (0.12, 0.075, 0.03), BLAN, sub=1, j=0.006)
    sl.ico(V(-0.02, -0.01, 0.34), (0.07, 0.04, 0.025), BLAN, sub=1, j=0.006)
    sl.ico(V(0.085, -0.005, 0.348), 0.03, SKIN, sub=1, j=0.002)
    sl.loft([V(0.095, -0.005, 0.362), V(0.125, 0.0, 0.37), V(0.14, 0.03, 0.35)], [0.026, 0.014, 0.0], CAP, sides=6,
            j=0.002)
    sl.ico(V(0.14, 0.032, 0.346), 0.008, PIL, sub=1, j=0.0)


# ============================================================================
# 10. props
# ============================================================================
def shear(part, verts=None, k=0.02, twist=3.0):
    M = Matrix(((1, 0, k), (0, 1, 0), (0, 0, 1)))
    R = Euler((0, 0, rad(twist))).to_matrix()
    vs = verts if verts is not None else part.bm.verts[:]
    part.xf(vs, R @ M)


def m_prop_wardrobe():
    WD = mat('WardrobeWood', '#3e2a22')
    WD2 = mat('WardrobeWoodDark', '#2a1c17')
    PAN = mat('WardrobePanel', '#4a3428')
    VOID = mat('WardrobeVoid', '#070607')
    KNOB = mat('TarnishedBrass', '#7a6430')
    EYE = mat('PeekingEyes', '#e8d88a', emit=2.0)
    p = Part('prop_wardrobe_mesh', (0, 0, 0), None, jit=0.006)
    W, D, H0, H1 = 0.78, 0.5, 0.08, 1.38
    hc = (H0 + H1) / 2
    hh = H1 - H0
    for s in (1, -1):
        for t in (1, -1):
            p.box(V(s * (W / 2 - 0.04), t * (D / 2 - 0.04), H0 / 2), (0.06, 0.06, H0), WD2, j=0.004)
    p.box(V(0, D / 2 - 0.015, hc), (W, 0.03, hh), WD)
    for s in (1, -1):
        p.box(V(s * (W / 2 - 0.015), 0, hc), (0.03, D, hh), WD)
    p.box(V(0, 0, H0 + 0.015), (W, D, 0.03), WD)
    p.box(V(0, 0, H1 - 0.015), (W, D, 0.03), WD)
    p.box(V(0, 0.01, hc), (W - 0.06, D - 0.06, hh - 0.06), VOID, j=0.0)
    p.box(V(0, -0.01, H1 + 0.03), (W + 0.08, D + 0.06, 0.06), WD2)
    # gothic pediment
    p.rings([[V(-W / 2 - 0.02, -D / 2 - 0.02, H1 + 0.06), V(0, -D / 2 - 0.02, H1 + 0.2),
              V(W / 2 + 0.02, -D / 2 - 0.02, H1 + 0.06)],
             [V(-W / 2 - 0.02, D / 2, H1 + 0.06), V(0, D / 2, H1 + 0.2), V(W / 2 + 0.02, D / 2, H1 + 0.06)]],
            WD, closed=True, cap0=True, cap1=True)
    p.cone(V(0, -D / 2, H1 + 0.18), V(0, -D / 2 - 0.01, H1 + 0.27), 0.025, WD2, sides=4)
    # doors: left closed, right ajar
    dw, dh = W / 2 - 0.02, hh - 0.08
    p.box(V(dw / 2 + 0.005, -D / 2 - 0.012, hc), (dw, 0.025, dh), WD)
    p.box(V(dw / 2 + 0.005, -D / 2 - 0.028, hc + 0.25), (dw - 0.1, 0.012, 0.5), PAN, j=0.003)
    p.box(V(dw / 2 + 0.005, -D / 2 - 0.028, hc - 0.35), (dw - 0.1, 0.012, 0.4), PAN, j=0.003)
    p.ico(V(0.04, -D / 2 - 0.04, hc), 0.018, KNOB, sub=1, j=0.002)
    hinge = V(-W / 2 + 0.01, -D / 2 - 0.012, hc)
    dv = p.box(hinge + V(dw / 2, 0, 0), (dw, 0.025, dh), WD)
    dv += p.box(hinge + V(dw / 2, -0.016, 0.25), (dw - 0.1, 0.012, 0.5), PAN, j=0.003)
    dv += p.box(hinge + V(dw / 2, -0.016, -0.35), (dw - 0.1, 0.012, 0.4), PAN, j=0.003)
    dv += p.ico(hinge + V(dw - 0.035, -0.03, 0), 0.018, KNOB, sub=1, j=0.002)
    p.xf(dv, Euler((0, 0, rad(-28))).to_matrix(), center=hinge)
    for s in (1, -1):
        p.ico(V(-0.13 + 0.035 * s, -D / 2 + 0.03, hc + 0.3), (0.012, 0.004, 0.007), EYE, sub=1, j=0.0)
    shear(p, k=0.015, twist=3.0)


def m_prop_bed():
    WD = mat('BedWood', '#3d2a22')
    WD2 = mat('BedWoodDark', '#2b1d17')
    MAT = mat('SheetGrey', '#a8a092')
    BLA = mat('BlanketDullBlue', '#46506a')
    BLA2 = mat('BlanketPatch', '#5a4f63')
    PIL = mat('PillowGrey', '#c4bdb0')
    p = Part('prop_bed_mesh', (0, 0, 0), None, jit=0.005)
    W, L = 0.58, 0.9
    for s in (1, -1):
        for t, h in ((1, 0.7), (-1, 0.5)):
            c = V(s * (W / 2 - 0.025), t * (L / 2 - 0.025), h / 2)
            p.box(c, (0.05, 0.05, h), WD2)
            p.ico(c + V(0, 0, h / 2 + 0.02), 0.03, WD2, sub=1, j=0.003)
        p.box(V(s * (W / 2 - 0.025), 0, 0.22), (0.035, L - 0.05, 0.08), WD)
    p.box(V(0, L / 2 - 0.025, 0.46), (W - 0.05, 0.03, 0.34), WD)
    p.rings([[V(-W / 2 + 0.03, L / 2 - 0.02, 0.63), V(0, L / 2 - 0.02, 0.7), V(W / 2 - 0.03, L / 2 - 0.02, 0.63)],
             [V(-W / 2 + 0.03, L / 2 - 0.035, 0.63), V(0, L / 2 - 0.035, 0.7), V(W / 2 - 0.03, L / 2 - 0.035, 0.63)]],
            WD, closed=True, cap0=True, cap1=True)
    p.box(V(0, -L / 2 + 0.025, 0.33), (W - 0.05, 0.03, 0.22), WD)
    for k in range(4):
        x = -0.15 + 0.1 * k
        p.box(V(x, L / 2 - 0.045, 0.46), (0.03, 0.012, 0.25), WD2, j=0.003)
    p.box(V(0, 0, 0.3), (W - 0.08, L - 0.08, 0.11), MAT)
    p.ico(V(0.0, 0.31, 0.38), (0.19, 0.08, 0.045), PIL, sub=1, j=0.012)
    # rumpled blanket draped over the mattress
    NX, NY = 7, 8
    rows = []
    for j in range(NY + 1):
        y = -L / 2 + 0.05 + (L * 0.72) * j / NY
        row = []
        for i in range(NX + 1):
            u = -1 + 2 * i / NX
            x = u * (W / 2 - 0.02)
            z = 0.37
            if abs(u) > 0.75:
                z = 0.37 - (abs(u) - 0.75) / 0.25 * 0.1
                x = math.copysign(W / 2 - 0.01, u) * min(1, abs(u) + 0.02)
            bump = 0.075 * math.exp(-((u + 0.1) ** 2) / 0.2 - ((j - 4.5) ** 2) / 6)
            z += bump + 0.022 * math.sin(i * 2.1 + j * 1.3) * (1 if abs(u) <= 0.75 else 0.3)
            row.append(V(x, y, z))
        rows.append(row)
    p.rings(rows, BLA, closed=False, fm=lambda i, k: BLA2 if (int(i) + int(k)) % 5 == 0 else BLA, j=0.012)
    shear(p, k=0.0, twist=-2.0)


def m_prop_desk():
    WD = mat('DeskWood', '#3b2820')
    WD2 = mat('DeskWoodDark', '#271a15')
    B1 = mat('BookRed', '#6a2c28')
    B2 = mat('BookGreen', '#3c5040')
    B3 = mat('BookOchre', '#7a6232')
    PAGE = mat('BookPages', '#c9bc9c')
    LAMP = mat('LampShadeGreen', '#2f4a3a')
    BRASS = mat('TarnishedBrass', '#7a6430')
    p = Part('prop_desk_mesh', (0, 0, 0), None, jit=0.004)
    W, D, H = 0.86, 0.55, 0.72
    p.box(V(0, 0, H + 0.02), (W, D, 0.04), WD)
    for s in (1, -1):
        for t in (1, -1):
            p.loft([V(s * (W / 2 - 0.05), t * (D / 2 - 0.05), H), V(s * (W / 2 - 0.035), t * (D / 2 - 0.035), 0.0)],
                   [0.03, 0.022], WD2, sides=4, phase=pi / 4)
    p.box(V(0.22, -0.01, H - 0.08), (0.34, D - 0.08, 0.13), WD)
    p.box(V(0.22, -D / 2 + 0.03, H - 0.08), (0.3, 0.012, 0.1), WD2, j=0.002)
    p.ico(V(0.22, -D / 2 + 0.02, H - 0.08), 0.015, BRASS, sub=1, j=0.0)
    p.box(V(0, D / 2 - 0.05, H - 0.1), (W - 0.12, 0.02, 0.16), WD, j=0.003)
    z = H + 0.04
    for i, (m, sz, r) in enumerate(((B1, (0.24, 0.17, 0.045), 8), (B2, (0.22, 0.16, 0.04), -14), (B3, (0.2, 0.15, 0.05), 22))):
        p.box(V(-0.22 + 0.01 * i, -0.02, z + sz[2] / 2), sz, m, rot=(0, 0, rad(r)), j=0.003)
        p.box(V(-0.22 + 0.01 * i + 0.006, -0.02, z + sz[2] / 2), (sz[0] - 0.02, sz[1] + 0.004, sz[2] - 0.012), PAGE,
              rot=(0, 0, rad(r)), j=0.002)
        z += sz[2]
    p.box(V(-0.37, 0.17, H + 0.04 + 0.105), (0.04, 0.16, 0.22), B2, rot=(0, rad(-7), 0), j=0.003)
    # desk lamp
    lb = V(0.26, 0.14, H + 0.04)
    p.lathe([(lb.z, 0.065), (lb.z + 0.02, 0.06), (lb.z + 0.03, 0.02)], BRASS, sides=7, center=(lb.x, lb.y, 0))
    arm = [lb + V(0, 0, 0.03), lb + V(-0.03, -0.02, 0.17), lb + V(-0.1, -0.08, 0.22)]
    p.loft(arm, [0.008, 0.008, 0.008], BRASS, sides=4)
    sc = arm[-1]
    sv = p.lathe([(sc.z + 0.02, 0.025), (sc.z - 0.03, 0.05), (sc.z - 0.07, 0.085)], LAMP, sides=8,
                 center=(sc.x, sc.y, 0), cap0=False, cap1=True)
    p.xf(sv, Euler((rad(18), rad(-20), 0)).to_matrix(), center=sc)
    shear(p, k=0.0, twist=4.0)


def m_prop_toybox():
    WD = mat('ToyboxWood', '#4a2f2a')
    WD2 = mat('ToyboxWoodDark', '#2e1d1a')
    IRON = mat('IronStrap', '#2c2a2c')
    VOID = mat('ToyboxVoid', '#080607')
    PAINT = mat('FadedPaintBlue', '#3e5068')
    DOLL = mat('DollPorcelain', '#cdbfae')
    BALL = mat('BallDullRed', '#7a2e2a')
    p = Part('prop_toybox_mesh', (0, 0, 0), None, jit=0.005)
    W, D, H = 0.8, 0.5, 0.45
    for s in (1, -1):
        for t in (1, -1):
            p.ico(V(s * (W / 2 - 0.05), t * (D / 2 - 0.05), 0.02), (0.03, 0.03, 0.025), WD2, sub=1, j=0.003)
    p.box(V(0, 0, 0.04 + 0.015), (W, D, 0.03), WD)
    for t in (1, -1):
        p.box(V(0, t * (D / 2 - 0.015), 0.04 + H / 2), (W, 0.03, H), WD)
    for s in (1, -1):
        p.box(V(s * (W / 2 - 0.015), 0, 0.04 + H / 2), (0.03, D, H), WD)
    p.box(V(0, 0, 0.04 + H / 2), (W - 0.06, D - 0.06, H - 0.04), VOID, j=0.0)
    p.box(V(0, -D / 2 - 0.004, 0.04 + H / 2), (W - 0.16, 0.012, H - 0.14), PAINT, j=0.004)
    for s in (1, -1):
        p.box(V(s * (W / 2 - 0.08), -D / 2 - 0.008, 0.04 + H / 2), (0.05, 0.016, H + 0.01), IRON, j=0.002)
    # lid hinged at the back, slightly open
    hinge = V(0, D / 2, 0.04 + H)
    lv = p.box(hinge + V(0, -D / 2 - 0.01, 0.03), (W + 0.03, D + 0.03, 0.06), WD)
    for s in (1, -1):
        lv += p.box(hinge + V(s * (W / 2 - 0.08), -D / 2 - 0.01, 0.064), (0.05, D + 0.04, 0.012), IRON, j=0.002)
    p.xf(lv, Euler((rad(-20), 0, 0)).to_matrix(), center=hinge)
    # toys peeking out: a porcelain doll arm over the rim and a ball
    rim = V(-0.12, -D / 2 + 0.01, 0.04 + H + 0.01)
    p.loft([rim + V(0, 0.06, 0.02), rim + V(0.0, -0.02, 0.03), rim + V(0.02, -0.05, -0.08)], [0.022, 0.02, 0.018],
           DOLL, sides=5, j=0.003)
    p.ico(rim + V(0.025, -0.055, -0.11), (0.022, 0.012, 0.03), DOLL, sub=1, j=0.002)
    p.ico(V(0.18, 0.0, 0.04 + H + 0.02), 0.09, BALL, sub=1, j=0.008)
    shear(p, k=0.0, twist=-5.0)


LETTERS = {
    'A': [((-0.7, -0.8), (0, 0.8)), ((0, 0.8), (0.7, -0.8)), ((-0.35, -0.15), (0.35, -0.15))],
    'E': [((-0.55, -0.8), (-0.55, 0.8)), ((-0.55, 0.8), (0.55, 0.8)), ((-0.55, 0), (0.35, 0)),
          ((-0.55, -0.8), (0.55, -0.8))],
    'H': [((-0.55, -0.8), (-0.55, 0.8)), ((0.55, -0.8), (0.55, 0.8)), ((-0.55, 0), (0.55, 0))],
    'K': [((-0.55, -0.8), (-0.55, 0.8)), ((-0.55, 0), (0.55, 0.8)), ((-0.3, 0.15), (0.55, -0.8))],
    'L': [((-0.5, -0.8), (-0.5, 0.8)), ((-0.5, -0.8), (0.55, -0.8))],
    'M': [((-0.65, -0.8), (-0.65, 0.8)), ((-0.65, 0.8), (0, 0)), ((0, 0), (0.65, 0.8)), ((0.65, 0.8), (0.65, -0.8))],
    'N': [((-0.55, -0.8), (-0.55, 0.8)), ((-0.55, 0.8), (0.55, -0.8)), ((0.55, -0.8), (0.55, 0.8))],
    'T': [((-0.65, 0.8), (0.65, 0.8)), ((0, 0.8), (0, -0.8))],
    'X': [((-0.6, -0.8), (0.6, 0.8)), ((-0.6, 0.8), (0.6, -0.8))],
    'Z': [((-0.55, 0.8), (0.55, 0.8)), ((0.55, 0.8), (-0.55, -0.8)), ((-0.55, -0.8), (0.55, -0.8))],
    'V': [((-0.6, 0.8), (0, -0.8)), ((0, -0.8), (0.6, 0.8))],
    'Y': [((-0.6, 0.8), (0, 0.0)), ((0.6, 0.8), (0, 0.0)), ((0, 0.0), (0, -0.8))],
    'F': [((-0.5, -0.8), (-0.5, 0.8)), ((-0.5, 0.8), (0.55, 0.8)), ((-0.5, 0), (0.3, 0))],
    'I': [((0, -0.8), (0, 0.8)), ((-0.35, 0.8), (0.35, 0.8)), ((-0.35, -0.8), (0.35, -0.8))],
}


def m_prop_blocks():
    COLS = [mat('BlockRed', '#7a3a33'), mat('BlockBlue', '#3e5470'), mat('BlockMustard', '#8a7334'),
            mat('BlockGreen', '#4f6447')]
    PANEL = mat('BlockPanelCream', '#bcae90')
    INK = mat('BlockLetterInk', '#2a2220')
    p = Part('prop_blocks_mesh', (0, 0, 0), None, jit=0.004)

    def block(c, size, rotz, col, letters, tilt=(0, 0)):
        R = Euler((tilt[0], tilt[1], rotz)).to_matrix()
        vs = p.box(V(0, 0, 0), (size, size, size), col)
        h = size / 2
        faces = [(V(0, -1, 0), V(1, 0, 0)), (V(1, 0, 0), V(0, 1, 0)), (V(0, 1, 0), V(-1, 0, 0)),
                 (V(-1, 0, 0), V(0, -1, 0)), (V(0, 0, 1), V(1, 0, 0))]
        for (n, rgt), L in zip(faces, letters):
            up = n.cross(rgt) if n.z == 0 else V(0, 1, 0)
            up = V(0, 0, 1) if n.z == 0 else up
            fc = n * h
            vs += p.box(fc + n * 0.003, (size * 0.78 if abs(n.x) < 0.5 else 0.008,
                                         size * 0.78 if abs(n.y) < 0.5 else 0.008,
                                         size * 0.78 if abs(n.z) < 0.5 else 0.008), PANEL, j=0.002)
            sc = size * 0.3
            for (a, b) in LETTERS[L]:
                pa = fc + n * 0.009 + rgt * a[0] * sc + up * a[1] * sc
                pb = fc + n * 0.009 + rgt * b[0] * sc + up * b[1] * sc
                vs += p.loft([pa, pb], [(size * 0.035, 0.006), (size * 0.035, 0.006)], INK, sides=4, phase=pi / 4,
                             j=0.0)
        for v in vs:
            v.co = Vector(c) + R @ v.co

    block(V(0.0, 0.03, 0.15), 0.3, rad(6), COLS[0], 'HAXEN')
    block(V(0.03, 0.01, 0.3 + 0.125), 0.25, rad(-14), COLS[1], 'ELKMZ')
    block(V(-0.015, 0.03, 0.55 + 0.105), 0.21, rad(17), COLS[2], 'LTVYI')
    block(V(0.3, -0.18, 0.115), 0.2, rad(35), COLS[3], 'PFHNA'.replace('P', 'F'), tilt=(0, rad(-12)))
    # centre the pile on the tile and keep the tilted block above the floor
    for v in p.bm.verts:
        v.co += V(-0.14, 0.065, 0)
    for v in p.bm.verts:
        if v.co.z < 0:
            v.co.z = 0.0


def m_prop_rocking_horse():
    WD = mat('RockerWood', '#3a2820')
    BODY = mat('HorsePaintDirtyCream', '#857762')
    DAP = mat('HorseDapple', '#4e463a')
    MANE = mat('ManeDark', '#2a2020')
    SAD = mat('SaddleOxblood', '#5a2422')
    EYE = mat('ButtonEyeBlack', '#0c0a0a')
    BRASS = mat('TarnishedBrass', '#7a6430')
    p = Part('prop_rocking_horse_mesh', (0, 0, 0), None, jit=0.005)
    for s in (1, -1):
        pts = []
        for i in range(9):
            y = -0.43 + 0.86 * i / 8
            pts.append(V(0.16 * s, y, 0.025 + 0.55 * y * y))
        p.loft(pts, [(0.018, 0.03)] * len(pts), WD, sides=4, phase=pi / 4)
    for y in (-0.3, 0.3):
        p.box(V(0, y, 0.028 + 0.55 * y * y + 0.02), (0.36, 0.04, 0.025), WD, j=0.003)
    for s in (1, -1):
        for y in (-0.2, 0.2):
            p.loft([V(0.16 * s, y * 1.25, 0.06), V(0.07 * s, y, 0.43)], [0.022, 0.026], BODY, sides=5)
    bv = p.loft([V(0, 0.27, 0.49), V(0, 0.12, 0.5), V(0, -0.08, 0.5), V(0, -0.2, 0.52)],
                [(0.09, 0.085), (0.12, 0.11), (0.12, 0.11), (0.09, 0.09)], BODY, sides=7)
    p.loft([V(0, -0.17, 0.52), V(0, -0.26, 0.7)], [(0.07, 0.06), (0.055, 0.05)], BODY, sides=6)
    p.loft([V(0, -0.24, 0.74), V(0, -0.33, 0.7), V(0, -0.42, 0.64)], [(0.06, 0.06), (0.05, 0.055), (0.04, 0.045)],
           BODY, sides=6)
    for s in (1, -1):
        p.cone(V(0.03 * s, -0.24, 0.77), V(0.045 * s, -0.22, 0.83), 0.018, BODY, sides=4, j=0.002)
        p.bar(V(0.0, -0.3, 0.72), V(0.08 * s, -0.3, 0.72), 0.01, BRASS, sides=5, j=0.0)
    p.ico(V(0.045, -0.33, 0.71), 0.014, EYE, sub=1, j=0.0)
    p.box(V(-0.046, -0.33, 0.71), (0.004, 0.02, 0.003), EYE, rot=(rad(30), 0, 0), j=0.0)  # stitched-shut eye
    p.box(V(-0.046, -0.33, 0.71), (0.004, 0.02, 0.003), EYE, rot=(rad(-30), 0, 0), j=0.0)
    for k in range(7):
        t = k / 6
        b = V(0, lerp(-0.2, -0.25, t), lerp(0.6, 0.78, t))
        p.cone(b, b + V(0, 0.07, 0.03 - 0.02 * t), 0.022, MANE, sides=4, j=0.004)
    p.loft([V(0, 0.3, 0.5), V(0, 0.38, 0.42), V(0, 0.4, 0.3)], [0.03, 0.025, 0.0], MANE, sides=5, j=0.006)
    p.ico(V(0, 0.02, 0.6), (0.11, 0.12, 0.025), SAD, sub=1, j=0.004)
    for (y, z, s) in ((0.1, 0.53, 1), (-0.05, 0.55, -1), (0.2, 0.47, -1), (-0.12, 0.47, 1)):
        p.disc(V(0.118 * s, y, z), V(s, 0, 0.1), 0.03, DAP, sides=5, j=0.004)
    shear(p, k=0.0, twist=-6.0)


# ============================================================================
# registry / descriptions
# ============================================================================
MODELS = {
    'fire01': m_fire01, 'poison01': m_poison01, 'water01': m_water01, 'elec01': m_elec01,
    'crawler': m_crawler, 'spitter': m_spitter, 'roller': m_roller, 'lamplighter': m_lamplighter,
    'globe': m_globe, 'prop_wardrobe': m_prop_wardrobe, 'prop_bed': m_prop_bed, 'prop_desk': m_prop_desk,
    'prop_toybox': m_prop_toybox, 'prop_blocks': m_prop_blocks, 'prop_rocking_horse': m_prop_rocking_horse,
}

REQUIRED = {
    'fire01': ['Body', 'Head', 'Collar', 'Cloak', 'ArmL', 'ArmR', 'LegL', 'LegR', 'Lantern', 'LanternCore'],
    'poison01': ['Skirt', 'Mouth_1', 'Mouth_2', 'Mouth_3', 'Mouth_4', 'Mouth_5', 'Torso', 'Head', 'ArmL', 'ArmR',
                 'FootL', 'FootR'],
    'water01': ['Body', 'Head', 'Bell', 'ArmL', 'ArmR', 'Tentacles'],
    'elec01': ['Body', 'Head', 'EarL', 'EarR', 'ArmL', 'ArmR', 'LegL', 'LegR', 'Key'],
    'crawler': ['Body', 'Head', 'Jaw'] + ['Leg_%d' % i for i in range(1, 7)],
    'spitter': ['Body', 'Head', 'Abdomen'] + ['Leg_%d' % i for i in range(1, 9)],
    'roller': ['Body', 'Shell', 'Head'] + ['Leg_%d' % i for i in range(1, 7)],
    'lamplighter': ['Body', 'Head', 'ArmL', 'ArmR', 'Pole', 'Lantern', 'LanternCore'],
    'globe': ['Base', 'Glass', 'Sleeper'],
    'prop_wardrobe': [], 'prop_bed': [], 'prop_desk': [], 'prop_toybox': [], 'prop_blocks': [],
    'prop_rocking_horse': [],
}


def verify(names, built):
    rows = []
    ok_all = True
    for n in names:
        clean()
        path = os.path.join(OUT_DIR, n + '.glb')
        bpy.ops.import_scene.gltf(filepath=path)
        objs = {o.name: o for o in bpy.data.objects}
        req = [n] + REQUIRED[n]
        missing = [r for r in req if r not in objs]
        tris = 0
        for o in bpy.data.objects:
            if o.type == 'MESH':
                tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
        # pivot check: imported world position (Blender space) vs authored pivot
        bpy.context.view_layer.update()
        maxdev = 0.0
        if n in built:
            for pname, piv in built[n]['pivots'].items():
                if pname in objs:
                    dev = (objs[pname].matrix_world.translation - Vector(piv)).length
                    maxdev = max(maxdev, dev)
        parent_ok = True
        if n in built:
            for pname, par in built[n]['parents'].items():
                o = objs.get(pname)
                if o is None or o.parent is None or o.parent.name != par:
                    parent_ok = False
        ok = not missing and parent_ok and maxdev < 1e-3
        ok_all &= ok
        rows.append((n, 'OK' if ok else 'FAIL', tris, len([o for o in bpy.data.objects if o.type == 'MESH']),
                     ','.join(missing) or '-', round(maxdev, 5), parent_ok))
    print('\n==== GLB RE-IMPORT CHECK ====')
    print('%-20s %-5s %6s %6s %-12s %-8s %s' % ('model', 'stat', 'tris', 'meshes', 'missing', 'pivdev', 'parents'))
    for r in rows:
        print('%-20s %-5s %6d %6d %-12s %-8s %s' % r)
    print('ALL OK' if ok_all else 'SOME FAILED')
    return rows


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    names = [a for a in argv if a in MODELS] or list(MODELS)
    os.makedirs(OUT_DIR, exist_ok=True)
    built = {}
    for n in names:
        clean()
        PARTS.clear()
        MODELS[n]()
        root, meshes, tris, pivots, parents = build(n)
        export(n, root)
        bb = render_views(n, meshes)
        built[n] = {'tris': tris, 'pivots': pivots, 'parents': parents, 'bbox': bb,
                    'parts': [m.name for m in meshes]}
        print('[built] %-20s tris=%5d parts=%d bbox=%s' % (n, tris, len(meshes), bb))
    verify(names, built)
    summ = os.environ.get('MODEL_SUMMARY_JSON')
    if summ:
        with open(summ, 'w', encoding='utf-8') as f:
            json.dump(built, f, indent=1, ensure_ascii=False)


if __name__ == '__main__':
    main()
