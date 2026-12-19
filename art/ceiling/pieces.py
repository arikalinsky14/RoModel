"""Ceiling fixture kit (phase 6 task 11): six ceiling lights for the catalog ids flush_brass,
fan_oak_brass, flush_drum, pendant_glass, can_trim and chandelier_brass.

Run: bash scripts/blender.sh --background --python art/ceiling/pieces.py -- art/out
Every item hangs from its top: the item frame has its origin at the ceiling attach point (x, z centred
on the fixture), y up, and the model extends DOWN, so piece offsets in items.json have negative y and
the item size is the fixture's own bounding box. Pieces are drawn in that frame and then re-centred
(bottom at y 0) by the shared kit, which keeps the natural offset for the item parts. Front is -z; all
fixtures are round, so only the fan blades and chandelier arms care. Slots: metal (brass or steel),
wood (fan blades), paint (white trim, candle sleeves), linen (fabric drum), glass (frosted glass, the
look colour decides the frost tint). Frosted glass parts are the ones a Luau task can drive for the
light on/off look.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402
import bmesh  # noqa: E402

hullb = KIT.LV.hullb

F = KIT.Family("ceiling")


def ring(bm, r_out, r_in, y0, y1, seg=24):
    """Flat ring (washer) from y0 to y1, as a lathe of the rectangular section."""
    rows = [(r_in, y0), (r_out, y0), (r_out, y1), (r_in, y1)]
    verts = [[bm.verts.new(to_bl(r * math.cos(2 * math.pi * i / seg), y, r * math.sin(2 * math.pi * i / seg)))
              for i in range(seg)] for r, y in rows]
    for a in range(4):
        b = (a + 1) % 4
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((verts[a][i], verts[a][j], verts[b][j], verts[b][i]))


def tube_path(bm, pts, r, seg=6, r_end=None):
    """Round bar through points (Roblox frame), radius r tapering to r_end, mitred rings, capped ends."""
    rings = []
    n = len(pts)
    for k, p in enumerate(pts):
        a = Vector(pts[max(k - 1, 0)])
        b = Vector(pts[min(k + 1, n - 1)])
        d = (b - a).normalized()
        ref = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
        u = d.cross(ref).normalized()
        w = d.cross(u).normalized()
        rr = r + (((r_end if r_end is not None else r) - r) * k / max(n - 1, 1))
        rings.append([bm.verts.new(to_bl(*(Vector(p) + (u * math.cos(2 * math.pi * i / seg)
                                                         + w * math.sin(2 * math.pi * i / seg)) * rr)))
                      for i in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i]))
    for rg in (rings[0], rings[-1]):
        bm.faces.new(rg)


# flush_brass: brass canopy skirt with a frosted glass bowl ----------------------------------

FB_R = 0.165


def flush_canopy(bm):
    lathe(bm, [(0, 0), (FB_R, 0), (FB_R, -0.012), (FB_R - 0.02, -0.032), (FB_R - 0.02, -0.05),
               (0.14, -0.05), (0.14, -0.04), (0, -0.04)], 28)
    lathe(bm, [(0, -0.128), (0.026, -0.128), (0.026, -0.14), (0.012, -0.15), (0, -0.15)], 10)  # finial nut


def flush_bowl(bm):
    lathe(bm, [(0, -0.04), (0.14, -0.04), (0.14, -0.06), (0.125, -0.092), (0.09, -0.118), (0.05, -0.13),
               (0, -0.134)], 28)


# fan_oak_brass: 1.32 m span (52 in), brass motor and arms, five oak blades, frosted light kit --

FAN_SPAN = 1.32
FAN_BLADE_Y = -0.27


def fan_motor(bm):
    lathe(bm, [(0, 0), (0.07, 0), (0.07, -0.02), (0.035, -0.04), (0.035, -0.07), (0, -0.07)], 16)  # canopy
    tube_path(bm, [(0, -0.07, 0), (0, -0.15, 0)], 0.014, seg=8)  # short down rod
    lathe(bm, [(0, -0.14), (0.04, -0.14), (0.1, -0.17), (0.12, -0.2), (0.12, -0.25), (0.105, -0.285),
               (0.07, -0.30), (0, -0.30)], 20)  # motor housing
    for k in range(5):  # blade irons from the motor to the blades
        a = 2 * math.pi * k / 5 + math.pi / 2
        c, s = math.cos(a), math.sin(a)
        hull(bm, [(x * c - z * s, y, x * s + z * c) for x, y, z in (
            (0.10, FAN_BLADE_Y + 0.010, -0.02), (0.10, FAN_BLADE_Y + 0.010, 0.02),
            (0.25, FAN_BLADE_Y + 0.004, -0.032), (0.25, FAN_BLADE_Y + 0.004, 0.032),
            (0.10, FAN_BLADE_Y - 0.004, -0.02), (0.10, FAN_BLADE_Y - 0.004, 0.02),
            (0.25, FAN_BLADE_Y - 0.006, -0.032), (0.25, FAN_BLADE_Y - 0.006, 0.032))])


def fan_blades(bm):
    r0, r1 = 0.24, FAN_SPAN / 2
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2
        c, s = math.cos(a), math.sin(a)
        pts = []
        for r, w, y in ((r0, 0.075, FAN_BLADE_Y - 0.008), (r1, 0.1, FAN_BLADE_Y - 0.008)):
            # pitch: the leading edge (+z side in blade frame) sits 0.03 higher than the trailing edge
            for z, dy in ((-w, -0.016), (w, 0.016)):
                for t in (0.0, -0.011):
                    pts.append((r * c - z * s, y + dy + t, r * s + z * c))
        hullb(bm, pts, r=0.003, seg=1)


def fan_glass(bm):
    lathe(bm, [(0, -0.30), (0.075, -0.30), (0.1, -0.325), (0.105, -0.36), (0.085, -0.395), (0.04, -0.41),
               (0, -0.412)], 20)


# flush_drum: fabric drum shade, 0.40 m wide, 0.14 tall --------------------------------------

DRUM_R = 0.20


def drum_shade(bm):
    cyl(bm, 0, -0.077, 0, DRUM_R - 0.004, 0.126, seg=36)


def drum_trim(bm):
    cyl(bm, 0, -0.007, 0, DRUM_R, 0.014, seg=36)  # ceiling plate
    ring(bm, DRUM_R, DRUM_R - 0.012, -0.14, -0.14 + 0.014, 36)  # bottom rim


# pendant_glass: round glass globe on a 0.06 m rod ------------------------------------------

PEN_ROD = 0.06
PEN_R = 0.13


def pendant_metal(bm):
    lathe(bm, [(0, 0), (0.055, 0), (0.055, -0.014), (0.03, -0.03), (0.01, -0.03), (0, -0.03)], 16)
    tube_path(bm, [(0, -0.03, 0), (0, -PEN_ROD, 0)], 0.006, seg=8)
    lathe(bm, [(0, -PEN_ROD + 0.02), (0.026, -PEN_ROD + 0.02), (0.034, -PEN_ROD - 0.01), (0.04, -PEN_ROD - 0.05),
               (0.04, -PEN_ROD - 0.07), (0, -PEN_ROD - 0.07)], 14)  # socket collar


def pendant_globe(bm):
    cy = -PEN_ROD - 0.07 - PEN_R + 0.015
    prof = [(0, cy + PEN_R)]
    for k in range(1, 11):
        a = math.pi * k / 10
        prof.append((PEN_R * math.sin(a) if k < 10 else 0.0, cy + PEN_R * math.cos(a)))
    # open the top so the collar shows: start at the neck
    prof = [(0.036, cy + PEN_R - 0.015)] + [(r, y) for r, y in prof[1:] if y < cy + PEN_R - 0.016]
    prof[-1] = (0.0, cy - PEN_R)
    lathe(bm, [(0, prof[0][1])] + prof, 20)


# can_trim: flat recessed trim ----------------------------------------------------------------

CAN_R = 0.09


def can_ring(bm):
    ring(bm, CAN_R, 0.058, -0.012, 0.0, 28)
    ring(bm, 0.058, 0.052, -0.02, 0.0, 28)  # short baffle lip


def can_lens(bm):
    cyl(bm, 0, -0.007, 0, 0.056, 0.006, seg=28)


# chandelier_brass: five curved brass arms, cream candle sleeves, frosted tulip shades -----------

CH_ARM_R = 0.285
CH_Y = -0.40


def arm_pts(a):
    c, s = math.cos(a), math.sin(a)
    prof = [(0.03, CH_Y), (0.10, CH_Y - 0.035), (0.20, CH_Y - 0.025), (CH_ARM_R, CH_Y + 0.03),
            (CH_ARM_R + 0.012, CH_Y + 0.07)]
    return [(r * c, y, r * s) for r, y in prof]


def chand_metal(bm):
    lathe(bm, [(0, 0), (0.075, 0), (0.075, -0.014), (0.04, -0.034), (0.012, -0.034), (0, -0.034)], 16)
    tube_path(bm, [(0, -0.034, 0), (0, -0.20, 0)], 0.012, seg=8)
    lathe(bm, [(0, -0.18), (0.025, -0.18), (0.04, -0.22), (0.03, -0.26), (0.055, -0.31), (0.07, -0.35),
               (0.05, -0.40), (0.035, -0.44), (0.035, -0.47), (0.014, -0.51), (0, -0.52)], 16)  # baluster
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2
        tube_path(bm, arm_pts(a), 0.011, seg=6, r_end=0.009)
        c, s = math.cos(a), math.sin(a)
        r = CH_ARM_R + 0.012
        lathe_at(bm, r * c, r * s, CH_Y + 0.066, [(0, 0), (0.03, 0), (0.026, 0.02), (0.016, 0.026), (0, 0.026)])


def lathe_at(bm, x, z, y, profile, seg=10):
    """A lathe shifted to a point in the Roblox frame (y is the base height)."""
    before = {v for v in bm.verts}
    lathe(bm, [(r, h) for r, h in profile], seg)
    for v in bm.verts:
        if v not in before:
            v.co.x += x
            v.co.y += z
            v.co.z += y


def chand_candles(bm):
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2
        r = CH_ARM_R + 0.012
        cyl(bm, r * math.cos(a), CH_Y + 0.066 + 0.026 + 0.04, r * math.sin(a), 0.014, 0.08, seg=8)


def chand_glass(bm):
    for k in range(5):
        a = 2 * math.pi * k / 5 + math.pi / 2
        r = CH_ARM_R + 0.012
        lathe_at(bm, r * math.cos(a), r * math.sin(a), CH_Y + 0.066 + 0.05,
                 [(0.0, 0.0), (0.02, 0.0), (0.034, 0.03), (0.046, 0.065), (0.042, 0.1), (0.03, 0.12),
                  (0.0, 0.122)], 10)


F.piece("flush_canopy_brass", "metal", flush_canopy)
F.piece("flush_bowl_frost", "glass", flush_bowl)
F.piece("fan_motor_brass", "metal", fan_motor)
F.piece("fan_blades_oak", "wood", fan_blades)
F.piece("fan_light_frost", "glass", fan_glass)
F.piece("drum_shade_fabric", "linen", drum_shade)
F.piece("drum_trim", "metal", drum_trim)
F.piece("pendant_rod", "metal", pendant_metal)
F.piece("pendant_globe_glass", "glass", pendant_globe)
F.piece("can_trim_ring", "paint", can_ring)
F.piece("can_trim_lens", "glass", can_lens)
F.piece("chandelier_frame_brass", "metal", chand_metal)
F.piece("chandelier_candles", "paint", chand_candles)
F.piece("chandelier_tulips", "glass", chand_glass)

BRASS, GOLD, FROST, CREAM = "#B5A642", "#C2A25B", "#F2EAD3", "#EFE8D8"
F.item("flush_brass", "light", ["flush_canopy_brass", "flush_bowl_frost"],
       [("Brass", {"metal": BRASS, "glass": FROST})], dated=True, mount="ceiling",
       note="hangs from top, origin at the ceiling")
F.item("fan_oak_brass", "light", ["fan_motor_brass", "fan_blades_oak", "fan_light_frost"],
       [("Oak and brass", {"metal": BRASS, "wood": "#C98E4B", "glass": FROST})], dated=True, mount="ceiling",
       kind="fan", note="52 in span; blade tips 0.28 m under the ceiling; hung from the top")
F.item("flush_drum", "light", ["drum_shade_fabric", "drum_trim"],
       [("White", {"linen": "#EDE8DC", "metal": "#E8E4DA"}), ("Black", {"linen": "#2A2B2E", "metal": "#1C1C1E"})],
       mount="ceiling")
F.item("pendant_glass", "light", ["pendant_rod", "pendant_globe_glass"],
       [("Black", {"metal": "#1C1C1E", "glass": "#E9EEF0"}), ("Brass", {"metal": GOLD, "glass": "#E9EEF0"})],
       mount="ceiling")
F.item("can_trim", "light", ["can_trim_ring", "can_trim_lens"],
       [("White", {"paint": "#E8E4DA", "glass": "#FFF3D6"})], mount="ceiling", note="flat, 0.02 m deep")
F.item("chandelier_brass", "light", ["chandelier_frame_brass", "chandelier_candles", "chandelier_tulips"],
       [("Brass", {"metal": GOLD, "paint": CREAM, "glass": "#F6EEDC"})], dated=True, mount="ceiling")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
