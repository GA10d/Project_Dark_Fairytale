# -*- coding: utf-8 -*-
"""Two more heroes: frost01 (冰柜雪人, the freezer snowman) and wax01 (烛泪, candle tears).

Same conventions and look as the heroes in rig_base.py (fire01 / poison01 / water01 / elec01):
metres, 1 tile = 1 m, origin = feet centre on the ground, front = Blender -Y (Godot +Z), rigid parts
parented under a root empty named like the model, flat shaded with seeded jitter. Heroes are lighter and
more colourful than the ink-dark foes; each has one strong accent (frost01: the red scarf, wax01: the
pink candle stripe + collar).

Build:  python build_heroes2.py [names...]   (bpy 5.2, see build_heroes2.py)
"""
import math
import random
from mathutils import Vector, Euler
from rig_base import Part, mat, V, rad, lerp, interp, poly_at, pi, MODELS, REQUIRED


# ----------------------------------------------------------------------------
# small helpers (vert lists are used right away, never kept across other geometry calls)
# ----------------------------------------------------------------------------
def lumpy(part, verts, c, amt):
    """push each vertex radially in or out a little: hand-packed snow / melted wax"""
    c = Vector(c)
    for v in verts:
        v.co = c + (v.co - c) * (1.0 + random.uniform(-amt, amt))


def shade(part, verts, m, pred):
    """re-colour the faces touching `verts` whose normal / centre satisfy pred(normal, centre)"""
    idx = part.mi(m)
    faces = {f for v in verts for f in v.link_faces}
    for f in faces:
        f.normal_update()
        if pred(f.normal, f.calc_center_median()):
            f.material_index = idx


def strip(part, pts, widths, thick, out_fn, m, fm=None, j=None):
    """flat band (box cross-section) through pts; out_fn(p) = outward normal of the surface it lies on"""
    pts = [Vector(p) for p in pts]
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        tg = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        o = Vector(out_fn(p)).normalized()
        sd = tg.cross(o).normalized()
        o = sd.cross(tg).normalized()
        w = widths[i]
        rings.append([p + sd * w + o * thick, p - sd * w + o * thick, p - sd * w - o * thick, p + sd * w - o * thick])
    return part.rings(rings, m, closed=True, cap0=True, cap1=True, fm=fm, j=j)


# ============================================================================
# frost01 - 冰柜雪人 the freezer snowman
# ============================================================================
def m_frost01():
    SNOW = mat('SnowWhite', '#e8eef2', rough=0.9)
    SNOWB = mat('SnowShadeBlue', '#b9d3e6', rough=0.9)
    TWIG = mat('TwigBrown', '#4a3222')
    TWIGD = mat('TwigDark', '#2e1f16')
    COAL = mat('Coal', '#1b1b21', rough=0.6)
    EYE = mat('EyeIceGlow', '#8fd8ff', emit=3.0)
    CAR = mat('CarrotFrosted', '#d99a62')
    SCARF = mat('ScarfFadedRed', '#a8443c')
    SCARFD = mat('ScarfRedDark', '#7c2e2a')
    SCARFC = mat('ScarfCreamStripe', '#e2d2b4')
    ICE = mat('IcicleCyan', '#bfefff', emit=0.7, rough=0.3)
    TIN = mat('BucketTin', '#7b8a98', rough=0.45)
    TIND = mat('BucketTinDark', '#4b5764', rough=0.45)
    BAG = mat('FreezerBag', '#c8d2dc', alpha=0.7, rough=0.25)
    ZIP = mat('FreezerBagZipBlue', '#6f9fd0', rough=0.4)

    def under(n, c):
        return n.z < -0.15 or (n.y > 0.45 and n.z < 0.4) or random.random() < 0.14

    # --- body: one big lumpy snowball ---------------------------------------
    BC, BR = V(0, 0, 0.42), (0.31, 0.29, 0.30)
    body = Part('Body', (0, 0, 0.42), None, jit=0.012)
    vv = body.ico(BC, BR, SNOW, sub=2)
    lumpy(body, vv, BC, 0.035)
    shade(body, vv, SNOWB, under)
    # packed-snow seam lumps + a few clods stuck on
    for (p, r) in ((V(0.2, -0.17, 0.3), 0.07), (V(-0.24, -0.08, 0.5), 0.06), (V(-0.12, 0.22, 0.28), 0.08),
                   (V(0.18, 0.18, 0.56), 0.06)):
        vv = body.ico(p, (r, r, r * 0.8), SNOW, sub=1, j=0.01)
        shade(body, vv, SNOWB, under)
    # three coal buttons
    for k, z in enumerate((0.58, 0.47, 0.35)):
        yb = -BR[1] * math.sqrt(max(0.0, 1 - ((z - BC.z) / BR[2]) ** 2)) - 0.006
        body.ico(V(0.0, yb, z), (0.032, 0.022, 0.03), COAL, sub=1, j=0.006)

    # torn strip of freezer bag clinging diagonally round the front-left of the ball
    def on_ball(a, z, off):
        d = math.sqrt(max(0.0, 1 - ((z - BC.z) / BR[2]) ** 2))
        return V(math.cos(a) * BR[0] * d, math.sin(a) * BR[1] * d, z) \
            + V(math.cos(a) * d, math.sin(a) * d, (z - BC.z) / BR[2] * 0.6).normalized() * off

    rows = []
    N = 9
    for i in range(N):
        t = i / (N - 1)
        a = rad(-20 - 95 * t)          # right-front round to the left side
        z = lerp(0.27, 0.5, t) + 0.02 * math.sin(t * 7)
        w = 0.045 + 0.02 * math.sin(t * 9 + 1) + (0.018 if i in (3, 6) else 0.0)
        c = on_ball(a, z, 0.03)
        rows.append([c + V(0, 0, w * 0.6 + 0.01 * (i % 2)), c - V(0, 0, w)])
    body.rings(rows, BAG, closed=False, j=0.006)
    for i in range(N - 1):
        body.bar(rows[i][0] + V(0, 0, -0.006), rows[i + 1][0] + V(0, 0, -0.006), 0.006, ZIP, sides=3, j=0.0)
    # a torn flap sticking out at the end
    e = rows[-1]
    body.rings([e, [e[0] + V(-0.06, 0.05, -0.02), e[1] + V(-0.04, 0.07, -0.05)]], BAG, closed=False, j=0.004)

    # --- legs: stubby snow nubs ----------------------------------------------
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        H = V(0.12 * s, 0.0, 0.18)
        leg = Part(nm, H, body, jit=0.008)
        c = V(0.125 * s, -0.025, 0.085)
        vv = leg.ico(c, (0.085, 0.095, 0.09), SNOW, sub=1)
        lumpy(leg, vv, c, 0.05)
        for v in vv:
            v.co.z = max(v.co.z, 0.0)
        shade(leg, vv, SNOWB, lambda n, cc: n.z < -0.5 or n.y > 0.6)
        vv = leg.ico(H + V(0, 0.0, -0.02), (0.07, 0.07, 0.06), SNOW, sub=1)

    # --- twig arms (point out and down so the cast pose swings them forward) ---
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.25 * s, -0.02, 0.56)
        E = V(0.40 * s, -0.06, 0.47)
        W = V(0.50 * s, -0.10, 0.37)
        arm = Part(nm, S, body, jit=0.004)
        arm.loft([S + V(-0.06 * s, 0.01, 0.02), S, E, W], [0.024, 0.022, 0.017, 0.012], TWIG, sides=5)
        # forked side twig at the elbow
        arm.loft([E, E + V(0.06 * s, -0.01, 0.07), E + V(0.08 * s, 0.0, 0.12)], [0.011, 0.008, 0.0], TWIG, sides=4,
                 j=0.002)
        # twig fingers
        d = (W - E).normalized()
        for f, off in enumerate((V(0.035 * s, -0.02, 0.03), V(0.02 * s, -0.035, -0.025), V(0.045 * s, 0.01, -0.005))):
            a = W - d * 0.01
            b = W + d * 0.05 + off
            c = b + d * 0.035 + off * 0.6
            arm.loft([a, b, c], [0.009, 0.006, 0.0], TWIGD if f == 1 else TWIG, sides=4, j=0.002)
        # snow clump riding on the arm + icicles under it
        vv = arm.ico(S.lerp(E, 0.55) + V(0, 0, 0.022), (0.04, 0.032, 0.022), SNOW, sub=1, j=0.006)
        for k, (t, L) in enumerate(((0.35, 0.07), (0.62, 0.05), (0.85, 0.04))):
            p = S.lerp(E, t) if t < 0.7 else E.lerp(W, (t - 0.7) / 0.3)
            arm.cone(p + V(0, 0, -0.008), p + V(0.004 * s, 0, -0.008 - L), 0.011, ICE, sides=4, j=0.001)

    # --- scarf: chunky knitted wrap at the seam + a hanging tail -------------
    NZ = 0.715
    sc = Part('Scarf', (0, 0, NZ), body, jit=0.006)
    sc.torus(V(0, 0.0, NZ), 0.135, 0.05, SCARF, axis='Z', segs=12, sides=5, sb=0.95)
    # knit ribs (darker bands) round the wrap
    for k in range(12):
        a = 2 * pi * (k + 0.5) / 12
        p = V(math.cos(a) * 0.178, math.sin(a) * 0.17, NZ)
        sc.bar(p + V(0, 0, 0.035), p + V(0, 0, -0.035), 0.008, SCARFD, sides=3, j=0.0)
    # knot bump on the front-left
    sc.ico(V(0.08, -0.165, NZ - 0.01), (0.05, 0.035, 0.045), SCARF, sub=1, j=0.006)

    def ball_out(p):
        q = p - BC
        return V(q.x / BR[0] ** 2, q.y / BR[1] ** 2, q.z / BR[2] ** 2)

    tail = [V(0.09, -0.19, 0.69), V(0.115, -0.25, 0.62), V(0.135, -0.3, 0.52), V(0.14, -0.315, 0.42),
            V(0.15, -0.31, 0.33)]
    tail_w = [0.045, 0.05, 0.052, 0.054, 0.055]

    def tail_fm(i, k):
        return SCARFC if i in (1, 3) else SCARF

    strip(sc, tail, tail_w, 0.012, ball_out, SCARF, fm=tail_fm, j=0.003)
    # second, shorter tail tucked behind
    strip(sc, [V(0.15, -0.14, 0.69), V(0.21, -0.19, 0.62), V(0.245, -0.2, 0.54)], [0.04, 0.042, 0.042], 0.011,
          ball_out, SCARFD, j=0.003)
    # fringe
    end = tail[-1]
    for f in range(4):
        x = end.x + (f - 1.5) * 0.026
        sc.bar(V(x, end.y, end.z + 0.01), V(x + 0.004, end.y - 0.004, end.z - 0.055), 0.0065, SCARF, sides=3, j=0.002)
    # icicles hanging off the scarf
    for k, (a, L) in enumerate(((rad(-60), 0.07), (rad(-130), 0.05), (rad(-20), 0.045), (rad(200), 0.06),
                                (rad(160), 0.04))):
        p = V(math.cos(a) * 0.16, math.sin(a) * 0.155, NZ - 0.04)
        sc.cone(p, p + V(0, 0, -L), 0.013, ICE, sides=4, j=0.001)
    sc.cone(V(0.14, -0.315, 0.275), V(0.142, -0.317, 0.21), 0.012, ICE, sides=4, j=0.001)

    # --- head ------------------------------------------------------------------
    HC, HR = V(0, -0.005, 0.86), (0.2, 0.19, 0.19)
    hd = Part('Head', (0, 0, NZ), body, jit=0.008)
    vv = hd.ico(HC, HR, SNOW, sub=2)
    lumpy(hd, vv, HC, 0.025)
    shade(hd, vv, SNOWB, lambda n, c: n.z < -0.45 or (n.y > 0.6 and random.random() < 0.5)
          or random.random() < 0.07)

    def head_surf(x, z, inset=0.0):
        d = 1 - (x / HR[0]) ** 2 - ((z - HC.z) / HR[2]) ** 2
        return V(x, HC.y - HR[1] * math.sqrt(max(0.0, d)) + inset, z)

    for s in (1, -1):
        p = head_surf(0.072 * s, 0.9, 0.012)
        hd.ico(p, (0.036, 0.024, 0.036), COAL, sub=1, rot=(0, 0, rad(15 * s)), j=0.006)
        hd.ico(p + V(0.003 * s, -0.019, 0.004), (0.015, 0.008, 0.015), EYE, sub=1, j=0.001)
        # frosty brow lump
        hd.ico(head_surf(0.075 * s, 0.95, 0.008), (0.04, 0.018, 0.014), SNOW, sub=1, rot=(0, rad(-12 * s), 0),
               j=0.004)
    # coal-dot smile
    for k in range(5):
        x = (k - 2) * 0.03
        z = 0.795 + 0.008 * (k - 2) ** 2
        hd.ico(head_surf(x, z, 0.004), 0.012, COAL, sub=1, j=0.003)
    # frost-whitened carrot nose, drooping a little
    nb = head_surf(0.0, 0.858, 0.02)
    nose = [nb, nb + V(0.004, -0.07, -0.006), nb + V(0.01, -0.13, -0.022), nb + V(0.014, -0.16, -0.04)]
    hd.loft(nose, [0.03, 0.022, 0.012, 0.0], CAR, sides=5,
            fm=lambda i, k: SNOW if (i == 2 and int(k) % 2 == 0) else CAR, j=0.002)
    hd.ico(nb + V(0, 0.005, 0), (0.04, 0.02, 0.035), SNOW, sub=1, j=0.005)

    # --- hat: a small upturned tin bucket, tilted back-left ----------------
    HT = V(0.02, 0.01, 1.02)
    hat = Part('Hat', HT, hd, jit=0.004)
    hv = hat.lathe([(1.0, 0.0), (1.0, 0.115), (1.015, 0.128), (1.03, 0.122), (1.135, 0.095), (1.145, 0.09),
                    (1.145, 0.0)], TIN, sides=10, center=(0.02, 0.01, 0),
                   fm=lambda i, k: TIND if i in (1, 2) else TIN, cap0=False, cap1=False)
    hat.xf(hv, Euler((rad(14), rad(-12), 0)).to_matrix(), center=HT)
    # handle loop lying on the side
    tv = hat.torus(V(0.02, 0.01, 1.04), 0.13, 0.007, TIND, axis='X', segs=10, sides=3, sa=1.0, sb=0.8)
    hat.xf(tv, Euler((rad(14), rad(-12), 0)).to_matrix(), center=HT)
    tv = hat.ico(V(0.02, -0.06, 1.12), (0.03, 0.02, 0.02), TIND, sub=1, j=0.006)   # dent
    hat.xf(tv, Euler((rad(14), rad(-12), 0)).to_matrix(), center=HT)
    # snow sitting on the bucket bottom
    tv = hat.ico(V(0.02, 0.01, 1.15), (0.08, 0.08, 0.028), SNOW, sub=1, j=0.008)
    hat.xf(tv, Euler((rad(14), rad(-12), 0)).to_matrix(), center=HT)
    tv = hat.cone(V(-0.09, 0.0, 1.03), V(-0.09, 0.0, 0.97), 0.01, ICE, sides=4, j=0.001)
    hat.xf(tv, Euler((rad(14), rad(-12), 0)).to_matrix(), center=HT)


# ============================================================================
# wax01 - 烛泪 candle tears
# ============================================================================
WAX_PROF = [(0.02, 0.29), (0.05, 0.255), (0.10, 0.205), (0.17, 0.165), (0.25, 0.14), (0.33, 0.128),
            (0.41, 0.123), (0.49, 0.12), (0.57, 0.118), (0.65, 0.116), (0.72, 0.113), (0.77, 0.104),
            (0.8, 0.08), (0.825, 0.045)]


def m_wax01():
    WAX = mat('WaxCream', '#efe3c4', rough=0.35)
    DRIP = mat('WaxDripWarm', '#e7c98f', rough=0.3)
    PINK = mat('CandleStripePink', '#d98aa0', rough=0.35)
    PINKD = mat('DoilyPinkDark', '#c4768c', rough=0.6)
    PAPER = mat('DoilyPaper', '#f1d7dc', rough=0.7)
    DENT = mat('EyeDentDark', '#3a2620', rough=0.5)
    GLOW = mat('EyeGlowWarm', '#ffb35a', emit=3.0)
    WICK = mat('WickBurnt', '#1c1714', rough=0.9)
    SOOT = mat('SootRing', '#6b5a48', rough=0.7)
    HAIR = mat('WaxHairAmber', '#dfb57c', rough=0.32)
    POOL = mat('WaxPoolAmber', '#d6ab6c', rough=0.3)

    NS = 14

    def r_at(z):
        return interp(WAX_PROF, z)

    body = Part('Body', (0, 0, 0.3), None, jit=0.004)
    # puddle on the floor
    pud_r = [1.0 + 0.14 * math.sin(3 * k * 2 * pi / 16 + 0.7) + 0.08 * math.sin(5 * k * 2 * pi / 16)
             for k in range(16)]

    def pud(i, k, t, p):
        f = pud_r[k] if i in (1, 2) else 1.0
        return V(p.x * f, p.y * f, p.z)

    body.lathe([(0.0, 0.0), (0.0, 0.36), (0.014, 0.35), (0.022, 0.3)], POOL, sides=16, pfn=pud, cap1=True,
               j=0.003)

    # candle column: folds in the melted skirt, the hem shading into warmer melted wax
    def col_pfn(i, k, t, p):
        z = p.z
        if z < 0.3:
            f = 1.0 + 0.07 * math.sin(5 * t + 0.4) * (0.3 - z) / 0.3 + 0.03 * math.sin(9 * t)
            return V(p.x * f, p.y * f, z)
        return p

    body.lathe(WAX_PROF, WAX, sides=NS, pfn=col_pfn, fm=lambda i, k: POOL if i < 1 else (DRIP if i < 3 else WAX),
               cap0=False, cap1=True, phase=0.1)

    # birthday-candle spiral stripe: a raised ribbon wound up the straight part
    def radial(p):
        return V(p.x, p.y, 0)

    for ph in (0.0, pi):
        hel = []
        NH = 22
        for i in range(NH + 1):
            t = i / NH
            z = lerp(0.27, 0.755, t)
            a = ph + 2 * pi * 1.6 * t + 0.4
            r = r_at(z) + 0.002
            hel.append(V(math.cos(a) * r, math.sin(a) * r, z))
        strip(body, hel, [0.022] * (NH + 1), 0.004, radial, PINK, j=0.0015)

    # drips running down the column and over the skirt: thin where they start, a fat bead at the end
    drips = [(rad(-70), 0.78, 0.36, 0.02), (rad(-118), 0.74, 0.5, 0.017), (rad(-28), 0.62, 0.2, 0.019),
             (rad(-150), 0.5, 0.13, 0.022), (rad(25), 0.78, 0.4, 0.018), (rad(160), 0.77, 0.25, 0.021),
             (rad(100), 0.66, 0.42, 0.017)]
    for a, z0, z1, w in drips:
        pts, rr = [], []
        for i in range(5):
            t = i / 4
            z = lerp(z0, z1, t)
            aa = a + 0.05 * math.sin(t * 5)
            rw = w * (0.35 + 0.65 * t)
            r = r_at(z) * (1.0 + (0.06 * (0.3 - z) / 0.3 if z < 0.3 else 0)) + rw * 0.25
            pts.append(V(math.cos(aa) * r, math.sin(aa) * r, z))
            rr.append((rw, rw * 0.55))
        # elliptical section flattened against the candle
        body.loft(pts, rr, DRIP, sides=5, j=0.0015)
        e = pts[-1]
        body.ico(e + V(math.cos(a), math.sin(a), 0) * 0.004 + V(0, 0, -0.008), (w * 1.25, w * 1.0, w * 1.4), DRIP,
                 sub=1, j=0.0015)
    # shoulder rim of re-melted wax
    body.torus(V(0, 0, 0.775), 0.105, 0.02, DRIP, axis='Z', segs=12, sides=4)

    # paper birthday-cake doily collar: pleated, scalloped, two layers
    def pleat(i, k, t, p):
        if i == 0:
            return p
        f = 1.0 if k % 2 == 0 else 0.86
        q = V(p.x * f, p.y * f, p.z + (0.012 if k % 2 == 0 else -0.006) * (i == 2))
        return q

    body.lathe([(0.835, 0.06), (0.815, 0.13), (0.79, 0.19)], PAPER, sides=20, pfn=pleat, cap0=False, cap1=False,
               fm=lambda i, k: PINK if int(k) % 2 == 0 else PAPER, j=0.002)
    body.lathe([(0.845, 0.05), (0.83, 0.1), (0.815, 0.14)], PAPER, sides=14, pfn=pleat, cap0=False, cap1=False,
               phase=0.2, fm=lambda i, k: PAPER if int(k) % 2 == 0 else PINKD, j=0.002)

    # --- legs: little wax feet peeking out from the melted skirt -----------
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        Hp = V(0.07 * s, 0.0, 0.3)
        leg = Part(nm, Hp, body, jit=0.003)
        leg.loft([Hp + V(0, 0, 0.02), V(0.075 * s, -0.06, 0.16), V(0.08 * s, -0.12, 0.05)], [0.05, 0.045, 0.04],
                 WAX, sides=6)
        leg.ico(V(0.085 * s, -0.2, 0.035), (0.055, 0.09, 0.038), WAX, sub=1, j=0.003)
        for v in leg.ico(V(0.085 * s, -0.27, 0.03), (0.035, 0.03, 0.026), DRIP, sub=1, j=0.002):
            v.co.z = max(v.co.z, 0.0)

    # --- thin wax arms with drip fingers --------------------------------------
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.11 * s, -0.005, 0.75)
        E = V(0.17 * s, -0.025, 0.6)
        W = V(0.2 * s, -0.05, 0.47)
        arm = Part(nm, S, body, jit=0.003)
        arm.loft([S + V(-0.03 * s, 0, 0.01), S, E, W], [0.032, 0.028, 0.022, 0.02], WAX, sides=6)
        arm.loft([E + V(0.004 * s, 0, 0.03), E + V(0.006 * s, 0, -0.03)], [0.026, 0.024], DRIP, sides=6, j=0.002)
        arm.ico(W + V(0.004 * s, -0.006, -0.02), (0.028, 0.024, 0.032), WAX, sub=1, j=0.002)
        d = (W - E).normalized()
        for f, (ox, oy, L) in enumerate(((0.012, -0.016, 0.075), (-0.012, -0.012, 0.09), (0.016, 0.01, 0.06),
                                         (-0.01, 0.012, 0.05))):
            b = W + V(ox * s, oy, -0.03)
            m = b + V(ox * 0.3 * s, oy * 0.2, -L * 0.6)
            e = b + V(ox * 0.4 * s, oy * 0.3, -L)
            arm.loft([b, m, e], [0.009, 0.0065, 0.004], DRIP if f % 2 else WAX, sides=4, j=0.001)
            arm.ico(e, 0.0085, DRIP, sub=1, j=0.001)

    # --- head: smooth wax face, melted bob, burnt wick ----------------------
    HC, HR = V(0, -0.005, 0.955), (0.118, 0.11, 0.122)
    hd = Part('Head', (0, 0, 0.83), body, jit=0.0025)
    hd.lathe([(0.82, 0.045), (0.86, 0.04)], WAX, sides=8, cap0=False, cap1=False)
    hd.ico(HC, HR, WAX, sub=2)
    hd.ico(V(0, -0.04, 0.89), (0.07, 0.06, 0.05), WAX, sub=1, j=0.002)    # chin / cheeks

    def face(x, z, inset=0.0):
        d = 1 - (x / HR[0]) ** 2 - ((z - HC.z) / HR[2]) ** 2
        return V(x, HC.y - HR[1] * math.sqrt(max(0.0, d)) + inset, z)

    for s in (1, -1):
        p = face(0.042 * s, 0.955, 0.01)
        hd.ico(p, (0.022, 0.012, 0.027), DENT, sub=1, rot=(0, rad(8 * s), 0), j=0.001)
        hd.ico(p + V(0, -0.009, -0.004), (0.009, 0.005, 0.011), GLOW, sub=1, j=0.0)
        # a wax tear rolling from each eye
        t0 = face(0.046 * s, 0.928, -0.002)
        hd.loft([t0, face(0.05 * s, 0.9, -0.004), face(0.052 * s, 0.88, -0.004)], [0.006, 0.007, 0.0], DRIP, sides=4,
                j=0.0)
        hd.ico(face(0.052 * s, 0.882, -0.006), 0.009, DRIP, sub=1, j=0.0)
    hd.ico(face(0.0, 0.902, 0.004), (0.012, 0.005, 0.005), DENT, sub=1, j=0.0)   # tiny mouth

    # melted bob: a cap over the crown, then one drippy sheet round the sides and back (face left open)
    cap = hd.ico(HC + V(0, 0.012, 0.028), (HR[0] * 1.08, HR[1] * 1.1, HR[2] * 1.02), HAIR, sub=2, j=0.002)
    for v in cap:
        q = v.co - HC
        if q.y < -0.04 and q.z < 0.075:                 # cut the face open (fringe line)
            v.co.z = HC.z + 0.075 + (q.z - 0.075) * 0.15
            v.co.y = HC.y + q.y * 0.92
        elif q.z < -0.02:                               # pull the back/sides down into a bob
            v.co.z = HC.z - 0.02 + (q.z + 0.02) * 1.4
    NK = 15
    rows = [[], [], []]
    ends = []
    for k in range(NK):
        a = pi / 2 + rad(-128 + 256 * k / (NK - 1))     # centred on the back (+Y)
        d = V(math.cos(a) * HR[0], math.sin(a) * HR[1], 0)
        drip = (0.045 + 0.02 * ((k * 7) % 3) / 2) if k % 2 == 0 else 0.0
        edge = k in (0, NK - 1)
        rows[0].append(HC + d * 1.1 + V(0, 0.012, 0.03))
        rows[1].append(HC + d * (1.16 if not edge else 1.1) + V(0, 0.012, -0.045))
        rows[2].append(HC + d * 1.08 + V(0, 0.012, -0.075 - drip - (0.0 if not edge else -0.02)))
        if drip > 0.05:
            ends.append(rows[2][-1])
    hd.rings(rows, HAIR, closed=False, j=0.003)
    for e in ends:
        hd.ico(e + V(0, 0, 0.004), 0.016, HAIR, sub=1, j=0.001)
    # fringe drips over the forehead
    for x, L in ((-0.06, 0.035), (-0.02, 0.05), (0.025, 0.03), (0.065, 0.045)):
        b = face(x, 1.03, -0.012)
        hd.loft([b, b + V(0, -0.004, -L)], [(0.016, 0.01), (0.009, 0.006)], HAIR, sides=4, j=0.001)
        hd.ico(b + V(0, -0.004, -L), 0.0095, HAIR, sub=1, j=0.0)

    # candle top: soot ring round where the wick stands
    hd.lathe([(1.072, 0.045), (1.08, 0.03), (1.083, 0.0)], SOOT, sides=8, cap0=False, center=(0, 0.005, 0), j=0.002)
    WT = V(0, 0.005, 1.08)
    wk = Part('Wick', WT, hd, jit=0.0015)
    wpts = [WT + V(0, 0, -0.01), WT + V(0.003, 0, 0.03), WT + V(0.012, -0.004, 0.058), WT + V(0.03, -0.012, 0.075),
            WT + V(0.045, -0.02, 0.068), WT + V(0.048, -0.022, 0.052)]
    wk.loft(wpts, [0.009, 0.0085, 0.008, 0.007, 0.006, 0.004], WICK, sides=5)
    wk.ico(wpts[-1], 0.007, WICK, sub=1, j=0.001)


HEROES2 = {'frost01': m_frost01, 'wax01': m_wax01}
HEROES2_PARTS = {
    'frost01': ['Body', 'Head', 'Hat', 'Scarf', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'wax01': ['Body', 'Head', 'Wick', 'ArmL', 'ArmR', 'LegL', 'LegR'],
}
MODELS.update(HEROES2)
REQUIRED.update(HEROES2_PARTS)


# ============================================================================
# grass01 - 种子娃娃 the seed doll (策划案 20 §4.3)
# a fat bean that cracked open on its own: root feet, root arms, a sprout on its head,
# and the kindergarten plant label still stuck in the soil next to it
# ============================================================================
def m_grass01():
    BEAN = mat('BeanSkin', '#b08a5a', rough=0.7)
    BEAND = mat('BeanSkinDark', '#7f5f3c', rough=0.7)
    INNER = mat('BeanInnerGreen', '#b9d98a', rough=0.6)
    ROOT = mat('RootPale', '#d8c7a0')
    ROOTD = mat('RootDark', '#9c8460')
    SOIL = mat('SoilClump', '#3d2c22', rough=0.95)
    LEAF = mat('LeafBright', '#7ccf4e', rough=0.6)
    LEAFD = mat('LeafDark', '#4f9a35', rough=0.6)
    EYE = mat('BeadEye', '#1d1712', rough=0.3)
    GLINT = mat('EyeGlint', '#fff6dc', emit=1.5)
    STICK = mat('PopsicleStick', '#e4cf9c')
    INK = mat('MarkerInk', '#3a5fb0')

    # --- body: the lower half of the bean, kidney shaped, with the crack showing green
    BC = V(0, 0, 0.3)
    body = Part('Body', (0, 0, 0.18), None, jit=0.01)
    prof = [(0.07, 0.0), (0.09, 0.12), (0.14, 0.2), (0.22, 0.25), (0.32, 0.265), (0.42, 0.25), (0.5, 0.22)]
    def kidney(i, k, t, p):
        # pinch the back a little (kidney bean) and flatten the sides
        q = V(p.x * 0.92, p.y, p.z)
        if q.y > 0.05:
            q.y -= 0.035 * math.sin(min(1.0, (p.z - 0.07) / 0.43) * pi)
        return q
    vv = body.lathe(prof, BEAN, sides=12, pfn=kidney, cap1=False)
    shade(body, vv, BEAND, lambda n, c: n.z < -0.4 or random.random() < 0.12)
    # the crack down the front: a jagged green seam
    pts = [V(0.02, -0.27, 0.47), V(-0.03, -0.27, 0.4), V(0.025, -0.272, 0.33), V(-0.02, -0.265, 0.26),
           V(0.015, -0.25, 0.19)]
    body.loft(pts, [0.03, 0.035, 0.03, 0.022, 0.01], INNER, sides=4, j=0.003)
    # clods of soil stuck to the skin
    for p, r in ((V(0.18, -0.12, 0.14), 0.035), (V(-0.2, 0.05, 0.2), 0.03), (V(0.1, 0.2, 0.12), 0.04)):
        body.ico(p, (r, r, r * 0.7), SOIL, sub=1, j=0.008)

    # --- legs: root feet that spread over the floor
    for s, nm in ((1, 'LegL'), (-1, 'LegR')):
        H = V(0.1 * s, -0.02, 0.1)
        leg = Part(nm, H, body, jit=0.004)
        leg.loft([H, H + V(0.03 * s, -0.03, -0.06), H + V(0.06 * s, -0.08, -0.095)], [0.045, 0.035, 0.02], ROOT, sides=5)
        foot = H + V(0.06 * s, -0.08, -0.095)
        for a in (-0.6, 0.0, 0.6):
            d = V(math.sin(a) * s * 0.9 + 0.15 * s, -math.cos(a), 0).normalized()
            leg.loft([foot, foot + d * 0.06 + V(0, 0, -0.002), foot + d * 0.11 + V(0, 0, 0.004)], [0.016, 0.011, 0.0],
                     ROOTD if a == 0.0 else ROOT, sides=4, j=0.002)

    # --- arms: thin pale roots with rootlets, held out a little
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.23 * s, -0.04, 0.36)
        arm = Part(nm, S, body, jit=0.003)
        pts = [S + V(-0.03 * s, 0, 0.01), S, S + V(0.08 * s, -0.04, -0.06), S + V(0.12 * s, -0.08, -0.13)]
        arm.loft(pts, [0.03, 0.028, 0.02, 0.01], ROOT, sides=5)
        for t, off in ((0.55, V(0.03 * s, 0.0, -0.04)), (0.8, V(-0.01 * s, -0.04, -0.03))):
            p = pts[1].lerp(pts[3], t)
            arm.loft([p, p + off, p + off * 1.6 + V(0, 0, -0.01)], [0.008, 0.005, 0.0], ROOTD, sides=3, j=0.001)

    # --- head: the top of the bean, with a face, nodding on the crack
    hd = Part('Head', (0, 0, 0.5), body, jit=0.009)
    hprof = [(0.48, 0.22), (0.56, 0.24), (0.65, 0.23), (0.72, 0.19), (0.77, 0.12), (0.795, 0.0)]
    vv = hd.lathe(hprof, BEAN, sides=12, pfn=kidney, cap0=True)
    shade(hd, vv, BEAND, lambda n, c: n.y > 0.6 or random.random() < 0.08)
    # jagged crack rim between head and body (the seed coat split)
    for k in range(10):
        a = 2 * pi * k / 10 + 0.2
        p = V(math.cos(a) * 0.205, math.sin(a) * 0.235, 0.49)
        hd.cone(p, p + V(math.cos(a) * 0.01, math.sin(a) * 0.01, -0.035 - 0.02 * (k % 2)), 0.02, BEAN, sides=3, j=0.003)
    # face: two big bead eyes with glints, tiny mouth
    for s in (1, -1):
        e = V(0.075 * s, -0.215, 0.63)
        hd.ico(e, (0.036, 0.024, 0.044), EYE, sub=1, j=0.0)
        hd.ico(e + V(0.012 * s, -0.02, 0.015), 0.009, GLINT, sub=1, j=0.0)
    hd.bar(V(-0.02, -0.228, 0.56), V(0.02, -0.228, 0.555), 0.006, EYE, sides=3, j=0.0)

    # --- sprout: a stem and two cotyledon leaves, the wobbly part
    SP = V(0.0, 0.01, 0.79)
    sp = Part('Sprout', SP, hd, jit=0.003)
    stem = [SP, SP + V(0.01, -0.01, 0.06), SP + V(-0.005, -0.02, 0.12), SP + V(0.0, -0.02, 0.16)]
    sp.loft(stem, [0.016, 0.014, 0.012, 0.01], LEAFD, sides=5)
    top = stem[-1]
    for s in (1, -1):
        b = top + V(0.005 * s, 0, 0)
        rows = []
        for i in range(6):
            t = i / 5
            w = 0.045 * math.sin(t * pi) + 0.004
            c = b + V(0.13 * t * s, -0.02 * t, 0.05 * math.sin(t * pi * 0.9) - 0.02 * t)
            rows.append([c + V(0, -w, 0.004), c + V(0, w, 0.004)])
        sp.rings(rows, LEAF, closed=False, j=0.002)
        for i in range(5):
            sp.bar(rows[i][0].lerp(rows[i][1], 0.5) + V(0, 0, 0.004), rows[i + 1][0].lerp(rows[i + 1][1], 0.5) + V(0, 0, 0.004),
                   0.003, LEAFD, sides=3, j=0.0)

    # --- the plant label stuck in the soil beside it (kindergarten name tag)
    L0 = V(0.3, 0.06, 0.0)
    body.box(L0 + V(0, 0, 0.14), (0.05, 0.012, 0.28), STICK, rot=(0, rad(-12), 0), j=0.002)
    body.box(L0 + V(-0.02, -0.008, 0.21), (0.03, 0.004, 0.05), INK, rot=(0, rad(-12), 0), j=0.0)
    body.ico(L0 + V(0, 0, 0.01), (0.06, 0.05, 0.025), SOIL, sub=1, j=0.008)


# ============================================================================
# wind01 - 纸风车 the paper pinwheel (策划案 20 §4.4)
# a chopstick with a folded-paper dress, a button face at the hub and four curled
# blades with crayon stars; it floats, trailing a paper streamer
# ============================================================================
def m_wind01():
    STICK = mat('ChopstickWood', '#c9a46c')
    STICKD = mat('ChopstickTip', '#8a6a42')
    PAPER = mat('PaperCream', '#efe6d2', rough=0.9)
    PAPERS = mat('PaperShade', '#cfc4ad', rough=0.9)
    RED = mat('PaperRed', '#d9574a', rough=0.9)
    YEL = mat('PaperYellow', '#e8c74a', rough=0.9)
    BLU = mat('PaperBlue', '#5a8fd6', rough=0.9)
    GRN = mat('PaperGreen', '#6dbb6a', rough=0.9)
    STAR = mat('CrayonStar', '#fff3a8', emit=0.6)
    PIN = mat('PinBrass', '#c8a24a', rough=0.35)
    INK = mat('PencilInk', '#2b2a33')
    RIB = mat('StreamerPink', '#e58fb0', rough=0.9)

    # --- body: the chopstick + a folded paper dress (8 pleats)
    body = Part('Body', (0, 0, 0.45), None, jit=0.004)
    body.loft([V(0, 0, 0.12), V(0, 0, 0.5), V(0, 0, 0.86)], [0.018, 0.02, 0.02], STICK, sides=6)
    body.cone(V(0, 0, 0.13), V(0, 0, 0.06), 0.018, STICKD, sides=6, j=0.001)
    N = 8
    top, bot = 0.72, 0.34
    for k in range(N):
        a0 = 2 * pi * k / N
        a1 = 2 * pi * (k + 1) / N
        am = (a0 + a1) / 2
        r0, r1 = 0.05, 0.19
        p = [V(math.cos(a0) * r0, math.sin(a0) * r0, top), V(math.cos(am) * (r0 + 0.012), math.sin(am) * (r0 + 0.012), top),
             V(math.cos(a1) * r0, math.sin(a1) * r0, top)]
        q = [V(math.cos(a0) * r1, math.sin(a0) * r1, bot), V(math.cos(am) * (r1 + 0.04), math.sin(am) * (r1 + 0.04), bot + 0.02),
             V(math.cos(a1) * r1, math.sin(a1) * r1, bot)]
        body.rings([p, q], PAPER if k % 2 else PAPERS, closed=False, j=0.003)
    # paper collar
    body.lathe([(0.72, 0.05), (0.74, 0.075), (0.75, 0.06)], PAPER, sides=8, j=0.002)

    # --- head: round paper button face at the top of the stick
    HC = V(0, -0.02, 0.92)
    hd = Part('Head', (0, 0, 0.86), body, jit=0.003)
    hd.lathe([(0.84, 0.0), (0.86, 0.1), (0.95, 0.12), (1.02, 0.1), (1.05, 0.0)], PAPER, sides=10, center=(0, 0, 0))
    for s in (1, -1):
        hd.ico(V(0.04 * s, -0.115, 0.96), (0.014, 0.008, 0.022), INK, sub=1, j=0.0)
    hd.bar(V(-0.025, -0.118, 0.9), V(0.025, -0.118, 0.9), 0.005, INK, sides=3, j=0.0)
    # cheek dots
    for s in (1, -1):
        hd.disc(V(0.07 * s, -0.112, 0.92), V(0, -1, 0), 0.014, RED, sides=6, j=0.0)

    # --- wheel: four curled blades pinned behind the head like a halo (spins about the front axis)
    W = V(0, 0.07, 0.99)
    wh = Part('Wheel', W, hd, jit=0.002)
    wh.loft([V(0, 0.0, 0.97), W + V(0, 0.02, 0)], [0.012, 0.012], PIN, sides=5)
    wh.ico(W + V(0, 0.025, 0), 0.025, PIN, sub=1, j=0.0)
    cols = (RED, YEL, BLU, GRN)
    for k in range(4):
        a = pi / 4 + k * pi / 2
        u = V(math.cos(a), 0, math.sin(a))          # blade direction in the X-Z plane (front = -Y)
        n = V(-math.sin(a), 0, math.cos(a))          # sideways in the plane
        rows = []
        for i in range(6):
            t = i / 5
            r = 0.03 + 0.27 * t
            w = 0.02 + 0.15 * t                     # classic pinwheel blade: widens toward the tip
            curl = -0.07 * t * t                    # the leading corner curls forward
            c = W + u * r
            rows.append([c + V(0, 0.004, 0), c + n * w + V(0, curl, 0)])
        wh.rings(rows, cols[k], closed=False, j=0.002)
        # back side of the blade (paper has two faces)
        wh.rings([[q + V(0, 0.006, 0) for q in reversed(rw)] for rw in rows], PAPERS, closed=False, j=0.002)
        # crayon star on each blade
        sc = W + u * 0.2 + n * 0.08 + V(0, -0.01, 0)
        star = []
        for i in range(10):
            ang = 2 * pi * i / 10
            rr = 0.032 if i % 2 == 0 else 0.014
            star.append(sc + u * (math.cos(ang) * rr) + n * (math.sin(ang) * rr))
        wh.rings([star], STAR, closed=True, cap1=True, j=0.0)

    # --- arms: accordion-folded paper strips (one continuous ribbon)
    for s, nm in ((1, 'ArmL'), (-1, 'ArmR')):
        S = V(0.06 * s, -0.01, 0.7)
        arm = Part(nm, S, body, jit=0.002)
        rows = []
        for i in range(9):
            t = i / 8
            c = S + V(0.2 * t * s, -0.05 * t, -0.2 * t) + V(0, 0.025 if i % 2 else -0.025, 0)
            rows.append([c + V(0, 0, 0.028), c + V(0, 0, -0.028)])
        arm.rings(rows, PAPER, closed=False, j=0.0)
        arm.rings([list(reversed(rw)) for rw in rows], PAPERS, closed=False, j=0.0)
        arm.ico(rows[-1][0].lerp(rows[-1][1], 0.5) + V(0.015 * s, 0, -0.01), 0.028, PAPER, sub=1, j=0.002)

    # --- tail: a pink paper streamer hanging from the bottom of the stick
    T = V(0, 0, 0.12)
    tl = Part('Tail', T, body, jit=0.002)
    rows = []
    for i in range(8):
        t = i / 7
        c = T + V(0.05 * math.sin(t * 5), 0.08 * t + 0.03 * math.sin(t * 7), -0.11 * t)
        rows.append([c + V(-0.03, 0, 0), c + V(0.03, 0, 0)])
    tl.rings(rows, RIB, closed=False, j=0.002)
    tl.rings([list(reversed(rw)) for rw in rows], RIB, closed=False, j=0.002)


HEROES2.update({'grass01': m_grass01, 'wind01': m_wind01})
HEROES2_PARTS.update({
    'grass01': ['Body', 'Head', 'Sprout', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'wind01': ['Body', 'Head', 'Wheel', 'ArmL', 'ArmR', 'Tail'],
})
MODELS.update(HEROES2)
REQUIRED.update(HEROES2_PARTS)


# ============================================================================
# train01 - 铁皮小火车 the wind-up tin train (batch C)
# ============================================================================
def m_train01():
    TIN = mat('TinRed', '#c8463c', rough=0.45)
    TIND = mat('TinRedDark', '#8e2c27', rough=0.5)
    BLUE = mat('TinBlue', '#3f6fb3', rough=0.45)
    BRASS = mat('TinBrass', '#d6b04e', rough=0.3)
    BLACK = mat('TinBlack', '#2a2a30', rough=0.5)
    FACE = mat('TinFace', '#f1e7d0', rough=0.6)
    INK = mat('TinInk', '#22212a')
    CHEEK = mat('TinCheek', '#e98a8a', rough=0.6)
    SOLD = mat('TinSoldierRed', '#b8333a', rough=0.5)
    SKIN = mat('TinSoldierSkin', '#f0c9a0', rough=0.6)
    HAT = mat('TinSoldierHat', '#24242c', rough=0.5)

    body = Part('Body', (0, 0, 0.12), None, jit=0.002)
    # chassis + footplate
    body.box(V(0, 0.02, 0.13), (0.34, 0.74, 0.07), BLACK, j=0.0)
    body.box(V(0, 0.02, 0.18), (0.38, 0.78, 0.03), TIND, j=0.0)
    # boiler (along -Y) with brass bands
    body.loft([V(0, -0.36, 0.34), V(0, -0.12, 0.34), V(0, 0.12, 0.34)], [0.15, 0.155, 0.15], TIN, sides=12, phase=pi / 12)
    for y in (-0.3, -0.12, 0.06):
        body.loft([V(0, y - 0.012, 0.34), V(0, y + 0.012, 0.34)], [0.163, 0.163], BRASS, sides=12, phase=pi / 12, j=0.0)
    # dome on top of the boiler
    body.lathe([(0.47, 0.055), (0.52, 0.05), (0.55, 0.03), (0.565, 0.0)], BRASS, sides=8, center=(0, -0.05, 0))
    # cab
    body.box(V(0, 0.24, 0.38), (0.34, 0.26, 0.4), BLUE, j=0.0)
    body.box(V(0, 0.24, 0.6), (0.4, 0.32, 0.04), TIND, j=0.0)
    for sx in (1, -1):
        body.box(V(0.172 * sx, 0.24, 0.45), (0.01, 0.14, 0.12), BLACK, j=0.0)     # cab windows
    # cowcatcher
    body.rings([[V(-0.15, -0.4, 0.17), V(0.15, -0.4, 0.17)], [V(-0.12, -0.5, 0.1), V(0.12, -0.5, 0.1)]], BRASS, closed=False, j=0.0)
    body.rings([[V(0.12, -0.5, 0.1), V(-0.12, -0.5, 0.1)], [V(0.15, -0.4, 0.17), V(-0.15, -0.4, 0.17)]], BRASS, closed=False, j=0.0)
    # face on the smokebox door
    body.disc(V(0, -0.365, 0.34), V(0, -1, 0), 0.13, FACE, sides=12, j=0.0)
    for sx in (1, -1):
        body.ico(V(0.045 * sx, -0.372, 0.37), (0.018, 0.008, 0.026), INK, sub=1, j=0.0)
        body.disc(V(0.085 * sx, -0.368, 0.31), V(0, -1, 0), 0.016, CHEEK, sides=6, j=0.0)
    body.bar(V(-0.03, -0.372, 0.3), V(0.03, -0.372, 0.3), 0.006, INK, sides=3, j=0.0)
    body.ico(V(0, -0.38, 0.235), 0.02, BRASS, sub=1, j=0.0)     # headlamp

    # chimney (puffs when idle)
    ch = Part('Chimney', (0, -0.25, 0.48), body, jit=0.002)
    ch.lathe([(0.46, 0.045), (0.56, 0.04), (0.62, 0.065), (0.66, 0.07), (0.665, 0.0)], BLACK, sides=8, center=(0, -0.25, 0))
    ch.lathe([(0.66, 0.06), (0.661, 0.0)], TIND, sides=8, center=(0, -0.25, 0))

    # wind-up key at the back of the cab (turns about the Y axis)
    K = V(0, 0.38, 0.42)
    key = Part('Key', K, body, jit=0.002)
    key.loft([V(0, 0.36, 0.42), V(0, 0.44, 0.42)], [0.015, 0.015], BRASS, sides=6)
    for sx in (1, -1):
        key.torus(V(0.06 * sx, 0.45, 0.42), 0.05, 0.012, BRASS, axis='Y', segs=10, sides=4)

    # four wheels (each spins about X)
    i = 0
    for y in (-0.22, 0.2):
        for sx in (1, -1):
            i += 1
            c = V(0.18 * sx, y, 0.1)
            w = Part('Wheel_%d' % i, c, body, jit=0.0)
            w.loft([c + V(-0.025, 0, 0), c + V(0.025, 0, 0)], [0.1, 0.1], TIND, sides=10)
            w.disc(c + V(0.027 * sx, 0, 0), V(sx, 0, 0), 0.06, BRASS, sides=8, j=0.0)
            w.box(c + V(0.03 * sx, 0, 0.05), (0.012, 0.02, 0.1), BLACK, j=0.0)      # spoke shows the spin

    # a tin soldier in the cab, peeking out (bobs)
    S = V(0, 0.24, 0.62)
    so = Part('Soldier', S, body, jit=0.002)
    so.loft([V(0, 0.24, 0.58), V(0, 0.24, 0.68)], [0.045, 0.04], SOLD, sides=8)
    so.ico(V(0, 0.24, 0.72), 0.04, SKIN, sub=1, j=0.0)
    so.loft([V(0, 0.24, 0.75), V(0, 0.24, 0.84)], [0.038, 0.034], HAT, sides=8)
    for sx in (1, -1):
        so.ico(V(0.015 * sx, 0.2, 0.725), 0.006, INK, sub=1, j=0.0)


# ============================================================================
# bubble01 - 泡泡 the biggest soap bubble (batch C)
# ============================================================================
def m_bubble01():
    FILM = mat('BubbleFilm', '#cfeaff', alpha=0.42, rough=0.05)
    PINK = mat('BubblePink', '#f7b6dc', alpha=0.5, rough=0.05)
    GOLD = mat('BubbleGold', '#ffe79a', alpha=0.5, rough=0.05)
    SHINE = mat('BubbleShine', '#ffffff', emit=0.8)
    INK = mat('BubbleInk', '#26304a')
    WAND = mat('WandPink', '#ea6aa8', rough=0.4)
    CAP = mat('BottleCap', '#5fb7e6', rough=0.4)

    C = V(0, 0, 0.5)
    body = Part('Body', C, None, jit=0.0)
    vs = body.ico(C, 0.32, FILM, sub=2, j=0.0)
    # iridescent swirls: pink on the upper left, gold on the lower right
    shade(body, vs, PINK, lambda n, c: n.z > 0.45 and n.x < 0.2)
    shade(body, vs, GOLD, lambda n, c: n.z < -0.2 and n.x > 0.1)
    body.disc(C + V(-0.15, -0.25, 0.14), V(-0.45, -1, 0.45), (0.045, 0.025), SHINE, sides=8, j=0.0)
    body.disc(C + V(-0.06, -0.28, 0.2), V(-0.2, -1, 0.5), 0.015, SHINE, sides=6, j=0.0)
    # face just inside the front of the film
    for sx in (1, -1):
        body.ico(C + V(0.08 * sx, -0.31, 0.04), (0.028, 0.014, 0.04), INK, sub=1, j=0.0)
        body.disc(C + V(0.135 * sx, -0.295, -0.04), V(0.35 * sx, -1, -0.1), 0.022, PINK, sides=6, j=0.0)
    body.rings([[C + V(-0.04, -0.318, -0.06), C + V(0, -0.322, -0.085), C + V(0.04, -0.318, -0.06)],
                [C + V(-0.04, -0.33, -0.065), C + V(0, -0.334, -0.095), C + V(0.04, -0.33, -0.065)]], INK, closed=False, j=0.0)
    # the lost bottle cap it wears like a little hat
    body.lathe([(0.8, 0.07), (0.84, 0.075), (0.86, 0.06), (0.865, 0.0)], CAP, sides=10, center=(0.06, 0.02, 0))

    # the bubble wand it holds out on the right (sways)
    W = V(-0.3, -0.05, 0.42)
    wd = Part('Wand', W, body, jit=0.0)
    wd.loft([W, W + V(-0.12, -0.02, 0.2)], [0.012, 0.012], WAND, sides=5)
    wd.torus(W + V(-0.15, -0.025, 0.29), 0.075, 0.013, WAND, axis='Y', segs=12, sides=4)
    wd.disc(W + V(-0.15, -0.025, 0.29), V(0, -1, 0), 0.062, FILM, sides=10, j=0.0)

    # three little bubbles circling it
    orb = Part('Orbit', C, body, jit=0.0)
    for k, (r, z) in enumerate(((0.07, 0.2), (0.05, -0.1), (0.04, 0.05))):
        a = 2 * pi * k / 3 + 0.4
        orb.ico(C + V(math.cos(a) * 0.45, math.sin(a) * 0.45, z), r, FILM, sub=1, j=0.0)
        orb.disc(C + V(math.cos(a) * 0.45 - r * 0.4, math.sin(a) * 0.45 - r * 0.9, z + r * 0.4), V(0, -1, 0.4), r * 0.25, SHINE, sides=5, j=0.0)


HEROES2.update({'train01': m_train01, 'bubble01': m_bubble01})
HEROES2_PARTS.update({
    'train01': ['Body', 'Chimney', 'Key', 'Wheel_1', 'Wheel_2', 'Wheel_3', 'Wheel_4', 'Soldier'],
    'bubble01': ['Body', 'Wand', 'Orbit'],
})
MODELS.update(HEROES2)
REQUIRED.update(HEROES2_PARTS)


# ============================================================================
# tooth01 - 牙仙 the tooth fairy: a milk tooth with moth-paper wings (batch D)
# ============================================================================
def m_tooth01():
    ENAMEL = mat('ToothEnamel', '#f4efe2', rough=0.35)
    ROOT = mat('ToothRoot', '#e2cfa8', rough=0.6)
    INK = mat('ToothInk', '#2a2530')
    CHEEK = mat('ToothCheek', '#f2a1a6', rough=0.6)
    WING = mat('ToothWing', '#bfe4ff', alpha=0.55, rough=0.1)
    VEIN = mat('ToothWingVein', '#7fb3e0', rough=0.4)
    SACK = mat('ToothSack', '#6a4f8f', rough=0.8)
    COIN = mat('ToothCoin', '#e9c75a', rough=0.3)
    WAND = mat('ToothWand', '#c9b6e8', rough=0.4)
    STAR = mat('ToothStar', '#fff2a8', emit=0.9)

    C = V(0, 0, 0.55)
    body = Part('Body', C, None, jit=0.003)
    # crown: a squat rounded block with four cusps on top
    vs = body.lathe([(0.36, 0.0), (0.37, 0.12), (0.42, 0.2), (0.52, 0.23), (0.64, 0.22), (0.72, 0.19), (0.75, 0.12), (0.76, 0.0)],
                    ENAMEL, sides=12, phase=pi / 12)
    lumpy(body, vs, C + V(0, 0, 0.1), 0.03)
    for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
        body.ico(V(0.09 * sx, 0.08 * sy, 0.75), (0.085, 0.085, 0.055), ENAMEL, sub=1)
    # two roots below, like little legs (it floats, so they dangle)
    for sx in (1, -1):
        body.loft([V(0.1 * sx, 0, 0.42), V(0.12 * sx, 0.0, 0.3), V(0.1 * sx, 0.02, 0.2)], [0.085, 0.06, 0.0], ROOT, sides=7)
    # face
    for sx in (1, -1):
        body.ico(V(0.075 * sx, -0.215, 0.6), (0.022, 0.01, 0.034), INK, sub=1, j=0.0)
        body.disc(V(0.135 * sx, -0.195, 0.54), V(0.4 * sx, -1, 0), 0.025, CHEEK, sides=6, j=0.0)
    # a gap-tooth grin: dark mouth with one missing tooth
    body.rings([[V(-0.05, -0.222, 0.52), V(0, -0.226, 0.505), V(0.05, -0.222, 0.52)],
                [V(-0.045, -0.234, 0.505), V(0, -0.238, 0.485), V(0.045, -0.234, 0.505)]], INK, closed=False, j=0.0)
    # coin sack on a strap (tooth money)
    body.loft([V(0.18, 0.14, 0.62), V(0.2, 0.16, 0.5), V(0.2, 0.16, 0.38)], [0.012, 0.012, 0.012], SACK, sides=4)
    sv = body.ico(V(0.21, 0.16, 0.34), (0.08, 0.07, 0.085), SACK, sub=1)
    lumpy(body, sv, V(0.21, 0.16, 0.34), 0.08)
    body.loft([V(0.21, 0.16, 0.41), V(0.21, 0.16, 0.45)], [0.035, 0.045], SACK, sides=6)
    body.disc(V(0.24, 0.1, 0.44), V(0.3, -1, 0.6), 0.03, COIN, sides=8, j=0.0)

    # wings (flap about the body's back)
    for nm, sx in (('WingR', -1), ('WingL', 1)):
        P = V(0.07 * sx, 0.2, 0.66)
        w = Part(nm, P, body, jit=0.0)
        tip = P + V(0.32 * sx, 0.12, 0.2)
        low = P + V(0.26 * sx, 0.1, -0.14)
        w.rings([[P, P + V(0.16 * sx, 0.06, 0.18), tip, P + V(0.34 * sx, 0.14, 0.04), low, P + V(0.08 * sx, 0.04, -0.1)]], WING, cap1=True, j=0.0)
        w.rings([[P + V(0.08 * sx, 0.04, -0.1), low, P + V(0.34 * sx, 0.14, 0.04), tip, P + V(0.16 * sx, 0.06, 0.18), P]], WING, cap1=True, j=0.0)
        w.bar(P, tip, 0.006, VEIN, sides=3, j=0.0)
        w.bar(P, low, 0.006, VEIN, sides=3, j=0.0)

    # little arms; the right one holds a star wand
    for nm, sx in (('ArmL', 1), ('ArmR', -1)):
        A = V(0.22 * sx, -0.02, 0.6)
        a = Part(nm, A, body, jit=0.002)
        hand = A + V(0.1 * sx, -0.06, -0.1)
        a.loft([A, hand], [0.025, 0.022], ENAMEL, sides=5)
        a.ico(hand, 0.03, ENAMEL, sub=1)
        if sx < 0:
            top = hand + V(-0.02, -0.04, 0.26)
            a.bar(hand, top, 0.01, WAND, sides=4)
            sp = [top + V(math.cos(pi / 2 + k * pi / 5) * (0.06 if k % 2 == 0 else 0.026), 0, math.sin(pi / 2 + k * pi / 5) * (0.06 if k % 2 == 0 else 0.026)) for k in range(10)]
            a.rings([sp, [p + V(0, -0.015, 0) for p in sp]], STAR, cap0=True, cap1=True, j=0.0)


# ============================================================================
# doll01 - 缝线布偶 the stitched rag doll (batch D)
# ============================================================================
def m_doll01():
    CLOTH = mat('DollCloth', '#d9b38c', rough=0.95)
    PATCH = mat('DollPatch', '#6e9a6a', rough=0.95)
    DRESS = mat('DollDress', '#b8455a', rough=0.95)
    HAIR = mat('DollHair', '#3b2a4a', rough=0.95)
    BUTTON = mat('DollButton', '#2a2a36', rough=0.4)
    BTN2 = mat('DollButton2', '#e0c048', rough=0.4)
    STITCH = mat('DollStitch', '#2b2430', rough=0.9)
    COTTON = mat('DollCotton', '#f7f4ec', rough=1.0)
    STEEL = mat('DollNeedle', '#cfd5dc', rough=0.2)
    THREAD = mat('DollThread', '#d84a5c', rough=0.8)

    body = Part('Body', (0, 0, 0.3), None, jit=0.004)
    # sack-shaped dress
    body.lathe([(0.12, 0.0), (0.12, 0.2), (0.2, 0.2), (0.32, 0.17), (0.44, 0.13), (0.52, 0.1), (0.54, 0.0)], DRESS, sides=9)
    body.box(V(0.07, -0.19, 0.3), (0.09, 0.02, 0.09), PATCH, rot=(0, 0, 0.1))
    for k in range(4):     # cross stitches around the patch
        x = 0.025 + k * 0.03
        body.bar(V(x, -0.205, 0.25), V(x + 0.02, -0.205, 0.27), 0.004, STITCH, sides=3, j=0.0)
    # a burst seam on the side with cotton poking out
    body.ico(V(-0.17, -0.08, 0.38), (0.05, 0.04, 0.05), COTTON, sub=1)
    body.ico(V(-0.19, -0.04, 0.42), 0.035, COTTON, sub=1)

    head = Part('Head', (0, 0, 0.55), body, jit=0.004)
    hv = head.ico(V(0, 0, 0.72), (0.2, 0.18, 0.19), CLOTH, sub=2)
    lumpy(head, hv, V(0, 0, 0.72), 0.03)
    # yarn hair: two lumpy bunches + fringe
    for sx in (1, -1):
        head.loft([V(0.15 * sx, 0.04, 0.84), V(0.24 * sx, 0.06, 0.74), V(0.25 * sx, 0.07, 0.6)], [0.06, 0.055, 0.03], HAIR, sides=6)
    head.lathe([(0.8, 0.19, 0.17, 0.02), (0.87, 0.15, 0.14, 0.02), (0.92, 0.0)], HAIR, sides=10)
    # mismatched button eyes (one black, one yellow) with cross stitches
    for sx, m in ((1, BUTTON), (-1, BTN2)):
        e = V(0.075 * sx, -0.175, 0.73)
        head.disc(e, V(0.25 * sx, -1, 0.05), 0.04, m, sides=8, j=0.0)
        head.bar(e + V(-0.015, -0.006, -0.015), e + V(0.015, -0.006, 0.015), 0.004, STITCH, sides=3, j=0.0)
        head.bar(e + V(-0.015, -0.006, 0.015), e + V(0.015, -0.006, -0.015), 0.004, STITCH, sides=3, j=0.0)
    # stitched smile
    pts = [V(-0.07 + 0.035 * k, -0.18, 0.65 - 0.012 * math.sin(pi * k / 4)) for k in range(5)]
    for a, b in zip(pts, pts[1:]):
        head.bar(a, b, 0.004, STITCH, sides=3, j=0.0)
    for p in pts[1:-1]:
        head.bar(p + V(0, 0, 0.015), p - V(0, 0, 0.015), 0.004, STITCH, sides=3, j=0.0)
    # seam down the side of the head
    head.bar(V(0.19, -0.03, 0.82), V(0.2, -0.05, 0.62), 0.005, STITCH, sides=3, j=0.0)

    # floppy arms; the right hand holds a big needle trailing red thread
    for nm, sx in (('ArmL', 1), ('ArmR', -1)):
        A = V(0.17 * sx, 0, 0.5)
        a = Part(nm, A, body, jit=0.003)
        hand = A + V(0.1 * sx, -0.04, -0.2)
        a.loft([A, A + V(0.06 * sx, -0.02, -0.1), hand], [0.045, 0.04, 0.045], CLOTH, sides=6)
        if sx < 0:
            n0 = hand + V(0.0, -0.02, -0.06)
            n1 = hand + V(-0.06, -0.1, 0.36)
            a.loft([n0, n1], [0.012, 0.0], STEEL, sides=5)
            a.torus(n0 + (n1 - n0) * 0.12, 0.016, 0.005, STEEL, axis='X', segs=8, sides=3)
            th = [n0 + (n1 - n0) * 0.12, n0 + V(-0.04, 0.05, -0.04), n0 + V(-0.02, 0.12, -0.12), n0 + V(0.04, 0.2, -0.17)]
            a.loft(th, [0.007] * 4, THREAD, sides=4)
    for nm, sx in (('LegL', 1), ('LegR', -1)):
        L = V(0.08 * sx, 0, 0.14)
        lg = Part(nm, L, body, jit=0.003)
        lg.loft([L, V(0.09 * sx, -0.02, 0.03)], [0.045, 0.05], CLOTH, sides=6)
        lg.ico(V(0.09 * sx, -0.04, 0.03), (0.05, 0.06, 0.03), STITCH, sub=1)


# ============================================================================
# decoy - 替身布偶 the stand-in doll the rag doll leaves behind (object, batch D)
# ============================================================================
def m_decoy():
    SACK = mat('DecoySack', '#c9ae86', rough=1.0)
    STITCH = mat('DollStitch', '#2b2430', rough=0.9)
    THREAD = mat('DollThread', '#d84a5c', rough=0.8)
    COTTON = mat('DollCotton', '#f7f4ec', rough=1.0)
    BUTTON = mat('DollButton', '#2a2a36', rough=0.4)

    body = Part('Body', (0, 0, 0.2), None, jit=0.006)
    vs = body.lathe([(0.0, 0.0), (0.01, 0.16), (0.12, 0.2), (0.28, 0.17), (0.38, 0.1), (0.4, 0.0)], SACK, sides=9)
    lumpy(body, vs, V(0, 0, 0.2), 0.05)
    body.loft([V(-0.2, 0, 0.26), V(-0.3, -0.02, 0.18)], [0.05, 0.04], SACK, sides=5)
    body.loft([V(0.2, 0, 0.26), V(0.3, -0.02, 0.18)], [0.05, 0.04], SACK, sides=5)
    # red thread wound around the waist (it is tied to the doll)
    body.torus(V(0, 0, 0.2), 0.205, 0.012, THREAD, axis='Z', segs=12, sides=3)
    body.ico(V(0.12, -0.13, 0.3), 0.04, COTTON, sub=1)

    head = Part('Head', (0, 0, 0.4), body, jit=0.006)
    hv = head.ico(V(0, 0, 0.52), (0.15, 0.14, 0.14), SACK, sub=1)
    lumpy(head, hv, V(0, 0, 0.52), 0.05)
    # a big X for one eye, a button for the other
    e = V(0.055, -0.135, 0.55)
    head.bar(e + V(-0.03, 0, -0.03), e + V(0.03, 0, 0.03), 0.007, STITCH, sides=3, j=0.0)
    head.bar(e + V(-0.03, 0, 0.03), e + V(0.03, 0, -0.03), 0.007, STITCH, sides=3, j=0.0)
    head.disc(V(-0.055, -0.135, 0.55), V(-0.2, -1, 0), 0.03, BUTTON, sides=8, j=0.0)
    head.bar(V(-0.05, -0.14, 0.47), V(0.05, -0.14, 0.47), 0.005, STITCH, sides=3, j=0.0)
    head.loft([V(0, 0, 0.65), V(0.02, 0.02, 0.72)], [0.02, 0.012], THREAD, sides=4)


HEROES2.update({'tooth01': m_tooth01, 'doll01': m_doll01, 'decoy': m_decoy})
HEROES2_PARTS.update({
    'tooth01': ['Body', 'WingL', 'WingR', 'ArmL', 'ArmR'],
    'doll01': ['Body', 'Head', 'ArmL', 'ArmR', 'LegL', 'LegR'],
    'decoy': ['Body', 'Head'],
})
MODELS.update(HEROES2)
REQUIRED.update(HEROES2_PARTS)
