# -*- coding: utf-8 -*-
"""Room enemies for the nursery, the bathroom, the kitchen and the backyard (策划案 15 §4, 17).

Same conventions as rig_base.py: metres, 1 tile = 1 m, origin = feet centre on the ground,
front = Blender -Y (Godot +Z), rigid parts parented under a root empty named like the model.
Palette follows the existing foes: ink-black bodies, one dull room accent, small emissive eyes.

Build:  python build_foes.py [names...]   (bpy 5.2, see build_foes.py)
"""
import math
from mathutils import Vector, Euler
from rig_base import Part, mat, V, rad, lerp, interp, poly_at, pi, MODELS, REQUIRED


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


# ============================================================================
# Backyard (后院, grass element) — shared helpers
# ============================================================================
def _leaf(part, base, tip, side, w, m, fold=0.25, j=0.0, curl=0.0):
    """A flat low-poly leaf: diamond outline, raised midrib (fold), optional tip curl along the normal."""
    base, tip = Vector(base), Vector(tip)
    ax = tip - base
    axn = ax.normalized()
    s = Vector(side)
    s = (s - axn * s.dot(axn)).normalized()
    n = axn.cross(s).normalized()
    tip = tip + n * curl
    L1 = base + ax * 0.3 + s * w * 0.9
    L2 = base + ax * 0.66 + s * w * 0.75 + n * curl * 0.3
    R1 = base + ax * 0.3 - s * w * 0.9
    R2 = base + ax * 0.66 - s * w * 0.75 + n * curl * 0.3
    M1 = base + ax * 0.3 + n * w * fold
    M2 = base + ax * 0.66 + n * w * fold * 0.7 + n * curl * 0.3
    vs = [part._newv(c, j) for c in (base, L1, L2, tip, R2, R1, M1, M2)]
    b, l1, l2, t, r2, r1, m1, m2 = vs
    idx = part.mi(m)
    for f in ((b, l1, m1), (l1, l2, m2, m1), (l2, t, m2), (b, m1, r1), (m1, m2, r2, r1), (m2, t, r2)):
        try:
            part.bm.faces.new(f).material_index = idx
        except ValueError:
            pass


def _thorns(part, pts, ts, L, r, m, rfun=lambda t: 0.0, spin=2.4, rake=0.45):
    """Small 3-sided cones sticking out of a polyline (a vine), spiralling round it."""
    from mathutils import Matrix
    for i, t in enumerate(ts):
        p, tg = poly_at(pts, t)
        ref = V(0, 0, 1) if abs(tg.z) < 0.9 else V(1, 0, 0)
        d = Matrix.Rotation(i * spin, 3, tg) @ tg.cross(ref).normalized()
        b = p + d * rfun(t) * 0.85
        part.cone(b, b + d * L + tg * L * rake, r, m, sides=3, j=0.0)


def _basis(n):
    """Two unit vectors perpendicular to n (u roughly horizontal, v roughly up)."""
    n = Vector(n).normalized()
    u = n.cross(V(0, 0, 1))
    if u.length < 1e-4:
        u = V(1, 0, 0)
    u.normalize()
    v = u.cross(n).normalized()
    if v.z < 0:
        u, v = -u, -v
    return u, v


# ============================================================================
# 藤蔓 vine — a knot of thorny vines standing up like a small hunched creature,
# one long whip-vine arm for grabbing and pulling
# ============================================================================
def m_vine():
    VINE = mat('VineInk', '#151c12')
    VINE2 = mat('VineDark', '#232d1b')
    LEAF = mat('LeafDullGreen', '#4a5b2a', rough=0.8)
    LEAF2 = mat('LeafShadowGreen', '#334020', rough=0.8)
    THORN = mat('ThornBone', '#6e5c40', rough=0.6)
    INK = mat('InkBlack', '#121014')
    EYE = mat('EyeSapGreen', '#d6f25a', emit=5.0)

    body = Part('Body', (0, 0, 0.22), None, jit=0.004)
    body.ico(V(0, 0.01, 0.27), (0.15, 0.14, 0.2), VINE, sub=1, j=0.01)       # dark core the vines wrap
    # strands spiral up from the floor and knot together at the hunched shoulders
    strands = []
    N = 7
    for k in range(N):
        a0 = 2 * pi * k / N + 0.3
        pts = []
        for q in range(6):
            u = q / 5
            a = a0 + u * 1.7
            r = lerp(0.24, 0.12, u ** 0.8)
            pts.append(V(math.cos(a) * r, math.sin(a) * r * 0.9 - 0.13 * u * u, 0.01 + 0.44 * u + 0.03 * math.sin(k + u * 3)))
        rr = [0.032, 0.03, 0.028, 0.026, 0.022, 0.015]
        body.loft(pts, rr, VINE2 if k % 2 else VINE, sides=5, j=0.004)
        strands.append(pts)
        _thorns(body, pts, (0.3, 0.55, 0.8), 0.04, 0.008, THORN, rfun=lambda t: 0.028, spin=2.1 + k)
    # root-tendrils splayed on the floor (it creeps on these)
    for k in range(6):
        a = 2 * pi * k / 6 + 0.75
        d = V(math.cos(a), math.sin(a), 0)
        body.loft([d * 0.18 + V(0, 0, 0.05), d * 0.28 + V(0, 0, 0.02), d * 0.36 + V(0.02, 0, 0.0)],
                  [0.025, 0.016, 0.0], VINE, sides=4, j=0.003)
    # left "knuckle": a short vine propping it up like a hunched ape
    kn = [V(0.12, -0.06, 0.38), V(0.22, -0.13, 0.32), V(0.25, -0.2, 0.16), V(0.23, -0.22, 0.02)]
    body.loft(kn, [0.04, 0.034, 0.03, 0.026], VINE2, sides=5)
    body.ico(V(0.23, -0.23, 0.025), (0.04, 0.045, 0.025), VINE, sub=1, j=0.004)
    _thorns(body, kn, (0.3, 0.6), 0.05, 0.009, THORN, rfun=lambda t: 0.034)
    # leaves sprouting off the strands
    for k, (t, side) in enumerate(((0.45, 1), (0.7, -1), (0.35, -1), (0.8, 1), (0.55, 1), (0.6, -1))):
        pts = strands[(k * 3) % N]
        p, tg = poly_at(pts, t)
        out = V(p.x, p.y, 0).normalized()
        tip = p + out * 0.13 + V(0, 0, 0.06 if k % 2 else -0.02)
        _leaf(body, p + out * 0.02, tip, tg.cross(out) * side, 0.04, LEAF if k % 2 else LEAF2, fold=0.3, curl=-0.02)

    # head: a tight knot at the front of the hump, leaf hood, two sap-green eyes
    HC = V(0, -0.17, 0.5)
    hd = Part('Head', HC + V(0, 0.05, -0.02), body, jit=0.004)
    hd.ico(HC, (0.085, 0.075, 0.07), VINE, sub=1)
    for s in (1, -1):
        hd.loft([HC + V(0.07 * s, 0.03, -0.03), HC + V(0.06 * s, -0.04, 0.04), HC + V(0.0, -0.06, 0.07)],
                [0.02, 0.018, 0.012], VINE2, sides=4)                         # vine brows crossing
        hd.ico(HC + V(0.034 * s, -0.062, 0.0), (0.028, 0.014, 0.022), INK, sub=1, j=0.0)
        hd.ico(HC + V(0.034 * s, -0.071, 0.002), (0.02, 0.009, 0.015), EYE, sub=1, j=0.0)
    for k in range(4):                                                          # thorn teeth under the eyes
        x = -0.03 + 0.02 * k
        hd.cone(HC + V(x, -0.06, -0.035), HC + V(x * 1.2, -0.075, -0.07), 0.007, THORN, sides=3, j=0.0)
    _leaf(hd, HC + V(0, 0.02, 0.06), HC + V(0.02, -0.1, 0.13), V(1, 0, 0), 0.06, LEAF, fold=0.35, curl=0.03)
    _leaf(hd, HC + V(0.03, 0.03, 0.05), HC + V(0.12, -0.02, 0.1), V(0, -1, 0.3), 0.04, LEAF2, fold=0.3)
    _leaf(hd, HC + V(-0.03, 0.03, 0.05), HC + V(-0.12, 0.0, 0.11), V(0, 1, 0.3), 0.04, LEAF2, fold=0.3)

    # whip: one long thorny vine arm off the right shoulder, ending in a curled hook
    S = V(-0.13, -0.06, 0.43)
    wp = Part('Whip', S, body, jit=0.003)
    path = [S + V(0.03, 0.01, 0.0), S, V(-0.27, -0.12, 0.5), V(-0.36, -0.26, 0.47), V(-0.38, -0.4, 0.37),
            V(-0.32, -0.5, 0.26), V(-0.22, -0.52, 0.22), V(-0.17, -0.47, 0.26), V(-0.19, -0.43, 0.31)]
    rr = [0.045, 0.042, 0.034, 0.028, 0.023, 0.018, 0.013, 0.009, 0.0]
    wp.loft(path, rr, VINE2, sides=5)
    wp.loft([S + V(0.0, 0.02, 0.0), V(-0.24, -0.08, 0.47), V(-0.31, -0.2, 0.47)], [0.02, 0.016, 0.0], VINE,
            sides=4, j=0.002)                                                  # a second strand twisted round it
    _thorns(wp, path, [0.12 + 0.075 * i for i in range(11)], 0.045, 0.008, THORN,
            rfun=lambda t: lerp(0.04, 0.01, t), spin=2.4, rake=0.6)
    for (t, sd) in ((0.25, 1), (0.48, -1)):
        p, tg = poly_at(path, t)
        _leaf(wp, p, p + V(0, 0, 0.09) + tg * 0.05, tg.cross(V(0, 0, 1)) * sd, 0.035, LEAF, fold=0.3)


# ============================================================================
# 捕蝇草 flytrap — a venus-flytrap head on a thick stalk, potted in a cracked clay pot;
# two lobed jaws with tooth-like cilia, sickly pink-red inside
# ============================================================================
def m_flytrap():
    POT = mat('PotClayDark', '#33201a', rough=0.9)
    POT2 = mat('PotClayShadow', '#22140f', rough=0.95)
    SOIL = mat('SoilBlack', '#16110e', rough=1.0)
    STALK = mat('StalkInkGreen', '#1c2716')
    GREEN = mat('TrapDullGreen', '#3b4b23', rough=0.75)
    GREEN2 = mat('TrapDarkGreen', '#2c3a1c', rough=0.75)
    INSIDE = mat('TrapInsideSickly', '#86283a', emit=0.3, rough=0.5)
    TEETH = mat('CiliaBone', '#b0a27c', rough=0.6)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeSapGreen', '#d6f25a', emit=5.0)

    body = Part('Body', (0, 0, 0.12), None, jit=0.003)
    prof = [(0.0, 0.12), (0.02, 0.13), (0.2, 0.17), (0.215, 0.19), (0.26, 0.19), (0.265, 0.17)]
    body.lathe(prof, POT, sides=10, cap0=True, cap1=False,
               fm=lambda i, k: POT2 if (i == 1 and k in (2, 3)) else POT)
    body.dent(V(0.15, -0.09, 0.24), 0.08, 0.03, V(-1, 0.6, -0.3))             # chipped rim
    body.disc(V(0, 0, 0.245), V(0, 0, 1), 0.168, SOIL, sides=10, j=0.004)
    body.ico(V(0.04, 0.05, 0.25), (0.07, 0.06, 0.025), SOIL, sub=1, j=0.006)
    # cracks running down the pot
    for (a, z0, L) in ((-60, 0.25, 0.17), (150, 0.24, 0.12), (40, 0.25, 0.09)):
        t = rad(a)
        pts = []
        for q in range(4):
            u = q / 3
            z = z0 - L * u
            r = lerp(0.12, 0.17, z / 0.2) + 0.006 if z < 0.2 else 0.193
            tt = t + 0.12 * math.sin(q * 2.3)
            pts.append(V(math.cos(tt) * r, math.sin(tt) * r, z))
        body.loft(pts, [0.009, 0.007, 0.005, 0.0], VOID, sides=3, j=0.0)
    # a missing shard at the base with roots poking out
    body.ico(V(-0.12, 0.08, 0.06), (0.05, 0.045, 0.04), SOIL, sub=1, j=0.004)
    for d in (V(-0.2, 0.1, 0.0), V(-0.17, 0.17, 0.02)):
        body.loft([V(-0.12, 0.08, 0.06), V(-0.12, 0.08, 0.06).lerp(d, 0.5) + V(0, 0, 0.02), d], [0.012, 0.008, 0.0],
                  STALK, sides=3, j=0.002)
    # little baby traps drooping over the rim
    for k, a in enumerate((40, 140, 215, 320)):
        t = rad(a)
        d = V(math.cos(t), math.sin(t), 0)
        b = d * 0.06 + V(0, 0, 0.25)
        e = d * 0.24 + V(0, 0, 0.27 + 0.02 * (k % 2))
        body.loft([b, b.lerp(e, 0.5) + V(0, 0, 0.04), e], [0.012, 0.01, 0.008], GREEN2, sides=4, j=0.002)
        c = e + d * 0.035
        body.ico(c + V(0, 0, 0.012), (0.032, 0.03, 0.014), GREEN, sub=1, j=0.002)
        body.ico(c - V(0, 0, 0.008), (0.032, 0.03, 0.012), INSIDE, sub=1, j=0.002)

    st = Part('Stem', (0, 0, 0.25), body, jit=0.003)
    spine = [V(0, 0.01, 0.24), V(0.02, 0.03, 0.38), V(0.0, 0.0, 0.5), V(0, -0.05, 0.58), V(0, -0.06, 0.61)]
    st.loft(spine, [0.055, 0.045, 0.042, 0.045, 0.05], STALK, sides=6)
    for (t, s) in ((0.35, 1), (0.55, -1)):
        p, tg = poly_at(spine, t)
        _leaf(st, p, p + V(0.14 * s, 0.02, 0.06), V(0, -1, 0), 0.035, GREEN2, fold=0.3, curl=-0.02)

    H = V(0, -0.06, 0.63)                                                       # jaw hinge
    hd = Part('Head', H, st, jit=0.003)
    hd.ico(H + V(0, 0.02, 0.0), (0.07, 0.06, 0.06), STALK, sub=1)
    hd.lathe([(H.z - 0.012, 0.055, 0.05), (H.z + 0.012, 0.055, 0.05)], GREEN2, sides=8, center=(0, H.y + 0.02, 0),
             cap0=False, cap1=False)

    def lobe(part, sign, ang, Lg=0.3, W=0.135, Hh=0.08):
        from mathutils import Matrix
        M = Matrix.Rotation(rad(ang), 3, 'X')
        P = lambda q: H + M @ (q - H)
        rings = [[P(H + V(0, 0.01, 0))]]
        us = [0.08, 0.22, 0.4, 0.58, 0.75, 0.9]
        ths = [pi * i / 6 for i in range(7)]
        for u in us:
            w = W * math.sin(pi * (0.08 + 0.92 * u)) ** 0.6
            h = Hh * math.sin(pi * (0.08 + 0.92 * u)) ** 0.8
            y = H.y - Lg * u
            outer = [V(math.cos(th) * w, y, H.z + sign * math.sin(th) * h) for th in ths]
            inner = [V(math.cos(th) * (w - 0.014), y, H.z + sign * (math.sin(th) * (h - 0.016) + 0.004))
                     for th in reversed(ths)]
            rings.append([P(q) for q in outer + inner])
        rings.append([P(V(0, H.y - Lg * 0.99, H.z + sign * 0.006))])
        part.rings(rings, GREEN, closed=True, fm=lambda i, k: INSIDE if 7 <= k < 13 else (GREEN2 if k in (0, 5, 6) else GREEN))
        # cilia teeth along the rim, raking outward and toward the bite
        for u in (0.15, 0.3, 0.45, 0.6, 0.75, 0.88):
            w = W * math.sin(pi * (0.08 + 0.92 * u)) ** 0.6
            y = H.y - Lg * u
            for sx in (1, -1):
                b = V(sx * w, y, H.z)
                tip = b + V(sx * 0.04, -0.012, sign * 0.055)
                part.cone(P(b), P(tip), 0.009, TEETH, sides=3, j=0.0)
        # three trigger hairs inside
        for u in (0.3, 0.5, 0.7):
            b = V(0.02 * math.sin(u * 9), H.y - Lg * u, H.z + sign * 0.02)
            part.cone(P(b), P(b + V(0, 0, -sign * 0.03)), 0.004, TEETH, sides=3, j=0.0)
        return P

    ju = Part('JawU', H, hd, jit=0.002)
    P = lobe(ju, 1, -24)
    for s in (1, -1):                                                           # small eyes on the upper lobe
        c = P(V(0.05 * s, H.y - 0.1, H.z + 0.07))
        ju.ico(c, (0.022, 0.02, 0.016), VOID, sub=1, j=0.0)
        ju.ico(c + V(0, -0.01, 0.006), (0.017, 0.015, 0.013), EYE, sub=1, j=0.0)
    jl = Part('JawL', H, hd, jit=0.002)
    lobe(jl, -1, 18, Lg=0.28, Hh=0.07)


# ============================================================================
# 向日葵 sunflower — a tall drooping sunflower; the seed-face is a dark disc with faint glowing
# seed eyes, dull yellow petals wilting, two big leaves for arms
# ============================================================================
def m_sunflower():
    STEM = mat('SunStemInk', '#1f2a17')
    STEM2 = mat('SunStemMoss', '#2f3d20')
    LEAF = mat('SunLeafDull', '#3f5024', rough=0.8)
    LEAF2 = mat('SunLeafShadow', '#2c3a1a', rough=0.8)
    DISC = mat('SeedDiscInk', '#17100b', rough=0.95)
    SEED = mat('SeedDiscBrown', '#2c1e12', rough=0.95)
    GLOW = mat('SeedGlowFaint', '#e0a03a', emit=1.6)
    PETAL = mat('PetalDullYellow', '#8f7526', rough=0.8)
    PETAL2 = mat('PetalWiltOchre', '#6a5120', rough=0.85)
    SOIL = mat('SoilBlack', '#16110e', rough=1.0)
    EYE = mat('EyeSunAmber', '#ffc85a', emit=5.0)

    body = Part('Body', (0, 0, 0.04), None, jit=0.004)
    body.ico(V(0, 0, 0.02), (0.17, 0.15, 0.06), SOIL, sub=1, j=0.008)           # a clod of earth it walks in
    for k in range(6):
        a = 2 * pi * k / 6 + 0.4
        d = V(math.cos(a), math.sin(a), 0)
        body.loft([V(0, 0, 0.06), d * 0.12 + V(0, 0, 0.05), d * 0.22 + V(0, 0, 0.01), d * 0.27],
                  [0.03, 0.02, 0.012, 0.0], STEM, sides=4, j=0.003)

    st = Part('Stem', (0, 0, 0.05), body, jit=0.003)
    spine = [V(0, 0, 0.04), V(0.015, 0.02, 0.3), V(0.0, 0.05, 0.58), V(-0.01, 0.04, 0.78), V(0.0, -0.01, 0.9),
             V(0, -0.06, 0.93)]
    st.loft(spine, [0.045, 0.038, 0.033, 0.03, 0.028, 0.03], STEM2, sides=6)
    # little bristly leaflets on the stem
    for (t, s) in ((0.25, 1), (0.62, -1), (0.8, 1)):
        p, tg = poly_at(spine, t)
        _leaf(st, p, p + V(0.08 * s, -0.01, 0.05), V(0, 1, 0), 0.025, LEAF2, fold=0.3)

    # the face: tilted forward and down, as if it is looking at you
    nrm = V(0, -0.82, -0.5).normalized()
    C = V(0, -0.13, 0.86)
    u, v = _basis(nrm)
    hd = Part('Head', V(0, -0.06, 0.92), st, jit=0.003)
    hd.loft([C - nrm * 0.07, C - nrm * 0.03, C + nrm * 0.005, C + nrm * 0.012], [0.07, 0.16, 0.18, 0.155], STEM,
            sides=12, cap0=True, cap1=False)
    hd.disc(C + nrm * 0.012, nrm, 0.16, DISC, sides=12, j=0.0)
    hd.loft([V(0, -0.06, 0.93), C - nrm * 0.06], [0.03, 0.05], STEM, sides=6)
    # seed spiral (golden angle), a few glowing faintly; two bigger seed-eyes
    golden = pi * (3 - math.sqrt(5))
    eyes = [C + nrm * 0.02 + u * 0.045 * s + v * 0.035 for s in (1, -1)]
    for i in range(34):
        r = 0.145 * math.sqrt((i + 1.5) / 35)
        a = i * golden
        p = C + nrm * 0.016 + u * math.cos(a) * r + v * math.sin(a) * r
        if min((p - e).length for e in eyes) < 0.035:
            continue
        hd.ico(p, (0.011, 0.011, 0.011), GLOW if i % 7 == 3 else SEED, sub=0 if i % 7 != 3 else 1, j=0.0)
    for e in eyes:
        hd.ico(e - nrm * 0.004, 0.026, DISC, sub=1, j=0.0)
        hd.ico(e + nrm * 0.006, (0.016, 0.016, 0.016), EYE, sub=1, j=0.0)
    hd.ico(C + nrm * 0.018 - v * 0.06, (0.04, 0.01, 0.012), DISC, sub=1, j=0.0)   # a slack seed mouth

    pt = Part('Petals', C, hd, jit=0.002)
    for layer, (R0, L, back, nP, m0) in enumerate(((0.155, 0.16, 0.05, 15, PETAL), (0.135, 0.14, 0.09, 13, PETAL2))):
        for k in range(nP):
            a = 2 * pi * (k + 0.5 * layer) / nP
            d = u * math.cos(a) + v * math.sin(a)
            if layer == 0 and k in (4, 11):
                continue                                                         # a couple of petals fell off
            wilt = 0.06 if math.sin(a) < -0.3 else 0.0                          # bottom petals hang down
            b = C + d * R0 - nrm * (0.01 + 0.02 * layer)
            tip = C + d * (R0 + L) - nrm * back + V(0, 0, -0.04 - wilt - 0.02 * layer)
            _leaf(pt, b, tip, d.cross(nrm), 0.032, m0 if k % 4 else PETAL2, fold=0.18, curl=-0.012)

    for s, nm in ((1, 'LeafL'), (-1, 'LeafR')):
        p, tg = poly_at(spine, 0.42 if s > 0 else 0.5)
        lf = Part(nm, p, st, jit=0.003)
        pet = p + V(0.12 * s, -0.04, 0.03)
        lf.loft([p, p + V(0.06 * s, -0.02, 0.03), pet], [0.018, 0.014, 0.011], STEM2, sides=4)
        tip = pet + V(0.24 * s, -0.08, -0.08)
        _leaf(lf, pet, tip, V(0, 0.3, 1), 0.11, LEAF, fold=0.22, curl=-0.03)
        _leaf(lf, pet + V(0, 0.005, -0.004), pet + V(0.2 * s, -0.04, -0.11), V(0, 0.3, 1), 0.08, LEAF2,
              fold=0.15, curl=-0.02)


# ============================================================================
# 老橡树 oak — final boss in the treehouse. One generator, three phases:
#   1 敲窗: rooted, full crown, knocking with one branch arm
#   2 地板裂了: ripped out of the floor, walks on root legs, crown half bare, planks hanging loose
#   3 最后一片叶子: nearly leafless, cracked bark with a glowing amber heart seam, twisted
# ============================================================================
def _oak(phase):
    from mathutils import Matrix
    import random as _r
    rng = _r.Random(77 + phase)
    BARK = mat('OakBarkInk', '#1e1814', rough=0.95)
    BARK2 = mat('OakBarkRidge', '#2d241c', rough=0.95)
    WOOD = mat('OakRawWood', '#4a3626', rough=0.9)
    MOSS = mat('OakMossDull', '#3a4a22', rough=1.0)
    LEAVES = [mat('OakLeafDark', '#142010', rough=0.9), mat('OakLeafMid', '#1d2c14', rough=0.9),
              mat('OakLeafDull', '#2a3a1a', rough=0.9)]
    SOIL = mat('SoilBlack', '#16110e', rough=1.0)
    PLANK = mat('TreehousePlank', '#54412c', rough=0.9)
    PLANK2 = mat('TreehousePlankDark', '#3b2d1f', rough=0.9)
    ROPE = mat('RopeHemp', '#6c5b3c', rough=1.0)
    NAIL = mat('NailRust', '#4a3426', rough=0.5)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeOakEmber', '#ff7a22', emit=5.5)
    HEART = mat('OakHeartAmber', '#ff9028', emit=4.6)
    LAST = mat('LastLeafAmber', '#a5761f', emit=0.6, rough=0.7)

    B0 = 0.0 if phase == 1 else 0.3           # bottom of the trunk
    TOP = 1.4
    twist = (0.6, 0.9, 1.6)[phase - 1]
    lean = (V(0.0, 0.03, 0), V(0.0, 0.05, 0), V(0.09, 0.02, 0))[phase - 1]
    if phase == 1:
        rprof = [(0.0, 0.47), (0.07, 0.36), (0.2, 0.3), (0.5, 0.27), (0.8, 0.26), (1.0, 0.22), (1.06, 0.17),
                 (1.1, 0.09)]
    else:
        rprof = [(0.0, 0.17), (0.06, 0.25), (0.25, 0.3), (0.6, 0.27), (0.85, 0.26), (1.0, 0.22), (1.06, 0.17),
                 (1.1, 0.09)]

    def cen(z):
        uu = max(0.0, min(1.0, (z - B0) / (TOP - B0)))
        c = lean * uu * uu
        if phase == 3:
            c = c + V(-0.05 * math.sin(uu * 4.0), 0.03 * math.sin(uu * 3.0), 0)
        return V(c.x, c.y, z)

    def rad_at(a, z):
        uu = max(0.0, min(1.1, (z - B0) / (TOP - B0)))
        r = 0.0
        for (u0, r0), (u1, r1) in zip(rprof, rprof[1:]):
            if u0 <= uu <= u1:
                r = lerp(r0, r1, (uu - u0) / (u1 - u0))
        n = 1 + 0.09 * math.cos(5 * a + z * twist * 4) + 0.05 * math.sin(3 * a - z * 2.3 + 1) \
            + 0.04 * math.cos(9 * a + 0.7)
        return r * n

    def surf(a, z, out=0.0):
        return cen(z) + V(math.cos(a), math.sin(a), 0) * (rad_at(a, z) + out)

    FRONT = -pi / 2
    body = Part('Body', (0, 0, B0 + 0.5), None, jit=0.008)
    zs = [B0 + (TOP - B0) * (i / 13) ** 1.15 for i in range(14)] + [B0 + (TOP - B0) * 1.06, B0 + (TOP - B0) * 1.1]
    body.lathe([(z, 1.0) for z in zs], BARK, sides=12, pfn=lambda i, k, t, p: surf(t, zs[i]),
               cap0=(phase != 1), cap1=True, cap_mat=WOOD if phase == 1 else SOIL,
               fm=lambda i, k: BARK2 if (k % 3 == 0 and i % 4 != 2) else BARK)
    FZ = 1.0 if phase == 1 else 1.05
    body.dent(surf(FRONT, FZ), 0.24, 0.08, V(0, 1, 0.1))                        # the face hollow
    # bark ridges climbing the trunk
    for k in range(7):
        a0 = 2 * pi * k / 7 + 0.2
        if abs(math.sin(a0) + 1) < 0.25:
            continue                                                             # keep the face clear
        pts = [surf(a0 + 0.25 * twist * (z - B0), z, 0.005) for z in (B0 + 0.04, B0 + 0.35, 0.8, 1.1, 1.3)]
        body.loft(pts, [0.03, 0.025, 0.022, 0.02, 0.0], BARK2, sides=3, j=0.006)
    # moss patches on the shady side
    for (a, z, sz) in ((2.4, 0.55, 0.1), (0.9, 0.95, 0.08), (2.0, 1.2, 0.07), (-2.6, 0.4, 0.07)):
        if phase == 3 and z > 0.5:
            continue
        p = surf(a, z, -0.01)
        body.ico(p, (sz, sz, sz * 0.6), MOSS, sub=1, j=0.01)

    if phase == 1:
        # roots flare out and sink into the floor, splintering the boards
        for k in range(7):
            a = 2 * pi * k / 7 + 0.35
            d = V(math.cos(a), math.sin(a), 0)
            p0 = surf(a, 0.18, -0.04)
            body.loft([p0, d * 0.42 + V(0, 0, 0.06), d * 0.58 + V(0, 0, 0.0), d * 0.66 + V(0, 0, -0.06)],
                      [0.09, 0.07, 0.05, 0.03], BARK if k % 2 else BARK2, sides=5, j=0.008)
            sp = d * 0.6 + d.cross(V(0, 0, 1)) * 0.05
            body.box(sp + V(0, 0, 0.02), (0.13, 0.03, 0.012), PLANK2, rot=(0.0, rad(25 + 9 * k), a + 0.5), j=0.004)
    else:
        # torn root stubs and dangling rootlets under the lifted trunk, clods of earth
        for k in range(6):
            a = 2 * pi * k / 6 + 0.6
            p0 = surf(a, B0 + 0.03, -0.05)
            d = V(math.cos(a), math.sin(a), 0)
            body.loft([p0, p0 + d * 0.06 + V(0, 0, -0.08), p0 + d * 0.04 + V(0.02, 0, -0.17)],
                      [0.025, 0.015, 0.0], BARK2, sides=4, j=0.004)
        body.ico(cen(B0) + V(0.03, 0.0, 0.01), (0.15, 0.14, 0.07), SOIL, sub=1, j=0.012)

    # cracks: dark in phase 2, an amber heart seam splitting the front in phase 3
    if phase >= 2:
        seams = [[(FRONT + 0.5, 0.45), (FRONT + 0.6, 0.7), (FRONT + 0.75, 0.88)],
                 [(pi * 0.15, 0.5), (pi * 0.2, 0.8), (pi * 0.1, 1.1)],
                 [(pi * 0.8, 0.6), (pi * 0.85, 0.9), (pi * 0.95, 1.15)]]
        if phase == 3:
            seams.append([(FRONT, B0 + 0.05), (FRONT - 0.12, 0.5), (FRONT + 0.06, 0.66), (FRONT - 0.05, 0.84)])
            seams.append([(FRONT + 0.06, 0.66), (FRONT + 0.45, 0.78), (FRONT + 0.55, 1.0), (FRONT + 0.48, 1.22)])
            seams.append([(FRONT - 0.12, 0.5), (FRONT - 0.5, 0.62), (FRONT - 0.62, 0.95), (FRONT - 0.5, 1.25)])
        for k, sm in enumerate(seams):
            pts = [surf(a, z, 0.004) for a, z in sm]
            glow = phase == 3
            body.loft(pts, [0.028] * (len(pts) - 1) + [0.0], HEART if glow else VOID, sides=3, j=0.0)
            if glow:
                body.loft([q - (q - cen(q.z)).normalized() * 0.008 for q in pts], [0.045] * (len(pts) - 1) + [0.0],
                          VOID, sides=3, j=0.0)
        if phase == 3:
            hp = surf(FRONT, 0.66, -0.01)
            body.ico(hp, (0.09, 0.05, 0.12), VOID, sub=1, j=0.006)
            body.ico(hp + V(0, -0.022, 0), (0.05, 0.03, 0.08), HEART, sub=1, j=0.004)

    # ---- treehouse remains: nailed steps, platform planks, a rope ladder ----
    for k, z in enumerate((0.42, 0.62, 0.82)):
        if phase == 3 and k != 1:
            continue
        if phase == 2 and k == 0:
            continue
        a = pi * 0.72
        p = surf(a, z, 0.01)
        tilt = rad(18) if (phase == 2 and k == 1) else rad(rng.uniform(-4, 4))
        body.box(p, (0.19, 0.035, 0.05), PLANK, rot=(0, tilt, a + pi / 2), j=0.004)
        for s in (1, -1):
            body.ico(p + Matrix.Rotation(a + pi / 2, 3, 'Z') @ V(0.07 * s, -0.02, 0), 0.008, NAIL, sub=0, j=0.0)
    PA = pi * 0.3                                                               # platform side: back-left
    pz = 1.3
    pbase = surf(PA, pz, -0.03)
    out = V(math.cos(PA), math.sin(PA), 0)
    tng = V(-math.sin(PA), math.cos(PA), 0)
    planks = [(-0.1, 0.42, 0), (0.0, 0.34, 1), (0.1, 0.46, 0), (0.2, 0.22, 1)]
    for k, (off, L, dk) in enumerate(planks):
        if phase == 3 and k != 2:
            continue
        c0 = pbase + tng * off
        if phase == 1:
            c = c0 + out * (L / 2) + V(0, 0, -0.01 * k)
            rot = Euler((0, rad(4 - 3 * k), PA)).to_matrix()
        else:
            hang = rad(55 + 12 * k)                                              # torn loose, hanging off one nail
            c = c0 + out * (L / 2 * math.cos(hang)) + V(0, 0, -L / 2 * math.sin(hang))
            rot = Euler((0, hang, PA)).to_matrix()
        body.box(c, (L, 0.085, 0.022), PLANK2 if dk else PLANK, rot=rot.to_euler(), j=0.004)
        body.ico(c0 + out * 0.03 + V(0, 0, 0.012), 0.01, NAIL, sub=0, j=0.0)
    if phase == 1:
        body.ico(pbase + out * 0.04 + V(0, 0, 0.02), (0.11, 0.2, 0.06), BARK2, sub=1, rot=(0, 0, PA), j=0.01)
        body.box(pbase + out * 0.42 + V(0, 0, -0.07), (0.03, 0.03, 0.18), PLANK2, rot=(0, rad(12), PA), j=0.004)
    # rope ladder down the left flank (grown into the bark in phase 1, torn and swinging later)
    LA = pi * 0.12
    zr = [1.26, 1.02, 0.78, 0.54, 0.32] if phase == 1 else ([1.26, 1.0, 0.76] if phase == 2 else [1.26, 1.08])
    ropes = []
    for s in (1, -1):
        pts = []
        for i, z in enumerate(zr):
            if phase == 1:
                pts.append(surf(LA + s * 0.17, z, 0.02))
            else:
                sw = 0.05 * i * i
                pts.append(surf(LA + s * 0.17, 1.26, 0.03) + V(sw, -0.02 * i, z - 1.26))
        if phase >= 2 and s == -1:
            pts = pts[:2]                                                        # one side snapped
        ropes.append(pts)
        body.loft(pts, [0.011] * len(pts), ROPE, sides=4, j=0.002)
        body.cone(pts[-1], pts[-1] + V(0.01, 0, -0.06), 0.012, ROPE, sides=3, j=0.003)   # frayed end
    for i in range(1, len(zr)):
        if i >= len(ropes[1]):
            a, b = ropes[0][i], ropes[0][i] + V(-0.05, -0.12, -0.1)              # rung hanging off the good rope
        else:
            a, b = ropes[0][i], ropes[1][i]
        body.bar(a, b, 0.016, PLANK, sides=4, j=0.002)
    if phase == 1:
        body.ico(surf(LA, 0.9, -0.01), (0.1, 0.07, 0.14), BARK2, sub=1, rot=(0, 0, LA), j=0.012)  # bark swallowed it

    # ---- face ----
    F = surf(FRONT, FZ, -0.055)
    hd = Part('Head', F, body, jit=0.004)
    hd.ico(F + V(0, 0.02, 0.0), (0.16, 0.045, 0.19), VOID, sub=1, j=0.006)
    eye_y = -0.035
    for s in (1, -1):
        e = F + V(0.065 * s, eye_y, 0.055)
        hd.ico(e + V(0, 0.012, 0), (0.046, 0.018, 0.034), VOID, sub=1, j=0.0)
        hd.ico(e, (0.036, 0.014, 0.022 if phase < 3 else 0.028), EYE, sub=1, j=0.0)
        # heavy brow knot sloping down to the middle (angry)
        hd.loft([F + V(0.15 * s, -0.01, 0.14), F + V(0.08 * s, -0.05, 0.11), F + V(0.0, -0.055, 0.075)],
                [0.04, 0.035, 0.025], BARK2, sides=5, j=0.006)
        # cheek ridges
        hd.loft([F + V(0.12 * s, -0.01, 0.05), F + V(0.1 * s, -0.04, -0.06), F + V(0.05 * s, -0.03, -0.17)],
                [0.03, 0.026, 0.0], BARK, sides=4, j=0.006)
    hd.ico(F + V(0, -0.06, 0.0), (0.03, 0.035, 0.05), BARK2, sub=1, j=0.004)  # nose knot
    M = F + V(0, -0.02, -0.11)
    hd.torus(M, 0.06, 0.022, BARK2, axis='Y', segs=8, sides=4, sa=1.25, sb=0.65, j=0.004)
    hd.ico(M + V(0, 0.005, 0), (0.07, 0.03, 0.035 if phase == 1 else 0.05), VOID, sub=1, j=0.004)
    if phase >= 2:
        for k in range(5):                                                       # splinter teeth
            x = -0.05 + 0.025 * k
            hd.cone(M + V(x, -0.025, 0.035), M + V(x * 0.9, -0.03, 0.0), 0.008, WOOD, sides=3, j=0.0)

    # ---- arms ----
    if phase == 1:
        arms = {'ArmR': [V(-0.42, -0.1, 1.3), V(-0.5, -0.32, 1.24), V(-0.42, -0.5, 1.1)],
                'ArmL': [V(0.45, -0.02, 1.02), V(0.55, -0.12, 0.74), V(0.5, -0.2, 0.52)]}
    elif phase == 2:
        arms = {'ArmR': [V(-0.5, -0.08, 1.25), V(-0.64, -0.28, 1.1), V(-0.58, -0.45, 0.9)],
                'ArmL': [V(0.5, -0.08, 1.25), V(0.64, -0.28, 1.1), V(0.58, -0.45, 0.9)]}
    else:
        arms = {'ArmR': [V(-0.44, -0.1, 1.42), V(-0.55, -0.3, 1.6), V(-0.46, -0.44, 1.7)],
                'ArmL': [V(0.48, -0.12, 1.15), V(0.56, -0.38, 1.06), V(0.5, -0.56, 0.98)]}
    for nm, path in arms.items():
        s = 1 if nm == 'ArmL' else -1
        S = surf(0 if s > 0 else pi, 1.16, -0.06)
        arm = Part(nm, S, body, jit=0.007)
        pts = [S] + path
        arm.loft(pts, [0.105, 0.085, 0.07, 0.055], BARK, sides=7, fm=lambda i, k: BARK2 if k % 3 == 0 else BARK)
        p, tg = poly_at(pts, 0.45)
        arm.ico(p + V(0, 0, 0.03), (0.07, 0.06, 0.06), BARK2, sub=1, j=0.008)       # a burl at the elbow
        arm.cone(p, p + V(0.12 * s, 0.05, 0.14), 0.025, BARK, sides=4, j=0.004)     # snapped side twig
        if phase == 1:
            arm.ico(p + V(0.0, 0.0, 0.07), (0.1, 0.09, 0.07), LEAVES[rng.randrange(3)], sub=1, j=0.01)
        W = path[-1]
        tg = (path[-1] - path[-2]).normalized()
        side = tg.cross(V(0, 0, 1)).normalized()
        if side.length < 0.1:
            side = V(1, 0, 0)
        knock = phase == 1 and nm == 'ArmR'
        for f in range(4):
            sp = (f - 1.5) * 0.045
            b = W + side * sp
            if knock:                                                            # curled knuckles, knocking
                m1 = b + tg * 0.08 + V(0, 0, -0.03)
                e = m1 + V(0, 0.04, -0.07) - tg * 0.02
            else:                                                                # long splayed twig claws
                m1 = b + tg * 0.11 + side * sp * 1.4 + V(0, 0, 0.02 if phase == 3 and s < 0 else -0.02)
                e = m1 + tg * 0.1 + side * sp * 1.2 + V(0, 0, 0.05 if phase == 3 and s < 0 else -0.06)
            arm.loft([b, m1, e], [0.026, 0.018, 0.0], BARK2 if f % 2 else BARK, sides=4, j=0.004)

    # ---- crown: limbs, leaf clumps / bare twigs ----
    T = cen(TOP)
    cr = Part('Crown', T, body, jit=0.008)
    limbs = [V(0.42, 0.12, 1.78), V(-0.4, 0.1, 1.74), V(0.05, 0.38, 1.85), V(0.14, -0.12, 1.92), V(-0.16, -0.05, 1.7)]
    for k, L in enumerate(limbs):
        mid = T.lerp(L, 0.5) + V(0.04 * math.sin(k * 2), 0.04 * math.cos(k * 3), 0.05)
        cr.loft([T + V(0, 0, -0.05), mid, L], [0.15 if k < 2 else 0.12, 0.08, 0.035], BARK if k % 2 else BARK2,
                sides=6, j=0.008)

    def twig(a, b, r, depth, ang0):
        mid = a.lerp(b, 0.5) + V(0.02 * math.sin(ang0 * 3), 0.02 * math.cos(ang0 * 5), 0.03)
        cr.loft([a, mid, b], [r, r * 0.7, 0.0], BARK2, sides=4, j=0.004)
        if depth <= 0:
            return
        d = (b - a)
        for s in (1, -1):
            ax = d.cross(V(0, 0, 1)).normalized() if abs(d.normalized().z) < 0.95 else V(1, 0, 0)
            nd = Matrix.Rotation(rad(38) * s, 3, ax) @ Matrix.Rotation(ang0 + s, 3, d.normalized()) @ (d * 0.6)
            twig(mid.lerp(b, 0.4), mid.lerp(b, 0.4) + nd, r * 0.6, depth - 1, ang0 + 1.3 * s)

    clumps = [V(0.48, 0.1, 1.72), V(0.34, -0.14, 1.9), V(0.36, 0.36, 1.82), V(0.02, 0.4, 1.95), V(0.1, 0.06, 2.0),
              V(-0.36, 0.3, 1.82), V(-0.5, 0.05, 1.7), V(-0.32, -0.16, 1.88), V(-0.06, -0.2, 1.9), V(0.6, 0.2, 1.58),
              V(-0.6, 0.18, 1.56), V(0.0, 0.2, 1.68)]
    for k, c in enumerate(clumps):
        if phase == 2 and c.x < 0.05:
            continue                                                             # the torn side is bare
        if phase == 3:
            continue
        sz = 0.26 + 0.06 * ((k * 5) % 3)
        cr.ico(c, (sz, sz * 0.9, sz * (0.62 + 0.1 * (k % 3))), LEAVES[k % 3], sub=1, rot=(0.2 * (k % 2), 0, k * 0.7), j=0.045)
        if k % 2 == 0:                                                           # a few loose leaves on the edge
            d = (c - T)
            d.z = 0
            d = d.normalized()
            b = c + d * sz * 0.85 + V(0, 0, -sz * 0.3)
            _leaf(cr, b, b + d * 0.12 + V(0, 0, -0.04), d.cross(V(0, 0, 1)), 0.045, LEAVES[(k + 1) % 3], fold=0.3)
    bare = [k for k in range(len(limbs))] if phase == 3 else ([1, 4] if phase == 2 else [])
    for k in bare:
        L = limbs[k]
        d = (L - T).normalized()
        twig(L, L + d * 0.3 + V(0, 0, 0.12), 0.04, 2, k * 1.7)
    if phase == 2:
        for c in (V(-0.45, 0.1, 1.78), V(-0.2, -0.05, 1.82)):
            cr.ico(c, (0.08, 0.07, 0.05), LEAVES[0], sub=1, j=0.02)              # last shreds on the bare side
    if phase == 3:
        for c in (V(0.5, 0.2, 1.92), V(-0.3, 0.45, 2.0), V(0.15, 0.4, 2.05)):
            cr.ico(c, (0.07, 0.06, 0.05), LEAVES[1], sub=1, j=0.02)
        # the last leaf: one amber oak leaf hanging off a front twig, catching the light
        L = limbs[3]
        stem_end = L + V(0.1, -0.16, 0.02)
        cr.loft([L, L.lerp(stem_end, 0.5) + V(0, 0, 0.04), stem_end], [0.02, 0.012, 0.006], BARK2, sides=4)
        _leaf(cr, stem_end, stem_end + V(0.04, -0.06, -0.17), V(1, 0, 0), 0.07, LAST, fold=0.2, curl=-0.02)
        _leaf(cr, stem_end + V(0.0, -0.01, -0.03), stem_end + V(0.08, -0.05, -0.11), V(0.4, 1, 0), 0.04, LAST,
              fold=0.2)

    # ---- root legs (phase 2/3): ripped out of the floor ----
    if phase >= 2:
        legs = (('LegL', -0.85), ('LegR', -pi + 0.85), ('Root_1', 0.75), ('Root_2', pi - 0.75))
        for nm, a in legs:
            d = V(math.cos(a), math.sin(a), 0)
            P0 = surf(a, B0 + 0.2, -0.07)
            leg = Part(nm, P0, body, jit=0.007)
            hip = P0 + d * 0.16 + V(0, 0, 0.03)
            K = V(0, 0, 0) + d * 0.46 + V(0, 0, B0 - 0.02)
            Fp = d * 0.6 + V(0, 0, 0.03)
            leg.loft([P0 - d * 0.04, hip, K, Fp + V(0, 0, 0.1), Fp], [0.13, 0.11, 0.085, 0.065, 0.055], BARK,
                     sides=6, fm=lambda i, k: BARK2 if k % 3 == 0 else BARK)
            for s in (1, -1, 0):                                                 # splayed rootlet toes
                td = (d + d.cross(V(0, 0, 1)) * 0.6 * s).normalized()
                leg.loft([Fp, Fp + td * 0.09 + V(0, 0, -0.01), Fp + td * 0.16 + V(0, 0, -0.03)],
                         [0.03, 0.02, 0.0], BARK2, sides=4, j=0.004)
            leg.ico(K.lerp(Fp, 0.6), (0.065, 0.065, 0.05), SOIL, sub=1, j=0.012)   # clod of earth
            if phase == 2:
                leg.ico(hip + V(0, 0, 0.06), (0.07, 0.07, 0.035), MOSS, sub=1, j=0.01)


def m_oak():
    _oak(1)


def m_oak2():
    _oak(2)


def m_oak3():
    _oak(3)


# ============================================================================
# Boss pool (策划案 19): three bosses per house, half of them mechanic bosses.
# ============================================================================
import random


def _poly(part, pts, m, j=0.0):
    """One flat polygon (paper, cloth panels, bow-ties)."""
    vs = [part._newv(Vector(p), j) for p in pts]
    try:
        part.bm.faces.new(vs).material_index = part.mi(m)
    except ValueError:
        pass


def _flame(part, base, h, r, outer, inner, lean=(0.0, 0.0), seed=0):
    """A low-poly flame tongue (wiggly tapering loft) with a brighter core."""
    b = Vector(base)
    lx, ly = lean
    pts = [b, b + V(lx * 0.3 + 0.2 * r * math.sin(seed), ly * 0.3, h * 0.35),
           b + V(lx * 0.7 - 0.3 * r * math.sin(seed + 1), ly * 0.7, h * 0.7), b + V(lx, ly, h)]
    part.loft(pts, [r, r * 0.85, r * 0.45, 0.0], outer, sides=4, phase=seed * 0.7, j=0.0)
    part.loft([p.lerp(b, 0.15) + V(0, -r * 0.35, 0) for p in pts[:3]] + [b + V(lx * 0.6, ly * 0.6 - r * 0.3, h * 0.6)],
              [r * 0.6, r * 0.5, r * 0.25, 0.0], inner, sides=4, phase=seed, j=0.0)


def _curtain_pfn(amp, n, hem=None, center=(0.0, 0.0)):
    """lathe pfn: zig-zag pleats round the ring, and an optional ragged hem on ring 0."""
    cx, cy = center

    def f(i, k, t, p):
        d = V(p.x - cx, p.y - cy, 0)
        if d.length > 1e-6:
            p = p + d.normalized() * amp * math.cos(n * t) * (1.0 if i < 4 else 0.5)
        if hem and i == 0:
            p = p + V(0, 0, hem[k % len(hem)])
        return p
    return f


# ============================================================================
# 窗帘后的影子 shade — nursery mechanic boss: a tall thin shadow wrapped in a torn curtain,
# long arms with spindly fingers, two pale eyes in the hood. Only light hurts it.
# ============================================================================
def m_shade():
    VOID = mat('ShadeVoid', '#060409', rough=1.0)
    INK = mat('ShadeInk', '#150f1c', rough=1.0)
    CURT = mat('CurtainViolet', '#251c33', rough=0.95)
    CURT2 = mat('CurtainVioletDark', '#17111f', rough=0.95)
    LACE = mat('CurtainLace', '#6a5e78', rough=0.9)
    RING = mat('CurtainRingBrass', '#5e4c2a', rough=0.5)
    EYE = mat('EyeShadePale', '#e4ecff', emit=5.5)

    body = Part('Body', (0, -0.04, 0.7), None, jit=0.006)
    # a thin dark trunk the curtain hangs on (seen through the tears and under the ragged hem)
    body.lathe([(0.0, 0.1, 0.09), (0.6, 0.1, 0.08, -0.02), (1.1, 0.09, 0.08, -0.06)], VOID, sides=6)
    hem = [0.0, 0.07, 0.01, 0.12, 0.03, 0.16, 0.0, 0.05, 0.1, 0.02, 0.08, 0.0, 0.14, 0.04]
    prof = [(0.02, 0.27, 0.25, 0.03), (0.3, 0.22, 0.2, 0.01), (0.7, 0.165, 0.15, -0.02), (1.0, 0.165, 0.14, -0.05),
            (1.15, 0.19, 0.15, -0.08), (1.24, 0.12, 0.1, -0.11), (1.28, 0.05, 0.05, -0.12)]
    body.lathe(prof, CURT, sides=14, pfn=_curtain_pfn(0.024, 7, hem), cap0=False,
               fm=lambda i, k: CURT2 if int(k) % 2 else CURT)
    # a faded lace band round the curtain
    body.lathe([(0.4, 0.212, 0.192, 0.006), (0.44, 0.208, 0.188, 0.004)], LACE, sides=14,
               pfn=_curtain_pfn(0.024, 7), cap0=False, cap1=False, j=0.002)
    # tears with the dark showing through, flaps of curtain hanging off them
    for (a, z, w, h) in ((-62, 0.58, 0.05, 0.09), (-115, 0.9, 0.04, 0.07), (200, 0.75, 0.06, 0.1), (20, 0.45, 0.05, 0.08)):
        t = rad(a)
        rx = interp([(q[0], q[1]) for q in prof], z) + 0.02
        d = V(math.cos(t), math.sin(t), 0)
        c = V(d.x * rx, d.y * rx * 0.92 - 0.02, z)
        body.ico(c, (w, w, h), VOID, sub=1, j=0.006)
        _leaf(body, c + V(0, 0, h * 0.8), c + d * 0.06 + V(0, 0, -h * 1.3), V(-d.y, d.x, 0), w * 0.8, CURT2, fold=0.1)
    # the rest of the curtain trails behind it on the floor like a train
    rows = []
    for i, (z, y, w) in enumerate(((1.15, 0.1, 0.16), (0.8, 0.22, 0.22), (0.4, 0.34, 0.27), (0.1, 0.48, 0.3),
                                   (0.012, 0.66, 0.3))):
        ring = []
        for k in range(6):
            u = k / 5 - 0.5
            dz = (0.0 if i < 4 else 0.0)
            dy = 0.07 * ((k * 5) % 3) if i == 4 else 0.0
            ring.append(V(u * 2 * w, y + 0.02 * math.cos(u * pi) + dy, z + dz + (0.02 * (k % 2) if i == 4 else 0.0)))
        rows.append(ring)
    body.rings(rows, CURT2, closed=False, fm=lambda i, k: CURT if int(k) % 2 else CURT2)

    # head: a hood of curtain, the face a hollow with two pale eyes
    hd = Part('Head', (0, -0.13, 1.28), body, jit=0.005)
    HC = V(0, -0.15, 1.43)
    hd.ico(HC, (0.12, 0.13, 0.15), CURT, sub=2)
    hd.loft([HC + V(0, 0.06, 0.08), HC + V(0, 0.15, 0.16), HC + V(0, 0.26, 0.15), HC + V(0, 0.32, 0.08)],
            [0.08, 0.06, 0.03, 0.0], CURT2, sides=5)                                # drooping hood tip
    hd.ico(HC + V(0, -0.08, -0.02), (0.08, 0.07, 0.11), VOID, sub=1, j=0.002)
    hd.torus(HC + V(0, -0.105, -0.01), 0.085, 0.02, CURT2, axis='Y', segs=10, sides=4, sa=0.95, sb=1.3)
    for s in (1, -1):
        hd.ico(HC + V(0.036 * s, -0.148, 0.012), (0.024, 0.008, 0.011), EYE, sub=1, rot=(0, rad(-18 * s), 0), j=0.0)
    # the curtain rings it was torn down with, still threaded on the hood
    for x in (-0.06, 0.0, 0.06):
        hd.torus(HC + V(x, 0.02, 0.15 - abs(x) * 0.4), 0.03, 0.007, RING, axis='X', segs=8, sides=3)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.17 * s, -0.1, 1.13)
        arm = Part(nm, S, body, jit=0.004)
        E = V(0.28 * s, -0.17, 0.82)
        W = V(0.26 * s, -0.27, 0.5)
        arm.loft([S, E, W], [0.036, 0.028, 0.02], INK, sides=5)
        arm.ico(E, 0.032, INK, sub=1, j=0.002)
        # torn sleeve of curtain at the shoulder
        arm.loft([S + V(-0.02 * s, 0.01, 0.04), S + V(0.04 * s, -0.02, -0.08), S + V(0.08 * s, -0.04, -0.22)],
                 [(0.07, 0.06), (0.06, 0.05), (0.05, 0.035)], CURT2, sides=5, cap1=False)
        arm.cone(S + V(0.07 * s, -0.035, -0.2), S + V(0.09 * s, -0.05, -0.33), 0.03, CURT2, sides=3)
        arm.ico(W + V(0, -0.01, -0.03), (0.032, 0.022, 0.045), INK, sub=1, j=0.002)
        # five spindly fingers, curling forward
        for f in range(5):
            u = f - 2
            b = W + V(0.013 * u, -0.01, -0.06)
            m1 = b + V(0.018 * u, -0.025, -0.1)
            tip = m1 + V(0.008 * u, -0.06, -0.07)
            arm.loft([b, m1, tip], [0.008, 0.006, 0.0], INK, sides=4, j=0.0)


# ============================================================================
# 断线的风筝 kite — nursery boss: a torn paper diamond kite with a crude painted face,
# a tail of bow-ties and a dangling broken string. It floats.
# ============================================================================
def m_kite():
    PAPER = mat('KitePaperRed', '#47191c', rough=0.9)
    PAPER2 = mat('KitePaperOchre', '#514322', rough=0.9)
    EDGE = mat('KiteEdgeDark', '#24161a', rough=0.9)
    WOOD = mat('KiteSpar', '#3e2c1c', rough=0.8)
    PAINT = mat('KitePaintPale', '#8f8670', rough=0.9)
    INK = mat('InkBlack', '#121014')
    EYE = mat('EyeKiteYellow', '#ffd25a', emit=4.5)
    STRING = mat('KiteString', '#8c8270', rough=0.9)
    BOW1 = mat('BowFadedBlue', '#3c4a5e', rough=0.9)

    k = 0.06 / 0.33                       # wings fold forward: paper plane y = -k |x|
    T, B = V(0, 0, 1.32), V(0, 0, 0.42)
    L, R = V(-0.33, -0.06, 1.06), V(0.33, -0.06, 1.06)
    C = V(0, 0, 1.06)

    def on(x, z, off=0.004):
        return V(x, -k * abs(x) - off, z)
    body = Part('Body', C, None, jit=0.0)
    # four paper panels; the lower right one is torn half away
    _poly(body, [C, T, L], PAPER)
    _poly(body, [C, R, T], PAPER2)
    _poly(body, [C, L, B], PAPER2)
    torn = [C, B, V(0.07, -0.013, 0.56), V(0.1, -0.018, 0.7), V(0.17, -0.031, 0.74), V(0.2, -0.036, 0.86),
            V(0.27, -0.049, 0.9), R]
    _poly(body, torn, PAPER)
    _poly(body, [V(0.1, -0.018, 0.7), V(0.17, -0.031, 0.74), V(0.2, -0.07, 0.58)], PAPER)   # flap hanging off
    # spars behind the paper, a frayed cord round the rim
    body.bar(T + V(0, 0.012, 0.03), B + V(0, 0.012, -0.03), 0.011, WOOD, sides=4)
    body.loft([L + V(-0.02, 0.012, 0), C + V(0, 0.03, 0), R + V(0.02, 0.012, 0)], [0.01, 0.011, 0.01], WOOD,
              sides=4)
    body.cone(R + V(0.0, 0.012, -0.04), R + V(0.03, 0.02, -0.22), 0.008, WOOD, sides=3)      # snapped spar end
    for a, b in ((T, L), (L, B), (T, R)):
        body.bar(a, b, 0.006, EDGE, sides=3, j=0.0)
    body.bar(B, V(0.07, -0.013, 0.56), 0.006, EDGE, sides=3, j=0.0)
    # crude painted face: two lopsided eyes, a stitched-up grin
    for (x, z, r) in ((-0.12, 1.1, 0.07), (0.11, 1.08, 0.06)):
        body.disc(on(x, z, 0.004), V(-k if x > 0 else k, -1, 0), r, PAINT, sides=8, j=0.0)
        body.disc(on(x * 1.05, z - 0.01, 0.007), V(-k if x > 0 else k, -1, 0), r * 0.45, EYE, sides=6, j=0.0)
    body.bar(on(-0.2, 1.2, 0.006), on(-0.06, 1.17, 0.006), 0.009, INK, sides=3, j=0.0)    # brows
    body.bar(on(0.05, 1.16, 0.006), on(0.18, 1.19, 0.006), 0.009, INK, sides=3, j=0.0)
    grin = [on(-0.17, 0.96), on(-0.1, 0.9), on(-0.03, 0.92), on(0.03, 0.88), on(0.1, 0.92), on(0.16, 0.97)]
    for a, b in zip(grin, grin[1:]):
        body.bar(a + V(0, -0.003, 0), b + V(0, -0.003, 0), 0.011, INK, sides=3, j=0.0)
    for p in grin[1:-1]:
        body.bar(p + V(0, -0.006, 0.03), p + V(0, -0.006, -0.03), 0.004, PAINT, sides=3, j=0.0)

    # tail of bow-ties, swinging down and behind
    tl = Part('Tail', B, body, jit=0.0)
    tpts = [B, B + V(0.06, 0.06, -0.12), B + V(0.12, 0.16, -0.22), B + V(0.08, 0.28, -0.3), B + V(-0.02, 0.38, -0.33),
            B + V(-0.1, 0.5, -0.32)]
    tl.loft(tpts, [0.006] * 6, STRING, sides=3)
    for i, t in enumerate((0.18, 0.4, 0.62, 0.84)):
        p, tg = poly_at(tpts, t)
        side = tg.cross(V(0, 0, 1)).normalized()
        up = side.cross(tg).normalized()
        m = (BOW1, PAPER2, PAPER, BOW1)[i]
        w = 0.1 - 0.01 * i
        for sd in (1, -1):
            _poly(tl, [p, p + side * w * sd + up * w * 0.55, p + side * w * sd - up * w * 0.55], m)
        tl.ico(p, 0.014, m, sub=0, j=0.0)

    # the broken string: from the bridle, dangling to the floor, frayed
    st = Part('String', C + V(0, -0.03, 0), body, jit=0.0)
    spts = [C + V(0, -0.03, 0), C + V(0.0, -0.14, -0.2), C + V(0.05, -0.2, -0.5), C + V(0.07, -0.19, -0.8),
            C + V(0.04, -0.16, -1.0)]
    st.bar(V(0, -0.02, 1.2), C + V(0, -0.03, 0), 0.004, STRING, sides=3)
    st.bar(V(0, -0.02, 0.8), C + V(0, -0.03, 0), 0.004, STRING, sides=3)
    st.loft(spts, [0.005] * 5, STRING, sides=3)
    E = spts[-1]
    for d in (V(0.03, -0.01, -0.04), V(-0.02, 0.0, -0.045), V(0.0, -0.03, -0.035)):
        st.loft([E, E + d * 0.5, E + d], [0.003, 0.002, 0.0], STRING, sides=3, j=0.0)


# ============================================================================
# 泡泡浴的大泡泡 bigbubble / midbubble — bathroom mechanic boss that splits in two:
# a big iridescent soap bubble with a sad face on a heap of suds
# ============================================================================
def _bubble(sc, big):
    FILMS = [mat('BubbleCyan', '#6493a3', rough=0.08), mat('BubbleLilac', '#7a74a0', rough=0.08),
             mat('BubblePink', '#93718c', rough=0.08), mat('BubbleMint', '#679487', rough=0.08)]
    SHEEN = mat('BubbleSheen', '#eef8ff', emit=1.4, rough=0.05)
    SUDS = mat('SudsWhite', '#a3afb6', rough=0.6)
    SUDS2 = mat('SudsShadow', '#6f7d88', rough=0.6)
    INK = mat('BubbleInk', '#1a2130')
    EYE = mat('EyeBubbleBlue', '#c4f2ff', emit=4.5)
    TEAR = mat('BubbleTear', '#9fe0ff', emit=1.5, rough=0.05)

    R = 0.42 * sc
    C = V(0, 0, 0.07 * sc + R * 0.93)
    body = Part('Body', C, None, jit=0.0)
    N = 9
    prof = []
    for i in range(N + 1):
        th = pi * i / N
        prof.append((C.z - R * 0.93 * math.cos(th), R * math.sin(th)))
    # iridescent swirl: diagonal colour bands
    body.lathe(prof, FILMS[0], sides=16, fm=lambda i, k: FILMS[((int(k) + 2 * i) // 4) % 4])

    def sp(x, z, out=0.0):
        """point on the front of the bubble at (x, z) relative to C, pushed out along the normal"""
        y = -math.sqrt(max(0.0, R * R - x * x - (z / 0.93) ** 2))
        n = V(x, y, z / 0.93).normalized()
        return C + V(x, y, z) + n * out, n
    # window reflections
    p, n = sp(-0.2 * sc, 0.2 * sc, 0.004)
    body.ico(p, (0.05 * sc, 0.03 * sc, 0.08 * sc), SHEEN, sub=1, rot=(0, rad(-30), 0), j=0.0)
    p, n = sp(-0.27 * sc, 0.08 * sc, 0.004)
    body.ico(p, (0.025 * sc, 0.03 * sc, 0.035 * sc), SHEEN, sub=1, j=0.0)
    body.ico(C + V(0.12, 0.25, 0.28) * sc, (0.06 * sc, 0.06 * sc, 0.04 * sc), SHEEN, sub=1, j=0.0)

    hd = Part('Head', C + V(0, -R, 0), body, jit=0.0)
    if big:
        for s in (1, -1):
            p, n = sp(0.12 * s * sc, 0.06 * sc, 0.0)
            hd.ico(p, (0.055 * sc, 0.02 * sc, 0.07 * sc), INK, sub=1)
            q, n = sp(0.11 * s * sc, 0.045 * sc, 0.012 * sc)
            hd.ico(q, (0.024 * sc, 0.01 * sc, 0.03 * sc), EYE, sub=1)
            # sad brows: inner ends raised
            a, n1 = sp(0.05 * s * sc, 0.17 * sc, 0.008)
            b, n2 = sp(0.17 * s * sc, 0.12 * sc, 0.008)
            hd.bar(a, b, 0.012 * sc, INK, sides=4)
        mouth = [sp(x * sc, z * sc, 0.006)[0] for x, z in ((-0.1, -0.16), (-0.05, -0.125), (0.0, -0.115), (0.05, -0.125),
                                                           (0.1, -0.16))]
        hd.loft(mouth, [0.012 * sc] * 5, INK, sides=4)
        # a tear running down one cheek
        t0, n = sp(0.15 * sc, -0.02 * sc, 0.01)
        t1, n = sp(0.16 * sc, -0.1 * sc, 0.016)
        hd.loft([t0, t1], [0.008 * sc, 0.014 * sc], TEAR, sides=5, j=0.0)
        hd.ico(t1 + V(0, 0, -0.012 * sc), 0.018 * sc, TEAR, sub=1, j=0.0)
    else:
        for s in (1, -1):
            p, n = sp(0.1 * s * sc, 0.06 * sc, 0.0)
            hd.ico(p, (0.04 * sc, 0.016 * sc, 0.045 * sc), INK, sub=1)
            q, n = sp(0.1 * s * sc, 0.06 * sc, 0.012 * sc)
            hd.ico(q, (0.018 * sc, 0.008 * sc, 0.02 * sc), EYE, sub=1)
        p, n = sp(0.0, -0.1 * sc, 0.004)
        hd.ico(p, (0.03 * sc, 0.012 * sc, 0.022 * sc), INK, sub=1)          # small 'o' mouth

    sd = Part('Suds', V(0, 0, 0.05 * sc), body, jit=0.004 * sc)
    rng = random.Random(17 if big else 23)
    n = 18 if big else 12
    for i in range(n):
        a = 2 * pi * i / n + rng.uniform(-0.15, 0.15)
        rr = R * (0.62 if i % 2 else 0.86) * rng.uniform(0.92, 1.05)
        r = rng.uniform(0.045, 0.075) * sc * (1.25 if i % 2 else 1.0)
        sd.ico(V(math.cos(a) * rr, math.sin(a) * rr, r * 0.55), (r, r, r * 0.8), SUDS if i % 4 else SUDS2, sub=1,
               rot=(0, 0, a))
    for i in range(4 if big else 2):
        a = 2 * pi * i / 4 + 0.6
        r = rng.uniform(0.03, 0.05) * sc
        sd.ico(V(math.cos(a) * R * 1.05, math.sin(a) * R * 1.05, rng.uniform(0.05, 0.3) * sc), r, FILMS[i % 4], sub=1,
               j=0.0)


def m_bigbubble():
    _bubble(1.0, True)


def m_midbubble():
    _bubble(0.7, False)


# ============================================================================
# 冷热水龙头 faucet_cold / faucet_hot — bathroom mechanic boss that switches modes:
# an old brass bath tap on a pipe stub, the spout a nose, the handle-cap its hat
# ============================================================================
def _faucet(hot):
    BRASS = mat('TapBrass', '#5c4823', rough=0.4)
    BRASS2 = mat('TapBrassDark', '#382b15', rough=0.45)
    VERD = mat('TapVerdigris', '#3d6658', rough=0.8)
    IRON = mat('PipeIron', '#2a2828', rough=0.6)
    RUST = mat('PipeRust', '#4a2e1e', rough=0.9)
    VOID = mat('FaceVoid', '#050405')
    PORC = mat('TapPorcelain', '#c9c4b6', rough=0.3)
    if hot:
        CAP = mat('TapCapRed', '#9a2a22', rough=0.35)
        EYE = mat('EyeTapOrange', '#ff9a3a', emit=5.0)
        GLOW = mat('TapGlowHot', '#ff6a1e', emit=5.0)
        HEAT = mat('TapBrassScorched', '#5a2a1a', rough=0.5)
        STEAM = mat('SteamWhite', '#cfd7dd', alpha=0.3, rough=0.3)
    else:
        CAP = mat('TapCapBlue', '#27508a', rough=0.35)
        EYE = mat('EyeTapIce', '#9fe8ff', emit=5.0)
        FROST = mat('TapFrost', '#8fb4c6', emit=0.3, rough=0.3)
        ICE = mat('TapIcicle', '#a6d6ee', emit=0.8, rough=0.1)
        DROP = mat('WaterDrop', '#8ec9ef', alpha=0.6, rough=0.05)

    body = Part('Body', (0, 0, 0.3), None, jit=0.003)
    # floor flange and a riser pipe with a hex union
    body.lathe([(0.0, 0.14), (0.025, 0.14), (0.04, 0.1), (0.045, 0.065)], IRON, sides=10, cap0=False)
    for a in range(4):
        t = rad(45 + 90 * a)
        body.ico(V(math.cos(t) * 0.115, math.sin(t) * 0.115, 0.03), 0.014, IRON, sub=0, j=0.0)
    body.lathe([(0.04, 0.055), (0.3, 0.055)], IRON, sides=8, cap0=False, cap1=False)
    body.lathe([(0.13, 0.075), (0.19, 0.075)], BRASS2, sides=6)
    body.ico(V(0.04, -0.05, 0.08), (0.03, 0.02, 0.05), RUST, sub=1, j=0.004)
    # a capped pipe stub going off backwards
    body.loft([V(0, 0.0, 0.22), V(0, 0.14, 0.22)], [0.04, 0.04], IRON, sides=8)
    body.loft([V(0, 0.14, 0.22), V(0, 0.18, 0.22)], [0.052, 0.052], BRASS2, sides=6)
    # the tap body: a bulbous brass head with eyes under a heavy brow
    tap = [(0.28, 0.07), (0.3, 0.12), (0.36, 0.165), (0.46, 0.17), (0.54, 0.14), (0.59, 0.09), (0.62, 0.065)]
    if hot:
        body.lathe(tap, BRASS, sides=10, fm=lambda i, k: HEAT if i <= 1 or (i == 2 and int(k) % 2 == 0) else BRASS)
    else:
        body.lathe(tap, BRASS, sides=10)
    for (a, z, r) in ((-40, 0.36, 0.05), (130, 0.47, 0.06), (230, 0.4, 0.04)):
        t = rad(a)
        body.ico(V(math.cos(t) * 0.15, math.sin(t) * 0.15, z), (r * 0.8, r * 0.8, r * 0.5), VERD, sub=1, j=0.003)
    for s in (1, -1):
        body.ico(V(0.06 * s, -0.145, 0.49), (0.04, 0.02, 0.03), VOID, sub=1, j=0.0)
        body.ico(V(0.06 * s, -0.158, 0.49), (0.022, 0.009, 0.018), EYE, sub=1, j=0.0)
        body.bar(V(0.015 * s, -0.16, 0.535 if hot else 0.525), V(0.11 * s, -0.135, 0.515 if hot else 0.54), 0.014,
                 BRASS2, sides=4)
    if hot:
        # glowing heat seams up the bowl
        for kk in range(6):
            t = rad(60 * kk + 20)
            d = V(math.cos(t), math.sin(t), 0)
            body.loft([d * 0.125 + V(0, 0, 0.3), d * 0.168 + V(0, 0, 0.36), d * 0.172 + V(0, 0, 0.42)],
                      [0.007, 0.006, 0.0], GLOW, sides=3, j=0.0)
    else:
        # frost on the shoulders, icicles round the lower bowl
        for (a, z) in ((-120, 0.55), (-60, 0.56), (40, 0.55), (160, 0.57)):
            t = rad(a)
            body.ico(V(math.cos(t) * 0.12, math.sin(t) * 0.12, z), (0.05, 0.05, 0.02), FROST, sub=1, j=0.004)
        for kk in range(8):
            t = rad(45 * kk + 10)
            p = V(math.cos(t) * 0.13, math.sin(t) * 0.13, 0.31)
            body.cone(p, p + V(0, 0, -0.05 - 0.03 * ((kk * 5) % 3)), 0.016, ICE, sides=4, j=0.0)

    sp = Part('Spout', (0, -0.14, 0.42), body, jit=0.002)
    spts = [V(0, -0.1, 0.42), V(0, -0.22, 0.445), V(0, -0.3, 0.41), V(0, -0.33, 0.3)]
    sp.loft(spts, [0.06, 0.05, 0.045, 0.045], BRASS, sides=8, cap0=False, cap1=True,
            cap_mat=GLOW if hot else VOID)
    sp.torus(V(0, -0.33, 0.3), 0.048, 0.012, BRASS2, axis='Z', segs=8, sides=4)
    sp.lathe([(0.39, 0.068, 0.068, -0.1), (0.45, 0.068, 0.068, -0.1)], BRASS2, sides=8, cap0=False, cap1=False,
             pfn=_rotp((0, -0.1, 0.42), (rad(80), 0, 0)))
    if hot:
        sp.lathe([(0.296, 0.032), (0.3, 0.04)], GLOW, sides=8, center=(0, -0.33, 0), cap0=True, cap1=False, j=0.0)
        sp.torus(V(0, -0.33, 0.292), 0.05, 0.008, GLOW, axis='Z', segs=8, sides=3, j=0.0)
        sp.loft([V(0.0, -0.33, 0.28), V(0.0, -0.33, 0.22)], [0.01, 0.016], GLOW, sides=5, j=0.0)
        sp.ico(V(0.0, -0.33, 0.21), (0.022, 0.022, 0.026), GLOW, sub=1, j=0.0)
        st = Part('Steam', (0, -0.33, 0.28), sp, jit=0.006)
        for (p, r) in ((V(0.0, -0.36, 0.25), 0.03), (V(0.04, -0.4, 0.2), 0.04), (V(0.07, -0.44, 0.27), 0.045),
                       (V(0.11, -0.43, 0.36), 0.05), (V(-0.14, 0.02, 0.62), 0.04), (V(-0.18, 0.04, 0.7), 0.05),
                       (V(0.15, 0.06, 0.66), 0.035)):
            st.ico(p, r, STEAM, sub=1)
    else:
        dr = Part('Drip', (0, -0.33, 0.28), sp, jit=0.0)
        for (x, y, L) in ((0.03, -0.33, 0.07), (-0.025, -0.345, 0.1), (0.0, -0.31, 0.05)):
            dr.cone(V(x, y, 0.29), V(x, y, 0.29 - L), 0.012, ICE, sides=4)
        dr.loft([V(0.0, -0.33, 0.27), V(0.0, -0.33, 0.21)], [0.008, 0.014], DROP, sides=5)
        dr.ico(V(0.0, -0.33, 0.2), (0.022, 0.022, 0.026), DROP, sub=1)
        dr.ico(V(0.05, -0.34, 0.012), (0.08, 0.06, 0.008), FROST, sub=1)       # frozen puddle

    hn = Part('Handle', (0, 0, 0.62), body, jit=0.002)
    hn.lathe([(0.6, 0.035), (0.69, 0.03), (0.7, 0.045), (0.73, 0.045)], BRASS2, sides=8, cap0=False)
    for kk in range(4):
        t = rad(90 * kk + 45)
        d = V(math.cos(t), math.sin(t), 0)
        hn.loft([V(0, 0, 0.715), d * 0.09 + V(0, 0, 0.72), d * 0.14 + V(0, 0, 0.73)], [0.018, 0.015, 0.015], BRASS,
                sides=5)
        hn.ico(d * 0.15 + V(0, 0, 0.73), 0.025, BRASS, sub=1)
    hn.lathe([(0.73, 0.06), (0.76, 0.065), (0.79, 0.05), (0.81, 0.02)], CAP, sides=10)
    hn.lathe([(0.755, 0.067), (0.765, 0.067)], PORC, sides=10, cap0=False, cap1=False, j=0.0)
    hn.disc(V(0, 0, 0.812), V(0, 0, 1), 0.022, PORC, sides=6, j=0.0)
    if not hot:
        hn.ico(V(0.03, -0.02, 0.8), (0.05, 0.04, 0.012), FROST, sub=1, j=0.003)


def m_faucet_cold():
    _faucet(False)


def m_faucet_hot():
    _faucet(True)


# ============================================================================
# 盐罐 / 胡椒罐 salt + pepper — kitchen twin bosses: faceted glass shakers with perforated
# steel caps, little legs, arms on hips, angry eyes. Salt squat and white, pepper taller and black.
# ============================================================================
def _shaker(pepper):
    GLASS = mat('ShakerGlassEdge', '#9fb6bd', rough=0.1)
    EMPTY = mat('ShakerGlassEmpty', '#2a3438', rough=0.1)
    STEEL = mat('ShakerSteel', '#7c848a', rough=0.3)
    STEEL2 = mat('ShakerSteelDark', '#4c5358', rough=0.35)
    INK = mat('InkBlack', '#121014')
    if pepper:
        GRAIN = mat('PepperGrains', '#1d1a18', rough=1.0)
        GRAIN2 = mat('PepperGrit', '#4a3f34', rough=1.0)
        EYE = mat('EyePepperAmber', '#ffb43a', emit=5.0)
        H, Rb, fill, sides = 0.5, 0.13, 0.38, 8
    else:
        GRAIN = mat('SaltGrains', '#b5b0a4', rough=1.0)
        GRAIN2 = mat('SaltGrit', '#9a978e', rough=1.0)
        EYE = mat('EyeSaltRed', '#ff4a2e', emit=5.0)
        H, Rb, fill, sides = 0.42, 0.165, 0.33, 8
    z0 = 0.09
    prof = [(z0, Rb * 0.95), (z0 + 0.02, Rb), (fill, Rb * 1.02), (H - 0.06, Rb * 0.98), (H - 0.02, Rb * 0.8),
            (H, Rb * 0.62)]
    body = Part('Body', (0, 0, z0), None, jit=0.002)
    body.lathe(prof, GRAIN, sides=sides, phase=pi / sides,
               fm=lambda i, k: GLASS if i == 0 else (GRAIN if i == 1 else EMPTY))
    body.lathe([(z0 - 0.005, Rb * 0.97), (z0 + 0.025, Rb * 1.01)], GLASS, sides=sides, phase=pi / sides)   # thick base
    # glass edges catching the light
    for kk in range(sides):
        t = 2 * pi * kk / sides + pi / sides
        d = V(math.cos(t), math.sin(t), 0)
        body.bar(d * Rb * 1.01 + V(0, 0, z0 + 0.03), d * Rb * 0.99 + V(0, 0, H - 0.06), 0.006, GLASS, sides=3, j=0.0)
    # grains piled against the glass, specks of grit
    rng = random.Random(5 if pepper else 3)
    for i in range(9):
        t = rng.uniform(0, 2 * pi)
        z = rng.uniform(z0 + 0.05, fill - 0.02)
        body.ico(V(math.cos(t) * Rb * 1.02, math.sin(t) * Rb * 1.02, z), 0.012, GRAIN2, sub=0, j=0.0)
    # angry face on the front
    yF = -Rb * 1.02
    LINE = STEEL if pepper else INK            # pepper is black: draw its face in pale steel
    for s in (1, -1):
        body.ico(V(0.055 * s, yF, fill - 0.07), (0.035, 0.014, 0.028), STEEL2 if pepper else INK, sub=1, j=0.0)
        body.ico(V(0.055 * s, yF - 0.008, fill - 0.075), (0.022, 0.008, 0.017), EYE, sub=1, j=0.0)
        body.bar(V(0.015 * s, yF - 0.01, fill - 0.035), V(0.1 * s, yF - 0.005, fill - 0.005), 0.012, LINE, sides=4,
                 j=0.0)
    mz = fill - 0.14
    body.loft([V(-0.05, yF - 0.004, mz - 0.01), V(-0.02, yF - 0.008, mz + 0.008), V(0.02, yF - 0.008, mz + 0.008),
               V(0.05, yF - 0.004, mz - 0.01)], [0.008] * 4, LINE, sides=4, j=0.0)

    cap = Part('Cap', (0, 0, H), body, jit=0.002)
    cap.lathe([(H - 0.03, Rb * 0.66), (H + 0.01, Rb * 0.7), (H + 0.02, Rb * 0.68)], STEEL2, sides=12, cap0=False,
              cap1=False)
    cap.lathe([(H + 0.01, Rb * 0.7), (H + 0.04, Rb * 0.7), (H + 0.08, Rb * 0.55), (H + 0.105, Rb * 0.25),
               (H + 0.11, 0.0)], STEEL, sides=12)
    for z in (H - 0.015, H + 0.025):
        cap.lathe([(z, Rb * 0.71), (z + 0.008, Rb * 0.71)], STEEL2, sides=12, cap0=False, cap1=False, j=0.0)
    holes = [(0, 0)] + [(math.cos(2 * pi * i / 5 + 0.3) * 0.5, math.sin(2 * pi * i / 5 + 0.3) * 0.5) for i in range(5)]
    if not pepper:
        holes += [(math.cos(2 * pi * i / 4) * 0.85, math.sin(2 * pi * i / 4) * 0.85) for i in range(4)]
    for (u, w) in holes:
        x, y = u * Rb * 0.42, w * Rb * 0.42
        rr = (u * u + w * w) ** 0.5
        z = H + 0.11 - 0.035 * rr * rr - 0.01 * rr
        cap.ico(V(x, y, z + 0.002), (0.011, 0.011, 0.004), INK, sub=0, j=0.0)
    for (x, y, z) in ((0.0, -0.01, H + 0.14), (0.03, 0.0, H + 0.17), (-0.02, 0.01, H + 0.19), (0.01, -0.02, H + 0.22)):
        cap.ico(V(x, y, z), 0.011, GRAIN, sub=0, j=0.0)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(Rb * 0.98 * s, 0.0, fill - 0.04)
        arm = Part(nm, S, body, jit=0.002)
        E = S + V(0.09 * s, 0.02, -0.06)
        W = V(Rb * 1.04 * s, -0.02, z0 + 0.1)
        arm.loft([S, E, W], [0.014, 0.012, 0.012], INK, sides=4)              # hands on hips
        arm.ico(W + V(0.012 * s, 0, 0), (0.025, 0.028, 0.022), STEEL2, sub=1, j=0.002)
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.07 * s, 0.0, z0 + 0.01)
        leg = Part(nm, Hp, body, jit=0.002)
        leg.loft([Hp, Hp + V(0.015 * s, -0.01, -0.06)], [0.018, 0.016], INK, sides=5)
        leg.ico(Hp + V(0.018 * s, -0.03, -0.075), (0.035, 0.05, 0.022), STEEL2, sub=1, j=0.002)


def m_salt():
    _shaker(False)


def m_pepper():
    _shaker(True)


# ============================================================================
# 高压锅 cooker — kitchen countdown boss: a steel pressure cooker with a locked lid, a jiggling
# pressure valve, a red-hot gauge for an eye, handles for arms and stubby legs
# ============================================================================
def m_cooker():
    STEEL = mat('CookerSteel', '#454b50', rough=0.3)
    STEEL2 = mat('CookerSteelDark', '#2b2f33', rough=0.35)
    SCORCH = mat('CookerScorch', '#2a2220', rough=0.6)
    BAKE = mat('BakeliteBlack', '#141214', rough=0.5)
    BRASS = mat('BrassKitchen', '#6e5a2e', rough=0.45)
    GAUGE = mat('GaugeRedGlow', '#ff3a22', emit=4.0)
    GLOW = mat('SeamGlowOrange', '#ff7a2a', emit=4.5)
    DIAL = mat('GaugeFaceDark', '#2a0c0a')
    STEAM = mat('SteamWhite', '#cfd7dd', alpha=0.3, rough=0.3)
    EYE = mat('EyeKettleOrange', '#ffa53c', emit=4.5)

    body = Part('Body', (0, 0, 0.12), None, jit=0.003)
    prof = [(0.1, 0.2), (0.12, 0.235), (0.16, 0.25), (0.37, 0.255), (0.4, 0.26), (0.415, 0.255)]
    body.lathe(prof, STEEL, sides=14, fm=lambda i, k: SCORCH if i == 0 else STEEL)
    body.lathe([(0.135, 0.242), (0.175, 0.254)], SCORCH, sides=14, cap0=False, cap1=False, j=0.002)
    body.lathe([(0.25, 0.258), (0.27, 0.258)], STEEL2, sides=14, cap0=False, cap1=False, j=0.0)
    body.dent(V(-0.17, -0.18, 0.3), 0.09, 0.025, V(0.7, 0.7, 0))
    # pressure glowing out of the lid seam
    body.lathe([(0.4, 0.268), (0.432, 0.268)], GLOW, sides=14, cap0=False, cap1=False, j=0.0)
    # the gauge: a single red eye on the front, needle in the red
    G = V(0, -0.262, 0.3)
    body.loft([G + V(0, 0.03, 0), G + V(0, -0.02, 0)], [0.085, 0.085], BRASS, sides=12, cap0=False, cap1=False)
    body.torus(G + V(0, -0.022, 0), 0.08, 0.012, BRASS, axis='Y', segs=12, sides=4)
    body.disc(G + V(0, -0.018, 0), V(0, -1, 0), 0.072, DIAL, sides=12, j=0.0)
    body.disc(G + V(0, -0.02, 0.01), V(0, -1, 0), (0.06, 0.05), GAUGE, sides=10, j=0.0)
    body.bar(G + V(0, -0.026, -0.01), G + V(0.045, -0.026, 0.04), 0.006, BAKE, sides=3, j=0.0)
    body.ico(G + V(0, -0.028, -0.01), 0.012, BAKE, sub=0, j=0.0)
    for kk in range(7):
        t = rad(200 + 20 * kk)
        body.bar(G + V(math.cos(t) * 0.062, -0.024, math.sin(t) * -0.062 + 0.0),
                 G + V(math.cos(t) * 0.05, -0.024, math.sin(t) * -0.05), 0.003, BAKE, sides=3, j=0.0)
    # two small ember eyes squinting above the gauge
    for s in (1, -1):
        body.ico(V(0.12 * s, -0.222, 0.37), (0.03, 0.012, 0.014), BAKE, sub=1, j=0.0)
        body.ico(V(0.12 * s, -0.232, 0.37), (0.017, 0.006, 0.008), EYE, sub=1, j=0.0)
    # rivets
    for kk in range(10):
        t = 2 * pi * kk / 10
        body.ico(V(math.cos(t) * 0.258, math.sin(t) * 0.258, 0.39), 0.01, STEEL2, sub=0, j=0.0)

    lid = Part('Lid', (0, 0, 0.42), body, jit=0.003)
    lid.lathe([(0.432, 0.272), (0.44, 0.28), (0.445, 0.27), (0.47, 0.23), (0.5, 0.14), (0.515, 0.06)], STEEL,
              sides=14)
    for kk in range(6):                                                  # locking lugs
        t = 2 * pi * kk / 6 + 0.26
        lid.box(V(math.cos(t) * 0.28, math.sin(t) * 0.28, 0.42), (0.05, 0.05, 0.03), STEEL2,
                rot=(0, 0, t), j=0.001)
    # long locking handle on the lid, lined up with the right arm
    lid.loft([V(-0.2, 0.0, 0.47), V(-0.33, 0.0, 0.47), V(-0.42, 0.0, 0.46)], [(0.025, 0.035), (0.022, 0.03),
             (0.02, 0.026)], BAKE, sides=6)
    lid.box(V(-0.29, 0.0, 0.49), (0.04, 0.02, 0.02), BRASS, j=0.0)       # lock button
    vl = Part('Valve', (0, 0, 0.515), lid, jit=0.002)
    vl.lathe([(0.505, 0.025), (0.55, 0.018)], STEEL2, sides=8, cap0=False)
    vl.lathe([(0.55, 0.045), (0.58, 0.05), (0.615, 0.045), (0.63, 0.02)], BAKE, sides=10)
    vl.lathe([(0.575, 0.052), (0.59, 0.052)], BRASS, sides=10, cap0=False, cap1=False, j=0.0)
    for (p, r) in ((V(0.02, 0.0, 0.67), 0.03), (V(0.05, 0.01, 0.72), 0.04), (V(0.02, 0.02, 0.79), 0.035)):
        vl.ico(p, r, STEAM, sub=1)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.25 * s, 0.0, 0.36)
        arm = Part(nm, S, body, jit=0.003)
        arm.box(S + V(0.015 * s, 0, 0), (0.04, 0.07, 0.05), STEEL2, j=0.0)
        if s > 0:
            pts = [S + V(0.02 * s, 0, 0), S + V(0.12 * s, -0.02, 0.0), S + V(0.2 * s, -0.05, -0.06),
                   S + V(0.22 * s, -0.08, -0.14)]
        else:
            pts = [S + V(0.02 * s, 0, 0), S + V(0.12 * s, 0.0, 0.04), S + V(0.2 * s, 0.0, 0.06)]
        arm.loft(pts, [(0.024, 0.032)] * len(pts), BAKE, sides=6)
        arm.ico(pts[-1], (0.035, 0.035, 0.03), BAKE, sub=1)
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.12 * s, -0.02, 0.11)
        leg = Part(nm, Hp, body, jit=0.003)
        leg.loft([Hp, Hp + V(0.02 * s, -0.02, -0.07)], [0.035, 0.032], BAKE, sides=6)
        leg.ico(Hp + V(0.02 * s, -0.05, -0.085), (0.05, 0.065, 0.028), BAKE, sub=1)


# ============================================================================
# 旧行李箱 trunk — attic boss: an old steamer trunk on brass feet, its lid a mouth full of
# nail teeth, leather straps, faded travel stickers, an old sock for a tongue, junk peeking out
# ============================================================================
def m_trunk():
    from mathutils import Matrix
    LEATHER = mat('TrunkLeather', '#2c1c13', rough=0.85)
    LEATHER2 = mat('TrunkLeatherDark', '#1c110b', rough=0.9)
    SLAT = mat('TrunkSlatWood', '#3a2819', rough=0.85)
    STRAP = mat('TrunkStrap', '#1e1410', rough=0.8)
    BRASS = mat('BrassDull', '#8a6a2c', rough=0.5)
    VOID = mat('FaceVoid', '#050405')
    TOOTH = mat('NailTooth', '#8e8a80', rough=0.4)
    EYE = mat('EyeTrunkYellow', '#ffd25a', emit=5.0)
    ST1 = mat('StickerRed', '#6a2a24', rough=0.9)
    ST2 = mat('StickerCream', '#9a8c6a', rough=0.9)
    ST3 = mat('StickerTeal', '#2d4c4a', rough=0.9)
    SOCK = mat('SockRed', '#6a2224', rough=0.95)
    SOCK2 = mat('SockCream', '#a89c80', rough=0.95)
    DOLL = mat('DollPorcelain', '#a89a8c', rough=0.5)

    W, D, Z0, Z1 = 0.72, 0.44, 0.06, 0.37
    body = Part('Body', (0, 0, 0.2), None, jit=0.004)
    body.box(V(0, 0, (Z0 + Z1) / 2), (W, D, Z1 - Z0), LEATHER)
    for z in (0.12, 0.3):                                               # wooden slats round the box
        body.box(V(0, 0, z), (W + 0.012, D + 0.012, 0.04), SLAT, j=0.002)
    for sx in (1, -1):
        for sy in (1, -1):
            for z in (Z0 + 0.03, Z1 - 0.03):
                body.box(V(sx * W / 2, sy * D / 2, z), (0.07, 0.07, 0.07), BRASS, j=0.003)
            body.ico(V(sx * (W / 2 - 0.04), sy * (D / 2 - 0.04), 0.03), (0.04, 0.04, 0.03), BRASS, sub=1, j=0.002)
    for x in (-0.2, 0.2):                                               # straps down the front and back
        for sy in (1, -1):
            body.box(V(x, sy * (D / 2 + 0.008), (Z0 + Z1) / 2), (0.06, 0.012, Z1 - Z0), STRAP, j=0.001)
    for x in (-0.2, 0.2):
        body.box(V(x, -D / 2 - 0.016, Z1 - 0.06), (0.075, 0.012, 0.05), BRASS, j=0.001)     # buckles
    body.box(V(0, -D / 2 - 0.012, Z1 - 0.04), (0.08, 0.016, 0.06), BRASS, j=0.001)           # lock plate
    body.ico(V(0, -D / 2 - 0.022, Z1 - 0.05), (0.012, 0.006, 0.016), VOID, sub=0, j=0.0)
    # faded travel stickers
    body.disc(V(-W / 2 - 0.004, 0.05, 0.22), V(-1, 0, 0), 0.08, ST1, sides=10, j=0.0)
    body.disc(V(-W / 2 - 0.006, 0.05, 0.22), V(-1, 0, 0), 0.05, ST2, sides=10, j=0.0)
    body.box(V(0.08, -D / 2 - 0.003, 0.2), (0.14, 0.004, 0.09), ST2, rot=(0, rad(-8), 0), j=0.0)
    body.box(V(0.08, -D / 2 - 0.005, 0.2), (0.1, 0.004, 0.02), ST1, rot=(0, rad(-8), 0), j=0.0)
    body.box(V(W / 2 + 0.003, -0.08, 0.18), (0.004, 0.1, 0.1), ST3, rot=(rad(45), 0, 0), j=0.0)
    body.box(V(-0.3, -D / 2 - 0.004, 0.13), (0.09, 0.004, 0.06), ST3, rot=(0, rad(6), 0), j=0.0)
    # dark inside, eyes glowing in it, nail teeth along the rim
    body.box(V(0, 0.0, Z1 + 0.004), (W - 0.06, D - 0.06, 0.012), VOID, j=0.0)
    for s in (1, -1):
        body.ico(V(0.12 * s, 0.03, Z1 + 0.06), (0.04, 0.02, 0.03), EYE, sub=1, j=0.0)
    for kk in range(9):
        x = -0.28 + 0.07 * kk
        body.cone(V(x, -D / 2 + 0.03, Z1), V(x, -D / 2 + 0.03, Z1 + 0.05 + 0.015 * (kk % 2)), 0.014, TOOTH, sides=3)
    # junk: a doll arm reaching out, a book, a tin
    arm = [V(0.26, 0.05, Z1), V(0.3, 0.0, Z1 + 0.12), V(0.34, -0.03, Z1 + 0.22)]
    body.loft(arm, [0.022, 0.018, 0.016], DOLL, sides=5)
    body.ico(arm[-1] + V(0.01, -0.01, 0.03), (0.022, 0.016, 0.03), DOLL, sub=1)
    body.box(V(-0.22, 0.08, Z1 + 0.06), (0.14, 0.05, 0.18), ST3, rot=(rad(15), rad(-20), 0), j=0.003)
    body.box(V(-0.22, 0.05, Z1 + 0.06), (0.13, 0.01, 0.17), ST2, rot=(rad(15), rad(-20), 0), j=0.0)
    body.lathe([(Z1, 0.04), (Z1 + 0.1, 0.04)], TOOTH, sides=8, center=(-0.05, 0.12, 0),
               pfn=_rotp((-0.05, 0.12, Z1), (rad(20), rad(15), 0)))
    # an old striped sock lolling out over the front like a tongue
    sock = [V(0.02, -0.12, Z1 + 0.01), V(0.03, -D / 2 - 0.02, Z1 + 0.02), V(0.04, -D / 2 - 0.05, Z1 - 0.08),
            V(0.03, -D / 2 - 0.05, Z1 - 0.18), V(-0.02, -D / 2 - 0.09, Z1 - 0.22)]
    body.loft(sock, [(0.05, 0.02), (0.05, 0.02), (0.045, 0.02), (0.045, 0.022), (0.04, 0.03)], SOCK, sides=6,
              fm=lambda i, k: SOCK2 if i % 2 else SOCK)

    # the lid: domed, hinged at the back, opened like a jaw
    hinge = V(0, D / 2, Z1)
    lid = Part('Lid', hinge, body, jit=0.004)
    arc = []
    for i in range(7):
        a = pi * i / 6
        arc.append((-math.cos(a) * D / 2, Z1 + 0.012 + math.sin(a) * 0.12))
    ring = [V(0, y, z) for y, z in arc]
    lid.rings([[p + V(-W / 2, 0, 0) for p in ring], [p + V(W / 2, 0, 0) for p in ring]], LEATHER, cap0=True,
              cap1=True, closed=True, fm=lambda i, k: LEATHER if k < 6 else LEATHER2, cap_mat=LEATHER2)
    for x in (-0.2, 0.2):                                                 # straps over the dome
        lid.loft([V(x, y * 1.03, (z - Z1) * 1.08 + Z1) for y, z in arc], [(0.03, 0.007)] * 7, STRAP, sides=4,
                 cap0=True, cap1=True)
    for x in (-W / 2, W / 2):
        lid.rings([[V(x + (0.006 if x > 0 else -0.006), y * 1.04, (z - Z1) * 1.1 + Z1) for y, z in arc[:4]],
                   [V(x + (0.006 if x > 0 else -0.006), y * 0.7, (z - Z1) * 0.7 + Z1) for y, z in arc[:4]]], BRASS,
                  closed=False)
    lid.box(V(0, -D / 2 - 0.01, Z1 + 0.03), (0.07, 0.016, 0.05), BRASS, j=0.001)           # broken hasp
    lid.torus(V(0, 0.02, Z1 + 0.15), 0.06, 0.012, STRAP, axis='Y', segs=8, sides=4, sa=1.0, sb=0.4)   # handle
    lid.disc(V(0.18, -0.08, Z1 + 0.118), V(0, -0.5, 1), 0.06, ST2, sides=8, j=0.0)
    lid.disc(V(0.18, -0.08, Z1 + 0.121), V(0, -0.5, 1), 0.035, ST1, sides=8, j=0.0)
    for kk in range(8):                                                   # upper teeth
        x = -0.245 + 0.07 * kk
        lid.cone(V(x, -D / 2 + 0.03, Z1 + 0.012), V(x, -D / 2 + 0.03, Z1 - 0.04 - 0.012 * (kk % 2)), 0.014, TOOTH,
                 sides=3)
    lid.xf(lid.bm.verts[:], Matrix.Rotation(rad(-38), 3, 'X'), hinge)


# ============================================================================
# 阁楼鼠王 ratking — attic flee boss: a big mangy rat in a paper crown, a stolen sock in its
# teeth, long tail, stretched low and fast
# ============================================================================
def m_ratking():
    FUR = mat('RatFur', '#2b2420', rough=0.95)
    FUR2 = mat('RatFurDark', '#1a1512', rough=0.95)
    BELLY = mat('RatBelly', '#4a3e34', rough=0.95)
    SKIN = mat('RatSkinPink', '#7a5a56', rough=0.7)
    TAIL = mat('RatTail', '#5e4842', rough=0.7)
    TOOTH = mat('RatTooth', '#c0a85a', rough=0.5)
    EYE = mat('EyeRatRed', '#ff3a2a', emit=5.0)
    INK = mat('InkBlack', '#121014')
    PAPER = mat('CrownNewsprint', '#7a7260', rough=0.9)
    PAPER2 = mat('CrownGilt', '#7a5e26', rough=0.6)
    SOCK = mat('SockBlue', '#34406a', rough=0.95)
    SOCK2 = mat('SockCream', '#a89c80', rough=0.95)

    body = Part('Body', (0, 0.05, 0.2), None, jit=0.008)
    body.ico(V(0, 0.06, 0.2), (0.16, 0.28, 0.14), FUR, sub=2)
    body.ico(V(0, 0.2, 0.2), (0.15, 0.14, 0.13), FUR, sub=1, j=0.01)            # haunches
    body.ico(V(0, -0.02, 0.1), (0.11, 0.2, 0.06), BELLY, sub=1, j=0.006)
    # mangy tufts along the spine
    for i in range(7):
        y = -0.14 + 0.065 * i
        z = 0.33 - 0.25 * (y / 0.3) ** 2 * 0.3
        b = V(0.01 * ((i % 3) - 1), y, z)
        body.cone(b, b + V(0.02 * ((i % 2) * 2 - 1), 0.07, 0.04), 0.022, FUR2, sides=3, j=0.003)
    for (p, r) in ((V(0.13, 0.08, 0.25), 0.04), (V(-0.12, -0.02, 0.27), 0.035)):        # bald patches
        body.ico(p, (r, r * 1.3, r * 0.6), SKIN, sub=1, j=0.004)

    hd = Part('Head', (0, -0.2, 0.25), body, jit=0.005)
    hd.loft([V(0, -0.17, 0.25), V(0, -0.28, 0.24), V(0, -0.38, 0.2), V(0, -0.46, 0.16)],
            [(0.12, 0.11), (0.1, 0.09), (0.06, 0.055), (0.02, 0.02)], FUR, sides=8)
    hd.ico(V(0, -0.475, 0.155), 0.022, SKIN, sub=1)                               # nose
    for s in (1, -1):
        hd.ico(V(0.055 * s, -0.33, 0.27), (0.022, 0.018, 0.018), INK, sub=1, j=0.0)
        hd.ico(V(0.058 * s, -0.342, 0.272), (0.013, 0.01, 0.012), EYE, sub=1, j=0.0)
        # ears: torn discs
        E = V(0.08 * s, -0.22, 0.34)
        hd.ico(E, (0.05, 0.012, 0.055), SKIN, sub=1, rot=(0, rad(-25 * s), rad(-20 * s)), j=0.004)
        hd.ico(E + V(0, 0.01, 0), (0.06, 0.012, 0.065), FUR2, sub=1, rot=(0, rad(-25 * s), rad(-20 * s)), j=0.004)
        for kk in range(3):                                                         # whiskers
            b = V(0.025 * s, -0.43, 0.16 + 0.012 * kk)
            hd.bar(b, b + V(0.15 * s, -0.04 + 0.03 * kk, -0.02 + 0.02 * kk), 0.0025, TOOTH, sides=3, j=0.0)
    for s in (1, -1):
        hd.box(V(0.009 * s, -0.45, 0.115), (0.014, 0.008, 0.04), TOOTH, j=0.0)
    # the stolen sock, clamped in its teeth and dragging on the floor
    sock = [V(-0.02, -0.45, 0.12), V(0.05, -0.46, 0.09), V(0.11, -0.43, 0.04), V(0.14, -0.38, 0.015),
            V(0.17, -0.3, 0.012), V(0.15, -0.24, 0.012)]
    hd.loft(sock, [(0.03, 0.012), (0.032, 0.012), (0.034, 0.014), (0.03, 0.014), (0.032, 0.012), (0.03, 0.012)],
            SOCK, sides=6, fm=lambda i, k: SOCK2 if i in (1, 3) else SOCK)
    # paper crown, askew
    cr = Part('Crown', (0, -0.22, 0.34), hd, jit=0.002)
    zc = 0.335
    tilt = _rotp((0, -0.22, zc), (rad(-12), rad(14), 0))

    def zig(i, k, t, p):
        if i == 2:
            p = p + V(0, 0, 0.04 if k % 2 == 0 else -0.015)
        return tilt(i, k, t, p)
    cr.lathe([(zc, 0.07, 0.065), (zc + 0.035, 0.073, 0.068), (zc + 0.08, 0.085, 0.08)], PAPER, sides=10,
             center=(0, -0.22, 0), pfn=zig, cap0=False, cap1=False, fm=lambda i, k: PAPER2 if i == 0 else PAPER)
    for kk in range(0, 10, 2):
        t = 2 * pi * kk / 10
        cr.ico(tilt(0, 0, 0, V(math.cos(t) * 0.085, -0.22 + math.sin(t) * 0.08, zc + 0.125)), 0.01, PAPER2, sub=0,
               j=0.0)

    tl = Part('Tail', (0, 0.3, 0.15), body, jit=0.003)
    tp = [V(0, 0.3, 0.16), V(0.02, 0.42, 0.1), V(0.06, 0.56, 0.05), V(0.1, 0.7, 0.025), V(0.18, 0.82, 0.02),
          V(0.3, 0.88, 0.02), V(0.42, 0.86, 0.025), V(0.5, 0.78, 0.04)]
    tl.loft(tp, [0.035, 0.03, 0.025, 0.02, 0.016, 0.012, 0.008, 0.0], TAIL, sides=5,
            fm=lambda i, k: SKIN if i % 2 else TAIL)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.09 * s, -0.15, 0.15)
        arm = Part(nm, S, body, jit=0.003)
        P = S + V(0.04 * s, -0.12, -0.13)
        arm.loft([S, S + V(0.03 * s, -0.05, -0.08), P], [0.04, 0.03, 0.02], FUR, sides=5)
        arm.ico(P + V(0, -0.02, -0.005), (0.025, 0.035, 0.012), SKIN, sub=1, j=0.002)
        for kk in range(3):
            arm.cone(P + V((kk - 1) * 0.012, -0.045, -0.005), P + V((kk - 1) * 0.016, -0.07, -0.012), 0.005, TOOTH,
                     sides=3, j=0.0)
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.11 * s, 0.2, 0.17)
        leg = Part(nm, Hp, body, jit=0.004)
        K = Hp + V(0.04 * s, 0.05, -0.09)
        F = Hp + V(0.04 * s, 0.14, -0.16)
        leg.ico(Hp, (0.07, 0.1, 0.09), FUR, sub=1)
        leg.loft([Hp, K, F], [0.05, 0.035, 0.02], FUR, sides=5)
        leg.ico(F + V(0, -0.04, -0.005), (0.03, 0.06, 0.012), SKIN, sub=1, j=0.002)


# ============================================================================
# 结网的蛛后 spiderqueen — attic ward boss: a big dusty attic spider, pale bulbous abdomen,
# a crown of small red eyes, cobweb on its legs. Its egg sacs ward it.
# ============================================================================
def m_spiderqueen():
    GREY = mat('SpiderDustGrey', '#2e2b28', rough=0.95)
    GREY2 = mat('SpiderGreyPlate', '#45413b', rough=0.9)
    PALE = mat('SpiderPaleBelly', '#5e584e', rough=0.8)
    PALE2 = mat('SpiderPaleVein', '#403a32', rough=0.85)
    WEB = mat('CobwebGrey', '#b4b0a6', rough=0.9)
    FANG = mat('SpiderFang', '#5a2a24', rough=0.4)
    EYE = mat('EyeQueenRed', '#ff2a22', emit=5.0)
    INK = mat('InkBlack', '#121014')

    body = Part('Body', (0, -0.05, 0.34), None, jit=0.006)
    body.ico(V(0, -0.05, 0.34), (0.17, 0.19, 0.11), GREY, sub=2)
    body.ico(V(0, -0.06, 0.4), (0.11, 0.13, 0.05), GREY2, sub=1, j=0.004)
    for kk in range(6):                                                          # bristles
        t = 2 * pi * kk / 6
        b = V(math.cos(t) * 0.12, -0.05 + math.sin(t) * 0.13, 0.4)
        body.cone(b, b + V(math.cos(t) * 0.03, math.sin(t) * 0.03, 0.05), 0.008, GREY2, sides=3, j=0.0)

    hd = Part('Head', (0, -0.2, 0.36), body, jit=0.005)
    HC = V(0, -0.27, 0.37)
    hd.ico(HC, (0.11, 0.1, 0.09), GREY, sub=1)
    eyes = [(0.03, -0.09, 0.03, 0.02), (0.07, -0.075, 0.035, 0.016), (0.025, -0.07, 0.07, 0.013),
            (0.06, -0.05, 0.075, 0.011), (0.09, -0.04, 0.05, 0.01), (0.0, -0.085, 0.065, 0.012)]
    for (x, y, z, r) in eyes:
        for s in ((1, -1) if x else (1,)):
            hd.ico(HC + V(x * s, y, z), r, EYE, sub=1, j=0.0)
    for s in (1, -1):                                                            # chelicerae + fangs
        b = HC + V(0.04 * s, -0.08, -0.04)
        hd.loft([b, b + V(0.01 * s, -0.04, -0.06), b + V(0.0, -0.05, -0.1)], [0.03, 0.025, 0.018], GREY2, sides=5)
        hd.cone(b + V(0.0, -0.05, -0.1), b + V(-0.03 * s, -0.04, -0.15), 0.012, FANG, sides=4)
        hd.loft([b + V(0.04 * s, 0.0, 0.0), b + V(0.08 * s, -0.08, 0.02), b + V(0.06 * s, -0.12, -0.06)],
                [0.015, 0.012, 0.008], GREY, sides=4)                             # pedipalps

    ab = Part('Abdomen', (0, 0.12, 0.38), body, jit=0.008)
    AC = V(0, 0.36, 0.46)
    ab.ico(AC, (0.27, 0.32, 0.26), PALE, sub=2)
    ab.bar(V(0, 0.1, 0.37), V(0, 0.16, 0.4), 0.06, GREY, sides=6)
    # dark markings down the back: a skull-like blot and chevrons
    ab.ico(AC + V(0, -0.12, 0.21), (0.08, 0.06, 0.03), GREY, sub=1, j=0.004)
    for s in (1, -1):
        ab.ico(AC + V(0.03 * s, -0.17, 0.2), (0.02, 0.015, 0.015), PALE2, sub=0, j=0.0)
    for i, (y, z, w) in enumerate(((0.02, 0.255, 0.1), (0.1, 0.24, 0.11), (0.18, 0.2, 0.1), (0.25, 0.14, 0.08))):
        for s in (1, -1):
            ab.bar(AC + V(0, y, z), AC + V(w * s, y + 0.05, z - 0.04), 0.014, GREY, sides=3, j=0.002)
    for (p, r) in ((V(0.2, 0.0, 0.1), 0.06), (V(-0.18, 0.1, 0.05), 0.07), (V(0.1, 0.2, -0.12), 0.05)):
        ab.ico(AC + p, (r, r, r * 0.5), PALE2, sub=1, j=0.006)
    ab.loft([AC + V(0, 0.3, -0.04), AC + V(0, 0.34, -0.06), AC + V(0, 0.36, -0.09)], [0.04, 0.03, 0.0], GREY, sides=5)
    # cobweb strands draped over the abdomen and trailing
    for (a, b, c) in ((V(-0.22, 0.2, 0.55), V(0.0, 0.4, 0.74), V(0.24, 0.45, 0.55)),
                      (V(-0.2, 0.55, 0.4), V(0.05, 0.62, 0.5), V(0.18, 0.5, 0.62)),
                      (V(0.0, 0.66, 0.4), V(0.04, 0.8, 0.2), V(0.02, 0.86, 0.01))):
        ab.loft([a, b, c], [0.004, 0.004, 0.003], WEB, sides=3, j=0.0)

    legs = [(-0.14, 0.1, (0.3, -0.34, 0.64), (0.44, -0.48, 0.0)),
            (-0.08, 0.13, (0.37, -0.16, 0.66), (0.56, -0.2, 0.0)),
            (-0.02, 0.13, (0.37, 0.05, 0.64), (0.56, 0.13, 0.0)),
            (0.04, 0.1, (0.29, 0.22, 0.6), (0.42, 0.42, 0.0))]
    n = 1
    for (y, x, K, F) in legs:
        for s in (1, -1):
            Hp = V(x * s, y, 0.33)
            Kp = V(K[0] * s, K[1], K[2])
            Fp = V(F[0] * s, F[1], F[2])
            A = Kp.lerp(Fp, 0.5) + V(0.05 * s, 0, 0.05)
            leg = Part('Leg_%d' % n, Hp, body, jit=0.003)
            leg.loft([Hp, Kp, A, Fp], [0.032, 0.024, 0.016, 0.0], GREY, sides=5)
            leg.ico(Kp, 0.03, GREY2, sub=1, j=0.0)
            leg.loft([Kp.lerp(A, 0.15), Kp.lerp(A, 0.32)], [0.026, 0.022], PALE2, sides=5, j=0.001)
            for t in (0.3, 0.6):
                p = Hp.lerp(Kp, t)
                leg.cone(p, p + V(0.02 * s, 0.0, 0.035), 0.006, GREY2, sides=3, j=0.0)
            if n in (1, 4, 6):                                                  # web caught on the leg
                leg.loft([Kp + V(0, 0, 0.02), A.lerp(Fp, 0.3), Fp + V(0.06 * s, 0.04, 0.0)], [0.003] * 3, WEB, sides=3,
                         j=0.0)
            n += 1


# ============================================================================
# 卵囊 eggsac — target object (spider queen ward): a lumpy silk pouch stuck to the floor by
# threads, eggs glowing faintly through the silk, a broken thread rising from the top
# ============================================================================
def m_eggsac():
    SILK = mat('SilkPouch', '#7a7468', rough=0.9)
    SILK2 = mat('SilkShadow', '#655f54', rough=0.9)
    WEB = mat('CobwebGrey', '#b4b0a6', rough=0.9)
    EGG = mat('EggGlowSickly', '#e6c85a', emit=3.5)
    DUST = mat('AtticDust', '#4a4540', rough=1.0)

    body = Part('Body', (0, 0, 0.02), None, jit=0.004)
    body.ico(V(0, 0, 0.01), (0.26, 0.24, 0.02), DUST, sub=1, j=0.01)
    for kk in range(7):                                                          # anchor threads
        t = 2 * pi * kk / 7 + 0.3
        d = V(math.cos(t), math.sin(t), 0)
        body.loft([d * 0.12 + V(0, 0, 0.18), d * 0.24 + V(0, 0, 0.06), d * 0.34 + V(0, 0, 0.004)], [0.005, 0.004, 0.003],
                  WEB, sides=3, j=0.0)

    sac = Part('Sac', (0, 0, 0.04), body, jit=0.006)
    prof = [(0.03, 0.0), (0.05, 0.09), (0.12, 0.17), (0.24, 0.215), (0.38, 0.21), (0.5, 0.165), (0.6, 0.1),
            (0.67, 0.05), (0.72, 0.02)]

    def lumpy(i, k, t, p):
        if 0 < i < len(prof) - 1:
            f = 1.0 + 0.09 * math.sin(3 * t + i * 1.7) + 0.05 * math.sin(5 * t + 0.4 * i)
            p = V(p.x * f, p.y * f, p.z)
        return p
    sac.lathe(prof, SILK, sides=10, pfn=lumpy, fm=lambda i, k: SILK2 if (i + int(k)) % 5 == 0 else SILK)

    def r_at(z):
        return interp([(a, b) for a, b in prof], z)
    # silk wrapping bands, slanted
    for (zc, tilt, ph) in ((0.2, 0.08, 0.0), (0.36, -0.1, 1.0), (0.52, 0.06, 2.0)):
        pts = []
        for q in range(13):
            t = 2 * pi * q / 12 + ph
            z = zc + tilt * math.sin(t)
            r = r_at(z) * 1.02 + 0.006
            pts.append(V(math.cos(t) * r, math.sin(t) * r, z))
        sac.loft(pts, [0.008] * 13, SILK2, sides=3, j=0.0)
    # eggs glowing through gaps in the silk
    rng = random.Random(9)
    for i in range(14):
        t = 2 * pi * i / 14 * 3.0 + rng.uniform(-0.2, 0.2)
        z = 0.1 + 0.48 * i / 13
        r = r_at(z) * 1.0
        sac.ico(V(math.cos(t) * r, math.sin(t) * r, z), rng.uniform(0.028, 0.04), EGG, sub=1, j=0.0)
    # the broken thread it hung from
    sac.loft([V(0, 0, 0.7), V(0.01, 0.0, 0.8), V(-0.01, 0.01, 0.9)], [0.008, 0.006, 0.004], WEB, sides=3)
    for d in (V(0.03, 0, 0.03), V(-0.025, 0.01, 0.035)):
        sac.loft([V(-0.01, 0.01, 0.9), V(-0.01, 0.01, 0.9) + d], [0.003, 0.0], WEB, sides=3, j=0.0)


# ============================================================================
# 乌鸦 crow — backyard minion of the scarecrow: a small ragged crow, flying low
# ============================================================================
def m_crow():
    INK = mat('CrowInk', '#0f0e12', rough=0.6)
    INK2 = mat('CrowSheen', '#1d1c26', rough=0.75)
    BEAK = mat('CrowBeak', '#2e2a26', rough=0.5)
    EYE = mat('EyeCrowYellow', '#e8a818', emit=3.0)

    C = V(0, 0.0, 0.32)
    body = Part('Body', C, None, jit=0.006)
    body.ico(C, (0.085, 0.15, 0.085), INK, sub=1, rot=(rad(-12), 0, 0))
    body.ico(C + V(0, -0.06, -0.03), (0.07, 0.08, 0.07), INK2, sub=1, j=0.008)
    for i in range(6):                                                           # ragged body feathers
        y = -0.06 + 0.035 * i
        for s in (1, -1):
            b = C + V(0.06 * s, y, 0.0)
            _leaf(body, b, b + V(0.025 * s, 0.07, -0.04), V(0, 0, 1), 0.02, INK if (i + s) % 2 else INK2, fold=0.2)
    for s in (1, -1):                                                            # dangling talons
        b = C + V(0.03 * s, 0.03, -0.07)
        body.loft([b, b + V(0, 0.01, -0.1), b + V(0, -0.01, -0.16)], [0.008, 0.006, 0.006], BEAK, sides=3)
        for kk in range(3):
            body.cone(b + V(0, -0.01, -0.16), b + V(0.02 * (kk - 1), -0.05, -0.18), 0.004, BEAK, sides=3, j=0.0)

    hd = Part('Head', C + V(0, -0.12, 0.05), body, jit=0.004)
    H = C + V(0, -0.16, 0.08)
    hd.ico(H, (0.06, 0.07, 0.06), INK, sub=1)
    hd.loft([H + V(0, -0.05, 0.0), H + V(0, -0.11, -0.012), H + V(0, -0.16, -0.035)], [(0.022, 0.026),
            (0.012, 0.016), 0.0], BEAK, sides=4)
    for s in (1, -1):
        hd.ico(H + V(0.042 * s, -0.035, 0.015), (0.014, 0.014, 0.014), EYE, sub=1, j=0.0)
        hd.cone(H + V(0.02 * s, 0.03, 0.04), H + V(0.03 * s, 0.07, 0.08), 0.014, INK2, sides=3, j=0.002)   # crest

    tl = Part('Tail', C + V(0, 0.13, 0.0), body, jit=0.003)
    for kk in range(5):
        a = rad(-28 + 14 * kk)
        b = C + V(0, 0.12, 0.0)
        L = 0.15 if kk != 3 else 0.1
        tip = b + V(math.sin(a) * L, math.cos(a) * L, -0.05)
        _leaf(tl, b, tip, V(1, 0, 0), 0.025, INK if kk % 2 else INK2, fold=0.15)

    for s, nm in ((1, 'WingL'), (-1, 'WingR')):
        S = C + V(0.07 * s, -0.04, 0.04)
        wg = Part(nm, S, body, jit=0.004)
        out = V(1.0 * s, 0.15, 0.55).normalized()
        Wr = S + out * 0.17
        Tip = Wr + V(0.12 * s, 0.1, 0.05)
        wg.loft([S, Wr, Tip], [0.03, 0.022, 0.0], INK, sides=4)
        for kk in range(7):
            u = kk / 6
            b = S.lerp(Wr, min(1.0, u * 1.6)) if u < 0.6 else Wr.lerp(Tip, (u - 0.6) / 0.4)
            L = 0.12 + 0.1 * u
            if kk == 4:
                L *= 0.6                                                       # a missing feather
            tip = b + V(0.04 * s * u, 0.9, -0.25).normalized() * L
            _leaf(wg, b, tip, out, 0.024, INK if kk % 2 else INK2, fold=0.15)
        wg.rings([[S + V(0, 0.02, 0), Wr + V(0, 0.03, 0), Wr + V(0, 0.12, -0.03), S + V(0, 0.1, -0.03)]], INK,
                 cap1=True)


# ============================================================================
# 稻草人 scarecrow / scarecrow2 — backyard final boss, two phases:
#   1 on its pole, arms tied to the cross-bar, warded by its crows
#   2 off the pole on straw legs, burning
# ============================================================================
def _scarecrow(burning):
    WOOD = mat('PoleWood', '#3a2a1c', rough=0.9)
    SOIL = mat('SoilBlack', '#16110e', rough=1.0)
    ROPE = mat('TwineRope', '#6a5a3a', rough=0.95)
    VOID = mat('FaceVoid', '#050405')
    if burning:
        COAT = mat('CoatCharred', '#1a1612', rough=1.0)
        COAT2 = mat('CoatCharredDark', '#0e0c0a', rough=1.0)
        PATCH = mat('CoatPatchBurnt', '#2e1a14', rough=1.0)
        SACK = mat('BurlapCharred', '#2e2418', rough=1.0)
        SACK2 = mat('BurlapScorch', '#16100c', rough=1.0)
        STRAW = mat('StrawCharred', '#5a4a24', rough=0.95)
        STRAW2 = mat('StrawBurnt', '#2a2012', rough=0.95)
        HAT = mat('HatCharred', '#120e0c', rough=1.0)
        EYE = mat('EyeFireOrange', '#ff8a2a', emit=6.0)
        F1 = mat('FlameOrange', '#ff5410', emit=3.2)
        F2 = mat('FlameYellow', '#ff9a28', emit=4.0)
        EMBER = mat('EmberSpark', '#ffa040', emit=6.0)
    else:
        COAT = mat('CoatDrab', '#2c2b22', rough=0.95)
        COAT2 = mat('CoatDrabDark', '#1d1c16', rough=0.95)
        PATCH = mat('CoatPatchRed', '#4a2a22', rough=0.95)
        SACK = mat('Burlap', '#5a4a32', rough=1.0)
        SACK2 = mat('BurlapDark', '#3e3222', rough=1.0)
        STRAW = mat('StrawDull', '#7a6a32', rough=0.95)
        STRAW2 = mat('StrawDark', '#54481f', rough=0.95)
        HAT = mat('HatInk', '#1b181a', rough=0.95)
        EYE = mat('EyeScarecrowPale', '#ffd870', emit=4.0)

    zb = 0.6 if not burning else 0.62
    body = Part('Body', (0, 0, 0.95), None, jit=0.006)
    if not burning:
        body.bar(V(0, 0.04, -0.02), V(0, 0.04, 1.4), 0.035, WOOD, sides=6)
        body.bar(V(-0.52, 0.06, 1.2), V(0.52, 0.06, 1.2), 0.03, WOOD, sides=5)
        body.ico(V(0, 0.04, 0.02), (0.2, 0.18, 0.06), SOIL, sub=1, j=0.012)
        for kk in range(5):                                                       # straw dropped round the pole
            t = 2 * pi * kk / 5 + 0.4
            d = V(math.cos(t), math.sin(t), 0)
            body.bar(d * 0.1 + V(0, 0.04, 0.05), d * 0.26 + V(0.03, 0.04, 0.01), 0.008, STRAW, sides=3, j=0.0)
    hem = [0.0, 0.06, 0.02, 0.09, 0.0, 0.05, 0.1, 0.02, 0.07, 0.0, 0.08, 0.03]
    prof = [(zb, 0.25, 0.2), (zb + 0.25, 0.21, 0.17), (0.98, 0.19, 0.15), (1.12, 0.2, 0.15), (1.24, 0.18, 0.13),
            (1.3, 0.08, 0.07)]
    body.lathe(prof, COAT, sides=12, pfn=_curtain_pfn(0.014, 6, hem), cap0=False,
               fm=lambda i, k: PATCH if (i, int(k)) in ((1, 2), (3, 8)) else (COAT2 if int(k) % 3 == 0 else COAT))
    body.lathe([(0.93, 0.198, 0.158), (0.97, 0.198, 0.158)], ROPE, sides=12, cap0=False, cap1=False, j=0.002)
    # lapels and buttons
    for s in (1, -1):
        body.loft([V(0.04 * s, -0.15, 1.24), V(0.08 * s, -0.17, 1.12), V(0.05 * s, -0.16, 1.0)], [(0.04, 0.012)] * 3,
                  COAT2, sides=4)
    for z in (1.06, 0.84, 0.72):
        body.ico(V(0, -0.165 - (0.02 if z < 0.9 else 0), z), 0.016, ROPE, sub=0, j=0.0)
    # straw sticking out under the hem
    for kk in range(14):
        t = 2 * pi * kk / 14 + 0.1
        d = V(math.cos(t), math.sin(t), 0)
        b = V(d.x * 0.2, d.y * 0.16, zb + 0.06)
        body.cone(b, b + d * 0.05 + V(0, 0, -0.12 - 0.04 * (kk % 3)), 0.02, STRAW if kk % 2 else STRAW2, sides=3)
    if burning:
        for (a, z) in ((-70, 0.75), (-120, 1.0), (30, 0.9), (160, 0.7), (-20, 1.1)):         # burnt holes
            t = rad(a)
            p = V(math.cos(t) * 0.2, math.sin(t) * 0.16, z)
            body.ico(p, (0.045, 0.045, 0.04), VOID, sub=1, j=0.004)
            body.ico(p + V(math.cos(t), math.sin(t), 0) * 0.025, 0.02, EMBER, sub=1, j=0.002)
        for kk in range(7):                                                           # hem on fire
            t = 2 * pi * kk / 7 + 0.5
            _flame(body, V(math.cos(t) * 0.22, math.sin(t) * 0.18, zb + 0.03), 0.12 + 0.05 * (kk % 3), 0.03, F1, F2,
                   seed=kk)
        for s, nm in ((1, 'LegL'), (-1, 'LegR')):
            Hp = V(0.09 * s, 0.0, zb + 0.08)
            leg = Part(nm, Hp, body, jit=0.005)
            K = V(0.13 * s, -0.04, 0.34)
            F = V(0.15 * s, 0.0, 0.02)
            leg.loft([Hp, K, K.lerp(F, 0.3)], [0.065, 0.055, 0.05], COAT2, sides=6, cap1=False)
            leg.lathe([(0.28, 0.05), (0.31, 0.05)], ROPE, sides=6, center=(K.lerp(F, 0.25).x, K.lerp(F, 0.25).y, 0),
                      cap0=False, cap1=False)
            for kk in range(6):                                                   # straw shin, splayed foot
                t = 2 * pi * kk / 6
                o = V(math.cos(t) * 0.03, math.sin(t) * 0.03, 0)
                leg.loft([K.lerp(F, 0.2) + o, F + o * 1.4 + V(0, 0, 0.02), F + o * 2.6 + V(0, -0.06, -0.02)],
                         [0.014, 0.012, 0.0], STRAW if kk % 2 else STRAW2, sides=3)

    hd = Part('Head', (0, 0.0, 1.3), body, jit=0.006)
    HC = V(0, -0.01, 1.45)
    hd.ico(HC, (0.135, 0.125, 0.15), SACK, sub=2)
    hd.torus(V(0, 0.0, 1.31), 0.075, 0.016, ROPE, segs=8, sides=4)
    for kk in range(9):                                                           # straw collar
        t = 2 * pi * kk / 9
        d = V(math.cos(t), math.sin(t), 0)
        hd.cone(V(0, 0, 1.31) + d * 0.06, V(0, 0, 1.31) + d * 0.16 + V(0, 0, -0.03 - 0.02 * (kk % 2)), 0.02,
                STRAW if kk % 2 else STRAW2, sides=3)
    for s in (1, -1):
        hd.ico(HC + V(0.05 * s, -0.11, 0.03), (0.035, 0.02, 0.03), VOID, sub=1, j=0.0)
        hd.ico(HC + V(0.05 * s, -0.122, 0.03), (0.016, 0.008, 0.016 if not burning else 0.02), EYE, sub=1, j=0.0)
        for kk in (-1, 1):                                                        # cross stitches round the eyes
            hd.bar(HC + V(0.05 * s + 0.035 * kk, -0.11, 0.05), HC + V(0.05 * s + 0.045 * kk, -0.105, 0.0), 0.004,
                   ROPE, sides=3, j=0.0)
    mouth = [HC + V(x, -0.12 + abs(x) * 0.3, -0.06 + 0.25 * x * x) for x in (-0.07, -0.035, 0.0, 0.035, 0.07)]
    if burning:
        hd.loft(mouth, [0.02, 0.024, 0.026, 0.024, 0.02], EMBER, sides=4)            # torn open, glowing
        for p in mouth:
            hd.bar(p + V(0, -0.01, 0.03), p + V(0, -0.01, -0.03), 0.004, VOID, sides=3, j=0.0)
    else:
        hd.loft(mouth, [0.005] * 5, ROPE, sides=3)
        for p in mouth:
            hd.bar(p + V(0, -0.004, 0.022), p + V(0, -0.004, -0.022), 0.004, ROPE, sides=3, j=0.0)
    hd.ico(HC + V(0.08, -0.06, 0.08), (0.04, 0.02, 0.035), SACK2, sub=1, j=0.004)
    # floppy hat
    tilt = _rotp((0, 0, 1.56), (rad(8), rad(-10), 0))
    hd.lathe([(1.55, 0.26, 0.24), (1.565, 0.25, 0.23), (1.57, 0.12)], HAT, sides=12, pfn=lambda i, k, t, p: tilt(
        i, k, t, p + V(0, 0, (-0.03 * math.cos(2 * t) if i == 0 else 0.0))), cap0=True, cap1=False)
    crown = [V(0, 0, 1.56), V(0, 0.0, 1.66), V(0.02, 0.04, 1.73), V(0.08, 0.1, 1.75)]
    hd.loft([tilt(0, 0, 0, p) for p in crown], [0.12, 0.1, 0.06, 0.0], HAT, sides=8)
    if burning:
        for kk, (x, y, h) in enumerate(((0.0, 0.02, 0.24), (0.12, 0.0, 0.16), (-0.13, 0.04, 0.18), (0.05, 0.14, 0.15),
                                        (-0.05, -0.12, 0.13))):
            _flame(hd, tilt(0, 0, 0, V(x, y, 1.58 + (0.1 if kk == 0 else 0.0))), h, 0.05, F1, F2, seed=kk + 3)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.16 * s, 0.02, 1.22)
        arm = Part(nm, S, body, jit=0.005)
        if burning:
            E = V(0.36 * s, -0.04, 1.28)
            W = V(0.5 * s, -0.1, 1.42)
        else:
            E = V(0.33 * s, 0.03, 1.2)
            W = V(0.48 * s, 0.03, 1.19)
        arm.loft([S, E, W], [0.07, 0.06, 0.055], COAT, sides=6, cap1=False,
                 fm=lambda i, k: COAT2 if int(k) % 3 == 0 else COAT)
        d = (W - E).normalized()
        u, v = _basis(d)
        for kk in range(7):                                                       # straw hand
            t = 2 * pi * kk / 7
            o = u * math.cos(t) * 0.035 + v * math.sin(t) * 0.035
            arm.cone(W - d * 0.03 + o, W + d * (0.1 + 0.04 * (kk % 3)) + o * 2.2 + V(0, 0, -0.04), 0.014,
                     STRAW if kk % 2 else STRAW2, sides=3)
        if burning:
            _flame(arm, W + d * 0.05, 0.2, 0.05, F1, F2, lean=(0.04 * s, 0.0), seed=s + 2)
            _flame(arm, E + V(0, 0, 0.04), 0.13, 0.035, F1, F2, seed=s + 5)
        else:
            arm.torus(V(0.4 * s, 0.05, 1.2), 0.06, 0.012, ROPE, axis='X', segs=6, sides=3)   # tied to the cross-bar

    if burning:
        em = Part('Embers', (0, 0, 1.5), body, jit=0.0)
        rng = random.Random(41)
        for i in range(14):
            t = rng.uniform(0, 2 * pi)
            r = rng.uniform(0.15, 0.45)
            em.ico(V(math.cos(t) * r, math.sin(t) * r, rng.uniform(0.9, 1.95)), rng.uniform(0.01, 0.02), EMBER, sub=0,
                   j=0.0)


def m_scarecrow():
    _scarecrow(False)


def m_scarecrow2():
    _scarecrow(True)


# ============================================================================
# 仙女环的蘑菇王 shroom / shroom2 — backyard final boss, two phases:
#   1 a toadstool king in a tiny crown, sitting in its fairy ring
#   2 孢子云: the cap torn and puffed up, spores bursting out, the face gaping
# ============================================================================
def _shroom(phase):
    STEM = mat('ShroomStem', '#6e675a', rough=0.85)
    STEM2 = mat('ShroomStemShadow', '#4a453b', rough=0.9)
    GILL = mat('ShroomGills', '#3e302a', rough=0.95)
    CAP = mat('ShroomCapRed', '#461519', rough=0.7)
    CAP2 = mat('ShroomCapDark', '#2c0d10', rough=0.75)
    SPOT = mat('ShroomSpot', '#8e8676', rough=0.9)
    GOLD = mat('CrownGoldDull', '#76592a', rough=0.45)
    GEM = mat('CrownGemRed', '#c22a2a', emit=2.0)
    SMALL = mat('FairyShroomTan', '#8f7a5a', rough=0.85)
    SMALL2 = mat('FairyShroomPale', '#b0a48a', rough=0.85)
    MOSS = mat('MossDark', '#172011', rough=1.0)
    VOID = mat('FaceVoid', '#050405')
    FAIRY = mat('FairyGlowFaint', '#c8e6a0', emit=1.6)
    if phase == 1:
        EYE = mat('EyeShroomYellow', '#e8f07a', emit=5.0)
    else:
        EYE = mat('EyeSporeGreen', '#c6ff5a', emit=6.0)
        SPORE = mat('SporeGlow', '#b6e05a', emit=3.0)
        CLOUD = mat('SporeCloud', '#5a7a2e', alpha=0.3, rough=0.6)
        TOOTH = mat('ShroomTooth', '#a89c80', rough=0.6)

    body = Part('Body', (0, 0, 0.25), None, jit=0.005)
    body.ico(V(0, 0, 0.01), (0.5, 0.48, 0.025), MOSS, sub=1, j=0.012)
    # the fairy ring of little mushrooms
    for kk in range(9):
        t = 2 * pi * kk / 9 + 0.2
        r = 0.44 + 0.03 * math.sin(kk * 2.1)
        c = V(math.cos(t) * r, math.sin(t) * r, 0)
        h = 0.06 + 0.035 * ((kk * 4) % 3)
        if phase == 2 and kk % 3 == 1:
            body.loft([c, c + V(0.04, 0.0, 0.03), c + V(0.09, 0.02, 0.02)], [0.012, 0.01, 0.009], SMALL2, sides=4)
            body.ico(c + V(0.1, 0.02, 0.025), (0.035, 0.03, 0.015), SMALL if phase == 1 else CAP2, sub=1)
            continue                                                             # wilted, fallen over
        body.lathe([(0.0, 0.014), (h, 0.011)], SMALL2, sides=5, center=(c.x, c.y, 0), cap0=False)
        body.lathe([(h - 0.005, 0.045), (h + 0.015, 0.04), (h + 0.035, 0.0)], SMALL if kk % 2 else SMALL2, sides=6,
                   center=(c.x, c.y, 0))
        if kk % 3 == 0:
            body.ico(c + V(0, 0, h + 0.03), 0.012, FAIRY, sub=0, j=0.0)
    # the stem: a swollen base (volva), a ragged skirt (annulus)
    body.lathe([(0.0, 0.2), (0.06, 0.22), (0.14, 0.17), (0.3, 0.14), (0.5, 0.125), (0.66, 0.12)], STEM, sides=10,
               cap0=False, fm=lambda i, k: STEM2 if i == 0 or int(k) % 4 == 0 else STEM)
    body.lathe([(0.56, 0.12), (0.52, 0.2), (0.48, 0.22)], STEM2, sides=10, cap0=False, cap1=False,
               pfn=lambda i, k, t, p: p + V(0, 0, -0.02 * (k % 2) * (i == 2)))
    # face on the stem
    zF = 0.36
    for s in (1, -1):
        if phase == 1:
            body.ico(V(0.05 * s, -0.13, zF), (0.038, 0.016, 0.028), VOID, sub=1, j=0.0)
            body.ico(V(0.05 * s, -0.142, zF - 0.003), (0.022, 0.008, 0.016), EYE, sub=1, j=0.0)
            body.bar(V(0.02 * s, -0.142, zF + 0.035), V(0.085 * s, -0.128, zF + 0.025), 0.007, STEM2, sides=3, j=0.0)
        else:
            body.ico(V(0.055 * s, -0.13, zF + 0.01), (0.04, 0.018, 0.032), VOID, sub=1, j=0.0)
            body.ico(V(0.055 * s, -0.142, zF + 0.005), (0.024, 0.01, 0.02), EYE, sub=1, j=0.0)
            body.bar(V(0.015 * s, -0.145, zF + 0.035), V(0.095 * s, -0.128, zF + 0.065), 0.01, STEM2, sides=3, j=0.0)
    if phase == 1:
        body.loft([V(-0.035, -0.138, zF - 0.075), V(0.0, -0.142, zF - 0.065), V(0.035, -0.138, zF - 0.075)],
                  [0.006] * 3, VOID, sides=3, j=0.0)
    else:
        body.ico(V(0, -0.125, zF - 0.1), (0.065, 0.03, 0.05), VOID, sub=1, j=0.0)
        body.ico(V(0, -0.135, zF - 0.105), (0.03, 0.015, 0.02), SPORE, sub=1, j=0.0)
        for kk in range(5):
            x = -0.04 + 0.02 * kk
            body.cone(V(x, -0.148, zF - 0.06), V(x, -0.152, zF - 0.09), 0.009, TOOTH, sides=3, j=0.0)
            body.cone(V(x + 0.01, -0.148, zF - 0.145), V(x + 0.01, -0.152, zF - 0.115), 0.008, TOOTH, sides=3, j=0.0)

    # the cap
    hd = Part('Head', (0, 0, 0.62), body, jit=0.006)
    Rc, Zr = (0.42, 0.6) if phase == 1 else (0.46, 0.62)
    top = 0.95 if phase == 1 else 1.08
    tilt = _rotp((0, 0, Zr), (rad(-6), rad(5), 0)) if phase == 1 else _rotp((0, 0, Zr), (rad(6), rad(-9), 0))

    def dome(u):
        """(z, r) on the cap profile, u = 0 rim .. 1 top"""
        return Zr + (top - Zr) * math.sin(u * pi / 2) ** 0.8, Rc * math.cos(u * pi / 2) ** 0.9

    def capfn(i, k, t, p):
        if phase == 2:
            # puffed lumps, torn rim
            f = 1.0 + 0.07 * math.sin(3 * t + i) + 0.05 * math.sin(5 * t + 2 * i)
            p = V(p.x * f, p.y * f, p.z + (0.05 * math.sin(4 * t + i) if 0 < i < 5 else 0.0))
            if i == 0:
                p = p + V(0, 0, (-0.07 if k % 3 == 0 else 0.03 * (k % 2)))
        return tilt(i, k, t, p)
    prof = [dome(u) for u in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0)]
    prof[-1] = (prof[-1][0], 0.0)
    hd.lathe([(Zr - 0.04, 0.12), (Zr - 0.01, Rc * 0.6), prof[0]], GILL, sides=14, pfn=capfn, cap0=False, cap1=False)
    hd.lathe(prof, CAP, sides=14, pfn=capfn, cap0=False,
             fm=lambda i, k: CAP2 if (i + int(k)) % 4 == 0 else CAP)
    for kk in range(14):                                                         # gills
        t = 2 * pi * kk / 14
        d = V(math.cos(t), math.sin(t), 0)
        hd.bar(tilt(0, 0, 0, d * 0.13 + V(0, 0, Zr - 0.035)), tilt(0, 0, 0, d * (Rc * 0.95) + V(0, 0, Zr - 0.003)), 0.006,
               GILL, sides=3, j=0.0)
    # white spots on the dome
    spots = [(0.25, 0.3, 0.07), (0.3, 1.5, 0.06), (0.35, 2.7, 0.07), (0.28, 4.0, 0.06), (0.3, 5.2, 0.065),
             (0.6, 0.9, 0.055), (0.62, 2.2, 0.05), (0.58, 3.5, 0.055), (0.6, 4.7, 0.05), (0.85, 1.0, 0.045)]
    for i, (u, a, r) in enumerate(spots):
        if phase == 2 and i % 3 == 2:
            continue
        z, rr = dome(u)
        n = V(math.cos(a) * math.cos(u * pi / 2), math.sin(a) * math.cos(u * pi / 2), math.sin(u * pi / 2))
        p = V(math.cos(a) * rr, math.sin(a) * rr, z) + n * 0.01
        hd.ico(tilt(0, 0, 0, p), (r, r, r * 0.4), SPOT, sub=1, rot=(0, pi / 2 - u * pi / 2, a), j=0.004)
    if phase == 2:
        # a torn gash in the cap with the spore-flesh glowing through
        for (u, a) in ((0.35, -1.2), (0.5, 2.4)):
            z, rr = dome(u)
            p = V(math.cos(a) * rr, math.sin(a) * rr, z)
            hd.ico(tilt(0, 0, 0, p), (0.09, 0.09, 0.05), VOID, sub=1, j=0.01)
            hd.ico(tilt(0, 0, 0, p * 1.02), (0.05, 0.05, 0.04), SPORE, sub=1, j=0.008)

    cr = Part('Crown', (0, 0, top), hd, jit=0.002)
    ctilt = tilt if phase == 1 else _rotp((0, 0, Zr), (rad(6), rad(-9), 0))
    ask = _rotp((0, 0, top), (0, rad(18), 0)) if phase == 2 else (lambda i, k, t, p: p)

    def crownfn(i, k, t, p):
        if i == 2:
            p = p + V(0, 0, 0.045 if k % 2 == 0 else -0.01)
        return ctilt(i, k, t, ask(i, k, t, p))
    zc = top - 0.03
    cr.lathe([(zc, 0.075), (zc + 0.035, 0.078), (zc + 0.07, 0.09)], GOLD, sides=10, pfn=crownfn, cap0=True, cap1=False)
    for kk in range(0, 10, 2):
        t = 2 * pi * kk / 10
        cr.ico(ctilt(0, 0, 0, ask(0, 0, 0, V(math.cos(t) * 0.09, math.sin(t) * 0.09, zc + 0.118))), 0.012, GOLD,
               sub=0, j=0.0)
    cr.ico(ctilt(0, 0, 0, ask(0, 0, 0, V(0, -0.079, zc + 0.02))), (0.018, 0.008, 0.016), GEM, sub=1, j=0.0)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.12 * s, -0.02, 0.3)
        arm = Part(nm, S, body, jit=0.004)
        if phase == 1:
            Hn = S + V(0.13 * s, -0.06, -0.06)
            arm.loft([S, S + V(0.07 * s, -0.03, -0.02), Hn], [0.045, 0.04, 0.035], STEM, sides=6)
            arm.ico(Hn + V(0.02 * s, -0.01, -0.01), (0.045, 0.04, 0.04), STEM2, sub=1)
        else:
            Hn = S + V(0.18 * s, -0.1, 0.12)
            arm.loft([S, S + V(0.1 * s, -0.04, 0.02), Hn], [0.05, 0.042, 0.035], STEM, sides=6)
            arm.ico(Hn, (0.045, 0.04, 0.04), STEM2, sub=1)
            for kk in range(3):
                arm.cone(Hn + V(0.02 * s, -0.02, 0.01 * (kk - 1) * 2), Hn + V(0.06 * s, -0.06, 0.04 * (kk - 1) + 0.03),
                         0.012, STEM2, sides=3)

    if phase == 2:
        sp = Part('Spores', (0, 0, 0.9), body, jit=0.006)
        rng = random.Random(29)
        for i in range(9):                                                       # puffs of spore cloud
            t = 2 * pi * i / 9 + rng.uniform(-0.3, 0.3)
            r = rng.uniform(0.4, 0.6)
            c = V(math.cos(t) * r, math.sin(t) * r, rng.uniform(0.5, 1.25))
            sp.ico(c, rng.uniform(0.06, 0.1), CLOUD, sub=1)
            for q in range(2):
                sp.ico(c + V(rng.uniform(-0.06, 0.06), rng.uniform(-0.06, 0.06), rng.uniform(-0.05, 0.08)),
                       rng.uniform(0.012, 0.022), SPORE, sub=0, j=0.0)
        for i in range(6):                                                       # spores rising off the cap
            t = rng.uniform(0, 2 * pi)
            sp.ico(V(math.cos(t) * 0.2, math.sin(t) * 0.2, rng.uniform(1.1, 1.35)), rng.uniform(0.015, 0.025), SPORE,
                   sub=0, j=0.0)


def m_shroom():
    _shroom(1)


def m_shroom2():
    _shroom(2)


FOES = {'puffball': m_puffball, 'windup': m_windup, 'moldbear': m_moldbear,
        'bubbler': m_bubbler, 'sparker': m_sparker, 'soapbug': m_soapbug,
        'bedbeast': m_bedbeast, 'drainer': m_drainer,
        'oilcan': m_oilcan, 'kettle': m_kettle, 'bellows': m_bellows, 'cook': m_cook,
        'vine': m_vine, 'flytrap': m_flytrap, 'sunflower': m_sunflower,
        'oak': m_oak, 'oak2': m_oak2, 'oak3': m_oak3}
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
    'vine': ['Body', 'Head', 'Whip'],
    'flytrap': ['Body', 'Stem', 'Head', 'JawU', 'JawL'],
    'sunflower': ['Body', 'Stem', 'Head', 'Petals', 'LeafL', 'LeafR'],
    'oak': ['Body', 'Head', 'ArmL', 'ArmR', 'Crown'],
    'oak2': ['Body', 'Head', 'ArmL', 'ArmR', 'Crown', 'LegL', 'LegR', 'Root_1', 'Root_2'],
    'oak3': ['Body', 'Head', 'ArmL', 'ArmR', 'Crown', 'LegL', 'LegR', 'Root_1', 'Root_2'],
}
FOES.update({'shade': m_shade, 'kite': m_kite, 'bigbubble': m_bigbubble, 'midbubble': m_midbubble,
             'faucet_cold': m_faucet_cold, 'faucet_hot': m_faucet_hot, 'salt': m_salt, 'pepper': m_pepper,
             'cooker': m_cooker, 'trunk': m_trunk, 'ratking': m_ratking, 'spiderqueen': m_spiderqueen,
             'eggsac': m_eggsac, 'crow': m_crow, 'scarecrow': m_scarecrow, 'scarecrow2': m_scarecrow2,
             'shroom': m_shroom, 'shroom2': m_shroom2})
FOE_PARTS.update({
    'shade': ['Body', 'Head', 'ArmL', 'ArmR'],
    'kite': ['Body', 'Tail', 'String'],
    'bigbubble': ['Body', 'Head', 'Suds'],
    'midbubble': ['Body', 'Head', 'Suds'],
    'faucet_cold': ['Body', 'Spout', 'Drip', 'Handle'],
    'faucet_hot': ['Body', 'Spout', 'Steam', 'Handle'],
    'salt': ['Body', 'Cap', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'pepper': ['Body', 'Cap', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'cooker': ['Body', 'Lid', 'Valve', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'trunk': ['Body', 'Lid'],
    'ratking': ['Body', 'Head', 'Crown', 'Tail', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'spiderqueen': ['Body', 'Head', 'Abdomen'] + ['Leg_%d' % i for i in range(1, 9)],
    'eggsac': ['Body', 'Sac'],
    'crow': ['Body', 'Head', 'Tail', 'WingL', 'WingR'],
    'scarecrow': ['Body', 'Head', 'ArmL', 'ArmR'],
    'scarecrow2': ['Body', 'Head', 'ArmL', 'ArmR', 'LegL', 'LegR', 'Embers'],
    'shroom': ['Body', 'Head', 'Crown', 'ArmL', 'ArmR'],
    'shroom2': ['Body', 'Head', 'Crown', 'ArmL', 'ArmR', 'Spores'],
})


# ============================================================================
# Roof (屋顶, wind + frost) — the last house: a snowy winter-night roof the child climbed onto
# through the attic skylight to reach the moon. Snow and ice are the pale parts that read at night.
# ============================================================================
def _icicle(part, base, L, r, m, lean=(0.0, 0.0), sides=5, j=0.0):
    """One hanging (L > 0) or standing (L < 0) icicle: a slightly bent tapering cone."""
    b = Vector(base)
    lx, ly = lean
    tip = b + V(lx, ly, -L)
    mid = b.lerp(tip, 0.55) + V(lx * 0.15, ly * 0.15, 0)
    part.loft([b, mid, tip], [r, r * 0.55, 0.0], m, sides=sides, j=j)


def _ring_pts(c, axis, R, n=10, wob=0.0, seed=0):
    """Points round a circle of radius R about `axis` through c (for collars and scarves on tilted necks)."""
    u, v = _basis(axis)
    rng = random.Random(seed)
    out = []
    for k in range(n + 1):
        t = 2 * pi * (k % n) / n
        rr = R * (1.0 + (rng.uniform(-wob, wob) if k < n else 0.0))
        out.append(Vector(c) + (u * math.cos(t) + v * math.sin(t)) * rr)
    out[-1] = out[0].copy()
    return out


def _lumpy(part, c, r, m, m2, seed, dents=5, depth=0.25, sub=2):
    """A lumpy snow ball: an icosphere pushed in at a few random spots, shadow-tinted blobs on it."""
    rng = random.Random(seed)
    c = Vector(c)
    rx, ry, rz = (r, r, r) if isinstance(r, (int, float)) else r
    part.ico(c, (rx, ry, rz), m, sub=sub)
    for i in range(dents):
        a = rng.uniform(0, 2 * pi)
        z = rng.uniform(-0.6, 0.7)
        d = V(math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)
        p = c + V(d.x * rx, d.y * ry, d.z * rz)
        part.dent(p, rx * 0.55, rx * depth * rng.uniform(0.4, 1.0), -d)
    return rng


def _letter(part, ch, c, ax, h, w, r, m):
    """A block capital (N/E/S/W) made of bars, in the plane spanned by `ax` (horizontal) and Z."""
    strokes = {'N': [[(0, 0), (0, 1), (1, 0), (1, 1)]],
               'E': [[(1, 1), (0, 1), (0, 0), (1, 0)], [(0, 0.5), (0.8, 0.5)]],
               'S': [[(1, 1), (0, 1), (0, 0.5), (1, 0.5), (1, 0), (0, 0)]],
               'W': [[(0, 1), (0.25, 0), (0.5, 0.65), (0.75, 0), (1, 1)]]}[ch]
    c = Vector(c)
    ax = Vector(ax).normalized()
    for s in strokes:
        pts = [c + ax * (u - 0.5) * w + V(0, 0, (v - 0.5) * h) for u, v in s]
        for a, b in zip(pts, pts[1:]):
            part.bar(a, b, r, m, sides=4, j=0.0)


# ============================================================================
# 鸽子 pigeon — a fat ragged night pigeon, grey-ink feathers, a dull teal-violet sheen on the neck,
# orange-red eyes. It flies: hovers low with the wings half open, talons dangling.
# ============================================================================
def m_pigeon():
    INK = mat('PigeonGreyInk', '#2b2a31', rough=0.8)
    INK2 = mat('PigeonSlate', '#45444e', rough=0.85)
    PALE = mat('PigeonWingBar', '#6c6b74', rough=0.85)
    NECK = mat('PigeonNeckTeal', '#3d5f5e', rough=0.5)
    NECK2 = mat('PigeonNeckViolet', '#4c3d5c', rough=0.5)
    BEAK = mat('PigeonBeak', '#3a3436', rough=0.5)
    CERE = mat('PigeonCere', '#8a8882', rough=0.9)
    EYE = mat('EyePigeonRed', '#ff5a24', emit=5.0)

    C = V(0, 0.0, 0.36)
    body = Part('Body', C, None, jit=0.006)
    body.ico(C + V(0, 0.02, 0), (0.12, 0.17, 0.115), INK, sub=2, rot=(rad(-10), 0, 0))
    body.ico(C + V(0, -0.09, -0.01), (0.105, 0.1, 0.105), INK2, sub=1, j=0.008)    # puffed breast
    body.ico(C + V(0, 0.06, -0.06), (0.09, 0.1, 0.06), INK, sub=1, j=0.01)         # sagging belly
    # neck ring with the iridescent sheen (the one accent)
    for k, (z, r) in enumerate(((0.07, 0.085), (0.1, 0.075))):
        body.lathe([(C.z + z - 0.025, r, r * 0.95, -0.11), (C.z + z + 0.02, r * 0.85, r * 0.8, -0.12)],
                   NECK if k == 0 else NECK2, sides=8, cap0=False, cap1=False, j=0.006,
                   fm=lambda i, kk, k=k: NECK2 if (kk + k) % 3 == 0 else NECK)
    rng = random.Random(5)
    for i in range(9):                                                            # ragged feathers sticking out
        a = rng.uniform(0.3, pi - 0.3) * (1 if i % 2 else -1)
        b = C + V(math.cos(a) * 0.1, 0.03 + 0.12 * math.sin(i), -0.02 + 0.03 * math.cos(i * 1.7))
        _leaf(body, b, b + V(math.cos(a) * 0.05, 0.06, -0.03), V(0, 0, 1), 0.018, INK2 if i % 3 else PALE, fold=0.2)
    for s in (1, -1):                                                             # tucked dangling talons
        b = C + V(0.035 * s, 0.02, -0.09)
        body.loft([b, b + V(0.005 * s, 0.0, -0.07), b + V(0.01 * s, -0.02, -0.12)], [0.012, 0.009, 0.008], BEAK,
                  sides=4)
        for kk in range(3):
            body.cone(b + V(0.01 * s, -0.02, -0.12), b + V(0.01 * s + 0.02 * (kk - 1), -0.055, -0.14), 0.005, BEAK,
                      sides=3, j=0.0)
        body.cone(b + V(0.01 * s, -0.02, -0.12), b + V(0.01 * s, 0.015, -0.135), 0.005, BEAK, sides=3, j=0.0)

    H = C + V(0, -0.15, 0.15)
    hd = Part('Head', C + V(0, -0.1, 0.1), body, jit=0.004)
    hd.ico(H, (0.06, 0.07, 0.06), INK2, sub=1)
    hd.loft([C + V(0, -0.1, 0.07), H + V(0, 0.01, -0.03)], [0.06, 0.05], NECK, sides=6, cap0=False)
    hd.loft([H + V(0, -0.055, -0.005), H + V(0, -0.1, -0.02), H + V(0, -0.125, -0.035)], [(0.016, 0.014), 0.009, 0.0],
            BEAK, sides=4)
    hd.ico(H + V(0, -0.06, 0.006), (0.016, 0.016, 0.01), CERE, sub=0, j=0.0)       # the pale cere
    for s in (1, -1):
        hd.ico(H + V(0.04 * s, -0.035, 0.012), (0.019, 0.017, 0.019), INK, sub=1, j=0.0)
        hd.ico(H + V(0.045 * s, -0.042, 0.014), (0.014, 0.012, 0.014), EYE, sub=1, j=0.0)
    hd.cone(H + V(0.01, 0.03, 0.04), H + V(0.03, 0.08, 0.07), 0.012, INK, sides=3, j=0.002)   # bent feather tuft

    tl = Part('Tail', C + V(0, 0.15, 0.0), body, jit=0.003)
    for kk in range(6):
        a = rad(-30 + 12 * kk)
        b = C + V(0, 0.15, 0.0)
        L = 0.17 if kk not in (1, 4) else 0.12
        tip = b + V(math.sin(a) * L, math.cos(a) * L, -0.04)
        _leaf(tl, b, tip, V(1, 0, 0), 0.03, (INK, INK2, PALE)[kk % 3] if kk != 5 else INK, fold=0.12)
    tl.lathe([(C.z - 0.03, 0.04, 0.03, 0.17), (C.z + 0.02, 0.035, 0.03, 0.17)], INK, sides=6, cap0=True)

    for s, nm in ((1, 'WingL'), (-1, 'WingR')):
        S = C + V(0.1 * s, -0.04, 0.05)
        wg = Part(nm, S, body, jit=0.004)
        out = V(1.0 * s, 0.1, 0.5).normalized()
        Wr = S + out * 0.2
        Tip = Wr + V(0.15 * s, 0.12, 0.02)
        wg.loft([S, Wr, Tip], [0.04, 0.026, 0.0], INK, sides=4)
        for kk in range(8):
            u = kk / 7
            b = S.lerp(Wr, min(1.0, u * 1.6)) if u < 0.6 else Wr.lerp(Tip, (u - 0.6) / 0.4)
            L = 0.13 + 0.12 * u
            if kk == 5:
                L *= 0.55                                                       # a broken feather
            tip = b + V(0.06 * s * u, 0.9, -0.3).normalized() * L
            m = PALE if kk in (2, 3) else (INK2 if kk % 2 else INK)               # pale wing bar
            _leaf(wg, b, tip, out, 0.03, m, fold=0.15)
        wg.rings([[S + V(0, 0.02, 0), Wr + V(0, 0.03, 0), Wr + V(0, 0.14, -0.04), S + V(0, 0.12, -0.04)]], INK2,
                 cap1=True)


# ============================================================================
# 冰溜子 icicle — a creeping cluster of icicles broken off the eaves: a hunched clump of
# snow-crusted ice with spikes down its back, a cold blue core, four icicle legs, one icicle lance
# ============================================================================
def m_icicle():
    ICE = mat('IcicleBlue', '#7ea6c6', rough=0.25)
    ICE2 = mat('IcicleDeep', '#4b6f90', rough=0.3)
    SNOW = mat('SnowCrust', '#c7ced8', rough=0.95)
    DARK = mat('IceDarkInside', '#1b2534', rough=0.4)
    CORE = mat('IceCoreBlue', '#5aa8ec', emit=1.6, rough=0.2)
    EYE = mat('EyeIceBlue', '#c8f0ff', emit=6.0)

    C = V(0, 0.02, 0.36)
    body = Part('Body', C, None, jit=0.008)
    body.ico(C, (0.15, 0.17, 0.12), DARK, sub=1, j=0.014)
    body.ico(C + V(0, 0.02, 0.07), (0.15, 0.17, 0.05), SNOW, sub=1, j=0.012)          # snow crust off the eaves
    for (x, y, z, r) in ((0.1, -0.06, -0.02, 0.05), (-0.1, 0.02, -0.01, 0.045), (0.06, 0.1, -0.04, 0.04)):
        body.ico(C + V(x, y, z), (r, r * 0.8, r * 0.9), CORE, sub=1, j=0.004)   # cold core glinting through cracks
    body.ico(C + V(0.0, -0.1, -0.06), (0.11, 0.06, 0.06), ICE, sub=1, j=0.01)
    # spikes down the hunched back, raking backwards
    rng = random.Random(11)
    for i in range(11):
        a = rng.uniform(-1.2, 1.2)
        y = -0.1 + 0.03 * i
        b = C + V(math.sin(a) * 0.09, y, 0.06 + 0.04 * math.cos(a))
        L = 0.12 + 0.12 * rng.random() * (1.0 if abs(a) < 0.7 else 0.6)
        tip = b + V(math.sin(a) * L * 0.6, L * 0.55, L * 0.75)
        body.loft([b, b.lerp(tip, 0.5), tip], [0.03, 0.016, 0.0], ICE if i % 3 else ICE2, sides=5, j=0.0)
    # icicles hanging off the belly
    for k in range(5):
        x = -0.08 + 0.04 * k
        _icicle(body, C + V(x, 0.04 * math.sin(k * 2.0), -0.08), 0.06 + 0.04 * (k % 2), 0.02, ICE, sides=4)

    # four icicle legs, splayed like a spider's
    for i, (x, y) in enumerate(((0.13, -0.08), (0.14, 0.1), (-0.13, -0.07), (-0.13, 0.11))):
        s = 1 if x > 0 else -1
        hip = C + V(x * 0.6, y * 0.7, -0.03)
        leg = Part('Leg_%d' % (i + 1), hip, body, jit=0.004)
        knee = V(x * 1.9, y * 1.6, 0.3)
        foot = V(x * 2.3, y * 2.0, 0.0)
        leg.loft([hip, knee], [0.03, 0.022], ICE2, sides=5)
        leg.loft([knee, knee.lerp(foot, 0.5), foot], [0.024, 0.016, 0.0], ICE, sides=5)
        leg.ico(knee, 0.03, SNOW, sub=1, j=0.006)
        leg.cone(knee, knee + V(0.04 * s, 0.0, 0.07), 0.012, ICE, sides=4, j=0.0)

    H = C + V(0, -0.16, 0.0)
    hd = Part('Head', H + V(0, 0.04, 0), body, jit=0.005)
    hd.ico(H, (0.085, 0.07, 0.07), DARK, sub=1, j=0.01)
    hd.ico(H + V(0, -0.02, 0.045), (0.09, 0.06, 0.03), SNOW, sub=1, j=0.008)
    for s in (1, -1):
        hd.ico(H + V(0.035 * s, -0.06, 0.0), (0.024, 0.014, 0.02), DARK, sub=1, j=0.0)
        hd.ico(H + V(0.035 * s, -0.068, 0.002), (0.016, 0.009, 0.014), EYE, sub=1, j=0.0)
        hd.cone(H + V(0.05 * s, -0.02, 0.05), H + V(0.11 * s, 0.0, 0.14), 0.018, ICE, sides=4, j=0.0)   # horns
    for k in range(4):                                                            # icicle fangs
        x = -0.03 + 0.02 * k
        _icicle(hd, H + V(x, -0.055, -0.04), 0.05 + 0.02 * (k % 2), 0.008, ICE, sides=3)

    # the lance: one long icicle held out front off the right shoulder
    S = C + V(-0.13, -0.08, 0.03)
    ln = Part('Lance', S, body, jit=0.003)
    ln.ico(S, (0.05, 0.05, 0.05), SNOW, sub=1, j=0.006)
    tip = S + V(-0.08, -0.46, -0.08)
    ln.loft([S + V(0.02, 0.03, 0.01), S + V(-0.04, -0.15, -0.02), S + V(-0.07, -0.33, -0.06), tip],
            [0.042, 0.034, 0.018, 0.0], ICE, sides=6, fm=lambda i, k: ICE2 if k % 3 == 0 else ICE)
    ln.cone(S + V(-0.04, -0.15, -0.02), S + V(-0.1, -0.2, 0.05), 0.012, ICE, sides=4, j=0.0)


# ============================================================================
# 雪人 snowman — a small wrong-looking snowman: two lumpy balls of dirty snow, faintly glowing coal
# eyes, a gouged nose hole, a crooked twig arm and a lost mitten, a moth-eaten dull red scarf
# ============================================================================
def m_snowman():
    SNOW = mat('SnowPale', '#b9c0cb', rough=0.95)
    SNOW2 = mat('SnowShadow', '#8e97a5', rough=0.95)
    GRIT = mat('SnowGrit', '#4a4644', rough=1.0)
    COAL = mat('Coal', '#141215', rough=0.6)
    GLOW = mat('CoalEyeEmber', '#ff6a3a', emit=2.6)
    TWIG = mat('TwigInk', '#2a2119', rough=0.95)
    SCARF = mat('ScarfDullRed', '#5a2326', rough=1.0)
    SCARF2 = mat('ScarfDullRedDark', '#481a1e', rough=1.0)
    MITT = mat('MittenInk', '#262330', rough=1.0)
    VOID = mat('FaceVoid', '#050405')

    body = Part('Body', (0, 0, 0.2), None, jit=0.008)
    _lumpy(body, V(0, 0, 0.19), (0.21, 0.2, 0.19), SNOW, SNOW2, seed=3)
    body.ico(V(0, 0, 0.03), (0.24, 0.23, 0.04), SNOW2, sub=1, j=0.012)              # slumped base
    rng = random.Random(7)
    for i in range(6):                                                           # grit and gravel stuck in the snow
        a = rng.uniform(0, 2 * pi)
        z = rng.uniform(0.08, 0.3)
        body.ico(V(math.cos(a) * 0.2, math.sin(a) * 0.19, z), 0.014, GRIT, sub=0, j=0.004)
    for z in (0.3, 0.22):                                                        # coal buttons, one missing
        body.ico(V(0.01, -0.19 + (0.3 - z) * 0.1, z), 0.02, COAL, sub=1, j=0.003)
    body.ico(V(-0.005, -0.19, 0.13), 0.016, VOID, sub=0, j=0.0)
    # moth-eaten scarf round the neck, one tail hanging
    ring = _ring_pts(V(0, -0.005, 0.37), V(0.05, 0, 1), 0.135, n=10, wob=0.06, seed=4)
    body.loft(ring, [(0.04, 0.025)] * len(ring), SCARF, sides=4, cap0=False, cap1=False,
              fm=lambda i, k: SCARF2 if i in (2, 3, 7) and k % 2 == 0 else SCARF)
    tail = [V(0.08, -0.12, 0.37), V(0.11, -0.17, 0.3), V(0.12, -0.19, 0.22), V(0.14, -0.2, 0.16)]
    body.loft(tail, [(0.04, 0.012), (0.042, 0.012), (0.04, 0.012), (0.036, 0.01)], SCARF, sides=4,
              fm=lambda i, k: SCARF2 if i == 1 else SCARF)
    for k in range(4):                                                           # frayed fringe
        b = V(0.12 + 0.012 * (k - 1.5), -0.2, 0.16)
        body.bar(b, b + V(0.004 * k, -0.01, -0.04), 0.004, SCARF2, sides=3, j=0.0)
    body.ico(V(0.115, -0.185, 0.26), (0.012, 0.01, 0.012), VOID, sub=0, j=0.0)      # moth holes
    body.ico(V(-0.1, -0.1, 0.37), (0.014, 0.01, 0.012), VOID, sub=0, j=0.0)

    H = V(0.025, -0.015, 0.495)
    hd = Part('Head', (0, 0, 0.4), body, jit=0.006)
    _lumpy(hd, H, (0.135, 0.13, 0.125), SNOW, SNOW2, seed=8, dents=3, depth=0.2)
    hd.ico(H + V(0.05, 0.02, 0.1), (0.07, 0.06, 0.035), SNOW2, sub=1, j=0.01)         # a lump sliding off
    for s, dz in ((1, 0.03), (-1, 0.0)):                                          # lopsided coal eyes
        e = H + V(0.048 * s, -0.115, 0.03 + dz * 0.5)
        hd.ico(e, (0.026, 0.016, 0.024), COAL, sub=1, j=0.002)
        hd.ico(e + V(0, -0.012, 0.0), (0.011, 0.006, 0.011), GLOW, sub=1, j=0.0)
    hd.ico(H + V(0.0, -0.125, -0.02), (0.02, 0.02, 0.022), VOID, sub=1, j=0.0)        # nose gouged out
    for k, x in enumerate((-0.06, -0.035, -0.01, 0.015, 0.04)):                   # a crooked coal mouth
        hd.ico(H + V(x, -0.115 + abs(x) * 0.2, -0.065 + 0.6 * (x - 0.02) ** 2 + 0.01 * (k % 2)), 0.011, COAL,
               sub=0, j=0.002)
    hd.cone(H + V(-0.04, 0.0, 0.11), H + V(-0.07, 0.03, 0.2), 0.008, TWIG, sides=3, j=0.0)   # twig hair
    hd.cone(H + V(-0.02, 0.02, 0.12), H + V(-0.01, 0.06, 0.19), 0.006, TWIG, sides=3, j=0.0)

    # left: a short stick with a lost mitten on it; right: a long crooked twig arm
    S = V(0.17, 0.0, 0.31)
    al = Part('ArmL', S, body, jit=0.004)
    W = V(0.29, -0.06, 0.36)
    al.loft([S, S.lerp(W, 0.5) + V(0, 0, 0.02), W], [0.014, 0.012, 0.01], TWIG, sides=4)
    al.ico(W + V(0.035, -0.01, 0.01), (0.04, 0.03, 0.045), MITT, sub=1, rot=(0, rad(-30), 0), j=0.004)
    al.ico(W + V(0.035, -0.035, 0.035), (0.014, 0.014, 0.02), MITT, sub=0, j=0.002)  # thumb
    al.lathe([(W.z - 0.035, 0.03), (W.z - 0.015, 0.03)], SCARF2, sides=6, center=(W.x + 0.025, W.y - 0.005, 0),
             cap0=False, cap1=False, j=0.0)
    S = V(-0.17, 0.0, 0.32)
    ar = Part('ArmR', S, body, jit=0.003)
    pts = [S, V(-0.27, -0.03, 0.37), V(-0.33, -0.08, 0.36), V(-0.4, -0.12, 0.43)]
    ar.loft(pts, [0.016, 0.013, 0.01, 0.006], TWIG, sides=4)
    for (a, d) in ((pts[2], V(-0.03, -0.06, -0.05)), (pts[3], V(-0.06, 0.02, 0.02)), (pts[3], V(-0.03, -0.05, 0.03)),
                   (pts[1], V(0.0, 0.0, 0.07))):
        ar.cone(a, a + d, 0.007, TWIG, sides=3, j=0.0)


# ============================================================================
# 风向鸡 vane / vane2 — roof final boss, two phases:
#   1 屋脊上的风向鸡: an iron rooster weathervane on its pole over the N/E/S/W cross,
#     bolted to a chunk of snowy roof ridge (never walks)
#   2 断了杆子的风向鸡 (暴风雪): torn off the pole, it walks on the bent pole and a broken
#     compass arm, crusted with frost, eyes brighter
# ============================================================================
def _rooster(pb, ph, pt, O, s, M, frost=False):
    """Build the sheet-iron rooster at feet point O, scale s. pb gets torso + wings, ph the neck and head,
    pt the sickle tail. Faces -Y. Returns the head centre."""
    IRON, IRON2, VERD, EYE, SNOW, ICE = M
    P = lambda x, y, z: O + V(x, y, z) * s
    pb.ico(P(0, 0.03, 0.17), V(0.055, 0.15, 0.095) * s, IRON, sub=2, rot=(rad(-14), 0, 0))
    pb.ico(P(0, -0.09, 0.2), V(0.058, 0.08, 0.09) * s, IRON2, sub=1)
    for sd in (1, -1):                                                           # folded wings, verdigris bloom
        _leaf(pb, P(0.05 * sd, -0.07, 0.22), P(0.06 * sd, 0.13, 0.17), V(0, 0.2, 1), 0.065 * s, VERD, fold=0.15)
        _leaf(pb, P(0.052 * sd, -0.03, 0.17), P(0.06 * sd, 0.12, 0.12), V(0, 0.2, 1), 0.04 * s, IRON2, fold=0.1)
    for sd in (1, -1):                                                           # legs + spurs
        pb.bar(P(0.025 * sd, 0.0, 0.1), P(0.025 * sd, 0.01, 0.0), 0.012 * s, IRON, sides=4)
        pb.cone(P(0.025 * sd, 0.01, 0.04), P(0.025 * sd, 0.05, 0.03), 0.008 * s, IRON, sides=3, j=0.0)
        for kk in (-1, 0, 1):
            pb.cone(P(0.025 * sd, 0.01, 0.005), P(0.025 * sd + 0.02 * kk, -0.04, 0.0), 0.007 * s, IRON, sides=3,
                    j=0.0)
    if frost:
        pb.ico(P(0, 0.05, 0.25), V(0.06, 0.12, 0.035) * s, SNOW, sub=1, j=0.01 * s)
        pb.ico(P(0.03, -0.08, 0.27), V(0.04, 0.05, 0.025) * s, SNOW, sub=1, j=0.008 * s)
        for k in range(6):
            _icicle(pb, P(-0.03 + 0.012 * k, -0.08 + 0.04 * k, 0.09 - 0.01 * (k % 2)), (0.03 + 0.025 * (k % 3)) * s,
                    0.01 * s, ICE, sides=4)
    else:
        pb.ico(P(0, 0.06, 0.255), V(0.04, 0.09, 0.018) * s, SNOW, sub=1, j=0.006 * s)
    # neck + head
    ph.loft([P(0, -0.1, 0.24), P(0, -0.13, 0.31), P(0, -0.15, 0.37)], [0.045 * s, 0.038 * s, 0.036 * s], IRON,
            sides=6)
    H = P(0, -0.16, 0.4)
    ph.ico(H, V(0.042, 0.058, 0.048) * s, IRON, sub=1)
    ph.cone(H + V(0, -0.045, 0.0) * s, H + V(0, -0.11, -0.015) * s, 0.016 * s, IRON2, sides=4)       # beak
    for k in range(4):                                                           # comb
        b = H + V(0, -0.03 + 0.025 * k, 0.035) * s
        ph.cone(b, b + V(0, 0.01 * k - 0.01, 0.06 - 0.008 * k) * s, 0.016 * s, VERD, sides=4)
    ph.ico(H + V(0, -0.045, -0.055) * s, V(0.014, 0.02, 0.03) * s, VERD, sub=1)                     # wattle
    for sd in (1, -1):
        ph.ico(H + V(0.038 * sd, -0.022, 0.01) * s, V(0.012, 0.012, 0.012) * s * (1.25 if frost else 1.0), EYE,
               sub=1, j=0.0)
    if frost:
        ph.ico(H + V(0.0, 0.01, 0.05) * s, V(0.04, 0.05, 0.02) * s, SNOW, sub=1, j=0.006 * s)
    # sickle tail: big curling feathers arching up and back
    for k in range(5):
        b = P(0, 0.13, 0.17 + 0.02 * k)
        sp = 0.04 * (k - 2)
        pts = [b, b + V(sp * 0.3, 0.07, 0.1 + 0.03 * k) * s, b + V(sp * 0.6, 0.17, 0.15 + 0.04 * k) * s,
               b + V(sp, 0.25, 0.1 + 0.03 * k) * s, b + V(sp, 0.28, 0.0 + 0.02 * k) * s,
               b + V(sp, 0.25, -0.05 + 0.02 * k) * s]
        pt.loft(pts, [0.025 * s, 0.03 * s, 0.03 * s, 0.024 * s, 0.015 * s, 0.0], VERD if k == 2 else IRON, sides=4)
        if frost and k % 2 == 0:
            _icicle(pt, pts[3] + V(0, 0, -0.02 * s), 0.07 * s, 0.01 * s, ICE, sides=4)
    if frost:
        pt.ico(P(0, 0.3, 0.3), V(0.05, 0.06, 0.025) * s, SNOW, sub=1, j=0.006 * s)
    return H


def _vane(phase):
    IRON = mat('VaneIronInk', '#1c1a1a', rough=0.6)
    IRON2 = mat('VaneIronRust', '#352722', rough=0.7)
    VERD = mat('VaneVerdigris', '#4f8274', rough=0.7)
    SLATE = mat('RoofSlate', '#24262e', rough=0.85)
    SLATE2 = mat('RoofSlateDark', '#191a20', rough=0.9)
    SNOW = mat('SnowPale', '#b9c0cb', rough=0.95)
    SNOW2 = mat('SnowShadow', '#8e97a5', rough=0.95)
    ICE = mat('IcePale', '#9ec2d8', rough=0.25)
    EYE = mat('EyeVanePale', '#dff2ff', emit=5.0 if phase == 1 else 9.0)
    M = (IRON, IRON2, VERD, EYE, SNOW, ICE)

    if phase == 1:
        body = Part('Body', (0, 0, 0.3), None, jit=0.005)
        # a chunk of roof ridge: two slate slopes meeting along X, snow on top, icicles under the eaves
        R, E = 0.4, 0.15                                                       # ridge and eave heights
        for sd in (1, -1):
            rows = 4
            for rr in range(rows):
                u0, u1 = rr / rows, (rr + 1) / rows
                y0, z0 = sd * 0.42 * u0, R - (R - E) * u0
                y1, z1 = sd * 0.42 * u1, R - (R - E) * u1
                for c in range(5):
                    x0 = -0.44 + 0.176 * c + (0.088 if rr % 2 else 0.0) - 0.04
                    x1 = min(0.44, x0 + 0.17)
                    x0 = max(-0.44, x0)
                    if x1 - x0 < 0.03:
                        continue
                    lift = 0.012
                    _poly(body, [V(x0, y0, z0 + lift), V(x1, y0, z0 + lift), V(x1, y1, z1 - 0.005),
                                 V(x0, y1, z1 - 0.005)][::(-1 if sd < 0 else 1)], SLATE if (rr + c) % 3 else SLATE2)
        pent = lambda x: [V(x, -0.43, 0.0), V(x, -0.43, E), V(x, 0, R), V(x, 0.43, E), V(x, 0.43, 0.0)]
        body.rings([pent(-0.44), pent(0.44)], SLATE2, cap0=True, cap1=True)     # the ridge chunk itself
        body.bar(V(-0.46, 0, R + 0.01), V(0.46, 0, R + 0.01), 0.035, IRON, sides=4)          # ridge cap
        rng = random.Random(21)
        for sd in (1, -1):                                                       # snow slabs lying on the slopes
            top = [V(-0.45 + 0.1 * i, 0.0, R + 0.03) for i in range(10)]
            low = []
            for i in range(10):
                u = 0.45 + 0.35 * rng.random() * (0.4 if i in (0, 9) else 1.0)
                low.append(V(-0.45 + 0.1 * i + rng.uniform(-0.02, 0.02), sd * 0.42 * u, R - (R - E) * u + 0.022))
            mid = [a.lerp(b, 0.5) + V(0, 0, 0.012) for a, b in zip(top, low)]
            body.rings([top, mid, low], SNOW, closed=False, fm=lambda i, k: SNOW2 if (i == 1 and k % 4 == 1) else SNOW,
                       j=0.004)
            body.rings([low, [q + V(0, 0, -0.022) for q in low]], SNOW2, closed=False, j=0.0)
        body.ico(V(0, 0, R + 0.04), (0.42, 0.06, 0.03), SNOW, sub=1, j=0.008)
        for k in range(8):                                                       # icicles along the front eave
            x = -0.4 + 0.11 * k
            _icicle(body, V(x, -0.43, E - 0.01), 0.05 + 0.035 * ((k * 5) % 3), 0.015, ICE, sides=4)
        # pole, bolted bracket, the compass cross
        body.box(V(0, 0, R + 0.06), (0.1, 0.12, 0.08), IRON2, j=0.004)
        for sd in (1, -1):
            body.ico(V(0.035 * sd, -0.06, R + 0.06), 0.012, IRON, sub=0, j=0.0)
        body.bar(V(0, 0, R + 0.05), V(0, 0, 1.0), 0.022, IRON, sides=6)
        cz = 0.76
        body.ico(V(0, 0, cz), 0.04, IRON2, sub=1)
        for ch, d in (('N', V(0, 1, 0)), ('S', V(0, -1, 0)), ('E', V(1, 0, 0)), ('W', V(-1, 0, 0))):
            body.bar(V(0, 0, cz), V(0, 0, cz) + d * 0.3, 0.011, IRON, sides=4)
            body.ico(V(0, 0, cz) + d * 0.3, 0.017, IRON2, sub=0, j=0.0)
            ax = V(1, 0, 0) if d.x == 0 else V(0, 1, 0)
            _letter(body, ch, V(0, 0, cz) + d * 0.38, ax, 0.1, 0.075, 0.009, VERD if ch == 'N' else IRON)
        body.cone(V(0, 0, 1.0), V(0, 0, 1.04), 0.02, IRON2, sides=4)

        # the rooster on the arrow: Head spins round the pole
        O = V(0, 0.0, 1.04)
        hd = Part('Head', V(0, 0, 1.0), body, jit=0.003)
        hd.bar(O + V(0, -0.42, -0.02), O + V(0, 0.38, -0.02), 0.012, IRON, sides=4)
        hd.cone(O + V(0, -0.4, -0.02), O + V(0, -0.53, -0.02), 0.045, IRON2, sides=4)              # arrow head
        _poly(hd, [O + V(0, 0.3, -0.02), O + V(0, 0.42, 0.06), O + V(0, 0.46, 0.06), O + V(0, 0.38, -0.02)], VERD)
        _poly(hd, [O + V(0, 0.3, -0.02), O + V(0, 0.42, -0.1), O + V(0, 0.46, -0.1), O + V(0, 0.38, -0.02)], VERD)
        _poly(hd, [O + V(0, 0.38, -0.02), O + V(0, 0.46, 0.06), O + V(0, 0.42, 0.06), O + V(0, 0.3, -0.02)], VERD)
        _poly(hd, [O + V(0, 0.38, -0.02), O + V(0, 0.46, -0.1), O + V(0, 0.42, -0.1), O + V(0, 0.3, -0.02)], VERD)
        tl = Part('Tail', O + V(0, 0.16, 0.22), hd, jit=0.003)
        _rooster(hd, hd, tl, O, 1.2, M)
    else:
        # torn off the pole: the rooster walks on its bent pole and a snapped compass arm
        s = 1.75
        O = V(0, -0.04, 0.62)
        body = Part('Body', O + V(0, 0.03, 0.28), None, jit=0.004)
        hd = Part('Head', O + V(0, -0.17, 0.42), body, jit=0.004)
        tl = Part('Tail', O + V(0, 0.23, 0.33), body, jit=0.003)
        _rooster(body, hd, tl, O, s, M, frost=True)
        # torn bracket under the belly, a stub of the arrow
        body.box(O + V(0, 0.0, 0.12), (0.09, 0.1, 0.07), IRON2, rot=(rad(8), 0, rad(10)), j=0.006)
        body.bar(O + V(0, -0.05, 0.12), O + V(0.02, -0.34, 0.08), 0.014, IRON, sides=4)
        body.cone(O + V(0.02, -0.33, 0.08), O + V(0.025, -0.44, 0.07), 0.045, IRON2, sides=4)
        # a broken compass arm dragging behind on a twist of wire, its letter scraping the roof
        wire = [O + V(-0.04, 0.12, 0.12), O + V(-0.12, 0.22, -0.1), O + V(-0.16, 0.26, -0.45), O + V(-0.18, 0.28, -0.56)]
        body.loft(wire, [0.006] * 4, IRON2, sides=3, j=0.0)
        body.bar(wire[-1], wire[-1] + V(-0.16, 0.1, -0.03), 0.012, IRON, sides=4)
        _letter(body, 'S', wire[-1] + V(-0.22, 0.14, 0.03), V(1, 0.5, 0), 0.1, 0.075, 0.009, IRON)
        # LegL: the bent pole, a heavy stilt; LegR: a compass arm used as a crutch, 'E' at its foot
        hipL = O + V(0.05, 0.02, 0.12)
        lg = Part('LegL', hipL, body, jit=0.003)
        knee = V(0.16, -0.02, 0.36)
        foot = V(0.13, 0.04, 0.0)
        lg.loft([hipL, hipL.lerp(knee, 0.5) + V(0.01, 0, 0), knee, knee.lerp(foot, 0.5) + V(0.03, 0, 0), foot],
                [0.026] * 5, IRON, sides=6)
        lg.ico(knee, 0.03, IRON2, sub=1)
        lg.box(foot + V(0, 0, 0.02), (0.1, 0.12, 0.04), IRON2, rot=(0, 0, rad(15)), j=0.004)    # bracket foot
        lg.ico(knee + V(0, 0, 0.03), (0.04, 0.04, 0.02), SNOW, sub=1, j=0.006)
        _icicle(lg, knee + V(0, 0.02, -0.01), 0.08, 0.012, ICE, sides=4)
        hipR = O + V(-0.05, 0.0, 0.12)
        lr = Part('LegR', hipR, body, jit=0.003)
        elbow = V(-0.2, -0.08, 0.32)
        rfoot = V(-0.17, -0.04, 0.05)
        lr.loft([hipR, elbow, rfoot], [0.024, 0.021, 0.018], IRON, sides=4)
        lr.ico(elbow, 0.022, IRON2, sub=0, j=0.0)
        lr.ico(rfoot, 0.026, IRON2, sub=1, j=0.0)
        _letter(lr, 'E', rfoot + V(-0.07, -0.01, 0.06), V(0, 1, 0), 0.1, 0.075, 0.009, VERD)
        lr.ico(elbow + V(0, 0, 0.02), (0.03, 0.03, 0.015), SNOW, sub=1, j=0.004)


def m_vane():
    _vane(1)


def m_vane2():
    _vane(2)


# ============================================================================
# 堆了一冬的雪人 snowking — roof boss: a big three-ball snowman, lumpy and slumping, a crown of
# icicles, long branch arms with twig fingers, a wide coal-stone grin, a faded scarf,
# faint cold light in the eye sockets
# ============================================================================
def m_snowking():
    SNOW = mat('SnowPale', '#b9c0cb', rough=0.95)
    SNOW2 = mat('SnowShadow', '#8e97a5', rough=0.95)
    MELT = mat('SnowMeltGrey', '#737c8a', rough=0.6)
    GRIT = mat('SnowGrit', '#4a4644', rough=1.0)
    COAL = mat('Coal', '#141215', rough=0.6)
    VOID = mat('FaceVoid', '#050405')
    GLOW = mat('EyeColdGlow', '#a8dcff', emit=4.0)
    TWIG = mat('BranchInk', '#251c15', rough=0.95)
    TWIG2 = mat('BranchGrey', '#3b3128', rough=0.95)
    SCARF = mat('ScarfFadedWine', '#4e2730', rough=1.0)
    SCARF2 = mat('ScarfFadedWineDark', '#3a1b22', rough=1.0)
    ICE = mat('IcePale', '#9ec2d8', rough=0.25)
    ICE2 = mat('IceShadow', '#6f93ae', rough=0.3)

    body = Part('Body', (0, 0, 0.5), None, jit=0.012)
    _lumpy(body, V(0, 0, 0.3), (0.38, 0.36, 0.3), SNOW, SNOW2, seed=12, dents=7, depth=0.18)
    body.ico(V(0, 0, 0.04), (0.45, 0.43, 0.06), MELT, sub=2, j=0.02)                 # slumped, half-melted base
    body.ico(V(0.02, -0.03, 0.12), (0.42, 0.4, 0.1), SNOW2, sub=1, j=0.02)
    _lumpy(body, V(0.0, -0.01, 0.8), (0.27, 0.26, 0.24), SNOW, SNOW2, seed=13, dents=5, depth=0.18)
    body.ico(V(0, -0.01, 0.62), (0.3, 0.29, 0.06), SNOW2, sub=1, j=0.012)             # sagging seam
    rng = random.Random(17)
    for i in range(14):                                                          # grit, gravel, dead leaves
        a = rng.uniform(0, 2 * pi)
        z = rng.uniform(0.12, 0.95)
        rr = 0.36 if z < 0.55 else 0.26
        body.ico(V(math.cos(a) * rr, math.sin(a) * rr, z), rng.uniform(0.014, 0.026), GRIT, sub=0, j=0.006)
    for k, z in enumerate((0.92, 0.8, 0.68, 0.4)):                               # coal buttons
        body.ico(V(0.01 * k, -0.25 if z > 0.6 else -0.35, z), 0.03, COAL, sub=1, j=0.004)
    for k in range(6):                                                           # melt drips frozen into icicles
        a = rad(-150 + 50 * k)
        _icicle(body, V(math.cos(a) * 0.4, math.sin(a) * 0.38, 0.2), 0.08 + 0.04 * (k % 2), 0.02, ICE, sides=4)
    # faded scarf, one long tail hanging down the front
    ring = _ring_pts(V(0, -0.005, 1.0), V(0.0, 0.05, 1), 0.2, n=12, wob=0.05, seed=9)
    body.loft(ring, [(0.06, 0.035)] * len(ring), SCARF, sides=4, cap0=False, cap1=False,
              fm=lambda i, k: SCARF2 if i % 4 == 1 else SCARF)
    tail = [V(-0.1, -0.17, 1.0), V(-0.14, -0.26, 0.88), V(-0.16, -0.28, 0.74), V(-0.15, -0.3, 0.6)]
    body.loft(tail, [(0.06, 0.016), (0.065, 0.016), (0.06, 0.016), (0.055, 0.014)], SCARF, sides=4,
              fm=lambda i, k: SCARF2 if i == 2 else SCARF)
    for k in range(5):
        b = V(-0.15 + 0.018 * (k - 2), -0.3, 0.6)
        body.bar(b, b + V(0.005 * k, -0.01, -0.06), 0.005, SCARF2, sides=3, j=0.0)

    H = V(0, -0.02, 1.2)
    hd = Part('Head', (0, 0, 1.03), body, jit=0.01)
    _lumpy(hd, H, (0.21, 0.2, 0.19), SNOW, SNOW2, seed=14, dents=4, depth=0.15)
    hd.ico(H + V(-0.1, 0.05, 0.1), (0.09, 0.08, 0.05), SNOW2, sub=1, j=0.01)
    for s in (1, -1):                                                            # deep sockets, cold light inside
        e = H + V(0.075 * s, -0.17, 0.05)
        hd.ico(e, (0.05, 0.035, 0.045), VOID, sub=1, j=0.002)
        hd.ico(e + V(0, -0.012, 0.0), (0.02, 0.012, 0.018), GLOW, sub=1, j=0.0)
        hd.ico(e + V(0.0, -0.01, 0.045), (0.05, 0.02, 0.014), SNOW2, sub=1, j=0.004)   # heavy brow
    hd.loft([H + V(0, -0.18, -0.01), H + V(0.02, -0.25, -0.02), H + V(0.05, -0.3, -0.05)], [0.022, 0.014, 0.0], TWIG,
            sides=4)                                                             # a twig for a nose
    for k in range(11):                                                          # a wide coal-stone grin
        x = -0.15 + 0.03 * k
        p = H + V(x, -0.2 + 1.2 * x * x, -0.08 + 2.2 * x * x)
        hd.ico(p, (0.018 + 0.004 * (k % 2), 0.014, 0.018), COAL, sub=0, j=0.004)

    cr = Part('Crown', H + V(0, 0.02, 0.17), hd, jit=0.004)
    C0 = H + V(0.02, 0.02, 0.17)
    tilt = _rotp(C0, (rad(-6), rad(10), 0))
    cr.lathe([(C0.z - 0.025, 0.14), (C0.z + 0.025, 0.13)], ICE2, sides=9, center=(C0.x, C0.y, 0), cap0=False,
             cap1=False, pfn=tilt)
    rot = Euler((rad(-6), rad(10), 0)).to_matrix()
    for k in range(9):                                                           # icicle points, uneven
        a = 2 * pi * k / 9 + 0.2
        b = C0 + rot @ V(math.cos(a) * 0.13, math.sin(a) * 0.13, 0.02)
        L = (0.12, 0.2, 0.1, 0.16, 0.24, 0.11, 0.18, 0.13, 0.22)[k]
        up = rot @ V(math.cos(a) * 0.15, math.sin(a) * 0.15, 1.0)
        _icicle(cr, b, -L, 0.03, ICE if k % 2 else ICE2, lean=(up.x * L, up.y * L), sides=5)
    for k in range(5):                                                           # drips hanging off the band
        a = 2 * pi * k / 5 + 0.7
        b = C0 + rot @ V(math.cos(a) * 0.14, math.sin(a) * 0.14, -0.03)
        _icicle(cr, b, 0.05 + 0.02 * (k % 2), 0.012, ICE, sides=4)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.23 * s, 0.0, 0.84)
        arm = Part(nm, S, body, jit=0.006)
        if s > 0:   # left arm raised, right arm hanging low and reaching
            pts = [S + V(-0.04, 0, 0), S, V(0.42, -0.04, 0.94), V(0.6, -0.12, 1.02), V(0.74, -0.2, 0.98)]
        else:
            pts = [S + V(0.04, 0, 0), S, V(-0.4, -0.06, 0.8), V(-0.58, -0.16, 0.78), V(-0.7, -0.26, 0.86)]
        arm.loft(pts, [0.035, 0.034, 0.028, 0.022, 0.016], TWIG, sides=5, fm=lambda i, k: TWIG2 if k == 0 else TWIG)
        E = pts[-1]
        d = (pts[-1] - pts[-2]).normalized()
        for kk, off in enumerate((V(0.06 * s, -0.05, 0.06), V(0.09 * s, -0.04, -0.02), V(0.05 * s, -0.08, -0.07),
                                  V(0.02 * s, 0.03, 0.1))):
            f1 = E + d * 0.04 + off
            arm.loft([E, f1, f1 + off * 0.6 + V(0, -0.02, 0.0)], [0.012, 0.008, 0.0], TWIG, sides=3, j=0.002)
        for t, off in ((0.35, V(0, 0.04, 0.1)), (0.6, V(0.03 * s, -0.08, -0.06))):
            p, tg = poly_at(pts, t)
            arm.cone(p, p + off, 0.01, TWIG2, sides=3, j=0.002)
        arm.ico(pts[2] + V(0, 0, 0.03), (0.05, 0.035, 0.015), SNOW, sub=1, j=0.006)     # snow on the branch


# ============================================================================
# 雪球 snowball — a rolling ball of dirty snow with coal eyes and twigs, left when the snowking breaks
# (Head sits on the root so the eyes stay to the front while the Body rolls)
# ============================================================================
def m_snowball():
    SNOW = mat('SnowDirty', '#a3aab5', rough=0.95)
    SNOW2 = mat('SnowShadow', '#8e97a5', rough=0.95)
    GRIT = mat('SnowGrit', '#4a4644', rough=1.0)
    COAL = mat('Coal', '#141215', rough=0.6)
    GLOW = mat('EyeColdGlow', '#a8dcff', emit=4.0)
    TWIG = mat('BranchInk', '#251c15', rough=0.95)

    C = V(0, 0, 0.23)
    body = Part('Body', C, None, jit=0.01)
    _lumpy(body, C, (0.23, 0.22, 0.22), SNOW, SNOW2, seed=31, dents=6, depth=0.2)
    rng = random.Random(33)
    for i in range(10):
        a = rng.uniform(0, 2 * pi)
        z = rng.uniform(-0.8, 0.8)
        d = V(math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)
        body.ico(C + d * 0.215, (0.03, 0.03, 0.012), GRIT if i % 3 else SNOW2, sub=0, j=0.006)
    for (d, L) in ((V(0.8, 0.3, 0.5), 0.16), (V(-0.6, 0.5, 0.6), 0.2), (V(0.2, 0.9, -0.1), 0.14),
                   (V(-0.7, -0.2, -0.3), 0.12)):
        d = d.normalized()
        b = C + d * 0.17
        e = C + d * (0.17 + L)
        body.loft([b, b.lerp(e, 0.55) + V(0.01, 0, 0.01), e], [0.012, 0.009, 0.0], TWIG, sides=3)
        u, v = _basis(d)
        f = b.lerp(e, 0.6)
        body.cone(f, f + u * 0.05 + d * 0.03, 0.005, TWIG, sides=3, j=0.0)

    hd = Part('Head', C + V(0, -0.2, 0.05), None, jit=0.002)
    for s in (1, -1):
        e = C + V(0.075 * s, -0.205, 0.06 + 0.01 * s)
        hd.ico(e, (0.034, 0.022, 0.03), COAL, sub=1, j=0.002)
        hd.ico(e + V(0, -0.016, 0.0), (0.012, 0.007, 0.012), GLOW, sub=1, j=0.0)
    for k, x in enumerate((-0.05, -0.02, 0.01, 0.04)):
        hd.ico(C + V(x, -0.212, -0.02 - 4.0 * (x + 0.005) ** 2), 0.012, COAL, sub=0, j=0.002)


# ============================================================================
# 屋顶上的黑猫 blackcat — roof boss: a huge lean black cat, back arched and bristling, a long tail
# curled into a question mark, very bright yellow-green eyes; pale whiskers, ear rims and
# a tarnished collar bell are the rim-friendly accent
# ============================================================================
def m_blackcat():
    FUR = mat('CatInk', '#121016', rough=0.8)
    FUR2 = mat('CatInkSheen', '#24212c', rough=0.7)
    PALE = mat('CatPaleRim', '#b4b1aa', rough=0.6)
    MOUTH = mat('CatMouthDark', '#3a161c', rough=0.6)
    COLLAR = mat('CatCollarInk', '#2a1a1e', rough=0.9)
    EYE = mat('EyeCatGreen', '#d2ff3c', emit=9.0)
    PUPIL = mat('FaceVoid', '#050405')

    body = Part('Body', (0, 0, 0.85), None, jit=0.008)
    spine = [V(0, -0.27, 0.8), V(0, -0.16, 0.98), V(0, -0.02, 1.07), V(0, 0.13, 1.02), V(0, 0.26, 0.86),
             V(0, 0.32, 0.76)]
    body.loft(spine, [0.11, 0.105, 0.09, 0.09, 0.1, 0.09], FUR, sides=8)
    body.ico(V(0, -0.24, 0.74), (0.1, 0.12, 0.15), FUR, sub=1, j=0.01)              # deep narrow chest
    body.ico(V(0, 0.25, 0.78), (0.1, 0.11, 0.12), FUR, sub=1, j=0.01)               # haunches
    for i in range(13):                                                          # fur bristling along the arch
        p, tg = poly_at(spine, 0.08 + 0.065 * i)
        up = tg.cross(V(1, 0, 0)).normalized()
        if up.z < 0:
            up = -up
        for sd in (-1, 1) if i % 2 else (0,):
            b = p + up * 0.075 + V(0.035 * sd, 0, 0)
            L = 0.07 + 0.05 * math.sin(i * 0.5) ** 2
            body.cone(b, b + up * L + tg * 0.03 + V(0.03 * sd, 0, 0), 0.022, FUR2 if (i + sd) % 2 else FUR, sides=3,
                      j=0.003)
    # the collar and its bell
    ring = _ring_pts(V(0, -0.33, 0.9), V(0, -0.55, 0.85), 0.085, n=10, wob=0.0)
    body.loft(ring, [0.018] * len(ring), COLLAR, sides=4, cap0=False, cap1=False)
    bell = V(0, -0.38, 0.81)
    body.ico(bell, 0.035, PALE, sub=1, j=0.0)
    body.bar(bell + V(-0.025, -0.02, -0.012), bell + V(0.025, -0.02, -0.012), 0.005, PUPIL, sides=3, j=0.0)

    H = V(0, -0.46, 1.02)
    hd = Part('Head', V(0, -0.34, 0.92), body, jit=0.005)
    hd.loft([V(0, -0.3, 0.88), V(0, -0.38, 0.96)], [0.07, 0.075], FUR, sides=6, cap0=False)
    hd.ico(H, (0.115, 0.1, 0.095), FUR, sub=2)
    hd.ico(H + V(0, -0.085, -0.035), (0.058, 0.05, 0.042), FUR2, sub=1)               # muzzle
    hd.ico(H + V(0, -0.13, -0.02), (0.014, 0.01, 0.01), PUPIL, sub=0, j=0.0)          # nose
    for s in (1, -1):
        hd.ico(H + V(0.1 * s, -0.01, -0.03), (0.04, 0.05, 0.04), FUR, sub=1)          # cheek ruffs
        base = H + V(0.065 * s, 0.01, 0.06)
        tip = H + V(0.13 * s, 0.03, 0.22)
        hd.loft([base, tip], [0.05, 0.0], FUR, sides=3)
        hd.loft([base + V(-0.01 * s, -0.03, 0.0), tip + V(-0.005 * s, -0.015, -0.02)], [0.03, 0.0], PALE, sides=3,
                j=0.0)                                                           # pale inner ear rim
        hd.cone(tip + V(0, 0, -0.01), tip + V(0.01 * s, 0.0, 0.05), 0.006, PALE, sides=3, j=0.0)   # ear tuft
        e = H + V(0.048 * s, -0.088, 0.02)
        hd.ico(e, (0.036, 0.016, 0.025), EYE, sub=1, rot=(0, rad(-18 * s), 0), j=0.0)
        hd.bar(e + V(0, -0.014, 0.018), e + V(0, -0.014, -0.018), 0.005, PUPIL, sides=3, j=0.0)
        for k in range(3):                                                       # whiskers
            m0 = H + V(0.04 * s, -0.12, -0.03 - 0.008 * k)
            hd.bar(m0, m0 + V((0.2 + 0.02 * k) * s, -0.03, 0.04 - 0.035 * k), 0.003, PALE, sides=3, j=0.0)
        hd.cone(H + V(0.02 * s, -0.115, -0.06), H + V(0.022 * s, -0.12, -0.1), 0.008, PALE, sides=3, j=0.0)  # fangs
    hd.ico(H + V(0, -0.1, -0.065), (0.035, 0.02, 0.012), MOUTH, sub=0, j=0.0)

    tl = Part('Tail', V(0, 0.32, 0.8), body, jit=0.004)
    tpts = [V(0, 0.32, 0.8), V(0.01, 0.43, 0.92), V(0.02, 0.48, 1.12), V(0.02, 0.46, 1.32), V(0.01, 0.38, 1.46),
            V(0, 0.27, 1.48), V(0, 0.21, 1.4), V(0, 0.22, 1.32)]
    tl.loft(tpts, [0.045, 0.042, 0.038, 0.035, 0.032, 0.03, 0.026, 0.012], FUR, sides=6)
    for t in (0.3, 0.5, 0.7):
        p, tg = poly_at(tpts, t)
        for sd in (1, -1):
            tl.cone(p, p + V(0.05 * sd, 0, 0) + tg * 0.03, 0.014, FUR2, sides=3, j=0.002)

    legs = (('LegFL', 1, V(0.07, -0.25, 0.7), [V(0.08, -0.2, 0.42), V(0.08, -0.27, 0.12), V(0.08, -0.3, 0.03)]),
            ('LegFR', -1, V(-0.07, -0.25, 0.7), [V(-0.08, -0.2, 0.42), V(-0.08, -0.27, 0.12), V(-0.08, -0.3, 0.03)]),
            ('LegBL', 1, V(0.08, 0.26, 0.74), [V(0.09, 0.16, 0.46), V(0.09, 0.32, 0.18), V(0.09, 0.28, 0.03)]),
            ('LegBR', -1, V(-0.08, 0.26, 0.74), [V(-0.09, 0.16, 0.46), V(-0.09, 0.32, 0.18), V(-0.09, 0.28, 0.03)]))
    for nm, s, hip, rest in legs:
        lg = Part(nm, hip, body, jit=0.004)
        back = 'B' in nm
        lg.loft([hip] + rest, [0.065 if back else 0.055, 0.04, 0.03, 0.028], FUR, sides=6)
        p = rest[-1]
        lg.ico(p + V(0, -0.03, -0.0), (0.04, 0.06, 0.028), FUR, sub=1, j=0.003)
        for kk in (-1, 0, 1):                                                    # claws
            lg.cone(p + V(0.02 * kk, -0.08, 0.0), p + V(0.022 * kk, -0.1, -0.02), 0.005, PALE, sides=3, j=0.0)


FOES.update({'pigeon': m_pigeon, 'icicle': m_icicle, 'snowman': m_snowman, 'vane': m_vane, 'vane2': m_vane2,
             'snowking': m_snowking, 'snowball': m_snowball, 'blackcat': m_blackcat})
FOE_PARTS.update({
    'pigeon': ['Body', 'Head', 'Tail', 'WingL', 'WingR'],
    'icicle': ['Body', 'Head', 'Lance', 'Leg_1', 'Leg_2', 'Leg_3', 'Leg_4'],
    'snowman': ['Body', 'Head', 'ArmL', 'ArmR'],
    'vane': ['Body', 'Head', 'Tail'],
    'vane2': ['Body', 'Head', 'Tail', 'LegL', 'LegR'],
    'snowking': ['Body', 'Head', 'Crown', 'ArmL', 'ArmR'],
    'snowball': ['Body', 'Head'],
    'blackcat': ['Body', 'Head', 'Tail', 'LegFL', 'LegFR', 'LegBL', 'LegBR'],
})


# ============================================================================
# Living room (客厅, electric + wind) — the TV left on in a dark living room: blue-white static
# glow is the key light, cables snake across the carpet, the old sofa sags in the dark.
# Appliances are dull plastic and veneer; the pale parts (static, chrome, yellowed plastic) read
# at night, eyes are LEDs and switch-lights.
# ============================================================================
def _tree(root):
    """root and every Part built under it so far (for scaling a finished model)."""
    from rig_base import PARTS
    out = [root]
    for P in PARTS:
        q = P.parent
        while q is not None and q is not root:
            q = q.parent
        if q is root:
            out.append(P)
    return out


def _cord(part, pts, r, m, sides=5, j=0.0):
    """A cable: a constant-radius loft along a polyline."""
    part.loft(pts, [r] * len(pts), m, sides=sides, j=j)


def _aim(d):
    """Euler that turns local +Y onto direction d (local Z stays as close to up as it can)."""
    return Vector(d).normalized().to_track_quat('Y', 'Z').to_euler()


def _plug(part, p, d, body_m, pin_m, w=0.06, L=0.08, h=0.035, pins=2, ground=False):
    """A mains plug at p, its pins pointing along d (the cord joins at the back)."""
    d = Vector(d).normalized()
    e = _aim(d)
    M = e.to_matrix()
    c = Vector(p) + d * (L * 0.5)
    part.box(c, (w, L, h), body_m, rot=e, j=0.0)
    part.box(c - d * (L * 0.5), (w * 0.6, 0.02, h * 0.7), body_m, rot=e, j=0.0)      # strain relief
    xs = (-0.3, 0.3) if pins == 2 else (-0.33, 0.0, 0.33)
    for i, x in enumerate(xs):
        a = c + d * (L * 0.5) + M @ V(x * w, 0, 0)
        if ground and i == 1:
            a = a + M @ V(0, 0, h * 0.25)
        part.bar(a, a + d * L * 0.55, w * 0.07, pin_m, sides=4, j=0.0)


def _rect(c, w, h, y):
    """Rectangle (x-z plane) ring at depth y around centre c (for tapering CRT backs)."""
    c = Vector(c)
    return [V(c.x - w / 2, y, c.z - h / 2), V(c.x + w / 2, y, c.z - h / 2), V(c.x + w / 2, y, c.z + h / 2),
            V(c.x - w / 2, y, c.z + h / 2)]


def _screen(part, c, w, h, bulge, m, nx=6, nz=5):
    """A slightly bulging CRT face in the x-z plane facing -Y, centred on c (the part's pivot).
    The game draws static on it with night/static.gdshader (uv from local x/z), so keep it flat-ish."""
    c = Vector(c)
    rows = []
    for iz in range(nz + 1):
        v = iz / nz - 0.5
        row = []
        for ix in range(nx + 1):
            u = ix / nx - 0.5
            k = 1.0 - (2 * u) ** 2 * 0.5 - (2 * v) ** 2 * 0.5
            row.append(c + V(u * w, -bulge * k, v * h))
        rows.append(row)
    part.rings(rows, m, closed=False, j=0.0)


# ============================================================================
# 雪花电视 tv — a small old CRT on a spindly stand, rabbit-ear antenna, the screen full of
# blue-white snow (animated by the game). A device: no face, just the screen glaring at you.
# ============================================================================
def m_tv():
    CASE = mat('TvCaseBrown', '#2e2620', rough=0.55)
    CASE2 = mat('TvCaseDark', '#1b1715', rough=0.6)
    BEZEL = mat('TvBezelInk', '#121113', rough=0.5)
    METAL = mat('TvChrome', '#9aa3ad', rough=0.3)
    KNOB = mat('TvKnobCream', '#b3aa96', rough=0.5)
    WOOD = mat('TvStandWood', '#2a1c14', rough=0.8)
    GRILLE = mat('TvGrilleDark', '#0c0b0c', rough=0.9)
    LED = mat('TvPowerLed', '#ff4a2a', emit=5.0)
    SNOW = mat('TvStatic', '#cfe2ff', emit=3.0)
    CORD = mat('CordBlack', '#101012', rough=0.6)

    body = Part('Body', (0, 0, 0.3), None, jit=0.002)
    # spindly stand: a thin shelf on four splayed legs
    body.box(V(0, 0.03, 0.17), (0.56, 0.42, 0.03), WOOD, j=0.002)
    for sx in (1, -1):
        for sy in (1, -1):
            top = V(0.22 * sx, 0.03 + 0.15 * sy, 0.16)
            body.loft([top, top + V(0.04 * sx, 0.03 * sy, -0.16)], [0.022, 0.014], WOOD, sides=5)
            body.lathe([(0.0, 0.016), (0.02, 0.016)], METAL, sides=5,
                       center=(top.x + 0.04 * sx, top.y + 0.03 * sy, 0), cap0=True)       # brass ferrules
    # the set: front bezel box, then the tube tapering away at the back
    Z0, Z1, W = 0.19, 0.61, 0.56
    zc = (Z0 + Z1) / 2
    body.box(V(0, -0.1, zc), (W, 0.12, Z1 - Z0), CASE)
    body.rings([_rect(V(0, 0, zc), W - 0.02, Z1 - Z0 - 0.02, -0.04), _rect(V(0, 0, zc + 0.02), 0.4, 0.3, 0.16),
                _rect(V(0, 0, zc + 0.02), 0.28, 0.2, 0.25)], CASE2, cap1=True)
    for k in range(5):                                                       # vent slots on the back
        body.box(V(0, 0.2 + 0.01 * k, zc + 0.12 - 0.012 * k), (0.2, 0.012, 0.006), GRILLE, rot=(rad(-50), 0, 0), j=0.0)
    # bezel round the screen (left part of the front), the control strip on the right
    SX, SW, SH = -0.06, 0.38, 0.3
    body.box(V(SX, -0.162, zc), (SW + 0.05, 0.012, SH + 0.05), BEZEL, j=0.0)
    body.box(V(0.205, -0.162, zc), (0.11, 0.008, 0.36), CASE2, j=0.0)
    for k, z in enumerate((zc + 0.11, zc + 0.03)):
        P = V(0.205, -0.166, z)
        body.loft([P, P + V(0, -0.03, 0)], [0.032, 0.03], KNOB, sides=8)
        body.box(P + V(0, -0.032, 0.0), (0.008, 0.006, 0.05), CASE2, rot=(0, rad(30 + 70 * k), 0), j=0.0)
    for k in range(5):
        body.box(V(0.205, -0.168, zc - 0.05 - 0.022 * k), (0.08, 0.008, 0.008), GRILLE, j=0.0)
    body.ico(V(0.235, -0.17, zc - 0.155), 0.01, LED, sub=1, j=0.0)
    body.box(V(0, -0.1, Z1 + 0.005), (W - 0.04, 0.1, 0.01), CASE2, j=0.0)                # chipped top trim
    # power cord out of the back, down to the floor
    _cord(body, [V(0.1, 0.22, zc - 0.05), V(0.14, 0.3, zc - 0.1), V(0.16, 0.34, 0.08), V(0.2, 0.38, 0.012),
                 V(0.32, 0.44, 0.012)], 0.012, CORD)

    scr = Part('Screen', V(SX, -0.168, zc), body, jit=0.0)
    _screen(scr, V(SX, -0.168, zc), SW, SH, 0.025, SNOW)

    # rabbit ears on a little dome
    A = V(-0.02, 0.06, Z1 + 0.01)
    ant = Part('Antenna', A, body, jit=0.001)
    ant.lathe([(A.z, 0.07, 0.05), (A.z + 0.03, 0.06, 0.045), (A.z + 0.05, 0.03)], CASE2, sides=8,
              center=(A.x, A.y, 0))
    ant.lathe([(A.z + 0.05, 0.012), (A.z + 0.07, 0.012)], METAL, sides=6, center=(A.x, A.y, 0))
    for s, d, L in ((1, V(0.55, 0.1, 1.0), 0.42), (-1, V(-0.75, 0.05, 0.85), 0.36)):
        d = d.normalized()
        b = A + V(0.01 * s, 0, 0.06)
        mid = b + d * L * 0.55
        tip = b + d * L + (V(0.06, 0.02, -0.04) if s < 0 else V(0, 0, 0))   # the left ear is bent
        ant.loft([b, mid], [0.008, 0.007], METAL, sides=4)
        ant.loft([mid, tip], [0.0055, 0.0045], METAL, sides=4)
        ant.ico(tip, 0.013, METAL, sub=1, j=0.0)
    ant.box(V(0.05, 0.06, Z1 + 0.04), (0.05, 0.015, 0.012), KNOB, j=0.0)                # tuning tab


# ============================================================================
# 落地扇 fan — a standing electric fan: heavy round base, chrome pole, wire cage, three pale
# blades that spin (Blades). Front (-Y) is where it blows.
# ============================================================================
def m_floorfan():
    PLAST = mat('FanPlasticCream', '#8f8a7c', rough=0.5)
    PLAST2 = mat('FanPlasticDark', '#2a2a2d', rough=0.5)
    CHROME = mat('FanChrome', '#a6afb8', rough=0.25)
    BLADE = mat('FanBladePale', '#9fb4c4', rough=0.35)
    BLADE2 = mat('FanBladeEdge', '#c7d6e2', rough=0.35)
    BTN = mat('FanButtonPale', '#c9c3b2', rough=0.5)
    LED = mat('FanLedBlue', '#5ab4ff', emit=5.0)
    CORD = mat('CordBlack', '#101012', rough=0.6)

    body = Part('Body', (0, 0, 0.05), None, jit=0.002)
    body.lathe([(0.0, 0.2), (0.03, 0.21), (0.05, 0.19), (0.07, 0.12), (0.09, 0.06)], PLAST2, sides=12)
    for k, x in enumerate((-0.06, 0.0, 0.06)):                                  # speed buttons on the front
        body.box(V(x, -0.15, 0.06 - 0.005 * k), (0.04, 0.03, 0.02), BTN if k != 1 else PLAST, rot=(rad(25), 0, 0),
                 j=0.0)
    body.ico(V(0.11, -0.14, 0.055), 0.009, LED, sub=1, j=0.0)
    body.lathe([(0.08, 0.025), (0.45, 0.02)], CHROME, sides=8)
    body.lathe([(0.44, 0.03), (0.48, 0.03)], PLAST2, sides=8)                        # height collar
    body.lathe([(0.47, 0.014), (0.74, 0.014)], CHROME, sides=6)
    _cord(body, [V(0, 0.18, 0.02), V(0.05, 0.28, 0.01), V(0.18, 0.38, 0.01), V(0.25, 0.48, 0.01)], 0.01, CORD)

    H = V(0, 0.0, 0.78)
    hd = Part('Head', H, body, jit=0.002)
    hd.box(H + V(0, 0.02, -0.02), (0.05, 0.06, 0.06), PLAST2, j=0.0)                    # tilt joint
    hd.loft([H + V(0, -0.03, 0.06), H + V(0, 0.05, 0.06), H + V(0, 0.13, 0.06), H + V(0, 0.17, 0.06)],
            [0.07, 0.085, 0.075, 0.03], PLAST, sides=10)                                  # motor housing
    hd.lathe([(H.z + 0.12, 0.012), (H.z + 0.16, 0.016)], PLAST2, sides=6, center=(0, 0.08, 0))  # oscillation knob
    C = H + V(0, -0.1, 0.06)                                                            # cage centre
    R = 0.25
    for y, r in ((C.y - 0.06, R), (C.y + 0.05, R * 0.97)):
        hd.torus(V(C.x, y, C.z), r, 0.008, CHROME, axis='Y', segs=20, sides=4)
    hd.torus(V(C.x, C.y - 0.005, C.z), R + 0.012, 0.012, PLAST, axis='Y', segs=20, sides=4)   # clip ring
    for k in range(16):                                                                  # cage wires
        a = 2 * pi * k / 16
        d = V(math.cos(a), 0, math.sin(a))
        hd.loft([C + V(0, -0.09, 0) + d * 0.05, C + V(0, -0.08, 0) + d * 0.16, C + V(0, -0.06, 0) + d * R],
                [0.004] * 3, CHROME, sides=3)
        hd.loft([C + V(0, 0.05, 0) + d * R * 0.97, C + V(0, 0.07, 0) + d * 0.14, C + V(0, 0.08, 0) + d * 0.08],
                [0.004] * 3, CHROME, sides=3)
    hd.torus(V(C.x, C.y - 0.085, C.z), 0.1, 0.004, CHROME, axis='Y', segs=12, sides=3)
    hd.loft([C + V(0, -0.1, 0), C + V(0, -0.088, 0)], [0.05, 0.055], PLAST, sides=10)     # front badge
    hd.disc(C + V(0, -0.101, 0), V(0, -1, 0), 0.035, PLAST2, sides=10, j=0.0)

    bl = Part('Blades', C, hd, jit=0.0)
    bl.loft([C + V(0, -0.04, 0), C + V(0, 0.0, 0), C + V(0, 0.02, 0)], [0.035, 0.045, 0.04], PLAST2, sides=8)
    for k in range(3):
        a = 2 * pi * k / 3 + 0.3
        d = V(math.cos(a), 0, math.sin(a))
        n = V(-math.sin(a), 0, math.cos(a))                     # sweep direction in the blade plane
        phi = rad(28)                                           # blade pitch
        q = n * math.cos(phi) + V(0, 1, 0) * math.sin(phi)      # chord direction
        th = -n * math.sin(phi) + V(0, 1, 0) * math.cos(phi)    # thickness direction
        rings = []
        for i in range(6):
            u = i / 5
            p = C + d * (0.035 + 0.185 * u) + n * 0.035 * u * u + V(0, -0.012, 0)
            w = 0.03 + 0.05 * math.sin(min(u, 0.92) * pi * 0.9)
            if i == 5:
                w *= 0.6
            sk = n * 0.02 * u                                   # swept-back tip
            rings.append([p + sk + q * w, p + sk + th * 0.004, p + sk - q * w * 0.8, p + sk - th * 0.004])
        bl.rings(rings, BLADE if k else BLADE2, cap0=True, cap1=True)


# ============================================================================
# 遥控器 remote — a TV remote come alive: grey-black slab, rubber buttons, a red IR LED eye
# glowing at the front tip, six little wire legs (Leg_1..Leg_4 + the front pair in Body)
# ============================================================================
def m_remote():
    from mathutils import Matrix
    SHELL = mat('RemoteShell', '#232327', rough=0.45)
    SHELL2 = mat('RemoteShellEdge', '#3a3a40', rough=0.45)
    RUB = mat('RemoteRubberGrey', '#6e6e76', rough=0.9)
    RUB2 = mat('RemoteRubberPale', '#a8a8ae', rough=0.9)
    RED = mat('RemotePowerRed', '#8a2420', rough=0.8)
    BLUE = mat('RemoteRubberBlue', '#2e4a7a', rough=0.8)
    LED = mat('EyeIrRed', '#ff2a1e', emit=7.0)
    LENS = mat('IrLensDark', '#3a0a0a', rough=0.2)
    LEG = mat('RemoteLegInk', '#141416', rough=0.6)

    C = V(0, 0, 0.13)
    body = Part('Body', C, None, jit=0.002)
    L, Wd, T = 0.5, 0.15, 0.05
    prof = [(-L / 2, 0.055, 0.02), (-L / 2 + 0.03, 0.07, 0.025), (-0.05, 0.075, 0.025), (0.12, 0.065, 0.025),
            (L / 2 - 0.02, 0.07, 0.025), (L / 2, 0.06, 0.02)]
    rings = []
    for y, hw, hh in prof:                       # rounded slab: 8-point ring per station along Y
        rings.append([V(C.x + hw * x, C.y + y, C.z + hh * z) for x, z in
                      ((-1, -0.6), (-0.7, -1), (0.7, -1), (1, -0.6), (1, 0.6), (0.7, 1), (-0.7, 1), (-1, 0.6))])
    body.rings(rings, SHELL, cap0=True, cap1=True, fm=lambda i, k: SHELL2 if k in (0, 3) else SHELL)
    top = C.z + 0.026
    # buttons: power, d-pad ring, number grid, volume rockers
    body.lathe([(top, 0.018), (top + 0.012, 0.014)], RED, sides=8, center=(0.03, C.y - 0.2, 0))
    body.torus(V(0, C.y - 0.1, top + 0.004), 0.032, 0.008, RUB, segs=12, sides=4)
    body.lathe([(top, 0.016), (top + 0.01, 0.014)], RUB2, sides=8, center=(0, C.y - 0.1, 0))
    for r in range(4):
        for c in range(3):
            body.box(V(-0.035 + 0.035 * c, C.y - 0.03 + 0.042 * r, top + 0.005), (0.024, 0.026, 0.012),
                     RUB2 if (r + c) % 4 else BLUE, j=0.0)
    for s in (1, -1):
        body.box(V(0.05 * s, C.y + 0.19, top + 0.005), (0.022, 0.06, 0.012), RUB, j=0.0)
    body.box(V(0, C.y + 0.17, C.z - 0.027), (0.11, 0.13, 0.004), SHELL2, j=0.0)              # battery lid seam
    # the IR eye: a dark lens window with a hot red LED behind it
    F = V(0, C.y - L / 2 - 0.004, C.z + 0.004)
    body.ico(F, (0.04, 0.012, 0.016), LENS, sub=1, j=0.0)
    body.ico(F + V(0, -0.007, 0), (0.024, 0.01, 0.014), LED, sub=1, j=0.0)
    # the front pair of legs ride with the body (they paw at the air)
    body.xf(body.bm.verts[:], Matrix.Rotation(rad(-12), 3, 'X'), C)     # nose up a little
    for i, (s, y) in enumerate(((1, -0.12), (-1, -0.12), (1, 0.13), (-1, 0.13))):
        hip = C + V(0.06 * s, y, -0.02)
        lg = Part('Leg_%d' % (i + 1), hip, body, jit=0.0)
        knee = hip + V(0.065 * s, -0.01, 0.025)
        foot = hip + V(0.09 * s, -0.02, -hip.z + 0.005)
        lg.loft([hip, knee, foot], [0.013, 0.011, 0.008], LEG, sides=4)
        lg.ico(foot, (0.014, 0.018, 0.006), LEG, sub=0, j=0.0)
    for P in _tree(body):                                        # a size up, it is tiny on the board
        P.xf(P.bm.verts[:], Matrix.Scale(1.3, 3))
        P.pivot = P.pivot * 1.3


# ============================================================================
# 有线鼠标 mouse — a wired computer mouse that crept off the desk: yellowed beige shell, two
# buttons like a brow over red pinprick eyes, a scroll wheel, the long cord tail ending in a
# USB plug, a red optical glow under its belly
# ============================================================================
def m_mouse():
    SHELL = mat('MouseBeige', '#8f877a', rough=0.5)
    SHELL2 = mat('MouseBeigeDark', '#5c564d', rough=0.55)
    BASE = mat('MouseBaseGrey', '#26262a', rough=0.6)
    WHEEL = mat('MouseWheelRubber', '#1a1a1c', rough=0.9)
    GLOW = mat('MouseOpticalRed', '#ff2a2a', emit=8.0)
    EYE = mat('EyeMouseRed', '#ff4a3a', emit=6.0)
    CORD = mat('MouseCordGrey', '#55555e', rough=0.6)
    USB = mat('UsbSteel', '#a0a8b0', rough=0.3)
    USB2 = mat('UsbPlasticBlack', '#141416', rough=0.5)

    C = V(0, 0, 0.07)
    body = Part('Body', C, None, jit=0.002)
    body.box(V(0, 0.0, 0.03), (0.17, 0.27, 0.02), BASE, j=0.0)
    prof = [(0.03, 0.085, 0.13, 0.0), (0.055, 0.09, 0.14, 0.0), (0.085, 0.08, 0.13, 0.01), (0.105, 0.06, 0.1, 0.03),
            (0.118, 0.03, 0.06, 0.04), (0.121, 0.0, 0.0, 0.04)]
    body.lathe(prof, SHELL, sides=12, fm=lambda i, k: SHELL2 if i == 0 else SHELL)
    # glowing red belly light (spills onto the floor)
    body.disc(V(0, -0.02, 0.019), V(0, 0, -1), (0.05, 0.03), GLOW, sides=8, j=0.0)
    body.ico(V(0, -0.02, 0.015), (0.02, 0.015, 0.006), GLOW, sub=1, j=0.0)
    # button seam and the split between the two buttons
    body.box(V(0, -0.075, 0.1), (0.008, 0.12, 0.012), BASE, rot=(rad(-22), 0, 0), j=0.0)
    body.box(V(0, -0.012, 0.114), (0.15, 0.008, 0.01), BASE, j=0.0)
    for s in (1, -1):                                                    # pinprick eyes under the button lip
        body.ico(V(0.035 * s, -0.13, 0.062), (0.02, 0.008, 0.012), BASE, sub=1, j=0.0)
        body.ico(V(0.035 * s, -0.136, 0.064), (0.012, 0.005, 0.008), EYE, sub=1, j=0.0)
    for s in (1, -1):                                                    # tiny feet
        for y in (-0.08, 0.07):
            body.ico(V(0.07 * s, y, 0.012), (0.022, 0.03, 0.012), BASE, sub=1, j=0.0)
    wh = Part('Wheel', V(0, -0.05, 0.11), body, jit=0.0)
    wh.loft([V(-0.009, -0.05, 0.11), V(0.009, -0.05, 0.11)], [0.022, 0.022], WHEEL, sides=10)
    tl = Part('Tail', V(0, 0.13, 0.05), body, jit=0.0)
    pts = [V(0, 0.13, 0.05), V(0, 0.2, 0.03), V(0.06, 0.28, 0.012), V(0.15, 0.3, 0.012), V(0.2, 0.22, 0.012),
           V(0.16, 0.13, 0.012), V(0.24, 0.07, 0.03), V(0.3, 0.04, 0.06)]
    _cord(tl, pts, 0.011, CORD)
    tl.loft([V(0, 0.13, 0.05), V(0, 0.16, 0.045)], [0.016, 0.012], SHELL2, sides=6)            # strain relief
    d = (pts[-1] - pts[-2]).normalized()
    e = _aim(d)
    tl.box(pts[-1] + d * 0.03, (0.045, 0.06, 0.025), USB2, rot=e, j=0.0)
    tl.box(pts[-1] + d * 0.075, (0.04, 0.04, 0.016), USB, rot=e, j=0.0)
    tl.box(pts[-1] + d * 0.08, (0.03, 0.03, 0.006), USB2, rot=e, j=0.0)
    from mathutils import Matrix                                       # the whole mouse a size up
    for P in (body, wh, tl):
        P.xf(P.bm.verts[:], Matrix.Scale(1.55, 3))
        P.pivot = P.pivot * 1.55


# ============================================================================
# 扫地机器人 roomba — a round robot vacuum: low wide disc, black bumper round the front, two
# side brushes (Brush_1, Brush_2) that spin when it moves, one blinking status light (Light)
# ============================================================================
def m_roomba():
    TOP = mat('RoombaTopGrey', '#3a3c42', rough=0.35)
    TOP2 = mat('RoombaTopRing', '#5a5e66', rough=0.3)
    BUMP = mat('RoombaBumperBlack', '#151517', rough=0.6)
    BIN = mat('RoombaBinGrey', '#26272b', rough=0.5)
    BTN = mat('RoombaButtonPale', '#b9bec6', rough=0.4)
    BRISTLE = mat('RoombaBristle', '#8a8f96', rough=0.9)
    LIGHT = mat('RoombaLightCyan', '#4affd2', emit=7.0)
    SENS = mat('RoombaSensorDark', '#0a0b0c', rough=0.15)
    DUST = mat('RoombaDustFluff', '#6f6a64', rough=1.0)

    body = Part('Body', (0, 0, 0.06), None, jit=0.0015)
    body.lathe([(0.012, 0.29), (0.03, 0.31), (0.085, 0.31), (0.1, 0.29), (0.105, 0.2), (0.106, 0.0)], TOP,
               sides=24, fm=lambda i, k: TOP2 if i == 3 else TOP)
    body.lathe([(0.1, 0.12), (0.112, 0.12)], TOP2, sides=20, cap0=False, cap1=True)
    # bumper: a thicker black band round the front half
    rings = []
    for z in (0.025, 0.09):
        ring = []
        for k in range(13):
            a = pi + pi * k / 12
            ring.append(V(math.cos(a) * 0.325, math.sin(a) * 0.325, z))
        rings.append(ring)
    inner = [[V(p.x * 0.95, p.y * 0.95, p.z) for p in rings[1]], [V(p.x * 0.95, p.y * 0.95, p.z) for p in rings[0]]]
    body.rings(rings + inner, BUMP, closed=False, loop=True)
    body.box(V(0, 0.2, 0.106), (0.22, 0.06, 0.006), BIN, j=0.0)                       # dust bin lid seam
    body.box(V(0, 0.26, 0.06), (0.16, 0.04, 0.04), BIN, j=0.0)
    body.ico(V(0.08, 0.29, 0.03), (0.04, 0.02, 0.02), DUST, sub=1, j=0.005)            # fluff stuck in the bin
    body.lathe([(0.112, 0.045), (0.12, 0.04)], BTN, sides=12, center=(0, -0.02, 0))       # the big CLEAN button
    body.ico(V(0, -0.255, 0.075), (0.05, 0.03, 0.018), SENS, sub=1, j=0.0)              # cliff/IR sensor window
    for s in (1, -1):
        body.ico(V(0.18 * s, -0.08, 0.012), (0.035, 0.06, 0.012), BUMP, sub=1, j=0.0)   # wheels peeking
    lt = Part('Light', V(0, -0.12, 0.112), body, jit=0.0)
    lt.ico(V(0, -0.12, 0.116), (0.025, 0.018, 0.012), LIGHT, sub=1, j=0.0)
    for i, s in enumerate((1, -1)):
        P = V(0.2 * s, -0.2, 0.012)
        br = Part('Brush_%d' % (i + 1), P, body, jit=0.0)
        br.lathe([(P.z - 0.004, 0.018), (P.z + 0.012, 0.014)], BUMP, sides=6, center=(P.x, P.y, 0))
        for k in range(4):
            a = 2 * pi * k / 4 + 0.3 * s
            d = V(math.cos(a), math.sin(a), 0)
            br.loft([P + d * 0.01, P + d * 0.08 + V(0, 0, -0.004), P + d * 0.13 + V(0.01 * s, 0, -0.008)],
                    [0.005, 0.009, 0.004], BRISTLE, sides=3)


# ============================================================================
# 深夜没关的电视 crt — living-room boss: a big console TV in a sagging wooden cabinet on splayed
# legs, its bent antenna like horns, the screen full of snow with two pale eyes in it (drawn by
# the game shader), the speaker grille a mouth, two thick cables for arms
# ============================================================================
def m_crt():
    WOOD = mat('ConsoleWalnut', '#3a2618', rough=0.7)
    WOOD2 = mat('ConsoleWalnutDark', '#24170f', rough=0.75)
    VENEER = mat('ConsoleVeneerPeel', '#5a3e28', rough=0.85)
    BEZEL = mat('ConsoleBezelInk', '#141215', rough=0.45)
    CLOTH = mat('SpeakerClothDark', '#2c2620', rough=1.0)
    BRASS = mat('ConsoleBrass', '#8a6e3a', rough=0.45)
    KNOB = mat('ConsoleKnobCream', '#b0a48a', rough=0.5)
    METAL = mat('ConsoleChrome', '#9aa3ad', rough=0.3)
    TOOTH = mat('SpeakerSlatPale', '#8e8574', rough=0.6)
    SNOW = mat('TvStatic', '#cfe2ff', emit=3.0)
    CORD = mat('CordBlack', '#101012', rough=0.6)
    PLUGM = mat('PlugCream', '#b5ad98', rough=0.5)
    PIN = mat('PlugBrassPin', '#b8964a', rough=0.35)
    SPARK = mat('SparkBlueWhite', '#bfe4ff', emit=10.0)
    LED = mat('ConsoleDialGlow', '#ffb24a', emit=4.0)

    W, D = 0.86, 0.52
    Z0, Z1 = 0.16, 0.92
    body = Part('Body', (0, 0, 0.4), None, jit=0.003)
    body.box(V(0, 0.02, (Z0 + Z1) / 2), (W, D, Z1 - Z0), WOOD)
    body.box(V(0, 0.02, Z1 + 0.015), (W + 0.04, D + 0.04, 0.03), WOOD2, j=0.002)            # lid overhang
    body.box(V(0, 0.02, Z0 - 0.01), (W + 0.02, D + 0.02, 0.025), WOOD2, j=0.002)
    for sx in (1, -1):                                                              # splayed tapered legs
        for sy in (1, -1):
            top = V(0.36 * sx, 0.02 + 0.2 * sy, Z0)
            body.loft([top, top + V(0.06 * sx, 0.05 * sy, -Z0 + 0.02), top + V(0.065 * sx, 0.055 * sy, -Z0)],
                      [0.03, 0.018, 0.016], WOOD2, sides=5)
            body.lathe([(0.0, 0.02), (0.035, 0.02)], BRASS, sides=5,
                       center=(top.x + 0.065 * sx, top.y + 0.055 * sy, 0))
    # peeled veneer and a ring stain on the lid
    body.box(V(-0.3, -D / 2 + 0.019, 0.3), (0.12, 0.006, 0.1), VENEER, rot=(0, rad(8), 0), j=0.002)
    body.box(V(W / 2 + 0.002, 0.1, 0.5), (0.006, 0.16, 0.08), VENEER, rot=(rad(-6), 0, 0), j=0.002)
    body.torus(V(0.25, 0.1, Z1 + 0.032), 0.06, 0.006, VENEER, segs=10, sides=3)
    # the screen bay: bezel, the bulging tube
    SX, SZ, SW, SH = -0.08, 0.66, 0.56, 0.4
    body.box(V(SX, -D / 2 + 0.01, SZ), (SW + 0.08, 0.02, SH + 0.08), BEZEL, j=0.0)
    # control column on the right: dial with a warm glow, knobs, brass trim
    CX = 0.33
    body.box(V(CX, -D / 2 + 0.01, SZ), (0.14, 0.012, 0.44), WOOD2, j=0.0)
    body.loft([V(CX, -D / 2, SZ + 0.12), V(CX, -D / 2 - 0.02, SZ + 0.12)], [0.05, 0.05], BRASS, sides=12)
    body.disc(V(CX, -D / 2 - 0.021, SZ + 0.12), V(0, -1, 0), 0.042, LED, sides=12, j=0.0)
    body.bar(V(CX, -D / 2 - 0.024, SZ + 0.12), V(CX + 0.03, -D / 2 - 0.024, SZ + 0.15), 0.003, BEZEL, sides=3, j=0.0)
    for k, z in enumerate((SZ - 0.01, SZ - 0.1)):
        P = V(CX, -D / 2, z)
        body.loft([P, P + V(0, -0.04, 0)], [0.04, 0.036], KNOB, sides=8)
        body.box(P + V(0, -0.042, 0), (0.01, 0.006, 0.06), WOOD2, rot=(0, rad(-20 + 80 * k), 0), j=0.0)
    # speaker grille under the screen: dark cloth behind pale slats = a grinning mouth
    GZ = 0.32
    body.box(V(0, -D / 2 + 0.005, GZ), (W - 0.1, 0.012, 0.2), CLOTH, j=0.0)
    for k in range(11):
        x = -0.36 + 0.072 * k
        h = 0.16 - 0.03 * abs(math.sin(k * 1.3))
        body.box(V(x, -D / 2 - 0.006, GZ), (0.022, 0.014, h), TOOTH, j=0.002)
    body.box(V(0, -D / 2 - 0.004, GZ + 0.11), (W - 0.08, 0.014, 0.02), BRASS, j=0.0)
    body.box(V(0, -D / 2 - 0.004, GZ - 0.11), (W - 0.08, 0.014, 0.02), BRASS, j=0.0)

    scr = Part('Screen', V(SX, -D / 2 - 0.0, SZ), body, jit=0.0)
    _screen(scr, V(SX, -D / 2, SZ), SW, SH, 0.04, SNOW)

    # bent rabbit-ear antenna like a pair of horns
    A = V(-0.05, 0.06, Z1 + 0.03)
    cr = Part('Crown', A, body, jit=0.001)
    cr.lathe([(A.z, 0.1, 0.07), (A.z + 0.04, 0.085, 0.06), (A.z + 0.07, 0.035)], BEZEL, sides=10,
             center=(A.x, A.y, 0))
    for s in (1, -1):
        b = A + V(0.03 * s, 0, 0.07)
        pts = [b, b + V(0.12 * s, -0.02, 0.18), b + V(0.26 * s, -0.04, 0.3), b + V(0.36 * s, -0.08, 0.3),
               b + V(0.42 * s, -0.12, 0.24)]
        cr.loft(pts, [0.014, 0.012, 0.01, 0.008, 0.006], METAL, sides=5)
        cr.ico(pts[-1], 0.018, METAL, sub=1, j=0.0)
        cr.loft([b, b + V(0.03 * s, -0.005, 0.045)], [0.02, 0.018], BEZEL, sides=5)
    # cables for arms: out of the back corners, round the sides, onto the floor in front
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.42 * s, 0.2, 0.45)
        arm = Part(nm, S, body, jit=0.0)
        pts = [S, S + V(0.08 * s, -0.05, 0.02), S + V(0.16 * s, -0.25, -0.1), S + V(0.18 * s, -0.45, -0.3),
               S + V(0.12 * s, -0.6, -0.43), S + V(0.05 * s, -0.72, -0.435)]
        _cord(arm, pts, 0.026, CORD, sides=6)
        arm.loft([S + V(-0.04 * s, 0.0, 0.0), S + V(0.03 * s, -0.02, 0.0)], [0.045, 0.035], BEZEL, sides=6)
        d = (pts[-1] - pts[-2]).normalized()
        if s > 0:
            _plug(arm, pts[-1], d, PLUGM, PIN, w=0.09, L=0.1, h=0.05, pins=3, ground=True)
        else:
            _plug(arm, pts[-1], d, BEZEL, METAL, w=0.06, L=0.11, h=0.06, pins=2)
        tip = pts[-1] + d * 0.2
        for k in range(5):
            a = 2 * pi * k / 5 + 0.4 * s
            arm.bar(tip, tip + V(math.cos(a) * 0.06, -0.01, math.sin(a) * 0.05 + 0.02), 0.004, SPARK, sides=3)


# ============================================================================
# 插线板章鱼 octoplug — living-room boss: a power strip reared up like an octopus mantle, its
# sockets running down the front like suckers, two glowing switch-lights for eyes, eight cords
# for tentacles (Leg_1..Leg_8) curling on the floor, each ending in a plug
# ============================================================================
def m_octoplug():
    from mathutils import Matrix
    CASE = mat('StripPlasticCream', '#a39d8c', rough=0.5)
    CASE2 = mat('StripPlasticShadow', '#6e6a5f', rough=0.55)
    SOCK = mat('StripSocketDark', '#151416', rough=0.6)
    SW = mat('StripSwitchRed', '#7a1a14', rough=0.4)
    EYE = mat('EyeSwitchOrange', '#ff5a1e', emit=8.0)
    SCORCH = mat('StripScorch', '#2a2220', rough=0.9)
    CORD = mat('CordBlack', '#101012', rough=0.6)
    CORD2 = mat('CordGreyOld', '#4a4a50', rough=0.6)
    PLUGM = mat('PlugCream', '#b5ad98', rough=0.5)
    PLUGD = mat('PlugBlack', '#1c1c1f', rough=0.5)
    PIN = mat('PlugBrassPin', '#b8964a', rough=0.35)
    SPARK = mat('SparkBlueWhite', '#bfe4ff', emit=10.0)

    body = Part('Body', (0, 0, 0.3), None, jit=0.002)
    # the knot of cords the strip sits on
    for k in range(5):
        a = 2 * pi * k / 5
        body.torus(V(math.cos(a) * 0.05, math.sin(a) * 0.05, 0.08 + 0.03 * (k % 2)), 0.12, 0.022,
                   CORD if k % 2 else CORD2, axis='Z', segs=10, sides=5, sa=1.0, sb=0.7)
    body.ico(V(0, 0.02, 0.15), (0.13, 0.11, 0.08), CORD, sub=1, j=0.006)
    # the strip: a tall rounded box leaning back, sockets down its front
    n0 = len(body.bm.verts)
    M0 = V(0, 0.03, 0.18)
    Hh, Ww, Dd = 0.62, 0.2, 0.13
    rings = []
    for i, z in enumerate((0.0, 0.03, Hh - 0.04, Hh)):
        sh = 0.8 if i in (0, 3) else 1.0
        ring = []
        for k in range(10):
            a = 2 * pi * k / 10
            ring.append(V(math.cos(a) * Ww / 2 * sh, M0.y + math.sin(a) * Dd / 2 * sh, M0.z + z))
        rings.append(ring)
    body.rings(rings, CASE, cap0=True, cap1=True, fm=lambda i, k: CASE2 if k in (2, 3, 4) else CASE)
    fr = M0.y - Dd / 2 - 0.004
    for k in range(5):                                                   # sockets (two pin holes + ground)
        z = M0.z + 0.1 + 0.095 * k
        body.disc(V(0, fr, z), V(0, -1, 0), 0.042, CASE2, sides=10, j=0.0)
        for s in (1, -1):
            body.box(V(0.016 * s, fr - 0.002, z + 0.004), (0.008, 0.004, 0.02), SOCK, j=0.0)
        body.box(V(0, fr - 0.002, z - 0.02), (0.012, 0.004, 0.008), SOCK, j=0.0)
    body.ico(V(0.05, fr + 0.004, M0.z + 0.2), (0.04, 0.01, 0.06), SCORCH, sub=1, j=0.003)    # burn mark
    # switch-lights as eyes at the top
    for s in (1, -1):
        E = V(0.05 * s, fr - 0.004, M0.z + Hh - 0.08)
        body.box(E, (0.06, 0.02, 0.05), SW, rot=(rad(-10 * s), 0, 0), j=0.0)
        body.box(E + V(0, -0.012, 0.005), (0.045, 0.006, 0.03), EYE, j=0.0)
    body.xf(list(body.bm.verts)[n0:], Matrix.Rotation(rad(-12), 3, 'X'), M0)   # lean back
    # tentacles: cords fanning out on the floor, ends curling up, a plug on each
    for k in range(8):
        a = 2 * pi * k / 8 + pi / 8
        d = V(math.cos(a), math.sin(a), 0)
        n = V(-math.sin(a), math.cos(a), 0)
        hip = V(0, 0.02, 0.1) + d * 0.1
        lg = Part('Leg_%d' % (k + 1), hip, body, jit=0.0)
        curl = 1 if k % 2 else -1
        pts = [hip, hip + d * 0.12 + V(0, 0, -0.06), hip + d * 0.26 + V(0, 0, -0.08) + n * 0.03 * curl,
               hip + d * 0.4 + V(0, 0, -0.08) + n * 0.08 * curl, hip + d * 0.5 + V(0, 0, -0.02) + n * 0.12 * curl,
               hip + d * 0.52 + V(0, 0, 0.06) + n * 0.1 * curl]
        for p in pts:
            p.z = max(p.z, 0.022)
        _cord(lg, pts, 0.02 - 0.0005 * k, CORD if k % 3 else CORD2, sides=5)
        dd = (pts[-1] - pts[-2]).normalized()
        dark = k % 2 == 0
        _plug(lg, pts[-1], dd, PLUGD if dark else PLUGM, PIN, w=0.06, L=0.07, h=0.035, pins=3 if k % 3 == 0 else 2,
              ground=k % 3 == 0)
        if k in (1, 4, 6):
            tip = pts[-1] + dd * 0.13
            for q in range(3):
                b = 2 * pi * q / 3 + k
                lg.bar(tip, tip + V(math.cos(b) * 0.04, math.sin(b) * 0.04, 0.03), 0.003, SPARK, sides=3)


# ============================================================================
# 插头 plug — target object: a fat old mains adapter half pulled out of a floor socket, its
# cord trailing off the tile, the pins sparking (Spark flickers in the game)
# ============================================================================
def m_plug():
    PLATE = mat('FloorSocketBrass', '#6e5a34', rough=0.45)
    PLATE2 = mat('FloorSocketDark', '#2a241c', rough=0.6)
    CASE = mat('PlugCream', '#b5ad98', rough=0.5)
    CASE2 = mat('PlugCreamShadow', '#7d776a', rough=0.55)
    SCORCH = mat('PlugScorch', '#2a1e18', rough=0.9)
    PIN = mat('PlugBrassPin', '#b8964a', rough=0.35)
    CORD = mat('CordBlack', '#101012', rough=0.6)
    SPARK = mat('SparkBlueWhite', '#bfe4ff', emit=10.0)
    SPARK2 = mat('SparkYellow', '#ffe27a', emit=8.0)

    body = Part('Body', (0, 0, 0.2), None, jit=0.002)
    body.box(V(0, 0, 0.03), (0.42, 0.42, 0.06), PLATE2, j=0.002)
    body.box(V(0, 0, 0.063), (0.36, 0.36, 0.008), PLATE, j=0.0)
    for sx in (1, -1):
        for sy in (1, -1):
            body.ico(V(0.15 * sx, 0.15 * sy, 0.068), (0.014, 0.014, 0.005), PLATE2, sub=0, j=0.0)   # screws
    body.box(V(0.0, 0.0, 0.069), (0.2, 0.2, 0.004), PLATE2, j=0.0)                         # socket face
    body.ico(V(-0.09, 0.08, 0.07), (0.07, 0.05, 0.003), SCORCH, sub=1, j=0.0)
    # the adapter, tilted and half pulled out: pins showing in the gap
    from mathutils import Matrix
    G = V(0, 0, 0.13)
    for s in (1, -1):
        body.bar(V(0.045 * s, 0.0, 0.07), V(0.045 * s, 0.0, 0.15), 0.012, PIN, sides=4, j=0.0)
    body.bar(V(0, 0.03, 0.07), V(0, 0.03, 0.15), 0.012, PIN, sides=4, j=0.0)
    blk = V(0, 0, 0.3)
    n0 = len(body.bm.verts)
    body.box(blk, (0.26, 0.2, 0.3), CASE, j=0.002)
    body.box(blk + V(0, 0, 0.16), (0.24, 0.18, 0.03), CASE2, j=0.002)
    for k in range(4):                                                      # grip ribs
        body.box(V(0.131, 0, 0.22 + 0.04 * k), (0.008, 0.16, 0.012), CASE2, j=0.0)
        body.box(V(-0.131, 0, 0.22 + 0.04 * k), (0.008, 0.16, 0.012), CASE2, j=0.0)
    body.ico(V(0.06, -0.101, 0.2), (0.06, 0.004, 0.04), SCORCH, sub=1, j=0.0)
    body.box(V(0, -0.101, 0.38), (0.1, 0.004, 0.03), CASE2, j=0.0)                         # rating label
    body.xf(list(body.bm.verts)[n0:], Matrix.Rotation(rad(9), 3, 'Y') @ Matrix.Rotation(rad(-6), 3, 'X'), G)
    # cord out of the top, a loop, down onto the floor and away off the tile
    cd = Part('Cord', V(0.03, 0.02, 0.47), body, jit=0.0)
    pts = [V(0.03, 0.02, 0.47), V(0.05, 0.04, 0.55), V(0.12, 0.12, 0.58), V(0.22, 0.2, 0.5), V(0.28, 0.26, 0.3),
           V(0.3, 0.3, 0.1), V(0.34, 0.36, 0.02), V(0.44, 0.44, 0.02), V(0.52, 0.5, 0.02)]
    cd.loft([V(0.03, 0.02, 0.45), V(0.03, 0.02, 0.5)], [0.035, 0.025], CASE2, sides=6)
    _cord(cd, pts, 0.017, CORD, sides=6)
    # sparks in the gap
    sp = Part('Spark', V(0.0, -0.06, 0.12), body, jit=0.0)
    for k in range(7):
        a = 2 * pi * k / 7
        d = V(math.cos(a), -0.6, math.sin(a) * 0.8 + 0.3).normalized()
        b = V(0.0, -0.06, 0.12)
        L = 0.07 + 0.04 * (k % 3)
        mid = b + d * L * 0.5 + V(0.01 * (k % 2), 0, 0.01)
        sp.bar(b, mid, 0.004, SPARK, sides=3, j=0.0)
        sp.bar(mid, b + d * L, 0.003, SPARK2 if k % 2 else SPARK, sides=3, j=0.0)
    sp.ico(V(0.0, -0.06, 0.12), 0.02, SPARK, sub=1, j=0.0)


# ============================================================================
# 沙发里的大家伙 sofa — living-room boss: an old sagging sofa; the seat cushions lift like a jaw
# (JawU) on a dark maw with teeth and two eyes; the rolled arms are paws with claws (ArmL/ArmR);
# coins, a hair clip and the lost remote stuck in the cracks
# ============================================================================
def m_sofa():
    from mathutils import Matrix
    FAB = mat('SofaVelvetMoss', '#3c4234', rough=0.95)
    FAB2 = mat('SofaVelvetShadow', '#272b22', rough=0.95)
    FAB3 = mat('SofaVelvetWorn', '#5a5e48', rough=0.95)
    WOOD = mat('SofaLegWood', '#24170f', rough=0.7)
    VOID = mat('FaceVoid', '#050405')
    GUM = mat('SofaMawRed', '#3a1418', rough=0.7)
    TOOTH = mat('SofaToothSpring', '#a8a090', rough=0.5)
    BTN = mat('SofaButtonBrass', '#8a6e3a', rough=0.45)
    COIN = mat('CoinGold', '#c8a24a', rough=0.35)
    COIN2 = mat('CoinSilver', '#a8aeb4', rough=0.35)
    REM = mat('RemoteShell', '#232327', rough=0.45)
    REMB = mat('RemoteRubberPale', '#a8a8ae', rough=0.9)
    EYE = mat('EyeSofaYellow', '#ffd24a', emit=7.0)
    CLAW = mat('SofaClawPale', '#b4ac98', rough=0.5)

    W, D = 0.96, 0.6
    body = Part('Body', (0, 0, 0.25), None, jit=0.006)
    body.box(V(0, 0.0, 0.12), (W, D, 0.16), FAB2, j=0.004)                       # base frame (skirt)
    body.box(V(0, -D / 2 + 0.01, 0.1), (W + 0.01, 0.03, 0.12), FAB, j=0.004)
    for sx in (1, -1):
        for sy in (1, -1):
            body.lathe([(0.0, 0.022), (0.04, 0.03)], WOOD, sides=6, center=(0.42 * sx, 0.24 * sy, 0))
    # backrest: sagging, two fat back cushions, brass tufting buttons
    body.box(V(0, D / 2 - 0.07, 0.48), (W, 0.14, 0.5), FAB, j=0.004)
    body.ico(V(0, D / 2 - 0.07, 0.74), (W / 2, 0.08, 0.04), FAB, sub=2, j=0.004)
    for s in (1, -1):
        body.ico(V(0.22 * s, D / 2 - 0.17, 0.5), (0.22, 0.08, 0.17), FAB3 if s > 0 else FAB, sub=2, j=0.01)
        for z in (0.44, 0.58):
            body.ico(V(0.22 * s + 0.06, D / 2 - 0.25, z), 0.012, BTN, sub=0, j=0.0)
            body.ico(V(0.22 * s - 0.06, D / 2 - 0.25, z), 0.012, BTN, sub=0, j=0.0)
    body.ico(V(0.33, D / 2 - 0.25, 0.4), (0.06, 0.01, 0.04), FAB2, sub=1, j=0.0)    # a worn patch
    # the maw: dark hollow with lower teeth (springs) along the front rail, two eyes deep inside
    body.box(V(0, -0.02, 0.21), (W - 0.2, D - 0.2, 0.02), VOID, j=0.0)
    body.box(V(0, 0.03, 0.25), (W - 0.2, 0.06, 0.08), GUM, j=0.0)
    for k in range(10):
        x = -0.34 + 0.0755 * k
        body.cone(V(x, -D / 2 + 0.06, 0.2), V(x + 0.005, -D / 2 + 0.065, 0.27 + 0.02 * (k % 2)), 0.018, TOOTH,
                  sides=4)
    for s in (1, -1):
        E = V(0.13 * s, -0.06, 0.3)
        body.ico(E, (0.065, 0.02, 0.04), VOID, sub=1, j=0.0)
        body.ico(E + V(0, -0.014, 0), (0.05, 0.014, 0.024), EYE, sub=1, rot=(0, rad(14 * s), 0), j=0.0)
    # things stuck in the cracks: coins, the lost remote, a hair clip
    for (p, m, r) in ((V(-0.34, -D / 2 + 0.07, 0.23), COIN, (0, rad(70), rad(20))),
                      (V(0.2, 0.05, 0.215), COIN2, (rad(40), 0, 0)), (V(-0.05, -0.18, 0.205), COIN, (0, 0, 0))):
        body.lathe([(-0.004, 0.028), (0.004, 0.028)], m, sides=10,
                   pfn=lambda i, k, t, pp, p=p, r=r: p + Euler(r).to_matrix() @ pp, j=0.0)
    body.box(V(0.4, -0.02, 0.32), (0.06, 0.24, 0.03), REM, rot=(rad(30), rad(70), 0), j=0.0)
    for k in range(3):
        body.box(V(0.4 + 0.012, -0.08 + 0.05 * k, 0.32 + 0.03 * k), (0.03, 0.02, 0.02), REMB, rot=(rad(30), rad(70), 0),
                 j=0.0)

    # the seat cushions: the upper jaw, hinged at the back of the seat, lifted
    hinge = V(0, D / 2 - 0.15, 0.3)
    jaw = Part('JawU', hinge, body, jit=0.006)
    for s in (1, -1):
        jaw.ico(V(0.205 * s, -0.08, 0.3), (0.21, 0.23, 0.07), FAB if s > 0 else FAB3, sub=2)
        jaw.ico(V(0.205 * s, -0.08, 0.255), (0.2, 0.22, 0.03), FAB2, sub=1, j=0.002)
    for k in range(9):                                                      # upper teeth under the front lip
        x = -0.32 + 0.08 * k
        jaw.cone(V(x, -0.28, 0.255), V(x, -0.285, 0.19 - 0.015 * (k % 2)), 0.016, TOOTH, sides=4)
    jaw.ico(V(-0.1, -0.31, 0.3), (0.06, 0.012, 0.04), FAB2, sub=1, j=0.0)   # a pressed-in dent
    jaw.xf(jaw.bm.verts[:], Matrix.Rotation(rad(-30), 3, 'X'), hinge)

    # rolled arms = paws reaching forward, claws on the floor in front
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V((W / 2 - 0.06) * s, D / 2 - 0.08, 0.3)
        arm = Part(nm, S, body, jit=0.006)
        arm.box(V((W / 2 - 0.06) * s, 0.0, 0.25), (0.13, D - 0.06, 0.3), FAB, j=0.004)
        arm.loft([V((W / 2 - 0.06) * s, D / 2 - 0.02, 0.42), V((W / 2 - 0.06) * s, -D / 2 - 0.02, 0.42)],
                 [(0.085, 0.06), (0.085, 0.06)], FAB3 if s > 0 else FAB, sides=8)
        P = V((W / 2 - 0.05) * s, -D / 2 - 0.06, 0.1)
        arm.loft([V((W / 2 - 0.06) * s, -D / 2 + 0.02, 0.4), P + V(0, 0.02, 0.12), P], [(0.08, 0.06), 0.075, 0.07],
                 FAB, sides=7)
        arm.ico(P + V(0, -0.04, -0.04), (0.09, 0.09, 0.06), FAB2, sub=1)
        for kk in (-1, 0, 1):
            c = P + V(0.045 * kk, -0.11, -0.06)
            arm.loft([c + V(0, 0.03, 0.02), c, c + V(0, -0.045, -0.03)], [0.018, 0.012, 0.0], CLAW, sides=4, j=0.0)
        arm.ico(V((W / 2 - 0.06) * s, -D / 2 - 0.035, 0.42), 0.014, BTN, sub=0, j=0.0)


FOES.update({'tv': m_tv, 'floorfan': m_floorfan, 'remote': m_remote, 'mouse': m_mouse, 'roomba': m_roomba, 'crt': m_crt,
             'octoplug': m_octoplug, 'plug': m_plug, 'sofa': m_sofa})
FOE_PARTS.update({
    'tv': ['Body', 'Screen', 'Antenna'],
    'floorfan': ['Body', 'Head', 'Blades'],
    'remote': ['Body', 'Leg_1', 'Leg_2', 'Leg_3', 'Leg_4'],
    'mouse': ['Body', 'Wheel', 'Tail'],
    'roomba': ['Body', 'Light', 'Brush_1', 'Brush_2'],
    'crt': ['Body', 'Screen', 'Crown', 'ArmL', 'ArmR'],
    'octoplug': ['Body'] + ['Leg_%d' % i for i in range(1, 9)],
    'plug': ['Body', 'Cord', 'Spark'],
    'sofa': ['Body', 'JawU', 'ArmL', 'ArmR'],
})


# ============================================================================
# Basement (地下室, cold + water) — "冷，而且门只能从外面开". A dark basement with a boiler, a chest
# freezer, a washing machine and leaking pipes. Wet sheen, frost and cold blue light are the pale parts.
# ============================================================================
def _since(part, n0):
    """Fresh refs to the verts a part gained since it had n0 (take them right before transforming)."""
    part.bm.verts.ensure_lookup_table()
    return part.bm.verts[n0:]


def _sq(cx, cy, e=0.25):
    """lathe pfn: push an elliptic ring out to a rounded rectangle (superellipse) about (cx, cy)."""
    def f(i, k, t, p):
        c, s = math.cos(t), math.sin(t)
        fx = abs(c) ** (e - 1.0) if abs(c) > 1e-5 else 0.0
        fy = abs(s) ** (e - 1.0) if abs(s) > 1e-5 else 0.0
        return V(cx + (p.x - cx) * fx, cy + (p.y - cy) * fy, p.z)
    return f


def _tilt_all(M, c):
    """Rotate every part's geometry and pivot about c (a posed variant of a whole model)."""
    from rig_base import PARTS
    c = Vector(c)
    for P in PARTS:
        P.xf(P.bm.verts[:], M, c)
        P.pivot = c + M @ (P.pivot - c)


# ============================================================================
# 鼻涕虫 slug — a fat glistening basement slug: wet blue-green back, a ridged mantle, two eye stalks
# with tiny glowing tips, a slime trail behind and a drip of slime off its chin
# ============================================================================
def m_slug():
    SLUG = mat('SlugWetTeal', '#2b5049', rough=0.12)
    SLUG2 = mat('SlugSpotDark', '#132522', rough=0.15)
    MANTLE = mat('SlugMantle', '#2e524b', rough=0.12)
    FOOT = mat('SlugFootPale', '#62766a', rough=0.3)
    SHEEN = mat('SlugSheen', '#a8e2d6', emit=0.7, rough=0.04)
    SLIME = mat('SlimeClear', '#86d2c0', alpha=0.45, rough=0.04)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeSlugGreen', '#d8ff9c', emit=5.5)

    N = 12

    def ring(y, w, h, zc, foot=1.12):
        out = []
        for k in range(N):
            a = 2 * pi * k / N
            s = math.sin(a)
            x = math.cos(a) * w * (foot if s < 0.05 else 1.0)
            z = zc + s * h * (0.3 if s < 0 else 1.0)
            out.append(V(x, y, z))
        return out
    st = [(0.22, 0.1, 0.07, 0.04), (0.12, 0.135, 0.12, 0.045), (0.02, 0.15, 0.15, 0.05),
          (-0.07, 0.145, 0.15, 0.06), (-0.14, 0.125, 0.13, 0.085), (-0.2, 0.1, 0.105, 0.12),
          (-0.25, 0.07, 0.075, 0.145)]
    body = Part('Body', (0, 0, 0.1), None, jit=0.004)
    rings = [ring(*s) for s in st] + [[V(0, -0.28, 0.15)]]
    body.rings(rings, SLUG, cap0=True, fm=lambda i, k: FOOT if k >= 6 else (SLUG2 if (i * 5 + k) % 7 == 0 else SLUG),
               cap_mat=SLUG)
    # the mantle: a ridged saddle over the middle of the back, breathing hole on the right
    body.ico(V(0, -0.01, 0.17), (0.12, 0.15, 0.06), MANTLE, sub=2, j=0.004)
    for k in range(5):
        y = -0.1 + 0.05 * k
        body.bar(V(-0.09, y, 0.185), V(0.09, y + 0.01, 0.19), 0.006, SLUG2, sides=3, j=0.003)
    body.ico(V(-0.125, 0.0, 0.15), (0.012, 0.02, 0.016), VOID, sub=1, j=0.0)
    # dark spots and wet glints along the back
    for (x, y, z, r) in ((0.08, 0.12, 0.13, 0.025), (-0.07, 0.1, 0.14, 0.02), (0.11, -0.06, 0.15, 0.018),
                         (-0.1, -0.1, 0.16, 0.022), (0.03, 0.17, 0.1, 0.016)):
        body.ico(V(x, y, z), (r, r * 1.2, r * 0.5), SLUG2, sub=1, j=0.0)
    for (x, y, z, r) in ((0.04, -0.03, 0.235, 0.02), (-0.03, 0.06, 0.225, 0.014), (0.05, 0.12, 0.16, 0.012),
                         (-0.02, -0.17, 0.21, 0.014), (0.09, -0.12, 0.17, 0.01), (-0.08, 0.15, 0.12, 0.01)):
        body.ico(V(x, y, z), (r, r * 1.6, r * 0.45), SHEEN, sub=1, j=0.0)
    # face: a dark mouth slit, two short feelers, a slime drip off the chin
    body.bar(V(-0.03, -0.27, 0.115), V(0.03, -0.27, 0.115), 0.006, VOID, sides=3, j=0.0)
    for s in (1, -1):
        b = V(0.035 * s, -0.255, 0.12)
        body.loft([b, b + V(0.02 * s, -0.04, -0.01), b + V(0.035 * s, -0.06, -0.03)], [0.014, 0.009, 0.0], SLUG,
                  sides=5, j=0.0)
    body.loft([V(0, -0.245, 0.11), V(0, -0.255, 0.085), V(0, -0.258, 0.066)], [0.014, 0.008, 0.0], SLIME, sides=5,
              j=0.0)
    body.ico(V(0, -0.259, 0.058), (0.013, 0.013, 0.018), SLIME, sub=1, j=0.0)
    body.ico(V(0, -0.27, 0.004), (0.06, 0.05, 0.005), SLIME, sub=1, j=0.0)          # little puddle

    tl = Part('Tail', (0, 0.18, 0.05), body, jit=0.003)
    tl.rings([ring(0.16, 0.12, 0.1, 0.042), ring(0.27, 0.085, 0.06, 0.035), ring(0.35, 0.04, 0.025, 0.025),
              [V(0, 0.41, 0.02)]], SLUG, cap0=True, fm=lambda i, k: FOOT if k >= 6 else SLUG)
    tl.bar(V(0, 0.2, 0.135), V(0, 0.38, 0.05), 0.006, MANTLE, sides=3, j=0.0)         # keel ridge
    tl.ico(V(0.03, 0.3, 0.075), (0.012, 0.02, 0.006), SHEEN, sub=1, j=0.0)
    # the trail: a glossy wavy ribbon on the floor behind
    tr = []
    for k in range(6):
        y = 0.34 + 0.05 * k
        x = 0.02 * math.sin(k * 1.3)
        w = 0.09 - 0.01 * k
        tr.append([V(x - w, y, 0.004), V(x, y, 0.007), V(x + w, y, 0.004)])
    tl.rings(tr, SLIME, closed=False, j=0.0)

    for s, nm in ((1, 'EyeL'), (-1, 'EyeR')):
        b = V(0.035 * s, -0.215, 0.2)
        ey = Part(nm, b, body, jit=0.002)
        tip = V(0.085 * s, -0.27, 0.398)
        ey.loft([b + V(0, 0, -0.02), b + V(0.012 * s, -0.02, 0.07), b.lerp(tip, 0.7) + V(0.0, 0.01, 0.0), tip],
                [0.024, 0.016, 0.012, 0.011], SLUG, sides=6)
        ey.ico(tip, (0.022, 0.022, 0.02), SLUG2, sub=1, j=0.0)
        ey.ico(tip + V(0.004 * s, -0.013, 0.004), (0.017, 0.013, 0.017), EYE, sub=1, j=0.0)


# ============================================================================
# 漏水管 leakpipe — a rusty gooseneck of cast-iron pipe stomping about on two flange feet; a burst
# crack in its chest sprays water, a red gate valve on top with one cold glowing eye in the bonnet
# ============================================================================
def m_leakpipe():
    IRON = mat('PipeIron', '#3b3634', rough=0.6)
    IRON2 = mat('PipeIronDark', '#242120', rough=0.6)
    RUST = mat('PipeRust', '#4a2e1e', rough=0.9)
    RUST2 = mat('PipeRustOrange', '#74401f', rough=0.95)
    WHEEL = mat('ValveWheelRed', '#7a231c', rough=0.5)
    BRASS = mat('TapBrassDark', '#4a3a1c', rough=0.45)
    VOID = mat('FaceVoid', '#050405')
    WATER = mat('SprayWater', '#8ec9ef', alpha=0.5, rough=0.05)
    FOAM = mat('SprayFoam', '#d4efff', emit=0.9, alpha=0.75, rough=0.05)
    EYE = mat('EyePipeBlue', '#a6e6ff', emit=5.5)
    R = 0.085

    body = Part('Body', (0, 0, 0.22), None, jit=0.003)
    # hip: a tee lying across, couplings at both ends
    body.loft([V(-0.14, 0, 0.2), V(0.14, 0, 0.2)], [0.075, 0.075], IRON, sides=8)
    # torso pipe rising, then a gooseneck bending forward into a flanged snout
    neck = [V(0, 0, 0.16), V(0, 0, 0.3), V(0, 0, 0.42)]
    for k in range(1, 5):
        f = rad(22.5 * k)
        neck.append(V(0, -0.13 * (1 - math.cos(f)), 0.42 + 0.13 * math.sin(f)))
    neck.append(V(0, -0.2, 0.55))
    body.loft(neck, [R] * len(neck), IRON, sides=9, cap0=True,
              fm=lambda i, k: RUST if (i * 3 + int(k)) % 7 == 0 else IRON)
    body.lathe([(0.26, 0.098), (0.3, 0.098)], IRON2, sides=6, cap0=True, cap1=True)      # coupling nut
    body.lathe([(0.27, 0.1), (0.29, 0.1)], RUST, sides=6, cap0=False, cap1=False, j=0.0)
    # snout: bolted blind flange, a slow drip under it
    body.loft([V(0, -0.2, 0.55), V(0, -0.235, 0.55)], [0.11, 0.11], IRON2, sides=10)
    for k in range(6):
        a = 2 * pi * k / 6 + 0.3
        body.ico(V(math.cos(a) * 0.088, -0.24, 0.55 + math.sin(a) * 0.088), 0.013, BRASS, sub=0, j=0.0)
    body.ico(V(0, -0.237, 0.55), (0.03, 0.01, 0.03), RUST2, sub=1, j=0.0)
    body.loft([V(0.02, -0.225, 0.42), V(0.02, -0.225, 0.38), V(0.02, -0.225, 0.35)], [0.008, 0.006, 0.0], WATER,
              sides=4, j=0.0)
    body.ico(V(0.02, -0.225, 0.34), (0.012, 0.012, 0.016), FOAM, sub=1, j=0.0)
    # rust blooms and streaks
    for (a, z, r) in ((-35, 0.4, 0.04), (150, 0.24, 0.035), (90, 0.36, 0.05), (20, 0.3, 0.03), (-150, 0.44, 0.03)):
        d = V(math.cos(rad(a)), math.sin(rad(a)), 0)
        body.disc(d * (R + 0.003) + V(0, 0, z), d, (r * 0.8, r), RUST2, sides=7, j=0.003)
    for x in (0.05, -0.04):
        body.loft([V(x, -0.082, 0.26), V(x * 1.1, -0.086, 0.2), V(x * 1.2, -0.07, 0.15)], [0.012, 0.01, 0.0], RUST,
                  sides=3, j=0.0)
    # the burst: a torn split in the chest with metal petals peeled out
    C = V(0, -0.085, 0.35)
    body.ico(C + V(0, -0.002, 0), (0.035, 0.012, 0.065), VOID, sub=1, j=0.0)
    for (dx, dz, ox, oz) in ((0.03, 0.05, 0.04, 0.02), (-0.03, 0.04, -0.045, 0.02), (0.03, -0.05, 0.035, -0.03),
                             (-0.025, -0.05, -0.04, -0.03), (0.0, 0.07, 0.0, 0.04)):
        b = C + V(dx, 0.0, dz)
        body.cone(b, b + V(ox, -0.04, oz), 0.016, IRON2, sides=3, j=0.0)
    body.ico(V(0.02, -0.3, 0.003), (0.17, 0.12, 0.005), WATER, sub=1, j=0.0)            # puddle

    sp = Part('Spray', C, body, jit=0.0)
    for (ex, ez, L) in ((0.0, 0.06, 0.45), (0.12, 0.0, 0.38), (-0.11, 0.02, 0.4), (0.05, -0.06, 0.3),
                        (-0.05, -0.08, 0.28)):
        pts = [C, C + V(ex * 0.4, -0.12, ez + 0.03), C + V(ex * 0.8, -0.25, ez - 0.03),
               C + V(ex * 1.2, -L * 0.85, ez - 0.16), C + V(ex * 1.4, -L, -0.3)]
        sp.loft(pts, [0.008, 0.016, 0.022, 0.026, 0.0], WATER, sides=5)
        sp.loft(pts[:3] + [pts[2].lerp(pts[3], 0.5)], [0.004, 0.008, 0.01, 0.0], FOAM, sides=4)
        for u in (0.45, 0.75, 0.95):
            p, _t = poly_at(pts, u)
            sp.ico(p + V(0.02 * math.sin(u * 9), -0.02, 0.025), 0.014, FOAM, sub=0)
    for (p, r) in ((C + V(0.0, -0.03, 0.0), 0.035), (C + V(0.04, -0.06, 0.03), 0.025),
                   (C + V(-0.04, -0.05, -0.02), 0.028)):
        sp.ico(p, r, FOAM, sub=1)

    # gate valve on top of the bend: bonnet with one eye, stem, red handwheel
    vp = V(0, -0.08, 0.6)
    vl = Part('Valve', vp, body, jit=0.002)
    vl.lathe([(0.56, 0.06), (0.6, 0.066), (0.73, 0.064), (0.77, 0.05), (0.79, 0.03)], IRON, sides=8,
             center=(0, -0.08, 0))
    vl.lathe([(0.61, 0.076), (0.635, 0.076)], IRON2, sides=6, center=(0, -0.08, 0))
    vl.lathe([(0.79, 0.012), (0.84, 0.012)], BRASS, sides=5, center=(0, -0.08, 0), cap0=False)
    EC = V(0, -0.144, 0.69)
    vl.ico(EC + V(0, 0.006, 0), (0.042, 0.014, 0.036), VOID, sub=1, j=0.0)
    vl.ico(EC + V(0, -0.004, 0.002), (0.029, 0.01, 0.024), EYE, sub=1, j=0.0)
    vl.bar(EC + V(-0.04, -0.004, 0.035), EC + V(0.04, -0.004, 0.03), 0.008, IRON2, sides=3, j=0.0)   # brow
    W = V(0, -0.08, 0.84)
    vl.torus(W, 0.1, 0.014, WHEEL, axis='Z', segs=10, sides=4)
    for k in range(5):
        a = 2 * pi * k / 5
        vl.bar(W, W + V(math.cos(a) * 0.095, math.sin(a) * 0.095, 0.0), 0.009, WHEEL, sides=3, j=0.0)
        vl.ico(W + V(math.cos(a) * 0.1, math.sin(a) * 0.1, 0.0), 0.017, WHEEL, sub=0, j=0.0)
    vl.ico(W + V(0, 0, 0.012), (0.026, 0.026, 0.018), IRON2, sub=1, j=0.0)
    vl.ico(W + V(0.06, 0.05, 0.012), (0.03, 0.02, 0.01), RUST2, sub=1, j=0.0)

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.15 * s, 0, 0.2)
        leg = Part(nm, Hp, body, jit=0.003)
        leg.loft([V(0.12 * s, 0, 0.2), V(0.17 * s, 0, 0.2), V(0.2 * s, -0.01, 0.17), V(0.21 * s, -0.02, 0.12),
                  V(0.21 * s, -0.02, 0.05)], [0.065, 0.065, 0.062, 0.06, 0.06], IRON, sides=8)
        leg.lathe([(0.13, 0.075), (0.16, 0.075)], IRON2, sides=6, center=(0.21 * s, -0.02, 0))
        F = V(0.21 * s, -0.04, 0.0)
        leg.lathe([(0.0, 0.115), (0.035, 0.115), (0.045, 0.08), (0.06, 0.068)], IRON2, sides=10,
                  center=(F.x, F.y, 0))
        for k in range(6):
            a = 2 * pi * k / 6
            leg.ico(F + V(math.cos(a) * 0.09, math.sin(a) * 0.09, 0.04), 0.014, BRASS, sub=0, j=0.0)
        leg.ico(F + V(0.05 * s, -0.06, 0.03), (0.03, 0.03, 0.012), RUST2, sub=1, j=0.0)


# ============================================================================
# 老冰柜 freezer — a small old chest freezer: grimy enamel, rust at the feet, the lid a mouth held
# slightly open on icicle teeth, cold blue light and one pale eye inside, frost crusted on top
# ============================================================================
def m_freezer():
    from mathutils import Matrix
    ENAMEL = mat('FreezerEnamel', '#535b58', rough=0.5)
    ENAMEL2 = mat('FreezerEnamelGrime', '#373d3a', rough=0.7)
    LINER = mat('FreezerLiner', '#6f7a78', rough=0.4)
    RUST = mat('PipeRust', '#4a2e1e', rough=0.9)
    CHROME = mat('FreezerChromeDull', '#7e8386', rough=0.3)
    RUB = mat('RubberSealBlack', '#141315', rough=0.8)
    VOID = mat('IceDarkInside', '#16202c', rough=0.4)
    COLD = mat('FreezerColdLight', '#2a74c8', emit=1.1)
    FROST = mat('FreezerFrost', '#c6d8e4', emit=0.25, rough=0.9)
    ICE = mat('FreezerIcicle', '#9cc8e4', emit=0.5, rough=0.15)
    MIST = mat('ColdMist', '#b8d6ee', alpha=0.2, rough=0.3)
    EYE = mat('EyeIceBlue', '#c8f0ff', emit=6.0)

    W2, D2, Z0, Z1 = 0.33, 0.25, 0.05, 0.6
    body = Part('Body', (0, 0, 0.3), None, jit=0.003)
    body.lathe([(Z0, W2 - 0.02, D2 - 0.02), (Z0 + 0.02, W2, D2), (Z1 - 0.01, W2, D2), (Z1, W2 - 0.01, D2 - 0.01),
                (Z1 + 0.005, W2 - 0.035, D2 - 0.035), (Z1 - 0.05, W2 - 0.04, D2 - 0.04)], ENAMEL, sides=16,
               pfn=_sq(0, 0), cap0=False, cap1=True, cap_mat=COLD,
               fm=lambda i, k: ENAMEL2 if i == 0 else (LINER if i >= 3 else ENAMEL))
    body.lathe([(Z0 + 0.06, W2 + 0.004, D2 + 0.004), (Z0 + 0.1, W2 + 0.004, D2 + 0.004)], ENAMEL2, sides=16,
               pfn=_sq(0, 0), cap0=False, cap1=False, j=0.0)                    # grimy kick band
    body.lathe([(Z1 - 0.005, W2 - 0.012, D2 - 0.012), (Z1 + 0.01, W2 - 0.012, D2 - 0.012)], RUB, sides=16,
               pfn=_sq(0, 0), cap0=False, cap1=False, j=0.0)                    # door seal
    body.dent(V(0.2, -0.26, 0.3), 0.1, 0.03, V(-0.4, 1, 0))
    body.dent(V(-0.34, 0.05, 0.42), 0.08, 0.02, V(1, 0, 0))
    # rust creeping up from the feet, streaks below the rim
    for sx in (1, -1):
        for sy in (1, -1):
            body.ico(V(sx * 0.29, sy * 0.21, 0.08), (0.05, 0.05, 0.04), RUST, sub=1, j=0.004)
            body.box(V(sx * 0.27, sy * 0.19, 0.025), (0.05, 0.05, 0.05), RUB, j=0.002)
    for x in (-0.18, 0.05, 0.24):
        body.loft([V(x, -0.253, 0.6), V(x + 0.01, -0.256, 0.5), V(x, -0.254, 0.4)], [0.015, 0.01, 0.0], RUST,
                  sides=3, j=0.0)
    # front: a faded chrome badge, a thermostat dial, a vent grille
    body.box(V(-0.12, -D2 - 0.004, 0.52), (0.16, 0.01, 0.04), CHROME, j=0.0)
    body.box(V(-0.12, -D2 - 0.008, 0.52), (0.12, 0.008, 0.012), ENAMEL2, j=0.0)
    body.loft([V(0.22, -D2, 0.5), V(0.22, -D2 - 0.02, 0.5)], [0.035, 0.035], CHROME, sides=8)
    body.bar(V(0.22, -D2 - 0.022, 0.5), V(0.22, -D2 - 0.022, 0.53), 0.006, RUB, sides=3, j=0.0)
    for k in range(5):
        z = 0.14 + 0.025 * k
        body.box(V(0.0, -D2 - 0.004, z), (0.3, 0.01, 0.01), VOID, j=0.0)
    # inside: dark, cold light, one pale eye watching from under the lid
    body.ico(V(0.03, -0.15, Z1 + 0.06), (0.085, 0.04, 0.06), VOID, sub=1, j=0.0)
    body.ico(V(0.03, -0.18, Z1 + 0.065), (0.058, 0.018, 0.042), EYE, sub=1, j=0.0)
    body.ico(V(0.03, -0.196, Z1 + 0.065), (0.011, 0.004, 0.034), VOID, sub=1, j=0.0)     # slit pupil
    # cold mist spilling over the front rim and down
    for (p, r) in ((V(-0.17, -0.27, Z1 + 0.01), 0.045), (V(0.2, -0.28, Z1 - 0.02), 0.04)):
        body.ico(p, (r * 1.4, r, r * 0.8), MIST, sub=1, j=0.006)
    body.ico(V(0.0, -0.3, 0.003), (0.16, 0.05, 0.003), ICE, sub=1, j=0.0)                # frozen drips on the floor
    # frost patches on the sides
    for (p, r) in ((V(0.335, -0.1, 0.52), 0.05), (V(-0.335, 0.12, 0.54), 0.06)):
        body.ico(p, (r * 0.3, r, r * 0.6), FROST, sub=1, j=0.004)

    hinge = V(0, D2, Z1 + 0.01)
    M = Matrix.Rotation(rad(-30), 3, 'X')
    lid = Part('Lid', hinge, body, jit=0.003)
    lid.lathe([(Z1 + 0.01, W2 + 0.005, D2 + 0.005), (Z1 + 0.07, W2 + 0.005, D2 + 0.005),
               (Z1 + 0.095, W2 - 0.02, D2 - 0.02), (Z1 + 0.1, W2 - 0.06, D2 - 0.06)], ENAMEL, sides=16,
              pfn=_sq(0, 0), cap0=True, cap1=True, cap_mat=ENAMEL, fm=lambda i, k: ENAMEL)
    lid.lathe([(Z1 + 0.0, W2 - 0.04, D2 - 0.04), (Z1 + 0.012, W2 - 0.04, D2 - 0.04)], LINER, sides=16,
              pfn=_sq(0, 0), cap0=True, cap1=False, j=0.0)                       # inner liner
    lid.lathe([(Z1 + 0.003, W2 - 0.01, D2 - 0.01), (Z1 + 0.012, W2 - 0.01, D2 - 0.01)], RUB, sides=16,
              pfn=_sq(0, 0), cap0=False, cap1=False, j=0.0)
    lid.box(V(0, -D2 - 0.02, Z1 + 0.045), (0.16, 0.035, 0.03), CHROME, j=0.0)        # handle
    lid.box(V(0, -D2 - 0.035, Z1 + 0.035), (0.12, 0.01, 0.01), RUB, j=0.0)
    for x in (-0.2, 0.2):                                                         # hinge knuckles at the back
        lid.loft([V(x - 0.04, D2 + 0.012, Z1 + 0.01), V(x + 0.04, D2 + 0.012, Z1 + 0.01)], [0.014, 0.014], CHROME,
                 sides=6)
    lid.xf(lid.bm.verts[:], M, hinge)

    fr = Part('Frost', hinge, lid, jit=0.004)
    for (x, y, rx, ry) in ((-0.15, -0.08, 0.13, 0.1), (0.12, 0.04, 0.14, 0.12), (0.0, -0.17, 0.2, 0.06),
                           (0.24, -0.15, 0.08, 0.07), (-0.24, 0.12, 0.08, 0.1)):
        fr.ico(V(x, y, Z1 + 0.1), (rx, ry, 0.025), FROST, sub=1)
    for (x, y) in ((-0.1, -0.06), (0.15, 0.02), (0.02, -0.15)):
        fr.cone(V(x, y, Z1 + 0.11), V(x + 0.01, y, Z1 + 0.16), 0.02, ICE, sides=4, j=0.0)
    # icicle teeth along the front edge and the sides of the lid
    for k in range(9):
        x = -0.27 + 0.0675 * k
        L = 0.06 + 0.035 * ((k * 5) % 3) + (0.03 if k in (2, 6) else 0.0)
        _icicle(fr, V(x, -D2 - 0.012, Z1 + 0.03), L, 0.017, ICE, lean=(0.0, 0.006), sides=4)
    for sx in (1, -1):
        for y in (-0.15, -0.05):
            _icicle(fr, V(sx * (W2 + 0.01), y, Z1 + 0.03), 0.05, 0.013, ICE, sides=4)
    fr.ico(V(0, -D2 - 0.01, Z1 + 0.06), (0.3, 0.02, 0.025), FROST, sub=1, j=0.003)
    fr.xf(fr.bm.verts[:], M, hinge)


# ============================================================================
# 烧红的老锅炉 furnace — basement boss: a squat old cast-iron sectional boiler on claw feet, its
# firebox grille a red-hot grinning mouth, a pressure gauge on a pipe neck for its one eye,
# two lagged steam pipes for arms ending in valve-wheel fists, a flue going up the back
# ============================================================================
def m_furnace():
    IRON = mat('BoilerCastIron', '#352d2a', rough=0.7)
    IRON2 = mat('BoilerIronDark', '#171312', rough=0.7)
    SCORCH = mat('BoilerScorch', '#4a1f16', rough=0.8)
    RUST = mat('BoilerRust', '#4e2a1a', rough=0.95)
    LAG = mat('PipeLaggingRag', '#7a7064', rough=1.0)
    LAG2 = mat('PipeLaggingDirty', '#544c43', rough=1.0)
    BRASS = mat('BrassKitchen', '#7a6432', rough=0.45)
    WHEEL = mat('ValveWheelRed', '#7a231c', rough=0.5)
    DIAL = mat('GaugeFaceGlow', '#d88a3a', emit=0.9, rough=0.5)
    NEEDLE = mat('GaugeNeedleInk', '#120c0a')
    GLOW = mat('BoilerSeamGlow', '#ff5a1e', emit=4.5)
    COALS = mat('FireboxCoals', '#ff7a2a', emit=5.0)
    FLAME = mat('FireboxFlame', '#ff6a1a', emit=5.0)
    FLAME2 = mat('FireboxFlameCore', '#ffd070', emit=6.5)
    EYE = mat('EyeGaugeRed', '#ff3a22', emit=6.0)
    SOOT = mat('SootInk', '#0e0c0d')

    body = Part('Body', (0, 0, 0.5), None, jit=0.005)
    prof = [(0.1, 0.36), (0.12, 0.43), (0.18, 0.43), (0.2, 0.4), (0.86, 0.41), (0.9, 0.44), (0.96, 0.44),
            (0.99, 0.4), (1.08, 0.34), (1.15, 0.22), (1.18, 0.1), (1.19, 0.0)]
    body.lathe(prof, IRON, sides=14, cap0=True)
    # cast sections: raised ribs round the belly, rivets on the top band
    for z in (0.34, 0.5, 0.66, 0.8):
        body.lathe([(z - 0.012, 0.425), (z + 0.012, 0.425)], IRON2, sides=14, cap0=False, cap1=False, j=0.002)
    for kk in range(14):
        t = 2 * pi * kk / 14
        body.ico(V(math.cos(t) * 0.445, math.sin(t) * 0.445, 0.93), 0.016, IRON2, sub=0, j=0.0)
    # heat: glowing cracks up the iron, scorching round the firebox
    for (a, z0, h) in ((-60, 0.6, 0.2), (-125, 0.45, 0.25), (20, 0.5, 0.18), (160, 0.55, 0.22), (230, 0.62, 0.15)):
        t = rad(a)
        d = V(math.cos(t), math.sin(t), 0)
        tn = V(-math.sin(t), math.cos(t), 0)
        pts = [d * 0.412 + V(0, 0, z0) + tn * w + V(0, 0, dz) for (dz, w) in ((0, 0), (h * 0.35, 0.02),
                                                                             (h * 0.7, -0.015), (h, 0.01))]
        body.loft(pts, [0.009, 0.008, 0.006, 0.0], GLOW, sides=3, j=0.0)
    for (a, z, r) in ((-130, 0.75, 0.05), (40, 0.42, 0.045), (100, 0.74, 0.06)):
        t = rad(a)
        d = V(math.cos(t), math.sin(t), 0)
        body.disc(d * 0.432 + V(0, 0, z), d, (r * 0.8, r), RUST, sides=7, j=0.004)
    # firebox mouth: an iron frame with a brow, glowing coals behind grille-bar teeth
    FY = -0.43
    body.box(V(0, FY + 0.05, 0.68), (0.5, 0.14, 0.06), IRON2, j=0.002)                         # brow
    body.box(V(0, FY + 0.05, 0.24), (0.48, 0.14, 0.05), IRON2, j=0.002)                         # sill
    for s in (1, -1):
        body.box(V(0.22 * s, FY + 0.05, 0.46), (0.05, 0.14, 0.42), IRON2, j=0.002)
        body.ico(V(0.22 * s, FY - 0.025, 0.62), 0.016, BRASS, sub=0, j=0.0)
        body.ico(V(0.22 * s, FY - 0.025, 0.3), 0.016, BRASS, sub=0, j=0.0)
    body.box(V(0, FY + 0.005, 0.46), (0.4, 0.01, 0.4), SOOT, j=0.0)
    body.box(V(0, FY - 0.003, 0.36), (0.38, 0.004, 0.18), COALS, j=0.0)
    for k in range(6):
        x = -0.15 + 0.06 * k
        body.ico(V(x, FY + 0.0, 0.3 + 0.03 * ((k * 7) % 3)), (0.03, 0.02, 0.025), COALS, sub=0, j=0.004)
    for k in range(7):                                                            # grille bars = teeth
        x = -0.165 + 0.055 * k
        top = 0.62 - 0.02 * abs(k - 3)
        body.bar(V(x, FY - 0.02, top + 0.04), V(x, FY - 0.02, top - 0.08), 0.014, IRON2, sides=4, j=0.001)
        body.cone(V(x, FY - 0.02, top - 0.08), V(x, FY - 0.03, top - 0.15), 0.016, IRON2, sides=4, j=0.0)
        body.cone(V(x + 0.027, FY - 0.02, 0.27), V(x + 0.027, FY - 0.03, 0.36), 0.015, IRON2, sides=4, j=0.0)
    # ash-pit door below, hanging open a crack
    body.box(V(0.0, FY - 0.01, 0.16), (0.3, 0.03, 0.08), IRON, rot=(rad(-12), 0, 0), j=0.002)
    body.box(V(0.0, FY - 0.007, 0.2), (0.26, 0.004, 0.025), COALS, j=0.0)
    # claw feet
    for k in range(4):
        t = rad(45 + 90 * k)
        d = V(math.cos(t), math.sin(t), 0)
        body.loft([d * 0.33 + V(0, 0, 0.14), d * 0.4 + V(0, 0, 0.08), d * 0.43 + V(0, 0, 0.02)],
                  [0.05, 0.045, 0.04], IRON2, sides=6)
        for c in (-1, 0, 1):
            tn = V(-d.y, d.x, 0)
            body.cone(d * 0.43 + V(0, 0, 0.03), d * 0.5 + tn * 0.035 * c + V(0, 0, 0.0), 0.02, IRON2, sides=3, j=0.0)
    # flue up the back, soot round its collar
    fl = [V(0, 0.18, 1.1), V(0, 0.2, 1.25), V(0, 0.26, 1.36), V(0, 0.38, 1.42), V(0, 0.48, 1.43)]
    body.loft(fl, [0.075, 0.07, 0.07, 0.07, 0.07], IRON2, sides=8, cap1=False)
    body.lathe([(1.12, 0.09, 0.09, 0.18), (1.16, 0.085, 0.085, 0.19)], IRON, sides=8)
    body.loft([V(0, 0.44, 1.43), V(0, 0.48, 1.43)], [0.085, 0.085], IRON, sides=8)
    # coal spilled at its feet
    for (x, y, r) in ((0.15, -0.55, 0.04), (0.22, -0.5, 0.03), (-0.2, -0.56, 0.035), (0.05, -0.6, 0.03)):
        body.ico(V(x, y, r * 0.6), (r, r * 0.9, r * 0.7), SOOT, sub=0, j=0.006)
    body.ico(V(-0.06, -0.58, 0.02), (0.025, 0.02, 0.02), COALS, sub=0, j=0.004)

    fi = Part('Fire', V(0, FY - 0.02, 0.3), body, jit=0.0)
    for k, (x, h, r) in enumerate(((-0.13, 0.2, 0.035), (-0.05, 0.28, 0.045), (0.04, 0.24, 0.04),
                                   (0.12, 0.18, 0.035))):
        _flame(fi, V(x, FY - 0.01, 0.3), h, r, FLAME, FLAME2, lean=(0.02 * (k - 1.5), -0.05), seed=k + 1)
    for (x, z) in ((-0.2, 0.75), (0.17, 0.8), (0.03, 0.88)):
        fi.ico(V(x, FY - 0.05, z), 0.012, FLAME2, sub=0)
    _flame(fi, V(0.0, FY + 0.0, 0.14), 0.08, 0.03, FLAME, FLAME2, lean=(0.0, -0.06), seed=7)

    # the gauge: a brass-rimmed dial on a pipe neck with a siphon loop, needle in the red
    hd = Part('Head', V(0, -0.12, 1.15), body, jit=0.003)
    hd.loft([V(0, -0.1, 1.12), V(0, -0.14, 1.2), V(0, -0.16, 1.26)], [0.04, 0.035, 0.035], IRON, sides=6)
    hd.torus(V(0.05, -0.15, 1.22), 0.035, 0.012, BRASS, axis='Y', segs=8, sides=4)
    hd.lathe([(1.11, 0.07), (1.14, 0.07)], IRON2, sides=6, center=(0, -0.1, 0))
    G = V(0, -0.17, 1.33)
    hd.loft([G + V(0, 0.05, 0), G + V(0, -0.03, 0)], [0.12, 0.12], BRASS, sides=14, cap0=True, cap1=False)
    hd.torus(G + V(0, -0.032, 0), 0.115, 0.014, BRASS, axis='Y', segs=14, sides=4)
    hd.disc(G + V(0, -0.028, 0), V(0, -1, 0), 0.104, DIAL, sides=14, j=0.0)
    hd.rings([[G + V(math.cos(a) * 0.098, -0.031, math.sin(a) * 0.098) for a in
               [rad(-50 + 10 * q) for q in range(9)]],
              [G + V(math.cos(a) * 0.07, -0.031, math.sin(a) * 0.07) for a in
               [rad(-50 + 10 * q) for q in range(9)]]], EYE, closed=False, j=0.0)   # red zone arc
    for q in range(9):
        a = rad(220 - 30 * q)
        hd.bar(G + V(math.cos(a) * 0.09, -0.032, math.sin(a) * 0.09), G + V(math.cos(a) * 0.075, -0.032,
               math.sin(a) * 0.075), 0.004, NEEDLE, sides=3, j=0.0)
    hd.ico(G + V(0, -0.036, 0), (0.034, 0.012, 0.034), EYE, sub=1, j=0.0)            # glowing pupil hub
    hd.bar(G + V(0, -0.04, 0), G + V(0.075, -0.04, 0.03), 0.007, NEEDLE, sides=3, j=0.0)
    hd.bar(G + V(-0.09, -0.045, 0.1), G + V(0.08, -0.045, 0.12), 0.012, IRON2, sides=3, j=0.0)   # brow

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.4 * s, 0.0, 0.86)
        arm = Part(nm, S, body, jit=0.003)
        arm.loft([V(0.36 * s, 0, 0.86), V(0.47 * s, 0, 0.86)], [0.07, 0.07], IRON2, sides=6)    # flange stub
        pts = [S + V(0.05 * s, 0, 0), S + V(0.13 * s, -0.01, -0.02), S + V(0.17 * s, -0.04, -0.1),
               S + V(0.18 * s, -0.08, -0.25), S + V(0.16 * s, -0.13, -0.38)]
        arm.loft(pts, [0.045] * 5, IRON, sides=7)
        arm.loft(pts[1:4], [0.062, 0.065, 0.06], LAG, sides=7, fm=lambda i, k: LAG2 if k % 3 == 0 else LAG)
        for u in (0.3, 0.55):
            p, tg = poly_at(pts[1:4], u)
            arm.loft([p - tg * 0.008, p + tg * 0.008], [0.068, 0.068], LAG2, sides=7, j=0.0)
        E = pts[2]
        arm.ico(E, 0.065, IRON2, sub=1, j=0.002)                                       # elbow fitting
        Wr = pts[-1]
        arm.loft([Wr, Wr + V(0, -0.02, -0.06)], [0.06, 0.06], IRON2, sides=6)            # union nut = fist
        Hc = Wr + V(0.0, -0.03, -0.12)
        arm.lathe([(Hc.z - 0.03, 0.04), (Hc.z + 0.05, 0.05)], IRON, sides=8, center=(Hc.x, Hc.y, 0))
        WC = Hc + V(0.0, -0.08, 0.0)
        arm.loft([Hc + V(0, -0.02, 0), WC], [0.012, 0.012], BRASS, sides=4)
        arm.torus(WC, 0.065, 0.012, WHEEL, axis='Y', segs=8, sides=4)
        for k in range(4):
            a = 2 * pi * k / 4 + 0.4
            arm.bar(WC, WC + V(math.cos(a) * 0.06, 0, math.sin(a) * 0.06), 0.007, WHEEL, sides=3, j=0.0)
        arm.ico(E + V(0.05 * s, -0.03, 0.04), (0.02, 0.02, 0.02), GLOW, sub=0, j=0.0)  # a hot leak at the elbow


# ============================================================================
# 冰柜里的东西 icebox — basement boss: a big chest freezer standing open, frozen mist pouring over
# the rim, and a gaunt frosted thing rising out of it: lank black hair, two pale-blue eyes,
# one long arm hooked over the front rim, the other reaching out for you
# ============================================================================
def m_icebox():
    from mathutils import Matrix
    ENAMEL = mat('FreezerEnamel', '#505855', rough=0.5)
    ENAMEL2 = mat('FreezerEnamelGrime', '#363c39', rough=0.7)
    LINER = mat('FreezerLiner', '#6a7573', rough=0.4)
    RUST = mat('PipeRust', '#4a2e1e', rough=0.9)
    CHROME = mat('FreezerChromeDull', '#7e8386', rough=0.3)
    RUB = mat('RubberSealBlack', '#141315', rough=0.8)
    COLD = mat('FreezerColdLight', '#2a74c8', emit=1.4)
    FROST = mat('FreezerFrost', '#c6d8e4', emit=0.25, rough=0.9)
    ICE = mat('FreezerIcicle', '#9cc8e4', emit=0.5, rough=0.15)
    MIST = mat('ColdMist', '#b8d6ee', alpha=0.2, rough=0.3)
    SKIN = mat('FrozenSkin', '#64707e', rough=0.6)
    SKIN2 = mat('FrozenSkinBruise', '#48505e', rough=0.7)
    HAIR = mat('WetHairBlack', '#14161c', rough=0.3)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeIceBlue', '#c8f0ff', emit=6.5)

    W2, D2, Z0, Z1 = 0.42, 0.3, 0.05, 0.6
    body = Part('Body', (0, 0, 0.3), None, jit=0.004)
    body.lathe([(Z0, W2 - 0.02, D2 - 0.02), (Z0 + 0.02, W2, D2), (Z1 - 0.01, W2, D2), (Z1, W2 - 0.012, D2 - 0.012),
                (Z1 - 0.015, W2 - 0.03, D2 - 0.03), (Z1 - 0.2, W2 - 0.035, D2 - 0.035)], ENAMEL, sides=16,
               pfn=_sq(0, 0), cap0=False, cap1=True, cap_mat=COLD,
               fm=lambda i, k: ENAMEL2 if i == 0 else (LINER if i >= 3 else ENAMEL))
    body.lathe([(Z0 + 0.06, W2 + 0.004, D2 + 0.004), (Z0 + 0.1, W2 + 0.004, D2 + 0.004)], ENAMEL2, sides=16,
               pfn=_sq(0, 0), cap0=False, cap1=False, j=0.0)
    body.dent(V(-0.25, -0.31, 0.35), 0.12, 0.035, V(0.3, 1, 0))
    for sx in (1, -1):
        for sy in (1, -1):
            body.ico(V(sx * 0.38, sy * 0.27, 0.08), (0.05, 0.05, 0.045), RUST, sub=1, j=0.004)
            body.box(V(sx * 0.35, sy * 0.24, 0.025), (0.06, 0.06, 0.05), RUB, j=0.002)
    for x in (-0.3, -0.05, 0.28):
        body.loft([V(x, -D2 - 0.003, 0.56), V(x + 0.01, -D2 - 0.006, 0.44), V(x, -D2 - 0.004, 0.32)],
                  [0.018, 0.012, 0.0], RUST, sides=3, j=0.0)
    body.box(V(0.2, -D2 - 0.004, 0.48), (0.18, 0.01, 0.045), CHROME, j=0.0)
    body.box(V(0.2, -D2 - 0.008, 0.48), (0.14, 0.008, 0.014), ENAMEL2, j=0.0)
    for k in range(5):
        body.box(V(-0.05, -D2 - 0.004, 0.14 + 0.025 * k), (0.4, 0.01, 0.01), VOID, j=0.0)
    # frost crust along the rim, icicles hanging off it
    for (x, y, rx, ry) in ((-0.3, -0.27, 0.12, 0.05), (0.0, -0.28, 0.16, 0.04), (0.3, -0.27, 0.12, 0.05),
                           (0.4, 0.0, 0.04, 0.2), (-0.4, 0.05, 0.04, 0.2), (0.0, 0.28, 0.3, 0.04)):
        body.ico(V(x, y, Z1 + 0.005), (rx, ry, 0.025), FROST, sub=1, j=0.004)
    for k in range(11):
        x = -0.36 + 0.072 * k
        if abs(x - 0.23) < 0.1:
            continue                                                            # the gripping hand is there
        _icicle(body, V(x, -D2 - 0.012, Z1 - 0.005), 0.06 + 0.04 * ((k * 7) % 3), 0.017, ICE, sides=4)
    for sx in (1, -1):
        for y in (-0.15, 0.0, 0.15):
            _icicle(body, V(sx * (W2 + 0.012), y, Z1 - 0.005), 0.05 + 0.03 * ((int(y * 20) + sx) % 2), 0.014, ICE,
                    sides=4)
    # frozen mist pouring over the front and pooling on the floor
    for (p, r) in ((V(-0.28, -0.32, 0.6), 0.06), (V(0.05, -0.33, 0.59), 0.05), (V(0.43, 0.1, 0.63), 0.05),
                   (V(-0.44, -0.1, 0.64), 0.06)):
        body.ico(p, (r * 1.4, r, r * 0.8), MIST, sub=1, j=0.008)
    body.ico(V(0.0, -0.37, 0.003), (0.3, 0.07, 0.003), ICE, sub=1, j=0.0)
    # the torso coming up out of the box: gaunt, hunched, ribs showing, ice on the spine
    tor = [V(0, 0.04, 0.42), V(0, 0.04, 0.66), V(0, 0.0, 0.85), V(0, -0.05, 0.98), V(0, -0.08, 1.06)]
    body.loft(tor, [(0.16, 0.12), (0.15, 0.11), (0.17, 0.11), (0.19, 0.11), (0.1, 0.08)], SKIN, sides=10,
              fm=lambda i, k: SKIN2 if (i == 1 and k % 3 == 0) else SKIN)
    for k in range(4):
        z = 0.72 + 0.06 * k
        y = 0.0 - 0.012 * k
        for s in (1, -1):
            body.loft([V(0.03 * s, y - 0.11, z), V(0.11 * s, y - 0.08, z - 0.015), V(0.155 * s, y - 0.02, z - 0.03)],
                      [0.01, 0.009, 0.0], SKIN2, sides=3, j=0.0)
    for k in range(5):
        p = V(0.0, 0.11 - 0.025 * k, 0.72 + 0.07 * k)
        body.cone(p, p + V(0.02 * math.sin(k * 2.0), 0.07, 0.04), 0.022, ICE, sides=4, j=0.0)
    for (p, r) in ((V(0.12, -0.02, 0.95), 0.05), (V(-0.14, 0.0, 0.93), 0.045), (V(0.05, 0.06, 0.62), 0.05)):
        body.ico(p, (r, r, r * 0.6), FROST, sub=1, j=0.004)

    # the open lid standing up behind, frosted on its underside
    hinge = V(0, D2, Z1 + 0.01)
    M = Matrix.Rotation(rad(-102), 3, 'X')
    lid = Part('Lid', hinge, body, jit=0.003)
    n0 = len(lid.bm.verts)
    lid.lathe([(Z1 + 0.01, W2 + 0.005, D2 + 0.005), (Z1 + 0.07, W2 + 0.005, D2 + 0.005),
               (Z1 + 0.09, W2 - 0.03, D2 - 0.03), (Z1 + 0.095, W2 - 0.07, D2 - 0.07)], ENAMEL, sides=16,
              pfn=_sq(0, 0), cap0=True, cap1=True)
    lid.lathe([(Z1 - 0.005, W2 - 0.04, D2 - 0.04), (Z1 + 0.012, W2 - 0.04, D2 - 0.04)], LINER, sides=16,
              pfn=_sq(0, 0), cap0=True, cap1=False, j=0.0)
    lid.box(V(0, -D2 - 0.02, Z1 + 0.045), (0.2, 0.035, 0.03), CHROME, j=0.0)
    for (x, y, rx, ry) in ((-0.2, -0.1, 0.15, 0.12), (0.15, 0.05, 0.18, 0.14), (0.0, -0.2, 0.25, 0.06)):
        lid.ico(V(x, y, Z1 - 0.008), (rx, ry, 0.02), FROST, sub=1)
    lid.xf(_since(lid, n0), M, hinge)

    # head: hunched forward, lank black hair over the face, two pale eyes through it
    H = V(0, -0.15, 1.29)
    hd = Part('Head', V(0, -0.08, 1.06), body, jit=0.004)
    hd.loft([V(0, -0.07, 1.03), V(0, -0.11, 1.13), H + V(0, 0.01, -0.06)], [0.06, 0.055, 0.06], SKIN, sides=7)
    hd.ico(H, (0.105, 0.1, 0.125), SKIN, sub=2)
    hd.ico(H + V(0, -0.065, -0.02), (0.075, 0.05, 0.085), SKIN2, sub=1, j=0.002)
    for s in (1, -1):
        hd.ico(H + V(0.038 * s, -0.095, 0.0), (0.03, 0.02, 0.026), VOID, sub=1, j=0.0)
        hd.ico(H + V(0.038 * s, -0.108, 0.002), (0.019, 0.01, 0.017), EYE, sub=1, j=0.0)
    hd.ico(H + V(0, -0.1, -0.075), (0.035, 0.012, 0.022), VOID, sub=1, j=0.0)             # mouth
    hd.ico(H + V(0, 0.01, 0.04), (0.115, 0.11, 0.11), HAIR, sub=2, j=0.004)                 # hair cap
    for k in range(13):
        a = rad(-170 + 340 * k / 12)
        if abs(math.sin(a) + 1.0) < 0.12:
            continue
        r = 0.11
        b = H + V(math.cos(a) * r, math.sin(a) * r * 0.95, 0.06)
        front = math.sin(a) < -0.5
        L = 0.2 + 0.08 * ((k * 5) % 3) + (0.12 if not front else -0.02)
        tip = b + V(math.cos(a) * 0.04, math.sin(a) * 0.03 - 0.02, -L)
        if front and abs(math.cos(a)) < 0.35:
            continue                                                            # parted over the eyes
        hd.loft([b, b + V(math.cos(a) * 0.035, math.sin(a) * 0.03, -L * 0.4), tip],
                [(0.03, 0.012), (0.026, 0.01), 0.0], HAIR, sides=4, j=0.0)
    hd.ico(H + V(0.03, 0.0, 0.14), (0.05, 0.04, 0.012), FROST, sub=1, j=0.002)

    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.17 * s, -0.04, 0.98)
        arm = Part(nm, S, body, jit=0.003)
        arm.ico(S, (0.065, 0.06, 0.06), SKIN, sub=1)
        if s > 0:   # hooked over the front rim, long fingers hanging down the front
            E = V(0.32, -0.16, 0.86)
            Wr = V(0.24, -0.3, 0.66)
            arm.loft([S, E, Wr], [0.048, 0.036, 0.03], SKIN, sides=6)
            arm.ico(E, 0.04, SKIN2, sub=1, j=0.002)
            arm.ico(Wr + V(0, -0.02, -0.005), (0.045, 0.035, 0.03), SKIN, sub=1)
            for f in range(4):
                b = Wr + V(-0.04 + 0.027 * f, -0.035, -0.01)
                arm.loft([b, b + V(0.0, -0.025, -0.02), b + V(0.003 * (f - 1.5), -0.025, -0.11),
                          b + V(0.006 * (f - 1.5), -0.015, -0.16)], [0.011, 0.01, 0.008, 0.0], SKIN, sides=4, j=0.0)
        else:       # reaching out at you, fingers splayed
            E = V(-0.36, -0.24, 0.98)
            Wr = V(-0.36, -0.5, 0.86)
            arm.loft([S, E, Wr], [0.048, 0.036, 0.03], SKIN, sides=6)
            arm.ico(E, 0.04, SKIN2, sub=1, j=0.002)
            arm.ico(Wr + V(0, -0.03, 0.0), (0.04, 0.045, 0.022), SKIN, sub=1)
            for f in range(5):
                a = rad(-60 + 30 * f)
                d = V(math.sin(a) * 0.6, -1.0, math.cos(a) * 0.25 - 0.05).normalized()
                b = Wr + V(0, -0.05, 0) + d * 0.02
                L = 0.13 if f in (1, 2, 3) else 0.08
                arm.loft([b, b + d * L * 0.5, b + d * L + V(0, 0, -0.025)], [0.01, 0.008, 0.0], SKIN, sides=4, j=0.0)
        arm.ico(E + V(0, 0, 0.02), (0.035, 0.035, 0.012), FROST, sub=1, j=0.002)


# ============================================================================
# 洗衣机 washer — basement boss, two forms: a grimy front-loading washing machine on corrugated
# hose legs, its round door one huge eye. 洗涤 (1): soapy water sloshing in the drum (blue glow),
# a sock swirling in it like a pupil, suds frothing out. 甩干 (2): the drum spinning flat out, water
# flung off in arcs, the door glowing white, the whole machine shaking and walking off one foot.
# ============================================================================
def _washer(phase):
    from mathutils import Matrix
    ENAMEL = mat('WasherEnamel', '#545b58', rough=0.45)
    ENAMEL2 = mat('WasherEnamelGrime', '#383e3b', rough=0.6)
    PANEL = mat('WasherPanel', '#2a2e2d', rough=0.5)
    CHROME = mat('WasherChromeDull', '#80868a', rough=0.3)
    RUB = mat('RubberSealBlack', '#141315', rough=0.8)
    RUST = mat('PipeRust', '#4a2e1e', rough=0.9)
    HOSE = mat('WasherHoseGrey', '#5a5e60', rough=0.7)
    VOID = mat('DrumVoid', '#0a1218', rough=0.4)
    SOCK = mat('SockRed', '#6a2224', rough=0.95)
    SOCK2 = mat('SockBlackWet', '#140c10', rough=0.5)
    SUDS = mat('SoapSuds', '#d6e6ef', emit=0.35, rough=0.6)
    DROP = mat('WaterDrop', '#8ec9ef', alpha=0.6, rough=0.05)
    if phase == 1:
        WATER = mat('WasherWaterBlue', '#2a84d8', emit=1.8, rough=0.05)
        WATER2 = mat('WasherWaterFoam', '#8ccfff', emit=1.3, rough=0.05)
        GLASS = mat('WasherGlass', '#9cc8e0', alpha=0.25, rough=0.02)
        LED = mat('WasherLedBlue', '#6ad0ff', emit=5.0)
    else:
        WATER = mat('WasherSpinWhite', '#e8f4ff', emit=4.5, rough=0.05)
        WATER2 = mat('WasherSpinBlue', '#6ac0ff', emit=3.0, rough=0.05)
        GLASS = mat('WasherGlassGlow', '#e6f2ff', emit=1.4, alpha=0.45, rough=0.02)
        LED = mat('WasherLedWhite', '#f0f8ff', emit=6.0)

    W2, D2, Z0, Z1 = 0.31, 0.29, 0.3, 1.25
    body = Part('Body', (0, 0, 0.6), None, jit=0.003)
    body.lathe([(Z0, W2 - 0.02, D2 - 0.02), (Z0 + 0.02, W2, D2), (Z1 - 0.02, W2, D2), (Z1, W2 - 0.015, D2 - 0.015)],
               ENAMEL, sides=16, pfn=_sq(0, 0, 0.2), cap0=True, cap1=True, cap_mat=PANEL,
               fm=lambda i, k: ENAMEL2 if i == 0 else ENAMEL)
    body.lathe([(Z0 + 0.03, W2 + 0.004, D2 + 0.004), (Z0 + 0.09, W2 + 0.004, D2 + 0.004)], ENAMEL2, sides=16,
               pfn=_sq(0, 0, 0.2), cap0=False, cap1=False, j=0.0)              # grimy kick plate
    body.box(V(0, -0.0, Z0 - 0.01), (0.5, 0.46, 0.04), RUB, j=0.002)            # underside
    # control panel along the top front: detergent drawer, programme dial (one small light), buttons
    PZ = Z1 - 0.1
    body.box(V(0, -D2 - 0.005, PZ), (0.6, 0.02, 0.16), PANEL, j=0.001)
    body.box(V(0, -D2 - 0.01, PZ - 0.085), (0.6, 0.01, 0.008), RUB, j=0.0)
    body.box(V(-0.16, -D2 - 0.02, PZ), (0.2, 0.025, 0.1), ENAMEL, j=0.001)             # drawer
    body.box(V(-0.16, -D2 - 0.034, PZ - 0.01), (0.1, 0.006, 0.02), RUB, j=0.0)
    body.ico(V(-0.2, -D2 - 0.02, PZ + 0.055), (0.05, 0.015, 0.012), SUDS, sub=1, j=0.0)  # dried soap crust
    body.loft([V(0.17, -D2 - 0.01, PZ), V(0.17, -D2 - 0.04, PZ)], [0.05, 0.045], CHROME, sides=10)
    body.bar(V(0.17, -D2 - 0.042, PZ - 0.02), V(0.17, -D2 - 0.042, PZ + 0.03), 0.008, RUB, sides=3, j=0.0)
    body.ico(V(0.05, -D2 - 0.017, PZ + 0.03), (0.012, 0.006, 0.012), LED, sub=1, j=0.0)
    for k in range(3):
        body.box(V(0.0 + 0.04 * k, -D2 - 0.018, PZ - 0.03), (0.025, 0.01, 0.018), CHROME, j=0.0)
    # rust round the bottom, a dent, water stains under the door
    for sx in (1, -1):
        body.ico(V(sx * 0.28, -0.26, Z0 + 0.05), (0.06, 0.05, 0.05), RUST, sub=1, j=0.006)
    body.dent(V(0.3, -0.1, 0.56), 0.1, 0.025, V(-1, 0, 0))
    for x in (-0.06, 0.08):
        body.loft([V(x, -D2 - 0.003, 0.46), V(x + 0.01, -D2 - 0.004, 0.4), V(x, -D2 - 0.003, 0.34)],
                  [0.014, 0.01, 0.0], RUST, sides=3, j=0.0)
    # the door ring is set in a recessed bezel
    DC = V(0, -D2, 0.68)
    body.loft([DC + V(0, 0.0, 0), DC + V(0, -0.012, 0)], [0.255, 0.25], ENAMEL2, sides=20, cap0=False,
              cap1=False)
    # drain hose curled behind like a tail, the inlet hose up the back
    body.loft([V(0.15, D2 - 0.01, 0.5), V(0.2, D2 + 0.07, 0.47), V(0.2, D2 + 0.13, 0.38), V(0.13, D2 + 0.14, 0.3),
               V(0.05, D2 + 0.1, 0.3), V(0.04, D2 + 0.07, 0.36)], [0.026] * 6, HOSE, sides=6,
              fm=lambda i, k: RUB if i % 2 else HOSE)
    body.loft([V(-0.15, D2 - 0.01, Z1 - 0.12), V(-0.15, D2 + 0.06, Z1 - 0.05), V(-0.12, D2 + 0.1, Z1 + 0.02)],
              [0.02] * 3, RUB, sides=5)
    # suds / water around its feet
    body.ico(V(0.0, -0.34, 0.004), (0.3, 0.16, 0.005), DROP, sub=1, j=0.0)
    if phase == 1:
        for (p, r) in ((V(-0.12, -D2 - 0.04, 0.44), 0.045), (V(0.0, -D2 - 0.05, 0.42), 0.055),
                       (V(0.13, -D2 - 0.04, 0.45), 0.04), (V(0.06, -D2 - 0.07, 0.36), 0.035),
                       (V(-0.05, -D2 - 0.07, 0.05), 0.05), (V(0.15, -0.42, 0.04), 0.04), (V(-0.2, -0.4, 0.035), 0.035)):
            body.ico(p, r, SUDS, sub=1, j=0.006)
    else:
        # water flung off in curved sheets and drops all round the door
        for k in range(8):
            a0 = 2 * pi * k / 8 + 0.3
            pts = []
            for q in range(5):
                a = a0 + 0.22 * q
                r = 0.27 + 0.06 * q
                pts.append(DC + V(math.cos(a) * r, -0.04 - 0.035 * q, math.sin(a) * r))
            body.loft(pts, [0.012, 0.016, 0.016, 0.012, 0.0], WATER2 if k % 2 else DROP, sides=4, j=0.0)
            body.ico(pts[-1] + V(math.cos(a0 + 1.1) * 0.04, -0.02, math.sin(a0 + 1.1) * 0.04), 0.016, DROP, sub=0,
                     j=0.0)
        for (p, r) in ((V(0.36, -0.05, 1.1), 0.018), (V(-0.38, 0.0, 0.9), 0.016), (V(0.4, -0.15, 0.4), 0.02),
                       (V(-0.36, -0.2, 0.3), 0.018), (V(0.05, -0.1, 1.26), 0.015)):
            body.ico(p, r, DROP, sub=0, j=0.0)

    # door: chrome ring, rubber gasket, domed glass, handle on the right, hinge on the left
    dr = Part('Door', DC + V(0, -0.02, 0), body, jit=0.002)
    dr.torus(DC + V(0, -0.03, 0), 0.215, 0.035, CHROME, axis='Y', segs=20, sides=5, sb=1.0)
    dr.torus(DC + V(0, -0.025, 0), 0.18, 0.018, RUB, axis='Y', segs=20, sides=4)
    dr.loft([DC + V(0, -0.03, 0), DC + V(0, -0.06, 0), DC + V(0, -0.075, 0)], [0.185, 0.15, 0.09], GLASS, sides=20,
            cap0=False, cap1=True)
    dr.box(DC + V(0.235, -0.05, 0.0), (0.05, 0.03, 0.12), PANEL, j=0.0)
    dr.box(DC + V(-0.235, -0.02, 0.0), (0.04, 0.03, 0.08), CHROME, j=0.0)
    dr.bar(DC + V(-0.15, -0.065, 0.2), DC + V(0.15, -0.065, 0.22), 0.016, PANEL, sides=3, j=0.0)  # heavy brow
    if phase == 2:
        dr.torus(DC + V(0, -0.055, 0), 0.24, 0.01, WATER, axis='Y', segs=20, sides=3, j=0.0)      # glowing rim

    # drum: what you see through the glass. 1 = water sloshing in the lower half, sock pupil;
    # 2 = everything plastered round the wall by the spin, a bright ring, the sock a smear
    du = Part('Drum', DC + V(0, 0.0, 0), body, jit=0.0)
    du.disc(DC + V(0, -0.004, 0), V(0, -1, 0), 0.19, VOID, sides=20)
    for k in range(12):
        a = 2 * pi * k / 12
        du.ico(DC + V(math.cos(a) * 0.16, -0.006, math.sin(a) * 0.16), 0.008, PANEL, sub=0)
    for k in range(3):                                                           # drum paddles
        a = 2 * pi * k / 3 + 0.5
        du.box(DC + V(math.cos(a) * 0.165, -0.01, math.sin(a) * 0.165), (0.05, 0.02, 0.02), PANEL,
               rot=(0, -a, 0))
    if phase == 1:
        pts = []
        for q in range(11):
            x = -0.18 + 0.036 * q
            pts.append(DC + V(x, -0.01, 0.03 + 0.03 * math.sin(q * 1.1)))
        for q in range(1, 10):
            a = pi + pi * q / 10
            pts.append(DC + V(-math.cos(a) * 0.18, -0.01, math.sin(a) * 0.18))
        _poly(du, pts, WATER)
        for q in range(9):
            x = -0.16 + 0.04 * q
            du.ico(DC + V(x, -0.016, 0.04 + 0.03 * math.sin(q * 1.1 + 0.3)), 0.022 + 0.006 * (q % 2), WATER2, sub=0)
        for (x, z, r) in ((-0.05, 0.1, 0.02), (0.08, 0.12, 0.015), (0.1, -0.08, 0.018), (-0.1, -0.09, 0.015)):
            du.ico(DC + V(x, -0.016, z), r, SUDS, sub=0)
        # a balled-up dark sock turning in the middle: the pupil
        du.ico(DC + V(0.0, -0.03, 0.0), (0.07, 0.03, 0.07), SOCK2, sub=2)
        du.loft([DC + V(0.04, -0.035, -0.04), DC + V(0.08, -0.04, -0.08), DC + V(0.1, -0.036, -0.12)],
                [0.03, 0.028, 0.02], SOCK, sides=6)
        du.ico(DC + V(-0.02, -0.06, 0.025), (0.016, 0.008, 0.016), WATER2, sub=1)        # a hole worn in the heel
    else:
        du.torus(DC + V(0, -0.02, 0), 0.155, 0.03, WATER, axis='Y', segs=20, sides=4)
        du.torus(DC + V(0, -0.02, 0), 0.11, 0.012, WATER2, axis='Y', segs=16, sides=3)
        for k in range(5):                                                       # swirl streaks
            a = 2 * pi * k / 5
            pts = [DC + V(math.cos(a + 0.35 * q) * (0.06 + 0.025 * q), -0.02, math.sin(a + 0.35 * q) *
                          (0.06 + 0.025 * q)) for q in range(4)]
            du.loft(pts, [0.006, 0.01, 0.01, 0.0], WATER, sides=3)
        sk = [DC + V(math.cos(a) * 0.15, -0.03, math.sin(a) * 0.15) for a in (1.2, 1.7, 2.2, 2.6)]
        du.loft(sk, [0.025, 0.03, 0.028, 0.018], SOCK, sides=5)

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.17 * s, -0.04, Z0 + 0.01)
        leg = Part(nm, Hp, body, jit=0.002)
        F = V(0.25 * s, -0.09, 0.03)
        pts = [Hp + V(0, 0, 0.02), Hp + V(0.04 * s, -0.02, -0.06), F + V(0.0, 0.03, 0.09), F + V(0, 0, 0.045)]
        rr = []
        prs = []
        for q in range(13):
            p, _t = poly_at(pts, q / 12)
            prs.append(p)
            rr.append(0.04 if q % 2 else 0.033)
        leg.loft(prs, rr, HOSE, sides=7, fm=lambda i, k: RUB if i % 4 == 0 else HOSE)
        leg.lathe([(Hp.z - 0.01, 0.05), (Hp.z + 0.02, 0.05)], CHROME, sides=8, center=(Hp.x, Hp.y, 0))
        leg.ico(F + V(0, -0.01, 0.0), (0.06, 0.07, 0.03), RUB, sub=1)

    if phase == 2:
        # shaking itself across the floor: rolled onto the right foot, left foot up
        _tilt_all(Matrix.Rotation(rad(-6), 3, 'Y'), V(-0.25, 0, 0))


def m_washer():
    _washer(1)


def m_washer2():
    _washer(2)


FOES.update({'slug': m_slug, 'leakpipe': m_leakpipe, 'freezer': m_freezer, 'furnace': m_furnace,
             'icebox': m_icebox, 'washer': m_washer, 'washer2': m_washer2})
FOE_PARTS.update({
    'slug': ['Body', 'EyeL', 'EyeR', 'Tail'],
    'leakpipe': ['Body', 'Valve', 'Spray', 'LegL', 'LegR'],
    'freezer': ['Body', 'Lid', 'Frost'],
    'furnace': ['Body', 'Head', 'ArmL', 'ArmR', 'Fire'],
    'icebox': ['Body', 'Head', 'ArmL', 'ArmR', 'Lid'],
    'washer': ['Body', 'Door', 'Drum', 'LegL', 'LegR'],
    'washer2': ['Body', 'Door', 'Drum', 'LegL', 'LegR'],
})


# ============================================================================
# Attic (阁楼, electric + wind) — things put away and forgotten: dust, frayed cords, old bulbs.
# Master bedroom (主卧, fog + perfume) — the parents' room a child rarely enters: dusky violet,
# tarnished gilt, quilts and coats, a pale figure in the mirror.
# ============================================================================
def _oval(c, rx, rz, n=16, phase=0.0):
    """Points round an upright oval in the XZ plane through c (mirror glass, frames)."""
    c = Vector(c)
    return [c + V(math.cos(2 * pi * k / n + phase) * rx, 0, math.sin(2 * pi * k / n + phase) * rz) for k in range(n)]


def _dust(part, c, r, m, seed, n=4):
    """A few flattened grey dust tufts lying on a surface round c."""
    rng = random.Random(seed)
    c = Vector(c)
    for i in range(n):
        p = c + V(rng.uniform(-r, r), rng.uniform(-r, r), 0)
        part.ico(p, (r * rng.uniform(0.3, 0.5), r * rng.uniform(0.3, 0.5), r * 0.12), m, sub=1, j=r * 0.05)


# ============================================================================
# 旧电扇 fan — an old dusty desk fan: wire cage, three blades, a cracked base, a frayed cord
# trailing behind like a tail, one cold eye on the grille badge over the hub
# ============================================================================
def m_fan():
    INK = mat('InkBlack', '#121014')
    IRON = mat('FanIronDusty', '#2a2a2e', rough=0.6)
    CHROME = mat('FanChromeDull', '#4a4c50', rough=0.35)
    CAGE = mat('FanCageWire', '#44464b', rough=0.4)
    BLADE = mat('FanBladeSlate', '#3c4a4e', rough=0.5)
    BLADE2 = mat('FanBladeRust', '#55361f', rough=0.75)
    DUST = mat('AtticDust', '#4e4b47', rough=1.0)
    CORD = mat('ClothCordBrown', '#2e241c', rough=0.95)
    COPPER = mat('CopperWire', '#a0602c', rough=0.4)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeFanBlue', '#a8e6ff', emit=5.5)
    SPARK = mat('SparkBlueWhite', '#d8f4ff', emit=7.0)

    body = Part('Body', (0, 0, 0.05), None, jit=0.003)
    # round cast base, cracked across, a chip knocked out of the rim
    body.lathe([(0.0, 0.17), (0.03, 0.175), (0.05, 0.155), (0.062, 0.07), (0.066, 0.04)], IRON, sides=14)
    body.dent(V(0.15, -0.08, 0.04), 0.06, 0.025, V(-0.8, 0.5, -0.3))
    for a, b in ((V(-0.16, -0.03, 0.036), V(-0.08, 0.0, 0.052)), (V(-0.08, 0.0, 0.052), V(-0.02, -0.05, 0.062)),
                 (V(-0.08, 0.0, 0.052), V(-0.1, 0.07, 0.048))):
        body.bar(a, b, 0.006, VOID, sides=3, j=0.0)
    body.lathe([(0.0, 0.176), (0.012, 0.178)], INK, sides=14, cap0=False, cap1=False, j=0.0)
    body.box(V(0, -0.16, 0.03), (0.05, 0.03, 0.022), CHROME, j=0.001)           # the speed switch
    body.box(V(0.01, -0.172, 0.036), (0.012, 0.014, 0.02), INK, rot=(0, 0, rad(20)), j=0.0)
    _dust(body, V(0.05, 0.06, 0.055), 0.06, DUST, seed=3)
    # stem
    body.lathe([(0.06, 0.04), (0.075, 0.034), (0.085, 0.024)], CHROME, sides=8, cap0=False)
    body.loft([V(0, 0, 0.08), V(0, 0, 0.22), V(0, 0.004, 0.36)], [0.022, 0.02, 0.019], CHROME, sides=7)
    body.lathe([(0.355, 0.03), (0.38, 0.03), (0.39, 0.02)], IRON, sides=8)

    # head: motor housing behind, the wire cage in front (turns on the stem)
    hd = Part('Head', (0, 0, 0.38), body, jit=0.003)
    for s in (1, -1):                                                           # yoke
        hd.loft([V(0, 0.0, 0.385), V(0.08 * s, 0.03, 0.39), V(0.1 * s, 0.06, 0.44), V(0.08 * s, 0.07, 0.47)],
                [0.012, 0.012, 0.012, 0.014], IRON, sides=4)
        hd.ico(V(0.08 * s, 0.07, 0.47), 0.018, CHROME, sub=1, j=0.0)
    M = V(0, 0.1, 0.47)
    hd.ico(M, (0.075, 0.1, 0.078), IRON, sub=2)
    hd.lathe([(M.z - 0.05, 0.0), (M.z - 0.03, 0.06), (M.z + 0.03, 0.06), (M.z + 0.05, 0.0)], IRON, sides=10,
             center=(0, M.y + 0.07, 0), pfn=_rotp((0, M.y + 0.07, M.z), (rad(90), 0, 0)))
    for k in range(4):                                                          # cooling slots at the back
        z = M.z - 0.03 + 0.02 * k
        hd.bar(V(-0.035, M.y + 0.1, z), V(0.035, M.y + 0.1, z), 0.004, VOID, sides=3, j=0.0)
    hd.lathe([(M.z + 0.07, 0.014), (M.z + 0.1, 0.012), (M.z + 0.105, 0.018), (M.z + 0.12, 0.0)], CHROME, sides=6,
             center=(0, M.y + 0.02, 0))                                         # oscillation knob
    _dust(hd, M + V(0, -0.01, 0.075), 0.05, DUST, seed=5, n=3)
    hd.bar(M + V(0, -0.08, 0), V(0, -0.03, 0.47), 0.012, CHROME, sides=6)          # shaft
    C = V(0, -0.04, 0.47)
    R = 0.19
    hd.torus(C + V(0, 0.01, 0), R, 0.008, CAGE, axis='Y', segs=22, sides=4)        # rim band
    for y, r in ((-0.06, 0.165), (-0.095, 0.115), (-0.115, 0.06), (0.05, 0.15), (0.075, 0.09)):
        hd.torus(C + V(0, y, 0), r, 0.0035, CAGE, axis='Y', segs=18, sides=3)
    front = [(R, 0.01), (0.165, -0.06), (0.115, -0.095), (0.06, -0.115), (0.03, -0.122)]
    back = [(R, 0.01), (0.15, 0.05), (0.09, 0.075), (0.03, 0.085)]
    for k in range(14):
        a = 2 * pi * k / 14 + 0.1
        cs, sn = math.cos(a), math.sin(a)
        if k != 4:
            hd.loft([C + V(cs * r, y, sn * r) for r, y in front], [0.0035] * 5, CAGE, sides=3, j=0.0)
        else:                                                                   # one wire sprung loose
            hd.loft([C + V(cs * R, 0.01, sn * R), C + V(cs * 0.17, -0.06, sn * 0.17),
                     C + V(cs * 0.2, -0.13, sn * 0.2), C + V(cs * 0.24, -0.16, sn * 0.22)], [0.0035] * 4, CAGE,
                    sides=3, j=0.0)
        if k % 2 == 0:
            hd.loft([C + V(cs * r, y, sn * r) for r, y in back], [0.0035] * 4, CAGE, sides=3, j=0.0)
    hd.dent(C + V(-0.12, -0.08, 0.1), 0.07, 0.025, V(0.5, 0.6, -0.4))          # a dent in the cage
    # grille badge over the hub with the one eye
    B = C + V(0, -0.128, 0)
    hd.lathe([(B.z - 0.008, 0.0), (B.z - 0.008, 0.04), (B.z + 0.008, 0.04), (B.z + 0.008, 0.0)], CHROME, sides=10,
             center=(0, B.y, 0), pfn=_rotp(B, (rad(90), 0, 0)))
    hd.ico(B + V(0, -0.012, 0), (0.028, 0.012, 0.028), VOID, sub=1, j=0.0)
    hd.ico(B + V(0, -0.02, 0), (0.017, 0.009, 0.017), EYE, sub=1, j=0.0)
    hd.bar(B + V(-0.03, -0.012, 0.03), B + V(0.03, -0.012, 0.022), 0.005, INK, sides=3, j=0.0)   # a heavy brow

    # blades spin about the shaft (Godot local Z)
    bl = Part('Blades', C, hd, jit=0.002)
    bl.ico(C + V(0, 0.005, 0), (0.042, 0.03, 0.042), CHROME, sub=1)
    for k in range(3):
        a = rad(90 + 120 * k)
        d = V(math.cos(a), 0, math.sin(a))
        w = V(-math.sin(a), 0, math.cos(a))
        L = 0.165 if k != 2 else 0.125                                          # one blade snapped short
        outline = []
        for u, hw in ((0.03, 0.018), (0.06, 0.035), (0.1, 0.055), (0.14, 0.062), (L, 0.045), (L + 0.012, 0.0)):
            if u > L + 0.012:
                continue
            outline.append((u, hw))
        left = [C + d * u + w * hw + V(0, -0.02 * hw / 0.06, 0) for u, hw in outline]
        right = [C + d * u - w * hw + V(0, 0.02 * hw / 0.06, 0) for u, hw in outline]
        _poly(bl, left + right[::-1], BLADE2 if k == 2 else BLADE)
        bl.bar(C + d * 0.03, C + d * 0.1, 0.008, CHROME, sides=4, j=0.0)

    # the cord: trails out of the back of the base and curls on the floor, frayed at the end
    tl = Part('Tail', (0, 0.15, 0.03), body, jit=0.003)
    pts = [V(0, 0.15, 0.035), V(0.02, 0.24, 0.015), V(-0.02, 0.33, 0.012), V(-0.1, 0.38, 0.012),
           V(-0.17, 0.33, 0.012), V(-0.15, 0.25, 0.014)]
    tl.loft(pts, [0.013] * len(pts), CORD, sides=4, fm=lambda i, k: CORD if i % 2 else INK)
    tl.lathe([(0.02, 0.018), (0.05, 0.018)], INK, sides=6, center=(0, 0.17, 0),
             pfn=_rotp((0, 0.17, 0.035), (rad(90), 0, 0)))                    # strain relief
    E = pts[-1]
    for k, d in enumerate((V(0.02, -0.04, 0.02), V(0.04, -0.03, 0.0), V(0.0, -0.045, 0.03))):
        tl.cone(E, E + d, 0.004, COPPER, sides=3, j=0.0)
    tl.ico(E + V(0.02, -0.05, 0.03), 0.012, SPARK, sub=1, j=0.0)


# ============================================================================
# 灯串 lights — a tangle of old Christmas fairy lights walking like a little knot creature,
# the plug as its head; a few bulbs still glow (Glow / Glow2 blink in turn), most are dead
# ============================================================================
def m_lights():
    WIRE = mat('LightsWireGreen', '#1d2a1e', rough=0.6)
    WIRE2 = mat('LightsWireDark', '#111711', rough=0.6)
    SOCK = mat('BulbSocketGreen', '#28362a', rough=0.5)
    DEAD = mat('BulbDeadGlass', '#3e3832', rough=0.2)
    LIT = mat('BulbWarmYellow', '#ffcc4a', emit=2.6)
    LIT2 = mat('BulbAmber', '#ff9a36', emit=2.2)
    PLUG = mat('PlugBakelite', '#2a201a', rough=0.45)
    BRASS = mat('PlugProngBrass', '#8a7240', rough=0.35)
    DUST = mat('AtticDust', '#4e4b47', rough=1.0)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyePlugYellow', '#ffe27a', emit=5.5)

    K = V(0, 0, 0.3)
    body = Part('Body', K, None, jit=0.004)
    g1 = Part('Glow', K, body, jit=0.0)
    g2 = Part('Glow2', K, body, jit=0.0)
    rng = random.Random(21)
    loops = []
    for i in range(9):
        ax = V(rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))
        loops.append(_ring_pts(K + V(rng.uniform(-0.04, 0.04), rng.uniform(-0.04, 0.04), rng.uniform(-0.03, 0.03)),
                               ax, 0.1 + 0.02 * (i % 3), n=12, wob=0.28, seed=40 + i))
    body.ico(K, (0.09, 0.08, 0.08), WIRE2, sub=1, j=0.01)                       # the snarl in the middle
    nb = 0
    for i, lp in enumerate(loops):
        body.loft(lp, [0.009] * len(lp), WIRE if i % 2 else WIRE2, sides=4, cap0=False, cap1=False, j=0.0)
        for k in range(i % 4, 12, 4):
            p = lp[k]
            d = (p - K).normalized()
            d = (d + V(0, 0, 0.25)).normalized()
            body.loft([p, p + d * 0.022], [0.012, 0.011], SOCK, sides=5, j=0.0)
            b = p + d * 0.022
            tip = b + d * 0.05
            body.loft([b, b + d * 0.02, tip], [0.012, 0.017, 0.0], DEAD, sides=5, j=0.0)
            lit = (i * 4 + k) % 3
            if lit != 2:
                tgt = g1 if nb % 2 == 0 else g2
                tgt.loft([b - d * 0.002, b + d * 0.02, tip + d * 0.006], [0.015, 0.021, 0.0],
                         LIT if nb % 3 else LIT2, sides=5, j=0.0)
                nb += 1
    _dust(body, K + V(0.0, 0.03, 0.14), 0.05, DUST, seed=7, n=3)

    # head: the old two-pin plug on a short lead, face forwards, prongs for a snout
    hd = Part('Head', K + V(0, 0, 0.13), body, jit=0.003)
    H = V(0, -0.04, 0.6)
    hd.loft([K + V(0.0, 0.0, 0.12), K + V(0.02, -0.01, 0.2), K + V(0.0, -0.03, 0.25), H + V(0, 0.0, -0.05)],
            [0.011, 0.011, 0.011, 0.016], WIRE, sides=4)
    hd.cone(H + V(0, 0, -0.08), H + V(0, 0, -0.03), 0.022, PLUG, sides=6)
    hd.box(H, (0.1, 0.075, 0.085), PLUG, j=0.002)
    hd.box(H + V(0, 0.0, 0.048), (0.085, 0.065, 0.014), PLUG, j=0.002)
    hd.box(H + V(0.0, 0.039, 0.0), (0.05, 0.004, 0.04), DUST, j=0.0)             # faded label
    for s in (1, -1):
        bend = V(0.0, 0.0, -0.015) if s < 0 else V(0, 0, 0)
        hd.box(H + V(0.022 * s, -0.065, -0.015) + bend * 0.5, (0.007, 0.055, 0.02), BRASS,
               rot=(rad(12) if s < 0 else 0, 0, 0), j=0.0)
        hd.ico(H + V(0.025 * s, -0.04, 0.02), (0.016, 0.006, 0.013), VOID, sub=1, j=0.0)
        hd.ico(H + V(0.025 * s, -0.044, 0.02), (0.01, 0.005, 0.008), EYE, sub=1, j=0.0)
    hd.ico(H + V(0, -0.038, -0.032), (0.012, 0.004, 0.005), VOID, sub=0, j=0.0)

    # legs: two loops of wire stamping on dead bulbs
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = K + V(0.07 * s, 0, -0.1)
        leg = Part(nm, Hp, body, jit=0.003)
        F = V(0.11 * s, -0.01, 0.03)
        leg.loft([Hp, Hp + V(0.04 * s, -0.03, -0.08), F + V(0, 0, 0.04), F], [0.01] * 4, WIRE, sides=4)
        leg.loft([Hp + V(0.0, 0.02, 0.0), Hp + V(0.02 * s, 0.05, -0.1), F + V(0, 0.03, 0.03), F], [0.008] * 4, WIRE2,
                 sides=4)
        leg.loft([F + V(0, 0.015, 0), F + V(0, -0.01, -0.005)], [0.016, 0.016], SOCK, sides=6, j=0.0)
        leg.loft([F + V(0, -0.01, -0.005), F + V(0, -0.04, -0.01), F + V(0, -0.075, -0.015)], [0.016, 0.022, 0.0],
                 DEAD, sides=6, j=0.0)
    # arms: two loose ends dangling, one with a lit bulb
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = K + V(0.14 * s, -0.02, 0.03)
        arm = Part(nm, S, body, jit=0.003)
        W = S + V(0.08 * s, -0.04, -0.12)
        arm.loft([S, S + V(0.06 * s, -0.01, -0.03), W], [0.009, 0.009, 0.009], WIRE, sides=4)
        arm.loft([W, W + V(0.005 * s, 0, -0.02)], [0.012, 0.011], SOCK, sides=5, j=0.0)
        tip = W + V(0.01 * s, -0.005, -0.075)
        arm.loft([W + V(0, 0, -0.02), W + V(0.005 * s, 0, -0.04), tip], [0.013, 0.018, 0.0],
                 LIT if s > 0 else DEAD, sides=5, j=0.0)


# ============================================================================
# 旧收音机 radio — a boxy valve radio on stubby legs: the speaker grille a grinning mouth, two
# knobs for eyes, a dial window between them, a bent antenna; valves glow through the back
# ============================================================================
def m_radio():
    WOOD = mat('RadioWalnutInk', '#231713', rough=0.55)
    WOOD2 = mat('RadioWalnutDark', '#140d0b', rough=0.6)
    CLOTH = mat('RadioGrilleCloth', '#3d3227', rough=1.0)
    BRASS = mat('RadioBrassDull', '#7a6234', rough=0.4)
    BAKE = mat('RadioKnobBakelite', '#1a1210', rough=0.35)
    DIAL = mat('RadioDialAmber', '#e6a84a', emit=2.2)
    VALVE = mat('RadioValveGlow', '#ff7a2a', emit=4.0)
    EYE = mat('EyeRadioAmber', '#ffb84a', emit=3.5)
    CHROME = mat('FanChromeDull', '#4a4c50', rough=0.35)
    VOID = mat('FaceVoid', '#050405')
    DUST = mat('AtticDust', '#4e4b47', rough=1.0)
    INK = mat('InkBlack', '#121014')
    CORD = mat('ClothCordBrown', '#2e241c', rough=0.95)

    body = Part('Body', (0, 0, 0.14), None, jit=0.003)
    body.box(V(0, 0, 0.29), (0.42, 0.24, 0.28), WOOD)
    body.box(V(0, 0, 0.44), (0.44, 0.26, 0.026), WOOD2)
    body.box(V(0, 0.0, 0.462), (0.38, 0.22, 0.02), WOOD)
    body.box(V(0, 0, 0.145), (0.44, 0.26, 0.026), WOOD2)
    for s in (1, -1):                                                           # corner mouldings
        body.bar(V(0.208 * s, -0.118, 0.16), V(0.208 * s, -0.118, 0.425), 0.012, WOOD2, sides=4)
    body.dent(V(-0.2, -0.12, 0.43), 0.06, 0.02, V(0.6, 0.6, -0.4))                # a knock on the corner
    _dust(body, V(-0.05, 0.02, 0.475), 0.08, DUST, seed=9, n=5)
    # the mouth: a brass-framed grille, slats for teeth, cloth torn in one spot
    body.box(V(0, -0.121, 0.245), (0.29, 0.01, 0.12), CLOTH, j=0.0)
    body.box(V(0.08, -0.124, 0.215), (0.05, 0.006, 0.04), VOID, j=0.0)
    body.ico(V(0.08, -0.123, 0.215), (0.012, 0.004, 0.01), VALVE, sub=0, j=0.0)
    for k in range(11):
        x = -0.125 + 0.025 * k
        zb = 0.195 + 0.03 * (x / 0.125) ** 2
        zt = 0.3 - 0.012 * (x / 0.125) ** 2
        body.bar(V(x, -0.13, zb), V(x, -0.13, zt), 0.0055, BRASS, sides=4, j=0.0)
    frame = [V(-0.145, -0.13, 0.3), V(-0.12, -0.13, 0.31), V(0.12, -0.13, 0.31), V(0.145, -0.13, 0.3),
             V(0.145, -0.13, 0.215), V(0.12, -0.13, 0.185), V(-0.12, -0.13, 0.185), V(-0.145, -0.13, 0.215),
             V(-0.145, -0.13, 0.3)]
    body.loft(frame, [0.009] * len(frame), BRASS, sides=4, cap0=False, cap1=False, j=0.0)
    # dial window between the eyes, the needle stuck
    body.box(V(0, -0.123, 0.375), (0.11, 0.006, 0.04), DIAL, j=0.0)
    for k in range(5):
        body.bar(V(-0.04 + 0.02 * k, -0.127, 0.385), V(-0.04 + 0.02 * k, -0.127, 0.392), 0.002, INK, sides=3, j=0.0)
    body.bar(V(0.012, -0.128, 0.36), V(0.02, -0.128, 0.392), 0.0025, VOID, sides=3, j=0.0)
    dial = [V(-0.06, -0.126, 0.352), V(0.06, -0.126, 0.352), V(0.06, -0.126, 0.398), V(-0.06, -0.126, 0.398),
            V(-0.06, -0.126, 0.352)]
    body.loft(dial, [0.006] * len(dial), BRASS, sides=4, cap0=False, cap1=False, j=0.0)
    # back: vent slots with the valves glowing through
    body.box(V(0, 0.116, 0.3), (0.34, 0.006, 0.22), VOID, j=0.0)
    for k in range(4):
        body.ico(V(-0.11 + 0.075 * k, 0.124, 0.3 + 0.03 * (k % 2)), (0.022, 0.006, 0.045), VALVE, sub=1, j=0.0)
    for k in range(9):
        z = 0.205 + 0.024 * k
        body.bar(V(-0.17, 0.132, z), V(0.17, 0.132, z), 0.006, WOOD2, sides=4, j=0.0)
    cord = [V(0.12, 0.12, 0.17), V(0.14, 0.18, 0.1), V(0.12, 0.23, 0.015), V(0.03, 0.28, 0.012), V(-0.04, 0.24, 0.012)]
    body.loft(cord, [0.011] * len(cord), CORD, sides=4)
    body.box(V(-0.06, 0.23, 0.02), (0.05, 0.035, 0.03), BAKE, j=0.002)

    # knob eyes (turn about the front axis)
    for s, nm in ((1, 'EyeL'), (-1, 'EyeR')):
        P = V(0.125 * s, -0.12, 0.375)
        e = Part(nm, P, body, jit=0.0015)
        e.loft([P, P + V(0, -0.025, 0), P + V(0, -0.04, 0)], [0.046, 0.044, 0.038], BAKE, sides=12)
        e.loft([P + V(0, -0.005, 0), P + V(0, -0.012, 0)], [0.05, 0.05], BRASS, sides=12, j=0.0)
        e.ico(P + V(0, -0.04, 0), (0.024, 0.008, 0.024), VOID, sub=1, j=0.0)
        e.ico(P + V(0.004 * s, -0.045, 0.004), (0.014, 0.006, 0.014), EYE, sub=1, j=0.0)
        e.bar(P + V(0, -0.042, 0.026), P + V(0, -0.042, 0.04), 0.004, BRASS, sides=3, j=0.0)   # pointer
    # bent telescopic antenna
    A0 = V(0.15, 0.07, 0.47)
    an = Part('Antenna', A0, body, jit=0.0)
    an.lathe([(0.465, 0.022), (0.49, 0.018)], CHROME, sides=6, center=(A0.x, A0.y, 0))
    an.ico(A0 + V(0, 0, 0.025), 0.02, CHROME, sub=1)
    pts = [A0 + V(0, 0, 0.03), A0 + V(0.02, 0.01, 0.16), A0 + V(0.035, 0.015, 0.25), A0 + V(0.1, 0.03, 0.3),
           A0 + V(0.16, 0.04, 0.31)]
    an.loft(pts[:3], [0.008, 0.007, 0.006], CHROME, sides=5)
    an.loft(pts[2:], [0.005, 0.0045, 0.004], CHROME, sides=5)
    for p in pts[1:3]:
        an.ico(p, 0.01, CHROME, sub=0)
    an.ico(pts[-1], 0.012, CHROME, sub=1)

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.13 * s, -0.02, 0.135)
        leg = Part(nm, Hp, body, jit=0.002)
        leg.loft([Hp, Hp + V(0.005 * s, 0, -0.06), Hp + V(0.01 * s, -0.01, -0.11)], [0.03, 0.022, 0.026], WOOD2,
                 sides=6)
        leg.lathe([(0.045, 0.026), (0.06, 0.026)], BRASS, sides=6, center=(Hp.x + 0.007 * s, Hp.y - 0.005, 0),
                  cap0=False, cap1=False, j=0.0)
        leg.ico(Hp + V(0.01 * s, -0.035, -0.12), (0.04, 0.06, 0.016), BAKE, sub=1, j=0.002)
        # a back leg too, so it stands square
        Bk = Hp + V(0, 0.15, 0)
        leg.loft([Bk, Bk + V(0.005 * s, 0, -0.06), Bk + V(0.01 * s, 0.01, -0.12)], [0.028, 0.02, 0.022], WOOD2,
                 sides=6)
        leg.ico(Bk + V(0.01 * s, 0.01, -0.125), (0.03, 0.035, 0.012), BAKE, sub=1, j=0.002)


# ============================================================================
# 香水瓶 perfume — a faceted perfume flacon on thin legs: an atomizer head with a rubber bulb
# and a tassel, a wisp of violet mist at the nozzle, two pale eyes in the glass
# ============================================================================
def m_perfume():
    GLASS = mat('PerfumeGlassViolet', '#21162e', alpha=0.72, rough=0.08)
    LIQ = mat('PerfumeLiquid', '#4a2c70', emit=0.35, rough=0.1)
    GILT = mat('GiltTarnished', '#5e4c2a', rough=0.4)
    GILT2 = mat('GiltDark', '#4a3c22', rough=0.5)
    RUBBER = mat('AtomizerRubberRose', '#45202c', rough=0.7)
    TASSEL = mat('TasselDustyRose', '#4e3038', rough=1.0)
    INK = mat('InkBlack', '#121014')
    MIST = mat('PerfumeMist', '#b89ae6', alpha=0.3, rough=0.3)
    MIST2 = mat('PerfumeMistThin', '#d4c0f4', alpha=0.18, rough=0.3)
    EYE = mat('EyePerfumeLilac', '#dcc0ff', emit=3.5)

    body = Part('Body', (0, 0, 0.22), None, jit=0.002)
    prof = [(0.2, 0.0), (0.2, 0.11, 0.07), (0.215, 0.13, 0.085), (0.38, 0.14, 0.09), (0.44, 0.11, 0.07),
            (0.475, 0.05, 0.04), (0.49, 0.032, 0.03)]
    body.lathe(prof, GLASS, sides=8, phase=pi / 8, cap1=False)
    body.lathe([(0.215, 0.0), (0.215, 0.11, 0.065), (0.34, 0.12, 0.075), (0.345, 0.0)], LIQ, sides=8, phase=pi / 8,
               j=0.0)
    for (z, rx, ry) in ((0.21, 0.125, 0.08), (0.38, 0.142, 0.092)):            # gilt bands at the facets
        body.lathe([(z - 0.007, rx + 0.003, ry + 0.003), (z + 0.007, rx + 0.003, ry + 0.003)], GILT, sides=8,
                   phase=pi / 8, cap0=False, cap1=False, j=0.0)
    body.ico(V(0, -0.088, 0.255), (0.04, 0.008, 0.024), GILT, sub=1, j=0.0)      # little label
    body.ico(V(0, -0.093, 0.255), (0.028, 0.005, 0.014), GILT2, sub=1, j=0.0)
    for s in (1, -1):                                                           # eyes floating in the scent
        body.ico(V(0.042 * s, -0.09, 0.335), (0.02, 0.008, 0.014), INK, sub=1, j=0.0)
        body.ico(V(0.042 * s, -0.096, 0.336), (0.013, 0.006, 0.009), EYE, sub=1, j=0.0)
    # atomizer head
    body.lathe([(0.485, 0.036), (0.53, 0.036), (0.54, 0.03), (0.575, 0.03), (0.6, 0.0)], GILT, sides=10)
    body.lathe([(0.495, 0.04), (0.505, 0.04)], GILT2, sides=10, cap0=False, cap1=False, j=0.0)
    N = V(-0.02, -0.03, 0.56)
    body.bar(V(0, 0, 0.56), N + V(-0.015, -0.03, 0), 0.008, GILT, sides=5)
    # rubber tube to the bulb, braided
    tube = [V(0.03, 0.0, 0.555), V(0.1, 0.01, 0.56), V(0.17, 0.02, 0.52), V(0.2, 0.03, 0.47)]
    body.loft(tube, [0.008] * 4, TASSEL, sides=4)

    bb = Part('Bulb', V(0.2, 0.03, 0.47), body, jit=0.003)
    Bc = V(0.21, 0.03, 0.39)
    bb.lathe([(0.47, 0.014), (0.45, 0.02)], GILT, sides=6, center=(0.2, 0.03, 0), cap0=True, cap1=False)
    bb.ico(Bc, (0.055, 0.055, 0.07), RUBBER, sub=2)
    for k in range(4):                                                          # a net of gilt thread over it
        a = rad(45 + 90 * k)
        bb.loft([Bc + V(0, 0, 0.068), Bc + V(math.cos(a) * 0.05, math.sin(a) * 0.05, 0.03),
                 Bc + V(math.cos(a) * 0.057, math.sin(a) * 0.057, -0.01), Bc + V(0, 0, -0.068)], [0.003] * 4, GILT,
                sides=3, j=0.0)
    T = Bc + V(0, 0, -0.07)
    bb.bar(T, T + V(0, 0, -0.04), 0.005, TASSEL, sides=4)
    bb.ico(T + V(0, 0, -0.045), 0.014, GILT, sub=1)
    for k in range(7):
        a = 2 * pi * k / 7
        b = T + V(math.cos(a) * 0.012, math.sin(a) * 0.012, -0.05)
        bb.loft([b, b + V(math.cos(a) * 0.012, math.sin(a) * 0.012, -0.07)], [0.006, 0.002], TASSEL, sides=3, j=0.0)

    mi = Part('Mist', N + V(-0.015, -0.03, 0), body, jit=0.0)
    m0 = N + V(-0.015, -0.03, 0)
    for k, (d, r) in enumerate(((V(-0.02, -0.03, 0.005), 0.018), (V(-0.05, -0.07, 0.02), 0.03),
                                (V(-0.09, -0.11, 0.045), 0.042), (V(-0.12, -0.15, 0.085), 0.05),
                                (V(-0.11, -0.17, 0.14), 0.04), (V(-0.07, -0.16, 0.17), 0.028))):
        mi.ico(m0 + d, (r, r, r * 0.8), MIST if k % 2 == 0 else MIST2, sub=1, j=0.004)

    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.06 * s, 0.0, 0.205)
        leg = Part(nm, Hp, body, jit=0.0015)
        K = V(0.13 * s, -0.01, 0.12)
        F = V(0.1 * s, -0.03, 0.012)
        leg.ico(Hp, 0.016, GILT, sub=1)
        leg.loft([Hp, K, F], [0.007, 0.006, 0.005], GILT2, sides=4)
        leg.ico(K, 0.011, GILT, sub=1, j=0.0)
        leg.loft([F + V(0, 0.015, 0), F + V(0, -0.02, -0.005), F + V(0, -0.045, -0.01)], [0.012, 0.012, 0.0], INK,
                 sides=5)
    # a third leg behind keeps it standing (a tripod, like an old vanity stool)
    Hp = V(0, 0.06, 0.205)
    leg = Part('Leg_1', Hp, body, jit=0.0015)
    leg.loft([Hp, V(0.0, 0.14, 0.11), V(0.0, 0.12, 0.012)], [0.007, 0.006, 0.005], GILT2, sides=4)
    leg.ico(V(0.0, 0.12, 0.01), (0.012, 0.016, 0.01), INK, sub=1)


# ============================================================================
# 数羊 sheep — a woolly toy sheep out of counting-sheep dreams: lumpy dusk-grey wool, a black
# felt face, stitched seams, button eyes glowing faintly, a ribbon with a tarnished bell
# ============================================================================
def m_sheep():
    WOOL = mat('SheepWoolDusk', '#6c6674', rough=1.0)
    WOOL2 = mat('SheepWoolShadow', '#4a4553', rough=1.0)
    FELT = mat('SheepFeltInk', '#1b181d', rough=0.95)
    FELT2 = mat('SheepFeltPatch', '#2c2530', rough=0.95)
    THREAD = mat('StitchThread', '#c9b79a')
    BTN = mat('SheepButtonGlow', '#d6c8ff', emit=2.4)
    BTN2 = mat('SheepButtonRim', '#3a3346', rough=0.4)
    RIBBON = mat('RibbonFadedViolet', '#4a3452', rough=0.9)
    GILT = mat('GiltTarnished', '#5e4c2a', rough=0.4)
    STUFF = mat('StuffingPale', '#b8b2a6', rough=1.0)

    C = V(0, 0.03, 0.3)
    body = Part('Body', C, None, jit=0.006)
    body.ico(C, (0.19, 0.25, 0.15), WOOL2, sub=2)
    golden = pi * (3 - math.sqrt(5))
    N = 30
    for i in range(N):
        z = 1 - 1.4 * (i + 0.5) / N
        r = math.sqrt(max(0.0, 1 - z * z))
        th = golden * i
        d = V(math.cos(th) * r, math.sin(th) * r, z)
        p = C + V(d.x * 0.17, d.y * 0.23, d.z * 0.13)
        rr = 0.07 + 0.02 * ((i * 5) % 3) / 2
        body.ico(p, (rr, rr, rr * 0.85), WOOL if i % 3 else WOOL2, sub=1, j=0.008)
    for k in range(6):                                                          # seam down the back
        y = -0.12 + 0.05 * k
        body.bar(V(-0.015, y, C.z + 0.17), V(0.015, y + 0.01, C.z + 0.17), 0.004, THREAD, sides=3, j=0.0)
    body.box(V(0.2, 0.05, C.z + 0.02), (0.02, 0.1, 0.08), FELT2, rot=(0, rad(-15), 0), j=0.004)   # patch
    for k in range(4):
        z = C.z - 0.02 + 0.027 * k
        body.bar(V(0.21, 0.0, z), V(0.21, 0.01, z + 0.008), 0.003, THREAD, sides=3, j=0.0)
        body.bar(V(0.21, 0.1, z), V(0.21, 0.09, z + 0.008), 0.003, THREAD, sides=3, j=0.0)
    body.ico(V(-0.16, 0.12, C.z - 0.06), (0.04, 0.035, 0.03), STUFF, sub=1, j=0.008)   # split seam
    # ribbon round the neck with a bell
    ring = _ring_pts(C + V(0, -0.2, 0.03), V(0, -1, 0.35), 0.11, n=10, wob=0.04, seed=2)
    body.loft(ring, [(0.018, 0.008)] * len(ring), RIBBON, sides=4, cap0=False, cap1=False)
    Bl = C + V(0, -0.29, -0.04)
    body.lathe([(Bl.z - 0.025, 0.026), (Bl.z, 0.022), (Bl.z + 0.02, 0.01), (Bl.z + 0.028, 0.0)], GILT, sides=8,
               center=(Bl.x, Bl.y, 0), cap0=False)
    body.ico(V(Bl.x, Bl.y, Bl.z - 0.028), 0.008, FELT, sub=0, j=0.0)

    H = C + V(0, -0.31, 0.09)
    hd = Part('Head', C + V(0, -0.2, 0.06), body, jit=0.004)
    hd.loft([C + V(0, -0.18, 0.02), H + V(0, 0.04, -0.02)], [0.06, 0.055], FELT, sides=6)
    hd.ico(H, (0.088, 0.105, 0.092), FELT, sub=2, rot=(rad(-20), 0, 0))
    hd.ico(H + V(0, -0.07, -0.03), (0.055, 0.05, 0.05), FELT, sub=1)
    for k in range(5):                                                          # wool tuft on the crown
        a = rad(72 * k)
        hd.ico(H + V(math.cos(a) * 0.035, 0.01 + math.sin(a) * 0.03, 0.075), 0.035, WOOL, sub=1, j=0.006)
    for s in (1, -1):
        e = H + V(0.045 * s, -0.075, 0.025)
        hd.ico(e, (0.026, 0.01, 0.026), BTN2, sub=1, j=0.0)
        hd.ico(e + V(0, -0.006, 0), (0.017, 0.007, 0.017), BTN, sub=1, j=0.0)
        hd.bar(e + V(-0.012, -0.013, -0.012), e + V(0.012, -0.013, 0.012), 0.0025, THREAD, sides=3, j=0.0)
        hd.bar(e + V(-0.012, -0.013, 0.012), e + V(0.012, -0.013, -0.012), 0.0025, THREAD, sides=3, j=0.0)
        # floppy ears
        _leaf(hd, H + V(0.065 * s, -0.02, 0.04), H + V(0.15 * s, 0.0, -0.03), V(0, 1, 0.3), 0.03, FELT2, fold=0.3)
    n0 = H + V(0, -0.123, -0.03)
    for a, b in ((n0, n0 + V(0, 0, -0.025)), (n0 + V(0, 0, -0.025), n0 + V(0.015, 0.005, -0.035)),
                 (n0 + V(0, 0, -0.025), n0 + V(-0.015, 0.005, -0.035)), (n0 + V(-0.012, 0, 0.005), n0 + V(0.012, 0, 0.005))):
        hd.bar(a, b, 0.0025, THREAD, sides=3, j=0.0)

    tl = Part('Tail', C + V(0, 0.24, 0.02), body, jit=0.004)
    tl.ico(C + V(0, 0.27, 0.03), (0.04, 0.035, 0.04), WOOL, sub=1, j=0.006)

    for nm, x, y in (('LegFL', 0.09, -0.13), ('LegFR', -0.09, -0.13), ('LegBL', 0.09, 0.15), ('LegBR', -0.09, 0.15)):
        Hp = V(x, C.y + y, 0.2)
        leg = Part(nm, Hp, body, jit=0.003)
        leg.loft([Hp, V(x * 1.05, C.y + y, 0.1), V(x * 1.08, C.y + y - 0.005, 0.03)], [0.036, 0.032, 0.03], FELT,
                 sides=7)
        leg.lathe([(0.0, 0.033), (0.035, 0.033)], FELT2, sides=7, center=(x * 1.08, C.y + y - 0.005, 0))
        leg.bar(V(x * 1.08, C.y + y - 0.04, 0.035), V(x * 1.08, C.y + y - 0.04, 0.0), 0.004, THREAD, sides=3,
                j=0.0)


# ============================================================================
# 毛绒拖鞋 slipper — a pair of fluffy bedroom slippers (worn bunny ears) tied together at the heel
# by a ribbon; the toe of each opens into a felt-toothed mouth, two small eyes above it
# ============================================================================
def _slipper(sp, x, M, flip):
    FUR, FUR2, SOLE, VOID, TOOTH, EYE, FELT = M
    S = 1.25
    P = lambda a, b, c: V(x + a * S, b * S, c * S)
    sp.ico(P(0, 0.0, 0.065), V(0.085, 0.19, 0.06) * S, FUR, sub=2)
    sp.ico(P(0, 0.08, 0.095), V(0.08, 0.1, 0.05) * S, FUR, sub=1, j=0.006)
    sp.ico(P(0, 0.01, 0.018), V(0.092, 0.2, 0.02) * S, SOLE, sub=1, j=0.002)
    # foot hole at the back with a ruff of fluff round it
    sp.ico(P(0, 0.075, 0.135), V(0.058, 0.085, 0.018) * S, VOID, sub=1, j=0.0)
    for k in range(12):
        a = 2 * pi * k / 12
        sp.ico(P(math.cos(a) * 0.065, 0.075 + math.sin(a) * 0.095, 0.13), 0.028 * S, FUR2 if k % 3 == 0 else FUR,
               sub=1, j=0.006)
    # the mouth at the toe
    sp.ico(P(0, -0.172, 0.06), V(0.06, 0.03, 0.03) * S, VOID, sub=1, j=0.0)
    for k in range(5):
        u = -0.04 + 0.02 * k
        sp.cone(P(u, -0.185, 0.085), P(u, -0.19, 0.064), 0.007 * S, TOOTH, sides=3, j=0.0)
        if k % 2 == 0:
            sp.cone(P(u + 0.01, -0.185, 0.035), P(u + 0.01, -0.19, 0.052), 0.006 * S, TOOTH, sides=3, j=0.0)
    for s in (1, -1):
        e = P(0.032 * s, -0.135, 0.108)
        sp.ico(e, V(0.016, 0.012, 0.012) * S, VOID, sub=1, j=0.0)
        sp.ico(e + V(0, -0.01, 0.003), V(0.011, 0.007, 0.008) * S, EYE, sub=1, j=0.0)
    # ears: one up and bent, one torn off and stitched on crooked
    for s in (1, -1):
        b = P(0.035 * s, -0.07, 0.11)
        if s * flip > 0:
            mid = P(0.05 * s, -0.08, 0.25)
            tip = P(0.09 * s, -0.02, 0.33)
            _leaf(sp, b, mid, V(1, 0, 0), 0.032 * S, FUR, fold=0.25)
            _leaf(sp, mid - V(0, 0, 0.01), tip, V(1, 0, 0), 0.03 * S, FUR, fold=0.25)
            _leaf(sp, b + V(0, -0.01, 0.02), mid + V(0, -0.006, 0), V(1, 0, 0), 0.016 * S, FELT, fold=0.1)
        else:
            tip = P(0.12 * s, -0.04, 0.16)
            _leaf(sp, b, tip, V(0, 0, 1), 0.03 * S, FUR2, fold=0.25)
            for k in range(3):
                q = b.lerp(tip, 0.15 + 0.1 * k)
                sp.bar(q + V(0, -0.012, 0.008), q + V(0, 0.012, 0.008), 0.0025, TOOTH, sides=3, j=0.0)


def m_slipper():
    FUR = mat('SlipperFurDustyRose', '#5a424a', rough=1.0)
    FUR2 = mat('SlipperFurDark', '#3c2a31', rough=1.0)
    SOLE = mat('InkBlack', '#121014')
    VOID = mat('FaceVoid', '#050405')
    TOOTH = mat('FeltToothPale', '#bdb2a2', rough=1.0)
    EYE = mat('EyeSlipperPink', '#ffb6d8', emit=5.0)
    FELT = mat('SlipperEarFelt', '#76585f', rough=1.0)
    RIBBON = mat('RibbonFadedViolet', '#4a3452', rough=0.9)
    M = (FUR, FUR2, SOLE, VOID, TOOTH, EYE, FELT)

    body = Part('Body', (0, 0.2, 0.0), None, jit=0.002)
    # the ribbon that ties the pair together at the heels, a limp bow in the middle
    body.loft([V(0.13, 0.2, 0.1), V(0.06, 0.24, 0.09), V(0, 0.25, 0.085), V(-0.06, 0.24, 0.09), V(-0.13, 0.2, 0.1)],
              [(0.006, 0.02)] * 5, RIBBON, sides=4)
    body.ico(V(0, 0.255, 0.085), (0.018, 0.012, 0.016), RIBBON, sub=1, j=0.0)
    for s in (1, -1):
        _leaf(body, V(0, 0.255, 0.085), V(0.05 * s, 0.27, 0.11), V(0, 0, 1), 0.02, RIBBON, fold=0.2)
        _leaf(body, V(0, 0.255, 0.085), V(0.03 * s, 0.28, 0.03), V(1, 0, 0), 0.012, RIBBON, fold=0.1)
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        x = 0.125 * s
        sp = Part(nm, V(x, 0.2, 0.0), body, jit=0.005)
        _slipper(sp, x, M, s)


# ============================================================================
# 被子里的大人 sleeper — master-bedroom boss: a huge lumpy patchwork-quilt mound on the edge of the
# bed, a long grey adult arm hanging out over the side to the floor, a nightcap tip poking out
# at the top, two dim eyes in a gap under the quilt, a slow foggy snore
# ============================================================================
def m_sleeper():
    WOOD = mat('BedWoodInk', '#1c1512', rough=0.6)
    WOOD2 = mat('BedWoodWorn', '#33251d', rough=0.7)
    TICK = mat('MattressTicking', '#3a3640', rough=0.95)
    PILLOW = mat('PillowGrey', '#6e6a74', rough=1.0)
    Q1 = mat('QuiltDusk', '#2e2838', rough=1.0)
    Q2 = mat('QuiltDark', '#211c29', rough=1.0)
    Q3 = mat('QuiltRose', '#3d2c34', rough=1.0)
    Q4 = mat('QuiltPaleViolet', '#47405a', rough=1.0)
    THREAD = mat('StitchThread', '#c9b79a')
    PJ = mat('PyjamaSlate', '#272d3c', rough=0.95)
    PJ2 = mat('PyjamaStripe', '#444a5a', rough=0.95)
    SKIN = mat('SleeperArmGrey', '#7a7278', rough=0.8)
    NAIL = mat('NailYellowed', '#a89a78', rough=0.5)
    CAP = mat('NightcapDullRed', '#4a2228', rough=1.0)
    CAP2 = mat('NightcapGrey', '#5e5862', rough=1.0)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeSleeperDim', '#e2dca8', emit=3.0)
    FOG = mat('SnoreFog', '#b0a8c8', alpha=0.28, rough=0.4)

    body = Part('Body', (0, 0, 0.2), None, jit=0.004)
    W, D = 0.42, 0.4
    body.box(V(0, 0, 0.25), (2 * W, 2 * D, 0.1), WOOD)
    body.box(V(0, -D, 0.25), (2 * W + 0.02, 0.03, 0.12), WOOD2, j=0.003)
    for sx in (1, -1):
        for sy in (1, -1):
            p = V((W - 0.04) * sx, (D - 0.04) * sy, 0)
            body.lathe([(0.0, 0.03), (0.04, 0.035), (0.08, 0.025), (0.14, 0.03), (0.2, 0.035)], WOOD, sides=6,
                       center=(p.x, p.y, 0))
    body.box(V(0, 0, 0.37), (2 * W - 0.03, 2 * D - 0.03, 0.14), TICK)
    # headboard with spindles and finials
    body.box(V(0, D - 0.02, 0.36), (2 * W + 0.04, 0.05, 0.12), WOOD)
    body.box(V(0, D - 0.02, 0.92), (2 * W + 0.04, 0.05, 0.06), WOOD)
    for k in range(7):
        x = -W + 0.06 + (2 * W - 0.12) * k / 6
        body.loft([V(x, D - 0.02, 0.42), V(x, D - 0.02, 0.66), V(x, D - 0.02, 0.89)], [0.014, 0.02, 0.014],
                  WOOD2 if k % 2 else WOOD, sides=5)
    for sx in (1, -1):
        body.loft([V((W + 0.01) * sx, D - 0.02, 0.2), V((W + 0.01) * sx, D - 0.02, 1.0)], [0.03, 0.03], WOOD, sides=6)
        body.ico(V((W + 0.01) * sx, D - 0.02, 1.04), 0.04, WOOD2, sub=1)
    body.ico(V(0.12, D - 0.14, 0.49), (0.2, 0.11, 0.07), PILLOW, sub=2, j=0.01)

    # the quilt mound (breathes): lumpy patchwork over a curled-up body
    bl = Part('Blanket', (0, 0, 0.44), body, jit=0.01)
    rng = random.Random(17)
    noise = [[rng.uniform(-0.025, 0.025) for _ in range(14)] for _ in range(8)]

    def lump(i, k, t, p):
        c = V(0, p.y, p.z)
        d = V(math.cos(t), math.sin(t), 0)
        return p + d * noise[i][k % 14]
    prof = [(0.2, W + 0.03, D - 0.01, -0.04), (0.44, W + 0.01, D - 0.02, -0.04), (0.6, W - 0.01, D - 0.03, -0.01),
            (0.76, W - 0.04, D - 0.07, 0.01), (0.9, W - 0.1, D - 0.13, 0.03), (1.0, W - 0.19, D - 0.21, 0.05),
            (1.06, W - 0.29, D - 0.29, 0.06), (1.08, 0.0, 0.0, 0.06)]
    bl.lathe(prof, Q1, sides=14, pfn=lump, cap0=False,
             fm=lambda i, k: (Q1, Q2, Q3, Q1, Q4, Q2)[(i * 3 + int(k) * 2) % 6])
    bl.ico(V(-0.12, 0.08, 0.93), (0.24, 0.22, 0.14), Q2, sub=2, j=0.012)         # the shoulder hump
    bl.ico(V(0.2, -0.12, 0.7), (0.16, 0.15, 0.1), Q1, sub=1, j=0.012)            # a knee drawn up
    bl.dent(V(0.05, -0.33, 0.8), 0.18, 0.06, V(0, 1, -0.2))
    # the gap where something looks out
    G = V(-0.1, -0.235, 0.9)
    bl.ico(G, (0.1, 0.06, 0.045), VOID, sub=1, j=0.004)
    bl.loft([G + V(-0.12, -0.03, 0.04), G + V(0, -0.06, 0.06), G + V(0.12, -0.02, 0.035)], [0.03, 0.035, 0.025], Q4,
            sides=5)
    for s in (1, -1):
        bl.ico(G + V(0.035 * s, -0.045, 0.0), (0.013, 0.008, 0.008), EYE, sub=1, j=0.0)

    # the nightcap tip poking out at the top, flopping over with a pompom
    hc = Part('Hat', V(0.02, 0.12, 1.02), bl, jit=0.004)
    pts = [V(0.02, 0.12, 1.0), V(0.04, 0.15, 1.12), V(0.1, 0.2, 1.2), V(0.18, 0.24, 1.2), V(0.23, 0.26, 1.12)]
    hc.loft(pts, [0.075, 0.06, 0.042, 0.026, 0.012], CAP, sides=8, fm=lambda i, k: CAP2 if i % 2 else CAP)
    hc.ico(pts[-1] + V(0.01, 0.0, -0.03), 0.035, CAP2, sub=1, j=0.008)
    for k in range(3):                                                          # grey hair escaping
        b = V(-0.03 + 0.03 * k, 0.07, 1.02)
        hc.loft([b, b + V(-0.01, -0.02, 0.04), b + V(-0.03 + 0.02 * k, -0.04, 0.05)], [0.005, 0.004, 0.0], CAP2,
                sides=3, j=0.0)

    # the long arm hanging out over the edge of the bed down to the floor
    S = V(0.24, -0.36, 0.56)
    ar = Part('ArmR', S, bl, jit=0.004)
    sleeve = [S, V(0.25, -0.45, 0.5), V(0.26, -0.48, 0.38)]
    ar.loft(sleeve, [0.06, 0.055, 0.05], PJ, sides=8, fm=lambda i, k: PJ2 if int(k) % 2 else PJ)
    ar.lathe([(0.34, 0.052), (0.37, 0.054)], PJ2, sides=8, center=(0.26, -0.48, 0), cap0=False, cap1=False)
    fore = [V(0.26, -0.48, 0.38), V(0.27, -0.49, 0.22), V(0.27, -0.48, 0.11)]
    ar.loft(fore, [0.036, 0.03, 0.026], SKIN, sides=7)
    Hn = V(0.27, -0.48, 0.09)
    ar.ico(Hn, (0.03, 0.022, 0.045), SKIN, sub=1)
    for k in range(4):
        x = -0.022 + 0.015 * k
        b = Hn + V(x, -0.005, -0.03)
        L = 0.075 if k in (1, 2) else 0.06
        tip = b + V(x * 0.4, -0.025, -L)
        ar.loft([b, b + V(0, -0.005, -L * 0.55), tip], [0.008, 0.007, 0.005], SKIN, sides=4)
        ar.cone(tip, tip + V(0, -0.006, -0.012), 0.005, NAIL, sides=3, j=0.0)
    ar.loft([Hn + V(-0.028, -0.01, 0.0), Hn + V(-0.04, -0.03, -0.03), Hn + V(-0.04, -0.04, -0.055)],
            [0.009, 0.008, 0.005], SKIN, sides=4)                               # thumb

    # snore: a slow puff of fog out of the gap
    br = Part('Breath', G + V(0, -0.06, 0), bl, jit=0.0)
    for k, (d, r) in enumerate(((V(0, -0.03, 0.0), 0.03), (V(-0.03, -0.08, 0.03), 0.045), (V(-0.06, -0.13, 0.07), 0.06))):
        br.ico(G + V(0, -0.06, 0) + d, (r, r, r * 0.8), FOG, sub=1, j=0.005)


# ============================================================================
# 镜子里的妈妈 mirror / mirror2 — master-bedroom twin bosses: a tall cheval vanity mirror in an
# ornate frame, walking on its two stands; inside the glass a pale faceless woman.
#   mirror  : tarnished gilt frame, she faces out, her left hand pressed to the glass
#   mirror2 : blackened frame, mirrored: she has turned away (all hair), right hand on the glass
# ============================================================================
def _mirror(twin):
    s = -1 if twin else 1
    if twin:
        FRAME = mat('MirrorFrameBlackened', '#2f2a2c', rough=0.45)
        FRAME2 = mat('MirrorFrameBlackDeep', '#1a1718', rough=0.5)
        GLASS = mat('MirrorGlassDeep', '#121722', rough=0.04)
        SIL = mat('MirrorMotherPaleCold', '#8e889e', emit=0.22)
        GEM = mat('MirrorGemRose', '#ff6a9a', emit=4.5)
    else:
        FRAME = mat('MirrorFrameGilt', '#5a4a2a', rough=0.4)
        FRAME2 = mat('MirrorFrameGiltDark', '#3a301c', rough=0.5)
        GLASS = mat('MirrorGlass', '#1c2431', rough=0.04)
        SIL = mat('MirrorMotherPale', '#9a92a8', emit=0.25)
        GEM = mat('MirrorGemViolet', '#c08aff', emit=4.5)
    SIL2 = mat('MirrorMotherHair', '#4e485e', emit=0.1)
    WOOD = mat('MirrorBackInk', '#151216', rough=0.7)
    FOG = mat('GlassFog', '#b4aed0', alpha=0.18, rough=0.3)

    G = V(0, 0, 0.88)
    RX, RZ = 0.27, 0.42
    body = Part('Body', G, None, jit=0.002)
    # glass + backboard
    body.rings([_oval(G + V(0, -0.012, 0), RX, RZ, n=24)], GLASS, cap1=True, j=0.0)
    body.rings([_oval(G + V(0, -0.012, 0), RX + 0.02, RZ + 0.02, n=24), _oval(G + V(0, 0.035, 0), RX + 0.02, RZ + 0.02,
                                                                               n=24)], WOOD, cap1=True, j=0.0)
    body.box(G + V(0, 0.04, 0), (0.04, 0.012, 2 * RZ - 0.1), WOOD, j=0.0)          # back brace
    body.box(G + V(0, 0.04, 0), (2 * RX - 0.08, 0.012, 0.04), WOOD, j=0.0)
    # the frame: a fat moulding, a bead inside, ornaments round it
    body.torus(G + V(0, -0.015, 0), 0.3, 0.032, FRAME, axis='Y', segs=28, sides=5, sa=(RX + 0.02) / 0.3,
               sb=(RZ + 0.02) / 0.3)
    body.torus(G + V(0, -0.03, 0), 0.3, 0.008, FRAME2, axis='Y', segs=28, sides=3, sa=(RX + 0.002) / 0.3,
               sb=(RZ + 0.002) / 0.3)
    for k in range(8):                                                          # small rosettes round the oval
        a = 2 * pi * (k + 0.5) / 8
        p = G + V(math.cos(a) * (RX + 0.03), -0.045, math.sin(a) * (RZ + 0.03))
        body.ico(p, (0.022, 0.012, 0.022), FRAME2 if k % 2 else FRAME, sub=1, j=0.0)
    # crest: scrolls and a fan of leaves round a gem
    T = G + V(0, -0.02, RZ + 0.04)
    for sd in (1, -1):
        body.torus(T + V(0.06 * sd, 0, 0.02), 0.035, 0.009, FRAME, axis='Y', segs=10, sides=4)
        body.loft([T + V(0.03 * sd, 0, -0.01), T + V(0.11 * sd, 0, -0.03), T + V(0.17 * sd, 0, -0.08)],
                  [0.014, 0.011, 0.0], FRAME, sides=4)
    for k in range(5):
        a = rad(50 + 20 * k)
        _leaf(body, T + V(0, 0, 0.02), T + V(math.cos(a) * 0.11, -0.005, 0.02 + math.sin(a) * 0.11), V(0, 1, 0), 0.022,
              FRAME if k % 2 == 0 else FRAME2, fold=0.25)
    body.ico(T + V(0, -0.018, 0.03), (0.026, 0.014, 0.032), FRAME2, sub=1, j=0.0)
    body.ico(T + V(0, -0.028, 0.03), (0.017, 0.01, 0.022), GEM, sub=1, j=0.0)
    Bm = G + V(0, -0.02, -RZ - 0.04)
    for k in range(3):
        a = rad(-120 + 30 * k)
        _leaf(body, Bm, Bm + V(math.cos(a) * 0.08, -0.005, math.sin(a) * 0.06), V(0, 1, 0), 0.018, FRAME, fold=0.25)
    for sd in (1, -1):                                                          # swivel pins
        body.bar(G + V((RX + 0.04) * sd, 0, 0), G + V((RX + 0.1) * sd, 0, 0), 0.016, FRAME2, sides=6)
        body.ico(G + V((RX + 0.05) * sd, 0, 0), 0.026, FRAME, sub=1, j=0.0)
    # a breath of fog on the glass, low on the side away from the hand
    body.ico(G + V(-0.12 * s, -0.016, -0.25), (0.1, 0.006, 0.06), FOG, sub=1, j=0.0)

    # stands = legs (the mirror walks on them)
    for sd, nm in ((1, 'LegL'), (-1, 'LegR')):
        X = (RX + 0.12) * sd
        Pp = V(X, 0, G.z)
        leg = Part(nm, Pp, body, jit=0.002)
        leg.loft([Pp + V(0, 0, 0.22), Pp + V(0, 0, 0.05), Pp + V(0, 0, -0.3), Pp + V(0, 0, -0.62), V(X, 0, 0.14)],
                 [0.016, 0.024, 0.02, 0.026, 0.03], WOOD, sides=6)
        for z in (G.z + 0.05, G.z - 0.3, 0.2):
            leg.lathe([(z - 0.012, 0.03), (z + 0.012, 0.03)], FRAME2, sides=6, center=(X, 0, 0), cap0=False,
                      cap1=False, j=0.0)
        leg.lathe([(G.z + 0.22, 0.02), (G.z + 0.25, 0.028), (G.z + 0.29, 0.0)], FRAME, sides=6, center=(X, 0, 0))
        for fy in (1, -1):                                                      # cabriole feet front and back
            leg.loft([V(X, 0, 0.16), V(X, 0.08 * fy, 0.12), V(X, 0.17 * fy, 0.05), V(X, 0.2 * fy, 0.012)],
                     [0.026, 0.022, 0.018, 0.016], WOOD, sides=5)
            leg.ico(V(X, 0.205 * fy, 0.014), (0.022, 0.03, 0.014), FRAME, sub=1, j=0.0)

    # the woman inside the glass (sways)
    gh = Part('Ghost', V(0, -0.02, G.z - RZ + 0.1), body, jit=0.0015)
    yb = -0.016
    T0 = G.z - RZ + 0.1

    def flat(i, k, t, p):
        return V(p.x, yb - 0.004 * math.sin(t) ** 2, p.z)
    gh.lathe([(T0, 0.14, 0.004), (T0 + 0.12, 0.115, 0.004), (T0 + 0.21, 0.14, 0.004), (T0 + 0.25, 0.11, 0.004),
              (T0 + 0.28, 0.035, 0.004), (T0 + 0.31, 0.03, 0.004)], SIL, sides=12, pfn=flat)
    Hc = V(0.02 * s, yb - 0.003, T0 + 0.39)
    tilt = (0, rad(12) * s, 0)
    if not twin:
        hb = Hc + V(0, 0.005, 0)                                                # hair sits behind the face
        gh.ico(hb + V(0, 0, 0.015), (0.088, 0.003, 0.105), SIL2, sub=2, rot=tilt, j=0.0)
        for sd in (1, -1):                                                      # hair falling past the shoulders
            gh.loft([hb + V(0.06 * sd, 0, 0.0), hb + V(0.08 * sd, 0, -0.08), hb + V(0.085 * sd, 0, -0.16),
                     hb + V(0.09 * sd + 0.02, 0, -0.22 + 0.05 * (sd + 1))], [(0.03, 0.003), (0.032, 0.003),
                                                                            (0.026, 0.003), 0.0], SIL2, sides=4)
        gh.ico(Hc, (0.06, 0.004, 0.082), SIL, sub=2, rot=tilt, j=0.0)
    else:
        gh.ico(Hc, (0.072, 0.004, 0.095), SIL2, sub=2, rot=tilt, j=0.0)           # the back of her head
        gh.lathe([(T0 + 0.14, 0.02, 0.004), (T0 + 0.18, 0.09, 0.004), (T0 + 0.3, 0.08, 0.004), (T0 + 0.36, 0.06, 0.004)],
                 SIL2, sides=10, pfn=lambda i, k, t, p: V(p.x + 0.02 * s, yb - 0.005, p.z))
        gh.ico(Hc + V(0, -0.002, 0.06), (0.03, 0.004, 0.025), SIL2, sub=1, j=0.0)  # a bun
    # one arm raised, the hand flat on the glass
    Sh = V(0.12 * s, yb - 0.002, T0 + 0.21)
    Hd = V(0.19 * s, yb - 0.004, T0 + 0.42)
    gh.loft([Sh, Sh.lerp(Hd, 0.5) + V(0.04 * s, 0, -0.03), Hd], [(0.022, 0.003), (0.02, 0.003), (0.018, 0.003)], SIL,
            sides=4)
    gh.ico(Hd + V(0, -0.001, 0.02), (0.03, 0.003, 0.035), SIL, sub=1, j=0.0)
    for k in range(4):
        a = rad(72 + 12 * k) if s > 0 else rad(108 - 12 * k)
        b = Hd + V(0, -0.002, 0.04)
        gh.loft([b, b + V(math.cos(a) * 0.04, 0, math.sin(a) * 0.04)], [(0.007, 0.002), (0.005, 0.002)], SIL, sides=4)


def m_mirror():
    _mirror(False)


def m_mirror2():
    _mirror(True)


# ============================================================================
# 衣帽架 hatstand — master-bedroom boss: a tall coat stand wearing a long overcoat and a hat;
# an empty collar where a head should be (two pale eyes in the dark inside), empty sleeves
# hanging, a single glove in the pocket, fog curling round its feet
# ============================================================================
def m_hatstand():
    WOOD = mat('StandWoodInk', '#1d1512', rough=0.6)
    WOOD2 = mat('StandWoodWorn', '#3a2a20', rough=0.65)
    BRASS = mat('HookBrassDull', '#6a5630', rough=0.4)
    COAT = mat('OvercoatInk', '#1d1c25', rough=0.95)
    COAT2 = mat('OvercoatDark', '#121118', rough=0.95)
    LINING = mat('CoatLiningPlum', '#3e2438', rough=0.8)
    HAT = mat('HatFeltInk', '#151319', rough=0.9)
    BAND = mat('HatBandDullPlum', '#40293c', rough=0.8)
    GLOVE = mat('GloveGreyKid', '#4c4650', rough=0.8)
    VOID = mat('FaceVoid', '#050405')
    EYE = mat('EyeCollarPale', '#d8c8ff', emit=6.0)
    FOG = mat('FloorFog', '#a8a0be', alpha=0.13, rough=0.5)
    FOG2 = mat('FloorFogThin', '#c8c0dc', alpha=0.08, rough=0.5)

    body = Part('Body', (0, 0, 0.3), None, jit=0.003)
    for k in range(3):                                                          # three curved feet
        a = rad(90 + 120 * k + 30)
        d = V(math.cos(a), math.sin(a), 0)
        body.loft([V(0, 0, 0.3), d * 0.1 + V(0, 0, 0.2), d * 0.22 + V(0, 0, 0.07), d * 0.3 + V(0, 0, 0.02)],
                  [0.03, 0.026, 0.022, 0.02], WOOD, sides=5)
        body.ico(d * 0.31 + V(0, 0, 0.018), (0.025, 0.025, 0.018), BRASS, sub=1, j=0.0)
    body.loft([V(0, 0, 0.12), V(0, 0, 0.8), V(0, 0, 1.47)], [0.03, 0.026, 0.024], WOOD, sides=7)
    for z in (0.3, 0.33, 1.05):
        body.lathe([(z - 0.012, 0.038), (z + 0.012, 0.038)], WOOD2, sides=7, cap0=False, cap1=False, j=0.0)
    body.ico(V(0, 0, 1.49), 0.04, WOOD2, sub=1)
    for k in range(4):                                                          # hooks under the hat
        a = rad(45 + 90 * k)
        d = V(math.cos(a), math.sin(a), 0)
        body.loft([V(0, 0, 1.4), d * 0.07 + V(0, 0, 1.43), d * 0.1 + V(0, 0, 1.47)], [0.009, 0.008, 0.007], BRASS,
                  sides=4)
        body.ico(d * 0.1 + V(0, 0, 1.475), 0.011, BRASS, sub=0)

    # the hat sits on the top of the pole, over nothing
    hh = Part('Hat', V(0, 0, 1.46), body, jit=0.003)
    tiltp = _rotp((0, 0, 1.47), (rad(-8), rad(6), 0))
    hh.lathe([(1.455, 0.19, 0.17), (1.47, 0.18, 0.16), (1.475, 0.1, 0.09), (1.6, 0.092, 0.08), (1.615, 0.06, 0.05),
              (1.618, 0.0)], HAT, sides=12, pfn=tiltp)
    hh.lathe([(1.47, 0.103, 0.093), (1.5, 0.1, 0.09)], BAND, sides=12, pfn=tiltp, cap0=False, cap1=False, j=0.0)
    hh.dent(V(0, -0.02, 1.63), 0.06, 0.025, V(0, 0, -1))                           # crown pinch

    # the coat (sways), hanging from the shoulders
    ct = Part('Coat', V(0, 0, 1.3), body, jit=0.006)

    def hem(i, k, t, p):
        if i == 0:
            return p + V(0, 0, [0.0, 0.04, -0.01, 0.03, 0.0, 0.05, 0.01, -0.02, 0.03, 0.0, 0.02, -0.015, 0.04,
                                0.0][k % 14])
        return p
    prof = [(0.32, 0.25, 0.21, 0.0), (0.55, 0.22, 0.18, 0.0), (0.8, 0.19, 0.155, 0.0), (1.0, 0.18, 0.145, 0.0),
            (1.18, 0.205, 0.15, 0.0), (1.26, 0.2, 0.13, 0.0), (1.3, 0.12, 0.09, 0.0)]
    ct.lathe(prof, COAT, sides=14, pfn=hem, cap0=False, cap1=False,
             fm=lambda i, k: COAT2 if (i == 0 and int(k) % 4 == 1) else COAT)
    ct.lathe([(0.33, 0.24, 0.2), (0.4, 0.23, 0.19)], LINING, sides=14, cap0=False, cap1=False, j=0.004)   # lining
    for z0, z1 in ((0.33, 1.15),):                                              # the front edge, overlapped
        ct.loft([V(0.02, -0.21, z0), V(0.02, -0.18, 0.6), V(0.02, -0.15, 0.9), V(0.03, -0.155, z1)],
                [0.008, 0.008, 0.008, 0.008], COAT2, sides=4, j=0.0)
    for z in (0.62, 0.78, 0.94):
        ct.ico(V(-0.03, -0.15 - (0.94 - z) * 0.1, z), (0.014, 0.008, 0.014), BRASS, sub=1, j=0.0)
    for sd in (1, -1):                                                          # lapels and pocket flaps
        _leaf(ct, V(0.02 * sd, -0.145, 0.95), V(0.11 * sd, -0.14, 1.24), V(0, -1, 0), 0.04, COAT2, fold=0.3)
        ct.box(V(0.13 * sd, -0.13, 0.66), (0.09, 0.03, 0.025), COAT2, rot=(rad(-10), 0, rad(18 * sd)), j=0.002)
    # turned-up collar round an empty dark neck, two pale points inside
    vcut = lambda i, k, t, p: p - V(0, 0, (0.07 if i == 2 else 0.035 * i) * max(0.0, -math.sin(t)) ** 2)
    ct.lathe([(1.27, 0.11, 0.085), (1.33, 0.12, 0.095), (1.4, 0.135, 0.11)], COAT2, sides=12, pfn=vcut, cap0=False,
             cap1=False, j=0.004)
    ct.lathe([(1.28, 0.105, 0.08), (1.285, 0.0)], VOID, sides=12, j=0.0)
    ct.ico(V(0, 0, 1.32), (0.1, 0.075, 0.05), VOID, sub=1, j=0.0)
    for sd in (1, -1):
        ct.ico(V(0.03 * sd, -0.072, 1.345), (0.013, 0.006, 0.009), EYE, sub=1, j=0.0)
    # half-belt at the back
    ct.box(V(0, 0.155, 0.9), (0.2, 0.02, 0.04), COAT2, j=0.002)
    for sd in (1, -1):
        ct.ico(V(0.09 * sd, 0.168, 0.9), 0.012, BRASS, sub=1, j=0.0)
    # a single glove hanging out of the right pocket
    gp = V(-0.13, -0.15, 0.66)
    ct.loft([gp, gp + V(-0.01, -0.02, -0.06), gp + V(-0.01, -0.025, -0.11)], [(0.03, 0.012), (0.032, 0.012),
                                                                              (0.03, 0.012)], GLOVE, sides=5)
    for k in range(4):
        b = gp + V(-0.025 + 0.015 * k, -0.025, -0.11)
        ct.loft([b, b + V(0, -0.005, -0.045 - 0.008 * (k % 2))], [0.006, 0.005], GLOVE, sides=4, j=0.0)

    for sd, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.2 * sd, 0.0, 1.2)
        arm = Part(nm, S, ct, jit=0.005)
        E = V(0.24 * sd, 0.01, 0.95)
        W = V(0.25 * sd, -0.04, 0.72)
        arm.loft([S, E, W], [0.068, 0.062, 0.058], COAT, sides=8)
        arm.lathe([(W.z - 0.005, 0.062), (W.z + 0.04, 0.064)], COAT2, sides=8, center=(W.x, W.y, 0), cap0=False,
                  cap1=False, j=0.0)
        arm.lathe([(W.z, 0.05), (W.z + 0.002, 0.0)], VOID, sides=8, center=(W.x, W.y, 0), j=0.0)   # empty cuff
        for k in range(2):
            arm.ico(V(W.x + 0.02 * sd, W.y - 0.06, W.z + 0.02 + 0.02 * k), 0.008, BRASS, sub=0, j=0.0)

    # fog curling round the feet
    fg = Part('Fog', V(0, 0, 0.02), body, jit=0.0)
    rng = random.Random(29)
    for k in range(11):
        a = 2 * pi * k / 11 + rng.uniform(-0.2, 0.2)
        r = rng.uniform(0.16, 0.36)
        p = V(math.cos(a) * r, math.sin(a) * r, 0.04 + rng.uniform(0, 0.04))
        rr = rng.uniform(0.1, 0.15)
        fg.ico(p, (rr * 1.4, rr, rr * 0.3), FOG if k % 2 else FOG2, sub=2, j=0.006)
    for k in range(6):                                                          # one wisp curling up the coat
        a = rad(-60 + 50 * k)
        fg.ico(V(math.cos(a) * 0.25, math.sin(a) * 0.22, 0.12 + 0.06 * k), (0.06 - 0.006 * k, 0.05 - 0.005 * k, 0.03),
               FOG2, sub=1, j=0.006)


FOES.update({'fan': m_fan, 'lights': m_lights, 'radio': m_radio, 'perfume': m_perfume, 'sheep': m_sheep,
             'slipper': m_slipper, 'sleeper': m_sleeper, 'mirror': m_mirror, 'mirror2': m_mirror2,
             'hatstand': m_hatstand})
FOE_PARTS.update({
    'fan': ['Body', 'Head', 'Blades', 'Tail'],
    'lights': ['Body', 'Glow', 'Glow2', 'Head', 'LegL', 'LegR', 'ArmL', 'ArmR'],
    'radio': ['Body', 'EyeL', 'EyeR', 'Antenna', 'LegL', 'LegR'],
    'perfume': ['Body', 'Bulb', 'Mist', 'LegL', 'LegR', 'Leg_1'],
    'sheep': ['Body', 'Head', 'Tail', 'LegFL', 'LegFR', 'LegBL', 'LegBR'],
    'slipper': ['Body', 'LegL', 'LegR'],
    'sleeper': ['Body', 'Blanket', 'Hat', 'ArmR', 'Breath'],
    'mirror': ['Body', 'Ghost', 'LegL', 'LegR'],
    'mirror2': ['Body', 'Ghost', 'LegL', 'LegR'],
    'hatstand': ['Body', 'Hat', 'Coat', 'ArmL', 'ArmR', 'Fog'],
})


MODELS.update(FOES)
REQUIRED.update(FOE_PARTS)


# ============================================================================
# Street (门外的路, electric + fog) — the night road outside the child's home: sodium lamps,
# traffic lights, a stray dog, the car that drove away. Lamp heads, headlights and signal lenses are
# the bright parts; bodies stay ink-dark with a cold rim, like paper cut out against the fog.
# ============================================================================
from mathutils import Matrix


def _rot_part(part, axis, ang, center):
    """Rotate every vertex authored so far in `part` about an axis through center."""
    part.xf(list(part.bm.verts), Matrix.Rotation(ang, 3, Vector(axis)), center)


def _sparks(part, c, m, n=5, L=0.06, seed=0):
    """A little burst of zigzag electric sparks round c."""
    rng = random.Random(seed)
    c = Vector(c)
    for i in range(n):
        a = rng.uniform(0, 2 * pi)
        z = rng.uniform(-0.6, 0.8)
        d = V(math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)
        u, v = _basis(d)
        p0 = c + d * 0.015
        p1 = p0 + d * L * 0.45 + u * L * 0.25
        p2 = p1 + d * L * 0.3 - u * L * 0.3
        p3 = p2 + d * L * 0.35 + u * L * 0.15
        part.loft([p0, p1, p2, p3], [0.004, 0.004, 0.003, 0.0], m, sides=3, j=0.0)


# ============================================================================
# 野狗 stray — a thin black stray dog: ribs showing, hackles up, tail tucked, one torn ear,
# green eyes, a frayed rope collar (Body, Head, Tail, LegFL, LegFR, LegBL, LegBR)
# ============================================================================
def m_stray():
    FUR = mat('DogInk', '#141216', rough=0.85)
    FUR2 = mat('DogInkGrey', '#2a2730', rough=0.85)
    RIB = mat('DogRibShadow', '#3a3640', rough=0.9)
    ROPE = mat('DogRopeFrayed', '#6e6250', rough=1.0)
    PALE = mat('DogFangPale', '#c9c2b0', rough=0.5)
    MOUTH = mat('DogMouthDark', '#3a141a', rough=0.6)
    NOSE = mat('FaceVoid', '#050405')
    EYE = mat('EyeDogGreen', '#52ff24', emit=5.0)

    body = Part('Body', (0, 0, 0.4), None, jit=0.006)
    spine = [V(0, -0.2, 0.43), V(0, -0.1, 0.45), V(0, 0.02, 0.43), V(0, 0.13, 0.43), V(0, 0.22, 0.42)]
    body.loft(spine, [(0.07, 0.08), (0.075, 0.085), 0.058, 0.06, 0.065], FUR, sides=7)
    body.ico(V(0, -0.15, 0.39), (0.072, 0.1, 0.1), FUR, sub=1, j=0.008)              # deep thin ribcage
    body.ico(V(0, 0.18, 0.41), (0.07, 0.08, 0.075), FUR, sub=1, j=0.008)             # bony haunches
    for s in (1, -1):                                                            # ribs showing through
        for k in range(4):
            y = -0.2 + 0.04 * k
            body.loft([V(0.05 * s, y, 0.46), V(0.074 * s, y + 0.01, 0.4), V(0.06 * s, y + 0.02, 0.33)],
                      [0.007, 0.008, 0.006], RIB, sides=3, j=0.0)
        body.ico(V(0.06 * s, 0.2, 0.45), 0.018, FUR2, sub=0, j=0.0)                  # hip bones
    for i in range(9):                                                           # hackles up along the back
        p, tg = poly_at(spine, 0.05 + 0.1 * i)
        L = 0.05 * (1.0 - abs(i - 2) / 9.0)
        for sd in (-1, 1) if i % 2 else (0,):
            b = p + V(0.02 * sd, 0, 0.05)
            body.cone(b, b + V(0.02 * sd, 0.025, L), 0.016, FUR2 if (i + sd) % 2 else FUR, sides=3, j=0.003)
    for k in range(5):                                                           # ragged belly fur
        b = V(0.03 * (k % 2 * 2 - 1), -0.12 + 0.05 * k, 0.31)
        body.cone(b, b + V(0.0, 0.02, -0.04), 0.012, FUR, sides=3, j=0.002)
    # a frayed rope collar, its torn end hanging
    ring = _ring_pts(V(0, -0.25, 0.47), V(0, -0.6, 0.8), 0.055, n=8, wob=0.05, seed=3)
    body.loft(ring, [0.011] * len(ring), ROPE, sides=4, cap0=False, cap1=False)
    body.loft([V(0.03, -0.3, 0.43), V(0.04, -0.31, 0.38), V(0.035, -0.3, 0.33)], [0.009, 0.008, 0.004], ROPE,
              sides=3, j=0.0)

    H = V(0, -0.36, 0.53)
    hd = Part('Head', V(0, -0.24, 0.47), body, jit=0.004)
    hd.loft([V(0, -0.2, 0.44), V(0, -0.28, 0.5), H + V(0, 0.03, -0.01)], [0.055, 0.05, 0.05], FUR, sides=6, cap0=False)
    hd.ico(H, (0.06, 0.07, 0.06), FUR, sub=1)
    hd.loft([H + V(0, -0.04, -0.01), H + V(0, -0.1, -0.025), H + V(0, -0.135, -0.03)], [(0.035, 0.032), 0.026, 0.02],
            FUR2, sides=6)                                                       # long thin muzzle
    hd.ico(H + V(0, -0.14, -0.022), (0.016, 0.012, 0.012), NOSE, sub=0, j=0.0)
    hd.ico(H + V(0, -0.1, -0.055), (0.022, 0.04, 0.01), MOUTH, sub=0, j=0.0)         # mouth hanging open
    hd.loft([H + V(0, -0.04, -0.045), H + V(0, -0.12, -0.06)], [0.02, 0.012], FUR2, sides=4)  # lower jaw
    for s in (1, -1):
        hd.cone(H + V(0.014 * s, -0.115, -0.045), H + V(0.015 * s, -0.118, -0.063), 0.005, PALE, sides=3, j=0.0)
        e = H + V(0.032 * s, -0.05, 0.018)
        hd.ico(e, (0.018, 0.012, 0.012), NOSE, sub=1, j=0.0)
        hd.ico(e + V(0.002 * s, -0.006, 0.001), (0.013, 0.008, 0.009), EYE, sub=1, j=0.0)
        hd.ico(H + V(0.03 * s, -0.04, 0.04), (0.03, 0.02, 0.01), FUR, sub=0, j=0.0)     # heavy brow
    # ears: left up and pointed, right torn and flopped
    hd.loft([H + V(0.035, 0.01, 0.04), H + V(0.05, 0.03, 0.1), H + V(0.055, 0.04, 0.14)], [0.03, 0.018, 0.0], FUR,
            sides=3)
    hd.loft([H + V(-0.035, 0.01, 0.04), H + V(-0.07, 0.03, 0.06), H + V(-0.09, 0.03, 0.03)], [0.028, 0.018, 0.006],
            FUR, sides=3)
    hd.cone(H + V(-0.08, 0.03, 0.045), H + V(-0.1, 0.05, 0.05), 0.006, FUR2, sides=3, j=0.0)

    tl = Part('Tail', V(0, 0.24, 0.43), body, jit=0.004)
    tpts = [V(0, 0.24, 0.43), V(0, 0.31, 0.4), V(0.01, 0.36, 0.33), V(0.015, 0.38, 0.25), V(0.01, 0.37, 0.19)]
    tl.loft(tpts, [0.022, 0.02, 0.016, 0.012, 0.0], FUR, sides=5)
    for t in (0.35, 0.6, 0.8):                                                    # matted tufts
        p, tg = poly_at(tpts, t)
        tl.cone(p, p + V(0.025, 0.02, -0.01), 0.01, FUR2, sides=3, j=0.002)

    legs = (('LegFL', V(0.045, -0.16, 0.36), [V(0.05, -0.15, 0.22), V(0.05, -0.17, 0.06), V(0.05, -0.19, 0.02)]),
            ('LegFR', V(-0.045, -0.16, 0.36), [V(-0.05, -0.15, 0.22), V(-0.05, -0.17, 0.06), V(-0.05, -0.19, 0.02)]),
            ('LegBL', V(0.05, 0.18, 0.38), [V(0.055, 0.12, 0.25), V(0.055, 0.23, 0.12), V(0.055, 0.21, 0.02)]),
            ('LegBR', V(-0.05, 0.18, 0.38), [V(-0.055, 0.12, 0.25), V(-0.055, 0.23, 0.12), V(-0.055, 0.21, 0.02)]))
    for nm, hip, rest in legs:
        lg = Part(nm, hip, body, jit=0.003)
        back = 'B' in nm
        lg.loft([hip] + rest, [0.04 if back else 0.032, 0.022, 0.016, 0.016], FUR, sides=5)
        if back:
            lg.ico(rest[0], (0.022, 0.03, 0.026), FUR, sub=0, j=0.0)
        p = rest[-1]
        lg.ico(p + V(0, -0.02, -0.002), (0.022, 0.032, 0.016), FUR2, sub=1, j=0.002)


# ============================================================================
# 歪脖子路灯 lamppost — a crooked old street lamp: fluted cast-iron foot, a bent pole, the neck
# kinked over so the lamp hangs forward like a head; a buzzing sodium bulb under the shade, a small
# sleepy face on the shade, a snapped cable spitting sparks
# (Body, Head, LanternCore = the bulb, Spark = the sparks)
# ============================================================================
def m_lamppost():
    IRON = mat('LampIronInk', '#1c1d22', rough=0.6)
    IRON2 = mat('LampIronRust', '#33292a', rough=0.75)
    GREEN = mat('LampPaintGreen', '#2b3a33', rough=0.7)
    PAPER = mat('PosterPale', '#a8a295', rough=1.0)
    PAPER2 = mat('PosterPaleTorn', '#7e7868', rough=1.0)
    GLASS = mat('LampGlassLit', '#d9a24e', emit=1.3, rough=0.3)
    BULB = mat('LampBulbSodium', '#ffc45a', emit=7.0)
    HALO = mat('LampGlowWarm', '#ffb040', emit=2.2)
    EYE = mat('EyeLampPale', '#fff2c8', emit=5.0)
    VOID = mat('FaceVoid', '#050405')
    SPARK = mat('SparkBlueWhite', '#c8ecff', emit=9.0)
    CABLE = mat('CableInk', '#0e0e10', rough=0.6)

    body = Part('Body', (0, 0, 0.0), None, jit=0.004)
    body.lathe([(0.0, 0.14), (0.05, 0.135), (0.07, 0.11), (0.16, 0.085), (0.2, 0.07), (0.23, 0.05)], IRON, sides=8,
               cap1=False, fm=lambda i, k: GREEN if (k % 2 and i in (2, 3)) else IRON)          # fluted foot
    body.box(V(0, -0.085, 0.12), (0.06, 0.012, 0.07), IRON2, j=0.002)                 # inspection hatch
    body.ico(V(0.02, -0.092, 0.12), 0.007, IRON, sub=0, j=0.0)
    pole = [V(0, 0, 0.22), V(0.01, 0.01, 0.55), V(0.035, 0.02, 0.85), V(0.05, 0.02, 1.08)]
    body.loft(pole, [0.042, 0.036, 0.032, 0.03], IRON, sides=6, fm=lambda i, k: GREEN if k % 3 == 0 else IRON)
    body.lathe([(0.5, 0.045), (0.53, 0.045)], IRON2, sides=6, center=(0.012, 0.01, 0), cap0=False, cap1=False)   # collar
    # torn posters and tape wrapped round the pole
    for (z, h, a, m) in ((0.42, 0.12, 0.0, PAPER), (0.66, 0.09, 1.9, PAPER2), (0.33, 0.06, 3.6, PAPER)):
        c = V(0.008, 0.012, z)
        pts = []
        for kk in range(4):
            t = a + kk * 0.55
            pts.append(c + V(math.cos(t) * 0.043, math.sin(t) * 0.043, 0))
        body.rings([[p + V(0, 0, h * 0.5) for p in pts], [p + V(0, 0, -h * 0.5 + 0.01 * kk) for kk, p in enumerate(pts)]],
                   m, closed=False, j=0.002)
    body.loft([V(-0.035, 0.0, 0.38), V(-0.05, -0.01, 0.34), V(-0.045, -0.02, 0.3)], [(0.02, 0.002)] * 3, PAPER2,
              sides=4, j=0.0)                                                    # a flap peeling off

    # the kinked neck and the lamp: Head nods from the kink
    hd = Part('Head', V(0.05, 0.02, 1.08), body, jit=0.003)
    neck = [V(0.05, 0.02, 1.06), V(0.055, 0.0, 1.22), V(0.03, -0.08, 1.34), V(-0.01, -0.19, 1.37), V(-0.02, -0.28, 1.31)]
    hd.loft(neck, [0.03, 0.027, 0.025, 0.024, 0.022], IRON, sides=6)
    hd.ico(V(0.055, 0.0, 1.22), 0.04, IRON2, sub=1, j=0.004)                         # the cracked knuckle
    for k in range(3):                                                           # curly iron bracket under the bend
        a = 0.6 + k * 0.6
        hd.loft([V(0.05, -0.01, 1.15), V(0.04, -0.1 + 0.02 * k, 1.2 + 0.02 * k),
                 V(0.02, -0.14 + 0.03 * k, 1.27 - 0.01 * k), V(0.01, -0.11 + 0.03 * k, 1.29)],
                [0.008, 0.008, 0.007, 0.004], IRON, sides=4, j=0.0)
    L = V(-0.02, -0.32, 1.2)
    tilt = lambda i, k, t, p: L + Matrix.Rotation(rad(-14), 3, V(1, 0, 0)) @ (p - L)
    hd.lathe([(L.z + 0.115, 0.0), (L.z + 0.105, 0.03), (L.z + 0.08, 0.06), (L.z + 0.03, 0.12), (L.z + 0.0, 0.15),
              (L.z - 0.012, 0.152)], GREEN, sides=10, center=(L.x, L.y, 0), pfn=tilt, cap1=False,
             fm=lambda i, k: IRON if i in (0, 4) else GREEN)                      # the shade
    hd.lathe([(L.z - 0.0, 0.12), (L.z - 0.06, 0.085), (L.z - 0.075, 0.0)], GLASS, sides=8, center=(L.x, L.y, 0),
             pfn=tilt, cap0=False)                                               # smoked glass bowl
    hd.ico(L + V(0, 0, 0.125), 0.02, IRON2, sub=0, j=0.0)                            # finial
    # small sleepy face on the front of the shade
    F = L + Matrix.Rotation(rad(-14), 3, V(1, 0, 0)) @ V(0, -0.125, 0.04)
    for s in (1, -1):
        e = F + V(0.042 * s, 0.0, 0.005 + 0.006 * s)
        hd.ico(e, (0.019, 0.01, 0.011), VOID, sub=1, j=0.0)
        hd.ico(e + V(0, -0.006, -0.002), (0.014, 0.006, 0.006), EYE, sub=1, j=0.0)        # half-shut eye
        hd.bar(e + V(-0.02, -0.006, 0.01), e + V(0.02, -0.006, 0.01 - 0.008 * s), 0.004, IRON, sides=3, j=0.0)  # lid
    hd.loft([F + V(-0.03, -0.004, -0.045), F + V(-0.005, -0.006, -0.05), F + V(0.02, -0.004, -0.042)],
            [0.006, 0.007, 0.004], VOID, sides=3, j=0.0)                          # crooked mouth
    # the bulb (its own part so the view can hang a light on it) and a warm halo inside the glass
    core = Part('LanternCore', L + V(0, 0, -0.03), hd, jit=0.0)
    core.ico(L + V(0, 0, -0.03), (0.045, 0.045, 0.055), BULB, sub=1)
    core.ico(L + V(0, 0, -0.04), (0.08, 0.08, 0.04), HALO, sub=1)
    # a snapped cable hanging from the knuckle, spitting sparks
    cab = [V(0.08, 0.0, 1.2), V(0.12, -0.03, 1.08), V(0.13, -0.05, 0.96), V(0.115, -0.04, 0.9)]
    hd.loft(cab, [0.009, 0.008, 0.008, 0.007], CABLE, sides=4, j=0.0)
    for k in range(3):
        hd.cone(cab[-1], cab[-1] + V(0.01 * (k - 1), -0.01, -0.025), 0.003, IRON2, sides=3, j=0.0)
    sp = Part('Spark', cab[-1] + V(0, 0, -0.02), hd, jit=0.0)
    _sparks(sp, cab[-1] + V(0, -0.005, -0.025), SPARK, n=6, L=0.07, seed=4)


# ============================================================================
# 黑雨伞 umbrella — a black umbrella that blew away: open, floating, canopy tipped forward like a
# hood with two pale eyes under the rim, one rib snapped with a flapping torn panel,
# the crook handle hanging like a tail (Body, Tail)
# ============================================================================
def m_umbrella():
    CLOTH = mat('UmbrellaInk', '#16151b', rough=0.75)
    CLOTH2 = mat('UmbrellaSheen', '#2a2936', rough=0.55)
    UNDER = mat('UmbrellaUnderside', '#0c0b0f', rough=0.9)
    RIBM = mat('UmbrellaRibSteel', '#6d6f76', rough=0.4)
    TIP = mat('UmbrellaTipPale', '#a9aab0', rough=0.35)
    WOOD = mat('UmbrellaHandleWood', '#3a2417', rough=0.6)
    STRAP = mat('UmbrellaStrap', '#2b2a35', rough=0.8)
    SNAP = mat('UmbrellaSnap', '#9a9480', rough=0.4)
    EYE = mat('EyeUmbrellaPale', '#e4f2ff', emit=6.0)

    C = V(0, 0, 0.72)
    n = 16
    tip_ang = rad(-16)                                                            # canopy tipped forward
    R = Matrix.Rotation(tip_ang, 3, V(1, 0, 0))
    P = lambda p: C + R @ (p - C)
    body = Part('Body', C, None, jit=0.004)

    def rim(i, k, t, p):
        q = Vector(p)
        if i >= 2 and k % 2 == 1:                                                # panel middles pulled up: scallops
            q.z += 0.03 if i == 3 else 0.015
            q.x *= 0.96
            q.y *= 0.96
        if k in (9, 10, 11) and i == 3:                                          # the broken rib's panel sags
            q.z -= 0.06
        return P(q)
    prof = [(C.z + 0.2, 0.0), (C.z + 0.17, 0.12), (C.z + 0.08, 0.3), (C.z - 0.01, 0.4)]
    body.lathe(prof, CLOTH, sides=n, pfn=rim, cap1=False, fm=lambda i, k: CLOTH2 if k % 4 == 0 and i < 2 else CLOTH)
    body.lathe([(z - 0.008, r * 0.985) for z, r in prof], UNDER, sides=n, pfn=rim, cap1=False)   # dark underside
    ribs = []
    for k in range(0, n, 2):
        t = 2 * pi * k / n
        d = V(math.cos(t), math.sin(t), 0)
        top = P(C + V(0, 0, 0.17) + d * 0.12)
        mid = P(C + V(0, 0, 0.07) + d * 0.31)
        end = P(C + V(0, 0, -0.02 - (0.06 if k == 10 else 0.0)) + d * (0.42 if k != 10 else 0.34))
        if k == 10:                                                              # snapped rib, bent down
            end = end + V(0, 0, -0.05)
        body.loft([top, mid, end], [0.006, 0.006, 0.005], RIBM, sides=3, j=0.0)
        body.ico(end, 0.011, TIP, sub=0, j=0.0)
        ribs.append((k, end))
        sh = P(C + V(0, 0, -0.08))                                               # stretchers to the runner
        body.bar(sh, P(C + V(0, 0, 0.07) + d * 0.2), 0.004, RIBM, sides=3, j=0.0)
    # a torn panel hanging off the snapped rib
    t0 = 2 * pi * 10 / n
    a = P(C + V(math.cos(t0) * 0.3, math.sin(t0) * 0.3, 0.02))
    _leaf(body, a, a + V(-0.02, 0.06, -0.16), V(math.cos(t0), math.sin(t0), 0), 0.05, CLOTH2, fold=0.1, curl=0.03)
    # ferrule on top, the runner and the shaft
    body.cone(P(C + V(0, 0, 0.19)), P(C + V(0, 0, 0.3)), 0.012, TIP, sides=4, j=0.0)
    body.bar(P(C + V(0, 0, 0.2)), C + V(0, 0, -0.3), 0.008, RIBM, sides=5, j=0.0)
    body.lathe([(C.z - 0.1, 0.016), (C.z - 0.06, 0.016)], RIBM, sides=6, cap0=True, cap1=True, j=0.0)
    # two pale eyes peering out from under the front rim
    for s in (1, -1):
        e = P(C + V(0.075 * s, -0.33, -0.03))
        body.ico(e, (0.032, 0.012, 0.02), UNDER, sub=1, j=0.0)
        body.ico(e + V(0, -0.004, 0.0), (0.022, 0.008, 0.012), EYE, sub=1, rot=(0, rad(12 * s), 0), j=0.0)
    # the loose strap with its snap, fluttering
    st = [P(C + V(0.16, 0.08, -0.04)), C + V(0.12, 0.1, -0.12), C + V(0.16, 0.14, -0.2), C + V(0.13, 0.16, -0.28)]
    body.loft(st, [(0.022, 0.004)] * 4, STRAP, sides=4, j=0.0)
    body.ico(st[-1], 0.012, SNAP, sub=0, j=0.0)

    # the crook handle hanging under it like a tail
    hb = C + V(0, 0, -0.3)
    tl = Part('Tail', hb, body, jit=0.002)
    tl.lathe([(hb.z - 0.015, 0.012), (hb.z + 0.01, 0.012)], TIP, sides=6, j=0.0)
    hk = [hb, hb + V(0, 0.0, -0.1), hb + V(0, 0.015, -0.17), hb + V(0, 0.06, -0.21), hb + V(0, 0.1, -0.19),
          hb + V(0, 0.115, -0.15), hb + V(0, 0.105, -0.12)]
    tl.loft(hk, [0.019, 0.02, 0.02, 0.019, 0.018, 0.017, 0.016], WOOD, sides=6, j=0.0)
    tl.ico(hk[-1], 0.017, WOOD, sub=0, j=0.0)


# ============================================================================
# 那辆开走的车 car / car2 — street boss, two phases: a small old rounded car, the one that drove
# away. Headlights are the eyes, the chrome grille a mouth of teeth, a suitcase roped to the roof.
#   car  : whole, headlights glowing warm (Body, Head, Door, WheelFL/FR/BL/BR)
#   car2 : flat front-right tyre so it sags, door hanging ajar with green eyes in the dark inside,
#          front bumper bent down to the road, one headlight cracked and dim, steam from the grille
#          (+ Steam)
# Sized so the boss scale 1.4 makes it about 1.3 tiles long.
# ============================================================================
def _sect(y, a, b, zc, n=12, p=2.8):
    """A rounded-rectangle (superellipse) cross section at y, half width a, half height b."""
    out = []
    for k in range(n):
        t = 2 * pi * k / n + pi / n
        c, s = math.cos(t), math.sin(t)
        out.append(V(a * math.copysign(abs(c) ** (2 / p), c), y, zc + b * math.copysign(abs(s) ** (2 / p), s)))
    return out


def _wheel(part, c, r, w, TYRE, HUB, PALE, flat=False):
    c = Vector(c)
    vs = part.loft([c + V(-w / 2, 0, 0), c + V(-w * 0.42, 0, 0), c + V(w * 0.42, 0, 0), c + V(w / 2, 0, 0)],
                   [r * 0.84, r, r, r * 0.84], TYRE, sides=12, j=0.0)
    for s in (1, -1):
        hc = c + V((w / 2 + 0.003) * s, 0, 0)
        vs += part.disc(hc, V(s, 0, 0), r * 0.58, HUB, sides=8, j=0.0)
        vs += part.ico(hc + V(0.004 * s, 0, 0), (0.008, r * 0.2, r * 0.2), HUB, sub=1, j=0.0)
        vs += part.bar(hc + V(0.004 * s, 0, r * 0.5), hc + V(0.004 * s, 0, -r * 0.5), 0.008, PALE, sides=4, j=0.0)
    if flat:                                                                     # burst tyre: squashed on the road
        for v in vs:
            dz = v.co.z - c.z
            if dz < -r * 0.25:
                k = (-dz - r * 0.25) / (r * 0.75)
                v.co.z = c.z - r * 0.25 - (r * 0.4) * k
                v.co.y = c.y + (v.co.y - c.y) * (1.0 + 0.25 * k)
                v.co.x = c.x + (v.co.x - c.x) * (1.0 + 0.3 * k)


def _car(phase):
    PAINT = mat('CarPaintDullTeal', '#2b3c42', rough=0.5)
    PAINT2 = mat('CarPaintSheen', '#3f565d', rough=0.35)
    RUST = mat('CarRust', '#4a2c22', rough=0.95)
    CHROME = mat('CarChromeDull', '#9c9d9a', rough=0.3)
    GLASS = mat('CarGlassNight', '#151c26', rough=0.15)
    TYRE = mat('CarTyre', '#0f0e10', rough=0.9)
    HUB = mat('CarHubcap', '#5f6264', rough=0.4)
    PALE = mat('CarPlatePale', '#bcb6a4', rough=0.8)
    VOID = mat('FaceVoid', '#050405')
    LEATHER = mat('SuitcaseLeather', '#4a3324', rough=0.8)
    ROPE = mat('DogRopeFrayed', '#6e6250', rough=1.0)
    HEAD = mat('CarHeadlightWarm', '#ffc35a', emit=4.5)
    HEADDIM = mat('CarHeadlightCracked', '#8a7346', emit=1.2)
    TAIL = mat('CarTaillightRed', '#ff3a2a', emit=4.0)
    CRACK = mat('GlassCrackPale', '#c8d4dc', rough=0.3)
    STEAM = mat('CarSteamGrey', '#61656c', rough=1.0)
    EYE = mat('EyeDogGreen', '#52ff24', emit=5.0)
    broken = phase == 2

    body = Part('Body', (0, 0, 0.25), None, jit=0.0025)
    # main shell: rounded nose, hood, trunk
    st = [(-0.44, 0.15, 0.05, 0.22), (-0.43, 0.19, 0.08, 0.225), (-0.39, 0.205, 0.095, 0.235), (-0.2, 0.215, 0.1, 0.24),
          (0.2, 0.215, 0.1, 0.24), (0.38, 0.205, 0.095, 0.235), (0.425, 0.18, 0.08, 0.23), (0.44, 0.13, 0.05, 0.225)]
    rings = [_sect(y, a, b, zc) for (y, a, b, zc) in st]
    body.rings(rings, PAINT, cap0=True, cap1=True, fm=lambda i, k: PAINT2 if k in (3, 4) and 1 <= i <= 5 else PAINT)
    # cabin: windscreen, side windows split by a pillar, rear window
    def cab(y, zt, wb=0.19, wt=0.14):
        zb, zs = 0.3, 0.35
        return [V(wb, y, zb), V(wb * 0.97, y, zs), V(wt, y, zt), V(-wt, y, zt), V(-wb * 0.97, y, zs), V(-wb, y, zb)]
    cs = [cab(-0.19, 0.36, 0.18, 0.17), cab(-0.07, 0.51), cab(0.05, 0.515), cab(0.075, 0.515), cab(0.19, 0.505),
          cab(0.3, 0.37, 0.18, 0.17)]

    def cfm(i, k):
        if k in (1, 3) and i in (1, 3):
            return GLASS                                                         # side windows
        if k == 2 and i in (0, 4):
            return GLASS                                                         # windscreen and rear window
        return PAINT2 if k == 2 else PAINT
    body.rings(cs, PAINT, cap0=True, cap1=True, fm=cfm)
    for s in (1, -1):                                                            # four bulging fenders
        for y in (-0.28, 0.28):
            body.ico(V(0.2 * s, y, 0.22), (0.075, 0.155, 0.085), PAINT, sub=2, j=0.0)
        body.box(V(0.215 * s, 0.0, 0.15), (0.03, 0.42, 0.02), PAINT2, j=0.0)           # running board
        body.ico(V(0.205 * s, 0.31, 0.2), (0.03, 0.05, 0.025), RUST, sub=1, j=0.0)       # rust over the rear arch
        body.box(V(0.2 * s, 0.4, 0.25), (0.035, 0.012, 0.03), TAIL, j=0.0)              # tail lights
        body.ico(V(0.23 * s, -0.17, 0.37), (0.02, 0.012, 0.014), CHROME, sub=0, j=0.0)  # wing mirrors
    # grille mouth: chrome teeth over the dark, a hood ornament, front and rear plates
    body.ico(V(0, -0.43, 0.2), (0.09, 0.025, 0.055), VOID, sub=1, j=0.0)
    for k in range(6):
        x = -0.065 + 0.026 * k
        body.bar(V(x, -0.448, 0.25 - 0.012 * abs(k - 2.5)), V(x, -0.448, 0.155 + 0.006 * abs(k - 2.5)), 0.007,
                 CHROME, sides=4, j=0.0)
    body.bar(V(-0.085, -0.446, 0.255), V(0.085, -0.446, 0.255), 0.008, CHROME, sides=4, j=0.0)
    body.cone(V(0, -0.36, 0.33), V(0, -0.4, 0.355), 0.012, CHROME, sides=3, j=0.0)
    body.box(V(0, 0.448, 0.17), (0.12, 0.01, 0.045), PALE, j=0.0)
    for k in range(4):
        body.box(V(-0.04 + 0.027 * k, 0.454, 0.17), (0.012, 0.004, 0.025), VOID, j=0.0)
    body.bar(V(0.12, 0.42, 0.12), V(0.12, 0.48, 0.115), 0.013, CHROME, sides=6, j=0.0)    # exhaust
    # rear bumper
    body.loft([V(0.22, 0.42, 0.13), V(0.2, 0.462, 0.13), V(-0.2, 0.462, 0.13), V(-0.22, 0.42, 0.13)], [0.014] * 4,
              CHROME, sides=4, j=0.0)
    # front bumper (car2: one end torn loose and dragging on the road)
    if broken:
        fb = [V(0.22, -0.41, 0.13), V(0.2, -0.462, 0.14), V(0.0, -0.47, 0.12), V(-0.14, -0.475, 0.07),
              V(-0.22, -0.47, 0.025), V(-0.27, -0.43, 0.016)]
    else:
        fb = [V(0.22, -0.41, 0.13), V(0.2, -0.462, 0.13), V(-0.2, -0.462, 0.13), V(-0.22, -0.41, 0.13)]
    body.loft(fb, [0.015] * len(fb), CHROME, sides=4, j=0.0)
    for s in (1, -1):
        body.bar(V(0.1 * s, -0.43, 0.13), V(0.1 * s, -0.463, 0.13), 0.01, CHROME, sides=4, j=0.0)
    # a suitcase roped to the roof
    sc_c = V(0.02, 0.07, 0.56) if not broken else V(0.06, 0.1, 0.565)
    sc_r = (0, 0, rad(8)) if not broken else (rad(6), rad(-10), rad(24))
    body.box(sc_c, (0.24, 0.16, 0.08), LEATHER, rot=sc_r, j=0.003)
    body.box(sc_c + V(0, 0, 0.044), (0.06, 0.012, 0.012), PALE, rot=sc_r, j=0.0)
    for k in (-1, 1):
        body.loft([V(0.155, 0.07 + 0.05 * k, 0.5), sc_c + V(0.12, 0.05 * k, 0.045), sc_c + V(-0.12, 0.05 * k, 0.045),
                   V(-0.155, 0.07 + 0.05 * k, 0.5)], [0.006] * 4, ROPE, sides=3, j=0.0)
    if broken:
        _leaf(body, sc_c + V(-0.11, 0.0, 0.03), sc_c + V(-0.16, -0.05, 0.12), V(1, 0, 0), 0.05, LEATHER, fold=0.0)
        body.dent(V(0.08, -0.33, 0.34), 0.1, 0.03, V(0, 0, -1))                  # dented hood
        body.ico(V(0.09, -0.32, 0.31), (0.05, 0.04, 0.02), RUST, sub=1, j=0.002)
        for a, b in ((V(-0.05, -0.135, 0.44), V(-0.11, -0.14, 0.4)), (V(-0.05, -0.135, 0.44), V(0.02, -0.1, 0.48)),
                     (V(-0.05, -0.135, 0.44), V(-0.03, -0.16, 0.38))):
            body.bar(a + V(0, -0.006, 0), b + V(0, -0.006, 0), 0.003, CRACK, sides=3, j=0.0)   # cracked windscreen
        body.rings([[V(0.2245, -0.115, 0.165), V(0.2245, 0.055, 0.165), V(0.2245, 0.055, 0.305), V(0.19, 0.05, 0.35),
                     V(0.148, 0.04, 0.5), V(0.148, -0.075, 0.5), V(0.19, -0.11, 0.35), V(0.2245, -0.115, 0.305)]],
                   VOID, cap1=True, j=0.0)                                       # the dark gap behind the door
        for k in (1, -1):
            body.ico(V(0.2275, 0.0, 0.25 + 0.005 * k) + V(0, 0.022 * k, 0), (0.004, 0.011, 0.008), EYE, sub=1, j=0.0)

    # Head: the front face — headlights on the fenders with chrome bezels and heavy lids
    hd = Part('Head', V(0, -0.35, 0.25), body, jit=0.0)
    for s in (1, -1):
        c = V(0.19 * s, -0.43, 0.27)
        hd.lathe([(0.0, 0.055), (0.035, 0.055), (0.042, 0.047)], CHROME, sides=10, center=(0, 0, 0),
                 pfn=lambda i, k, t, p, c=c: c + V(p.x, -p.z + 0.03, p.y), cap0=False, cap1=False)
        dim = broken and s > 0
        hd.ico(c + V(0, -0.008, 0), (0.044, 0.02, 0.044), HEADDIM if dim else HEAD, sub=2, j=0.0)
        hd.loft([c + V(-0.055, -0.01, 0.045 + 0.012 * s), c + V(0, -0.02, 0.06), c + V(0.055, -0.01, 0.045 - 0.012 * s)],
                [0.015, 0.017, 0.015], PAINT2, sides=4, j=0.0)                    # lids over the eyes: a frown
        if dim:
            for d in (V(0.03, 0, 0.02), V(-0.02, 0, 0.03), V(0.01, 0, -0.035)):
                hd.bar(c + V(0, -0.03, 0), c + V(0, -0.03, 0) + d, 0.0025, CRACK, sides=3, j=0.0)
    # Door: the front-left door (car2: hanging open on its hinge)
    hx = 0.219
    dr = Part('Door', V(hx, -0.12, 0.24), body, jit=0.0)
    dr.box(V(hx + 0.001, -0.03, 0.235), (0.01, 0.18, 0.13), PAINT, j=0.0)
    dr.rings([[V(hx + 0.006, -0.12, 0.3), V(hx + 0.006, 0.06, 0.3)], [V(0.192, -0.115, 0.35), V(0.192, 0.055, 0.35)]],
             PAINT, closed=False, j=0.0)
    win = [V(0.192, -0.115, 0.35), V(0.192, 0.055, 0.35), V(0.151, 0.04, 0.5), V(0.151, -0.075, 0.5)]
    dr.rings([win], GLASS, cap1=True, j=0.0)
    dr.loft(win + [win[0]], [0.007] * 5, PAINT2, sides=4, j=0.0)
    dr.bar(V(hx + 0.009, 0.02, 0.28), V(hx + 0.009, 0.045, 0.28), 0.006, CHROME, sides=4, j=0.0)
    if broken:
        _rot_part(dr, (0, 0, 1), rad(-38), V(hx, -0.12, 0.24))

    whs = {}
    for nm, x, y in (('WheelFL', 0.2, -0.28), ('WheelFR', -0.2, -0.28), ('WheelBL', 0.2, 0.28), ('WheelBR', -0.2, 0.28)):
        c = V(x, y, 0.1)
        w = Part(nm, c, body, jit=0.0)
        _wheel(w, c, 0.1, 0.075, TYRE, HUB, PALE, flat=broken and nm == 'WheelFR')
        whs[nm] = w

    if broken:
        # sagging onto the burst front-right tyre: the shell rolls right and pitches down at the nose
        for prt in (body, hd, dr):
            _rot_part(prt, (0, 1, 0), rad(-4.5), V(0.2, 0, 0.1))
            _rot_part(prt, (1, 0, 0), rad(-2.5), V(0, 0.28, 0.1))
        stm = Part('Steam', V(0, -0.46, 0.27), body, jit=0.006)
        for k, (x, y, z, r) in enumerate(((0.0, -0.45, 0.28, 0.028), (0.025, -0.46, 0.33, 0.034), (-0.015, -0.46, 0.39, 0.04),
                                         (0.015, -0.45, 0.45, 0.03))):
            stm.ico(V(x, y, z), r, STEAM, sub=1)


def m_car():
    _car(1)


def m_car2():
    _car(2)


# ============================================================================
# 路口的红绿灯 light_green / light_red — street boss (mechanism): the pedestrian signal at the
# crossing. Its two lenses side by side are its eyes (red standing man, green walking man), the
# hoods its brows, a buzzer grille its mouth; a push-button box halfway up the crooked post.
# Both forms share one mesh layout: Head holds both lenses dark, Glow is the lit lens laid over
# one of them, so the swap reads as the light changing (Body, Head, Glow)
# ============================================================================
def _ped_man(part, c, walking, m, s=1.0):
    """Little pedestrian-signal figure drawn on a lens facing -Y, centred at c."""
    c = Vector(c)
    P = lambda x, z: c + V(x * s, 0, z * s)
    if walking:
        part.ico(P(0.008, 0.05), (0.013 * s, 0.004, 0.013 * s), m, sub=1, j=0.0)
        part.bar(P(0.004, 0.033), P(-0.004, -0.006), 0.009 * s, m, sides=4, j=0.0)
        part.bar(P(0.0, 0.026), P(0.02, 0.006), 0.0055 * s, m, sides=4, j=0.0)
        part.bar(P(0.0, 0.026), P(-0.022, 0.01), 0.0055 * s, m, sides=4, j=0.0)
        part.bar(P(-0.004, -0.006), P(0.018, -0.03), 0.0065 * s, m, sides=4, j=0.0)
        part.bar(P(0.018, -0.03), P(0.02, -0.055), 0.0065 * s, m, sides=4, j=0.0)
        part.bar(P(-0.004, -0.006), P(-0.016, -0.03), 0.0065 * s, m, sides=4, j=0.0)
        part.bar(P(-0.016, -0.03), P(-0.03, -0.05), 0.0065 * s, m, sides=4, j=0.0)
    else:
        part.ico(P(0.0, 0.052), (0.013 * s, 0.004, 0.013 * s), m, sub=1, j=0.0)
        part.bar(P(0.0, 0.035), P(0.0, -0.008), 0.012 * s, m, sides=4, j=0.0)
        for sd in (1, -1):
            part.bar(P(0.014 * sd, 0.03), P(0.016 * sd, 0.0), 0.005 * s, m, sides=4, j=0.0)
            part.bar(P(0.006 * sd, -0.008), P(0.007 * sd, -0.055), 0.0065 * s, m, sides=4, j=0.0)


def _trafficlight(red):
    BOX = mat('SignalHousingInk', '#1a2120', rough=0.6)
    BOX2 = mat('SignalHousingGreen', '#27332f', rough=0.55)
    POLE = mat('SignalPoleGrey', '#2a2d31', rough=0.55)
    POLE2 = mat('SignalPoleStripe', '#8c8a7c', rough=0.7)
    BTN = mat('SignalButtonOchre', '#7a6326', rough=0.6)
    BTN2 = mat('SignalButtonPale', '#cfc9b4', rough=0.4)
    LENS = mat('SignalLensDark', '#121615', rough=0.15)
    FIG = mat('SignalFigureUnlit', '#323a36', rough=0.4)
    VOID = mat('FaceVoid', '#050405')
    TEETH = mat('SignalGrillePale', '#8e9088', rough=0.5)
    PAPER = mat('PosterPale', '#a8a295', rough=1.0)
    CABLE = mat('CableInk', '#0e0e10', rough=0.6)
    if red:
        LIT = mat('SignalLensRed', '#e81a10', emit=1.1, rough=0.2)
        LITF = mat('SignalFigureRed', '#ff5236', emit=4.0)
    else:
        LIT = mat('SignalLensGreen', '#0fc850', emit=1.1, rough=0.2)
        LITF = mat('SignalFigureGreen', '#4dff8c', emit=4.0)

    body = Part('Body', (0, 0, 0.0), None, jit=0.003)
    body.lathe([(0.0, 0.12), (0.04, 0.11), (0.06, 0.075), (0.14, 0.055)], POLE, sides=8, cap1=False)
    pole = [V(0, 0, 0.12), V(0.0, 0.0, 0.5), V(-0.015, 0.0, 0.85), V(-0.035, 0.01, 1.1)]
    body.loft(pole, [0.04, 0.038, 0.035, 0.033], POLE, sides=8,
              fm=lambda i, k: POLE2 if i == 0 and k % 2 == 0 else POLE)          # scuffed stripes at the foot
    for z in (0.2, 0.3):
        body.lathe([(z, 0.043), (z + 0.03, 0.042)], POLE2, sides=8, cap0=False, cap1=False, j=0.0)
    # push-button box with its round button and an arrow, a sticker half torn
    B = V(-0.01, -0.055, 0.78)
    body.box(B, (0.1, 0.05, 0.15), BTN, j=0.002)
    body.lathe([(B.y - 0.028, 0.022), (B.y - 0.038, 0.016)], BTN2, sides=8,
               pfn=lambda i, k, t, p: V(p.x + B.x, p.z, p.y + B.z + 0.02), cap0=False, j=0.0)
    for a, b in ((V(-0.025, 0, -0.035), V(0.02, 0, -0.035)), (V(0.02, 0, -0.035), V(0.008, 0, -0.025)),
                 (V(0.02, 0, -0.035), V(0.008, 0, -0.045))):
        body.bar(B + V(0, -0.027, 0) + a, B + V(0, -0.027, 0) + b, 0.004, VOID, sides=3, j=0.0)
    body.rings([[V(0.02, -0.03, 0.6), V(0.03, 0.02, 0.6), V(0.035, 0.03, 0.5), V(0.02, -0.03, 0.52)]], PAPER, cap1=True,
               j=0.002)

    # Head: the signal box on a bracket at the top of the post
    hd = Part('Head', V(-0.035, 0.01, 1.1), body, jit=0.002)
    hd.bar(V(-0.035, 0.01, 1.08), V(-0.035, 0.01, 1.18), 0.03, POLE, sides=6)
    hd.box(V(-0.035, 0.0, 1.16), (0.12, 0.07, 0.035), POLE, j=0.0)
    Hc = V(-0.035, -0.02, 1.32)
    hd.box(Hc, (0.46, 0.15, 0.3), BOX, j=0.0)
    hd.box(Hc + V(0, -0.002, 0.16), (0.47, 0.16, 0.025), BOX2, j=0.0)                  # cap
    hd.box(Hc + V(0, -0.002, -0.155), (0.44, 0.15, 0.015), BOX2, j=0.0)
    lenses = {}
    for s, nm in ((-1, 'red'), (1, 'green')):
        lc = Hc + V(0.11 * s, -0.078, 0.04)
        lenses[nm] = lc
        hd.disc(lc + V(0, 0.002, 0), V(0, -1, 0), 0.09, BOX2, sides=14, j=0.0)
        hd.disc(lc, V(0, -1, 0), 0.08, LENS, sides=14, j=0.0)
        _ped_man(hd, lc + V(0, -0.002, 0), nm == 'green', FIG, s=1.25)
        # hood over the lens, tilted down at the inner end: a frowning brow
        ring0, ring1 = [], []
        for k in range(9):
            a = pi * k / 8
            q = V(math.cos(a) * 0.098, 0, math.sin(a) * 0.098)
            q = Matrix.Rotation(rad(-12 * s), 3, V(0, 1, 0)) @ q
            ring0.append(lc + q + V(0, 0.002, 0))
            ring1.append(lc + q * 1.04 + V(0, -0.1 - 0.03 * math.sin(a), 0.01 * math.sin(a)))
        hd.rings([ring0, ring1], BOX2, closed=False, j=0.0)
    # the buzzer grille mouth with pale teeth
    M = Hc + V(0, -0.078, -0.095)
    hd.box(M, (0.2, 0.01, 0.05), VOID, j=0.0)
    for k in range(7):
        x = -0.085 + 0.0283 * k
        hd.bar(M + V(x, -0.007, 0.022), M + V(x, -0.007, 0.004 - 0.006 * (k % 2)), 0.005, TEETH, sides=3, j=0.0)
        hd.bar(M + V(x + 0.014, -0.007, -0.022), M + V(x + 0.014, -0.007, -0.006), 0.005, TEETH, sides=3, j=0.0)
    # a cable sagging from the box down the post
    hd.loft([Hc + V(0.2, 0.06, -0.1), Hc + V(0.23, 0.09, -0.25), Hc + V(0.12, 0.07, -0.37), V(0.0, 0.04, 0.9)],
            [0.008] * 4, CABLE, sides=4, j=0.0)

    lc = lenses['red' if red else 'green']
    gl = Part('Glow', lc, hd, jit=0.0)
    gl.disc(lc + V(0, -0.004, 0), V(0, -1, 0), 0.08, LIT, sides=14, j=0.0)
    _ped_man(gl, lc + V(0, -0.007, 0), not red, LITF, s=1.25)


def m_light_green():
    _trafficlight(False)


def m_light_red():
    _trafficlight(True)


# ============================================================================
# 路灯下等车的人 streetman — street boss: a tall thin man with no face waiting for a bus that never
# comes. Long dark coat with the collar up, a hat, very long legs, a briefcase in the right hand,
# the left hand half raised to wave (Body, Head, Hat, Cloak, ArmL, ArmR, LegL, LegR)
# ============================================================================
def m_streetman():
    COAT = mat('ManCoatInk', '#211f27', rough=0.9)
    COAT2 = mat('ManCoatShadow', '#16141b', rough=0.95)
    LINING = mat('ManCoatLining', '#3a2a2c', rough=0.9)
    TROUS = mat('ManTrousers', '#121116', rough=0.9)
    SHOE = mat('ManShoes', '#0b0a0d', rough=0.4)
    SKIN = mat('ManFacePale', '#c6c2b8', rough=0.7)
    SKIN2 = mat('ManFaceShadow', '#9d998f', rough=0.8)
    HAT = mat('ManHatInk', '#19171d', rough=0.85)
    BAND = mat('ManHatBand', '#3a3230', rough=0.8)
    CASE = mat('BriefcaseLeather', '#3d2b1f', rough=0.7)
    BRASS = mat('BriefcaseBrass', '#8f7a45', rough=0.4)
    BTN = mat('ManButton', '#4a4440', rough=0.5)
    PAPER = mat('PosterPale', '#a8a295', rough=1.0)

    body = Part('Body', (0, 0, 1.0), None, jit=0.004)
    # upper coat: narrow shoulders, chest, belt, the collar turned up
    body.lathe([(0.98, 0.115, 0.085), (1.12, 0.12, 0.085), (1.28, 0.13, 0.09), (1.37, 0.15, 0.085), (1.41, 0.08, 0.06)],
               COAT, sides=10, cap0=True, cap1=True, fm=lambda i, k: COAT2 if k in (3, 4, 5, 6) else COAT)
    body.lathe([(1.0, 0.123, 0.092), (1.04, 0.123, 0.092)], COAT2, sides=10, cap0=False, cap1=False, j=0.0)   # belt
    body.box(V(0.0, -0.093, 1.02), (0.035, 0.01, 0.03), BTN, j=0.0)
    for k in range(3):                                                           # buttons
        body.ico(V(0.018, -0.09, 1.1 + 0.08 * k), 0.008, BTN, sub=0, j=0.0)
    for s in (1, -1):                                                            # lapels
        body.rings([[V(0.0, -0.09, 1.1), V(0.06 * s, -0.095, 1.3), V(0.09 * s, -0.08, 1.38)],
                    [V(0.0, -0.094, 1.14), V(0.03 * s, -0.1, 1.3), V(0.05 * s, -0.095, 1.38)]], COAT2, closed=False, j=0.0)
    body.lathe([(1.36, 0.085, 0.07), (1.47, 0.075, 0.065), (1.5, 0.08, 0.072)], COAT, sides=9, cap0=False, cap1=False,
               fm=lambda i, k: LINING if (i == 1 and k in (2, 3, 4)) else COAT)  # turned-up collar
    body.rings([[V(0.04, -0.08, 1.32), V(0.065, -0.085, 1.32), V(0.065, -0.085, 1.27), V(0.04, -0.08, 1.27)]], PAPER,
               cap1=True, j=0.0)                                                 # a bus ticket in the breast pocket

    # lower coat: long skirt to below the knee, slit at the back
    ck = Part('Cloak', V(0, 0, 1.0), body, jit=0.005)
    hem = [0.0, 0.01, 0.0, -0.01, 0.0, 0.02, 0.0, 0.01, -0.01, 0.0, 0.01, 0.0]
    ck.lathe([(1.0, 0.125, 0.093), (0.8, 0.14, 0.1), (0.58, 0.155, 0.115), (0.5, 0.16, 0.12)], COAT, sides=12,
             cap0=False, cap1=False, pfn=lambda i, k, t, p: p + V(0, 0, hem[k] if i == 3 else 0.0),
             fm=lambda i, k: COAT2 if k in (4, 5, 6, 7) else COAT)
    ck.lathe([(1.0, 0.12, 0.088), (0.5, 0.155, 0.113)], LINING, sides=12, cap0=False, cap1=False, j=0.0)
    ck.bar(V(0.0, -0.105, 0.99), V(0.005, -0.12, 0.52), 0.005, COAT2, sides=3, j=0.0)    # front opening

    hd = Part('Head', V(0, 0, 1.44), body, jit=0.003)
    hd.loft([V(0, 0, 1.4), V(0, -0.005, 1.5)], [0.035, 0.035], SKIN2, sides=6)
    H = V(0, -0.012, 1.56)
    hd.ico(H, (0.068, 0.075, 0.092), SKIN, sub=2)
    for s in (1, -1):                                                            # no face, only the shallow shadows of one
        hd.ico(H + V(0.026 * s, -0.062, 0.015), (0.018, 0.008, 0.012), SKIN2, sub=1, j=0.0)
    hd.ico(H + V(0, -0.068, -0.03), (0.014, 0.006, 0.008), SKIN2, sub=0, j=0.0)
    ht = Part('Hat', V(0, -0.01, 1.62), hd, jit=0.002)
    tilt = lambda i, k, t, p: V(0, -0.01, 1.62) + Matrix.Rotation(rad(-7), 3, V(1, 0, 0)) @ (p - V(0, -0.01, 1.62))
    ht.lathe([(1.6, 0.16, 0.15), (1.615, 0.165, 0.155), (1.625, 0.09, 0.09), (1.7, 0.085, 0.08), (1.73, 0.07, 0.06),
              (1.72, 0.0, 0.0)], HAT, sides=12, pfn=tilt, cap0=True, center=(0, -0.01, 0),
             fm=lambda i, k: BAND if i == 2 else HAT)
    ht.lathe([(1.625, 0.093, 0.093), (1.65, 0.09, 0.088)], BAND, sides=12, pfn=tilt, cap0=False, cap1=False,
             center=(0, -0.01, 0), j=0.0)

    # legs: very long and thin, pointed shoes
    for nm, s in (('LegL', 1), ('LegR', -1)):
        hip = V(0.05 * s, 0.0, 0.98)
        lg = Part(nm, hip, body, jit=0.002)
        lg.loft([hip, V(0.055 * s, 0.005, 0.5), V(0.055 * s, 0.01, 0.06)], [0.045, 0.034, 0.03], TROUS, sides=6)
        lg.loft([V(0.055 * s, 0.03, 0.03), V(0.057 * s, -0.04, 0.025), V(0.058 * s, -0.11, 0.015)],
                [(0.032, 0.03), (0.03, 0.025), 0.0], SHOE, sides=6)

    # arms: right hangs with the briefcase, left half raised from the elbow
    for nm, s in (('ArmL', 1), ('ArmR', -1)):
        sh = V(0.145 * s, 0.0, 1.35)
        arm = Part(nm, sh, body, jit=0.003)
        if s < 0:
            el, wr = V(-0.175, 0.0, 1.1), V(-0.18, -0.01, 0.86)
        else:
            el, wr = V(0.175, -0.02, 1.1), V(0.15, -0.16, 1.16)
        arm.loft([sh, el, wr], [0.045, 0.04, 0.038], COAT, sides=6)
        arm.loft([wr, wr + (wr - el).normalized() * 0.03], [0.04, 0.044], COAT2, sides=6, cap0=False)  # cuff
        hand = wr + (wr - el).normalized() * 0.06
        arm.ico(hand, (0.022, 0.03, 0.035), SKIN, sub=1)
        d = (wr - el).normalized()
        for k in range(4):                                                       # long pale fingers
            u = V(0.012 * (k - 1.5), 0, 0) if s < 0 else V(0.012 * (k - 1.5), 0, 0)
            arm.bar(hand + u, hand + u + d * 0.06 + V(0, -0.01, 0), 0.006, SKIN, sides=3, j=0.0)
        if s < 0:                                                                # the briefcase
            bc = hand + V(0, 0, -0.17)
            arm.box(bc, (0.07, 0.3, 0.22), CASE, j=0.003)
            arm.box(bc + V(0, 0, 0.1), (0.075, 0.3, 0.02), CASE, j=0.0)
            arm.loft([bc + V(0, -0.05, 0.11), hand + V(0, -0.04, -0.01), hand + V(0, 0.04, -0.01),
                      bc + V(0, 0.05, 0.11)], [0.009] * 4, CASE, sides=4, j=0.0)
            for k in (1, -1):
                arm.box(bc + V(0.037, 0.09 * k, 0.09), (0.008, 0.03, 0.02), BRASS, j=0.0)


FOES.update({'stray': m_stray, 'lamppost': m_lamppost, 'umbrella': m_umbrella, 'car': m_car, 'car2': m_car2,
             'light_green': m_light_green, 'light_red': m_light_red, 'streetman': m_streetman})
FOE_PARTS.update({
    'stray': ['Body', 'Head', 'Tail', 'LegFL', 'LegFR', 'LegBL', 'LegBR'],
    'lamppost': ['Body', 'Head', 'LanternCore', 'Spark'],
    'umbrella': ['Body', 'Tail'],
    'car': ['Body', 'Head', 'Door', 'WheelFL', 'WheelFR', 'WheelBL', 'WheelBR'],
    'car2': ['Body', 'Head', 'Door', 'WheelFL', 'WheelFR', 'WheelBL', 'WheelBR', 'Steam'],
    'light_green': ['Body', 'Head', 'Glow'],
    'light_red': ['Body', 'Head', 'Glow'],
    'streetman': ['Body', 'Head', 'Hat', 'Cloak', 'ArmL', 'ArmR', 'LegL', 'LegR'],
})
MODELS.update(FOES)
REQUIRED.update(FOE_PARTS)
