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
