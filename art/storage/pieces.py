"""Storage piece kit (furniture batch 2, task 4): two-door wardrobe, open wall shelf, three-tier plant stand.

Run: bash scripts/blender.sh --background --python art/storage/pieces.py -- art/out
Family "storage" (art/common/kit.py writes the FBX files and items.json). Modern, farmhouse and boho looks:
white, white oak, matte black, sage, walnut. Fronts at -z; the wall shelf has its back at +z (wall side) with
the origin at the bottom centre. Slots: wardrobe case in wood, shaker doors in paint (so two-tone looks work),
pulls and shelf brackets in metal, shelf boards and plant stand in wood, pots in paint, soil in knob (dark
brown) and foliage in the local slot "leaf" (not in the kit defaults, added here).
Plant rule: every stem starts inside the soil and every leaf base sits on a stem tip or in the soil.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

KIT.HEX.update({"leaf": "#3F7A3A", "knob": "#3A2A1E"})
KIT.SURF.update({"leaf": (0.0, 0.8)})

F = KIT.Family("storage")

# wardrobe ---------------------------------------------------------------------------------------
# 1.0 x 2.0 x 0.6. Case back at z +0.30, doors in front of the case, pulls stand out to z -0.30.
WW, WH = 1.0, 2.0
PLINTH = 0.08
TOP_T = 0.04
Z_BACK, Z_CASE_FRONT, Z_DOOR = 0.30, -0.26, -0.28


def wardrobe_case(bm):
    box(bm, 0, PLINTH / 2, 0.01, WW - 0.04, PLINTH, 0.54, bevel=0.002)
    body_h = WH - PLINTH - TOP_T
    box(bm, 0, PLINTH + body_h / 2, (Z_BACK + Z_CASE_FRONT) / 2, WW, body_h, Z_BACK - Z_CASE_FRONT, bevel=0.002)
    box(bm, 0, WH - TOP_T / 2, (Z_BACK + Z_DOOR) / 2, WW, TOP_T, Z_BACK - Z_DOOR, bevel=0.004, seg=2)
    # centre seam groove between the doors shows as a dark strip
    return


DOOR_Y0, DOOR_Y1 = PLINTH + 0.01, WH - TOP_T + 0.0 - 0.005
DOOR_W = 0.493
STILE = 0.065


def door(bm, sd):
    x0 = sd * 0.004
    cx = x0 + sd * DOOR_W / 2
    h = DOOR_Y1 - DOOR_Y0
    zc = Z_DOOR + 0.01
    for sx in (-1, 1):
        box(bm, cx + sx * (DOOR_W / 2 - STILE / 2), DOOR_Y0 + h / 2, zc, STILE, h, 0.02, bevel=0.0025)
    iw = DOOR_W - 2 * STILE
    mid = DOOR_Y0 + h * 0.52
    for y, t in ((DOOR_Y0 + STILE / 2, STILE), (DOOR_Y1 - STILE / 2, STILE), (mid, 0.05)):
        box(bm, cx, y, zc, iw + 0.004, t, 0.02, bevel=0.0025)
    pz = Z_DOOR + 0.0125  # panels recessed 7 mm from the door face
    for ya, yb in ((DOOR_Y0 + STILE - 0.002, mid - 0.025 + 0.002), (mid + 0.025 - 0.002, DOOR_Y1 - STILE + 0.002)):
        box(bm, cx, (ya + yb) / 2, pz + 0.0025 + 0.002, iw, yb - ya, 0.011, bevel=0.0012)


def wardrobe_doors(bm):
    door(bm, -1)
    door(bm, 1)


def wardrobe_pulls(bm):
    for sd in (-1, 1):
        x = sd * 0.05
        for y in (0.93, 1.13):
            box(bm, x, y, Z_DOOR - 0.0065, 0.012, 0.012, 0.013, bevel=0.0005)
        box(bm, x, 1.03, Z_DOOR - 0.013, 0.014, 0.26, 0.014, bevel=0.003)


F.piece("sto_wardrobe_case", "wood", wardrobe_case)
F.piece("sto_wardrobe_doors", "paint", wardrobe_doors)
F.piece("sto_wardrobe_pulls", "metal", wardrobe_pulls)

# wall shelf ---------------------------------------------------------------------------------
# two 0.9 x 0.22 boards; wall at z +0.11, origin bottom centre of the footprint (boards run z -0.11..0.11)
SW, SD, ST = 0.90, 0.22, 0.03
SHELF_Y = (0.18, 0.55)  # underside of each board
BR_H = 0.18
BR_X = 0.30


def shelf_boards(bm):
    for y in SHELF_Y:
        box(bm, 0, y + ST / 2, 0, SW, ST, SD, bevel=0.003, seg=2)


def shelf_brackets(bm):
    zw = SD / 2  # wall plane
    for y in SHELF_Y:
        for sx in (-1, 1):
            x = sx * BR_X
            box(bm, x, y - BR_H / 2, zw - 0.0035, 0.02, BR_H, 0.007, bevel=0.001)       # wall plate
            box(bm, x, y - 0.0035, zw - 0.09, 0.02, 0.007, 0.18, bevel=0.001)          # arm under the board
            w = 0.007
            hull(bm, [(x + a, yy, zz) for a in (-w / 2, w / 2) for yy, zz in
                      ((y - 0.01, zw - 0.007), (y - BR_H + 0.01, zw - 0.007), (y - 0.007, zw - 0.16))])


F.piece("sto_shelf_boards", "wood", shelf_boards)
F.piece("sto_shelf_brackets", "metal", shelf_brackets)

# plant stand -----------------------------------------------------------------------------------
# stepped: tier tops at y 0.22, 0.42, 0.62, the low tier at the front (-z). Pots sit centred on each board.
TIERS = [(-0.18, 0.22), (0.0, 0.42), (0.18, 0.62)]  # (z centre, top y)
TB_W, TB_D, TB_T = 0.60, 0.17, 0.022
POT_H = 0.11


def stand(bm):
    for z, top in TIERS:
        box(bm, 0, top - TB_T / 2, z, TB_W, TB_T, TB_D, bevel=0.003)
        for sx in (-1, 1):
            post(bm, sx * 0.27, z, 0.03, sx * 0.27, z, 0.03, 0.0, top - TB_T)
    # slanted side rails under the boards tie the legs together
    for sx in (-1, 1):
        hull(bm, [(sx * 0.27 + a, y, z) for a in (-0.007, 0.007)
                  for y, z in ((0.16, -0.18), (0.10, -0.18), (0.56, 0.18), (0.50, 0.18))])


F.piece("sto_stand_wood", "wood", stand)


def pot_profile(r_top, r_bot, h):
    return [(0, 0), (r_bot, 0), (r_bot + 0.004, 0.006), (r_top - 0.004, h - 0.012), (r_top + 0.006, h - 0.008),
            (r_top + 0.006, h), (r_top - 0.008, h), (r_top - 0.008, h - 0.014), (0, h - 0.014)]


def lathe_at(bm, prof, cx, cz, y0, seg=16):
    rows = []
    for r, y in prof:
        if r <= 1e-6:
            rows.append([bm.verts.new(to_bl(cx, y + y0, cz))])
        else:
            rows.append([bm.verts.new(to_bl(cx + r * math.cos(2 * math.pi * i / seg), y + y0,
                                            cz + r * math.sin(2 * math.pi * i / seg))) for i in range(seg)])
    for a, b in zip(rows, rows[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))


def plant_pots(bm):  # noqa: F811
    for z, top in TIERS:
        lathe_at(bm, pot_profile(0.065, 0.045, POT_H), 0, z, top)


SOIL_Y = POT_H - 0.014  # soil surface above the pot base


def plant_soil(bm):
    for z, top in TIERS:
        lathe_at(bm, [(0, 0), (0.055, 0), (0.057, 0.012), (0.05, 0.02), (0, 0.022)], 0, z, top + SOIL_Y - 0.012, seg=12)


def stem(bm, a, b, w=0.008):
    """Square stem between two points (Roblox frame)."""
    hull(bm, [(a[0] + sx * w / 2, a[1], a[2] + sz * w / 2) for sx in (-1, 1) for sz in (-1, 1)] +
         [(b[0] + sx * w / 2, b[1], b[2] + sz * w / 2) for sx in (-1, 1) for sz in (-1, 1)])


def leaf(bm, base, d, length, width):
    """Flat leaf blade from base along unit direction d (Roblox frame), widest at 40 percent, slightly cupped."""
    # side vector: horizontal, perpendicular to d
    s = (-d[2], 0.0, d[0])
    n = math.hypot(s[0], s[2]) or 1.0
    s = (s[0] / n, 0.0, s[2] / n)
    pts = []
    for t, w, lift in ((0.0, 0.004, 0.0), (0.4, width / 2, 0.004), (1.0, 0.003, -0.004)):
        for sg in ((-1, 1) if w > 0.0035 else (0,)):
            for dz in (-0.0015, 0.0015):
                pts.append((base[0] + d[0] * length * t + s[0] * w * sg,
                            base[1] + d[1] * length * t + dz + lift,
                            base[2] + d[2] * length * t + s[2] * w * sg))
    hull(bm, pts)


def unit(v):
    n = math.sqrt(sum(c * c for c in v))
    return (v[0] / n, v[1] / n, v[2] / n)


def foliage(bm):
    soil_y = lambda top: top + SOIL_Y + 0.01  # a hair into the soil surface  # noqa: E731
    # tier 1 (low, front): trailing stems with round leaves, pothos style
    z, top = TIERS[0]
    y0 = soil_y(top) - 0.006
    for k, (ang, rise, run) in enumerate(((20, 0.16, 0.05), (140, 0.12, 0.07), (260, 0.19, 0.04), (80, 0.09, 0.09))):
        a = math.radians(ang)
        end = (math.cos(a) * run, y0 + rise, z + math.sin(a) * run)
        stem(bm, (math.cos(a) * 0.01, y0, z + math.sin(a) * 0.01), end)
        for m in range(3):
            aa = a + math.radians(110 * (m - 1))
            leaf(bm, end, unit((math.cos(aa) * 0.8, 0.45, math.sin(aa) * 0.8)), 0.075, 0.06)
    # tier 2: upright snake blades growing from the soil
    z, top = TIERS[1]
    y0 = soil_y(top) - 0.008
    for ang, r, hgt, lean in ((0, 0.0, 0.3, 0.0), (70, 0.025, 0.24, 0.2), (150, 0.03, 0.26, 0.25), (220, 0.025, 0.2, 0.3),
                              (300, 0.03, 0.28, 0.2)):
        a = math.radians(ang)
        base = (math.cos(a) * r, y0, z + math.sin(a) * r)
        d = unit((math.cos(a) * lean, 1.0, math.sin(a) * lean))
        leaf(bm, base, d, hgt, 0.05)
    # tier 3 (high, back): fan of arching fronds on short stems
    z, top = TIERS[2]
    y0 = soil_y(top) - 0.006
    for k, ang in enumerate(range(0, 360, 60)):
        a = math.radians(ang)
        end = (math.cos(a) * 0.035, y0 + 0.07, z + math.sin(a) * 0.035)
        stem(bm, (math.cos(a) * 0.012, y0, z + math.sin(a) * 0.012), end, w=0.007)
        leaf(bm, end, unit((math.cos(a) * 0.9, 0.55, math.sin(a) * 0.9)), 0.17, 0.05)
    # centre frond
    stem(bm, (0, y0, z), (0, y0 + 0.1, z), w=0.007)
    leaf(bm, (0, y0 + 0.1, z), (0, 1.0, 0.0), 0.12, 0.05)


F.piece("sto_stand_pots", "paint", plant_pots, smooth=50)
F.piece("sto_stand_soil", "knob", plant_soil)
F.piece("sto_stand_leaves", "leaf", foliage)

# items ---------------------------------------------------------------------------------------

WHITE, WHITE_OAK, BLACK, SAGE, WALNUT = "#EFEBE3", "#D8C3A0", "#1F1F20", "#9CAE95", "#6B4A33"
BRASS, LEAF, SOIL, TERRA = "#B08D3A", "#3F7A3A", "#3A2A1E", "#B9714A"


def two(c, metal):
    return {"wood": c, "paint": c, "metal": metal}


F.item("wardrobe_two_door", "bedroom", ["sto_wardrobe_case", "sto_wardrobe_doors", "sto_wardrobe_pulls"],
       [("White", two(WHITE, BRASS)), ("White oak", two(WHITE_OAK, BLACK)), ("Matte black", two(BLACK, BRASS)),
        ("Sage", two(SAGE, BRASS)), ("Walnut", two(WALNUT, BRASS))],
       expect=(1.0, 2.0, 0.6), note="shaker doors on -z, tall bar pulls at the centre seam; case wood, doors paint")
F.item("shelf_wall_open", "decor",
       ["sto_shelf_boards", "sto_shelf_brackets"],
       [("White oak", {"wood": WHITE_OAK, "metal": BLACK}), ("Walnut", {"wood": WALNUT, "metal": BRASS}),
        ("Matte black", {"wood": BLACK, "metal": BRASS}), ("White", {"wood": WHITE, "metal": BLACK}),
        ("Sage", {"wood": SAGE, "metal": BRASS})],
       expect=(0.9, 0.58, 0.22), mount="wall", note="origin bottom centre, wall at +z, two boards at 0.18 and 0.55 up")
F.item("plant_stand_tiered", "decor",
       [(p, (None, None, Rel(-0.026))) for p in
        ("sto_stand_wood", "sto_stand_pots", "sto_stand_soil", "sto_stand_leaves")],
       [("White oak", {"wood": WHITE_OAK, "paint": TERRA, "knob": SOIL, "leaf": LEAF}),
        ("Walnut", {"wood": WALNUT, "paint": WHITE, "knob": SOIL, "leaf": LEAF}),
        ("Matte black", {"wood": BLACK, "paint": WHITE_OAK, "knob": SOIL, "leaf": LEAF}),
        ("White", {"wood": WHITE, "paint": SAGE, "knob": SOIL, "leaf": LEAF}),
        ("Sage", {"wood": SAGE, "paint": WHITE, "knob": SOIL, "leaf": LEAF})],
       note="stepped, low tier at -z; stems start in the soil, leaves sit on stem tips or in the soil")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
