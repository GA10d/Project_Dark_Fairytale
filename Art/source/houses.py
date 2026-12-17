"""Battle scenery for the houses beyond the nursery and the bathroom (策划案 14 §2.3, owner request 2026-12-17).

Same conventions as rooms.py: a room is four independent wall meshes (West, North, East, South) so the stage can
hide the wall between camera and board. Each wall is authored facing -Y (into the room) with its plane at y=0, then
rotated into place at distance w from the centre. Window glass that uses the material named NightSky is replaced in
the engine by eclipse.gdshader (the blood moon shows on the West wall, wall index 0). Glass on even walls is centred
on x=.12, on odd walls on x=2.4, at z~2.02 (that is where eclipse.gdshader draws the sky).

Props are one mesh (StillLife) each, origin at the cell centre on the floor, front facing -Y, footprint within a
0.9 m square so they sit on one blocked cell."""
from rig_base import *
from math import sin, cos, tau, sqrt

H = 3.72          # wall height (same as the nursery)
W8 = 5.22         # half distance between opposite walls for an 8 wide board


def wall_part(side, seed):
    random.seed(seed + side)
    return Part(['West', 'North', 'East', 'South'][side], jit=.002)


def place_wall(p, side, w=W8):
    # +Y of Blender is -Z in engine. West faces +X, north faces +Z.
    rot = Matrix.Rotation([pi / 2, 0, -pi / 2, pi][side], 3, 'Z')
    for v in p.bm.verts:
        v.co = rot @ (v.co + V(0, w, 0))


# ------------------------------------------------------------------ small helpers shared by every house

def mark(p):
    """vertex count now: pass to since() to get every vertex made after this point (BMVert refs can die when the
    mesh grows, so never keep the lists the primitives return across other calls)"""
    return len(p.bm.verts)


def since(p, n0):
    p.bm.verts.ensure_lookup_table()
    return [p.bm.verts[i] for i in range(n0, len(p.bm.verts))]


def turn(p, n0, M, center):
    p.xf(since(p, n0), M, center=center)

def plaque(p, x, d, z, b, t, a, m, angle=0):
    """box on the wall: centre x along the wall, d in front of the wall plane, z height; b wide, t deep, a tall"""
    p.box((x, -d, z), (b, t, a), m, rot=(0, angle, 0), j=0)


def rod(p, x, z, u, v, r, m, d=.23, sides=7):
    p.bar((x, -d, z), (u, -d, v), r, m, sides=sides, j=0)


def star(p, x, d, z, r, m):
    for k in range(4):
        a = pi * k * .5
        p.cone((x, -d, z), (x + cos(a) * r * .72, -d, z + sin(a) * r), r * .21, m, 4, j=0)


def frame(p, x, z, a, b, d, m, back, bar=.042):
    """flat panel `back` with a raised border of `m`"""
    plaque(p, x, d, z, a, .032, b, back)
    for s in [-1, 1]:
        plaque(p, x + s * a * .5, d + .02, z, bar, .06, b + bar, m)
        plaque(p, x, d + .02, z + s * b * .5, a, .06, bar, m)


def sash(p, x, z, a, b, d, wood, glass, cols=3, rows=4, bar=.03):
    """window: glass pane, outer frame and muntins"""
    frame(p, x, z, a, b, d, wood, glass, bar=.07)
    for i in range(1, cols):
        plaque(p, x - a / 2 + a * i / cols, d + .03, z, bar, .05, b, wood)
    for j in range(1, rows):
        plaque(p, x, d + .03, z - b / 2 + b * j / rows, a, .05, bar, wood)


def branches(p, x, z0, z1, half, d, m, n=3):
    """bare branches as tapered silhouettes across a window"""
    for s in [-1, 1]:
        for i in range(n):
            a = x + s * (half - i * .26)
            pts = [(a, -d, z0), (a + s * .1, -d, z0 + .7), (a - s * .28, -d, z0 + 1.2 + i * .2), (a - s * .18, -d, z1 - .6 + i * .15),
                   (a - s * .55, -d, z1)]
            p.loft(pts, [.08, .06, .042, .025, 0], m, 5, j=.005)
            for k in range(2):
                b = Vector(pts[k + 2])
                p.loft([b, b + V(s * .23, -.01, .28), b + V(s * .33, 0, .6)], [.034, .02, 0], m, 4)


def baseboard(p, w, z, t, d, m):
    plaque(p, 0, d, z, 2 * w, t, z * 2 if z < .5 else t, m)


def door(p, x, wood, trim, light, knob, w=1.0, h=2.3, ajar=0.0, glow_rows=(), porthole=False, shadow=None):
    """a door in the wall, slightly open: light leaks through the gap (`light` is emissive)"""
    zc = h / 2
    plaque(p, x, .095, zc, w + .1, .02, h + .05, light)         # light behind the door (just in front of the wall face)
    for s in [-1, 1]:
        plaque(p, x + s * (w / 2 + .08), .1, zc, .14, .16, h + .12, trim)
    plaque(p, x, .1, h + .1, w + .32, .18, .16, trim)
    hinge = V(x - w / 2, -.12, 0)
    n0 = mark(p)
    p.box((x, -.12, zc), (w - .02, .05, h - .02), wood)
    for j, (zz, hh) in enumerate([(.62, .78), (1.62, .9)]):
        if porthole and j == 1:
            p.disc((x, -.152, zz), (0, -1, 0), .22, light, 12)
            p.torus((x, -.155, zz), .23, .035, knob, 'Y', 14)
            continue
        p.box((x, -.15, zz), (w - .28, .012, hh), trim)
        p.box((x, -.16, zz), (w - .4, .012, hh - .12), wood)
    p.ico((x + w / 2 - .12, -.19, 1.0), .05, knob, 2)
    if ajar:
        turn(p, n0, Matrix.Rotation(ajar, 3, 'Z'), hinge)


def picture(p, x, z, a, b, d, frame_m, art_m, tilt=0.0):
    n0 = mark(p)
    p.box((x, -d, z), (a + .08, .03, b + .08), frame_m)
    p.box((x, -d - .02, z), (a, .02, b), art_m)
    turn(p, n0, Matrix.Rotation(tilt, 3, 'Y'), (x, -d, z))


def shelf(p, x, z, length, d, wood, bracket):
    plaque(p, x, d / 2, z, length, d, .04, wood)
    for s in [-1, 1]:
        p.loft([(x + s * length * .4, -.02, z - .02), (x + s * length * .4, -d * .8, z - .02), (x + s * length * .4, -.02, z - .2)],
               [.012, .012, .012], bracket, 4, j=0)


def jar(p, x, y, z, r, hgt, glass, lid, fill=None):
    p.lathe([(z, r * .8), (z + .02, r), (z + hgt * .8, r), (z + hgt * .9, r * .75), (z + hgt, r * .75)], glass, 8, center=(x, y, z))
    p.lathe([(z + hgt, r * .8), (z + hgt + .03, r * .8)], lid, 8, center=(x, y, z))
    if fill:
        p.lathe([(z + .01, r * .7), (z + hgt * .55, r * .82)], fill, 8, center=(x, y, z))


def cobweb(p, x, z, r, m, d=.06, corner=1):
    """corner web: radial threads and sagging rings (thin bars)"""
    c = V(x, -d, z)
    spokes = [c + V(corner * cos(a) * r, 0, -sin(a) * r) for a in [0, .4, .8, 1.15, pi / 2]]
    for s in spokes:
        p.bar(c, s, .004, m, 3, j=0)
    for k in [.35, .6, .85]:
        for a, b in zip(spokes, spokes[1:]):
            u, v = c.lerp(a, k), c.lerp(b, k)
            mid = (u + v) / 2 + V(0, 0, -.025 * k)
            p.bar(u, mid, .003, m, 3, j=0)
            p.bar(mid, v, .003, m, 3, j=0)


# ================================================================== KITCHEN 厨房（火 / 雾）
def kitchen():
    w, h = W8, H
    plaster = mat('KitchenPaint', '3B4A41')
    tile = mat('SubwayTile', '726D5E', rough=.38)
    tile2 = mat('SubwayTileB', '625E51', rough=.4)
    grout = mat('Grout', '2A2B26')
    oak = mat('KitchenOak', '4A3226')
    trim = mat('KitchenTrim', '6E4A35')
    iron = mat('CastIron', '1D1B1D', rough=.5)
    brick = mat('HearthBrick', '5A2E27')
    brick2 = mat('HearthBrickB', '6B3A2C')
    copper = mat('PanCopper', 'B06A3C', rough=.32)
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    glass = mat('NightSky', '902734', .42)
    ember = mat('Ember', 'FF7A2A', 2.4)
    doorlight = mat('Nightlight', 'FFAD54', .96)
    cream = mat('EnamelCream', 'ADA48A', rough=.42)
    gingham = mat('Gingham', '4E2226')
    linen = mat('TeaTowel', 'C8BCA2')
    jarglass = mat('JarGlass', '6E8F86', rough=.2)
    jam = mat('Jam', '7A1F2A')
    pickle = mat('Pickles', '6F7A2E')
    bark = mat('Sycamore', '100F20')
    shadow = mat('Caulk', '1B1C2A')
    clockface = mat('ClockFace', 'D8CFB4', .15)
    for side in range(4):
        p = wall_part(side, 1201)
        plaque(p, 0, 0, h / 2, w * 2 + .15, .162, h, plaster)
        # white subway tiles up to 1.32 m, offset rows, dark grout behind
        plaque(p, 0, .09, .66, 2 * w, .02, 1.32, grout)
        for r in range(11):
            z = .09 + r * .115
            off = .13 if r % 2 else 0
            for k in range(int(2 * w / .26) + 1):
                x = -w + off + k * .26
                if abs(x) > w - .1:
                    continue
                plaque(p, x, .105, z + .057, .245, .02, .1, tile if (k * 7 + r * 3) % 5 else tile2)
        plaque(p, 0, .12, 1.36, 2 * w, .06, .07, trim)          # tile cap
        plaque(p, 0, .1, .05, 2 * w, .08, .1, oak)              # kickboard
        plaque(p, 0, .04, h - .1, 2 * w, .24, .2, oak)          # cornice
        # faded stencil band under the cornice
        for k in range(-10, 11):
            star(p, k * .5, .09, h - .42, .07, trim)
        if side == 0:
            # window over the sink: moon wall
            sash(p, .12, 2.15, 2.6, 1.5, .1, oak, glass, cols=3, rows=2)
            branches(p, .12, 1.45, 2.85, 1.15, .14, bark, 2)
            plaque(p, .12, .2, 1.36, 2.9, .3, .06, oak)         # sill
            # valance (gingham, scalloped)
            for k in range(9):
                x = .12 - 1.36 + k * .34
                p.ico((x, -.2, 2.86), (.19, .05, .14), gingham, 1)
            rod(p, -1.35, 2.98, 1.6, 2.98, .025, brass, .2)
            # sink counter under the window
            p.box((.12, -.42, .45), (2.6, .62, .88), oak, j=0)
            for k in range(4):
                x = .12 - .97 + k * .65
                plaque(p, x, .74, .45, .56, .03, .7, trim)
                p.ico((x, -.78, .62), .025, brass, 1, j=0)
            p.box((.12, -.42, .92), (2.72, .7, .07), mat('Marble', '7E7A70', rough=.3), j=0)
            p.box((.12, -.5, .9), (.8, .46, .06), shadow, j=0)      # sink well
            p.loft([(.12, -.2, .95), (.12, -.2, 1.28), (.12, -.3, 1.36), (.12, -.48, 1.33)], [.025] * 4, brass, 6)
            for x in [-.95, -.75, 1.05, 1.25, 1.4]:
                jar(p, x, -.24, 1.39, .055 + .02 * sin(x * 9), .16 + .05 * cos(x * 7), jarglass, copper, jam if x < 0 else pickle)
            p.ico((.75, -.4, 1.0), (.16, .12, .06), linen, 1)
        elif side == 1:
            # the hearth: brick alcove with a cast-iron range glowing through its grate
            for r in range(18):
                for k in range(9):
                    x = .3 + (k - 4) * .28 + (.14 if r % 2 else 0)
                    if abs(x - .3) > 1.25:
                        continue
                    plaque(p, x, .1, .06 + r * .145, .26, .04, .13, brick if (k + r) % 3 else brick2)
            plaque(p, .3, .12, 2.66, 2.7, .26, .18, oak)            # mantel
            plaque(p, .3, .14, 1.0, 1.7, .05, 2.0, shadow)          # alcove depth
            p.box((.3, -.42, .48), (1.5, .62, .9), iron, j=0)       # range body
            p.box((.3, -.42, .95), (1.56, .68, .05), iron, j=0)
            for s in [-1, 1]:
                p.box((.3 + s * .38, -.74, .45), (.6, .03, .5), iron, j=0)
                p.box((.3 + s * .38, -.76, .45), (.42, .02, .22), ember, j=0)      # fire window
                rod(p, .3 + s * .38 - .2, .74, .3 + s * .38 + .2, .74, .018, brass, .78)
            for s in [-1, 1]:
                p.torus((.3 + s * .38, -.42, .99), .16, .025, iron, segs=12)
            p.lathe([(.99, .13), (1.2, .15), (1.24, .12)], copper, 10, center=(-.08, -.42, 0))      # kettle
            p.loft([(.0, -.42, 1.12), (.12, -.42, 1.18), (.2, -.42, 1.25)], [.025, .02, .012], copper, 5)
            p.bar((.3, -.4, 1.0), (.3, -.4, 2.6), .1, iron, 8)       # flue
            # hanging rail of pans and ladles
            rod(p, -.9, 2.35, 1.5, 2.35, .02, brass, .32)
            for i, (x, r) in enumerate([(-.7, .14), (-.35, .11), (.9, .17), (1.3, .12)]):
                p.bar((x, -.33, 2.33), (x, -.33, 2.12 - r), .01, iron, 3)
                p.disc((x, -.35, 2.0 - r), (0, -1, 0), r, copper if i % 2 == 0 else iron, 10)
                p.torus((x, -.36, 2.0 - r), r, .015, copper, 'Y', 10)
            for x in [-.05, .15, .55]:
                p.bar((x, -.3, 2.33), (x, -.3, 1.95), .012, iron, 4)
                p.ico((x, -.3, 1.93), (.05, .035, .03), iron, 1)
            # swinging door with a porthole
            door(p, -2.75, oak, trim, doorlight, brass, w=1.05, h=2.35, ajar=-.18, porthole=True)
            # wall clock above the door
            p.disc((-2.75, -.12, 2.9), (0, -1, 0), .22, clockface, 16)
            p.torus((-2.75, -.12, 2.9), .23, .03, brass, 'Y', 16)
            rod(p, -2.75, 2.9, -2.75, 3.06, .012, iron, .14)
            rod(p, -2.75, 2.9, -2.64, 2.84, .012, iron, .14)
            # plate rack right of the hearth
            shelf(p, 2.6, 1.7, 1.4, .26, oak, iron)
            shelf(p, 2.6, 2.3, 1.4, .26, oak, iron)
            for k in range(6):
                x = 2.03 + k * .22
                p.disc((x, -.1, 1.88), (0, -1, .25), .1, cream if k % 2 else mat('PlateBlue', '4C6A86'), 10)
            for k in range(4):
                jar(p, 2.1 + k * .3, -.13, 2.32, .06, .17, jarglass, copper, [jam, pickle][k % 2])
        elif side == 2:
            # pantry hutch with plates, a calendar, hanging herbs
            p.box((-1.0, -.3, 1.05), (1.7, .5, 2.1), oak, j=0)
            p.box((-1.0, -.32, 2.15), (1.85, .56, .1), trim, j=0)
            for k in range(3):
                plaque(p, -1.0, .56, .5 + k * .62, 1.6, .03, .04, trim)
            for k in range(5):
                p.disc((-1.6 + k * .3, -.48, 1.42), (0, -1, .2), .12, cream, 10)
                jar(p, -1.65 + k * .32, -.36, .64, .07, .2, jarglass, copper, [jam, pickle, None][k % 3])
            picture(p, 1.3, 2.1, .55, .7, .1, trim, linen, .04)
            for k in range(4):
                x = .4 + k * .18
                p.bar((x, -.2, 2.9), (x, -.2, 2.55), .006, linen, 3)
                p.ico((x, -.2, 2.5), (.07, .05, .12), mat('Herbs', '4E5A33'), 1)
            sash(p, 2.4, 2.1, 1.3, 1.4, .1, oak, glass, cols=2, rows=2)
        else:
            # south wall: open shelves and the cellar hatch
            shelf(p, -1.2, 1.9, 2.2, .3, oak, iron)
            for k in range(7):
                jar(p, -2.15 + k * .31, -.15, 1.92, .065, .18 + .05 * (k % 3), jarglass, copper, [jam, pickle, None][k % 3])
            door(p, 2.0, oak, trim, doorlight, brass, w=.95, h=2.2)
        place_wall(p, side)


# ------------------------------------------------------------------ kitchen props
def kit_stove(p):
    iron = mat('CastIron', '1D1B1D', rough=.5)
    rim = mat('IronRim', '3A3536', rough=.45)
    ember = mat('Ember', 'FF7A2A', 2.6)
    blue = mat('GasFlame', '5FA8FF', 2.0)
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    copper = mat('PanCopper', 'B06A3C', rough=.32)
    p.box((0, 0, .44), (.78, .62, .78), iron)
    p.box((0, 0, .85), (.84, .68, .05), rim)
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.loft([(s * .33, t * .24, 0), (s * .35, t * .27, .08)], [.05, .04], iron, 5)
    p.box((0, -.315, .42), (.62, .02, .42), rim)
    p.box((0, -.33, .42), (.44, .02, .24), ember)
    for k in range(5):
        p.box((-.16 + k * .08, -.345, .42), (.02, .02, .26), iron)
    rod_y = -.37
    p.bar((-.24, rod_y, .7), (.24, rod_y, .7), .016, brass, 6)
    for x in [-.2, -.07, .07, .2]:
        p.ico((x, -.33, .78), .028, brass, 1)
    for i, (x, y) in enumerate([(-.2, -.13), (.2, -.13), (-.2, .15), (.2, .15)]):
        p.torus((x, y, .885), .11, .018, rim, segs=12)
        if i == 1:
            for k in range(10):
                a = k * tau / 10
                p.cone((x + .09 * cos(a), y + .09 * sin(a), .89), (x + .075 * cos(a), y + .075 * sin(a), .97 + .02 * sin(k * 3)), .018, blue, 3)
    # stock pot and kettle
    p.lathe([(.88, .17), (1.12, .18), (1.15, .19), (1.16, .0)], copper, 12, center=(-.2, .15, 0))
    p.bar((-.39, .15, 1.08), (-.34, .15, 1.08), .015, iron)
    p.lathe([(.88, .1), (.98, .14), (1.06, .12), (1.12, .05), (1.15, .0)], iron, 10, center=(.2, -.13, 0))
    p.loft([(.3, -.13, .96), (.38, -.13, 1.02), (.43, -.13, 1.06)], [.022, .016, .01], iron, 5)
    p.bar((0, .29, .87), (0, .29, 1.45), .07, iron, 8)
    p.bar((0, .29, 1.45), (0, .35, 1.6), .07, iron, 8)


def kit_fridge(p):
    cream = mat('EnamelCream', 'ADA48A', rough=.42)
    shade = mat('EnamelShade', '8E876F', rough=.42)
    chrome = mat('Chrome', 'B9BBB8', rough=.18)
    dark = mat('FridgeGap', '1E1C1E')
    paper = mat('Drawing', 'D9CDAE')
    crayon = mat('Crayon', 'C0392B')
    magnet = mat('Magnet', '3F7F9B')
    w, d, hh = .7, .6, 1.55
    p.box((0, 0, .1), (w - .06, d - .06, .14), dark)
    p.lathe([(.16, w / 2, d / 2), (hh - .12, w / 2, d / 2), (hh - .04, w / 2 - .05, d / 2 - .05), (hh, w / 2 - .14, d / 2 - .14), (hh + .005, 0, 0)],
            cream, 16, phase=pi / 16)
    p.box((0, -d / 2 - .005, 1.08), (w - .04, .02, .02), dark)
    p.box((0, -d / 2 - .01, .62), (w - .08, .02, .86), shade)
    p.box((0, -d / 2 - .01, 1.32), (w - .08, .02, .4), shade)
    for z0, z1 in [(.85, 1.0), (1.18, 1.28)]:
        p.bar((.24, -d / 2 - .06, z0), (.24, -d / 2 - .06, z1), .02, chrome, 6)
        p.bar((.24, -d / 2 - .01, z0), (.24, -d / 2 - .06, z0), .012, chrome)
        p.bar((.24, -d / 2 - .01, z1), (.24, -d / 2 - .06, z1), .012, chrome)
    p.box((0, -d / 2 - .02, .2), (.4, .015, .06), chrome)
    # a drawing held by magnets (a house with a red door)
    p.box((-.12, -d / 2 - .03, .7), (.26, .005, .32), paper, rot=(0, .12, 0))
    p.bar((-.2, -d / 2 - .04, .62), (-.2, -d / 2 - .04, .76), .006, crayon, 3)
    p.bar((-.04, -d / 2 - .04, .62), (-.04, -d / 2 - .04, .76), .006, crayon, 3)
    p.bar((-.2, -d / 2 - .04, .76), (-.12, -d / 2 - .04, .84), .006, crayon, 3)
    p.bar((-.12, -d / 2 - .04, .84), (-.04, -d / 2 - .04, .76), .006, crayon, 3)
    for x, z in [(-.22, .86), (-.02, .86)]:
        p.ico((x, -d / 2 - .04, z), .025, magnet, 1)
    p.box((0, .05, hh + .06), (.5, .4, .1), mat('BreadBox', '6A4630'))


def kit_table(p):
    oak = mat('KitchenOak', '4A3226')
    cloth = mat('Gingham', '4E2226')
    cloth2 = mat('GinghamLight', '6F6556')
    plate = mat('EnamelCream', 'ADA48A', rough=.42)
    cake = mat('Sponge', 'D9B38C')
    icing = mat('Icing', 'E8DED0', rough=.3)
    cherry = mat('Cherry', 'A0182A', rough=.3)
    flame = mat('Candle', 'FFC46B', 2.2)
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.loft([(s * .32, t * .3, 0), (s * .3, t * .28, .68)], [.035, .03], oak, 5)
    # draped checked cloth: top and four skirts, checks as alternating boxes
    p.box((0, 0, .72), (.84, .8, .04), cloth2)
    for i in range(6):
        for k in range(6):
            if (i + k) % 2 == 0:
                p.box((-.35 + i * .14, -.35 + k * .14, .745), (.135, .135, .006), cloth)
    for s in [-1, 1]:
        p.box((s * .43, 0, .6), (.02, .82, .26), cloth, rot=(0, s * .08, 0))
        p.box((0, s * .41, .6), (.86, .02, .26), cloth, rot=(s * -.08, 0, 0))
    # birthday cake with a candle (the 冰箱里的蛋糕 event)
    p.lathe([(.75, .0), (.75, .17), (.9, .17), (.92, .16), (.92, .0)], cake, 14, center=(.05, .05, 0))
    p.lathe([(.9, .175), (.93, .17), (.94, .0)], icing, 14, center=(.05, .05, 0))
    for k in range(7):
        a = k * tau / 7
        p.ico((.05 + .12 * cos(a), .05 + .12 * sin(a), .955), .022, cherry, 1)
    p.bar((.05, .05, .94), (.05, .05, 1.04), .01, icing, 5)
    p.cone((.05, .05, 1.04), (.05, .05, 1.09), .014, flame, 5)
    p.disc((.05, .05, .752), (0, 0, 1), .24, plate, 16)
    # two plates, a knife; a chair knocked over
    for x, y in [(-.26, -.24), (-.25, .26)]:
        p.disc((x, y, .755), (0, 0, 1), .1, plate, 12)
    p.box((-.12, -.3, .76), (.18, .015, .006), mat('Knife', 'B9BBB8', rough=.2), rot=(0, 0, .4))
    c = V(.05, -.62, 0)
    n0 = mark(p)
    for s in [-1, 1]:
        p.bar(c + V(s * .18, -.15, 0), c + V(s * .18, -.15, .42), .025, oak)
        p.bar(c + V(s * .18, .15, 0), c + V(s * .18, .15, .86), .025, oak)
    p.box(c + V(0, 0, .44), (.42, .38, .04), oak)
    for z in [.62, .78]:
        p.box(c + V(0, .15, z), (.38, .02, .05), oak)
    turn(p, n0, Matrix.Rotation(-1.35, 3, 'X') @ Matrix.Rotation(.3, 3, 'Z'), c + V(0, .15, 0))
    for v in since(p, n0):
        v.co.z += .21


def kit_counter(p):
    oak = mat('KitchenOak', '4A3226')
    trim = mat('KitchenTrim', '6E4A35')
    top = mat('Butcherblock', '8A6440')
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    steel = mat('Knife', 'B9BBB8', rough=.2)
    onion = mat('Onion', 'B8865A')
    garlic = mat('Garlic', 'D8CDB4')
    root = mat('Carrot', 'C9642C')
    leaf = mat('Herbs', '4E5A33')
    p.box((0, 0, .44), (.84, .6, .84), oak)
    for k in range(3):
        z = .17 + k * .26
        p.box((0, -.305, z), (.74, .02, .22), trim)
        p.ico((0, -.33, z), (.05, .02, .02), brass, 1)
    p.box((0, 0, .9), (.9, .66, .08), top)
    p.box((-.1, -.05, .95), (.42, .3, .04), mat('Board', 'A2794D'), rot=(0, 0, .15))
    # cleaver stuck in the board
    p.box((-.08, -.04, 1.06), (.2, .01, .13), steel, rot=(0, .25, .15))
    p.bar((.06, -.02, 1.12), (.17, .0, 1.15), .018, oak)
    for i, (x, y) in enumerate([(.25, .15), (.33, .02), (.2, .24)]):
        p.ico((x, y, 1.0), .055, onion if i < 2 else garlic, 1)
    for k in range(3):
        a = .3 + k * .25
        p.cone((-.3 + .04 * k, .2, .97), (-.3 + .04 * k + .25 * cos(a), .2 - .25 * sin(a), .955), .028, root, 5)
        p.ico((-.3 + .04 * k, .2, .97), (.04, .02, .03), leaf, 1)


def kit_sacks(p):
    burlap = mat('Burlap', '8C7552')
    burlap2 = mat('BurlapDark', '6E5B40')
    flour = mat('Flour', 'DAD3C4', rough=.95)
    twine = mat('Twine', 'B39B6A')
    stave = mat('BarrelStave', '5C3E2A')
    hoop = mat('CastIron', '1D1B1D', rough=.5)
    # barrel
    p.lathe([(0, .22), (.35, .26), (.7, .22), (.71, .0)], stave, 12, center=(.2, .18, 0))
    for z in [.08, .62]:
        p.torus((.2, .18, z), .235, .015, hoop, segs=12)
    # three sacks slumped together, one spilling flour
    for x, y, s, m in [(-.2, .1, 1.0, burlap), (.02, -.2, .85, burlap2), (-.25, -.22, .75, burlap)]:
        p.lathe([(0, .0), (.02, .17 * s), (.3 * s, .21 * s), (.5 * s, .14 * s), (.56 * s, .06 * s), (.6 * s, .0)], m, 10,
                center=(x, y, 0), tri=True)
        p.torus((x, y, .53 * s), .07 * s, .015, twine, segs=8)
        p.ico((x + .01, y, .64 * s), (.05 * s, .05 * s, .07 * s), m, 1)
    for k in range(5):
        a = k * 1.3
        p.ico((.1 + .15 * cos(a), -.3 + .08 * sin(a), .0), (.12, .09, .03), flour, 1)
    p.ico((.25, -.3, .02), (.06, .05, .05), flour, 1)


def kit_pots(p):
    copper = mat('PanCopper', 'B06A3C', rough=.32)
    iron = mat('CastIron', '1D1B1D', rough=.5)
    enamel = mat('EnamelBlue', '2F4456', rough=.35)
    rim = mat('EnamelRim', '1E2A36')
    oak = mat('KitchenOak', '4A3226')
    p.box((0, 0, .2), (.72, .56, .4), oak)
    p.box((0, 0, .41), (.76, .6, .03), mat('KitchenTrim', '6E4A35'))
    # tower of pots
    z = .42
    for r, hh, m in [(.26, .22, enamel), (.21, .18, copper), (.17, .16, enamel), (.13, .12, iron)]:
        p.lathe([(z, r * .95), (z + hh, r), (z + hh + .015, r + .015)], m, 12, center=(-.05, .02, 0), cap1=False)
        p.torus((-.05, .02, z + hh), r + .01, .012, rim if m == enamel else m, segs=12)
        for s in [-1, 1]:
            p.bar((-.05 + s * r, .02, z + hh - .04), (-.05 + s * (r + .05), .02, z + hh - .04), .012, iron)
        z += hh * .72
    p.loft([(-.05, .02, z + .05), (.12, -.1, z + .35), (.2, -.15, z + .4)], [.012, .012, .02], iron, 4)
    # frying pan leaning against the cabinet, ladle in front
    p.disc((.33, -.31, .25), (.3, -1, .0), .18, iron, 12)
    p.torus((.33, -.32, .25), .18, .02, iron, 'Y', 12)
    p.bar((.36, -.36, .07), (.41, -.36, -.0), .02, iron)
    p.lathe([(0.0, .0), (.03, .07), (.06, .08)], copper, 8, center=(-.3, -.35, 0))
    p.loft([(-.3, -.35, .06), (-.22, -.33, .25), (-.12, -.3, .42)], [.01, .01, .01], copper, 4)



# ================================================================== ATTIC 阁楼（电 / 风）
def lean(p, n0, z0, z1, depth):
    """tilt everything made since n0 inward above z0: the roof slope of an attic"""
    for v in since(p, n0):
        if v.co.z > z0:
            v.co.y -= depth * min(1.0, (v.co.z - z0) / (z1 - z0))


def attic():
    w, h = W8, H
    board = mat('AtticBoard', '3A2C25')
    board2 = mat('AtticBoardB', '2F241F')
    beam = mat('Rafter', '4E3828')
    dark = mat('Caulk', '1B1C2A')
    glass = mat('NightSky', '902734', .42)
    iron = mat('AtticIron', '2A282A', rough=.5)
    porcelain = mat('Insulator', 'BDB6A6', rough=.3)
    wire = mat('Wire', '1A1414')
    bulb = mat('Bulb', 'FFD27A', 3.0)
    spark = mat('Spark', 'FFE066', 2.6)
    web = mat('Web', '9A9C9E', .05)
    dust = mat('DustSheet', '7E7A70')
    paper = mat('OldPaper', 'A2977B')
    rain = mat('RainStreak', '6F86A6', .3, alpha=.5)
    doorlight = mat('Nightlight', 'FFAD54', .96)
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    for side in range(4):
        p = wall_part(side, 1301)
        n0 = mark(p)
        # vertical boards, uneven, a few missing (dark gap)
        k = -w
        i = 0
        while k < w:
            bw = .22 + .1 * random.random()
            if random.random() > .06:
                plaque(p, k + bw / 2, .02, h / 2, bw - .015, .05, h, board if i % 3 else board2)
            k += bw
            i += 1
        plaque(p, 0, -.02, h / 2, 2 * w + .15, .05, h, dark)
        # rafters: posts and diagonal braces
        for x in [-4.2, -1.6, 1.0, 3.6]:
            plaque(p, x, .14, h / 2, .2, .2, h, beam)
            if not (side == 1 and x == 1.0):
                p.bar((x + .1, -.14, 1.3), (x + 1.05, -.14, 2.6), .06, beam, 4, j=0)
        plaque(p, 0, .16, 1.5, 2 * w, .16, .14, beam)          # purlin
        plaque(p, 0, .16, h - .1, 2 * w, .2, .2, beam)
        if side == 0:
            # gable oculus: the moon, rain on the glass
            p.disc((.12, -.08, 2.02), (0, -1, 0), .8, glass, 24)
            p.torus((.12, -.12, 2.02), .82, .08, beam, 'Y', 24, 6)
            for a in range(4):
                t = a * pi / 4
                p.bar((.12 + cos(t) * .8, -.12, 2.02 + sin(t) * .8), (.12 - cos(t) * .8, -.12, 2.02 - sin(t) * .8), .025, beam, 4, j=0)
            for k in range(16):
                x = .12 + random.uniform(-.6, .6)
                z = 2.02 + random.uniform(-.5, .4)
                L = random.uniform(.15, .35)
                if (x - .12) ** 2 + (z - 2.02) ** 2 < .55:
                    p.bar((x, -.1, z), (x + .03, -.1, z - L), .006, rain, 3, j=0)
            # old wiring with porcelain knobs, a fuse box that still sparks
            for k in range(8):
                x = -4.6 + k * .55
                p.ico((x, -.1, 2.95), (.03, .04, .03), porcelain, 1)
            p.bar((-4.6, -.12, 2.95), (-.9, -.12, 2.95), .008, wire, 3)
            p.bar((-.9, -.12, 2.95), (-.9, -.12, 1.35), .008, wire, 3)
            p.box((-2.8, -.12, 1.7), (.5, .14, .7), iron, j=0)
            p.box((-2.8, -.2, 1.7), (.42, .02, .6), mat('FuseDoor', '3A3A36'), rot=(0, 0, -.5), j=0)
            for k in range(3):
                p.ico((-2.9 + k * .1, -.2, 1.8), .02, porcelain, 1)
            for k in range(5):
                a = k * 1.3
                p.cone((-2.55, -.25, 1.85), (-2.55 + .18 * cos(a), -.3, 1.85 + .18 * sin(a)), .015, spark, 3)
            cobweb(p, -w + .2, h - .25, .7, web, .1, 1)
            cobweb(p, w - .2, h - .25, .6, web, .1, -1)
        elif side == 1:
            # a stack of framed portraits turned to the wall, a coat on a nail (the door is added after the lean)
            for k in range(4):
                n1 = mark(p)
                p.box((-1.2 + k * .12, -.25 - k * .04, .55 + k * .02), (.8 - k * .08, .04, 1.0 - k * .1), [beam, board2, mat('Canvas', '5D554A')][k % 3])
                turn(p, n1, Matrix.Rotation(-.18 - .03 * k, 3, 'X'), (0, -.25, 0))
            picture(p, -2.9, 2.2, .7, .9, .12, beam, mat('Portrait', '4A3B44'), .12)
            p.ico((-2.9, -.17, 2.3), (.12, .02, .15), dark, 1)        # the face scratched out
            p.bar((.6, -.1, 2.4), (.6, -.25, 2.4), .015, iron)
            p.ico((.6, -.3, 1.95), (.22, .12, .5), mat('OldCoat', '34303A'), 1)
            cobweb(p, -w + .2, h - .25, .8, web, .25, 1)
        elif side == 2:
            # second gable: a smaller round vent, boxes stacked to the roof
            p.disc((2.4, -.08, 2.4), (0, -1, 0), .35, glass, 16)
            p.torus((2.4, -.12, 2.4), .37, .06, beam, 'Y', 16, 6)
            for k in range(5):
                x = -2.5 + k * .62
                for j in range(3 - k % 2):
                    p.box((x + random.uniform(-.05, .05), -.4, .3 + j * .58), (.58, .55, .56), mat('Cardboard', '6E5A42') if (k + j) % 2 else mat('CardboardB', '5B4A37'), rot=(0, 0, random.uniform(-.08, .08)), j=.01)
            cobweb(p, w - .2, h - .25, .7, web, .1, -1)
        else:
            plaque(p, 0, .25, .5, 3, .4, 1, dust)
            cobweb(p, -w + .2, h - .25, .6, web, .1, 1)
        lean(p, n0, 2.45, h, .5)
        if side == 1:
            plaque(p, 2.4, .2, 2.2, 1.5, .3, .2, beam)
            door(p, 2.4, mat('AtticDoor', '4A5A48'), beam, doorlight, brass, w=.95, h=2.1, ajar=-.5)
        # the bare bulb hangs straight down near the north wall
        if side == 1:
            p.bar((-.6, -.9, h), (-.6, -.9, 2.55), .008, wire, 3)
            p.lathe([(2.55, .03), (2.48, .035), (2.46, .0)], iron, 8, center=(-.6, -.9, 0))
            p.ico((-.6, -.9, 2.38), (.06, .06, .08), bulb, 2)
        place_wall(p, side)


def att_trunk(p):
    hide = mat('TrunkHide', '4A3A55')
    strap = mat('TrunkStrap', '5C3A26')
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    label = mat('Sticker', 'B9A27A')
    label2 = mat('Sticker2', '7B3B36')
    inside = mat('TrunkLining', '6A2A3A')
    glow = mat('TrunkGlow', 'FFE066', 1.6)
    p.box((0, 0, .26), (.84, .52, .5), hide)
    for x in [-.3, .3]:
        p.box((x, 0, .26), (.06, .54, .52), strap)
        p.box((x, -.28, .35), (.07, .02, .06), brass)
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.box((s * .4, t * .24, .03), (.06, .06, .06), brass)
            p.box((s * .4, t * .24, .49), (.06, .06, .06), brass)
    p.box((.12, -.265, .2), (.18, .01, .12), label, rot=(0, .2, 0))
    p.box((-.15, -.265, .14), (.14, .01, .1), label2, rot=(0, -.1, 0))
    p.box((0, -.002, .5), (.8, .5, .01), inside)
    p.box((0, 0, .505), (.7, .4, .01), glow)
    # the lid is propped open a crack: something inside glows
    n0 = mark(p)
    p.lathe([(0, .0), (.0, .42, .26), (.1, .41, .25), (.16, .36, .2), (.18, 0)], hide, 12, phase=pi / 12)
    turn(p, n0, Matrix.Rotation(-.35, 3, 'X'), (0, .25, 0))
    for v in since(p, n0):
        v.co.z += .52


def att_boxes(p):
    cb = mat('Cardboard', '6E5A42')
    cb2 = mat('CardboardB', '5B4A37')
    tape = mat('Tape', 'A88E5E')
    porcelain = mat('DollPorcelain', 'D8C8B4', rough=.35)
    dress = mat('DollDress', '7A4A6A')
    for i, (x, y, z, sx, sy, sz, r) in enumerate([(-.12, .08, 0, .62, .55, .45, .05), (.0, .05, .45, .55, .5, .4, -.12),
                                                  (-.05, .1, .85, .42, .38, .3, .2), (.28, -.26, 0, .32, .3, .28, .4)]):
        p.box((x, y, z + sz / 2), (sx, sy, sz), cb if i % 2 == 0 else cb2, rot=(0, 0, r), j=.008)
        p.box((x, y, z + sz + .002), (sx + .01, .08, .004), tape, rot=(0, 0, r))
    # the top box is open: flaps up, a doll's arm hanging out
    for s in [-1, 1]:
        p.box((-.05 + s * .23, .1, 1.24), (.02, .36, .22), cb, rot=(0, s * .5, .2), j=.01)
    p.bar((-.15, -.08, 1.12), (-.24, -.18, .98), .025, porcelain, 6)
    p.ico((-.26, -.2, .95), .035, porcelain, 1)
    p.ico((-.12, -.05, 1.15), (.08, .06, .05), dress, 1)


def att_dressform(p):
    wood = mat('Rafter', '4E3828')
    cloth = mat('FormLinen', '8E8574')
    pins = mat('PinRed', 'A0242E')
    tape = mat('MeasureTape', 'C9B470')
    lace = mat('Lace', 'B8B0A0')
    for k in range(3):
        a = k * tau / 3 + .3
        p.loft([(.32 * cos(a), .32 * sin(a), 0), (.04 * cos(a), .04 * sin(a), .3)], [.02, .025], wood, 5)
    p.bar((0, 0, .28), (0, 0, .7), .025, wood, 6)
    p.lathe([(.68, .04), (.72, .17, .13), (.85, .2, .15), (1.0, .17, .12), (1.12, .2, .15), (1.26, .21, .16), (1.36, .16, .12),
             (1.42, .06), (1.5, .05), (1.53, .07), (1.56, 0)], cloth, 12)
    p.torus((0, 0, 1.0), .175, .012, tape, segs=12, sb=.72)
    p.bar((.17, -.02, 1.0), (.2, -.06, .75), .008, tape, 3)
    for k in range(6):
        a = -1.2 + k * .3
        p.bar((.19 * cos(a) * .95, .14 * sin(a) - .02, 1.2 + .03 * k), (.24 * cos(a), .18 * sin(a) - .04, 1.22 + .03 * k), .004, pins, 3)
        p.ico((.24 * cos(a), .18 * sin(a) - .04, 1.22 + .03 * k), .012, pins, 1)
    p.lathe([(.85, .22, .17), (.95, .27, .2), (1.05, .24, .18)], lace, 14, tri=True)


def att_sheet(p):
    sheet = mat('DustSheet', '7E7A70')
    fold = mat('DustSheetFold', '625F57')
    foot = mat('Rafter', '4E3828')
    # an armchair under a dust sheet: a lumpy draped hull with a hem
    def pf(i, k, t, q):
        return q + V(.012 * sin(k * 2.3 + i), .012 * cos(k * 1.7 + i), 0)
    p.lathe([(0.04, .4, .36), (.35, .41, .37), (.5, .36, .33), (.62, .38, .34, .1), (.95, .33, .2, .2), (1.08, .2, .12, .22), (1.12, 0, 0, .22)],
            sheet, 16, pfn=pf, tri=True)
    for k in range(10):
        a = k * tau / 10
        p.cone((.38 * cos(a), .35 * sin(a), .3), (.42 * cos(a), .39 * sin(a), .04), .05, fold, 3)
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.loft([(s * .3, t * .26, 0), (s * .3, t * .26, .06)], [.03, .03], foot, 5)


def att_radio(p):
    crate = mat('CrateWood', '5A4330')
    case = mat('RadioCase', '5E3A2A', rough=.4)
    cloth = mat('SpeakerCloth', '8A7A5A')
    dial = mat('RadioDial', 'FFC46B', 1.8)
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    blade = mat('FanBlade', '6E7478', rough=.3)
    spark = mat('Spark', 'FFE066', 2.6)
    for z in [.05, .2, .35]:
        p.box((0, 0, z), (.75, .56, .1), crate)
    for s in [-1, 1]:
        p.box((s * .36, 0, .2), (.04, .58, .42), crate)
    # cathedral radio
    p.box((-.1, .02, .62), (.44, .28, .46), case)
    p.lathe([(.84, .22, .14), (.9, .2, .14), (.97, .13, .14), (1.0, .0, .0)], case, 12, center=(-.1, .02, 0))
    p.box((-.1, -.13, .7), (.3, .01, .3), cloth)
    for k in range(4):
        p.box((-.2 + k * .065, -.14, .7), (.015, .01, .3), case)
    p.disc((-.1, -.135, .48), (0, -1, 0), .06, dial, 12)
    for x in [-.25, .05]:
        p.ico((x, -.15, .48), .025, brass, 1)
    # desk fan, guard and three blades, its cord frayed and sparking
    p.lathe([(.4, .1), (.43, .08), (.45, .03)], brass, 10, center=(.24, .05, 0))
    p.bar((.24, .05, .45), (.24, .05, .7), .015, brass)
    p.torus((.24, -.05, .78), .17, .008, brass, 'Y', 16)
    for k in range(3):
        a = k * tau / 3
        p.ico((.24 + .09 * cos(a), -.03, .78 + .09 * sin(a)), (.08, .01, .045), blade, 1, rot=(0, -a, 0))
    p.ico((.24, -.02, .78), .03, brass, 1)
    p.loft([(.3, .2, .42), (.34, .3, .2), (.3, .28, .02), (.1, -.3, .0)], [.008] * 4, mat('Wire', '1A1414'), 3)
    for k in range(4):
        a = k * 1.6
        p.cone((.1, -.3, .02), (.1 + .1 * cos(a), -.3 + .1 * sin(a), .06), .01, spark, 3)


def att_chair(p):
    wood = mat('Rafter', '4E3828')
    seat = mat('ChairCushion', '5E3A4A')
    porcelain = mat('DollPorcelain', 'D8C8B4', rough=.35)
    dress = mat('DollDress', '7A4A6A')
    hair = mat('DollHair', '3A2418')
    eye = mat('DollEye', '1A1A22')
    for s in [-1, 1]:
        p.loft([(s * .26, -.45 + .45 * (1 - cos(t * pi)) * 0 + .9 * t, .06 * (2 * t - 1) ** 2 * 1.2) for t in [i / 8 for i in range(9)]],
               [.025] * 9, wood, 4)
        p.bar((s * .24, -.25, .07), (s * .24, -.25, .45), .022, wood)
        p.bar((s * .24, .25, .07), (s * .24, .3, 1.15), .022, wood)
        p.bar((s * .24, -.25, .62), (s * .24, .28, .66), .02, wood)
        p.bar((s * .24, -.25, .45), (s * .24, -.25, .62), .02, wood)
    p.box((0, 0, .46), (.52, .52, .05), wood)
    p.box((0, 0, .5), (.46, .46, .05), seat)
    for k in range(5):
        x = -.18 + k * .09
        p.bar((x, .27, .5), (x, .3, 1.1), .012, wood)
    p.bar((-.26, .3, 1.12), (.26, .3, 1.12), .03, wood)
    # a porcelain doll sitting very straight
    p.lathe([(.52, .12, .1), (.62, .11, .08), (.75, .06, .05), (.8, .0)], dress, 10, center=(0, .02, 0))
    p.ico((0, .02, .88), .08, porcelain, 2)
    p.ico((0, .04, .92), (.085, .08, .06), hair, 1)
    for s in [-1, 1]:
        p.ico((s * .03, -.05, .88), .012, eye, 1)
        p.bar((s * .07, .0, .74), (s * .1, -.08, .62), .015, porcelain)
        p.bar((s * .05, -.05, .55), (s * .06, -.22, .54), .02, porcelain)


ATTIC_PROPS = {'att_trunk': att_trunk, 'att_boxes': att_boxes, 'att_dressform': att_dressform, 'att_sheet': att_sheet,
               'att_radio': att_radio, 'att_chair': att_chair}


# ================================================================== BASEMENT 地下室（霜 / 水）
def icicles(p, x0, x1, z, d, m, n=6, length=.25):
    for k in range(n):
        x = x0 + (x1 - x0) * (k + random.uniform(.1, .9)) / n
        L = length * random.uniform(.4, 1.0)
        p.cone((x, -d, z), (x + random.uniform(-.01, .01), -d, z - L), .02 + .015 * random.random(), m, 4, j=0)


def frost_patch(p, x, z, r, m, d=.1, n=9):
    for k in range(n):
        a = random.uniform(0, tau)
        q = V(x + cos(a) * r * random.random(), -d, z + sin(a) * r * random.random())
        L = random.uniform(.08, .2)
        b = random.uniform(0, tau)
        p.cone(q, q + V(cos(b) * L, -random.uniform(0, .05), sin(b) * L), .025, m, 3, j=0)


def basement():
    w, h = W8, H
    stone = mat('FieldStone', '434548')
    stone2 = mat('FieldStoneB', '35383C')
    mortar = mat('Mortar', '24262A')
    lime = mat('Whitewash', '6C6E6A')
    wood = mat('StairWood', '4A3A2C')
    wood2 = mat('StairWoodB', '3A2D23')
    iron = mat('AtticIron', '2A282A', rough=.5)
    pipe = mat('Pipe', '5A4F45', rough=.4)
    rust = mat('Rust', '6A3A22')
    ice = mat('Ice', 'A8D4EC', .25, rough=.12)
    frost = mat('Frost', 'C6E2F2', .12)
    glass = mat('NightSky', '902734', .42)
    doorlight = mat('Nightlight', 'FFAD54', .96)
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    jarglass = mat('JarGlass', '6E8F86', rough=.2)
    jam = mat('Jam', '7A1F2A')
    pickle = mat('Pickles', '6F7A2E')
    peach = mat('Peaches', 'B8742E')
    shadow = mat('Caulk', '1B1C2A')
    for side in range(4):
        p = wall_part(side, 1401)
        plaque(p, 0, 0, h / 2, w * 2 + .15, .162, h, mortar)
        # rough coursed stone, whitewash flaking off above 1.6 m
        z = 0
        r = 0
        while z < h:
            ch = random.uniform(.2, .3)
            x = -w + (.15 if r % 2 else 0)
            while x < w:
                cw = random.uniform(.35, .6)
                if z > 1.6 and random.random() < .7:
                    plaque(p, x + cw / 2, .1, z + ch / 2, cw - .02, .04, ch - .02, lime)
                else:
                    p.box((x + cw / 2, -.1 - random.uniform(0, .03), z + ch / 2), (cw - .04, .08, ch - .04), stone if random.random() > .4 else stone2,
                          rot=(0, random.uniform(-.04, .04), 0), j=.01)
                x += cw
            z += ch
            r += 1
        # pipes along the wall with frost and icicles
        rod(p, -w, 3.1, w, 3.1, .06, pipe, .28, 8)
        rod(p, -w, 2.9, w, 2.9, .035, rust, .2, 6)
        for k in range(-4, 5):
            p.torus((k * 1.1, -.28, 3.1), .07, .02, iron, 'X', 8)
        icicles(p, -w, w, 3.03, .28, ice, 18, .3)
        for c in [-1, 1]:
            frost_patch(p, c * (w - .35), h - .4, .6, frost, .12, 14)
            frost_patch(p, c * (w - .3), .3, .5, frost, .12, 8)
        if side == 0:
            # window well: a small barred window high up; the moon looks down into it
            frame(p, .12, 2.1, 1.5, 1.0, .1, wood, glass, bar=.09)
            for k in range(5):
                rod(p, .12 - .6 + k * .3, 1.6, .12 - .6 + k * .3, 2.6, .018, iron, .2, 5)
            plaque(p, .12, .35, 1.55, 1.7, .5, .08, stone)
            p.ico((.12, -.35, 1.62), (.7, .2, .06), frost, 1)        # snow drifted on the sill
            icicles(p, -.6, .8, 1.55, .5, ice, 7, .25)
            # preserves on a plank shelf
            for zz in [.9, 1.3]:
                shelf(p, -2.6, zz, 1.8, .3, wood, iron)
                for k in range(6):
                    jar(p, -3.3 + k * .28, -.15, zz + .02, .06, .17 + .03 * (k % 2), jarglass, rust, [jam, pickle, peach][k % 3])
        elif side == 1:
            # stairs climbing to the only door, which opens from the other side
            for k in range(9):
                x = -3.2 + k * .5
                z = .2 * (k + 1)
                p.box((x, -.45, z - .03), (.48, .75, .05), wood)
                p.box((x - .22, -.45, z / 2), (.04, .75, z), wood2)
            p.bar((-3.5, -.85, .0), (1.0, -.85, 1.8), .05, wood2, 4)
            for k in range(6):
                x = -3.0 + k * .8
                zz = (x + 3.45) * .4
                rod(p, x, zz, x, zz + .9, .025, wood2, .85, 4)
            p.bar((-3.0, -.85, .95), (1.0, -.85, 2.75), .03, wood, 4)
            p.box((1.6, -.45, 1.77), (1.1, .8, .07), wood)       # landing
            p.box((1.6, -.45, .9), (.1, .1, 1.8), wood2)
            n0 = mark(p)
            door(p, 1.65, wood2, wood, doorlight, brass, w=.9, h=2.0)
            for v in since(p, n0):
                v.co.z += 1.8
            p.box((1.65, -.2, 1.84), (.95, .04, .03), doorlight)     # light under the door
            p.box((2.1, -.22, 2.9), (.14, .06, .04), iron)            # bolt on the wrong side? no: a hasp, locked
            p.ico((2.1, -.24, 2.86), .04, brass, 1)
            icicles(p, .6, 2.6, 1.73, .82, ice, 6, .2)
        elif side == 2:
            # cold furnace with its ducts, coal chute
            p.lathe([(0, .55), (1.4, .5), (1.6, .3), (1.7, .0)], iron, 14, center=(-.8, -.7, 0))
            p.box((-.8, -1.2, .5), (.4, .05, .35), shadow)
            for k in range(3):
                a = -.8 + k * .5
                p.bar((-.8 + (k - 1) * .3, -.7, 1.6), (-.8 + (k - 1) * .9, -.15, 3.3), .12, pipe, 8)
            frost_patch(p, -.8, 1.0, .6, frost, .9, 12)
            p.box((1.8, -.3, .9), (.8, .5, .06), iron, rot=(.6, 0, 0))
            p.box((1.8, -.2, .2), (1.0, .5, .4), shadow)
            for k in range(6):
                p.ico((1.5 + k * .12, -.4, .1 + .05 * (k % 2)), .07, mat('Coal', '141416'), 1)
            sash(p, 2.4, 2.4, .8, .5, .1, wood, glass, cols=2, rows=1)
        else:
            for k in range(3):
                p.box((-2 + k * .9, -.35, .3 + .1 * k), (.7, .55, .6 + .2 * k), wood2 if k % 2 else wood, rot=(0, 0, .1 * k), j=.01)
            frost_patch(p, -1, 1.0, .8, frost, .4, 10)
        place_wall(p, side)


def bas_boiler(p):
    iron = mat('AtticIron', '2A282A', rough=.5)
    pipe = mat('Pipe', '5A4F45', rough=.4)
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    frost = mat('Frost', 'C6E2F2', .12)
    ice = mat('Ice', 'A8D4EC', .25, rough=.12)
    face = mat('GaugeFace', 'D8CFB4', .1)
    cold = mat('PilotCold', '7FC8FF', 1.6)
    p.lathe([(0, .3), (.08, .34), (.9, .33), (1.0, .26), (1.08, .12), (1.1, .0)], iron, 14)
    for z in [.2, .55, .85]:
        p.torus((0, 0, z), .345, .02, pipe, segs=14)
    p.box((0, -.33, .32), (.26, .04, .22), iron)
    p.box((0, -.35, .32), (.18, .02, .12), cold)              # the pilot light burns blue: it is cold inside
    p.bar((0, 0, 1.05), (0, 0, 1.4), .09, pipe, 8)
    p.bar((0, 0, 1.4), (.0, .35, 1.6), .09, pipe, 8)
    p.disc((.2, -.29, .7), (.5, -1, 0), .07, face, 12)
    p.torus((.2, -.3, .7), .075, .012, brass, 'Y', 12)
    p.bar((.2, -.31, .7), (.24, -.33, .75), .005, iron, 3)
    p.bar((.32, -.05, .5), (.42, -.05, .5), .03, pipe, 6)
    p.torus((.45, -.05, .5), .06, .015, mat('Rust', '6A3A22'), 'X', 8)
    for k in range(10):
        a = k * tau / 10
        p.cone((.31 * cos(a), .31 * sin(a), 1.0), (.33 * cos(a), .33 * sin(a), 1.0 - random.uniform(.05, .2)), .02, ice, 3)
    for k in range(14):
        a = random.uniform(0, tau)
        zz = random.uniform(.1, 1.0)
        q = V(.34 * cos(a), .34 * sin(a), zz)
        b = random.uniform(0, tau)
        p.cone(q, q + V(cos(a) * .03, sin(a) * .03, 0) + V(0, 0, .1 * sin(b)) + V(cos(a + 1.6) * .1 * cos(b), sin(a + 1.6) * .1 * cos(b), 0), .02, frost, 3)


def bas_shelf(p):
    iron = mat('ShelfIron', '3A3C40', rough=.45)
    can = mat('PaintCan', '6E7478', rough=.3)
    red = mat('PaintRed', '7A2A2A')
    jarglass = mat('JarGlass', '6E8F86', rough=.2)
    jam = mat('Jam', '7A1F2A')
    peach = mat('Peaches', 'B8742E')
    rust = mat('Rust', '6A3A22')
    frost = mat('Frost', 'C6E2F2', .12)
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.box((s * .38, t * .2, .75), (.04, .04, 1.5), iron)
    for z in [.08, .55, 1.0, 1.45]:
        p.box((0, 0, z), (.8, .44, .025), iron)
    for k in range(3):
        x = -.24 + k * .24
        p.lathe([(.1, .1), (.32, .1), (.33, .0)], can, 10, center=(x, 0, 0))
        p.disc((x, -.1, .2), (0, -1, 0), .06, red if k != 1 else mat('PaintBlue', '2E4A6A'), 8)
        p.torus((x, 0, .33), .1, .01, can, segs=10)
    for k in range(5):
        jar(p, -.3 + k * .15, .02, .57, .055, .16, jarglass, rust, [jam, peach][k % 2])
    for k in range(4):
        jar(p, -.28 + k * .19, -.02, 1.02, .07, .2, jarglass, rust, [peach, jam, None][k % 3])
    p.box((.05, .0, 1.55), (.5, .3, .18), mat('Cardboard', '6E5A42'), rot=(0, 0, .08))
    for k in range(8):
        p.ico((random.uniform(-.38, .38), -.2, random.choice([.1, .57, 1.02, 1.47])), (.05, .02, .02), frost, 1)


def bas_washer(p):
    enamel = mat('WasherEnamel', '8C9A9A', rough=.35)
    iron = mat('AtticIron', '2A282A', rough=.5)
    roller = mat('Roller', 'C8C0B0', rough=.4)
    water = mat('BasinWater', '447DA3', .24)
    ice = mat('Ice', 'A8D4EC', .25, rough=.12)
    linen = mat('TeaTowel', 'C8BCA2')
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.bar((s * .25, t * .25, 0), (s * .22, t * .22, .35), .025, iron)
    p.lathe([(.32, .26), (.36, .3), (.86, .33), (.9, .35), (.92, .3)], enamel, 14, cap1=False)
    p.disc((0, 0, .85), (0, 0, 1), .32, ice, 14)               # the wash water froze solid
    p.loft([(.0, .1, .87), (.1, -.05, .92), (.2, .05, .9), (.15, .15, .86)], [.05, .06, .05, .04], linen, 6)
    for s in [-1, 1]:
        p.bar((s * .24, .0, .9), (s * .24, .0, 1.35), .025, iron)
    for z in [1.18, 1.27]:
        p.bar((-.24, 0, z), (.24, 0, z), .045, roller, 10)
    p.bar((.24, 0, 1.22), (.36, 0, 1.22), .015, iron)
    p.bar((.36, 0, 1.22), (.36, -.12, 1.08), .015, iron)
    p.bar((.36, -.12, 1.08), (.36, -.2, 1.08), .025, mat('Roller', 'C8C0B0', rough=.4))
    icicles(p, -.3, .3, .9, .3, ice, 5, .2)


def bas_freezer(p):
    enamel = mat('FreezerWhite', 'A9AEAE', rough=.35)
    seal = mat('Seal', '202224')
    chrome = mat('Chrome', 'B9BBB8', rough=.18)
    cold = mat('ColdGlow', '9FD8FF', 1.4)
    frost = mat('Frost', 'C6E2F2', .12)
    ice = mat('Ice', 'A8D4EC', .25, rough=.12)
    p.box((0, 0, .03), (.8, .56, .06), seal)
    p.lathe([(.05, .4, .27), (.78, .4, .27), (.8, .38, .25)], enamel, 4, phase=pi / 4)
    p.box((0, 0, .8), (.7, .44, .02), cold)
    n0 = mark(p)
    p.box((0, .0, .84), (.84, .6, .08), enamel)
    p.box((0, -.31, .82), (.2, .04, .04), chrome)
    turn(p, n0, Matrix.Rotation(-.32, 3, 'X'), (0, .3, .8))
    for k in range(12):
        a = random.uniform(-1, 1)
        p.ico((a * .38, -.3 + random.uniform(0, .6), .82), (.06, .05, .03), frost, 1)
    icicles(p, -.38, .38, .8, .29, ice, 6, .18)
    p.box((.0, -.29, .5), (.5, .01, .14), mat('FreezerBadge', '6E7478'))


def bas_crates(p):
    wood = mat('CrateWood', '5A4330')
    wood2 = mat('CrateWoodB', '473426')
    frost = mat('Frost', 'C6E2F2', .12)
    iron = mat('AtticIron', '2A282A', rough=.5)
    flame = mat('Candle', 'FFC46B', 2.2)
    glass = mat('LanternGlass', 'E8C88A', .6, alpha=.6)
    for x, y, z, sz, r in [(-.15, .1, 0, .55, .1), (.24, -.12, 0, .42, -.2), (-.1, .05, .55, .45, .35)]:
        n0 = mark(p)
        p.box((0, 0, sz / 2), (sz, sz, sz), wood)
        for k in range(3):
            p.box((0, -sz / 2 - .005, .08 + k * (sz - .16) / 2), (sz + .01, .015, .07), wood2)
            p.box((-sz / 2 - .005, 0, .08 + k * (sz - .16) / 2), (.015, sz + .01, .07), wood2)
        p.box((0, 0, sz + .005), (sz, sz, .01), frost)
        turn(p, n0, Matrix.Rotation(r, 3, 'Z'), (0, 0, 0))
        for v in since(p, n0):
            v.co += V(x, y, z)
    # an oil lantern left on top, still burning
    c = V(-.1, .05, 1.0)
    p.lathe([(c.z, .07), (c.z + .03, .07), (c.z + .03, .05)], iron, 8, center=c)
    p.lathe([(c.z + .03, .05), (c.z + .2, .06), (c.z + .22, .0)], glass, 8, center=c)
    p.cone(c + V(0, 0, .07), c + V(0, 0, .14), .018, flame, 5)
    p.lathe([(c.z + .21, .06), (c.z + .26, .03), (c.z + .27, .0)], iron, 8, center=c)
    p.torus(c + V(0, 0, .3), .04, .006, iron, 'X', 8)


def bas_trike(p):
    red = mat('TrikeRed', '7A2424', rough=.35)
    chrome = mat('Chrome', 'B9BBB8', rough=.18)
    tire = mat('Tire', '1A1A1C')
    seat = mat('TrikeSeat', '2A2A2E')
    ice = mat('Ice', 'A8D4EC', .25, rough=.12)
    frost = mat('Frost', 'C6E2F2', .12)
    sled = mat('SledWood', '6E4A2E')
    # a sled leaning behind
    for s in [-1, 1]:
        p.loft([(s * .2, .35, .0), (s * .2, .3, .5), (s * .2, .22, .82), (s * .2, .12, .86)], [.015] * 4, chrome, 4)
    for k in range(5):
        p.box((0, .3 - .02 * k, .12 + k * .15), (.46, .04, .1), sled, rot=(-.25, 0, 0))
    # a child's tricycle, rimed over
    p.torus((0, -.3, .26), .24, .03, tire, 'X', 16, 4)
    p.torus((0, -.3, .26), .2, .01, chrome, 'X', 12, 4)
    for k in range(6):
        a = k * tau / 6
        p.bar((0, -.3, .26), (0, -.3 + .2 * cos(a), .26 + .2 * sin(a)), .006, chrome, 3)
    for s in [-1, 1]:
        p.torus((s * .2, .12, .12), .12, .025, tire, 'X', 12, 4)
    p.bar((-.2, .12, .12), (.2, .12, .12), .015, chrome)
    p.bar((0, -.3, .26), (0, -.2, .62), .02, red)
    p.bar((0, -.18, .4), (0, .12, .2), .025, red)
    p.bar((-.18, -.2, .64), (.18, -.2, .64), .015, chrome)
    for s in [-1, 1]:
        p.bar((s * .18, -.2, .64), (s * .22, -.2, .62), .025, seat)
    p.ico((0, .04, .36), (.1, .08, .03), seat, 1)
    for k in range(8):
        p.cone((random.uniform(-.2, .2), random.uniform(-.3, .12), .22), (random.uniform(-.2, .2), random.uniform(-.3, .12), .12), .012, ice, 3)
    for k in range(6):
        p.ico((random.uniform(-.25, .25), random.uniform(-.4, .3), 0), (.12, .1, .015), frost, 1)


BASEMENT_PROPS = {'bas_boiler': bas_boiler, 'bas_shelf': bas_shelf, 'bas_washer': bas_washer, 'bas_freezer': bas_freezer,
                  'bas_crates': bas_crates, 'bas_trike': bas_trike}


# ================================================================== MASTER BEDROOM 主卧（雾 / 梦）
def master():
    w, h = W8, H
    paper = mat('Damask', '3A2236')
    paper2 = mat('DamaskMotif', '4E2E46')
    panel = mat('Walnut', '2E1C1C')
    panel2 = mat('WalnutRaised', '3C2624')
    gold = mat('Brass', 'C18C45', rough=.35)
    velvet = mat('Velvet', '4A1A2A')
    velvet2 = mat('VelvetFold', '62263A')
    glass = mat('NightSky', '902734', .42)
    marble = mat('Marble', '7E7A70', rough=.3)
    shadow = mat('Caulk', '1B1C2A')
    doorlight = mat('Nightlight', 'FFAD54', .96)
    flame = mat('Candle', 'FFC46B', 2.2)
    wax = mat('Wax', 'D8CCB0')
    mirror = mat('Mirror', '779BA5', .14, rough=.14)
    skin = mat('PortraitSkin', '8A7A6E')
    bark = mat('Sycamore', '100F20')
    for side in range(4):
        p = wall_part(side, 1501)
        plaque(p, 0, 0, h / 2, w * 2 + .15, .162, h, paper)
        # damask motif: diamonds of small gold-less ornaments
        for r in range(6):
            for k in range(-11, 12):
                x = k * .45 + (.225 if r % 2 else 0)
                z = 1.55 + r * .36
                if abs(x) < w - .1:
                    p.box((x, -.085, z), (.07, .01, .07), paper2, rot=(0, pi / 4, 0), j=0)
                    p.box((x, -.085, z), (.16, .008, .025), paper2, j=0)
        # wainscot: raised panels to 1.25 m (broken by the door on the north wall)
        spans = [(-w, 1.75), (3.05, w)] if side == 1 else [(-w, w)]
        for a0, a1 in spans:
            plaque(p, (a0 + a1) / 2, .1, .63, a1 - a0, .04, 1.25, panel)
            plaque(p, (a0 + a1) / 2, .14, 1.27, a1 - a0, .1, .06, gold)
            plaque(p, (a0 + a1) / 2, .12, .06, a1 - a0, .1, .12, panel2)
        for k in range(-6, 7):
            if side == 1 and abs(k * .82 - 2.4) < 1.0:
                continue
            frame(p, k * .82, .66, .64, .8, .13, panel2, panel, bar=.035)
        plaque(p, 0, .08, h - .12, 2 * w, .24, .24, panel2)
        plaque(p, 0, .1, h - .28, 2 * w, .06, .04, gold)
        if side == 0:
            # tall window, heavy drapes held back with tassels
            sash(p, .12, 2.05, 1.9, 2.6, .1, panel2, glass, cols=2, rows=4)
            branches(p, .12, .8, 3.2, .8, .14, bark, 2)
            for s in [-1, 1]:
                q = []
                for k, (z, b, off) in enumerate([(.02, .55, .05), (.6, .5, .05), (1.25, .24, .3), (1.45, .26, .3), (2.6, .7, .05), (3.45, .85, -.05)]):
                    q.append([V(.12 + s * (1.15 + b * (i / 12 - .5) + off), -.3 + .08 * cos(i * pi * .77), z) for i in range(13)])
                p.rings(q, velvet, closed=False, tri=True, j=.006)
                for k in range(6):
                    a = q[k][3]
                    p.bar(a + V(0, -.02, 0), a + V(0, -.02, .4 if k < 5 else .1), .02, velvet2, 4, j=0)
                p.torus((.12 + s * 1.3, -.42, 1.35), .14, .03, gold, 'Z', 10)
                p.cone((.12 + s * 1.38, -.45, 1.3), (.12 + s * 1.38, -.45, .95), .05, gold, 6)
            p.box((.12, -.3, 3.48), (2.9, .3, .35), velvet2, j=0)
            for k in range(8):
                p.ico((.12 - 1.3 + k * .37, -.46, 3.3), (.17, .06, .1), velvet, 1)
        elif side == 1:
            # cold fireplace, the parents' portrait above it, the door
            p.box((-.6, -.3, .62), (1.9, .5, 1.24), marble, j=0)
            p.box((-.6, -.42, .42), (1.1, .3, .84), shadow, j=0)
            p.box((-.6, -.42, 1.26), (2.2, .7, .08), marble, j=0)
            for s in [-1, 1]:
                p.lathe([(1.3, .06), (1.32, .03), (1.5, .025), (1.53, .05)], gold, 8, center=(-.6 + s * .8, -.5, 0))
                p.bar((-.6 + s * .8, -.5, 1.53), (-.6 + s * .8, -.5, 1.7), .02, wax)
                p.cone((-.6 + s * .8, -.5, 1.7), (-.6 + s * .8, -.5, 1.78), .012, flame, 5)
            for k in range(5):
                p.ico((-.9 + k * .15, -.45, .1), (.08, .06, .05), mat('Ash', '3A3836'), 1)
            # portrait: two figures, the faces left blank
            frame(p, -.6, 2.45, 1.5, 1.1, .1, gold, mat('PortraitDark', '2A2230'), bar=.09)
            for s in [-1, 1]:
                p.ico((-.6 + s * .3, -.14, 2.62), (.13, .02, .16), skin, 2)
                p.ico((-.6 + s * .3, -.14, 2.15), (.24, .02, .3), mat('PortraitCoat', '1E1A26'), 1)
            door(p, 2.4, panel2, gold, doorlight, gold, w=1.0, h=2.4, ajar=-.55)
            picture(p, -2.8, 2.3, .4, .55, .1, gold, mirror)
        elif side == 2:
            # a tall oval mirror between two sconces
            p.disc((2.4, -.12, 2.0), (0, -1, 0), (.45, .75), mirror, 20)
            p.torus((2.4, -.14, 2.0), .5, .05, gold, 'Y', 20, 5, sa=.9, sb=1.5)
            for s in [-1, 1]:
                p.bar((2.4 + s * .8, -.1, 2.2), (2.4 + s * .8, -.3, 2.25), .02, gold)
                p.lathe([(2.25, .05), (2.28, .03)], gold, 8, center=(2.4 + s * .8, -.3, 0))
                p.bar((2.4 + s * .8, -.3, 2.28), (2.4 + s * .8, -.3, 2.42), .018, wax)
                p.cone((2.4 + s * .8, -.3, 2.42), (2.4 + s * .8, -.3, 2.5), .011, flame, 5)
            p.box((-1.4, -.3, 1.0), (1.4, .5, 2.0), panel2, j=0)
            p.box((-1.4, -.56, 1.0), (.02, .02, 1.8), gold, j=0)
            for s in [-1, 1]:
                p.ico((-1.4 + s * .08, -.58, 1.0), .03, gold, 1)
        else:
            p.box((0, -.25, 1.2), (3, .4, 2.4), panel2, j=0)
            for k in range(4):
                plaque(p, 0, .46, .3 + k * .6, 2.8, .04, .04, panel)
                for i in range(14):
                    p.box((-1.35 + i * .2, -.3, .5 + k * .6), (.06 + .03 * (i % 3), .25, .36 + .06 * (i % 2)), [velvet, paper2, panel, gold][(i + k) % 4])
        place_wall(p, side)


def mas_bed(p):
    wood = mat('Walnut', '2E1C1C')
    wood2 = mat('WalnutRaised', '3C2624')
    sheet = mat('SheetGrey', 'A8A092')
    quilt = mat('Velvet', '4A1A2A')
    quilt2 = mat('VelvetFold', '62263A')
    gauze = mat('Gauze', '6E5470')
    gold = mat('Brass', 'C18C45', rough=.35)
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.lathe([(0, .04), (.25, .035), (.3, .05), (.35, .03), (1.75, .025), (1.8, .045), (1.85, 0)], wood, 6, center=(s * .38, t * .4, 0))
    p.box((0, 0, .3), (.74, .82, .16), wood2)
    p.box((0, .02, .44), (.7, .76, .14), sheet)
    p.box((0, .42, .7), (.76, .04, .5), wood2)
    p.box((0, .42, .96), (.4, .05, .12), gold)
    for k in range(2):
        p.ico((-.15 + .3 * k, .28, .56), (.15, .09, .06), sheet, 2)
    # quilt thrown back, a dent where someone lay
    p.rings([[V(x, y, .52 + .02 * sin(x * 13 + y * 5)) for x in [-.37, -.2, 0, .2, .37]] for y in [-.42, -.2, 0, .12]], quilt, closed=False, tri=True)
    for x in [-.38, .38]:
        p.box((x, -.15, .4), (.02, .55, .22), quilt2)
    p.ico((.1, .1, .52), (.12, .2, .03), sheet, 1)
    # canopy frame; curtains gathered at the head posts, a valance all round
    p.box((0, 0, 1.85), (.84, .9, .05), wood2)
    for s in [-1, 1]:
        p.box((s * .42, 0, 1.76), (.03, .9, .16), quilt)
        p.box((0, s * .44, 1.76), (.86, .03, .16), quilt)
        p.lathe([(1.78, .05), (1.2, .09), (.9, .05), (.5, .1), (.3, .08)], gauze, 8, center=(s * .38, .4, 0), tri=True)
        p.torus((s * .38, .4, .9), .06, .015, gold, segs=8)


def mas_vanity(p):
    wood = mat('Walnut', '2E1C1C')
    wood2 = mat('WalnutRaised', '3C2624')
    gold = mat('Brass', 'C18C45', rough=.35)
    mirror = mat('Mirror', '779BA5', .14, rough=.14)
    rose = mat('PerfumeRose', 'B0627A', rough=.15)
    green = mat('PerfumeGreen', '5A8A6A', rough=.15)
    powder = mat('Powder', 'D8C8B4')
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.loft([(s * .36, t * .18, 0), (s * .34, t * .17, .35), (s * .36, t * .18, .7)], [.025, .02, .03], wood, 5)
    p.box((0, 0, .73), (.84, .42, .06), wood2)
    for s in [-1, 1]:
        p.box((s * .25, -.05, .6), (.3, .32, .2), wood)
        p.ico((s * .25, -.22, .6), .02, gold, 1)
    p.disc((0, .17, 1.22), (0, -1, 0), (.28, .4), mirror, 20)
    p.torus((0, .16, 1.22), .3, .03, wood2, 'Y', 20, 4, sb=1.4)
    p.bar((0, .19, .76), (0, .19, .82), .03, wood2)
    for i, (x, m) in enumerate([(-.3, rose), (-.2, green), (.28, rose)]):
        p.lathe([(.76, .04), (.82, .05), (.86, .02), (.9, .01), (.92, .02)], m, 8, center=(x, -.05, 0))
    p.ico((-.3, -.05, .94), .022, gold, 1)
    p.lathe([(.76, .07), (.8, .07), (.81, 0)], powder, 10, center=(.12, -.08, 0))
    p.ico((.12, -.08, .82), (.05, .05, .02), mat('Puff', 'E8D8D0'), 1)
    p.box((-.05, -.1, .77), (.12, .02, .015), gold, rot=(0, 0, .5))


def mas_armchair(p):
    wood = mat('Walnut', '2E1C1C')
    cloth = mat('ArmchairWine', '5A2232')
    cloth2 = mat('ArmchairShade', '42182A')
    paper = mat('Newspaper', 'A8A08C')
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.cone((s * .3, t * .27, .18), (s * .31, t * .28, 0), .035, wood, 5)
    p.box((0, .02, .3), (.68, .62, .24), cloth)
    p.box((0, -.04, .46), (.56, .52, .1), cloth2)
    p.lathe([(.4, .3, .08, .28), (.85, .32, .1, .28), (1.08, .27, .09, .26), (1.15, .0, .0, .26)], cloth, 10)
    for s in [-1, 1]:
        p.box((s * .31, .0, .5), (.1, .6, .2), cloth)
        p.ico((s * .31, -.28, .6), (.07, .07, .07), cloth2, 1)
        p.ico((s * .27, .2, .92), (.08, .12, .2), cloth2, 1)        # wings
    n0 = mark(p)
    p.box((.08, -.08, .54), (.36, .26, .01), paper)
    turn(p, n0, Matrix.Rotation(.4, 3, 'Z') @ Matrix.Rotation(.3, 3, 'X'), (.08, -.08, .54))
    p.ico((-.18, -.1, .53), (.08, .02, .015), mat('Pipe', '5A4F45', rough=.4), 1)


def mas_clock(p):
    wood = mat('Walnut', '2E1C1C')
    wood2 = mat('WalnutRaised', '3C2624')
    gold = mat('Brass', 'C18C45', rough=.35)
    face = mat('ClockFace', 'D8CFB4', .15)
    glass = mat('ClockGlass', '2A3040', rough=.1)
    hand = mat('Caulk', '1B1C2A')
    p.box((0, 0, .1), (.5, .36, .2), wood2)
    p.box((0, 0, .85), (.38, .28, 1.3), wood)
    p.box((0, -.145, .85), (.24, .02, .9), glass)
    p.bar((0, -.13, 1.25), (.06, -.13, .66), .006, gold, 3)
    p.disc((.06, -.135, .64), (0, -1, 0), .07, gold, 12)
    for k in range(3):
        p.bar((-.06 + k * .06, -.13, 1.25), (-.06 + k * .06, -.13, .9 - .1 * k), .006, gold, 3)
        p.lathe([(.85 - .1 * k, .022), (.95 - .1 * k, .022)], gold, 6, center=(-.06 + k * .06, -.13, 0))
    p.box((0, 0, 1.75), (.46, .32, .5), wood2)
    p.disc((0, -.165, 1.75), (0, -1, 0), .17, face, 16)
    p.torus((0, -.17, 1.75), .18, .02, gold, 'Y', 16)
    p.bar((0, -.18, 1.75), (0, -.18, 1.88), .008, hand, 3)
    p.bar((0, -.18, 1.75), (-.1, -.18, 1.7), .008, hand, 3)
    p.rings([[V(-.25, -.17, 2.0), V(0, -.17, 2.16), V(.25, -.17, 2.0)], [V(-.25, .17, 2.0), V(0, .17, 2.16), V(.25, .17, 2.0)]], wood, cap0=True, cap1=True)
    for s in [-1, 0, 1]:
        p.ico((s * .2, -.17, 2.05 + (.13 if s == 0 else 0)), .03, gold, 1)


def mas_nightstand(p):
    wood = mat('Walnut', '2E1C1C')
    wood2 = mat('WalnutRaised', '3C2624')
    gold = mat('Brass', 'C18C45', rough=.35)
    shade = mat('LampShade', 'E8B878', 1.3)
    glass = mat('WaterGlass', 'A8C8D8', .1, alpha=.5)
    pills = mat('PillBottle', '8A5A2A', rough=.2)
    p.box((0, 0, .32), (.5, .42, .56), wood)
    p.box((0, 0, .62), (.56, .48, .04), wood2)
    for z in [.2, .45]:
        p.box((0, -.215, z), (.42, .02, .18), wood2)
        p.ico((0, -.23, z), .018, gold, 1)
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.cone((s * .22, t * .18, .05), (s * .22, t * .18, -0.0), .03, wood, 4)
    p.lathe([(.64, .09), (.67, .08), (.75, .04), (.95, .025)], gold, 10, center=(-.1, .06, 0))
    p.lathe([(.9, .2), (1.15, .11)], shade, 12, center=(-.1, .06, 0), cap0=False, cap1=False)
    p.lathe([(.64, .04), (.78, .045), (.79, .0)], glass, 10, center=(.15, -.08, 0))
    p.lathe([(.64, .03), (.72, .03), (.75, .02)], pills, 8, center=(.16, .12, 0))
    p.box((.06, .12, .65), (.16, .22, .03), mat('BookCover', '2A3A4A'))
    p.box((.06, .12, .68), (.15, .2, .03), mat('BookCover2', '4A2A2A'))


def mas_cradle(p):
    wood = mat('CradleWood', '4A3A30')
    lace = mat('CradleLace', '8E8478')
    gold = mat('Brass', 'C18C45', rough=.35)
    star = mat('MobileStar', 'FFE0A0', 1.2)
    moon = mat('MobileMoon', 'C8D0E0', .6)
    for s in [-1, 1]:
        p.loft([(s * .35, -.3 + .6 * t, .06 * (2 * t - 1) ** 2 * 2) for t in [i / 8 for i in range(9)]], [.03] * 9, wood, 4)
        p.bar((s * .3, -.2, .06), (s * .3, -.1, .3), .025, wood)
        p.bar((s * .3, .2, .06), (s * .3, .1, .3), .025, wood)
    p.lathe([(.3, .28, .2), (.32, .32, .23), (.6, .36, .26), (.62, .38, .28)], wood, 14, cap1=False, cap0=True)
    p.lathe([(.6, .37, .27), (.66, .4, .29), (.56, .4, .3)], lace, 14, tri=True)
    p.ico((0, .02, .5), (.26, .2, .06), lace, 1)
    # the hood and a mobile: a moon and stars that turn by themselves
    p.lathe([(.6, .36, .26, .12), (.8, .3, .22, .18), (.9, .18, .14, .2), (.93, 0, 0, .2)], lace, 12, tri=True)
    p.bar((0, -.2, .9), (0, -.2, 1.25), .012, gold)
    p.bar((-.2, -.2, 1.25), (.2, -.2, 1.25), .01, gold)
    for x, m, r in [(-.2, star, .05), (0, moon, .07), (.2, star, .045)]:
        p.bar((x, -.2, 1.25), (x, -.2, 1.08), .004, gold, 3)
        if m == star:
            for k in range(5):
                a = k * tau / 5
                p.cone((x, -.2, 1.05), (x + r * cos(a), -.2, 1.05 + r * sin(a)), .02, m, 3)
        else:
            p.ico((x, -.2, 1.03), (r, .02, r), m, 2)


MASTER_PROPS = {'mas_bed': mas_bed, 'mas_vanity': mas_vanity, 'mas_armchair': mas_armchair, 'mas_clock': mas_clock,
                'mas_nightstand': mas_nightstand, 'mas_cradle': mas_cradle}


# ================================================================== BACKYARD 后院（草）, also the garden's scenery
def picket_fence(p, w, d, m, cap, rail, height=1.1, gap=.16):
    k = -w
    i = 0
    while k < w:
        hh = height + .06 * sin(i * 2.7) - (.25 if i % 11 == 7 else 0)
        n0 = mark(p)
        p.box((k, -d, hh / 2), (.1, .03, hh), m, j=.004)
        p.cone((k, -d, hh), (k, -d, hh + .09), .07, cap, 4, j=0)
        turn(p, n0, Matrix.Rotation(.05 * sin(i * 1.9), 3, 'Y'), (k, -d, 0))
        k += gap
        i += 1
    for z in [.3, height - .2]:
        plaque(p, 0, d - .03, z, 2 * w, .03, .07, rail)


def hedge(p, w, d, z0, z1, m, m2, n=40):
    for k in range(n):
        x = -w + 2 * w * (k + random.random()) / n
        r = random.uniform(.35, .55)
        p.ico((x, -d - random.uniform(0, .2), random.uniform(z0, z1)), (r, r * .8, r), m if k % 3 else m2, 1, j=.03)


def grass_tufts(p, x0, x1, d0, d1, m, n=30, hgt=.35):
    for k in range(n):
        x = random.uniform(x0, x1)
        y = -random.uniform(d0, d1)
        for b in range(3):
            a = random.uniform(-.5, .5)
            p.cone((x + b * .03, y, 0), (x + b * .03 + a * hgt * .5, y + random.uniform(-.05, .05), hgt * random.uniform(.5, 1.2)), .025, m, 3, j=0)


def backyard():
    w, h = W8, H
    sky = mat('NightSky', '902734', .42)
    picket = mat('Picket', '8E8878')
    picket2 = mat('PicketCap', '6E695C')
    rail = mat('FenceRail', '5C574B')
    leaf = mat('Hedge', '1F3320')
    leaf2 = mat('HedgeB', '2A4228')
    siding = mat('Siding', '3E4A56')
    siding2 = mat('SidingShadow', '2C3540')
    trim = mat('HouseTrim', '8C8A80')
    warm = mat('WarmWindow', 'FFB45A', 1.6)
    doorlight = mat('Nightlight', 'FFAD54', .96)
    roof = mat('Shingle', '24242C')
    bark = mat('Bark', '2E241E')
    bark2 = mat('BarkB', '3A2E25')
    blade = mat('LongGrass', '3A5A2A')
    rope = mat('Rope', '9A8458')
    tire = mat('Tire', '1A1A1C')
    firefly = mat('Firefly', 'D8FF7A', 3.0)
    brass = mat('KitchenBrass', 'C18C45', rough=.35)
    stone = mat('FieldStone', '434548')
    tree_far = mat('Sycamore', '100F20')
    for side in range(4):
        p = wall_part(side, 1601)
        if side in (0, 2, 3):
            # fence, hedge behind it, sky far behind (a backdrop the moon shader paints)
            plaque(p, 0, -1.9, 3.2, 2 * w + 4, .05, 6.6, sky)
            picket_fence(p, w, .05, picket, picket2, rail, 1.15 if side != 3 else .9)
            hedge(p, w, -.5, .4, 1.5 if side != 3 else 1.0, leaf, leaf2, 34)
            grass_tufts(p, -w, w, .1, .9, blade, 60, .4)
            # far trees: black silhouettes against the sky
            for k in range(7):
                x = -w + k * 1.6 + random.uniform(-.3, .3)
                if side == 0 and abs(x - .5) < 1.0:
                    continue
                base = V(x, 1.6, 0)
                top = 3.6 + random.uniform(0, 1.2)
                p.loft([base, base + V(.1, 0, top * .6), base + V(-.1, 0, top)], [.14, .08, 0], tree_far, 5)
                for b in range(4):
                    zb = 1.6 + b * .55
                    sgn = 1 if b % 2 else -1
                    p.loft([base + V(0, 0, zb), base + V(sgn * .6, 0, zb + .5), base + V(sgn * 1.0, 0, zb + .6)], [.06, .03, 0], tree_far, 4)
            for k in range(8):
                p.ico((random.uniform(-w, w), -random.uniform(.2, 1.0), random.uniform(.5, 2.2)), .025, firefly, 1, j=0)
        if side == 1:
            # the back of the house: clapboard, a lit kitchen window, the back door and its steps
            for k in range(30):
                z = k * .17
                plaque(p, 0, .05 + .012 * (k % 2), z + .085, 2 * w + .2, .05, .16, siding if k % 2 else siding2)
            plaque(p, 0, .6, 5.15, 2 * w + 1, 1.2, .15, roof)
            frame(p, -2.2, 2.1, 1.4, 1.2, .1, trim, warm, bar=.08)
            plaque(p, -2.2, .14, 2.1, .04, .04, 1.2, trim)
            plaque(p, -2.2, .14, 2.1, 1.4, .04, .04, trim)
            plaque(p, -2.2, .2, 1.45, 1.6, .16, .06, trim)
            p.ico((-2.55, -.18, 2.0), (.12, .02, .18), siding2, 1)        # someone at the window
            door(p, 1.8, mat('BackDoor', '5A3A34'), trim, doorlight, brass, w=.95, h=2.2, ajar=-.55)
            for k in range(3):
                p.box((1.8, -.3 - k * .25, .08 + .16 * (2 - k)), (1.5, .3, .16 + .32 * (2 - k) * 0 + .16), stone)
            p.lathe([(2.6, .05), (2.75, .12), (2.85, .1), (2.9, .0)], brass, 10, center=(3.0, -.25, 0))
            p.ico((3.0, -.25, 2.6), .08, warm, 2)                     # porch lamp
            p.bar((4.6, -.1, 0), (4.6, -.1, 4.9), .05, rail, 6)        # drainpipe
            grass_tufts(p, -w, w, .1, .7, blade, 50, .45)
            hedge(p, w, .25, .2, .6, leaf, leaf2, 16)
        if side == 2:
            # the treehouse tree: a huge trunk in the corner, roots over the lawn, a tire swing
            c = V(-2.2, -.9, 0)
            p.lathe([(0, .9), (.3, .7), (1.5, .62), (3.0, .58), (4.5, .65), (5.5, .9)], bark, 12, center=c, pfn=lambda i, k, t, q: q + V(.06 * sin(k * 2.1 + i), .06 * cos(k * 1.3), 0), tri=True)
            for k in range(6):
                a = k * tau / 6 + .3
                p.loft([c + V(cos(a) * .6, sin(a) * .6, .35), c + V(cos(a) * 1.2, sin(a) * 1.1, .1), c + V(cos(a) * 1.7, sin(a) * 1.5, -.05)], [.2, .12, .04], bark2, 5)
            p.loft([c + V(0, 0, 3.4), c + V(1.5, -.4, 3.8), c + V(3.2, -.6, 3.9)], [.3, .2, .12], bark, 7)
            p.bar(c + V(2.4, -.55, 3.85), c + V(2.4, -.55, 1.5), .02, rope, 4)
            p.torus(c + V(2.4, -.55, 1.2), .3, .1, tire, 'X', 14, 6)
            # rope ladder up to the treehouse
            for s in [-1, 1]:
                p.bar(c + V(s * .25, -.7, 0), c + V(s * .25, -.62, 4.6), .015, rope, 4)
            for k in range(11):
                p.box(c + V(0, -.69, .3 + k * .4), (.55, .05, .04), bark2)
            p.box(c + V(0, -.3, 4.9), (2.2, 1.4, .12), bark2)          # the treehouse's floor, above
            for k in range(5):
                p.ico((c.x + random.uniform(-2, 3), c.y + random.uniform(-.5, .5), 4.6 + random.uniform(0, 1.2)), (.8, .6, .5), leaf, 1)
        place_wall(p, side)


def garden():
    """the garden shares the backyard's layout; rose arches stand over the fence and the hedge is in flower"""
    backyard()
    rose = mat('RoseBloom', '8A1E3A', .15)
    thorn = mat('Thorn', '2A1E1A')
    p = Part('Roses', jit=.002)
    for side in [0, 2]:
        rot = Matrix.Rotation([pi / 2, 0, -pi / 2, pi][side], 3, 'Z')
        n0 = mark(p)
        for x in [-3.0, 3.0]:
            for s in [-1, 1]:
                p.bar((x + s * .5, .1, 0), (x + s * .5, .1, 1.7), .03, thorn, 4)
            p.loft([(x - .5, .1, 1.7), (x, .1, 2.15), (x + .5, .1, 1.7)], [.03, .03, .03], thorn, 4)
            for k in range(18):
                a = random.uniform(0, pi)
                q = V(x - .5 * cos(a), .1 + random.uniform(-.1, .1), 1.7 + .45 * sin(a)) if k % 2 else V(x + random.choice([-.5, .5]), .1, random.uniform(.2, 1.7))
                p.ico(q, .07, rose, 1)
        for v in since(p, n0):
            v.co = rot @ (v.co + V(0, W8, 0))


def yard_swing(p):
    wood = mat('SwingFrame', '5A4A3A')
    rope = mat('Rope', '9A8458')
    seat = mat('SwingSeat', '6E3A2A')
    for s in [-1, 1]:
        p.bar((s * .42, -.3, 0), (s * .38, 0, 1.6), .035, wood)
        p.bar((s * .42, .3, 0), (s * .38, 0, 1.6), .035, wood)
        p.bar((s * .41, -.15, .7), (s * .41, .15, .7), .02, wood)
    p.bar((-.45, 0, 1.6), (.45, 0, 1.6), .04, wood, 6)
    # the swing is still moving, though nobody is on it
    a = .35
    for s in [-1, 1]:
        p.bar((s * .16, 0, 1.58), (s * .16, -sin(a) * 1.2, 1.58 - cos(a) * 1.2), .008, rope, 3)
    p.box((0, -sin(a) * 1.2, 1.58 - cos(a) * 1.2 - .01), (.4, .14, .03), seat, rot=(-a, 0, 0))


def yard_sandbox(p):
    wood = mat('SwingFrame', '5A4A3A')
    sand = mat('Sand', '8A7A5A', rough=.95)
    red = mat('PailRed', '9A2A2A', rough=.35)
    blue = mat('PailBlue', '2A5A8A', rough=.35)
    for s in [-1, 1]:
        p.box((s * .4, 0, .1), (.08, .84, .2), wood)
        p.box((0, s * .4, .1), (.84, .08, .2), wood)
    p.box((0, 0, .1), (.74, .74, .16), sand)
    for k in range(4):
        p.ico((random.uniform(-.25, .25), random.uniform(-.25, .25), .18), (.12, .1, .06), sand, 1)
    p.lathe([(.18, .07), (.32, .09), (.33, .0)], red, 10, center=(.18, .15, 0))
    p.loft([(.1, .15, .3), (.18, .15, .38), (.26, .15, .3)], [.006] * 3, red, 3)
    # a sand castle with a tiny flag
    for x, y, r, hh in [(-.15, -.1, .08, .16), (-.02, -.12, .06, .12), (-.1, .02, .07, .14)]:
        p.lathe([(.18, r), (.18 + hh, r * .8), (.19 + hh, 0)], sand, 8, center=(x, y, 0))
    p.bar((-.15, -.1, .34), (-.15, -.1, .45), .005, wood, 3)
    p.box((-.12, -.1, .43), (.05, .005, .03), red)
    p.loft([(.25, -.22, .2), (.15, -.3, .25), (.05, -.38, .27)], [.012, .012, .012], blue, 4)
    p.box((.27, -.2, .2), (.08, .05, .015), blue, rot=(0, .3, .8))


def yard_doghouse(p):
    wood = mat('DogHouse', '6A2A26')
    roof = mat('Shingle', '24242C')
    trim = mat('HouseTrim', '8C8A80')
    dark = mat('Caulk', '1B1C2A')
    eye = mat('PeekingEyes', 'E8D88A', 2.0)
    iron = mat('AtticIron', '2A282A', rough=.5)
    bowl = mat('PailBlue', '2A5A8A', rough=.35)
    p.box((0, .05, .3), (.66, .66, .6), wood)
    p.rings([[V(-.36, -.32, .6), V(0, -.32, .95), V(.36, -.32, .6)], [V(-.36, .42, .6), V(0, .42, .95), V(.36, .42, .6)]], wood, cap0=True, cap1=True)
    for s in [-1, 1]:
        p.box((s * .19, .05, .79), (.5, .84, .04), roof, rot=(0, s * .77, 0))
    p.box((0, -.27, .22), (.3, .02, .42), dark)
    p.ico((0, -.28, .43), (.15, .01, .1), dark, 1)
    for s in [-1, 1]:
        p.ico((s * .05, -.29, .3), .016, eye, 1)
    p.box((0, -.28, .7), (.3, .02, .08), trim)
    for k in range(7):
        p.torus((-.3 + k * .04, -.35 - k * .03, .02), .025, .006, iron, 'Y' if k % 2 else 'X', 6)
    p.lathe([(0, .08), (.05, .1), (.06, .0)], bowl, 10, center=(.25, -.35, 0))


def yard_wheelbarrow(p):
    metal = mat('BarrowGreen', '3A5A3A', rough=.4)
    wood = mat('SwingFrame', '5A4A3A')
    tire = mat('Tire', '1A1A1C')
    soil = mat('Soil', '2A1E16')
    leaf = mat('Leaves', '7A5A22')
    leaf2 = mat('LeavesB', '5A2A1A')
    p.torus((0, -.35, .14), .14, .04, tire, 'X', 12, 5)
    p.lathe([(.25, .22, .3), (.5, .34, .42)], metal, 8, phase=pi / 8, center=(0, .0, 0), cap0=True, cap1=False)
    p.disc((0, 0, .46), (0, 0, 1), (.3, .38), soil, 8)
    for k in range(12):
        p.ico((random.uniform(-.25, .25), random.uniform(-.3, .3), .5), (.07, .05, .015), leaf if k % 2 else leaf2, 1)
    for s in [-1, 1]:
        p.bar((s * .18, -.35, .14), (s * .25, .55, .42), .02, wood)
        p.bar((s * .2, .2, .25), (s * .2, .25, 0), .02, metal)
    # a rake leaning on it
    p.bar((.35, .3, 0), (.15, -.2, 1.1), .015, wood)
    p.box((.36, .32, .02), (.3, .03, .03), metal)
    for k in range(7):
        p.bar((.23 + k * .045, .34, .02), (.23 + k * .045, .38, -.0), .006, metal, 3)


def yard_bush(p):
    leaf = mat('Hedge', '1F3320')
    leaf2 = mat('HedgeB', '2A4228')
    leaf3 = mat('HedgeLit', '3A5A2E')
    eye = mat('BushEye', 'C8FF6A', 2.2)
    pot = mat('Terracotta', '8A4A2E')
    # an overgrown topiary rabbit: something lives in the hedge
    p.lathe([(0, .3), (.2, .34), (.3, .3)], pot, 10)
    for c, r in [((0, 0, .55), (.32, .28, .3)), ((0, -.05, .95), (.22, .2, .22)), ((-.08, -.02, 1.3), (.06, .05, .22)), ((.08, -.02, 1.3), (.06, .05, .2)),
                 ((0, .25, .5), (.1, .1, .1))]:
        p.ico(c, r, leaf, 2, j=.03)
    for k in range(26):
        a = random.uniform(0, tau)
        b = random.uniform(-.3, 1.2)
        q = V(.3 * cos(a), .26 * sin(a), .55 + .25 * sin(b))
        p.ico(q, random.uniform(.05, .09), [leaf2, leaf3][k % 2], 1)
    for s in [-1, 1]:
        p.ico((s * .07, -.22, .98), .022, eye, 1)


def yard_stump(p):
    bark = mat('Bark', '2E241E')
    wood = mat('StumpRings', '8A6A48')
    cap = mat('Toadstool', 'A02A2A')
    spot = mat('Spot', 'E8E0D0')
    glow = mat('Glowshroom', '9AF0C8', 1.6)
    iron = mat('AtticIron', '2A282A', rough=.5)
    handle = mat('SwingFrame', '5A4A3A')
    p.lathe([(0, .42), (.1, .36), (.45, .33), (.5, .0)], bark, 12, pfn=lambda i, k, t, q: q * (1 + .06 * sin(k * 2.7)), tri=True)
    p.disc((0, 0, .505), (0, 0, 1), .32, wood, 12)
    for k in range(3):
        p.torus((0, 0, .506), .08 + k * .08, .006, bark, segs=12, sides=3)
    for k in range(5):
        a = k * tau / 5
        p.loft([(.3 * cos(a), .3 * sin(a), .1), (.48 * cos(a), .48 * sin(a), 0)], [.08, .03], bark, 5)
    for x, y, z, r, m in [(-.3, -.25, .0, .08, cap), (-.22, -.3, .0, .05, cap), (.32, .1, .25, .07, glow), (.35, .2, .15, .05, glow)]:
        p.bar((x, y, z), (x, y, z + r * 1.4), r * .25, spot)
        p.lathe([(z + r * 1.2, r), (z + r * 1.7, r * .5), (z + r * 1.8, 0)], m, 8, center=(x, y, 0))
    p.ico((-.3, -.25, .14), .012, spot, 1)
    # an axe left in the stump
    p.box((.05, .0, .6), (.2, .02, .14), iron, rot=(0, .4, .3))
    p.bar((.0, -.02, .62), (-.25, -.15, .95), .02, handle)


def gar_roses(p):
    thorn = mat('Thorn', '2A1E1A')
    stem = mat('RoseStem', '2A3A22')
    rose = mat('RoseBloom', '8A1E3A', .15)
    rose2 = mat('RoseBloomPale', 'B86A7A', .1)
    soil = mat('Soil', '2A1E16')
    brick = mat('BedBrick', '5A2A22')
    for s in [-1, 1]:
        p.box((s * .42, 0, .12), (.06, .86, .24), brick)
        p.box((0, s * .42, .12), (.86, .06, .24), brick)
    p.box((0, 0, .18), (.8, .8, .1), soil)
    # trellis fan and climbing thorny canes
    for k in range(5):
        a = -.6 + k * .3
        p.bar((0, .3, .2), (sin(a) * .5, .3, .2 + cos(a) * 1.3), .012, thorn, 4)
    for k in range(9):
        a = random.uniform(-.7, .7)
        pts = [V(random.uniform(-.3, .3), random.uniform(-.3, .3), .2)]
        for j in range(4):
            pts.append(pts[-1] + V(random.uniform(-.15, .15) + a * .1, random.uniform(-.05, .1), random.uniform(.15, .3)))
        p.loft(pts, [.018, .015, .012, .009, .005], stem, 4)
        for q in pts[1:]:
            p.cone(q, q + V(random.uniform(-.06, .06), -.04, random.uniform(-.03, .05)), .008, thorn, 3)
        p.ico(pts[-1], .07, rose if k % 3 else rose2, 1)
        p.ico(pts[2], .05, rose, 1)


def gar_pots(p):
    clay = mat('Terracotta', '8A4A2E')
    clay2 = mat('TerracottaB', '6E3A24')
    soil = mat('Soil', '2A1E16')
    leaf = mat('HedgeLit', '3A5A2E')
    tin = mat('WateringCan', '6E7A7E', rough=.3)
    for x, y, z, r, hh, m in [(-.2, .15, 0, .18, .3, clay), (.18, .2, 0, .14, .24, clay2), (-.1, .1, .3, .13, .22, clay2), (.25, -.2, 0, .1, .16, clay)]:
        p.lathe([(z, r * .75), (z + hh * .85, r), (z + hh * .85, r * 1.1), (z + hh, r * 1.1), (z + hh, r * .95)], m, 10, center=(x, y, 0), cap1=False)
        p.disc((x, y, z + hh * .92), (0, 0, 1), r * .92, soil, 10)
        for k in range(4):
            a = k * tau / 4 + x
            p.cone((x, y, z + hh * .9), (x + cos(a) * r * .6, y + sin(a) * r * .6, z + hh + .15), .03, leaf, 3)
    # a broken one, shards on the ground
    for k in range(4):
        p.box((-.25 + k * .1, -.3 + .03 * k, .02), (.08, .06, .015), clay, rot=(0, 0, k))
    # watering can
    c = V(.05, -.25, 0)
    p.lathe([(0, .1), (.2, .1), (.21, .0)], tin, 10, center=c)
    p.loft([c + V(.08, 0, .05), c + V(.25, 0, .2), c + V(.3, 0, .26)], [.025, .018, .03], tin, 5)
    p.torus(c + V(-.02, 0, .23), .09, .012, tin, 'Y', 10, sa=1, sb=.8)


def gar_birdbath(p):
    stone = mat('BirdbathStone', '6E6E66')
    moss = mat('Moss', '3A4A26')
    water = mat('BasinWater', '447DA3', .24)
    feather = mat('Feather', '2A2A30')
    p.lathe([(0, .26), (.08, .24), (.12, .12), (.6, .09), (.68, .14), (.74, .36), (.8, .38), (.82, .36), (.78, .3)], stone, 12)
    p.disc((0, 0, .79), (0, 0, 1), .32, water, 12)
    for k in range(10):
        a = random.uniform(0, tau)
        p.ico((.3 * cos(a), .3 * sin(a), random.uniform(.0, .8)), (.08, .08, .04), moss, 1)
    # a dead bird? no: just black feathers floating
    for k in range(3):
        p.ico((-.1 + .1 * k, .05 * k, .8), (.06, .015, .005), feather, 1, rot=(0, 0, k))


def gar_coldframe(p):
    wood = mat('SwingFrame', '5A4A3A')
    glass = mat('ColdframeGlass', '8AA8A0', .05, alpha=.4)
    soil = mat('Soil', '2A1E16')
    sprout = mat('Sprout', '6A9A3A', .2)
    p.box((0, 0, .15), (.8, .7, .3), wood)
    p.box((0, 0, .29), (.72, .62, .02), soil)
    for k in range(12):
        x = -.3 + (k % 4) * .2
        y = -.22 + (k // 4) * .22
        p.cone((x, y, .3), (x + .02, y, .38 + .04 * (k % 3)), .03, sprout, 3)
    n0 = mark(p)
    p.box((0, 0, .32), (.8, .7, .02), glass)
    for s in [-1, 1]:
        p.box((s * .39, 0, .33), (.03, .7, .04), wood)
    turn(p, n0, Matrix.Rotation(-.5, 3, 'X'), (0, .35, .32))


BACKYARD_PROPS = {'yard_swing': yard_swing, 'yard_sandbox': yard_sandbox, 'yard_doghouse': yard_doghouse,
                  'yard_wheelbarrow': yard_wheelbarrow, 'yard_bush': yard_bush, 'yard_stump': yard_stump,
                  'gar_roses': gar_roses, 'gar_pots': gar_pots, 'gar_birdbath': gar_birdbath, 'gar_coldframe': gar_coldframe}


# ================================================================== TREEHOUSE 树屋（最终 Boss）
def treehouse():
    w, h = W8, H
    planks = [mat('TreePlank', '4A3424'), mat('TreePlankB', '5A3E2A'), mat('TreePlankC', '3A2A20'), mat('PaintedPlank', '3A4A5A'),
              mat('PaintedPlankB', '5A2A2A')]
    beam = mat('Rafter', '4E3828')
    bark = mat('Bark', '2E241E')
    bark2 = mat('BarkB', '3A2E25')
    leaf = mat('Hedge', '1F3320')
    leaf2 = mat('HedgeB', '2A4228')
    glass = mat('NightSky', '902734', .42)
    nail = mat('AtticIron', '2A282A', rough=.5)
    rope = mat('Rope', '9A8458')
    paper = mat('Drawing', 'D9CDAE')
    crayon = mat('Crayon', 'C0392B')
    crayon2 = mat('CrayonBlue', '2E5A9A')
    bulbs = [mat('StringBulb', 'FFD27A', 2.4), mat('StringBulbR', 'FF7A6A', 2.2), mat('StringBulbG', 'A0FF8A', 2.0)]
    wire = mat('Wire', '1A1414')
    sign = mat('SignBoard', '6E5A3A')
    paint = mat('SignPaint', 'E8E0D0', .2)
    for side in range(4):
        p = wall_part(side, 1701)
        plaque(p, 0, -.06, h / 2, 2 * w + .15, .04, h, glass)          # the sky between the gaps
        z = 0
        k = 0
        while z < h:
            ph = random.uniform(.18, .3)
            # each plank a bit crooked, some short, a couple missing
            if random.random() > .07:
                L = 2 * w + .2
                x0 = -w - .1
                if random.random() < .3:
                    L = random.uniform(1.5, 4)
                    x0 = random.uniform(-w, w - L)
                    rest = [(-w - .1, x0), (x0 + L, w + .1)]
                    for a, b in rest:
                        if b - a > .1:
                            plaque(p, (a + b) / 2, .03, z + ph / 2, b - a, .05, ph - .02, planks[(k + 1) % 3], angle=random.uniform(-.02, .02))
                plaque(p, x0 + L / 2, .04, z + ph / 2, L, .05, ph - .015, planks[k % 5] if k % 4 else planks[k % 3], angle=random.uniform(-.025, .025))
                for xn in [x0 + .1, x0 + L - .1]:
                    p.ico((xn, -.075, z + ph / 2), .015, nail, 1, j=0)
            z += ph
            k += 1
        for x in [-w + .1, -2.6, 0, 2.6, w - .1]:
            plaque(p, x, .12, h / 2, .16, .14, h, beam)
        plaque(p, 0, .12, h - .08, 2 * w, .16, .16, beam)
        # string lights sagging along the top of every wall
        for seg in range(4):
            a, b = -w + seg * w / 2, -w + (seg + 1) * w / 2
            pts = [V(a + (b - a) * t / 6, -.2, 3.3 - .35 * sin(pi * t / 6)) for t in range(7)]
            p.loft(pts, [.006] * 7, wire, 3, j=0)
            for i, q in enumerate(pts[1:-1]):
                p.ico(q + V(0, 0, -.06), .035, bulbs[(seg + i) % 3], 1, j=0)
        if side == 0:
            # a big round window: the moon fills it
            p.disc((.12, -.1, 2.02), (0, -1, 0), .9, glass, 28)
            p.torus((.12, -.14, 2.02), .93, .09, beam, 'Y', 28, 6)
            for a in range(2):
                t = a * pi / 2
                p.bar((.12 + cos(t) * .9, -.14, 2.02 + sin(t) * .9), (.12 - cos(t) * .9, -.14, 2.02 - sin(t) * .9), .03, beam, 4, j=0)
            # children's drawings pinned around it
            for i, (x, zz) in enumerate([(-2.0, 2.2), (-2.8, 1.5), (1.9, 2.5), (2.6, 1.7), (3.6, 2.3)]):
                picture(p, x, zz, .45, .55, .1, paper, paper, random.uniform(-.2, .2))
                c = crayon if i % 2 else crayon2
                rod(p, x - .12, zz - .15, x + .12, zz + .15, .008, c, .13, 3)
                rod(p, x - .12, zz + .15, x + .12, zz - .15, .008, c, .13, 3)
        elif side == 1:
            # the trunk itself comes up through the floor and out through the roof
            c = V(-1.8, -.5, 0)
            p.lathe([(0, .75), (.5, .6), (2.0, .55), (3.8, .6)], bark, 12, center=c, pfn=lambda i, k, t, q: q + V(.05 * sin(k * 2.1 + i), .05 * cos(k * 1.3), 0), tri=True)
            for k in range(5):
                a = k * tau / 5
                p.loft([c + V(cos(a) * .55, sin(a) * .5 - .1, .3), c + V(cos(a) * .9, sin(a) * .7, .05), c + V(cos(a) * 1.2, sin(a) * .9, 0)], [.15, .08, .02], bark2, 5)
            p.loft([c + V(.2, 0, 2.6), c + V(1.3, -.3, 3.1), c + V(2.6, -.2, 3.7)], [.25, .16, .08], bark, 7)
            for k in range(6):
                p.ico(c + V(random.uniform(.8, 3), random.uniform(-.5, .1), random.uniform(3.2, 3.8)), (.45, .35, .3), leaf if k % 2 else leaf2, 1)
            # NO GROWN-UPS sign: a board with a painted stick figure crossed out
            p.box((1.6, -.12, 2.5), (1.4, .05, .6), sign, rot=(0, .06, 0))
            rod(p, 1.2, 2.3, 1.2, 2.55, .012, paint, .16, 3)
            p.disc((1.2, -.16, 2.62), (0, -1, 0), .06, paint, 8)
            rod(p, 1.1, 2.45, 1.3, 2.45, .012, paint, .16, 3)
            rod(p, 1.0, 2.25, 1.4, 2.75, .02, crayon, .17, 4)
            rod(p, 1.0, 2.75, 1.4, 2.25, .02, crayon, .17, 4)
            for k in range(3):
                rod(p, 1.6 + k * .25, 2.35, 1.7 + k * .25, 2.65, .012, paint, .16, 3)
            # pulley and rope
            p.torus((3.3, -.4, 3.2), .12, .03, nail, 'Y', 10)
            p.bar((3.3, -.4, 3.4), (3.3, -.1, 3.4), .03, beam)
            p.bar((3.18, -.4, 3.2), (3.18, -.4, .9), .012, rope, 4)
            p.bar((3.42, -.4, 3.2), (3.42, -.4, 1.6), .012, rope, 4)
        elif side == 2:
            # a doorway onto the platform, open to the night
            plaque(p, 2.4, .02, 1.2, 1.1, .09, 2.4, glass)
            for s in [-1, 1]:
                plaque(p, 2.4 + s * .6, .12, 1.2, .14, .16, 2.5, beam)
            plaque(p, 2.4, .12, 2.45, 1.4, .16, .14, beam)
            for k in range(4):
                p.ico((-1 + k * .7, -.3, 3.4), (.5, .3, .3), leaf if k % 2 else leaf2, 1)
        else:
            for k in range(3):
                picture(p, -2 + k * 1.3, 2.0, .5, .6, .1, paper, paper, random.uniform(-.2, .2))
        place_wall(p, side)


def tree_crates(p):
    wood = mat('CrateWood', '5A4330')
    wood2 = mat('CrateWoodB', '473426')
    apple = mat('Apple', '8A1E22', rough=.3)
    apple2 = mat('AppleGreen', '6A8A2A', rough=.3)
    for i, (x, y, z, r) in enumerate([(-.1, .1, 0, .1), (.12, -.15, .42, -.2)]):
        n0 = mark(p)
        for s in [-1, 1]:
            p.box((s * .3, 0, .2), (.04, .44, .4), wood)
        for k in range(3):
            p.box((0, -.21, .06 + k * .14), (.62, .02, .1), wood2)
            p.box((0, .21, .06 + k * .14), (.62, .02, .1), wood2)
        p.box((0, 0, .02), (.6, .42, .03), wood)
        for k in range(8):
            p.ico((-.2 + (k % 4) * .13, -.1 + (k // 4) * .18, .36), .07, apple if (k + i) % 3 else apple2, 1)
        turn(p, n0, Matrix.Rotation(r, 3, 'Z'), (0, 0, 0))
        for v in since(p, n0):
            v.co += V(x, y, z)
    for k in range(3):
        p.ico((-.35 + k * .1, -.38, .07), .07, apple, 1)


def tree_fort(p):
    sheet = mat('FortBlanket', '5A4A7A')
    sheet2 = mat('FortBlanketB', '7A4A4A')
    pillow = mat('PillowGrey', 'A49C8E')
    glow = mat('Flashlight', 'FFE8A0', 1.8)
    wood = mat('SwingFrame', '5A4A3A')
    # a blanket tent over two chairs; a flashlight glows inside
    for s in [-1, 1]:
        p.bar((s * .38, -.35, 0), (s * .38, -.35, .7), .02, wood)
        p.bar((s * .38, .35, 0), (s * .38, .35, .7), .02, wood)
    p.rings([[V(x, -.42, z) for x, z in [(-.44, 0), (-.4, .5), (-.25, .72), (0, .78), (.25, .72), (.4, .5), (.44, 0)]],
             [V(x, .42, z) for x, z in [(-.44, 0), (-.4, .5), (-.25, .72), (0, .8), (.25, .72), (.4, .5), (.44, 0)]]], sheet, closed=False, tri=True)
    p.rings([[V(-.44, y, 0) for y in [-.42, .42]], [V(-.44, y, .5) for y in [-.42, .42]]], sheet2, closed=False)
    for k in range(3):
        p.ico((-.15 + k * .15, .1, .08), (.14, .1, .06), pillow, 1)
    p.lathe([(.05, .03), (.2, .035), (.21, .05)], wood, 8, center=(.1, -.1, 0))
    p.disc((.1, -.1, .22), (0, 0, 1), .05, glow, 8)
    p.box((0, -.42, .35), (.4, .02, .5), mat('Caulk', '1B1C2A'))


def tree_lantern(p):
    wood = mat('SwingFrame', '5A4A3A')
    iron = mat('AtticIron', '2A282A', rough=.5)
    glass = mat('LanternGlass', 'E8C88A', .6, alpha=.6)
    flame = mat('Candle', 'FFC46B', 2.2)
    comic = mat('Comic', 'C8A84A')
    comic2 = mat('Comic2', '4A6AA8')
    p.lathe([(0, .2), (.05, .2), (.06, .17), (.42, .14), (.45, .22), (.48, .22), (.49, .0)], wood, 10)
    c = V(0, 0, .49)
    p.lathe([(c.z, .08), (c.z + .03, .08), (c.z + .03, .06)], iron, 8, center=c)
    p.lathe([(c.z + .03, .06), (c.z + .24, .07), (c.z + .26, .0)], glass, 8, center=c)
    p.cone(c + V(0, 0, .07), c + V(0, 0, .16), .02, flame, 5)
    p.lathe([(c.z + .25, .07), (c.z + .3, .035), (c.z + .31, .0)], iron, 8, center=c)
    p.torus(c + V(0, 0, .35), .05, .006, iron, 'X', 8)
    for k in range(4):
        p.box((.1 * k - .2, -.3 + .03 * k, .012 + .012 * k), (.24, .32, .01), [comic, comic2][k % 2], rot=(0, 0, .3 * k))


def tree_branch(p):
    bark = mat('Bark', '2E241E')
    bark2 = mat('BarkB', '3A2E25')
    leaf = mat('Hedge', '1F3320')
    leaf2 = mat('HedgeLit', '3A5A2E')
    plank = mat('TreePlank', '4A3424')
    # the tree has grown up through the floorboards
    for k in range(5):
        a = k * tau / 5 + .4
        p.box((.32 * cos(a), .32 * sin(a), .02), (.3, .08, .05), plank, rot=(.3 * sin(k), .2, a))
    p.loft([(0, 0, 0), (.05, .02, .5), (-.05, .05, 1.0), (.15, .0, 1.4)], [.22, .17, .13, .08], bark, 8)
    p.loft([(0, .02, .7), (.3, -.1, 1.0), (.5, -.2, 1.15)], [.08, .05, .02], bark2, 5)
    p.loft([(-.03, .05, 1.0), (-.3, .1, 1.3), (-.4, .2, 1.4)], [.06, .04, .02], bark2, 5)
    for c, r in [((.5, -.2, 1.2), .18), ((-.4, .2, 1.45), .2), ((.15, 0, 1.55), .25)]:
        p.ico(c, r, leaf, 1, j=.02)
        p.ico(V(*c) + V(.08, -.08, .06), r * .6, leaf2, 1, j=.02)


def tree_chest(p):
    wood = mat('PaintedPlankB', '5A2A2A')
    trim = mat('Brass', 'C18C45', rough=.35)
    gold = mat('Treasure', 'FFD27A', 1.0)
    marble = [mat('MarbleR', 'C0392B', .4, rough=.1), mat('MarbleB', '2E7ABA', .4, rough=.1), mat('MarbleG', '4AA04A', .4, rough=.1)]
    skull = mat('ToySkull', 'D8D0C0')
    p.box((0, 0, .2), (.7, .45, .4), wood)
    for x in [-.3, 0, .3]:
        p.box((x, 0, .2), (.05, .47, .42), trim)
    p.box((0, 0, .39), (.66, .41, .02), gold)
    n0 = mark(p)
    p.lathe([(0, .35, .225), (.1, .35, .225), (.15, .25, .16), (.16, 0)], wood, 10, phase=pi / 10)
    turn(p, n0, Matrix.Rotation(-1.1, 3, 'X'), (0, .225, 0))
    for v in since(p, n0):
        v.co.z += .4
    for k in range(9):
        p.ico((random.uniform(-.3, .3), random.uniform(-.18, .18), .42), .035, marble[k % 3], 1)
    p.ico((.15, -.05, .47), .07, skull, 1)
    for k in range(6):
        a = k * .9
        p.ico((.35 * cos(a) * 1.4, -.35 + .05 * sin(a), .015), .03, marble[k % 3], 1)


TREEHOUSE_PROPS = {'tree_crates': tree_crates, 'tree_fort': tree_fort, 'tree_lantern': tree_lantern, 'tree_branch': tree_branch,
                   'tree_chest': tree_chest}



# ================================================================== ROOF 屋顶（风 / 霜）
# The child climbed out through the attic skylight onto the snowy roof to reach the low moon. The board is the
# roof surface itself (floor style 10); walls are what lies past its edges: the slope up to the ridge with the
# chimney, the dormer and the open skylight (north), eaves with gutters and icicles over the drop (west, east,
# south), other houses' roofs far below and a big pale moon in the west.

def bricks(p, c, sx, sy, z0, z1, brick, brick2, mortar, course=.12, bw=.25):
    """brick stack: mortar core and staggered brick courses on all four faces; c = centre of the base"""
    c = V(*c)
    p.box(c + V(0, 0, (z0 + z1) / 2), (sx - .03, sy - .03, z1 - z0), mortar, j=0)
    k = 0
    z = z0
    while z + course <= z1 + 1e-6:
        zc = z + course / 2
        for face in range(4):
            L = sx if face % 2 == 0 else sy
            off = (k + face) % 2 * bw / 2
            a = -L / 2 - off
            while a < L / 2:
                b = min(a + bw, L / 2)
                a0 = max(a, -L / 2)
                if b - a0 > .05:
                    m = (a0 + b) / 2
                    size = (b - a0 - .018, .03, course - .018)
                    if face == 0:
                        q, rot = c + V(m, -sy / 2, zc), (0, 0, 0)
                    elif face == 2:
                        q, rot = c + V(m, sy / 2, zc), (0, 0, 0)
                    elif face == 1:
                        q, rot = c + V(sx / 2, m, zc), (0, 0, pi / 2)
                    else:
                        q, rot = c + V(-sx / 2, m, zc), (0, 0, pi / 2)
                    p.box(q, size, brick if random.random() > .3 else brick2, rot=rot, j=.003)
                a += bw
        z += course
        k += 1


def chimney_pot(p, x, y, z, r, hgt, clay, soot, ember=None):
    p.lathe([(z, r), (z + .04, r * 1.12), (z + .07, r * .95), (z + hgt * .85, r * .8), (z + hgt * .9, r * .95), (z + hgt, r * .9),
             (z + hgt, r * .65), (z + hgt - .02, r * .62)], clay, 10, center=(x, y, z), cap1=False)
    p.disc((x, y, z + hgt - .06), (0, 0, 1), r * .64, soot, 10)
    if ember:
        p.disc((x, y, z + hgt - .05), (0, 0, 1), r * .45, ember, 9)


def snow_lumps(p, pts, m, r=(.3, .2, .1), jitter=.25):
    """a soft ridge of snow: overlapping flattened lumps through pts"""
    for q in pts:
        k = random.uniform(1 - jitter, 1 + jitter)
        p.ico(q, (r[0] * k, r[1] * k, r[2] * random.uniform(.8, 1.2)), m, 1, rot=(0, 0, random.uniform(-.3, .3)), j=.01)


def gutter(p, w, y, z, metal, snow, ice, sag=.07, n_ice=34, ice_len=.55):
    """eave along the wall: fascia, a sagging gutter on brackets, snow on it and icicles hanging off it"""
    xs = [-w - .3 + (2 * w + .6) * t / 12 for t in range(13)]
    sagz = lambda x: z - sag * (1 - (x / (w + .3)) ** 2) - (.06 if x > w * .45 else 0) * min(1, (x - w * .45) / .6)
    pts = [V(x, y, sagz(x)) for x in xs]
    p.loft(pts, [.075] * len(pts), metal, 6, j=0)
    p.loft([q + V(0, -.02, .05) for q in pts], [(.06, .04)] * len(pts), snow, 5, j=0)
    for x in [-w + .6, -w / 3, w / 3, w - .6]:
        p.bar((x, y - .13, z + .03), (x, y + .02, sagz(x) - .02), .012, metal, 4, j=0)
    for k in range(n_ice):
        x = -w + 2 * w * (k + random.uniform(.1, .9)) / n_ice
        L = ice_len * random.uniform(.25, 1.0) * (1.4 if k % 7 == 3 else 1)
        top = V(x, y + random.uniform(-.03, .03), sagz(x) - .06)
        p.cone(top, top + V(random.uniform(-.02, .02), 0, -L), .025 + .02 * random.random(), ice, 5, j=0)


def far_house(p, x, y, z, wd, dp, hh, body, roof, win, rng, cold=None, rot=0.0):
    """a dark house far below: body, snowy gable roof (the roof catches the moon), a few lit windows"""
    n0 = mark(p)
    p.box((x, y, z + hh / 2), (wd, dp, hh), body, j=0)
    rh = dp * .45
    ring = lambda xx: [V(xx, y - dp / 2 - .15, z + hh - .05), V(xx, y, z + hh + rh), V(xx, y + dp / 2 + .15, z + hh - .05)]
    p.rings([ring(x - wd / 2 - .12), ring(x + wd / 2 + .12)], roof, closed=True, cap0=True, cap1=True, j=0)
    if rng.random() < .6:
        p.box((x + wd * .25, y + dp * .1, z + hh + rh * .8), (.35, .35, rh * 1.2), body, j=0)
    for i in range(int(wd // .9)):
        for jz in range(int(hh // 1.1)):
            r = rng.random()
            if r < .22:
                mm = cold if (cold and r < .05) else win
                p.box((x - wd / 2 + .45 + i * .9, y - dp / 2 - .02, z + .55 + jz * 1.1), (.42, .06, .55), mm, j=0)
    if rng.random() < .5:
        p.box((x - wd * .2, y - dp * .25, z + hh + rh * .5), (.4, .5, .08), win, rot=(math.atan2(rh, dp / 2 + .15), 0, 0), j=0)
    turn(p, n0, Matrix.Rotation(rot, 3, 'Z'), (x, y, z))


def town(p, w, side, body, roof, win, cold, n=9, y0=2.0, y1=11.0, zlo=6.5, zhi=9.0):
    rng = random.Random(4100 + side)
    for k in range(n):
        x = -w - 2 + (2 * w + 4) * (k + rng.uniform(.1, .9)) / n
        y = rng.uniform(y0, y1)
        z = -rng.uniform(zlo, zhi) - y * .25
        far_house(p, x, y, z, rng.uniform(1.6, 2.8), rng.uniform(1.8, 2.6), rng.uniform(2.2, 3.6), body, roof, win, rng, cold,
                  rng.uniform(-.25, .25))


def flakes(p, w, m, n=26, y0=-1.0, y1=2.5, z0=.3, z1=3.6):
    for k in range(n):
        p.ico((random.uniform(-w, w), random.uniform(y0, y1), random.uniform(z0, z1)), random.uniform(.018, .034), m, 1, j=0)


def antenna(p, base, height, metal, lean=(.12, .05)):
    """crooked TV antenna: a leaning mast, a yagi boom with elements of decreasing length (one bent), a dish of rust"""
    b = V(*base)
    top = b + V(lean[0], lean[1], height)
    p.bar(b, top, .025, metal, 6, j=0)
    bz = top + V(0, 0, -.05)
    boom0, boom1 = bz + V(-.05, .55, -.06), bz + V(.05, -.55, .04)
    p.bar(boom0, boom1, .015, metal, 4, j=0)
    for k in range(7):
        t = k / 6
        q = boom0.lerp(boom1, t)
        L = .55 - .3 * t
        bend = V(0, 0, -.12) if k == 2 else V(0, 0, 0)
        p.bar(q + V(-L / 2, 0, 0) + bend, q + V(L / 2, 0, 0), .009, metal, 3, j=0)
    q = top + V(0, 0, -.45)
    p.bar(q + V(-.3, 0, 0), q + V(.3, 0, .05), .01, metal, 3, j=0)
    for s in [-1, 1]:
        p.bar(q + V(s * .3, 0, 0), q + V(s * .3, 0, -.18), .008, metal, 3, j=0)


def roof():
    w, h = W8, H
    slate = [mat('Slate', '2C313C'), mat('SlateB', '353B48'), mat('SlateC', '252932')]
    snow = mat('Snow', 'D4DEEA', .08)
    snow2 = mat('SnowShade', 'A9B6C8', .04)
    ice = mat('Icicle', 'BFD8F0', .25, alpha=.8, rough=.1)
    metal = mat('GutterZinc', '5A606A', rough=.4)
    brick = mat('Brick', '6A3328')
    brick2 = mat('BrickB', '58302A')
    mortar = mat('Mortar', '3A3634')
    clay = mat('PotClay', '8A4A32')
    soot = mat('Soot', '0E0C0C')
    ember = mat('Ember', 'FF6A2A', 2.6)
    smoke = mat('Smoke', '8E96A6', .05, alpha=.32)
    trim = mat('HouseTrim', '8C8A80')
    siding = mat('Siding', '2C3440')
    siding2 = mat('SidingShadow', '222830')
    warm = mat('WarmWindow', 'FFB45A', 1.8)
    hatch_glow = mat('AtticLight', 'FFC86A', 2.2)
    curtain = mat('Curtain', '6A3A3A')
    wood = mat('HatchWood', '4E3A2A')
    glass = mat('SkyGlass', '9AB4D0', .15, alpha=.45, rough=.1)
    moon = mat('PaleMoon', 'EEF2F8', 2.4)
    moon2 = mat('MoonMare', '8E9AB0', .7)
    halo = mat('MoonHalo', 'A8C0E8', .5, alpha=.07)
    star = mat('Star', 'DDE6FF', 2.0)
    flake = mat('Flake', 'F0F4FF', .9)
    far_body = mat('FarHouse', '0B0E15')
    far_roof = mat('FarRoofSnow', '5C6880', .05)
    far_win = mat('FarWindow', 'FFA040', .9)
    far_tv = mat('FarTV', '6A98F0', .9)
    for side in range(4):
        p = wall_part(side, 1801)
        if side == 1:
            # ---- the slope up to the ridge, behind the board
            y0, y1, zr = .05, 2.3, 1.75
            L = sqrt((y1 - y0) ** 2 + zr ** 2)
            u = V(0, (y1 - y0) / L, zr / L)
            nrm = V(0, -zr / L, (y1 - y0) / L)
            a = math.atan2(zr, y1 - y0)
            on = lambda x, s, lift=0.0: V(x, y0, 0) + u * s + nrm * lift
            p.box(on(0, L / 2, -.04), (2 * w + 1.4, L + .1, .06), slate[2], rot=(a, 0, 0), j=0)
            rows = int(L / .27)
            for r in range(rows):
                s = .16 + r * .27
                x = -w - .7 + (r % 2) * .21
                while x < w + .7:
                    tw = random.uniform(.36, .44)
                    p.box(on(x + tw / 2, s, .02 + .012 * (r % 2)), (tw - .03, .31, .03), random.choice(slate), rot=(a + .05, 0, random.uniform(-.03, .03)), j=.004)
                    x += tw
            top_s = L * .55
            p.box(on(0, (top_s + L) / 2, .1), (2 * w + 1.4, L - top_s, .07), snow, rot=(a, 0, 0), j=.01)
            snow_lumps(p, [on(-w - .6 + k * .3, top_s + random.uniform(-.12, .05), .1) for k in range(int((2 * w + 1.2) / .3))], snow, (.26, .2, .07), .4)
            for r in range(rows):
                s_ = .16 + r * .27
                if s_ > top_s - .1:
                    break
                x = -w - .7
                while x < w + .7:
                    run = random.uniform(.3, 1.6)
                    if random.random() < .12 + .4 * s_ / top_s:
                        q = on(x + run / 2, s_ - .08, .085 + .012 * (r % 2))
                        p.box(q, (run, .14, .045), snow2, rot=(a + .05, 0, 0), j=.01)
                        for e in [-1, 1]:
                            p.ico(q + V(e * run / 2, 0, 0), (.1, .08, .035), snow, 1, j=.005)
                    x += run + random.uniform(.2, 1.2)
            ridge = on(0, L + .02, .05)
            p.bar(ridge + V(-w - .7, 0, 0), ridge + V(w + .7, 0, 0), .1, slate[2], 6, j=0)
            snow_lumps(p, [ridge + V(-w - .5 + k * .32, .05, .1) for k in range(int((2 * w + 1) / .32))], snow, (.32, .26, .13))
            # snow slid down into a bank where the slope meets the flat
            snow_lumps(p, [V(-w - .4 + k * .36, random.uniform(-.25, .05), .02) for k in range(int((2 * w + .8) / .36))], snow, (.36, .3, .16), .35)
            # ---- crooked TV antenna on a tripod, guy wires pegged into the snow
            ax, ay = -3.1, -.62
            for k in range(3):
                t = k * tau / 3 + .4
                p.bar((ax + .35 * cos(t), ay + .3 * sin(t), 0), (ax + .06, ay, .55), .014, metal, 4, j=0)
            antenna(p, (ax + .06, ay, .5), 1.25, metal, lean=(.16, .1))
            for dx, dy in [(-.7, .1), (.8, .25)]:
                p.bar((ax + .2, ay + .1, 1.5), (ax + dx, ay + dy, .02), .004, metal, 3, j=0)
            # ---- dormer (right): the attic's own window, lit warm
            dx0, dw, dd = 2.05, 1.5, 1.7
            wall_z = 1.25
            p.box((dx0, -.15 + dd / 2, wall_z / 2), (dw, dd, wall_z), siding, j=0)
            for k in range(7):
                plaque(p, dx0, .17 - .01 * (k % 2), .09 + k * .17, dw + .02, .03, .15, siding if k % 2 else siding2)
            gz = wall_z + .65
            ring = lambda yy: [V(dx0 - dw / 2 - .15, yy, wall_z - .08), V(dx0, yy, gz), V(dx0 + dw / 2 + .15, yy, wall_z - .08)]
            p.rings([ring(-.25), ring(dd)], slate[0], closed=True, cap0=True, cap1=True, j=0)
            for s in [-1, 1]:
                ang = math.atan2(gz - wall_z + .08, dw / 2 + .15)
                n0 = mark(p)
                p.box((dx0 + s * (dw / 4 + .04), dd / 2 - .1, (gz + wall_z) / 2 + .08), (dw / 2 + .2, dd + .1, .09), snow, j=.012)
                turn(p, n0, Matrix.Rotation(s * ang, 3, 'Y'), (dx0 + s * (dw / 4 + .04), dd / 2, (gz + wall_z) / 2 + .08))
            frame(p, dx0, .72, .78, .72, .2, trim, warm, bar=.07)
            plaque(p, dx0, .25, .72, .04, .04, .72, trim)
            plaque(p, dx0, .25, .72, .78, .04, .04, trim)
            for s in [-1, 1]:
                plaque(p, dx0 + s * .26, .24, .8, .18, .02, .56, curtain)
            plaque(p, dx0, .26, .3, .95, .2, .07, trim)
            snow_lumps(p, [V(dx0 - .35 + k * .23, -.33, .36) for k in range(4)], snow, (.16, .1, .06))
            icicles(p, dx0 - dw / 2 - .1, dx0 + dw / 2 + .1, wall_z - .1, .28, ice, 9, .3)
            # ---- the skylight hatch the child climbed out of, propped open, spilling attic light (the way home)
            hx, s0, s1, hw = -.45, .25, 1.25, 1.0
            lid_open = 2.25
            for s in [s0, s1]:
                p.box(on(hx, s, .09), (hw + .14, .1, .18), wood, rot=(a, 0, 0), j=.004)
            for sx in [-1, 1]:
                p.box(on(hx + sx * (hw / 2 + .02), (s0 + s1) / 2, .09), (.1, s1 - s0 + .1, .18), wood, rot=(a, 0, 0), j=.004)
            p.box(on(hx, (s0 + s1) / 2, .03), (hw - .06, s1 - s0 - .06, .02), hatch_glow, rot=(a, 0, 0), j=0)
            # the lid: hinged on its upper edge and flung back past upright onto a stick; the attic glows in the hole
            n0 = mark(p)
            lid_c = on(hx, (s0 + s1) / 2, .2)
            p.box(lid_c, (hw + .1, s1 - s0 + .08, .05), wood, rot=(a, 0, 0), j=0)
            p.box(lid_c, (hw - .1, s1 - s0 - .12, .08), glass, rot=(a, 0, 0), j=0)
            p.box(lid_c, (.04, s1 - s0 - .12, .085), wood, rot=(a, 0, 0), j=0)
            hinge = on(hx, s1, .2)
            R = Matrix.Rotation(-lid_open, 3, 'X')
            turn(p, n0, R, hinge)
            snow_lumps(p, [hinge + R @ (on(hx + random.uniform(-.35, .35), s0 + .2 + k * .3, .27) - hinge) for k in range(3)], snow, (.16, .12, .05))
            p.bar(on(hx + .42, s1 + .75, .02), hinge + R @ (on(hx + .42, s0 + .25, .17) - hinge), .02, wood, 4, j=0)
            for k in range(3):                                                    # light rising out of the hole
                p.box(on(hx, (s0 + s1) / 2, .3 + k * .22), (hw - .2 - k * .12, s1 - s0 - .25 - k * .1, .015), mat('AtticGlowHaze', 'FFC86A', 1.2, alpha=.16), rot=(a, 0, 0), j=0)
            for sx in [-1, 1]:                                                   # the ladder's tips poke out
                p.bar(on(hx + sx * .22, s0 + .4, -.4), on(hx + sx * .22, s0 + .25, .35), .025, wood, 4, j=0)
            p.bar(on(hx - .22, s0 + .33, .12), on(hx + .22, s0 + .33, .12), .018, wood, 4, j=0)
            # far roofs beyond the ridge
            town(p, w, side, far_body, far_roof, far_win, far_tv, 7, 4.5, 12, .5, 2.5)
            flakes(p, w, flake, 22, -1.0, 2.0, .4, 3.4)
        else:
            # ---- eaves over the drop: fascia, gutter with icicles, a snow cornice on the edge, our own wall below
            plaque(p, 0, -.1, -.22, 2 * w + .5, .06, .44, trim)
            snow_lumps(p, [V(-w - .2 + k * .34, -.06, .04) for k in range(int((2 * w + .4) / .34))], snow, (.3, .2, .12), .35)
            gutter(p, w, .2, -.3, metal, snow, ice, sag=.08 + .03 * side, n_ice=30 if side != 3 else 24)
            for k in range(22):
                z = -.75 - k * .2
                plaque(p, 0, -.3 - .012 * (k % 2), z, 2 * w, .05, .19, siding if k % 2 else siding2)
            if side == 0:
                # the chimney climbs the outside of the gable wall and rises past the eave: embers in its pots, smoke
                cx, cy = 1.0, .62
                bricks(p, (cx, cy, 0), .95, .78, -6.0, 1.92, brick, brick2, mortar)
                p.box((cx, cy, 1.98), (1.1, .92, .12), mortar, j=.004)
                snow_lumps(p, [V(cx + k * .3 - .45, cy + random.uniform(-.2, .2), 2.06) for k in range(4)], snow, (.25, .3, .09))
                for k, dx in enumerate([-.24, .24]):
                    chimney_pot(p, cx + dx, cy, 2.04, .13, .34 + .07 * k, clay, soot, ember)
                for k in range(9):
                    t = k / 8
                    q = V(cx + .24 - 1.4 * t * t + .1 * sin(k * 1.7), cy + .8 * t, 2.6 + 1.6 * t)
                    r = .13 + .34 * t
                    p.ico(q, (r, r * .8, r * .75), smoke, 1, j=.03)
                frame(p, -1.6, -1.6, .8, .7, -.35, trim, mat('DimWindow', '6A5A9A', .5), bar=.06)  # a sibling's nightlight below
            town(p, w, side, far_body, far_roof, far_win, far_tv, 9)
            flakes(p, w, flake, 18, -1.0, 2.5, .3, 3.0)
            if side == 0:
                # the big low pale moon, its seas and a cold halo; stars around it
                mc = V(.5, 3.6, 1.25)
                mn = V(0, -1, .55)
                p.disc(mc, mn, 1.05, moon, 32)
                for (ox, oz, r) in [(-.28, .25, .25), (.2, .36, .18), (.08, -.2, .27), (-.42, -.27, .13), (.37, -.05, .1)]:
                    p.disc(mc + V(ox, -.02, oz), mn, r, moon2, 10)
                for k in range(5):
                    p.disc(mc + V(0, .1 + .05 * k, 0), mn, 1.3 + .38 * k, halo, 32)
                for k in range(30):
                    p.ico((random.uniform(-w - 3, w + 3), random.uniform(5, 8), random.uniform(.5, 5)), random.uniform(.025, .05), star, 1, j=0)
        place_wall(p, side)


def roof_chimney(p):
    brick = mat('Brick', '6A3328')
    brick2 = mat('BrickB', '58302A')
    mortar = mat('Mortar', '3A3634')
    clay = mat('PotClay', '8A4A32')
    soot = mat('Soot', '0E0C0C')
    ember = mat('Ember', 'FF6A2A', 2.6)
    zinc = mat('GutterZinc', '5A606A', rough=.4)
    snow = mat('Snow', 'D4DEEA', .08)
    smoke = mat('Smoke', '8E96A6', .05, alpha=.3)
    p.box((0, 0, .04), (.86, .72, .08), zinc, j=0)                     # lead flashing
    bricks(p, (0, 0, 0), .66, .52, .06, 1.02, brick, brick2, mortar, course=.12, bw=.22)
    p.box((0, 0, 1.06), (.78, .64, .08), mortar, j=.003)
    snow_lumps(p, [V(-.22 + k * .22, random.uniform(-.1, .1), 1.12) for k in range(3)], snow, (.18, .22, .06))
    chimney_pot(p, -.13, .02, 1.1, .11, .32, clay, soot, ember)
    chimney_pot(p, .17, -.04, 1.1, .1, .24, clay, soot, ember)
    for k in range(4):
        t = k / 3
        r = .09 + .12 * t
        p.ico((-.13 + .18 * t, .05 * t, 1.55 + .35 * t), (r, r * .8, r * .7), smoke, 1, j=.02)
    snow_lumps(p, [V(cos(a) * .42, sin(a) * .36, 0) for a in [.3, 2.6, 4.9]], snow, (.2, .14, .05))


def roof_antenna(p):
    metal = mat('GutterZinc', '5A606A', rough=.4)
    rust = mat('Rust', '6A3A22')
    snow = mat('Snow', 'D4DEEA', .08)
    cable = mat('Cable', '141414')
    for k in range(3):
        t = k * tau / 3 + .3
        foot = V(.38 * cos(t), .34 * sin(t), 0)
        p.bar(foot, (0, 0, .6), .016, metal, 4, j=0)
        p.box(foot + V(0, 0, .02), (.09, .09, .04), rust, j=0)
        p.ico(foot + V(0, 0, .0), (.12, .1, .05), snow, 1, j=.01)
    p.box((0, 0, .6), (.1, .1, .08), rust, j=0)
    antenna(p, (0, 0, .58), 1.05, metal, lean=(.14, .06))
    p.loft([(.02, .0, .7), (.15, -.1, .4), (.3, -.25, .1), (.45, -.38, .01)], [.012] * 4, cable, 4, j=0)
    snow_lumps(p, [V(.14, .0, 1.53), V(-.05, .1, 1.52)], snow, (.07, .25, .025), .1)


def roof_skylight(p):
    wood = mat('HatchWood', '4E3A2A')
    zinc = mat('GutterZinc', '5A606A', rough=.4)
    glass = mat('SkyGlass', '9AB4D0', .15, alpha=.45, rough=.1)
    glow = mat('AtticLightDim', 'FFC06A', .9)
    snow = mat('Snow', 'D4DEEA', .08)
    p.box((0, 0, .03), (.88, .8, .06), zinc, j=0)
    for sy in [-1, 1]:
        p.box((0, sy * .34, .2), (.76, .08, .34), wood, j=.003)
    for sx in [-1, 1]:
        p.box((sx * .36, 0, .2), (.08, .76, .34), wood, j=.003)
    p.box((0, 0, .12), (.64, .6, .02), glow, j=0)                       # the lit attic far below the glass
    n0 = mark(p)
    p.box((0, 0, .4), (.82, .78, .05), wood, j=0)
    p.box((0, 0, .43), (.66, .62, .02), glass, j=0)
    p.box((0, 0, .44), (.03, .62, .02), wood, j=0)
    turn(p, n0, Matrix.Rotation(-.12, 3, 'X'), (0, .4, .4))
    p.box((.3, -.42, .25), (.06, .04, .1), zinc, j=0)                   # latch
    snow_lumps(p, [V(-.25 + k * .25, .3, .5) for k in range(3)] + [V(.38, -.1, .47)], snow, (.15, .1, .045))
    snow_lumps(p, [V(cos(a) * .44, sin(a) * .4, 0) for a in [.2, 2.3, 3.3, 5.4]], snow, (.2, .14, .05))


def roof_vent(p):
    pipe = mat('VentPipe', '6A6E76', rough=.4)
    rust = mat('Rust', '6A3A22')
    zinc = mat('GutterZinc', '5A606A', rough=.4)
    snow = mat('Snow', 'D4DEEA', .08)
    p.lathe([(0, .3), (.04, .3), (.1, .16), (.14, .15)], zinc, 10)
    pts = [V(0, 0, .1), V(.02, 0, .5), V(.1, -.02, .82), V(.24, -.05, 1.02)]
    p.loft(pts, [.11, .11, .11, .11], pipe, 10, j=0)
    for k, q in enumerate(pts[1:3]):
        p.loft([q + V(0, 0, -.02), q + V(0, 0, .02)], [.125, .125], rust, 10, j=0)   # seams
    top = pts[-1]
    n0 = mark(p)
    p.bar(top + V(-.08, 0, 0), top + V(-.08, 0, .14), .012, zinc, 3, j=0)
    p.bar(top + V(.08, 0, 0), top + V(.08, 0, .14), .012, zinc, 3, j=0)
    p.lathe([(top.z + .12, .24), (top.z + .14, .24), (top.z + .26, .04), (top.z + .27, 0)], rust, 10, center=(top.x, top.y, 0))
    snow_lumps(p, [top + V(0, 0, .26)], snow, (.2, .18, .07), .05)
    turn(p, n0, Matrix.Rotation(.3, 3, 'Y'), top)
    for k in range(3):
        p.ico((.08 + k * .05, -.12, .88 - k * .22), .02, rust, 1, j=0)
    snow_lumps(p, [V(cos(a) * .3, sin(a) * .28, 0) for a in [.5, 2.0, 3.4, 4.8]], snow, (.2, .15, .06))


def roof_snowdrift(p):
    snow = mat('Snow', 'D4DEEA', .08)
    shade = mat('SnowShade', 'A9B6C8', .04)
    mitten = mat('Mitten', 'B0283A')
    cuff = mat('MittenCuff', 'E8E0D0')
    # a wind-carved drift: a long gentle windward face (front), a crest that curls over into a steep lee side (back)
    prof = [(-.44, 0), (-.36, .12), (-.22, .3), (-.06, .5), (.06, .66), (.14, .74), (.2, .72), (.17, .62), (.24, .5), (.34, .3),
            (.42, .1), (.44, 0)]
    rings = []
    nx = 13
    for i in range(nx):
        t = i / (nx - 1)
        x = -.43 + .86 * t
        hgt = .3 + .7 * sin(pi * (.1 + .8 * t)) ** .7 * (1 + .15 * sin(t * 11))
        dy = .08 * sin(t * 6.5)                                   # the crest snakes
        ring = []
        for k, (y, z) in enumerate(prof):
            rip = .035 * sin(k * 2.1 + i * 1.3) if 0 < k < 5 else 0.0   # wind ripples on the windward face
            ring.append(V(x + .02 * sin(k + i), y * (.8 + .2 * hgt) + dy + rip, z * hgt + rip * .6))
        rings.append(ring)
    p.rings(rings, snow, closed=False, tri=True, j=.012, fm=lambda i, k: shade if k >= 7 or k < 1 else snow, cap0=True, cap1=True)
    for k in range(4):                                            # loose clumps blown off the crest
        p.ico((random.uniform(-.35, .35), random.uniform(-.5, -.38), .03), random.uniform(.04, .07), snow, 1, j=.005)
    # a lost red mitten on the windward face
    n0 = mark(p)
    p.ico((0, 0, 0), (.08, .05, .11), mitten, 1, j=.004)
    p.ico((.07, 0, .02), (.03, .03, .05), mitten, 1, j=.003)
    p.lathe([(-.15, .06), (-.09, .065)], cuff, 8)
    turn(p, n0, Matrix.Rotation(1.1, 3, 'Y'), (0, 0, 0))
    turn(p, n0, Matrix.Rotation(-.5, 3, 'X'), (0, 0, 0))
    for v in since(p, n0):
        v.co += V(-.2, -.2, .33)


def roof_nest(p):
    wood = mat('CrateWood', '5A4330')
    wood2 = mat('CrateWoodB', '473426')
    twig = mat('Twig', '3A2C20')
    twig2 = mat('TwigB', '5A4632')
    down = mat('Down', '8A8478')
    feather = mat('CrowFeather', '15151C', rough=.35)
    egg = mat('Egg', '9AB0A0')
    shiny = mat('Trinket', 'D8B060', .3, rough=.25)
    snow = mat('Snow', 'D4DEEA', .08)
    # an old crate on its side as the base
    for s in [-1, 1]:
        p.box((s * .33, 0, .24), (.04, .6, .48), wood, j=.003)
    for k in range(3):
        p.box((0, .29, .07 + k * .16), (.7, .03, .12), wood2, j=.003)
        p.box((0, -.29, .07 + k * .16), (.7, .03, .12), wood2, j=.003)
    p.box((0, 0, .47), (.7, .62, .03), wood, j=.003)
    # the nest: a ragged ring of sticks, a soft grey lining, eggs, a stolen key
    c = V(0, 0, .5)
    for k in range(34):
        a = random.uniform(0, tau)
        r = random.uniform(.17, .27)
        b = a + random.uniform(.6, 1.2)
        z0 = c.z + random.uniform(.0, .12)
        p.bar(c + V(r * cos(a), r * sin(a), z0 - c.z), c + V(r * cos(b), r * sin(b), z0 - c.z + random.uniform(-.03, .06)), .012,
              twig if k % 3 else twig2, 3, j=0)
    for k in range(6):
        a = random.uniform(0, tau)
        p.bar(c + V(.2 * cos(a), .2 * sin(a), .05), c + V(.42 * cos(a + .3), .42 * sin(a + .3), random.uniform(-.02, .1)), .01, twig, 3, j=0)
    p.ico(c + V(0, 0, .05), (.16, .16, .05), down, 1, j=.01)
    for k, (x, y) in enumerate([(-.05, .03), (.06, -.02), (.01, .08)]):
        p.ico(c + V(x, y, .1), (.045, .035, .035), egg, 1, rot=(0, 0, k), j=0)
    p.torus(c + V(.12, -.12, .12), .03, .007, shiny, 'X', 8, 3)
    p.bar(c + V(.12, -.09, .12), c + V(.12, .0, .13), .006, shiny, 3, j=0)
    # feathers scattered on the crate and the roof
    for k in range(7):
        a = random.uniform(0, tau)
        q = V(random.uniform(-.4, .4), random.uniform(-.45, .3), random.choice([.01, .01, .49, .2]))
        if q.z == .2:
            q.y = -.33
        L = random.uniform(.12, .2)
        p.loft([q, q + V(L * .5 * cos(a), L * .5 * sin(a), .01), q + V(L * cos(a), L * sin(a), .0)], [(.012, .004), (.03, .006), 0], feather, 4, j=0)
    snow_lumps(p, [V(-.28, .2, .5), V(.3, -.22, .5), V(-.3, -.2, .5)], snow, (.12, .1, .04))
    snow_lumps(p, [V(-.4, .3, 0), V(.42, .25, 0)], snow, (.18, .14, .05))


ROOF_PROPS = {'roof_chimney': roof_chimney, 'roof_antenna': roof_antenna, 'roof_skylight': roof_skylight, 'roof_vent': roof_vent,
              'roof_snowdrift': roof_snowdrift, 'roof_nest': roof_nest}


# ================================================================== LIVING ROOM 客厅（电 / 风）
def cable(p, pts, r, m, sides=5):
    """a loose cable along pts"""
    p.loft([V(*q) for q in pts], [r] * len(pts), m, sides, j=0)


def books(p, x0, x1, y, z, depth, ms, seed=0, lean_last=True):
    """a row of books standing on a shelf at height z, from x0 to x1"""
    rnd = random.Random(seed)
    x = x0
    i = 0
    while x < x1 - .03:
        t = rnd.uniform(.03, .065)
        hh = rnd.uniform(.18, .27)
        if x + t > x1:
            break
        p.box((x + t / 2, y, z + hh / 2), (t, depth * rnd.uniform(.8, 1.0), hh), ms[(i * 7 + seed) % len(ms)], j=0)
        x += t + .004
        i += 1
    return x


def living():
    w, h = W8, H
    paper = mat('LivingPaper', '263046')
    stripe = mat('LivingStripe', '2E3A54')
    panel = mat('LivingWainscot', '2A2220')
    trim = mat('LivingTrim', '4A3A30')
    oak = mat('LivingOak', '3A2A20')
    oak2 = mat('LivingOakDark', '261A14')
    glass = mat('NightSky', '902734', .42)
    curtain = mat('CurtainNavy', '1E2840')
    curtain2 = mat('CurtainNavyFold', '2C3A5A')
    brass = mat('LivingBrass', 'B08A4A', rough=.35)
    doorlight = mat('Nightlight', 'FFAD54', .96)
    shadow = mat('Caulk', '1B1C2A')
    bark = mat('Sycamore', '100F20')
    tvcase = mat('ConsoleWalnut', '3A2618', rough=.6)
    bezel = mat('TvBezelInk', '121113', rough=.45)
    static = mat('TvStatic', 'CFE2FF', 3.0)
    vcr = mat('VcrBlack', '18181B', rough=.4)
    clock = mat('VcrClockGreen', '6AFF9A', 4.0)
    cord = mat('CordBlack', '101012', rough=.6)
    photo = mat('PhotoSepia', '8A7A62')
    photo2 = mat('PhotoBlue', '4A5A72')
    socket = mat('SocketCream', '9E9682', rough=.45)
    plugm = mat('PlugCream', 'B5AD98', rough=.5)
    rad_m = mat('RadiatorIron', '3A3C42', rough=.45)
    face = mat('ClockFace', 'D8CFB4', .15)
    hand = mat('ClockHand', '1B1C2A')
    bk = [mat('BookRed', '5A2224'), mat('BookGreen', '2C4232'), mat('BookBlue', '2A3650'), mat('BookOchre', '7A5A2A'),
          mat('BookCream', '9A8E72'), mat('BookBrown', '4A3022')]
    for side in range(4):
        p = wall_part(side, 1701)
        plaque(p, 0, 0, h / 2, w * 2 + .15, .162, h, paper)
        # wallpaper: thin vertical stripes above the dado rail
        for k in range(-26, 27):
            x = k * .2
            if abs(x) < w - .05:
                plaque(p, x, .085, 2.45, .05, .01, 2.3, stripe)
        # dado: dark panelling to 1.1 m, rail, skirting
        plaque(p, 0, .095, .55, 2 * w, .03, 1.1, panel)
        plaque(p, 0, .12, 1.12, 2 * w, .07, .06, trim)
        plaque(p, 0, .12, .07, 2 * w, .06, .14, oak2)
        plaque(p, 0, .08, h - .1, 2 * w, .22, .2, trim)          # cornice
        for k in range(-6, 7):
            frame(p, k * .82, .56, .62, .78, .11, trim, panel, bar=.03)
        if side == 0:
            # bay window on the moon wall, heavy navy drapes drawn almost shut, a gap of moonlight
            sash(p, .12, 2.05, 2.2, 2.2, .1, oak, glass, cols=3, rows=3)
            branches(p, .12, 1.0, 3.1, .9, .14, bark, 2)
            plaque(p, .12, .22, .98, 2.5, .32, .06, oak)              # sill
            for s in [-1, 1]:
                q = []
                for k, (z, b, off) in enumerate([(.0, .7, .05), (.6, .62, .05), (1.6, .66, .0), (2.6, .7, .0), (3.4, .72, -.02)]):
                    q.append([V(.12 + s * (.62 + b * (i / 12 - .5) + off), -.3 + .07 * cos(i * pi * .8), z) for i in range(13)])
                p.rings(q, curtain, closed=False, tri=True, j=.006)
                for k in range(5):
                    a = q[k][2]
                    p.bar(a + V(0, -.02, 0), a + V(0, -.02, .5 if k < 4 else .1), .02, curtain2, 4, j=0)
            p.box((.12, -.3, 3.45), (2.9, .26, .3), curtain2, j=0)        # pelmet
            rod(p, -1.4, 3.3, 1.64, 3.3, .025, brass, .26)
            # radiator under the sill
            for k in range(12):
                p.box((.12 - .66 + k * .12, -.2, .5), (.07, .1, .7), rad_m, j=0)
            p.box((.12, -.2, .14), (1.5, .08, .04), rad_m, j=0)
            p.box((.12, -.2, .86), (1.5, .08, .04), rad_m, j=0)
        elif side == 1:
            # the TV wall: a console with the TV left on, snow on the screen, the VCR blinking 12:00
            T = V(-.9, -.4, 0)
            p.box((T.x, T.y, .32), (1.9, .55, .6), tvcase, j=0)
            p.box((T.x, T.y, .64), (1.96, .6, .04), oak2, j=0)
            for s in [-1, 1]:
                plaque(p, T.x + s * .48, .68, .32, .86, .02, .5, oak2)
                p.ico((T.x + s * .1, -.69, .32), .02, brass, 1, j=0)
            p.box((T.x - .45, T.y - .05, .74), (.62, .4, .14), vcr, j=0)       # VCR
            p.box((T.x - .55, T.y - .255, .76), (.22, .01, .05), shadow, j=0)
            for k, x in enumerate([-.33, -.29, -.25, -.19]):                     # "12:00"
                p.box((T.x + x, T.y - .256, .77), (.025, .01, .035), clock, j=0)
            # the set itself, a big tube in a walnut box
            C = V(T.x + .25, T.y + .05, 1.18)
            p.box((C.x, C.y, C.z), (1.0, .55, .8), tvcase, j=0)
            p.box((C.x, C.y + .2, C.z + .05), (.7, .5, .55), tvcase, j=0)
            p.box((C.x - .1, C.y - .28, C.z), (.74, .02, .6), bezel, j=0)
            p.box((C.x - .1, C.y - .292, C.z), (.64, .01, .5), static, j=0)       # 雪花屏 (TvStatic → static shader)
            for k, z in enumerate([C.z + .2, C.z + .05]):
                p.loft([(C.x + .38, C.y - .28, z), (C.x + .38, C.y - .32, z)], [.035, .032], mat('KnobCream', 'B0A48A'), 8, j=0)
            for s in [-1, 1]:
                p.loft([(C.x + s * .05, C.y, C.z + .4), (C.x + s * .3, C.y - .05, C.z + .85)], [.008, .005], brass, 4, j=0)
            # cables: from the back, down the console side and out across the floor (the board edge)
            cable(p, [(T.x + .95, -.1, .5), (T.x + 1.05, -.2, .2), (T.x + 1.12, -.5, .02), (T.x + 1.1, -.9, .02),
                      (T.x + 1.35, -1.2, .02)], .022, cord)
            cable(p, [(T.x - .95, -.1, .5), (T.x - 1.05, -.25, .1), (T.x - 1.2, -.6, .02), (T.x - 1.0, -1.0, .02),
                      (T.x - 1.3, -1.25, .02)], .02, cord)
            # wall socket with a fat adapter and three plugs
            plaque(p, .55, .1, .3, .16, .02, .22, socket)
            p.box((.55, -.16, .3), (.14, .12, .2), plugm, j=0)
            for k in range(3):
                cable(p, [(.5 + .05 * k, -.22, .22), (.48 + .07 * k, -.3, .06), (.4 + .12 * k, -.5, .02), (.2 + .25 * k, -.8, .02)],
                      .016, cord)
            # family photos above, one hanging crooked; a wall clock
            for i, (x, z, a, b, tl) in enumerate([(-1.7, 2.3, .35, .45, .0), (-1.2, 2.45, .3, .3, .06), (-.6, 2.35, .4, .5, -.03),
                                                 (.0, 2.5, .3, .4, .12), (.45, 2.3, .25, .3, 0)]):
                picture(p, x, z, a, b, .1, trim if i % 2 else brass, photo if i % 2 else photo2, tl)
            p.disc((-.9, -.12, 3.05), (0, -1, 0), .2, face, 16)
            p.torus((-.9, -.12, 3.05), .21, .025, brass, 'Y', 16)
            rod(p, -.9, 3.05, -.9, 3.18, .01, hand, .14)
            rod(p, -.9, 3.05, -.8, 2.98, .01, hand, .14)
            door(p, 2.4, oak, mat('DoorTrimCream', '8A7E68'), doorlight, brass, w=1.0, h=2.35, ajar=-.6)
        elif side == 2:
            # built-in bookcase with a reading lamp on it
            X = -1.2
            p.box((X, -.2, 1.15), (2.0, .4, 2.3), oak2, j=0)
            for k in range(5):
                z = .12 + k * .46
                p.box((X, -.22, z), (1.92, .38, .03), oak, j=0)
                if k < 4:
                    books(p, X - .9, X + .9 - (.3 if k == 2 else 0), -.24, z + .015, .3, bk, seed=k * 5 + 1)
            p.box((X, -.22, 2.32), (2.08, .44, .06), trim, j=0)
            for s in [-1, 1]:
                p.box((X + s * .98, -.22, 1.15), (.05, .42, 2.3), oak, j=0)
            p.lathe([(1.07, .07), (1.12, .05), (1.25, .02)], brass, 8, center=(X + .7, -.25, 0))
            p.lathe([(1.25, .14), (1.42, .08)], mat('LampShadeWarm', 'E8B878', 1.1), 10, center=(X + .7, -.25, 0), cap0=False, cap1=False)
            picture(p, 1.6, 2.1, .8, .6, .1, brass, mat('PaintingSea', '2A3A4A'), .02)
            plaque(p, 1.6, .1, .3, .16, .02, .22, socket)
            p.box((1.6, -.15, .3), (.12, .1, .18), plugm, j=0)
            cable(p, [(1.6, -.2, .22), (1.55, -.3, .05), (1.3, -.6, .02), (1.0, -.9, .02)], .016, cord)
        else:
            # south wall: a sideboard with a mirror over it
            p.box((0, -.25, .45), (1.8, .45, .9), oak, j=0)
            p.box((0, -.25, .92), (1.9, .5, .04), oak2, j=0)
            for s in [-1, 1]:
                plaque(p, s * .45, .48, .45, .8, .02, .7, oak2)
            p.disc((0, -.1, 1.8), (0, -1, 0), (.55, .4), mat('Mirror', '779BA5', .14, rough=.14), 18)
            p.torus((0, -.12, 1.8), .56, .04, brass, 'Y', 18, sb=.75)
            door(p, -2.6, oak, trim, doorlight, brass, w=.95, h=2.25)
        place_wall(p, side)


# ------------------------------------------------------------------ living-room props
def liv_sofa(p):
    cloth = mat('LoveseatRust', '5A3328')
    cloth2 = mat('LoveseatRustShade', '42241C')
    wood = mat('LivingOakDark', '261A14')
    throw = mat('ThrowCrochet', '8A7A52')
    throw2 = mat('ThrowCrochetB', '3A5A5A')
    cush = mat('CushionMustard', '8A6A2A')
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.cone((s * .38, t * .24, .1), (s * .39, t * .25, 0), .03, wood, 5)
    p.box((0, .02, .22), (.86, .58, .2), cloth2)
    for s in [-1, 1]:
        p.ico((s * .19, -.04, .36), (.2, .27, .07), cloth, 2)                   # seat cushions, sagging
    p.box((0, .24, .6), (.84, .14, .6), cloth2)
    for s in [-1, 1]:
        p.ico((s * .2, .16, .58), (.2, .07, .2), cloth, 2)                      # back cushions
        p.box((s * .41, .0, .38), (.1, .6, .3), cloth)                           # arms
        p.loft([(s * .41, .3, .54), (s * .41, -.3, .54)], [(.07, .05), (.07, .05)], cloth, 8, j=0)
    p.ico((.28, .1, .5), (.12, .06, .12), cush, 1)                              # a scatter cushion
    # crocheted throw over the back and one arm, squares in two colours
    q = [[V(x, y, z) for x in [-.42, -.2, 0, .2, .42]] for y, z in [(.32, .9), (.28, .93), (.2, .78), (.15, .6)]]
    p.rings(q, throw, closed=False, tri=True, fm=lambda i, k: throw2 if (i + int(k)) % 2 else throw)
    p.box((-.42, -.05, .52), (.12, .4, .03), throw2, rot=(0, -.2, 0))


def liv_bookshelf(p):
    wood = mat('LivingOak', '3A2A20')
    wood2 = mat('LivingOakDark', '261A14')
    bk = [mat('BookRed', '5A2224'), mat('BookGreen', '2C4232'), mat('BookBlue', '2A3650'), mat('BookOchre', '7A5A2A'),
          mat('BookCream', '9A8E72'), mat('BookBrown', '4A3022')]
    globe_glass = mat('SnowGlobe', 'B8D0E8', .25, alpha=.6)
    frame_m = mat('LivingBrass', 'B08A4A', rough=.35)
    p.box((0, .12, .9), (.84, .04, 1.8), wood2)
    for s in [-1, 1]:
        p.box((s * .4, 0, .9), (.04, .3, 1.8), wood)
    for k in range(5):
        z = .04 + k * .44
        p.box((0, 0, z), (.8, .3, .03), wood)
        if k < 4:
            end = books(p, -.37, .37 - (.22 if k == 1 else 0), .0, z + .015, .24, bk, seed=k * 3 + 7)
            if k == 1:
                p.ico((.25, -.02, z + .07), .055, globe_glass, 2)                 # a snow globe
                p.lathe([(z + .015, .05), (z + .04, .045)], wood2, 8, center=(.25, -.02, 0))
            if k == 3:
                n0 = mark(p)
                p.box((.28, -.02, z + .13), (.1, .02, .14), frame_m)
                turn(p, n0, Matrix.Rotation(-.2, 3, 'X'), (.28, -.02, z + .06))
    p.box((0, 0, 1.79), (.86, .34, .04), wood2)
    # a couple of books fallen out on the floor
    p.box((-.1, -.3, .02), (.18, .24, .035), bk[2], rot=(0, 0, .4))
    p.box((.12, -.32, .03), (.16, .22, .03), bk[0], rot=(.08, 0, -.3))


def liv_tvstand(p):
    wood = mat('LivingOak', '3A2A20')
    wood2 = mat('LivingOakDark', '261A14')
    case = mat('TvCaseBrown', '2E2620', rough=.55)
    case2 = mat('TvCaseDark', '1B1715', rough=.6)
    screen = mat('TvScreenOff', '1A2228', rough=.08)
    glint = mat('TvScreenGlint', '6A7A8A', rough=.05)
    metal = mat('TvChrome', '9AA3AD', rough=.3)
    vcr = mat('VcrBlack', '18181B', rough=.4)
    cord = mat('CordBlack', '101012', rough=.6)
    tape = mat('VhsTape', '141414', rough=.4)
    label = mat('VhsLabel', 'B8B09A')
    knob = mat('KnobCream', 'B0A48A')
    # low cabinet with two doors and an open shelf
    p.box((0, 0, .26), (.86, .46, .44), wood)
    p.box((0, 0, .5), (.9, .5, .04), wood2)
    for s in [-1, 1]:
        p.cone((s * .38, -.18, .06), (s * .4, -.2, 0), .025, wood2, 4)
        p.cone((s * .38, .18, .06), (s * .4, .2, 0), .025, wood2, 4)
    p.box((0, -.231, .3), (.8, .01, .3), wood2)
    p.box((0, -.2, .17), (.78, .08, .02), wood2)
    p.box((-.15, -.18, .28), (.36, .2, .08), vcr)                               # VCR on the shelf
    for k in range(3):
        p.box((.2 + k * .05, -.12, .3), (.035, .2, .12), tape)                  # tapes
        p.box((.2 + k * .05, -.221, .3), (.036, .005, .08), label)
    # the TV, switched off: a dark glassy screen with a pale glint
    C = V(0, .02, .78)
    p.box(C, (.62, .46, .5), case)
    p.lathe([(C.z - .2, .2, .16, .25), (C.z + .2, .2, .16, .25)], case2, 4, phase=pi / 4)
    p.box((C.x - .07, C.y - .232, C.z), (.44, .01, .38), case2)
    p.box((C.x - .07, C.y - .24, C.z), (.38, .01, .32), screen)
    p.bar((C.x - .2, C.y - .246, C.z + .1), (C.x - .06, C.y - .246, C.z + .14), .008, glint, 3)
    for k, z in enumerate([C.z + .1, C.z - .02]):
        p.loft([(C.x + .23, C.y - .232, z), (C.x + .23, C.y - .26, z)], [.03, .028], knob, 8, j=0)
    for s, d in [(1, V(.5, .1, 1)), (-1, V(-.7, .05, .8))]:
        d = d.normalized()
        b = C + V(0, .05, .25)
        p.lathe([(b.z, .05), (b.z + .04, .02)], case2, 8, center=(b.x, b.y, 0))
        p.loft([b + V(0, 0, .03), b + d * .42], [.006, .004], metal, 4, j=0)
        p.ico(b + d * .42, .012, metal, 1, j=0)
    # cables spilling off the back onto the floor
    cable(p, [(.15, .23, .7), (.25, .3, .4), (.3, .35, .05), (.38, .42, .02), (.45, .38, .02)], .015, cord)
    cable(p, [(-.2, .23, .25), (-.3, .32, .05), (-.42, .3, .02), (-.44, .1, .02), (-.45, -.2, .02)], .013, cord)


def liv_armchair(p):
    wood = mat('LivingOakDark', '261A14')
    cloth = mat('ArmchairMoss', '3E4A3A')
    cloth2 = mat('ArmchairMossShade', '2C3629')
    doily = mat('Doily', 'C8C0A8')
    knit = mat('KnitWine', '6A2A30')
    yarn = mat('YarnBlue', '3A5A8A')
    for s in [-1, 1]:
        for t in [-1, 1]:
            p.cone((s * .3, t * .27, .16), (s * .32, t * .29, 0), .03, wood, 5)
    p.box((0, .02, .28), (.66, .6, .22), cloth)
    p.ico((0, -.05, .42), (.27, .26, .07), cloth2, 2)
    p.lathe([(.38, .3, .08, .28), (.88, .31, .1, .28), (1.1, .26, .09, .26), (1.16, .0, .0, .26)], cloth, 10)
    for s in [-1, 1]:
        p.box((s * .3, .0, .48), (.1, .58, .2), cloth)
        p.loft([(s * .3, .3, .6), (s * .3, -.3, .6)], [(.07, .05), (.07, .05)], cloth2, 8, j=0)
        p.ico((s * .26, .2, .92), (.08, .12, .2), cloth, 1)                       # wings
    p.box((0, .27, 1.02), (.3, .02, .22), doily, rot=(-.2, 0, 0))                 # antimacassar
    # knitting left on the seat, a ball of yarn rolled to the floor with its thread
    p.ico((-.08, -.1, .5), (.13, .1, .03), knit, 1)
    p.bar((-.1, -.15, .52), (.1, -.05, .55), .006, wood, 3)
    p.bar((-.12, -.08, .52), (.08, -.18, .56), .006, wood, 3)
    p.ico((.25, -.4, .06), .06, yarn, 2)
    cable(p, [(-.05, -.12, .5), (.05, -.3, .4), (.15, -.36, .1), (.22, -.4, .05)], .004, yarn, 3)


def liv_lamp(p):
    brass = mat('LivingBrass', 'B08A4A', rough=.35)
    shade = mat('LampShadeWarm', 'E8B878', 1.1)
    shade_in = mat('LampBulbGlow', 'FFD89A', 3.0)
    wood = mat('LivingOak', '3A2A20')
    wood2 = mat('LivingOakDark', '261A14')
    cord = mat('CordBlack', '101012', rough=.6)
    phone = mat('PhoneRed', '6A1E1E', rough=.35)
    tray = mat('AshtrayGlass', '6E8A8A', rough=.15)
    # floor lamp on a weighted base, a fringed shade, its glow underneath
    L = V(-.18, .12, 0)
    p.lathe([(0, .16), (.03, .16), (.05, .08), (.07, .03)], brass, 12, center=(L.x, L.y, 0))
    p.lathe([(.07, .018), (1.45, .014)], brass, 6, center=(L.x, L.y, 0))
    p.lathe([(1.4, .04), (1.48, .03)], brass, 8, center=(L.x, L.y, 0))
    p.lathe([(1.36, .26), (1.72, .14)], shade, 14, center=(L.x, L.y, 0), cap0=False, cap1=False)
    p.lathe([(1.44, .06), (1.52, .05), (1.56, 0)], shade_in, 10, center=(L.x, L.y, 0))
    for k in range(20):
        a = k * tau / 20
        p.bar((L.x + .26 * cos(a), L.y + .26 * sin(a), 1.36), (L.x + .265 * cos(a), L.y + .265 * sin(a), 1.31), .006, shade, 3, j=0)
    p.lathe([(1.0, .01), (1.0, .012)], brass, 6, center=(L.x, L.y, 0))
    p.bar((L.x + .01, L.y, 1.05), (L.x + .01, L.y, .95), .005, brass, 3, j=0)        # pull chain
    # a little side table with the corded phone and an ashtray
    T = V(.22, -.12, 0)
    p.lathe([(.0, .12), (.02, .12), (.04, .03), (.5, .025), (.52, .2), (.55, .2)], wood, 12, center=(T.x, T.y, 0))
    p.lathe([(.55, .19), (.56, .0)], wood2, 12, center=(T.x, T.y, 0))
    p.box((T.x - .02, T.y, .6), (.16, .2, .08), phone)
    p.lathe([(.64, .05), (.65, .04)], phone, 10, center=(T.x - .02, T.y - .02, 0))
    for s in [-1, 1]:
        p.ico((T.x - .02 + s * .1, T.y + .03, .68), (.045, .05, .03), phone, 1)
    p.bar((T.x - .12, T.y + .03, .68), (T.x + .08, T.y + .03, .68), .016, phone, 6)
    cable(p, [(T.x - .1, T.y + .08, .6), (T.x - .2, T.y + .15, .45), (T.x - .15, T.y + .1, .3), (T.x - .2, T.y + .18, .02)], .006, cord, 4)
    p.lathe([(.56, .06), (.6, .07), (.61, .04)], tray, 10, center=(T.x + .1, T.y - .1, 0))
    cable(p, [(L.x, L.y, .04), (L.x + .1, L.y + .2, .015), (L.x + .3, L.y + .3, .015), (L.x + .45, L.y + .3, .015)], .01, cord)


def liv_plant(p):
    pot = mat('PotGlaze', '3A5A5A', rough=.3)
    pot2 = mat('PotGlazeRim', '2A4040', rough=.3)
    soil = mat('Soil', '1E1610')
    stem = mat('RubberStem', '2A3020')
    leaf = mat('RubberLeaf', '2A4A2A', rough=.35)
    leaf2 = mat('RubberLeafLight', '3E6A3A', rough=.35)
    can = mat('WateringCan', '5A6A72', rough=.35)
    p.lathe([(0, .17), (.05, .21), (.4, .25), (.44, .27), (.48, .26)], pot, 14)
    p.lathe([(.4, .26), (.48, .27)], pot2, 14, cap0=False, cap1=False)
    p.lathe([(.44, .24), (.45, .0)], soil, 14)
    rnd = random.Random(17)
    for k in range(5):
        a = k * tau / 5 + .4
        top = V(.09 * cos(a), .09 * sin(a), .8 + .14 * (k % 2) + .07 * k)
        mid = V(.05 * cos(a), .05 * sin(a), .66)
        p.loft([V(0, 0, .44), mid, top], [.02, .016, .009], stem, 5, j=0)
        for i in range(5):
            t = .3 + i * .17
            b = V(0, 0, .44).lerp(top, t) if t < 1 else top
            b2 = mid.lerp(top, t)
            ang = a + i * 2.2 + rnd.uniform(-.3, .3)
            d = V(cos(ang), sin(ang), .35 + .3 * rnd.random()).normalized()
            L = .26 + .1 * rnd.random()
            u = d.cross(V(0, 0, 1)).normalized()
            tip = b2 + d * L
            midp = b2 + d * L * .5 + V(0, 0, .03)
            q = [[b2, b2, b2], [midp - u * .09, midp + V(0, 0, .02), midp + u * .09], [tip, tip, tip]]
            p.rings(q, leaf2 if (k + i) % 3 == 0 else leaf, closed=False, j=0)
    # a watering can left beside the pot
    p.lathe([(0, .08), (.16, .08), (.18, .06)], can, 10, center=(.3, -.25, 0))
    p.loft([(.36, -.25, .06), (.45, -.28, .16), (.5, -.3, .2)], [.018, .014, .012], can, 5, j=0)
    p.torus((.24, -.25, .2), .06, .01, can, 'X', 8)


LIVING_PROPS = {'liv_sofa': liv_sofa, 'liv_bookshelf': liv_bookshelf, 'liv_tvstand': liv_tvstand, 'liv_armchair': liv_armchair,
                'liv_lamp': liv_lamp, 'liv_plant': liv_plant}
# ================================================================== STREET 门外的路（电 / 雾）
# The night road right outside the child's front gate. The board is the road itself (floor style 11, dark wet
# asphalt; the game draws the car lanes as marks). Around it: kerbs and sidewalks; across the road (north) the bus
# stop with its lit ad panel, a utility pole with a humming transformer, low garden walls and dark houses; west and
# east the road runs on into the fog under a row of street lamps (that is where the cars come from); behind the
# deploy row (south) the child's own garden fence with the gate left open, the path up to the porch and the lit
# window. Fog is geometry (stacked translucent veils, and colours that fade with distance), so it shows in the
# compatibility renderer too; Forward+ adds its volumetric fog on top.
# Corners: North owns the whole of its kerb line (both far corners), West and East own the road and the south
# sidewalk beyond the board, South owns only the span behind the board.

FOG = '7E8AA2'


def mixhex(a, b, t):
    ca = [int(a[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b[i:i + 2], 16) for i in (0, 2, 4)]
    return ''.join('%02X' % round(x + (y - x) * t) for x, y in zip(ca, cb))


def far(name, hexcol, k, emit=0.0, rough=.85, fog=FOG):
    """the same material seen through k veils of fog (k=0 near): colour drifts toward the fog, glow dims"""
    if k <= 0:
        return mat(name, hexcol, emit, rough=rough)
    t = min(.82, 1 - .8 ** (k * 1.4))
    return mat('%sF%d' % (name, k), mixhex(hexcol, fog, t), emit * (.82 ** k), rough=rough)


def quad(p, a, b, c, d, m):
    p.rings([[V(*a), V(*b)], [V(*d), V(*c)]], m, closed=False, j=0)


def veil(p, x0, x1, y, top, ms):
    """a curtain of fog across the view: translucent strips, thinner as they rise (ms: densest first)"""
    n = len(ms)
    zs = [top * (k / n) ** 1.4 for k in range(n + 1)]
    for k in range(n):
        quad(p, (x0, y, zs[k]), (x1, y, zs[k]), (x1, y, zs[k + 1]), (x0, y, zs[k + 1]), ms[k])


def mist(p, x0, x1, y0, y1, zs, m):
    """low-lying mist: horizontal translucent sheets"""
    for z in zs:
        quad(p, (x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), m)


def kerb(p, x0, x1, y, stone, stone2, hh=.16, d=.25):
    """kerb stones along x, their road face at y (the road is on the -y side)"""
    x = x0
    k = 0
    while x < x1 - .05:
        L = min(1.0, x1 - x)
        p.box((x + L / 2, y + d / 2, hh / 2 - .02), (L - .015, d, hh + .04), stone if (k * 5) % 3 else stone2, j=.003)
        x += L
        k += 1


def paving(p, x0, x1, y0, y1, z, slab, slab2, seam, size=.62, near=13.0):
    """sidewalk: seam-coloured bed, square slabs on it (only near the board; plain far away)"""
    p.box(((x0 + x1) / 2, (y0 + y1) / 2, (z - .03) / 2 - .02), (x1 - x0, y1 - y0, z - .03 + .04), seam, j=0)
    ny = max(1, int((y1 - y0) / size + .5))
    sy = (y1 - y0) / ny
    x = x0
    while x < x1 - .05:
        L = min(size, x1 - x)
        if abs(x + L / 2) > near:
            p.box((x + L / 2, (y0 + y1) / 2, z - .015), (L, y1 - y0, .03), slab, j=0)
        else:
            for i in range(ny):
                tilt = (random.uniform(-.02, .02), random.uniform(-.02, .02), 0) if random.random() < .12 else (0, 0, 0)
                p.box((x + L / 2, y0 + (i + .5) * sy, z - .015), (L - .025, sy - .025, .03), slab if random.random() < .7 else slab2, rot=tilt, j=0)
        x += L


def street_lamp(p, base, height, arm, iron, glow, cone=None, s=1.0, hood=None, halo=None):
    """old iron street lamp: fluted foot, tapering post, swan-neck arm reaching `arm` (x, y) and a hooded lantern
    hanging from its tip; glow = emissive glass, cone = the faint light falling from it"""
    b = V(*base)
    z0 = b.z
    p.lathe([(z0, .15 * s), (z0 + .06 * s, .15 * s), (z0 + .1 * s, .115 * s), (z0 + .38 * s, .095 * s), (z0 + .45 * s, .075 * s),
             (z0 + .5 * s, .07 * s)], iron, 8, center=(b.x, b.y, 0))
    top = b + V(0, 0, height)
    p.loft([b + V(0, 0, .5 * s), b + V(0, 0, height * .6), top], [.06 * s, .048 * s, .04 * s], iron, 6, j=0)
    p.lathe([(top.z - .2, .055 * s), (top.z - .15, .07 * s), (top.z - .1, .055 * s)], iron, 6, center=(b.x, b.y, 0))
    a = V(arm[0], arm[1], 0)
    tip = top + a + V(0, 0, .05)
    p.loft([top, top + V(0, 0, .22 * s), top + a * .35 + V(0, 0, .36 * s), top + a * .8 + V(0, 0, .28 * s), tip + V(0, 0, .16 * s)],
           [.035 * s, .033 * s, .03 * s, .028 * s, .025 * s], iron, 5, j=0)
    p.cone(top + V(0, 0, .2 * s), top + V(0, 0, .42 * s), .03 * s, iron, 5, j=0)       # finial
    for t in [.2, .5]:                                                              # scroll under the arm
        q = top + a * t
        p.torus(q + V(0, 0, .1 * s), .07 * s, .012 * s, iron, 'X' if abs(arm[1]) > abs(arm[0]) else 'Y', 8, 3)
    hz = tip.z + .1 * s
    p.lathe([(hz + .04 * s, .02 * s), (hz, .05 * s), (hz - .04 * s, .2 * s), (hz - .08 * s, .23 * s), (hz - .1 * s, .2 * s)],
            hood or iron, 8, center=(tip.x, tip.y, 0))
    p.lathe([(hz - .09 * s, .13 * s), (hz - .2 * s, .12 * s), (hz - .3 * s, .085 * s), (hz - .32 * s, .0)], glow, 8,
            center=(tip.x, tip.y, 0))
    if cone:
        p.lathe([(hz - .28 * s, .11 * s), (.03, 1.25 * s * (hz / 4.0))], cone, 12, center=(tip.x, tip.y, 0), cap0=False, cap1=False)
    if halo:                                                                        # the glow hanging in the wet air
        for r in [.28, .48, .78]:
            p.ico((tip.x, tip.y, hz - .2 * s), r * s, halo, 2, j=0)
    return tip


def car(p, c, ang, body, glass, chrome, tire, head, tail, L=3.7, Wd=1.62, lit=False):
    """an old rounded saloon parked at the kerb (length along x before turning)"""
    n0 = mark(p)
    hw = Wd / 2
    prof = [(-L / 2, .32), (-L / 2 + .05, .72), (-L / 2 + .55, .8), (-.95, .84), (L / 2 - .7, .84), (L / 2 - .12, .74), (L / 2, .5),
            (L / 2 - .05, .3)]
    rings = [[V(x, -hw, z) for x, z in prof], [V(x, hw, z) for x, z in prof]]
    p.rings([rings[0], rings[1]], body, closed=True, cap0=True, cap1=True, j=0)
    cab = [(-1.05, .83), (.72, .83), (.3, 1.33), (-.8, 1.33)]
    p.rings([[V(x, -hw + .1, z) for x, z in cab], [V(x, hw - .1, z) for x, z in cab]], glass, closed=True, cap0=True, cap1=True, j=0)
    p.box((-.25, 0, 1.335), (1.12, Wd - .18, .05), body, j=0)
    for s in [-1, 1]:
        p.bar((-.18, s * (hw - .08), .84), (-.2, s * (hw - .1), 1.33), .03, body, 4, j=0)
        p.bar((.71, s * (hw - .08), .84), (.3, s * (hw - .1), 1.33), .03, body, 4, j=0)
        p.bar((-1.05, s * (hw - .08), .84), (-.8, s * (hw - .1), 1.33), .03, body, 4, j=0)
        for wx in [-L / 2 + .72, L / 2 - .72]:
            p.loft([V(wx, s * hw - s * .2, .3), V(wx, s * hw + s * .02, .3)], [.31, .31], tire, 10, j=0)
            p.disc((wx, s * hw + s * .025, .3), (0, s, 0), .15, chrome, 8)
            p.loft([V(wx - .45, s * (hw + .01), .55), V(wx, s * (hw + .03), .66), V(wx + .45, s * (hw + .01), .55)], [(.035, .02)] * 3, body, 4, j=0)
    for s in [-1, 1]:
        p.box((L / 2 + .02, s * (hw - .3), .62), (.04, .26, .12), head, j=0)          # headlights (front = +x)
        p.box((-L / 2 - .01, s * (hw - .2), .62), (.04, .2, .1), tail, j=0)
    p.box((L / 2 + .02, 0, .36), (.06, Wd - .1, .1), chrome, j=0)                      # bumpers
    p.box((-L / 2 - .02, 0, .36), (.06, Wd - .1, .1), chrome, j=0)
    turn(p, n0, Matrix.Rotation(ang, 3, 'Z'), (0, 0, 0))
    for v in since(p, n0):
        v.co += V(*c)


def manhole(p, x, y, iron, rim, steam=None, glow=None, n=7, lift=0.0, tilt=0.0):
    p.lathe([(-.02, .4), (.02, .4), (.025, .36)], rim, 14, center=(x, y, 0))
    if glow:
        p.disc((x, y, .02), (0, 0, 1), .34, glow, 12)
    n0 = mark(p)
    p.lathe([(.02, .33), (.045, .33), (.05, .3)], iron, 14, center=(x, y, 0))
    for k in range(4):
        p.box((x, y, .052), (.5 - .1 * abs(k - 1.5), .025, .01), rim, rot=(0, 0, 0), j=0)
        p.box((x - .19 + k * .127, y, .052), (.025, .52 - .12 * abs(k - 1.5), .01), rim, j=0)
    if lift or tilt:
        turn(p, n0, Matrix.Rotation(tilt, 3, 'Y'), (x + .33, y, .02))
        for v in since(p, n0):
            v.co.z += lift
    if steam:
        for k in range(n):
            t = k / max(1, n - 1)
            r = .18 + .55 * t
            q = V(x - .35 * t * t + .06 * sin(k * 2.3), y + .2 * t, .12 + 1.5 * t)
            for f in [1.0, .72, .45]:                                   # nested shells: denser at the core, soft at the rim
                p.ico(q, (r * f, r * .9 * f, r * .5 * f), steam, 2, j=0)


def pickets(p, x0, x1, y, m, cap, rail, height=1.0, gap=.15, skip=()):
    x = x0
    i = 0
    while x < x1:
        if not any(a <= x <= b for a, b in skip):
            hh = height + .05 * sin(i * 2.7) - (.2 if i % 13 == 5 else 0)
            n0 = mark(p)
            p.box((x, y, hh / 2), (.09, .03, hh), m, j=.003)
            p.cone((x, y, hh), (x, y, hh + .08), .064, cap, 4, j=0)
            turn(p, n0, Matrix.Rotation(.05 * sin(i * 1.9), 3, 'Y'), (x, y, 0))
        x += gap
        i += 1
    segs = [(x0, x1)]
    for a, b in skip:
        segs = [s for seg in segs for s in ((seg[0], min(seg[1], a)), (max(seg[0], b), seg[1])) if s[1] - s[0] > .05]
    for a, b in segs:
        for z in [.28, height - .18]:
            p.box(((a + b) / 2, y + .03, z), (b - a, .03, .07), rail, j=0)


def facade(p, x, y, wd, hh, body, body2, roofm, trim, win, dark, rng, door_m=None, k=0):
    """a dark house front facing the road (-y): clapboard, a gable, a few windows lit"""
    p.box((x, y + 2.5, hh / 2), (wd, 5.0, hh), body2, j=0)
    rows = int(hh / .35)
    if k == 0:
        for r in range(rows):
            p.box((x, y - .01 * (r % 2), .175 + r * .35), (wd + .02, .04, .33), body if r % 2 else body2, j=0)
    gz = hh + wd * .32
    ring = lambda yy: [V(x - wd / 2 - .25, yy, hh - .1), V(x, yy, gz), V(x + wd / 2 + .25, yy, hh - .1)]
    p.rings([ring(y - .35), ring(y + 5.2)], roofm, closed=True, cap0=True, cap1=True, j=0)
    for fl in range(int(hh // 2.4)):
        for i in range(max(1, int(wd // 1.6))):
            wx = x - wd / 2 + .9 + i * 1.6
            if wx > x + wd / 2 - .5:
                continue
            zc = 1.3 + fl * 2.5
            lit = rng.random() < .3
            p.box((wx, y - .03, zc), (.78, .04, 1.05), trim, j=0)
            p.box((wx, y - .05, zc), (.66, .03, .93), win if lit else dark, j=0)
            if k == 0:
                p.box((wx, y - .07, zc), (.03, .02, .93), trim, j=0)
                p.box((wx, y - .07, zc + .1), (.66, .02, .03), trim, j=0)
    if door_m:
        p.box((x + wd / 2 - .9, y - .03, 1.05), (.95, .05, 2.1), door_m, j=0)


def skyline(p, w, side, body, win, glow, rng, n=12, y0=16, y1=26, span=34):
    """the town far off in the fog: roofs, a church spire, a water tower, a few lit windows, a skyglow"""
    for k in range(n):
        x = -span + 2 * span * (k + rng.uniform(.1, .9)) / n
        y = rng.uniform(y0, y1)
        wd, hh = rng.uniform(2.2, 4.5), rng.uniform(3.0, 7.5)
        p.box((x, y, hh / 2), (wd, 2.0, hh), body, rot=(0, 0, rng.uniform(-.1, .1)), j=0)
        rh = wd * .35
        p.rings([[V(x - wd / 2 - .1, y - 1.05, hh), V(x, y - 1.05, hh + rh), V(x + wd / 2 + .1, y - 1.05, hh)],
                 [V(x - wd / 2 - .1, y + 1.05, hh), V(x, y + 1.05, hh + rh), V(x + wd / 2 + .1, y + 1.05, hh)]], body, closed=True,
                cap0=True, cap1=True, j=0)
        for i in range(int(wd // .8)):
            for jz in range(int(hh // 1.4)):
                if rng.random() < .16:
                    p.box((x - wd / 2 + .5 + i * .8, y - 1.03, 1.0 + jz * 1.4), (.35, .04, .5), win, j=0)
    sx = rng.uniform(-8, 8)
    p.box((sx, y1 + 2, 5), (2.2, 2.2, 10), body, j=0)                                   # church tower and spire
    p.cone((sx, y1 + 2, 10), (sx, y1 + 2, 15.5), 1.5, body, 4, j=0)
    p.box((sx, y1 + .88, 7.5), (.6, .04, .9), glow, j=0)
    wx = sx + rng.choice([-13, 13])                                                     # water tower on stilts
    for a in range(4):
        t = a * tau / 4 + .4
        p.bar((wx + 1.2 * cos(t), y1 + 1.2 * sin(t), 0), (wx + .9 * cos(t), y1 + .9 * sin(t), 8), .08, body, 4, j=0)
    p.lathe([(8, 1.6), (10, 1.6), (11, .2)], body, 10, center=(wx, y1, 0))


def street():
    w, h = W8, H
    asphalt = mat('RoadAsphalt', '17191F', rough=.6)
    spill = mat('GateSpill', 'FFB45A', .6, alpha=.07)
    paint = mat('RoadPaint', '8E9096', rough=.6)
    stone = mat('Kerb', '5E6066', rough=.7)
    stone2 = mat('KerbB', '4E5056', rough=.7)
    slab = mat('Paving', '33353A', rough=.55)
    slab2 = mat('PavingB', '2C2E33', rough=.5)
    seam = mat('PavingSeam', '1C1E23')
    iron = mat('LampIron', '1C1F25', rough=.45)
    glow = mat('LampGlow', 'FFDA94', 3.2)
    cone = mat('LampCone', 'FFDDA0', .4, alpha=.026)
    halo = mat('LampHalo', 'FFD890', .9, alpha=.045)
    fog = [mat('FogVeil%d' % k, FOG, .08, alpha=a) for k, a in enumerate([.13, .1, .075, .05, .03, .015])]
    lowmist = mat('GroundMist', '9AA6BC', .1, alpha=.05)
    steam = mat('Steam', 'B4BECE', .06, alpha=.022)
    brick = mat('GardenBrick', '4A2E2A')
    brick2 = mat('GardenBrickB', '3E2724')
    cap = mat('WallCap', '55585C')
    rail = mat('Railing', '15171B', rough=.4)
    leaf = mat('Hedge', '1A2A20')
    leaf2 = mat('HedgeB', '22342A')
    lawn = mat('NightLawn', '1A2420')
    siding = mat('Siding', '2A303A')
    siding2 = mat('SidingShadow', '22272F')
    roofm = mat('Shingle', '1C1D24')
    trim = mat('HouseTrim', '7C7A72')
    warm = mat('WarmWindow', 'FFB45A', 1.8)
    tvblue = mat('TVWindow', '7AA8FF', 1.2)
    dark = mat('DarkWindow', '0E1118', rough=.2)
    picket = mat('Picket', '7E796C')
    picket2 = mat('PicketCap', '66625A')
    frail = mat('FenceRail', '57544C')
    gatewood = mat('GateWood', '858072')
    pole = mat('PoleWood', '2E2620')
    wire = mat('Wire', '0C0C0E')
    zinc = mat('Zinc', '5A606A', rough=.4)
    spark = mat('Spark', 'A8ECFF', 4.0)
    ad = mat('AdLight', 'C8DCFF', 1.6)
    adink = mat('AdInk', '20283A', .1)
    glass = mat('ShelterGlass', '8CA0B8', .05, alpha=.22, rough=.1)
    red = mat('SignRed', 'A82A2A')
    white = mat('SignWhite', 'D8D8D0', .15)
    ink = mat('SignInk', '1A2230')
    paper = mat('Poster', 'CFC6AE', .1)
    door_m = mat('FrontDoor', '4A2228')
    porch = mat('PorchLight', 'FFC46A', 2.6)
    g = Part('Ground', jit=.002)          # flat things (road, kerbs, sidewalks): never hidden with their wall
    for side in range(4):
        p = wall_part(side, 1901)
        n_g = mark(g)
        if side == 1:
            # ---- across the road: kerb, sidewalk, bus stop, a lamp row that runs off into the fog both ways
            kerb(g, -30, 30, 0, stone, stone2)
            paving(g, -30, 30, .25, 2.75, .15, slab, slab2, seam)
            for k, x in enumerate([-24.0, -18.6, -13.2, -7.8, -2.6, 3.4, 8.8, 14.2, 19.6, 25.0]):
                kk = max(0, int((abs(x) - 5) / 4.5) + 1) if abs(x) > 6 else 0
                street_lamp(p, (x, .45, .15), 3.7, (0, -.95), far('LampIron', '1C1F25', kk, rough=.45),
                            far('LampGlow', 'FFDA94', kk, 3.2) if x != 3.4 else mat('LampGlowFlicker', 'D8ECFF', 2.6),
                            cone if abs(x) < 10 else None, halo=halo if abs(x) < 16 else None)
            # the bus stop: shelter with a glass back, a lit ad panel at the east end, a bench, the round sign at the kerb
            bx = -.6
            p.box((bx, 1.75, .17), (2.9, 1.5, .04), slab2, j=0)
            for sx in [-1.35, 1.35]:
                for sy in [1.15, 2.35]:
                    p.bar((bx + sx, sy, .15), (bx + sx, sy, 2.4), .03, zinc, 4, j=0)
            p.box((bx, 1.75, 2.45), (2.95, 1.5, .07), zinc, rot=(-.06, 0, 0), j=0)
            p.box((bx, 1.75, 2.52), (2.9, 1.4, .03), siding2, rot=(-.06, 0, 0), j=0)
            p.box((bx, 2.35, 1.3), (2.66, .02, 1.75), glass, j=0)
            p.box((bx, 2.35, .55), (2.7, .04, .04), zinc, j=0)
            p.box((bx + 1.35, 1.75, 1.3), (.1, 1.2, 1.7), zinc, j=0)                  # ad lightbox, both faces lit
            for s in [-1, 1]:
                p.box((bx + 1.35 + s * .055, 1.75, 1.3), (.01, 1.05, 1.5), ad, j=0)
                p.disc((bx + 1.35 + s * .062, 1.75, 1.6), (s, 0, 0), .26, adink, 14)       # a black moon on the poster
                p.box((bx + 1.35 + s * .062, 1.75, .85), (.005, .8, .12), adink, j=0)
            p.box((bx - .2, 2.1, .58), (1.9, .38, .05), mat('BenchWood', '4A3A2E'), j=.003)
            for sx in [-.9, .5]:
                p.box((bx - .2 + sx, 2.1, .37), (.05, .3, .4), zinc, j=0)
            sgx = bx - 1.9
            p.bar((sgx, .5, .15), (sgx, .5, 2.75), .035, zinc, 6, j=0)
            p.disc((sgx, .46, 2.5), (0, -1, 0), .27, red, 16)
            p.disc((sgx, .45, 2.5), (0, -1, 0), .2, white, 16)
            p.box((sgx, .44, 2.5), (.22, .01, .13), ink, j=0)
            p.box((sgx, .46, 1.7), (.34, .06, .48), white, j=0)                       # timetable
            for k in range(5):
                p.box((sgx, .43, 1.85 - k * .07), (.26, .005, .025), ink, j=0)
            p.box((sgx + .02, .44, 1.05), (.22, .01, .3), paper, rot=(0, .12, 0), j=0)  # a lost-cat notice
            # litter bin and a mailbox
            p.lathe([(.15, .2), (.85, .22), (.9, .2)], zinc, 10, center=(bx + 1.9, 1.0, 0))
            p.lathe([(.15, .22), (.25, .25), (1.15, .25), (1.32, .2), (1.38, .0)], mat('MailRed', '8E1E22'), 12, center=(-3.8, 1.2, 0))
            p.box((-3.8, .96, 1.0), (.24, .04, .04), ink, j=0)
            # utility pole with a transformer: wires sag off to both sides; one insulator spits blue sparks
            ux = 4.8
            p.bar((ux, 2.6, .15), (ux + .05, 2.6, 8.0), .12, pole, 7, j=0)
            p.box((ux + .05, 2.6, 7.5), (2.2, .14, .14), pole, j=0)
            for sx in [-.9, -.3, .3, .9]:
                p.lathe([(7.57, .05), (7.75, .045)], mat('Insulator', '8AA0A8', rough=.3), 6, center=(ux + .05 + sx, 2.6, 0))
            p.lathe([(5.4, .32), (6.5, .32), (6.6, .25)], zinc, 10, center=(ux + .45, 2.75, 0))
            p.box((ux + .2, 2.7, 5.95), (.3, .2, .5), zinc, j=0)
            for k in range(6):
                p.ico((ux + .3 + random.uniform(-.25, .25), 2.45 + random.uniform(-.1, .1), 6.7 + random.uniform(-.1, .2)), .035, spark, 1, j=0)
            for sx in [-.9, -.3, .3, .9]:
                for x1 in [-30, 30]:
                    a = V(ux + .05 + sx, 2.6, 7.78)
                    b = V(x1, 2.6 + sx * .2, 7.6)
                    pts = [a.lerp(b, t) + V(0, 0, -.9 * sin(pi * t)) for t in [i / 8 for i in range(9)]]
                    p.loft(pts, [.012] * 9, wire, 3, j=0)
            p.box((ux + .05, 2.47, 2.1), (.3, .02, .3), mat('DangerSign', 'C8A82A', .2), rot=(0, pi / 4, 0), j=0)
            # garden walls with railings and hedges, then the houses across the road (lit windows here and there)
            rng = random.Random(1907)
            for a, b in [(-30, -6.5), (-5.3, -1.2), (.2, 3.6), (6.0, 30)]:
                p.box(((a + b) / 2, 3.0, .3), (b - a, .3, .6), brick if a < 0 else brick2, j=0)
                p.box(((a + b) / 2, 3.0, .63), (b - a + .04, .36, .06), cap, j=0)
                x = a + .1
                while x < b:
                    p.bar((x, 3.0, .66), (x, 3.0, 1.35), .012, rail, 4, j=0)
                    p.cone((x, 3.0, 1.35), (x, 3.0, 1.45), .03, rail, 4, j=0)
                    x += .14
                p.box(((a + b) / 2, 3.0, 1.25), (b - a, .02, .03), rail, j=0)
                for k in range(int((b - a) * 1.6)):
                    r = random.uniform(.35, .55)
                    p.ico((random.uniform(a + .2, b - .2), 3.5 + random.uniform(0, .3), random.uniform(.6, 1.4)), (r, r * .8, r),
                          leaf if k % 3 else leaf2, 1, j=.03)
            for i, (x, wd) in enumerate([(-12.5, 7.0), (-4.6, 6.0), (2.2, 5.6), (9.5, 6.5), (16.5, 6.2), (-19.0, 5.6)]):
                facade(p, x, 6.5 + rng.uniform(-.4, .6), wd, 5.2, siding, siding2, roofm, trim, warm if i % 3 else tvblue, dark, rng, door_m)
            veil(p, -30, 30, 5.6, 7.0, fog)
            veil(p, -34, 34, 11.0, 12.0, fog)
            skyline(p, w, side, far('FarTown', '1A1F2C', 0), far('FarWindow', 'FFA040', 3, .9), mat('ClockGlow', 'E8D8A0', .8), rng)
            veil(p, -40, 40, 17.0, 18.0, fog)
            mist(p, -30, 30, .3, 2.7, [.35], lowmist)
        elif side in (0, 2):
            # ---- the road runs on into the fog: asphalt, kerbs, south sidewalk, lamps, a parked car, a manhole steaming
            # authored as the West wall (wall-local +x is north); the East wall is the same frame mirrored in x
            sgn = 1
            n_side = mark(p)
            rng = random.Random(1911 + side)
            g.box((0, 18, -.05), (2 * w, 36, .1), asphalt, j=0)
            for k in range(10):
                y = 1.2 + k * 3.2
                g.box((0, y, .004), (.12, 1.4, .01), far('RoadPaint', '8E9096', int(y / 5)), j=0)
            # south kerb and sidewalk (wall-local x on the south side is -sgn * ...)
            n0 = mark(g)
            kerb(g, 0, 36, 0, stone, stone2)
            paving(g, 0, 36, .25, 2.6, .15, slab, slab2, seam, near=12)
            turn(g, n0, Matrix.Rotation(pi / 2 * sgn, 3, 'Z'), (0, 0, 0))
            for v in since(g, n0):
                v.co += V(-sgn * w, 0, 0)
            # gardens along the south sidewalk: fences, hedges and the neighbours' houses
            n0 = mark(p)
            pickets(p, 0, 22, 2.65, picket, picket2, frail, .95, .15, skip=[(7.0, 8.1), (15.5, 16.4)])
            for k in range(26):
                x = random.uniform(0, 22)
                r = random.uniform(.35, .55)
                p.ico((x, 3.1 + random.uniform(0, .3), random.uniform(.4, 1.1)), (r, r * .8, r), leaf if k % 3 else leaf2, 1, j=.03)
            for i, (x, wd) in enumerate([(4.0, 6.0), (11.5, 6.4), (19.0, 6.0)]):
                facade(p, x, 6.0, wd, 5.0, siding, siding2, roofm, trim, warm if i != 1 else tvblue, dark, rng, door_m, k=int(x / 8))
            turn(p, n0, Matrix.Rotation(pi / 2 * sgn, 3, 'Z'), (0, 0, 0))
            for v in since(p, n0):
                v.co += V(-sgn * w, 0, 0)
            # lamps on the south sidewalk, alternating with the north row (North wall), fading into the fog
            for k, y in enumerate([2.6, 8.0, 13.4, 18.8, 24.2, 29.6]):
                street_lamp(p, (-sgn * (w + .45), y, .15), 3.7, (sgn * .95, 0), far('LampIron', '1C1F25', k, rough=.45),
                            far('LampGlow', 'FFDA94', k, 3.2), cone if k < 2 else None, halo=halo if k < 3 else None)
            if side == 0:
                manhole(g, sgn * 1.2, 2.4, mat('ManholeIron', '2A2C30', rough=.4), mat('ManholeRim', '3A3C40', rough=.5), steam,
                        mat('UnderGlow', 'FF9A4A', 1.2), 8, lift=.03, tilt=.06)
                car(p, (-sgn * (w - 1.05), 7.2, 0), pi / 2, mat('CarBody', '3A4A5A', rough=.3), mat('CarGlass', '0E141C', rough=.08),
                    mat('Chrome', '8A9098', rough=.25), mat('Tyre', '121214'), mat('Headlamp', 'C8C8B8', .2), mat('Taillamp', '6A1A1A', .3))
            else:
                car(p, (-sgn * (w - 1.05), 3.4, 0), -pi / 2, mat('CarBodyB', '5A2A2A', rough=.3), mat('CarGlass', '0E141C', rough=.08),
                    mat('Chrome', '8A9098', rough=.25), mat('Tyre', '121214'), mat('Headlamp', 'C8C8B8', .2), mat('Taillamp', '6A1A1A', .3))
                car(p, (-sgn * (w - 1.05), 9.6, 0), -pi / 2, far('CarBody', '3A4A5A', 1, rough=.3), mat('CarGlass', '0E141C', rough=.08),
                    mat('Chrome', '8A9098', rough=.25), mat('Tyre', '121214'), mat('Headlamp', 'C8C8B8', .2), mat('Taillamp', '6A1A1A', .3))
                manhole(g, sgn * 1.8, 1.6, mat('ManholeIron', '2A2C30', rough=.4), mat('ManholeRim', '3A3C40', rough=.5), steam, None, 6)
                for q, r in [(V(-.5, 1.2, .2), 1.3), (V(2.6, 2.4, .2), 1.1), (V(-3.0, 3.0, .2), 1.5)]:   # low fog by the board
                    for f in [1.0, .7, .45]:
                        g.ico(q, (r * f, r * 1.4 * f, r * .3 * f), steam, 2, j=0)
            # far off: a pair of headlights coming (the cars come out of the fog), the town
            p.disc((sgn * 2.0 + .45, 31, .6), (0, -1, 0), .16, mat('FarHeadlight', 'FFF2C8', 2.2), 10)
            p.disc((sgn * 2.0 - .45, 31, .6), (0, -1, 0), .16, mat('FarHeadlight', 'FFF2C8', 2.2), 10)
            p.disc((sgn * 2.0, 30.9, .6), (0, -1, 0), (1.6, .6), mat('HeadlightHaze', 'FFF0C8', .6, alpha=.12), 16)
            skyline(p, w, side, far('FarTown', '1A1F2C', 0), far('FarWindow', 'FFA040', 3, .9), mat('ClockGlow', 'E8D8A0', .8), rng,
                    10, 30, 40, 26)
            for k, y in enumerate([3.2, 6.0, 9.5, 13.5, 18.0, 23.5, 29.0]):
                veil(p, -30, 30, y, 6.0 + k, fog)
            mist(g, -w - 2.6, w, 0, 30, [.25, .7], lowmist)
            for k in range(10):                                     # fog rolling low over the road
                r = random.uniform(.9, 1.7)
                q = V(random.uniform(-4, 4), random.uniform(1.5, 14), .2)
                for f in [1.0, .7, .45]:
                    p.ico(q, (r * f, r * 1.5 * f, r * .3 * f), steam, 2, j=0)
            if side == 2:
                for v in since(p, n_side) + since(g, n_g):
                    v.co.x = -v.co.x
        else:
            # ---- behind the deploy row: the child's own front garden, the gate left open, the porch and the lit window
            kerb(g, -w, w, 0, stone, stone2)
            paving(g, -w, w, .25, 2.6, .15, slab, slab2, seam)
            g.box((0, 6.0, .05), (2 * w, 7.0, .1), lawn, j=0)
            gx, gw = .4, 1.0
            pickets(p, -w, w, 2.65, picket, picket2, frail, 1.0, .15, skip=[(gx - gw / 2 - .02, gx + gw / 2 + .02)])
            for s in [-1, 1]:                                                          # gate posts with ball caps
                p.box((gx + s * (gw / 2 + .06), 2.65, .65), (.12, .12, 1.3), gatewood, j=.003)
                p.ico((gx + s * (gw / 2 + .06), 2.65, 1.38), .08, gatewood, 1, j=0)
            n0 = mark(p)                                                               # the gate leaf, swung open into the garden
            x1 = gx + gw / 2 - .03                                                     # hinged on the right-hand post
            for i in range(6):
                t = (i + .5) / 6
                x = x1 - gw + .06 + t * (gw - .1)
                hh = .9 + .22 * sin(pi * t)                                            # arched top
                p.box((x, 2.65, hh / 2 + .06), (.1, .035, hh), gatewood, j=.002)
                p.cone((x, 2.65, hh + .06), (x, 2.65, hh + .14), .07, picket2, 4, j=0)
            for z in [.28, .82]:
                p.box((x1 - gw / 2 + .02, 2.69, z), (gw - .06, .035, .07), frail, j=0)
            p.bar((x1 - .05, 2.7, .28), (x1 - gw + .12, 2.7, .82), .02, frail, 4, j=0)
            p.torus((x1 - gw + .12, 2.6, .72), .05, .01, zinc, 'Y', 8, 3)              # latch ring
            turn(p, n0, Matrix.Rotation(-1.25, 3, 'Z'), (x1, 2.65, 0))
            # a wooden arch over the gate with ivy on it, the house number hanging under the crown
            for sx in [-1, 1]:
                p.box((gx + sx * .78, 2.72, 1.1), (.1, .1, 2.2), gatewood, j=.003)
            arch = [V(gx + .78 * cos(a), 2.72, 2.15 + .42 * sin(a)) for a in [k * pi / 10 for k in range(11)]]
            p.loft(arch, [(.05, .06)] * 11, gatewood, 5, j=0)
            p.loft([q + V(0, .0, -.12) for q in arch], [(.03, .05)] * 11, gatewood, 4, j=0)
            for k in range(22):
                a = random.uniform(0, pi)
                q = V(gx + .8 * cos(a), 2.72 + random.uniform(-.08, .08), 2.15 + .44 * sin(a)) if k % 3 else \
                    V(gx + random.choice([-.8, .8]), 2.72, random.uniform(.3, 2.1))
                p.ico(q, random.uniform(.09, .16), leaf if k % 2 else leaf2, 1, j=.02)
            p.bar((gx, 2.72, 2.5), (gx, 2.72, 2.32), .006, zinc, 3, j=0)
            p.box((gx, 2.7, 2.22), (.32, .03, .2), mat('NumberPlate', '2A3448'), j=0)
            p.box((gx, 2.68, 2.22), (.1, .01, .13), mat('NumberGold', 'C8A050', .3), j=0)
            for a, b in [(-w, gx - gw / 2 - 1.0), (gx + gw / 2 + .6, w)]:              # hedges either side, cut back at the gate
                for k in range(16):
                    x = random.uniform(a, b)
                    r = random.uniform(.35, .55)
                    p.ico((x, 3.05 + random.uniform(0, .3), random.uniform(.4, 1.1)), (r, r * .8, r), leaf if k % 3 else leaf2, 1, j=.03)
            quad(g, (gx - .5, 2.62, .165), (gx + .5, 2.62, .165), (gx + 1.6, .3, .165), (gx - 1.5, .3, .165), spill)  # light through the gate
            quad(g, (gx - .9, .25, .012), (gx + 1.0, .25, .012), (gx + 1.5, -.9, .012), (gx - 1.4, -.9, .012), spill)
            for k in range(7):                                                         # stepping stones up to the porch
                g.box((gx + .12 * sin(k * 1.4), 3.0 + k * .62, .11), (.6, .44, .04), slab, rot=(0, 0, .1 * sin(k * 2.1)), j=.004)
            # the house: two storeys, the front door with its porch light, the lit window downstairs, the child's
            # dark window upstairs with the curtain blowing out
            hy = 7.6
            hs, hs2 = mat('HomeSiding', '1E232C'), mat('HomeSidingB', '191D25')
            p.box((0, hy + 3, 3.0), (2 * w + 1.2, 6.0, 6.0), hs2, j=0)
            for r in range(17):
                p.box((0, hy - .01 * (r % 2), .17 + r * .35), (2 * w + 1.22, .04, .33), hs if r % 2 else hs2, j=0)
            p.rings([[V(-w - .9, hy - .4, 5.9), V(0, hy - .4, 8.6), V(w + .9, hy - .4, 5.9)],
                     [V(-w - .9, hy + 6.2, 5.9), V(0, hy + 6.2, 8.6), V(w + .9, hy + 6.2, 5.9)]], roofm, closed=True, cap0=True, cap1=True, j=0)
            p.box((gx, hy - .04, 1.15), (1.15, .06, 2.3), trim, j=0)
            p.box((gx, hy - .07, 1.1), (.95, .05, 2.18), door_m, j=0)
            p.box((gx, hy - .1, 1.7), (.45, .03, .55), warm, j=0)                     # the door's lit glass
            p.ico((gx + .36, hy - .12, 1.05), .045, zinc, 1, j=0)
            for k in range(3):
                p.box((gx, hy - .3 - k * .3, .18 - k * .06), (1.6, .3, .1), stone, j=.003)
            p.box((gx, hy - .7, 2.62), (2.0, 1.3, .08), roofm, rot=(.12, 0, 0), j=0)    # porch roof on two posts
            for s in [-1, 1]:
                p.bar((gx + s * .9, hy - 1.25, .2), (gx + s * .9, hy - 1.25, 2.56), .05, trim, 6, j=0)
            p.ico((gx - .75, hy - .14, 2.15), .09, porch, 2)
            p.lathe([(2.0, .06), (2.12, .13), (2.24, .11), (2.3, .0)], zinc, 8, center=(gx - .75, hy - .14, 0))
            for wx, zc, lit in [(-2.3, 1.45, warm), (2.9, 1.45, dark), (-2.3, 4.25, dark), (2.5, 4.25, warm)]:
                p.box((wx, hy - .04, zc), (1.4, .06, 1.35), trim, j=0)
                p.box((wx, hy - .07, zc), (1.22, .04, 1.17), lit, j=0)
                p.box((wx, hy - .1, zc), (.05, .03, 1.17), trim, j=0)
                p.box((wx, hy - .1, zc + .1), (1.22, .03, .05), trim, j=0)
                p.box((wx, hy - .1, zc - .68), (1.5, .14, .07), trim, j=0)
            p.box((-2.6, hy - .12, 1.4), (.36, .02, .9), mat('Curtain', '6A3A3A'), j=0)
            p.ico((-2.0, hy - .14, 1.38), (.13, .02, .2), siding2, 1, j=0)             # someone waiting up at the window
            n0 = mark(p)                                                               # the child's window, open, curtain out
            p.box((-2.3, hy - .25, 4.3), (.5, .02, 1.0), mat('CurtainWhite', 'B8B4C8', .15), rot=(.5, 0, .2), j=.01)
            p.box((-2.3, hy - .08, 4.25), (1.22, .04, 1.17), mat('NightLightWin', '8A7AC8', .7), j=0)
            p.bar((4.6, hy - .1, 0), (4.6, hy - .1, 5.9), .05, zinc, 6, j=0)              # drainpipe
            # the lamp by the gate, the family mailbox on its post
            street_lamp(p, (-1.6, .45, .15), 3.7, (0, -.95), iron, glow, cone, halo=halo)
            p.bar((gx + gw / 2 + .45, 2.45, .15), (gx + gw / 2 + .45, 2.45, 1.0), .04, gatewood, 4, j=0)
            p.box((gx + gw / 2 + .45, 2.45, 1.12), (.22, .44, .24), mat('MailBlue', '2A3A5A', rough=.4), j=0)
            p.box((gx + gw / 2 + .58, 2.4, 1.25), (.02, .04, .2), red, rot=(0, -.4, 0), j=0)  # the flag is up
            for k in range(12):
                x = random.uniform(-w, w)
                if abs(x - gx) < .8:
                    continue
                for b in range(3):
                    a = random.uniform(-.5, .5)
                    p.cone((x + b * .03, random.uniform(3.4, 6.8), .1), (x + b * .03 + a * .15, random.uniform(3.4, 6.8), .4), .025, mat('LongGrass', '2A3A2A'), 3, j=0)
            mist(p, -w, w, .3, 7.0, [.3, .75], lowmist)
            veil(p, -w - 1, w + 1, 4.6, 6.0, fog)
            for k in range(9):                                                         # fog drifting along the fence
                q = V(random.uniform(-w, w), random.uniform(1.6, 4.2), random.uniform(.15, .45))
                r = random.uniform(.9, 1.6)
                for f in [1.0, .7, .45]:
                    p.ico(q, (r * 1.6 * f, r * f, r * .35 * f), steam, 2, j=0)
        place_wall(p, side)
        rot = Matrix.Rotation([pi / 2, 0, -pi / 2, pi][side], 3, 'Z')
        for v in since(g, n_g):
            v.co = rot @ (v.co + V(0, w, 0))


def str_lamp(p):
    iron = mat('LampIron', '1C1F25', rough=.45)
    glow = mat('LampGlow', 'FFDA94', 3.2)
    cone = mat('LampCone', 'FFDDA0', .4, alpha=.04)
    conc = mat('Kerb', '5E6066', rough=.7)
    paper = mat('Poster', 'CFC6AE', .1)
    ink = mat('SignInk', '1A2230')
    p.box((0, .05, .05), (.46, .46, .1), conc, j=.004)
    street_lamp(p, (0, .08, .1), 1.9, (0, -.4), iron, glow, cone, s=.85)
    p.box((0, -.0, .95), (.2, .01, .26), paper, rot=(0, .06, 0), j=0)                    # a lost-cat notice on the post
    p.disc((0, -.008, 1.0), (0, -1, 0), .05, ink, 8)
    for k in range(3):
        p.box((0, -.008, .9 - k * .035), (.13, .003, .012), ink, j=0)
    p.ico((.25, -.25, .005), (.3, .22, .004), mat('RoadPuddle', '1E242E', .04, rough=.12), 1, j=0)


def str_stop(p):
    zinc = mat('Zinc', '5A606A', rough=.4)
    red = mat('SignRed', 'A82A2A')
    white = mat('SignWhite', 'D8D8D0', .15)
    ink = mat('SignInk', '1A2230')
    conc = mat('Kerb', '5E6066', rough=.7)
    wood = mat('BenchWood', '4A3A2E')
    p.box((0, 0, .04), (.8, .5, .08), conc, j=.004)
    p.bar((-.22, .05, .08), (-.22, .05, 2.05), .03, zinc, 6, j=0)
    p.disc((-.22, .02, 1.85), (0, -1, 0), .26, red, 18)
    p.disc((-.22, .01, 1.85), (0, -1, 0), .19, white, 18)
    p.box((-.22, .0, 1.86), (.2, .01, .1), ink, j=0)                                     # the bus glyph
    for s in [-1, 1]:
        p.disc((-.22 + s * .06, -.002, 1.8), (0, -1, 0), .025, ink, 6)
    p.box((-.22, .015, 1.25), (.3, .05, .42), white, j=0)                               # timetable
    for k in range(5):
        p.box((-.22, -.012, 1.38 - k * .065), (.22, .004, .022), ink, j=0)
    p.lathe([(.08, .14), (.62, .16), (.66, .14)], zinc, 10, center=(.2, .1, 0))           # bin on the post
    p.lathe([(.6, .13), (.64, .0)], mat('BinDark', '121418'), 10, center=(.2, .1, 0))
    p.box((.2, -.06, .36), (.1, .02, .06), ink, j=0)
    p.box((.15, -.12, .66), (.07, .1, .06), mat('PaperCup', 'C8C0B0'), rot=(.3, 0, .4), j=0)  # cup left on the rim
    p.box((0, .28, .44), (.7, .22, .04), wood, j=.003)                                  # a narrow waiting perch
    for sx in [-.3, .3]:
        p.box((sx, .28, .25), (.04, .18, .36), zinc, j=0)


def str_manhole(p):
    iron = mat('ManholeIron', '2A2C30', rough=.4)
    rim = mat('ManholeRim', '3A3C40', rough=.5)
    steam = mat('Steam', 'B4BECE', .06, alpha=.025)
    under = mat('UnderGlow', 'FF9A4A', 1.4)
    red = mat('SignRed', 'A82A2A')
    white = mat('SignWhite', 'D8D8D0', .15)
    amber = mat('HazardLamp', 'FFB03A', 3.0)
    manhole(p, -.05, .05, iron, rim, steam, under, 7, lift=.04, tilt=.1)
    # a striped work barrier leaning beside it, its little amber lamp on
    n0 = mark(p)
    for s in [-1, 1]:
        p.bar((s * .36, -.08, 0), (s * .33, 0, .78), .022, white, 4, j=0)
        p.bar((s * .36, .08, 0), (s * .33, 0, .78), .022, white, 4, j=0)
    for k in range(5):
        p.box((-.28 + k * .14, -.012, .62), (.14, .02, .13), red if k % 2 else white, rot=(0, .5, 0), j=0)
    p.box((0, 0, .79), (.74, .04, .04), white, j=0)
    p.lathe([(.8, .045), (.88, .045), (.9, .0)], amber, 8, center=(.3, 0, 0))
    turn(p, n0, Matrix.Rotation(.25, 3, 'Z'), (0, 0, 0))
    for v in since(p, n0):
        v.co += V(.0, -.36, 0)


def str_mailbox(p):
    red = mat('MailRed', '8E1E22', rough=.45)
    red2 = mat('MailRedB', '6E1618', rough=.5)
    ink = mat('SignInk', '1A2230')
    gold = mat('MailGold', 'B08A40', rough=.35)
    paper = mat('Envelope', 'D8D0BC', .08)
    conc = mat('Kerb', '5E6066', rough=.7)
    p.lathe([(0, .26), (.08, .26), (.1, .22)], conc, 12)
    p.lathe([(.1, .22), (.2, .24), (.24, .21), (1.0, .21), (1.04, .25), (1.12, .26), (1.18, .22), (1.28, .14), (1.33, .0)], red, 14)
    p.lathe([(1.12, .262), (1.15, .262)], red2, 14)
    p.box((0, -.205, .95), (.24, .02, .045), ink, j=0)                                  # the slot
    p.box((0, -.215, .99), (.28, .02, .02), red2, j=0)
    p.box((0, -.21, .7), (.18, .01, .12), gold, j=0)                                   # plate
    p.box((0, -.205, .45), (.14, .02, .14), red2, j=0)                                 # door
    p.box((.02, -.23, .985), (.16, .05, .012), paper, rot=(.25, 0, .1), j=0)           # a letter stuck in the slot
    for k, (x, y, a) in enumerate([(.28, -.25, .4), (.33, -.1, 1.3), (-.3, -.22, 2.2)]):
        p.box((x, y, .004 + k * .004), (.16, .1, .006), paper, rot=(0, 0, a), j=0)     # letters blown off on the wet ground
    p.disc((-.05, -.28, .002), (0, 0, 1), (.32, .18), mat('RoadPuddle', '1E242E', .04, rough=.12), 12)


def traffic_cone(p, c, s, orange, white, base, tip=None):
    c = V(*c)
    n0 = mark(p)
    p.box((0, 0, .02 * s), (.34 * s, .34 * s, .04 * s), base, j=0)
    p.lathe([(.04 * s, .13 * s), (.62 * s, .03 * s), (.66 * s, .0)], orange, 10)
    p.lathe([(.22 * s, .1 * s), (.3 * s, .088 * s)], white, 10)
    p.lathe([(.4 * s, .07 * s), (.47 * s, .058 * s)], white, 10)
    if tip:
        turn(p, n0, tip, (0, 0, 0))
    for v in since(p, n0):
        v.co += c


def str_cones(p):
    orange = mat('ConeOrange', 'D2561E', .15, rough=.5)
    white = mat('ConeBand', 'E8E8E0', .35, rough=.3)
    base = mat('ConeBase', '1A1A1C')
    traffic_cone(p, (-.2, .15, 0), 1.0, orange, white, base)
    traffic_cone(p, (.22, .2, 0), .85, orange, white, base)
    traffic_cone(p, (.08, -.25, .15), .9, orange, white, base, Matrix.Rotation(1.5, 3, 'X') @ Matrix.Rotation(.0, 3, 'Z'))  # knocked over
    p.bar((-.2, .15, .55), (.22, .2, .47), .02, white, 4, j=0)                          # a striped pole across two of them
    for k in range(3):
        t = (k + .5) / 3
        q = V(-.2, .15, .55).lerp(V(.22, .2, .47), t)
        p.lathe([(q.z - .025, .024), (q.z + .025, .024)], mat('SignRed', 'A82A2A'), 6, center=(q.x, q.y, 0))
    p.disc((.0, .0, .002), (0, 0, 1), (.42, .3), mat('RoadPuddle', '1E242E', .04, rough=.12), 12)


def str_bike(p):
    frame_m = mat('BikeRed', 'A02A2E', rough=.35)
    chrome = mat('Chrome', '8A9098', rough=.25)
    tyre = mat('Tyre', '121214')
    seat = mat('BikeSeat', '1E1A1A')
    basket = mat('Wicker', '8A6A42')
    iron = mat('LampIron', '1C1F25', rough=.45)
    streamer = mat('Streamer', '5AA8D8', .2)
    # a short iron bollard the bike leans on
    p.lathe([(0, .09), (.7, .07), (.75, .08), (.82, .0)], iron, 8, center=(.3, .28, 0))
    n0 = mark(p)
    r = .22
    rear, front = V(-.32, 0, r), V(.32, 0, r)
    for c in [rear, front]:
        p.torus(c, r, .03, tyre, 'Y', 16, 4)
        p.torus(c, r - .035, .008, chrome, 'Y', 14, 3)
        for k in range(8):
            a = k * tau / 8
            p.bar(c, c + V(cos(a) * (r - .04), 0, sin(a) * (r - .04)), .004, chrome, 3, j=0)
    crank = V(-.04, 0, .2)
    seat_t = V(-.14, 0, .56)
    head = V(.2, 0, .58)
    for a, b in [(rear, crank), (crank, seat_t), (seat_t, head), (crank, head), (rear, seat_t + V(.02, 0, -.06)), (front, head)]:
        p.bar(a, b, .018, frame_m, 5, j=0)
    p.bar(seat_t, seat_t + V(-.02, 0, .1), .012, chrome, 4, j=0)
    p.ico(seat_t + V(-.03, 0, .12), (.09, .045, .03), seat, 1, j=0)
    p.bar(head, head + V(-.03, 0, .16), .014, chrome, 4, j=0)
    hb = head + V(-.05, 0, .17)
    p.bar(hb + V(0, -.2, 0), hb + V(0, .2, 0), .012, chrome, 4, j=0)
    for s in [-1, 1]:
        p.bar(hb + V(0, s * .2, 0), hb + V(0, s * .26, 0), .02, seat, 4, j=0)
        p.loft([hb + V(0, s * .26, 0), hb + V(-.06, s * .28, -.1), hb + V(-.1, s * .3, -.18)], [.006, .005, .002], streamer, 3, j=0)
    p.lathe([(hb.z - .24, .09), (hb.z - .06, .12)], basket, 8, center=(hb.x + .16, 0, 0), cap1=False)
    p.bar(hb + V(.02, 0, -.02), hb + V(.1, 0, -.1), .008, chrome, 3, j=0)                 # basket bracket
    p.ico(hb + V(.01, .12, .02), .025, chrome, 1, j=0)                                  # bell
    p.torus(crank, .06, .012, chrome, 'Y', 10, 3)
    p.bar(crank + V(0, -.05, 0), crank + V(.05, -.07, -.1), .01, seat, 3, j=0)
    turn(p, n0, Matrix.Rotation(-.22, 3, 'X'), (0, 0, 0))                                # leaning onto the bollard
    turn(p, n0, Matrix.Rotation(.6, 3, 'Z'), (0, 0, 0))
    for v in since(p, n0):
        v.co += V(-.02, .02, 0)
    p.box((-.32, -.3, .003), (.22, .16, .006), mat('Leaf', '6A4A2A'), rot=(0, 0, .6), j=0)


STREET_PROPS = {'str_lamp': str_lamp, 'str_stop': str_stop, 'str_manhole': str_manhole, 'str_mailbox': str_mailbox,
                'str_cones': str_cones, 'str_bike': str_bike}


KITCHEN_PROPS = {'kit_stove': kit_stove, 'kit_fridge': kit_fridge, 'kit_table': kit_table, 'kit_counter': kit_counter,
                 'kit_sacks': kit_sacks, 'kit_pots': kit_pots}

ROOMS = {'kitchen': kitchen, 'attic': attic, 'basement': basement, 'master': master, 'backyard': backyard,
         'garden': garden, 'treehouse': treehouse, 'roof': roof, 'street': street, 'living': living}
PROPS = {}
PROPS.update(KITCHEN_PROPS)
PROPS.update(ATTIC_PROPS)
PROPS.update(BASEMENT_PROPS)
PROPS.update(MASTER_PROPS)
PROPS.update(BACKYARD_PROPS)
PROPS.update(TREEHOUSE_PROPS)
PROPS.update(ROOF_PROPS)
PROPS.update(LIVING_PROPS)
PROPS.update(STREET_PROPS)
