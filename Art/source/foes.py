# -*- coding: utf-8 -*-
"""Room enemies for the nursery and the bathroom (策划案 15 §4).

Same conventions as rig_base.py: metres, 1 tile = 1 m, origin = feet centre on the ground,
front = Blender -Y (Godot +Z), rigid parts parented under a root empty named like the model.
Palette follows the existing foes: ink-black bodies, one dull room accent, small emissive eyes.

Build:  python build_foes.py [names...]   (bpy 5.2, see build_foes.py)
"""
import math
from mathutils import Vector, Euler
from rig_base import Part, mat, V, rad, lerp, poly_at, pi, MODELS, REQUIRED


# ============================================================================
# 蒲公英 puffball — a seed-head on a bent stem, one eye inside the fluff
# ============================================================================
def m_puffball():
    INK = mat('InkBlack', '#121014')
    STEM = mat('StemMoss', '#2f3a22')
    STEM2 = mat('StemMossLight', '#4c5b2e')
    FLUFF = mat('PappusGrey', '#aaa797', rough=0.95)
    FLUFF2 = mat('PappusDim', '#6f6d64', rough=0.95)
    SEED = mat('SeedBrown', '#3b2c1c')
    EYE = mat('EyeSickYellow', '#d9e65a', emit=4.0)

    body = Part('Body', (0, 0, 0.0), None, jit=0.004)
    # root-feet: four splayed roots gripping the floor
    for k in range(5):
        a = rad(90 + 72 * k + 18)
        d = V(math.cos(a), math.sin(a), 0)
        body.loft([V(0, 0, 0.08), d * 0.1 + V(0, 0, 0.05), d * 0.2 + V(0, 0, 0.0), d * 0.25 + V(0, 0, 0.0)],
                  [0.03, 0.022, 0.012, 0.0], STEM, sides=5, j=0.003)
    body.ico(V(0, 0, 0.07), (0.07, 0.07, 0.06), STEM, sub=1)
    # two ragged leaves at the base
    for s in (1, -1):
        b = V(0.03 * s, 0.0, 0.1)
        body.loft([b, b + V(0.1 * s, 0.02, 0.07), b + V(0.17 * s, 0.03, 0.06), b + V(0.22 * s, 0.05, 0.02)],
                  [(0.012, 0.04), (0.01, 0.045), (0.008, 0.03), 0.0], STEM2, sides=4, j=0.004)

    stem = Part('Stem', (0, 0, 0.1), body, jit=0.003)
    spine = [V(0, 0, 0.1), V(0.01, 0.02, 0.3), V(0.0, 0.01, 0.5), V(-0.02, -0.03, 0.62)]
    stem.loft(spine, [0.03, 0.024, 0.02, 0.018], STEM, sides=6)
    for t in (0.35, 0.62):
        p, tg = poly_at(spine, t)
        stem.cone(p, p + V(0.05, 0.0, 0.03), 0.01, STEM2, sides=3, j=0.002)
        stem.cone(p + V(0, 0, 0.04), p + V(-0.05, 0.01, 0.07), 0.009, STEM2, sides=3, j=0.002)

    # seed head: dark core with an eye, many pappus spokes ending in tufts
    C = V(-0.02, -0.03, 0.72)
    seeds = Part('Seeds', C, stem, jit=0.002)
    seeds.ico(C, 0.085, SEED, sub=2)
    seeds.ico(C + V(0, -0.075, 0.0), (0.04, 0.02, 0.032), INK, sub=1, j=0.001)
    seeds.ico(C + V(0, -0.088, 0.003), (0.022, 0.012, 0.02), EYE, sub=1, j=0.0)
    golden = pi * (3 - math.sqrt(5))
    N = 46
    for i in range(N):
        y = 1 - 2 * (i + 0.5) / N
        r = math.sqrt(1 - y * y)
        th = golden * i
        d = Vector((math.cos(th) * r, y, math.sin(th) * r))
        if d.y < -0.75:
            continue   # leave the face open
        L = 0.2 + 0.03 * ((i * 7) % 3)
        a = C + d * 0.08
        b = C + d * L
        seeds.bar(a, b, 0.004, FLUFF2, sides=3, j=0.0)
        tuft = FLUFF if i % 3 else FLUFF2
        seeds.ico(b, (0.035, 0.035, 0.035), tuft, sub=1, j=0.006)
    # a few seeds already flying loose
    for k, off in enumerate((V(0.22, 0.1, 0.25), V(-0.25, 0.05, 0.18), V(0.05, 0.2, 0.32))):
        p = C + off
        seeds.bar(p, p + V(0, 0, -0.06), 0.003, FLUFF2, sides=3, j=0.0)
        seeds.ico(p, 0.03, FLUFF, sub=1, j=0.006)


# ============================================================================
# 发条兵 windup — a chipped tin soldier with a key in its back
# ============================================================================
def m_windup():
    TIN = mat('TinRedChipped', '#561716')
    TIN2 = mat('TinRedDark', '#3d1210')
    BRASS = mat('BrassDull', '#8a6a2c', rough=0.5)
    INK = mat('InkBlack', '#121014')
    FACE = mat('TinFacePale', '#b9ab95')
    SHAKO = mat('ShakoBlack', '#18141a')
    EYE = mat('EyePaintedAmber', '#ffb43a', emit=3.5)
    RUST = mat('RustEdge', '#5a3a22')

    body = Part('Body', (0, 0, 0.42), None, jit=0.004)
    # tunic: an octagonal drum that flares into coat tails
    body.lathe([(0.3, 0.13, 0.11), (0.36, 0.15, 0.13), (0.5, 0.14, 0.12), (0.66, 0.13, 0.115), (0.72, 0.1, 0.09)],
               TIN, sides=8, phase=pi / 8)
    body.lathe([(0.25, 0.14, 0.12, 0.02), (0.31, 0.135, 0.115)], TIN2, sides=8, phase=pi / 8, cap1=False)
    # cross belts + buttons
    body.bar(V(-0.1, -0.13, 0.66), V(0.1, -0.13, 0.36), 0.012, FACE, sides=3, j=0.001)
    body.bar(V(0.1, -0.13, 0.66), V(-0.1, -0.13, 0.36), 0.012, FACE, sides=3, j=0.001)
    for z in (0.62, 0.54, 0.46, 0.38):
        body.ico(V(0, -0.142, z), 0.014, BRASS, sub=1, j=0.0)
    body.lathe([(0.35, 0.152, 0.132), (0.375, 0.152, 0.132)], BRASS, sides=8, phase=pi / 8, cap0=False, cap1=False)
    # epaulettes
    for s in (1, -1):
        body.box(V(0.13 * s, 0, 0.71), (0.07, 0.09, 0.025), BRASS, j=0.002)
        for k in range(4):
            body.bar(V((0.1 + 0.02 * k) * s, -0.04, 0.7), V((0.1 + 0.02 * k) * s, -0.04, 0.66), 0.004, BRASS,
                     sides=3, j=0.0)
    # rust bloom where the paint flaked
    body.ico(V(0.09, -0.11, 0.5), (0.03, 0.01, 0.04), RUST, sub=1, j=0.003)
    body.ico(V(-0.06, 0.12, 0.6), (0.04, 0.01, 0.03), RUST, sub=1, j=0.003)
    # base plate (toy soldiers stand on one)
    body.box(V(0, 0, 0.012), (0.3, 0.26, 0.024), INK, j=0.002)

    key = Part('Key', (0, 0.13, 0.55), body, jit=0.002)
    key.bar(V(0, 0.12, 0.55), V(0, 0.2, 0.55), 0.013, BRASS, sides=5)
    for s in (1, -1):
        key.torus(V(0.055 * s, 0.215, 0.55), 0.05, 0.014, BRASS, axis='Y', segs=10, sides=4, sb=0.7)

    hd = Part('Head', (0, 0, 0.74), body, jit=0.003)
    hd.lathe([(0.73, 0.04), (0.76, 0.05)], FACE, sides=8, cap0=False)
    hd.ico(V(0, -0.005, 0.83), (0.075, 0.07, 0.085), FACE, sub=2)
    for s in (1, -1):
        hd.ico(V(0.03 * s, -0.068, 0.84), (0.012, 0.006, 0.012), EYE, sub=1, j=0.0)
        hd.ico(V(0.05 * s, -0.055, 0.8), (0.016, 0.006, 0.012), TIN, sub=1, j=0.001)  # painted cheeks
    hd.bar(V(-0.025, -0.07, 0.785), V(0.025, -0.07, 0.785), 0.004, INK, sides=3, j=0.0)
    # tall shako with chin strap and plume
    sh = Part('Hat', (0, 0, 0.9), hd, jit=0.003)
    sh.lathe([(0.89, 0.08, 0.075), (0.92, 0.082, 0.077), (1.06, 0.09, 0.085), (1.08, 0.093, 0.088)], SHAKO, sides=10)
    sh.box(V(0, -0.075, 0.9), (0.15, 0.06, 0.012), SHAKO, rot=(rad(-25), 0, 0), j=0.001)
    sh.lathe([(0.92, 0.084, 0.079), (0.945, 0.084, 0.079)], BRASS, sides=10, cap0=False, cap1=False)
    sh.ico(V(0, -0.085, 1.0), (0.025, 0.01, 0.03), BRASS, sub=1, j=0.0)
    sh.loft([V(0, -0.02, 1.08), V(0.0, -0.01, 1.13), V(0.0, 0.02, 1.16)], [0.03, 0.025, 0.0], TIN, sides=6, j=0.004)
    for s in (1, -1):
        sh.bar(V(0.075 * s, -0.01, 0.9), V(0.06 * s, -0.05, 0.78), 0.005, BRASS, sides=3, j=0.0)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.155 * s, 0, 0.68)
        arm = Part(nm, S, body, jit=0.003)
        E = S + V(0.02 * s, -0.01, -0.15)
        W = E + V(0.0, -0.08, -0.08)
        arm.loft([S, E, W], [0.045, 0.04, 0.036], TIN, sides=6)
        arm.lathe([(W.z + 0.012, 0.04), (W.z - 0.012, 0.04)], BRASS, sides=6, center=(W.x, W.y, 0), cap0=False,
                  cap1=False)
        arm.ico(W + V(0, -0.03, -0.03), (0.04, 0.045, 0.04), FACE, sub=1, j=0.002)  # mitten fist

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.065 * s, 0, 0.3)
        leg = Part(nm, Hp, body, jit=0.003)
        leg.loft([Hp, Hp + V(0, 0, -0.16), Hp + V(0, -0.01, -0.27)], [0.045, 0.042, 0.04], SHAKO, sides=6)
        leg.box(Hp + V(0, -0.03, -0.27), (0.08, 0.13, 0.04), INK, j=0.002)
        leg.bar(Hp + V(0.045 * s, -0.01, -0.02), Hp + V(0.045 * s, -0.01, -0.2), 0.006, TIN, sides=3, j=0.0)


# ============================================================================
# 霉熊 moldbear — a slumped teddy with mould blooms and a glowing button eye
# ============================================================================
def m_moldbear():
    FUR = mat('TeddyFurDirty', '#5a4632', rough=0.95)
    FUR2 = mat('TeddyFurDark', '#3a2c1f', rough=0.95)
    PAD = mat('TeddyPadFelt', '#7a6650', rough=0.95)
    MOLD = mat('MoldGreen', '#5f7a2a', rough=1.0)
    MOLD2 = mat('MoldPale', '#a8b66a', rough=1.0)
    SPORE = mat('SporeGlow', '#b6e05a', emit=2.6)
    THREAD = mat('StitchThread', '#c9b79a')
    BTN = mat('ButtonEyeGlow', '#d7f06a', emit=4.0)
    INK = mat('InkBlack', '#121014')

    body = Part('Body', (0, 0.02, 0.28), None, jit=0.008)
    body.ico(V(0, 0.02, 0.27), (0.21, 0.19, 0.23), FUR, sub=2)
    body.ico(V(0, -0.11, 0.25), (0.13, 0.08, 0.15), PAD, sub=1, j=0.005)
    # stitched seam down the belly, a split with stuffing showing
    for k in range(6):
        z = 0.42 - 0.05 * k
        body.bar(V(-0.025, -0.185, z), V(0.025, -0.19, z - 0.01), 0.005, THREAD, sides=3, j=0.0)
    body.ico(V(0.05, -0.17, 0.2), (0.04, 0.02, 0.03), MOLD2, sub=1, j=0.006)
    # mould blooms on the shoulders and back, with spore beads
    for (p, r) in ((V(0.12, 0.08, 0.42), 0.07), (V(-0.14, 0.1, 0.35), 0.06), (V(0.0, 0.18, 0.3), 0.08),
                   (V(-0.05, 0.05, 0.47), 0.05)):
        body.ico(p, (r, r, r * 0.55), MOLD, sub=1, j=0.012)
        for k in range(3):
            a = rad(120 * k + 30)
            body.ico(p + V(math.cos(a) * r * 0.6, math.sin(a) * r * 0.6, r * 0.45), r * 0.22,
                     MOLD2 if k else SPORE, sub=1, j=0.002)
    # sitting legs: stubby, splayed forwards
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.1 * s, -0.04, 0.12)
        leg = Part(nm, Hp, body, jit=0.006)
        leg.loft([Hp, Hp + V(0.04 * s, -0.12, -0.04), Hp + V(0.06 * s, -0.2, -0.05)], [0.075, 0.07, 0.065], FUR,
                 sides=7)
        leg.disc(Hp + V(0.06 * s, -0.265, -0.05), V(0, -1, 0.1), (0.05, 0.055), PAD, sides=8, j=0.002)
        if s < 0:
            leg.ico(Hp + V(0.02 * s, -0.1, 0.02), (0.05, 0.05, 0.03), MOLD, sub=1, j=0.008)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.17 * s, -0.02, 0.4)
        arm = Part(nm, S, body, jit=0.006)
        arm.loft([S, S + V(0.06 * s, -0.04, -0.12), S + V(0.06 * s, -0.08, -0.22)], [0.06, 0.055, 0.05], FUR,
                 sides=7)
        arm.ico(S + V(0.06 * s, -0.09, -0.25), (0.05, 0.045, 0.045), PAD, sub=1, j=0.004)
        # claws poking through the felt
        for k in range(3):
            b = S + V((0.04 + 0.02 * k) * s, -0.12, -0.27)
            arm.cone(b, b + V(0.0, -0.035, -0.02), 0.008, INK, sides=3, j=0.0)

    hd = Part('Head', (0, -0.02, 0.5), body, jit=0.007)
    hd.ico(V(0, -0.03, 0.6), (0.15, 0.14, 0.13), FUR, sub=2)
    hd.ico(V(0, -0.15, 0.57), (0.065, 0.05, 0.05), PAD, sub=1, j=0.004)
    hd.ico(V(0, -0.2, 0.585), (0.022, 0.015, 0.016), INK, sub=1, j=0.0)
    hd.bar(V(0, -0.195, 0.565), V(0, -0.19, 0.535), 0.004, INK, sides=3, j=0.0)
    # one button eye (glowing), one stitched-shut X
    hd.disc(V(0.055, -0.155, 0.64), V(0.2, -1, 0.1), 0.03, BTN, sides=8, j=0.0)
    for (a, b) in ((V(-0.07, -0.13, 0.665), V(-0.035, -0.145, 0.625)), (V(-0.035, -0.145, 0.665), V(-0.07, -0.13, 0.625))):
        hd.bar(a, b, 0.006, THREAD, sides=3, j=0.0)
    # ears, one torn and leaking mould
    for s in (1, -1):
        e = V(0.11 * s, 0.0, 0.71)
        hd.ico(e, (0.05, 0.03, 0.05), FUR2, sub=1, j=0.006)
        hd.ico(e + V(0, -0.02, 0), (0.03, 0.015, 0.03), PAD, sub=1, j=0.003)
    hd.ico(V(-0.12, 0.0, 0.73), (0.035, 0.025, 0.03), MOLD, sub=1, j=0.01)
    hd.ico(V(0.07, 0.05, 0.7), (0.05, 0.04, 0.025), MOLD, sub=1, j=0.01)
    hd.ico(V(0.06, 0.07, 0.72), 0.014, SPORE, sub=1, j=0.0)


# ============================================================================
# 泡泡 bubbler — a soap bubble with something curled up inside it
# ============================================================================
def m_bubbler():
    FILM = mat('SoapFilm', '#9cc6ee', alpha=0.16, rough=0.05)
    FILM2 = mat('SoapFilmRose', '#f0b8de', alpha=0.2, rough=0.05)
    INK = mat('InkBlack', '#121014')
    INK2 = mat('InkPlate', '#1e1a1f')
    EYE = mat('EyeBathBlue', '#7fd2ff', emit=4.5)
    DROP = mat('WaterDrop', '#8ec9ef', alpha=0.6, rough=0.05)

    C = V(0, 0, 0.55)
    body = Part('Body', C, None, jit=0.0)
    body.ico(C, 0.3, FILM, sub=3, j=0.0)
    body.ico(C + V(0.07, -0.09, 0.12), (0.12, 0.03, 0.08), FILM2, sub=2, j=0.0)   # sheen
    # dripping underside
    for k, (x, y) in enumerate(((0.05, -0.04), (-0.08, 0.03), (0.0, 0.08))):
        b = C + V(x, y, -0.28)
        body.loft([b, b + V(0, 0, -0.06 - 0.03 * k)], [0.02, 0.0], DROP, sides=5, j=0.0)

    core = Part('Core', C, body, jit=0.004)
    # a curled, eyeless foetus-like thing: hunched body, tail wrapped round, one big eye
    core.ico(C + V(0, 0.02, -0.02), (0.11, 0.1, 0.12), INK, sub=2)
    core.ico(C + V(0, -0.05, 0.08), (0.085, 0.08, 0.075), INK2, sub=1)
    core.ico(C + V(0, -0.125, 0.09), (0.032, 0.012, 0.032), EYE, sub=1, j=0.0)
    tail = [C + V(0.0, 0.1, -0.05), C + V(0.09, 0.07, -0.12), C + V(0.11, -0.04, -0.13), C + V(0.05, -0.1, -0.09)]
    core.loft(tail, [0.04, 0.03, 0.018, 0.0], INK, sides=5, j=0.002)
    for s in (1, -1):
        b = C + V(0.07 * s, -0.06, -0.01)
        core.loft([b, b + V(0.02 * s, -0.05, -0.04), b + V(-0.02 * s, -0.07, -0.06)], [0.016, 0.012, 0.0], INK2,
                  sides=4, j=0.001)

    orbit = Part('Orbit', C, body, jit=0.0)
    for k, (r, a, z) in enumerate(((0.065, 0, 0.1), (0.045, 130, -0.12), (0.035, 240, 0.25), (0.05, 300, -0.25))):
        p = C + V(math.cos(rad(a)) * 0.42, math.sin(rad(a)) * 0.42, z)
        orbit.ico(p, r, FILM if k % 2 == 0 else FILM2, sub=2, j=0.0)


# ============================================================================
# 火花虫 sparker — a silverfish whose mandibles are plug prongs
# ============================================================================
def m_sparker():
    INK = mat('InkBlack', '#121014')
    SCALE = mat('SilverfishScale', '#5f6670', rough=0.4)
    SCALE2 = mat('SilverfishScaleDark', '#353a42', rough=0.4)
    PRONG = mat('PlugBrass', '#b89a4a', rough=0.35)
    EYE = mat('EyeVoltYellow', '#fff070', emit=4.0)
    SPARK = mat('SparkCore', '#fff6a0', emit=7.0)

    body = Part('Body', (0, 0, 0.11), None, jit=0.003)
    segs = []
    for i in range(7):
        y = -0.12 + 0.065 * i
        w = 0.11 - 0.012 * i
        segs.append((V(0, y, 0.1 - 0.004 * i), w))
    for i, (c, w) in enumerate(segs):
        body.ico(c, (w, 0.045, 0.05), SCALE if i % 2 == 0 else SCALE2, sub=1)
        body.bar(c + V(-w * 0.9, 0.0, 0.035), c + V(w * 0.9, 0.0, 0.035), 0.006, SCALE2, sides=3, j=0.0)
    # three trailing cerci
    for s in (-1, 0, 1):
        b = V(0.0, 0.3, 0.08)
        body.loft([b, b + V(0.06 * s, 0.12, 0.03), b + V(0.11 * s, 0.22, 0.06)], [0.01, 0.006, 0.0], INK, sides=4,
                  j=0.001)

    hd = Part('Head', (0, -0.15, 0.1), body, jit=0.003)
    hd.ico(V(0, -0.19, 0.1), (0.075, 0.06, 0.05), SCALE2, sub=1)
    for s in (1, -1):
        hd.ico(V(0.045 * s, -0.225, 0.12), 0.012, EYE, sub=1, j=0.0)
        # the plug: two flat brass prongs as mandibles
        hd.box(V(0.03 * s, -0.29, 0.09), (0.016, 0.09, 0.03), PRONG, j=0.001)
        # long feelers
        b = V(0.03 * s, -0.23, 0.14)
        hd.loft([b, b + V(0.06 * s, -0.12, 0.1), b + V(0.16 * s, -0.2, 0.08)], [0.006, 0.004, 0.0], INK, sides=3,
                j=0.001)

    spark = Part('Spark', (0, 0.36, 0.13), body, jit=0.0)
    spark.ico(V(0, 0.36, 0.13), 0.03, SPARK, sub=1, j=0.0)
    for k in range(5):
        a = rad(72 * k)
        d = V(math.cos(a), 0.3 * math.sin(a), math.sin(a))
        spark.cone(V(0, 0.36, 0.13), V(0, 0.36, 0.13) + d * 0.07, 0.008, SPARK, sides=3, j=0.0)

    n = 1
    for y in (-0.08, 0.0, 0.08):
        for s in (1, -1):
            Hp = V(0.07 * s, y, 0.08)
            leg = Part('Leg_%d' % n, Hp, body, jit=0.002)
            n += 1
            K = V(0.15 * s, y - 0.01, 0.12)
            F = V(0.22 * s, y + 0.02, 0.0)
            leg.loft([Hp, K, F], [0.012, 0.009, 0.0], INK, sides=4)


# ============================================================================
# 肥皂虫 soapbug — a pale slug wearing a worn bar of soap as a shell
# ============================================================================
def m_soapbug():
    SLUG = mat('SlugGrey', '#4a4650', rough=0.3)
    SLUG2 = mat('SlugUnder', '#6a6470', rough=0.3)
    SOAP = mat('SoapBarPink', '#e9b9c9', rough=0.55)
    SOAP2 = mat('SoapBarWorn', '#c993a6', rough=0.55)
    FOAM = mat('FoamWhite', '#f2f6ff', alpha=0.85, rough=0.2)
    EYE = mat('EyeStalkPink', '#ff9ad0', emit=4.0)
    INK = mat('InkBlack', '#121014')

    body = Part('Body', (0, 0, 0.08), None, jit=0.004)
    path = [V(0, -0.26, 0.07), V(0, -0.15, 0.09), V(0, 0.0, 0.1), V(0, 0.15, 0.085), V(0, 0.28, 0.05),
            V(0, 0.36, 0.02)]
    body.loft(path, [(0.08, 0.06), (0.13, 0.08), (0.15, 0.09), (0.13, 0.08), (0.08, 0.05), 0.0], SLUG, sides=9)
    body.loft([V(0, -0.24, 0.02), V(0, 0.0, 0.02), V(0, 0.3, 0.015)], [(0.1, 0.02), (0.17, 0.022), (0.09, 0.015)],
              SLUG2, sides=8, j=0.002)
    # lather clinging to its foot
    for (x, y, r) in ((0.15, -0.05, 0.04), (-0.16, 0.06, 0.035), (0.12, 0.2, 0.03), (-0.1, -0.18, 0.03),
                      (0.02, 0.33, 0.025)):
        body.ico(V(x, y, r * 0.5), r, FOAM, sub=1, j=0.004)

    shell = Part('Shell', (0, 0.07, 0.17), body, jit=0.0)
    # a worn soap bar: rounded box, bevelled, with a sunk lettered panel
    shell.box(V(0, 0.07, 0.19), (0.22, 0.32, 0.08), SOAP, rot=(rad(-6), 0, 0), j=0.0)
    shell.box(V(0, 0.07, 0.23), (0.18, 0.28, 0.03), SOAP2, rot=(rad(-6), 0, 0), j=0.0)
    shell.box(V(0, 0.07, 0.242), (0.13, 0.2, 0.012), SOAP, rot=(rad(-6), 0, 0), j=0.0)
    for k in range(3):
        shell.bar(V(-0.04, 0.01 + 0.05 * k, 0.252 - 0.005 * k), V(0.04, 0.01 + 0.05 * k, 0.252 - 0.005 * k),
                  0.006, SOAP2, sides=3, j=0.0)
    shell.ico(V(0.08, -0.07, 0.19), (0.05, 0.04, 0.04), SOAP2, sub=1, j=0.006)   # chipped corner
    for (x, y) in ((0.09, 0.15), (-0.1, -0.1), (-0.04, 0.17)):
        shell.ico(V(x, y, 0.26), 0.025, FOAM, sub=1, j=0.003)

    hd = Part('Head', (0, -0.22, 0.09), body, jit=0.003)
    hd.ico(V(0, -0.27, 0.08), (0.075, 0.06, 0.055), SLUG, sub=1)
    hd.bar(V(-0.03, -0.32, 0.06), V(0.03, -0.32, 0.06), 0.006, INK, sides=3, j=0.0)
    for s, nm in ((1, 'EyeL'), (-1, 'EyeR')):
        b = V(0.03 * s, -0.27, 0.12)
        st = Part(nm, b, hd, jit=0.002)
        st.loft([b, b + V(0.025 * s, -0.03, 0.1), b + V(0.05 * s, -0.06, 0.19)], [0.014, 0.011, 0.009], SLUG,
                sides=5)
        st.ico(b + V(0.05 * s, -0.065, 0.205), 0.022, EYE, sub=1, j=0.0)
        # short lower tentacles
        c = V(0.035 * s, -0.31, 0.05)
        hd.loft([c, c + V(0.02 * s, -0.04, -0.01)], [0.01, 0.0], SLUG2, sides=4, j=0.0)

# ============================================================================
# 床底的大家伙 bedbeast — nursery boss: a patchwork quilt humped over something,
# two eyes in the dark under the hem, two long pale arms reaching out across the floor
# ============================================================================
def m_bedbeast():
    Q1 = mat('QuiltBlue', '#2b3242', rough=0.95)
    Q2 = mat('QuiltRose', '#4a3038', rough=0.95)
    Q3 = mat('QuiltMustard', '#4d4632', rough=0.95)
    HEM = mat('QuiltHem', '#8f8572', rough=0.9)
    DARK = mat('UnderBedDark', '#08070a', rough=1.0)
    SKIN = mat('PaleLimb', '#5f5a52', rough=0.7)
    NAIL = mat('GreyNail', '#5c5650', rough=0.5)
    EYE = mat('EyeUnderBed', '#ffd66a', emit=5.0)
    TOOTH = mat('ToothDull', '#e8e0c8', rough=0.6)
    THREAD = mat('StitchThread', '#c9b79a')

    # the quilt: a lumpy hump, open at the front (-Y) where the dark gap is
    body = Part('Body', (0, 0.05, 0.25), None, jit=0.01)

    def hump(i, k, t, p):
        # lumps from whatever is underneath, and a ruffled hem that sags onto the floor
        lump = 0.05 * math.sin(3 * t + 0.7) * math.sin(2.0 * i + 0.3) + 0.03 * math.sin(7 * t)
        p = p + Vector((p.x, p.y, 0)).normalized() * lump if (p.x or p.y) else p
        return p
    prof = [(0.02, 0.4, 0.37, 0.06), (0.08, 0.4, 0.37, 0.06), (0.2, 0.37, 0.34, 0.08), (0.33, 0.3, 0.28, 0.1),
            (0.43, 0.2, 0.19, 0.13), (0.49, 0.08, 0.08, 0.15), (0.5, 0.0, 0.0, 0.15)]
    # patchwork: colour each face band by a checker of rows x columns
    pal = [Q1, Q2, Q3, Q1, Q3, Q2]

    def patch(i, k, m=None):
        return pal[int(i + int(k) // 2) % len(pal)]
    body.lathe(prof, Q1, sides=16, pfn=hump, cap0=False, fm=patch)
    # stitch crosses along the patch seams
    for k in range(16):
        a = 2 * pi * k / 16
        for z, r in ((0.15, 0.38), (0.29, 0.32)):
            c = V(math.cos(a) * r, math.sin(a) * r + 0.06, z)
            body.bar(c + V(0, 0, 0.015), c - V(0, 0, 0.015), 0.004, THREAD, sides=3, j=0.0)
    # ruffled hem
    for k in range(16):
        a = 2 * pi * k / 16
        if abs(a - 1.5 * pi) > 0.28 * pi:     # no ruffle across the open front
            c = V(math.cos(a) * 0.41, math.sin(a) * 0.38 + 0.06, 0.03)
            body.ico(c, (0.045, 0.045, 0.022), HEM, sub=1, j=0.006)
    # a corner of the quilt flipped back at the front, and the dark mouth under it
    body.ico(V(0, -0.24, 0.12), (0.25, 0.11, 0.1), DARK, sub=2, j=0.004)
    body.ico(V(0, -0.27, 0.24), (0.24, 0.07, 0.035), Q2, sub=2, rot=(rad(-25), 0, 0), j=0.01)

    # eyes and teeth in the dark gap
    hd = Part('Head', (0, -0.3, 0.12), body, jit=0.0)
    for s in (1, -1):
        hd.ico(V(0.08 * s, -0.33, 0.16), (0.032, 0.012, 0.02), EYE, sub=1)
    for k in range(7):
        x = -0.11 + 0.037 * k
        hd.cone(V(x, -0.33, 0.085), V(x, -0.34, 0.05 if k % 2 else 0.06), 0.011, TOOTH, sides=3, j=0.0)

    # two long, thin arms with too many knuckles, hands flat on the floor
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.17 * s, -0.27, 0.07)
        arm = Part(nm, S, body, jit=0.004)
        pts = [S, S + V(0.05 * s, -0.1, 0.07), S + V(0.1 * s, -0.22, 0.09), S + V(0.13 * s, -0.33, 0.03),
               S + V(0.14 * s, -0.4, -0.045)]
        arm.loft(pts, [0.045, 0.038, 0.034, 0.03, 0.028], SKIN, sides=7)
        for q in pts[2:3]:
            arm.ico(q, 0.04, SKIN, sub=1, j=0.002)     # one knobbly elbow
        H = pts[-1]
        arm.ico(H + V(0, -0.03, -0.01), (0.055, 0.05, 0.018), SKIN, sub=1, j=0.003)
        for f in range(4):
            a = rad(-50 + 33 * f) * s
            d = V(math.sin(a), -math.cos(a), 0)
            b = H + V(0, -0.04, -0.015) + d * 0.04
            tip = b + d * 0.1 + V(0, 0, -0.005)
            arm.loft([b, b + d * 0.05 + V(0, 0, 0.018), tip], [0.013, 0.011, 0.008], SKIN, sides=5, j=0.0)
            arm.cone(tip, tip + d * 0.035 + V(0, 0, -0.01), 0.006, NAIL, sides=3, j=0.0)


# ============================================================================
# 排水口里的东西 drainer — bathroom boss: a round floor drain, black hair welling
# up through the slots, one wet eye looking out between the bars
# ============================================================================
def m_drainer():
    CHROME = mat('DrainChrome', '#7d868c', rough=0.3)
    CHROME2 = mat('DrainChromeDark', '#59626a', rough=0.35)
    GRIME = mat('DrainGrime', '#3d3a2c', rough=1.0)
    HOLE = mat('DrainHole', '#040506', rough=1.0)
    HAIR = mat('WetHair', '#0c0b0d', rough=0.35)
    HAIR2 = mat('WetHairSheen', '#2a2a33', rough=0.2)
    EYE = mat('DrainEyeWhite', '#d9e4e0', rough=0.2)
    IRIS = mat('DrainIris', '#6fe0ff', emit=4.5)
    WATER = mat('DrainWater', '#3c5562', alpha=0.55, rough=0.05)

    body = Part('Body', (0, 0, 0.03), None, jit=0.0)
    # puddle round the drain
    body.disc(V(0, 0, 0.006), V(0, 0, 1), (0.62, 0.55), WATER, sides=16, j=0.0)
    # chrome rim and grate
    body.torus(V(0, 0, 0.03), 0.36, 0.035, CHROME, segs=20, sides=6)
    body.disc(V(0, 0, 0.012), V(0, 0, 1), 0.34, HOLE, sides=20, j=0.0)
    for k in range(-3, 4):
        x = k * 0.085
        h = math.sqrt(max(0.0, 0.33 ** 2 - x ** 2))
        body.box(V(x, 0, 0.035), (0.03, 2 * h, 0.022), CHROME2 if k % 2 else CHROME, j=0.0)
    body.torus(V(0, 0, 0.04), 0.16, 0.014, CHROME, segs=14, sides=4)
    for k in range(6):
        a = 2 * pi * k / 6 + 0.4
        body.ico(V(math.cos(a) * 0.37, math.sin(a) * 0.37, 0.04), (0.05, 0.04, 0.015), GRIME, sub=1, j=0.008)

    # hair: thick wet strands welling up and drooping over the rim
    hair = Part('Tentacles', (0, 0, 0.05), body, jit=0.004)
    # many thin wet strands in locks: rise out of the slots, droop over the rim onto the floor
    for k in range(30):
        a = 2 * pi * k / 30 + 0.13 * math.sin(k * 2.3)
        if abs(math.sin(a) + 1) < 0.25 and abs(math.cos(a)) < 0.5:
            continue          # leave the front open for the eye
        r0 = 0.05 + 0.2 * ((k * 7) % 9) / 8
        h = 0.1 + 0.16 * ((k * 5) % 7) / 6
        reach = 0.42 + 0.14 * ((k * 3) % 4) / 3
        out = V(math.cos(a), math.sin(a), 0)
        side = V(-math.sin(a), math.cos(a), 0)
        pts, rr = [], []
        n = 9
        for q in range(n):
            t = q / (n - 1)
            r = r0 + (reach - r0) * t
            z = 0.03 + h * math.sin(pi * min(1.0, t * 1.15)) ** 0.6
            wig = 0.03 * math.sin(t * 7.0 + k) * t
            pts.append(out * r + side * wig + V(0, 0, max(z, 0.012)))
            rr.append(0.017 * (1 - t) + 0.003)
        rr[-1] = 0.0
        hair.loft(pts, rr, HAIR if k % 3 else HAIR2, sides=4)
    # matted clumps over the grate
    for (p, r) in ((V(0.08, 0.1, 0.07), (0.13, 0.11, 0.06)), (V(-0.12, 0.04, 0.06), (0.1, 0.12, 0.05)),
                   (V(0.0, 0.16, 0.09), (0.09, 0.08, 0.07))):
        hair.ico(p, r, HAIR, sub=2, j=0.015)

    # one eye between the bars, half veiled by hair
    hd = Part('Head', (0, -0.1, 0.12), body, jit=0.0)
    hd.ico(V(0, -0.1, 0.13), (0.12, 0.09, 0.1), EYE, sub=2)
    hd.ico(V(0, -0.185, 0.14), (0.055, 0.015, 0.06), IRIS, sub=2)
    hd.ico(V(0, -0.198, 0.14), (0.014, 0.006, 0.042), HOLE, sub=1)
    # lids of wet hair half over the eye
    hd.loft([V(-0.14, -0.1, 0.24), V(-0.05, -0.19, 0.22), V(0.06, -0.2, 0.2), V(0.15, -0.1, 0.17)],
            [0.025, 0.022, 0.02, 0.0], HAIR, sides=5)
    for x in (-0.06, 0.02, 0.07):
        hd.loft([V(x, -0.19, 0.22), V(x + 0.01, -0.21, 0.15), V(x + 0.015, -0.205, 0.08)], [0.01, 0.008, 0.0], HAIR2,
                sides=4)


# ============================================================================
# Kitchen (策划案 17 §3, §6)
# ============================================================================
def _rotp(c, eul):
    """pfn for lathe(): rotate every ring point about c (author tilted parts without keeping vert lists)."""
    M = Euler(eul).to_matrix()
    c = Vector(c)
    return lambda i, k, t, p: c + M @ (p - c)


# ============================================================================
# 油壶 oilcan — a dented tin oiler on two wire legs, its long spout a neck with one eye
# ============================================================================
def m_oilcan():
    TIN = mat('TinSooty', '#1c1a1d', rough=0.45)
    TIN2 = mat('TinSootyDark', '#100e11', rough=0.5)
    BRASS = mat('BrassKitchen', '#6e5a2e', rough=0.45)
    LABEL = mat('LabelRustOchre', '#432a1d')
    OIL = mat('OilGloss', '#1f1205', rough=0.06)
    OIL2 = mat('OilAmber', '#6a3a0c', rough=0.05)
    EYE = mat('EyeOilAmber', '#ffb030', emit=4.5)
    INK = mat('InkBlack', '#121014')

    body = Part('Body', (0, 0, 0.1), None, jit=0.004)
    # classic pump oiler: squat drum, conical shoulder
    body.lathe([(0.085, 0.0), (0.085, 0.13), (0.1, 0.145), (0.2, 0.145), (0.215, 0.13), (0.29, 0.05),
                (0.31, 0.04)], TIN, sides=12, cap0=False)
    body.lathe([(0.082, 0.15), (0.105, 0.152)], BRASS, sides=12, cap0=False, cap1=False)   # base rim
    body.lathe([(0.13, 0.149), (0.17, 0.149)], LABEL, sides=12, cap0=False, cap1=False, j=0.002)  # faded label
    body.lathe([(0.215, 0.135), (0.225, 0.126)], TIN2, sides=12, cap0=False, cap1=False, j=0.002)
    # dents (one deep on the front-left, one on the back)
    body.dent(V(0.1, -0.11, 0.16), 0.08, 0.028, V(-0.7, 0.7, 0))
    body.dent(V(-0.08, 0.12, 0.2), 0.06, 0.018, V(0.6, -0.8, 0))
    # oil runs down the side from the shoulder
    for (a, L) in ((-70, 0.11), (-115, 0.07), (200, 0.09)):
        t = rad(a)
        d = V(math.cos(t), math.sin(t), 0)
        top = d * 0.12 + V(0, 0, 0.245)
        body.loft([top, d * 0.152 + V(0, 0, 0.2), d * 0.153 + V(0, 0, 0.2 - L)], [0.012, 0.01, 0.0], OIL, sides=4,
                  j=0.0)
        body.ico(d * 0.154 + V(0, 0, 0.2 - L + 0.012), 0.012, OIL2, sub=1, j=0.0)
    # thumb pump on the back + a loop handle
    body.bar(V(0, 0.02, 0.3), V(0, 0.11, 0.37), 0.012, BRASS, sides=4)
    body.ico(V(0, 0.12, 0.375), (0.025, 0.03, 0.012), BRASS, sub=1, j=0.0)
    body.torus(V(0, 0.15, 0.2), 0.065, 0.012, TIN2, axis='X', segs=10, sides=4, sa=0.8)

    sp = Part('Spout', (0, 0, 0.31), body, jit=0.002)
    neck = [V(0, 0, 0.29), V(0, -0.015, 0.37), V(0, -0.05, 0.44), V(0, -0.1, 0.49), V(0, -0.13, 0.5)]
    sp.loft(neck, [0.032, 0.022, 0.018, 0.017, 0.02], TIN, sides=7)
    sp.lathe([(0.3, 0.036), (0.33, 0.034)], BRASS, sides=8, cap0=False, cap1=False)   # collar
    sp.ico(V(0, -0.14, 0.505), (0.038, 0.042, 0.034), TIN, sub=1)          # little head on the spout
    sp.ico(V(0, -0.168, 0.522), (0.026, 0.012, 0.02), INK, sub=1, j=0.0)
    sp.ico(V(0, -0.177, 0.524), (0.017, 0.008, 0.014), EYE, sub=1, j=0.0)    # the one eye
    sp.bar(V(-0.024, -0.168, 0.545), V(0.024, -0.168, 0.54), 0.005, TIN2, sides=3, j=0.0)   # brow
    nz = [V(0, -0.16, 0.49), V(0, -0.21, 0.475), V(0, -0.25, 0.455)]
    sp.loft(nz, [0.012, 0.008, 0.006], BRASS, sides=5)

    drip = Part('Drip', (0, -0.252, 0.45), sp, jit=0.0)
    drip.loft([V(0, -0.252, 0.455), V(0, -0.254, 0.425), V(0, -0.255, 0.405)], [0.006, 0.004, 0.0], OIL, sides=4)
    drip.ico(V(0, -0.255, 0.4), (0.011, 0.011, 0.015), OIL2, sub=1)

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.065 * s, -0.01, 0.1)
        leg = Part(nm, Hp, body, jit=0.002)
        K = V(0.12 * s, -0.03, 0.06)
        F = V(0.11 * s, -0.05, 0.012)
        leg.loft([Hp, K, F], [0.016, 0.012, 0.011], INK, sides=5)
        leg.ico(F + V(0, -0.02, 0.0), (0.03, 0.045, 0.014), TIN2, sub=1, j=0.002)


# ============================================================================
# 水壶 kettle — a squat soot-black kettle; lid worn as a hat, spout a nose,
# the bottom still glowing from the burner
# ============================================================================
def m_kettle():
    SOOT = mat('KettleSoot', '#171416', rough=0.6)
    SOOT2 = mat('KettleSootDark', '#0d0b0c', rough=0.7)
    COPPER = mat('CopperDull', '#6a3f26', rough=0.45)
    GLOW = mat('BurnerGlow', '#ff6a1e', emit=4.0)
    STEAM = mat('SteamWhite', '#cfd7dd', alpha=0.3, rough=0.3)
    EYE = mat('EyeKettleOrange', '#ffa53c', emit=4.5)

    def r_at(z, prof):
        for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
            if z0 <= z <= z1:
                return lerp(r0, r1, (z - z0) / (z1 - z0))
        return prof[-1][1]
    prof = [(0.05, 0.17), (0.075, 0.205), (0.13, 0.228), (0.22, 0.218), (0.3, 0.175), (0.345, 0.125),
            (0.355, 0.11)]
    body = Part('Body', (0, 0, 0.2), None, jit=0.004)
    body.lathe(prof, SOOT, sides=14)
    body.lathe([(0.15, 0.231), (0.175, 0.229)], COPPER, sides=14, cap0=False, cap1=False, j=0.002)  # belly band
    body.lathe([(0.045, 0.165), (0.055, 0.18)], GLOW, sides=14, cap0=True, cap1=False, j=0.0)       # hot base
    # glowing heat seams creeping up from the base
    for k in range(10):
        a = rad(36 * k + 11)
        d = V(math.cos(a), math.sin(a), 0)
        tn = V(-math.sin(a), math.cos(a), 0)
        h = 0.05 + 0.03 * ((k * 7) % 3)
        pts = []
        for q, (z, w) in enumerate(((0.058, 0.0), (0.06 + h * 0.4, 0.012), (0.06 + h * 0.75, -0.008),
                                    (0.06 + h, 0.006))):
            pts.append(d * (r_at(z, prof) + 0.003) + tn * w + V(0, 0, z))
        body.loft(pts, [0.006, 0.005, 0.004, 0.0], GLOW, sides=3, j=0.0)
    # soot smudges
    for (a, z) in ((-60, 0.2), (150, 0.24), (40, 0.12)):
        t = rad(a)
        body.ico(V(math.cos(t) * 0.215, math.sin(t) * 0.215, z), (0.05, 0.05, 0.03), SOOT2, sub=1, j=0.005)
    # eyes peering out from under the lid brim
    for s in (1, -1):
        body.ico(V(0.062 * s, -0.162, 0.29), (0.034, 0.014, 0.02), SOOT2, sub=1, j=0.0)
        body.ico(V(0.062 * s, -0.171, 0.29), (0.023, 0.009, 0.013), EYE, sub=1, j=0.0)
    # back handle
    body.loft([V(0, 0.19, 0.3), V(0, 0.27, 0.31), V(0, 0.3, 0.22), V(0, 0.27, 0.13), V(0, 0.21, 0.11)],
              [0.018, 0.02, 0.02, 0.02, 0.018], SOOT2, sides=5)
    body.bar(V(0, 0.26, 0.29), V(0, 0.29, 0.2), 0.024, COPPER, sides=5)   # wrapped grip
    # back feet
    for s in (1, -1):
        body.ico(V(0.11 * s, 0.09, 0.03), (0.04, 0.045, 0.03), SOOT2, sub=1, j=0.003)

    nose = Part('Spout', (0, -0.19, 0.15), body, jit=0.003)
    sp = [V(0, -0.17, 0.13), V(0, -0.25, 0.17), V(0, -0.3, 0.24), V(0, -0.315, 0.29)]
    nose.loft(sp, [0.055, 0.035, 0.025, 0.022], SOOT, sides=7)
    nose.lathe([(0.285, 0.028), (0.3, 0.028)], COPPER, sides=7, center=(0, -0.315, 0), cap0=False, cap1=False)
    nose.disc(V(0, -0.315, 0.3005), V(0, 0, 1), 0.017, SOOT2, sides=7, j=0.0)

    steam = Part('Steam', (0, -0.315, 0.31), nose, jit=0.006)
    for (p, r) in ((V(-0.01, -0.325, 0.335), 0.018), (V(-0.04, -0.335, 0.39), 0.024), (V(-0.08, -0.33, 0.45), 0.028)):
        steam.ico(p, r, STEAM, sub=1)

    lid = Part('Lid', (0, 0, 0.355), body, jit=0.003)
    tilt = _rotp((0, 0, 0.355), (rad(-9), rad(6), 0))
    lid.lathe([(0.348, 0.19), (0.36, 0.2), (0.372, 0.13), (0.39, 0.115), (0.41, 0.07), (0.418, 0.03)], SOOT,
              sides=14, pfn=tilt)
    lid.lathe([(0.37, 0.135), (0.385, 0.122)], COPPER, sides=14, pfn=tilt, cap0=False, cap1=False, j=0.001)
    lid.lathe([(0.415, 0.022), (0.43, 0.035), (0.46, 0.04), (0.475, 0.02)], COPPER, sides=8, pfn=tilt)  # knob
    # a wisp leaking from under the lid
    lid.ico(V(0.16, 0.05, 0.4), 0.03, STEAM, sub=1)
    lid.ico(V(0.19, 0.06, 0.45), 0.022, STEAM, sub=1)

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.11 * s, -0.07, 0.06)
        leg = Part(nm, Hp, body, jit=0.003)
        leg.ico(V(0.11 * s, -0.09, 0.03), (0.042, 0.05, 0.03), SOOT2, sub=1)


# ============================================================================
# 风箱 bellows — fireplace bellows standing on its two handles, nozzle up like a beak,
# ember eyes glowing out of the leather folds
# ============================================================================
def m_bellows():
    WOOD = mat('BellowsWood', '#3b2618')
    WOOD2 = mat('BellowsWoodDark', '#26180f')
    LEATHER = mat('LeatherBlack', '#1d1715', rough=0.7)
    LEATHER2 = mat('LeatherFold', '#2e231d', rough=0.7)
    BRASS = mat('BrassKitchen', '#6e5a2e', rough=0.45)
    EYE = mat('EyeEmberOrange', '#ff7a24', emit=5.0)
    EMBER = mat('EmberSpark', '#ffa040', emit=6.0)
    SOOT = mat('SootInk', '#0e0c0d')

    ZC, R = 0.32, 0.13
    ZTOP = ZC + R * 1.7
    ZBOT = ZC - R

    def egg(th, f=1.0):
        c = math.cos(th)
        y = R * math.sin(th) * (1 - 0.5 * max(0.0, c) ** 1.4)
        z = R * c * (1 + 0.7 * max(0.0, c))
        return y * f, ZC + z * f

    def hw(z):
        return 0.025 + 0.12 * max(0.0, min(1.0, (ZTOP - z) / (ZTOP - ZBOT)))
    N = 18
    ths = [2 * pi * k / N for k in range(N)]

    # leather accordion between the boards
    body = Part('Body', (0, 0, ZC), None, jit=0.003)
    rings = []
    us = [-1.0, -0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75, 1.0]
    for i, u in enumerate(us):
        f = 0.93 if i % 2 == 0 else 0.8
        ring = []
        for th in ths:
            y, z = egg(th, f)
            ring.append(V(u * hw(z) * 0.98, y, z))
        rings.append(ring)
    body.rings(rings, LEATHER, fm=lambda i, k: LEATHER if i % 2 else LEATHER2)
    # ember eyes in the front folds, a stitched slit between them
    for s in (1, -1):
        body.ico(V(0.04 * s, -0.124, 0.35), (0.022, 0.012, 0.016), SOOT, sub=1, j=0.0)
        body.ico(V(0.04 * s, -0.131, 0.352), (0.015, 0.008, 0.011), EYE, sub=1, j=0.0)
    for k in range(4):
        x = -0.03 + 0.02 * k
        body.bar(V(x, -0.123, 0.3), V(x + 0.008, -0.125, 0.285), 0.003, BRASS, sides=3, j=0.0)
    # soot round the valve at the back
    body.ico(V(0, 0.12, 0.3), (0.05, 0.02, 0.05), SOOT, sub=1, j=0.004)

    # boards + turned handles = legs, hinged at the nozzle end
    k_spl = 0.12 / (ZTOP - ZBOT)
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        leg = Part(nm, (0.03 * s, 0, ZTOP - 0.04), None, jit=0.003)
        board = []
        for t_off in (0.0, 0.024):
            ring = []
            for th in ths:
                y, z = egg(th, 1.08)
                ring.append(V(s * (hw(z) + t_off), y, z))
            board.append(ring)
        leg.rings(board, WOOD, cap0=True, cap1=True)
        # brass studs round the rim, a brass plate in the middle
        nrm = V(s, 0, k_spl).normalized()
        for k, th in enumerate(ths):
            if k % 2:
                continue
            y, z = egg(th, 0.98)
            leg.ico(V(s * (hw(z) + 0.026), y, z), 0.009, BRASS, sub=1, j=0.0)
        zp = ZC + 0.03
        leg.disc(V(s * (hw(zp) + 0.026), 0, zp), nrm, (0.045, 0.06), WOOD2, sides=8, j=0.0)
        leg.disc(V(s * (hw(zp) + 0.029), 0, zp + 0.01), nrm, 0.022, BRASS, sides=6, j=0.0)
        # turned handle down to the floor
        b0 = V(s * (hw(ZBOT) + 0.012), 0.0, ZBOT - 0.02)
        g = [b0, b0 + V(0.01 * s, 0, -0.04), b0 + V(0.015 * s, 0, -0.08), b0 + V(0.02 * s, 0, -0.12),
             V(s * (hw(ZBOT) + 0.035), 0.0, 0.03)]
        leg.loft(g, [0.03, 0.02, 0.026, 0.019, 0.024], WOOD, sides=6)
        leg.ico(V(s * (hw(ZBOT) + 0.036), -0.005, 0.022), (0.03, 0.034, 0.022), WOOD2, sub=1, j=0.002)
        leg.lathe([(ZBOT - 0.035, 0.026), (ZBOT - 0.02, 0.026)], BRASS, sides=6,
                  center=(s * (hw(ZBOT) + 0.017), 0, 0), cap0=False, cap1=False)

    # brass nozzle pointing up and forward, an ember at its tip
    noz = Part('Nozzle', (0, 0, ZTOP - 0.02), None, jit=0.002)
    tip = V(0, -0.11, ZTOP + 0.1)
    noz.loft([V(0, 0.0, ZTOP - 0.04), V(0, -0.02, ZTOP + 0.01), V(0, -0.06, ZTOP + 0.06), tip],
             [0.034, 0.026, 0.016, 0.01], BRASS, sides=6)
    noz.torus(V(0, -0.012, ZTOP), 0.032, 0.008, WOOD2, segs=8, sides=4)
    noz.ico(tip + V(0, -0.012, 0.006), 0.014, EMBER, sub=1, j=0.0)
    for d in (V(0.03, -0.05, 0.04), V(-0.025, -0.06, 0.05), V(0.0, -0.08, 0.02)):
        noz.cone(tip, tip + d, 0.004, EMBER, sides=3, j=0.0)


# ============================================================================
# 灶台上的老妈子 cook — kitchen boss: a tall hunched faceless old cook, apron and headscarf,
# very long thin arms with a ladle and a little pot of oil, embers smouldering through the apron hem
# ============================================================================
def m_cook():
    DRESS = mat('DressInk', '#151216')
    DRESS2 = mat('DressPatch', '#211b20')
    APRON = mat('ApronGrease', '#48423a', rough=0.9)
    APRON2 = mat('ApronStain', '#2e2a24', rough=0.95)
    SCARF = mat('ScarfRust', '#3f211b', rough=0.95)
    SCARF2 = mat('ScarfRustDark', '#2b1610', rough=0.95)
    VOID = mat('FaceVoid', '#050405')
    SKIN = mat('GreyHand', '#4a4448')
    HAIR = mat('GreyHair', '#5e5853')
    IRON = mat('IronPot', '#2a2624', rough=0.5)
    IRON2 = mat('IronLadle', '#3e3732', rough=0.4)
    OIL = mat('OilGloss', '#1f1205', rough=0.06)
    OIL2 = mat('OilAmber', '#6a3a0c', rough=0.05)
    EMBER = mat('EmberHem', '#ff6a1a', emit=5.0)
    EYE = mat('EyeCoalRed', '#ff3418', emit=5.5)

    def hem(i, k, t, p):
        if i == 0:
            return p + V(0, 0, [0.03, -0.01, 0.02, 0.0, 0.04, -0.005, 0.01, 0.035, -0.01, 0.02, 0.0, 0.03,
                                -0.005, 0.015][k % 14])
        return p
    body = Part('Body', (0, 0, 0.6), None, jit=0.008)
    # long skirt into a hunched torso leaning forward
    prof = [(0.0, 0.27, 0.25, 0.0), (0.2, 0.25, 0.23, 0.0), (0.45, 0.2, 0.18, -0.01), (0.7, 0.15, 0.13, -0.02),
            (0.82, 0.16, 0.13, -0.03), (0.97, 0.18, 0.15, -0.07), (1.08, 0.17, 0.145, -0.15),
            (1.16, 0.13, 0.11, -0.24), (1.21, 0.07, 0.06, -0.29)]
    body.lathe(prof, DRESS, sides=14, pfn=hem, cap0=False, fm=lambda i, k: DRESS2 if (i == 1 and k % 5 == 2) else DRESS)
    body.dent(V(0, 0.08, 1.06), 0.22, 0.08, V(0, 0.8, 0.6))   # the hump
    # embers glowing under the hem
    body.lathe([(0.005, 0.24, 0.22), (0.03, 0.2, 0.19)], EMBER, sides=14, cap0=True, cap1=False, j=0.0)
    # pointed shoes poking out at the front
    for s in (1, -1):
        body.loft([V(0.07 * s, -0.17, 0.03), V(0.08 * s, -0.27, 0.025), V(0.085 * s, -0.33, 0.012)],
                  [(0.035, 0.03), (0.025, 0.02), 0.0], VOID, sides=5, j=0.002)

    # apron: a curved panel over the front of the skirt, burnt through at the hem
    ap = Part('Apron', (0, -0.16, 0.72), body, jit=0.004)

    def r_skirt(z):
        for a, b in zip(prof, prof[1:]):
            if a[0] <= z <= b[0]:
                u = (z - a[0]) / (b[0] - a[0])
                return lerp(a[1], b[1], u), lerp(a[2], b[2], u), lerp(a[3], b[3], u)
        return prof[-1][1:4]
    rings = []
    zs = [0.72, 0.6, 0.45, 0.3, 0.16]
    for i, z in enumerate(zs):
        rx, ry, yo = r_skirt(z)
        ring = []
        for k in range(8):
            a = rad(-155 + 130 * k / 7)
            dz = (0.02 * math.sin(k * 2.1) - 0.02) if i == len(zs) - 1 else 0.0
            ring.append(V(math.cos(a) * (rx + 0.015), math.sin(a) * (ry + 0.015) + yo, z + dz))
        rings.append(ring)
    ap.rings(rings, APRON, closed=False, fm=lambda i, k: APRON2 if (i, k) in ((2, 2), (3, 5), (1, 4)) else APRON)
    # bib up the chest
    rings = []
    for z, w in ((0.72, 1.0), (0.86, 0.9), (0.98, 0.8)):
        rx, ry, yo = r_skirt(z)
        ring = []
        for k in range(5):
            a = rad(-90 - 40 * w + 80 * w * k / 4)
            ring.append(V(math.cos(a) * (rx + 0.015), math.sin(a) * (ry + 0.015) + yo, z))
        rings.append(ring)
    ap.rings(rings, APRON, closed=False)
    # waist tie and neck strap
    ap.lathe([(0.7, 0.158, 0.138, -0.02), (0.74, 0.157, 0.137, -0.02)], APRON2, sides=14, cap0=False, cap1=False)
    for s in (1, -1):
        ap.loft([V(0.07 * s, -0.2, 0.98), V(0.07 * s, -0.25, 1.1), V(0.035 * s, -0.3, 1.18)], [0.011] * 3, APRON2,
                sides=3, j=0.0)
    for s in (1, -1):
        ap.ico(V(0.035 * s, 0.155, 0.72), (0.04, 0.018, 0.025), APRON2, sub=1, j=0.004)
        ap.loft([V(0.01 * s, 0.155, 0.71), V(0.03 * s, 0.165, 0.6), V(0.045 * s, 0.17, 0.5)], [(0.022, 0.006),
                (0.02, 0.006), 0.0], APRON2, sides=4, j=0.004)
    # burnt holes along the hem with embers showing through
    for k, (a, z) in enumerate(((-140, 0.18), (-118, 0.24), (-100, 0.17), (-78, 0.21), (-58, 0.17), (-40, 0.26),
                                (-95, 0.3))):
        t = rad(a)
        rx, ry, yo = r_skirt(z)
        p = V(math.cos(t) * (rx + 0.022), math.sin(t) * (ry + 0.022) + yo, z)
        n = V(math.cos(t), math.sin(t), 0)
        ap.ico(p, (0.032, 0.032, 0.026), VOID, sub=1, j=0.004)
        ap.ico(p + n * 0.022, (0.017, 0.017, 0.014), EMBER, sub=1, j=0.002)

    # head: a void under the headscarf, two coal-red pinpricks
    hd = Part('Head', (0, -0.3, 1.2), body, jit=0.006)
    hd.loft([V(0, -0.27, 1.17), V(0, -0.33, 1.22), V(0, -0.37, 1.25)], [0.05, 0.045, 0.045], DRESS, sides=6)
    HC = V(0, -0.4, 1.27)
    hd.ico(HC, (0.1, 0.105, 0.11), SCARF, sub=2)
    hd.ico(HC + V(0, -0.075, -0.025), (0.062, 0.05, 0.078), VOID, sub=1, j=0.002)
    for s in (1, -1):
        hd.ico(HC + V(0.024 * s, -0.118, -0.012), (0.009, 0.005, 0.007), EYE, sub=1, j=0.0)
    # scarf hood edge round the face, side flaps tied in a knot under the chin, two short tails
    hd.lathe([(HC.z + 0.06, 0.085, 0.09), (HC.z + 0.075, 0.09, 0.095), (HC.z + 0.09, 0.07, 0.075)], SCARF2,
             sides=10, pfn=_rotp((0, HC.y, HC.z + 0.075), (rad(-35), 0, 0)), center=(0, HC.y, 0), cap0=False,
             cap1=False)
    for s in (1, -1):
        hd.loft([HC + V(0.075 * s, -0.06, 0.02), HC + V(0.07 * s, -0.08, -0.06), HC + V(0.03 * s, -0.1, -0.12)],
                [(0.022, 0.03), (0.02, 0.026), (0.018, 0.02)], SCARF, sides=5, j=0.003)
    K = HC + V(0, -0.1, -0.13)
    hd.ico(K, (0.032, 0.026, 0.026), SCARF2, sub=1, j=0.004)
    for s in (1, -1):
        hd.loft([K, K + V(0.03 * s, -0.02, -0.05), K + V(0.04 * s, -0.01, -0.11)], [(0.022, 0.006), (0.024, 0.006),
                0.0], SCARF, sides=4, j=0.004)
    # a few grey hairs escaping at the temples
    for s in (1, -1):
        b = HC + V(0.07 * s, -0.08, 0.03)
        hd.loft([b, b + V(0.025 * s, -0.015, -0.035), b + V(0.035 * s, -0.01, -0.06)], [0.006, 0.004, 0.0], HAIR,
                sides=3, j=0.0)

    arms = {}
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.15 * s, -0.17, 1.1)
        arm = Part(nm, S, body, jit=0.004)
        arms[nm] = arm
        E = V(0.26 * s, -0.25, 0.82)
        W = V(0.28 * s, -0.35, 0.54)
        arm.loft([S + V(-0.03 * s, 0.01, 0.02), S, E, W.lerp(E, 0.3)], [0.05, 0.045, 0.035, 0.032], DRESS, sides=6,
                 cap1=False)
        arm.loft([W.lerp(E, 0.35), W], [0.024, 0.021], SKIN, sides=5, j=0.002)
        arm.ico(W + V(0, -0.005, -0.03), (0.026, 0.03, 0.038), SKIN, sub=1, j=0.002)
        # long knuckled fingers curled round the handle
        for f in range(4):
            b = W + V(0.0, -0.012 * (f - 1.5), -0.05)
            arm.loft([b, b + V(-0.03 * s, -0.008 * (f - 1.5), -0.03), b + V(-0.04 * s, -0.01 * (f - 1.5), 0.0)],
                     [0.008, 0.006, 0.004], SKIN, sides=4, j=0.0)

    # right hand: an iron ladle, bowl down, dripping oil
    WR = V(-0.28, -0.35, 0.54)
    ld = Part('Ladle', WR + V(0, 0, -0.05), arms['ArmR'], jit=0.002)
    top = WR + V(0.01, 0.02, 0.12)
    bowl = WR + V(-0.02, -0.06, -0.3)
    ld.loft([top, WR + V(0, 0, -0.05), bowl + V(0, 0, 0.06)], [0.01, 0.01, 0.009], IRON2, sides=4)
    ld.torus(top + V(0, 0.0, 0.025), 0.022, 0.006, IRON2, axis='X', segs=8, sides=3)
    ld.lathe([(bowl.z + 0.05, 0.07), (bowl.z + 0.02, 0.068), (bowl.z - 0.01, 0.05), (bowl.z - 0.025, 0.02)],
             IRON2, sides=10, center=(bowl.x, bowl.y, 0), cap0=False)
    ld.disc(bowl + V(0, 0, 0.04), V(0, 0, 1), 0.064, OIL, sides=10, j=0.0)
    ld.loft([bowl + V(0.05, -0.04, 0.045), bowl + V(0.058, -0.046, 0.0), bowl + V(0.06, -0.048, -0.05)],
            [0.008, 0.006, 0.0], OIL, sides=4, j=0.0)
    ld.ico(bowl + V(0.06, -0.048, -0.06), (0.011, 0.011, 0.015), OIL2, sub=1, j=0.0)

    # left hand: a small iron pot hanging from its bail, oil glinting inside
    WL = V(0.28, -0.35, 0.54)
    pt = Part('Pot', WL + V(0, 0, -0.05), arms['ArmL'], jit=0.003)
    PC = WL + V(0.0, -0.01, -0.24)
    pt.lathe([(PC.z - 0.07, 0.07), (PC.z - 0.08, 0.06), (PC.z - 0.065, 0.085), (PC.z + 0.02, 0.095),
              (PC.z + 0.05, 0.09), (PC.z + 0.06, 0.098), (PC.z + 0.065, 0.098), (PC.z + 0.06, 0.085)],
             IRON, sides=12, center=(PC.x, PC.y, 0), cap1=False)
    pt.disc(PC + V(0, 0, 0.045), V(0, 0, 1), 0.086, OIL, sides=12, j=0.0)
    pt.ico(PC + V(0.03, -0.02, 0.048), (0.025, 0.02, 0.004), OIL2, sub=1, j=0.0)
    pt.ico(PC + V(0.0, 0.0, -0.085), (0.06, 0.06, 0.012), EMBER, sub=1, j=0.0)     # still hot underneath
    pt.loft([PC + V(0.098, 0, 0.055), WL + V(0.03, 0, -0.03), WL + V(0, 0, -0.06), WL + V(-0.03, 0, -0.03),
             PC + V(-0.098, 0, 0.055)], [0.006] * 5, IRON2, sides=3, j=0.0)


FOES = {'puffball': m_puffball, 'windup': m_windup, 'moldbear': m_moldbear,
        'bubbler': m_bubbler, 'sparker': m_sparker, 'soapbug': m_soapbug,
        'bedbeast': m_bedbeast, 'drainer': m_drainer,
        'oilcan': m_oilcan, 'kettle': m_kettle, 'bellows': m_bellows, 'cook': m_cook}
FOE_PARTS = {
    'puffball': ['Body', 'Stem', 'Seeds'],
    'windup': ['Body', 'Key', 'Head', 'Hat', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'moldbear': ['Body', 'Head', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'bubbler': ['Body', 'Core', 'Orbit'],
    'sparker': ['Body', 'Head', 'Spark'] + ['Leg_%d' % i for i in range(1, 7)],
    'soapbug': ['Body', 'Shell', 'Head', 'EyeL', 'EyeR'],
    'bedbeast': ['Body', 'Head', 'ArmL', 'ArmR'],
    'drainer': ['Body', 'Tentacles', 'Head'],
    'oilcan': ['Body', 'Spout', 'Drip', 'LegL', 'LegR'],
    'kettle': ['Body', 'Spout', 'Steam', 'Lid', 'LegL', 'LegR'],
    'bellows': ['Body', 'LegL', 'LegR', 'Nozzle'],
    'cook': ['Body', 'Apron', 'Head', 'ArmL', 'ArmR', 'Ladle', 'Pot'],
}
MODELS.update(FOES)
REQUIRED.update(FOE_PARTS)
