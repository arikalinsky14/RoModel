"""Smalls (furniture batch 3, group 4): shoe bench, wall coat hooks, vase set, plate wall, laundry hamper,
tabletop fish tank. Scandi, farmhouse, boho and coastal looks.

Run: bash scripts/blender.sh --background --python art/smalls/pieces.py -- art/out
Family "smalls" (see art/common/kit.py). Fronts at -z. Wall items (hooks, plates) have the wall at +z, origin at
the bottom centre of the footprint. Local slots added here: stone, porcelain (vases), water, leaf, rock.
Plant rule (tank): every stem starts inside the gravel. Fish sit inside the water volume.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

KIT.HEX.update({"stone": "#B9B2A6", "porcelain": "#F4F2EC", "water": "#6FB6C9", "leaf": "#3F7A3A",
                "rock": "#8A8378", "knob": "#3A342C", "glass": "#BFD4DA"})
KIT.SURF.update({"stone": (0.0, 0.75), "porcelain": (0.0, 0.25), "water": (0.0, 0.1), "leaf": (0.0, 0.8),
                 "rock": (0.0, 0.85), "glass": (0.0, 0.05)})

F = KIT.Family("smalls")


def lathe_at(bm, profile, cx, cz, y0, seg=20):
    """Lathe about a vertical axis at (cx, cz), base at y0 (Roblox frame)."""
    before = set(bm.verts)
    lathe(bm, profile, seg=seg)
    for v in bm.verts:
        if v not in before:
            v.co.x += cx
            v.co.y += cz
            v.co.z += y0


def resample(pts, sub=2):
    """Catmull-Rom through (r, y) points, keeping the end points, for one continuous curve."""
    out = [pts[0]]
    n = len(pts)
    for i in range(n - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n - 1)]
        for k in range(1, sub + 1):
            t = k / sub
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in range(2)))
    y0, y1 = pts[0][1], max(q[1] for q in pts)
    return [(max(r, 0.0), min(max(y, y0), y1)) for r, y in out]


# shoe bench 0.9 wide, 0.35 deep, 0.45 tall ------------------------------------------------------
SW, SD, SH = 0.90, 0.35, 0.45
S_T = 0.026  # slat thickness
SLAT_W, GAP = 0.06, 0.0125
SHELF_Y = 0.17


def shoe_wood(bm):
    for i in range(5):
        z = -SD / 2 + SLAT_W / 2 + i * (SLAT_W + GAP)
        box(bm, 0, SH - S_T / 2, z, SW, S_T, SLAT_W, bevel=0.003, seg=2)  # grain along x
    for sx in (-1, 1):
        # end rail under the slats and a lower cleat under the shelf
        box(bm, sx * (SW / 2 - 0.04), SH - S_T - 0.02, 0, 0.032, 0.04, SD - 0.04, bevel=0.002)
        box(bm, sx * (SW / 2 - 0.04), SHELF_Y - 0.03, 0, 0.032, 0.03, SD - 0.06, bevel=0.002)
        for sz in (-1, 1):
            post(bm, sx * (SW / 2 - 0.04) + sx * 0.012, sz * (SD / 2 - 0.04) + sz * 0.012, 0.036,
                 sx * (SW / 2 - 0.04), sz * (SD / 2 - 0.04), 0.044, 0.0, SH - S_T)


def shoe_shelf(bm):
    box(bm, 0, SHELF_Y - 0.011, 0, SW - 0.10, 0.022, SD - 0.06, bevel=0.003, seg=2)


F.piece("sm_shoe_wood", "wood", shoe_wood)
F.piece("sm_shoe_shelf", "paint", shoe_shelf)

# wall coat hooks 0.8 wide, 0.16 tall, 0.12 deep (wall at +z) ---------------------------------------
HW, HD = 0.80, 0.12
PLATE_H, PLATE_T = 0.14, 0.02
HOOK_X = (-0.27, -0.09, 0.09, 0.27)
HOOK_Y = 0.07


def hooks_wood(bm):
    box(bm, 0, PLATE_H / 2, HD / 2 - PLATE_T / 2, HW, PLATE_H, PLATE_T, bevel=0.003, seg=2)
    box(bm, 0, PLATE_H + 0.009, 0, HW + 0.02, 0.018, HD, bevel=0.003, seg=2)  # small shelf on top
    # grain stays along x


def hooks_metal(bm):
    zf = HD / 2 - PLATE_T
    for x in HOOK_X:
        tube_z(bm, zf - 0.006, zf + 0.001, x, HOOK_Y, 0.016, seg=14)  # rosette on the plate face
        tube_z(bm, -0.040, zf, x, HOOK_Y, 0.0075, seg=10)  # arm
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.0075, radius2=0.0075, depth=0.05)
        for v in res["verts"]:
            v.co = Vector((x + v.co.x, -0.040 + v.co.y, HOOK_Y + 0.025 + v.co.z))  # upturned tip
        ball(bm, x, HOOK_Y + 0.05, -0.040, 0.0125, u=10, v_=6)


F.piece("sm_hooks_wood", "wood", hooks_wood)
F.piece("sm_hooks_metal", "metal", hooks_metal, smooth=50)

# vase set (surface mount), three ceramic shapes ---------------------------------------------------
VASES = {
    "a": (-0.10, 0.06, [(0, 0), (0.04, 0), (0.05, 0.008), (0.068, 0.05), (0.072, 0.11), (0.05, 0.19),
                        (0.024, 0.25), (0.022, 0.285), (0.032, 0.30), (0.018, 0.296), (0, 0.292)]),
    "b": (0.08, 0.03, [(0, 0), (0.05, 0), (0.065, 0.012), (0.088, 0.07), (0.078, 0.14), (0.05, 0.19),
                       (0.046, 0.215), (0.056, 0.222), (0.03, 0.214), (0, 0.208)]),
    "c": (-0.03, -0.095, [(0, 0), (0.03, 0), (0.048, 0.03), (0.054, 0.075), (0.038, 0.115), (0.022, 0.14),
                          (0.03, 0.15), (0.014, 0.146), (0, 0.142)]),
}
VOFF = (0.0022, 0.0083)  # centres the three shapes on the footprint


def vase(k):
    def fn(bm):
        x, z, prof = VASES[k]
        lathe_at(bm, resample(prof, 2), x + VOFF[0], z + VOFF[1], 0.0, seg=20)
    return fn


F.piece("sm_vase_a", "paint", vase("a"), smooth=45)
F.piece("sm_vase_b", "stone", vase("b"), smooth=45)
F.piece("sm_vase_c", "porcelain", vase("c"), smooth=45)

# plate wall (wall at +z), five round plates, bottom of the cluster at y 0 ----------------------------
PLATES = [(0.0, 0.245, 0.13), (-0.25, 0.345, 0.09), (0.24, 0.325, 0.10), (-0.17, 0.095, 0.08), (0.18, 0.085, 0.085)]
PD = 0.025
ZB = PD / 2  # plate backs sit on the wall plane


def plate_lathe(bm, cx, cy, prof, seg=20):
    before = set(bm.verts)
    lathe(bm, prof, seg=seg)
    for v in bm.verts:
        if v not in before:
            bx, by, bz = v.co.x, v.co.y, v.co.z  # bx, by = disc plane, bz = depth toward the front
            v.co = Vector((cx + bx, ZB - bz, cy + by))


def plates(bm):
    for cx, cy, r in PLATES:
        prof = [(0, 0), (r - 0.008, 0), (r, 0.006), (r, 0.018), (r - 0.01, 0.025), (r * 0.78, 0.013),
                (r * 0.5, 0.009), (0, 0.009)]
        plate_lathe(bm, cx, cy, prof)


def medallions(bm):
    for cx, cy, r in PLATES:
        s = r * 0.42
        plate_lathe(bm, cx, cy, [(0, 0.0085), (s, 0.0085), (s, 0.0115), (s * 0.7, 0.0125), (0, 0.0125)], seg=16)


F.piece("sm_plates", "paint", plates, smooth=40)
F.piece("sm_plate_inlay", "linen", medallions, smooth=40)

# laundry hamper, round, with lid: 0.46 x 0.46, 0.68 tall --------------------------------------------
HR0, HR1 = 0.205, 0.225  # body radius at bottom and top
HBODY = 0.58
RIDGES = [0.05 + 0.03 * i for i in range(16)]


def hamper_body(bm):
    prof = [(0, 0), (HR0 - 0.012, 0), (HR0, 0.012)]
    for y in RIDGES:
        r = HR0 + (HR1 - HR0) * (y / HBODY)
        prof += [(r + 0.005, y + 0.008), (r, y + 0.016)]
    prof += [(HR1 + 0.008, HBODY - 0.035), (HR1 + 0.008, HBODY), (0, HBODY)]
    lathe(bm, prof, seg=24)


def hamper_lid(bm):
    R = HR1 + 0.012
    prof = [(0, HBODY), (R, HBODY), (R, HBODY + 0.018)]
    for a in (20, 40, 60, 80):
        prof.append((R * math.cos(math.radians(a)) - 0.002 * (a / 80), HBODY + 0.018 + 0.05 * math.sin(math.radians(a))))
    prof.append((0, HBODY + 0.07))
    lathe(bm, prof, seg=24)


def hamper_trim(bm):
    ball(bm, 0, HBODY + 0.075, 0, 0.032, u=12, v_=8, sy=0.8)
    for sx in (-1, 1):  # rope handles at the rim
        box(bm, sx * (HR1 + 0.022), 0.46, 0, 0.026, 0.05, 0.09, bevel=0.01, seg=2)


F.piece("sm_hamper_body", "wood", hamper_body, smooth=40)
F.piece("sm_hamper_lid", "wood", hamper_lid, smooth=40)
F.piece("sm_hamper_trim", "knob", hamper_trim, smooth=50)

# tabletop fish tank 0.50 x 0.26 x 0.30 -----------------------------------------------------------------
TW, TD, TH = 0.50, 0.26, 0.30
GT = 0.004  # pane thickness
BASE_H = 0.016
GLASS_TOP = 0.292
GRAVEL_TOP = 0.05
WATER_TOP = 0.25


def tank_glass(bm):
    w, d = TW - 0.004, TD - 0.004
    h = GLASS_TOP - BASE_H
    cy = BASE_H + h / 2
    box(bm, 0, cy, -d / 2 + GT / 2, w, h, GT, bevel=0.0005)
    box(bm, 0, cy, d / 2 - GT / 2, w, h, GT, bevel=0.0005)
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - GT / 2), cy, 0, GT, h, d - 2 * GT, bevel=0.0005)


def tank_frame(bm):
    box(bm, 0, BASE_H / 2, 0, TW, BASE_H, TD, bevel=0.003, seg=2)
    t = 0.014
    y = TH - 0.009
    box(bm, 0, y, -TD / 2 + t / 2, TW, 0.018, t, bevel=0.002)
    box(bm, 0, y, TD / 2 - t / 2, TW, 0.018, t, bevel=0.002)
    for sx in (-1, 1):
        box(bm, sx * (TW / 2 - t / 2), y, 0, t, 0.018, TD - 2 * t, bevel=0.002)


def tank_water(bm):
    w, d = TW - 2 * GT - 0.006, TD - 2 * GT - 0.006
    box(bm, 0, (GRAVEL_TOP - 0.006 + WATER_TOP) / 2, 0, w, WATER_TOP - GRAVEL_TOP + 0.006, d, bevel=0.003)


def tank_gravel(bm):
    w, d = TW - 2 * GT - 0.004, TD - 2 * GT - 0.004
    box(bm, 0, (BASE_H + GRAVEL_TOP) / 2, 0, w, GRAVEL_TOP - BASE_H, d, bevel=0.004, seg=2)
    for x, z, r, sy in ((-0.14, -0.02, 0.04, 0.8), (-0.10, 0.04, 0.03, 0.9), (0.15, 0.03, 0.035, 0.75)):
        ball(bm, x, GRAVEL_TOP + 0.004, z, r, u=8, v_=6, sy=sy)


def blade(bm, x, z, hgt, w, lean_x, lean_z):
    y0 = GRAVEL_TOP - 0.01
    pts = []
    for t, ww in ((0.0, 0.004), (0.35, w / 2), (1.0, 0.002)):
        cx = x + lean_x * t * t * hgt
        cz = z + lean_z * t * t * hgt
        for sg in (-1, 1):
            for dz in (-0.0012, 0.0012):
                pts.append((cx + sg * ww, y0 + t * hgt, cz + dz))
    hull(bm, pts)


def tank_plants(bm):
    # reeds and broad leaves, all start 1 cm inside the gravel
    for x, z, h, w, lx, lz in ((-0.19, 0.06, 0.18, 0.02, 0.2, 0.0), (-0.17, 0.04, 0.15, 0.018, -0.15, 0.1),
                               (-0.21, 0.02, 0.14, 0.018, 0.3, 0.0), (-0.06, 0.07, 0.16, 0.022, -0.2, 0.0),
                               (-0.04, 0.08, 0.12, 0.018, 0.2, -0.1), (0.07, 0.07, 0.17, 0.02, 0.1, 0.0),
                               (0.09, 0.07, 0.13, 0.02, -0.25, 0.0), (0.2, -0.05, 0.15, 0.02, -0.2, 0.0),
                               (0.19, -0.03, 0.12, 0.018, -0.1, 0.2), (0.21, 0.0, 0.17, 0.02, -0.3, 0.0)):
        blade(bm, x, z, h, w, lx, lz)


def tank_fish(bm):
    for x, y, z, s, yaw in ((-0.02, 0.15, -0.03, 1.0, 1), (0.12, 0.19, 0.02, 0.8, -1)):
        pts = []
        for t, hh in ((-0.035, 0.0), (-0.02, 0.014), (0.0, 0.018), (0.025, 0.01), (0.04, 0.0)):
            for dz in (-0.005, 0.005):
                pts.append((x + yaw * t * s, y + hh * s, z + dz * s))
                if hh > 0:
                    pts.append((x + yaw * t * s, y - hh * s * 0.8, z + dz * s))
        hull(bm, pts)
        tail = [(x + yaw * 0.036 * s, y, z + dz * s) for dz in (-0.0015, 0.0015)]
        tail += [(x + yaw * 0.062 * s, y + dy * s, z + dz * s) for dy in (-0.02, 0.02) for dz in (-0.0015, 0.0015)]
        hull(bm, tail)


F.piece("sm_tank_glass", "glass", tank_glass)
F.piece("sm_tank_frame", "knob", tank_frame)
F.piece("sm_tank_water", "water", tank_water)
F.piece("sm_tank_gravel", "rock", tank_gravel)
F.piece("sm_tank_plants", "leaf", tank_plants)
F.piece("sm_tank_fish", "paint", tank_fish)

# items ---------------------------------------------------------------------------------------------
OAK, PINE, WALNUT, BLACK, WHITE = "#D8C3A0", "#E0C9A0", "#6B4A33", "#2A2A2C", "#F2EFE8"
SAGE, TERRA, NAVY, CREAM, SAND, BRASS = "#9CAF88", "#C26A47", "#243252", "#F2E8D0", "#D9C9A6", "#B08D3A"
GREY, BLUE, ROSE = "#8C9094", "#8FB0C8", "#D9A59B"

F.item("bench_shoe", "living", ["sm_shoe_wood", "sm_shoe_shelf"],
       [("Pine white", {"wood": PINE, "paint": WHITE}), ("Walnut sage", {"wood": WALNUT, "paint": SAGE}),
        ("Black oak", {"wood": BLACK, "paint": OAK})],
       expect=(0.9, 0.45, 0.35), note="slatted top, painted shelf at y 0.15 to 0.17; hostsDecor optional")
F.item("hooks_wall_coat", "decor", ["sm_hooks_wood", "sm_hooks_metal"],
       [("Oak brass", {"wood": OAK, "metal": BRASS}), ("Walnut black", {"wood": WALNUT, "metal": BLACK}),
        ("White steel", {"wood": WHITE, "metal": "#B8BBBE"})],
       mount="wall", expect=(0.82, 0.158, 0.12), note="origin bottom centre, wall at +z; height 0.16 so mountHeight at most 2.2")
F.item("vase_set", "decor", [("sm_vase_a", (None, None, None)), "sm_vase_b", "sm_vase_c"],
       [("Terracotta", {"paint": TERRA, "stone": SAND, "porcelain": WHITE}),
        ("Sage cream", {"paint": SAGE, "stone": CREAM, "porcelain": WHITE}),
        ("Navy stone", {"paint": NAVY, "stone": GREY, "porcelain": CREAM})],
       note="surface mount, three shapes on a shared footprint")
F.item("plates_wall", "decor", ["sm_plates", "sm_plate_inlay"],
       [("Blue cream", {"paint": BLUE, "linen": CREAM}), ("White sage", {"paint": WHITE, "linen": SAGE}),
        ("Terra sand", {"paint": TERRA, "linen": SAND})],
       mount="wall", expect=(0.68, 0.435, 0.025), note="origin bottom centre, wall at +z; height 0.43 so mountHeight at most 1.9")
F.item("hamper_laundry", "bath", ["sm_hamper_body", "sm_hamper_lid", "sm_hamper_trim"],
       [("Natural", {"wood": SAND, "knob": "#6B4A33"}), ("Walnut", {"wood": "#8A6A4A", "knob": BLACK}),
        ("White wash", {"wood": "#E8E2D4", "knob": "#9A7B52"})],
       note="round woven hamper with domed lid, rope handles and lid knob in the knob slot")
F.item("fish_tank", "decor", ["sm_tank_glass", "sm_tank_frame", "sm_tank_water", "sm_tank_gravel", "sm_tank_plants",
                                "sm_tank_fish"],
       [("Black frame", {"knob": BLACK, "water": "#6FB6C9", "rock": "#8A8378", "leaf": "#3F7A3A", "paint": "#E8812E"}),
        ("White frame", {"knob": WHITE, "water": "#7FC8C0", "rock": "#C8BFA8", "leaf": "#5C9A44", "paint": "#E8C23A"})],
       expect=(0.5, 0.3, 0.26), note="surface mount, cosmetic; glass and water slots meant for transparency in code")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
