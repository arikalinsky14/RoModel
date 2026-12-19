"""Cabinets2 piece kit (furniture batch 3, task 3): china hutch, pedestal sink, TV media wall, office chair.

Run: bash scripts/blender.sh --background --python art/cabinets2/pieces.py -- art/out
Family "cabinets2" (art/common/kit.py writes the FBX files and items.json). Fronts at -z. The hutch, sink and
media wall have their backs at +z (wall side). Slots: hutch body and doors in paint, counter in wood, panes in
glass, pulls in metal; sink in porcelain (local slot) with a metal tap; media wall console in paint, back panel in
wood, TV bezel in knob (dark) and screen in glass; chair fabric, metal frame, knob casters. Curved parts use the
kit smooth option. The TV has no brand marks.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402
from common.kit import tube_x, ball  # noqa: E402,F401

KIT.HEX.update({"porcelain": "#F4F2EC", "knob": "#2B2B2D"})
KIT.SURF.update({"porcelain": (0.0, 0.25), "glass": (0.0, 0.1), "knob": (0.0, 0.5)})

F = KIT.Family("cabinets2")
KK_tube = KIT.KK.tube

# china hutch ---------------------------------------------------------------------------------
# 1.0 x 2.0 x 0.45. Base 0.08..0.90 full depth, counter 0.90..0.935, upper 0.935..2.0 and 0.35 deep (back flush).
HW, HD = 1.0, 0.45
ZB, ZF = 0.225, -0.175         # case back and case front (base)
ZDR = -0.195                   # base door face
CT = 0.035                     # counter thickness
UY0, UY1 = 0.90 + CT, 2.0
UZF = -0.125                   # upper case front
UDOOR = -0.145


def hutch_body(bm):
    box(bm, 0, 0.04, 0.02, HW - 0.06, 0.08, 0.37, bevel=0.002)                       # plinth
    box(bm, 0, 0.49, (ZB + ZF) / 2, HW, 0.82, ZB - ZF, bevel=0.002)                   # base case
    # base doors: two shaker doors, 20 mm thick, panel recessed
    dh = 0.80
    dw = 0.49
    for sx in (-1, 1):
        cx = sx * (0.0025 + dw / 2)
        box(bm, cx, 0.49, ZDR + 0.01, dw, dh, 0.02, bevel=0.002)
        box(bm, cx, 0.49, ZDR - 0.0005, dw - 0.14, dh - 0.14, 0.003, bevel=0.0008)    # raised panel
    # upper case: sides, top, bottom shelf, back, two inner shelves
    uh = UY1 - UY0
    zc = (ZB + UZF) / 2
    ud = ZB - UZF
    for sx in (-1, 1):
        box(bm, sx * (HW / 2 - 0.0125), UY0 + uh / 2, zc, 0.025, uh, ud, bevel=0.002)
    box(bm, 0, UY1 - 0.03, ZB - (ud + 0.015) / 2, HW, 0.06, ud + 0.015, bevel=0.003, seg=2)       # crown
    box(bm, 0, UY0 + 0.01, zc, HW - 0.05, 0.02, ud, bevel=0.002)                      # floor of display
    box(bm, 0, UY0 + uh / 2, ZB - 0.006, HW - 0.05, uh - 0.05, 0.012, bevel=0.001)    # back
    for y in (UY0 + 0.36, UY0 + 0.70):
        box(bm, 0, y, zc, HW - 0.05, 0.016, ud - 0.02, bevel=0.0015)
    # upper door frames (open for the glass): stiles, rails and a muntin cross per door
    fh = uh - 0.07
    fy = UY0 + 0.01 + fh / 2
    s = 0.04
    for sx in (-1, 1):
        cx = sx * (0.0025 + dw / 2)
        for k in (-1, 1):
            box(bm, cx + k * (dw / 2 - s / 2), fy, UDOOR + 0.01, s, fh, 0.02, bevel=0.0015)
        for y in (UY0 + 0.01 + s / 2, UY0 + 0.01 + fh - s / 2):
            box(bm, cx, y, UDOOR + 0.01, dw - 2 * s + 0.002, s, 0.02, bevel=0.0015)
        box(bm, cx, fy, UDOOR + 0.01, 0.014, fh - 2 * s, 0.014, bevel=0.0008)
        box(bm, cx, fy, UDOOR + 0.01, dw - 2 * s, 0.014, 0.014, bevel=0.0008)


def hutch_top(bm):
    box(bm, 0, 0.90 + CT / 2, 0.0, HW, CT, HD, bevel=0.004, seg=2)


def hutch_glass(bm):
    fh = UY1 - UY0 - 0.07
    fy = UY0 + 0.01 + fh / 2
    for sx in (-1, 1):
        cx = sx * (0.0025 + 0.49 / 2)
        box(bm, cx, fy, UDOOR + 0.01, 0.49 - 0.07, fh - 0.07, 0.006, bevel=0.0005)


def hutch_pulls(bm):
    for sx in (-1, 1):
        x = sx * 0.05
        for y in (0.60, 0.78):
            box(bm, x, y, ZDR - 0.0085, 0.01, 0.01, 0.012, bevel=0.0005)
        box(bm, x, 0.69, ZDR - 0.0165, 0.012, 0.22, 0.012, bevel=0.003)
        box(bm, sx * 0.045, 1.45, UDOOR - 0.01, 0.014, 0.014, 0.02, bevel=0.003)      # upper knobs


F.piece("cab2_hutch_body", "paint", hutch_body)
F.piece("cab2_hutch_top", "wood", hutch_top)
F.piece("cab2_hutch_glass", "glass", hutch_glass)
F.piece("cab2_hutch_pulls", "metal", hutch_pulls, smooth=40)

# pedestal sink ----------------------------------------------------------------------------------
# 0.56 wide x 0.45 deep, rim at y 0.85, back at +z against the wall. Column is a lathe, the basin is a rounded
# elliptical shell with a wider back rim for the tap deck.
SA, SB = 0.28, 0.225
SEG = 40


def ring(bm, a, b, y, dz=0.0, seg=SEG, n=2.6):
    """Super-ellipse ring (exponent n) so the plan is a soft rounded oval."""
    out = []
    for i in range(seg):
        t = 2 * math.pi * i / seg
        c, s = math.cos(t), math.sin(t)
        x = a * math.copysign(abs(c) ** (2 / n), c)
        z = b * math.copysign(abs(s) ** (2 / n), s)
        out.append(bm.verts.new(to_bl(x, y, z + dz)))
    return out


def sink_basin(bm):
    # (a, b, y, dz) rings: outer shell from the underside up the side, over the rim, into the bowl
    prof = [
        (0.10, 0.10, 0.700, 0.0), (0.20, 0.17, 0.705, 0.0), (SA - 0.03, SB - 0.03, 0.730, 0.0),
        (SA - 0.004, SB - 0.004, 0.780, 0.0), (SA, SB, 0.820, 0.0), (SA - 0.004, SB - 0.004, 0.846, 0.0),
        (SA - 0.02, SB - 0.02, 0.850, 0.0),                       # rim top outer
        (SA - 0.055, SB - 0.065, 0.850, -0.012),                   # rim top inner
        (SA - 0.075, SB - 0.085, 0.832, -0.020),                   # lip into the bowl
        (SA - 0.09, SB - 0.095, 0.790, -0.022),
        (SA - 0.14, SB - 0.14, 0.760, -0.022),
        (SA - 0.20, SB - 0.19, 0.752, -0.022),
    ]
    rows = [ring(bm, a, b, y, dz) for a, b, y, dz in prof]
    base = bm.verts.new(to_bl(0, 0.700, 0))
    for i in range(SEG):
        bm.faces.new((base, rows[0][(i + 1) % SEG], rows[0][i]))
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(SEG):
            j = (i + 1) % SEG
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    cap = bm.verts.new(to_bl(0, 0.752, -0.022))
    for i in range(SEG):
        bm.faces.new((rows[-1][i], rows[-1][(i + 1) % SEG], cap))
    # column: slim waisted lathe from the floor into the underside of the basin, set toward the wall
    prof2 = [(0, 0), (0.115, 0), (0.12, 0.012), (0.10, 0.05), (0.075, 0.18), (0.068, 0.40), (0.078, 0.58),
             (0.10, 0.69), (0.10, 0.712), (0, 0.712)]
    cz = 0.02
    seg = 28
    cr = []
    for r, y in prof2:
        if r <= 1e-6:
            cr.append([bm.verts.new(to_bl(0, y, cz))])
        else:
            cr.append([bm.verts.new(to_bl(r * math.cos(2 * math.pi * i / seg), y,
                                          cz + r * math.sin(2 * math.pi * i / seg))) for i in range(seg)])
    for a, b in zip(cr, cr[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))


TAPZ = SB - 0.035


def sink_tap(bm):
    cyl(bm, 0, 0.855, TAPZ, 0.022, 0.01, seg=16)                       # escutcheon plate on the back rim
    cyl(bm, 0, 0.875, TAPZ, 0.014, 0.04, seg=12)                       # body
    pts = [(TAPZ, 0.875), (TAPZ, 0.93)]
    for s in range(1, 9):
        a = math.pi * 0.5 * s / 8
        pts.append((TAPZ - 0.085 * math.sin(a), 0.93 + 0.0 + 0.0 * a + 0.03 * (1 - math.cos(a))))
    pts.append((TAPZ - 0.085, 0.905))
    KK_tube(bm, pts, 0.008, sides=10)
    for sx in (-1, 1):                                                  # two cross handles
        cyl(bm, sx * 0.085, 0.862, TAPZ + 0.0, 0.012, 0.014, seg=12)
        cyl(bm, sx * 0.085, 0.882, TAPZ + 0.0, 0.006, 0.03, seg=10)
        box(bm, sx * 0.085, 0.900, TAPZ + 0.0, 0.05, 0.010, 0.012, bevel=0.004, seg=2)


F.piece("cab2_sink_basin", "porcelain", sink_basin, smooth=45)
F.piece("cab2_sink_tap", "metal", sink_tap, smooth=45)

# TV media wall --------------------------------------------------------------------------------
# 1.8 wide x 0.45 deep. Back panel at z +0.195..0.225 up to 2.1, console 0.5 tall in front, flat TV on the top.
MW = 1.8
PZ0, PZ1 = 0.195, 0.225
CZ0, CZ1 = -0.225, 0.195
CZ0F = -0.19                         # case front behind the doors
CH = 0.50
TVW, TVH, TVT = 1.30, 0.76, 0.035
TVY = CH + 0.075                      # underside of the TV
TVZ = 0.0


def media_panel(bm):
    box(bm, 0, 1.05, (PZ0 + PZ1) / 2 + 0.003, MW, 2.1, 0.024, bevel=0.003)
    n = 16
    for i in range(n):                                                     # shallow vertical battens
        x = -MW / 2 + 0.05 + i * (MW - 0.1) / (n - 1)
        box(bm, x, 1.30, PZ0 - 0.004 + 0.006, 0.03, 1.6, 0.010, bevel=0.002)


def media_console(bm):
    LEG = 0.10
    box(bm, 0, LEG + (CH - LEG - 0.03) / 2, (CZ0F + CZ1) / 2, MW - 0.03, CH - LEG - 0.03, CZ1 - CZ0F, bevel=0.002)
    box(bm, 0, CH - 0.015, (CZ0 + CZ1) / 2, MW, 0.03, CZ1 - CZ0, bevel=0.004, seg=2)       # top slab
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.84, sz * 0.15, 0.05, sx * 0.84, sz * 0.15, 0.06, 0.0, LEG + 0.005)
    # four slab doors, centred groove lines between them
    dw = (MW - 0.03) / 4 - 0.004
    for k in range(4):
        cx = -(MW - 0.03) / 2 + (k + 0.5) * (MW - 0.03) / 4
        box(bm, cx, LEG + 0.15, CZ0F - 0.009, dw, 0.28, 0.018, bevel=0.002)


def media_pulls(bm):
    for k in range(4):
        cx = -(MW - 0.03) / 2 + (k + 0.5) * (MW - 0.03) / 4
        off = -0.08 if k % 2 == 0 else 0.08
        box(bm, cx + off * 0.0 + (0.17 if k % 2 == 0 else -0.17), LEG_Y, CZ0F - 0.0185 - 0.005, 0.012, 0.12, 0.010, bevel=0.003)


LEG_Y = 0.10 + 0.15


def tv_bezel(bm):
    t = 0.014
    for sx in (-1, 1):
        box(bm, sx * (TVW / 2 - t / 2), TVY + TVH / 2, TVZ, t, TVH, TVT, bevel=0.002)
    for sy in (-1, 1):
        box(bm, 0, TVY + TVH / 2 + sy * (TVH / 2 - t / 2), TVZ, TVW - 2 * t + 0.002, t, TVT, bevel=0.002)
    box(bm, 0, TVY + TVH / 2, TVZ + 0.0125, TVW - 0.03, TVH - 0.03, 0.012, bevel=0.002)   # back housing
    # slim neck and foot plate on the console
    box(bm, 0, CH + 0.02, TVZ + 0.01, 0.10, 0.06, 0.025, bevel=0.003)
    box(bm, 0, CH + 0.007, TVZ, 0.50, 0.014, 0.20, bevel=0.004, seg=2)


def tv_screen(bm):
    box(bm, 0, TVY + TVH / 2, TVZ - 0.006, TVW - 0.03, TVH - 0.03, 0.014, bevel=0.0006)


F.piece("cab2_media_panel", "wood", media_panel)
F.piece("cab2_media_console", "paint", media_console)
F.piece("cab2_media_pulls", "metal", media_pulls, smooth=40)
F.piece("cab2_tv_bezel", "knob", tv_bezel)
F.piece("cab2_tv_screen", "glass", tv_screen)

# office chair --------------------------------------------------------------------------------
SEAT_Y = 0.47
CHAIR_R = 0.32


def chair_seat(bm):
    soft(bm, 0, SEAT_Y - 0.0, 0.0, 0.50, 0.09, 0.50, r=0.04, seg=3)                       # seat cushion
    soft(bm, 0, 0.77, 0.235, 0.46, 0.46, 0.075, r=0.035, seg=3, lean=0.05)                 # back cushion


def chair_frame(bm):
    y_plate = SEAT_Y - 0.045
    box(bm, 0, y_plate - 0.01, 0.0, 0.30, 0.02, 0.28, bevel=0.004)                            # seat plate
    cyl(bm, 0, y_plate - 0.03, 0.0, 0.05, 0.04, seg=16)                                       # mech housing
    cyl(bm, 0, 0.27, 0.0, 0.024, 0.28, seg=14)                                                # gas lift
    cyl(bm, 0, 0.20, 0.0, 0.034, 0.12, seg=16)                                                # lift cover
    cyl(bm, 0, 0.115, 0.0, 0.05, 0.05, seg=16)                                                # hub
    # five-star base, one arm to the back (+z); arms rise from the hub toward the casters
    for k in range(5):
        a = math.radians(90 + 72 * k)
        dx, dz = math.cos(a), math.sin(a)
        px, pz = -dz, dx
        pts = []
        for r, y, w in ((0.0, 0.085, 0.05), (0.04, 0.10, 0.045), (CHAIR_R - 0.03, 0.085, 0.032)):
            for sw in (-1, 1):
                for yy in (y + 0.015, y - 0.015):
                    pts.append((dx * r + px * sw * w / 2, yy, dz * r + pz * sw * w / 2))
        # the outer end drops to the caster fork
        pts += [(dx * (CHAIR_R - 0.015) + px * sw * 0.012, yy, dz * (CHAIR_R - 0.015) + pz * sw * 0.012)
                for sw in (-1, 1) for yy in (0.08, 0.063)]
        hull(bm, pts)
    # back support bar rising behind the seat to the back cushion
    pts = []
    for y, z, w in ((SEAT_Y - 0.05, 0.14, 0.04), (0.60, 0.285, 0.035)):
        for sx in (-1, 1):
            for sz in (-1, 1):
                pts.append((sx * w / 2, y, z + sz * 0.0125))
    hull(bm, pts)
    box(bm, 0, 0.62, 0.283, 0.20, 0.12, 0.014, bevel=0.004)


def chair_casters(bm):
    for k in range(5):
        a = math.radians(90 + 72 * k)
        dx, dz = math.cos(a), math.sin(a)
        x, z = dx * (CHAIR_R - 0.015), dz * (CHAIR_R - 0.015)
        ball(bm, x, 0.032, z, 0.032, u=12, v_=8, sy=1.0)
        cyl(bm, x, 0.073, z, 0.008, 0.02, seg=8)


F.piece("cab2_chair_seat", "fabric", chair_seat, smooth=45)
F.piece("cab2_chair_frame", "metal", chair_frame, smooth=45)
F.piece("cab2_chair_casters", "knob", chair_casters, smooth=45)

# items -----------------------------------------------------------------------------------------

CREAM, SAGE, NAVY, WALNUT, OAK, BLACK = "#EFEBE3", "#9CAE95", "#33425B", "#6B4A33", "#D8C3A0", "#1F1F20"
BRASS, CHROME = "#B08D3A", "#C4C8CC"
GLASS = "#BFD6DD"

F.item("hutch_china", "dining", ["cab2_hutch_body", "cab2_hutch_top", "cab2_hutch_glass", "cab2_hutch_pulls"],
       [("Cream", {"paint": CREAM, "wood": WALNUT, "glass": GLASS, "metal": BRASS}),
        ("Sage", {"paint": SAGE, "wood": OAK, "glass": GLASS, "metal": BRASS}),
        ("Navy", {"paint": NAVY, "wood": WALNUT, "glass": GLASS, "metal": BRASS}),
        ("Matte black", {"paint": BLACK, "wood": OAK, "glass": GLASS, "metal": CHROME})],
       expect=(1.0, 2.0, 0.45), note="base doors below, glass doors above, back at +z; counter in wood")
F.item("sink_pedestal", "bath", ["cab2_sink_basin", "cab2_sink_tap"],
       [("White brass", {"porcelain": "#F4F2EC", "metal": BRASS}),
        ("White chrome", {"porcelain": "#F4F2EC", "metal": CHROME}),
        ("Black chrome", {"porcelain": "#2B2B2E", "metal": CHROME})],
       expect=(0.56, 0.96, 0.45), note="back at +z against the wall, rim at 0.85 m, tap on the back rim")
F.item("tv_media_wall", "living",
       ["cab2_media_panel", "cab2_media_console", "cab2_media_pulls", "cab2_tv_bezel", "cab2_tv_screen"],
       [("Walnut", {"wood": WALNUT, "paint": "#E8DEC8", "metal": BRASS, "knob": "#1C1C1E", "glass": "#15181B"}),
        ("White oak", {"wood": OAK, "paint": CREAM, "metal": BLACK, "knob": "#1C1C1E", "glass": "#15181B"}),
        ("Charcoal", {"wood": "#3A3A3D", "paint": "#555559", "metal": CHROME, "knob": "#1C1C1E", "glass": "#15181B"})],
       expect=(1.8, 2.1, 0.45), note="floor item, back at +z; TV stands on the console, plain dark screen")
F.item("chair_office", "office", [(p, (None, None, Rel(-0.0291))) for p in ("cab2_chair_seat", "cab2_chair_frame", "cab2_chair_casters")],
       [("Charcoal", {"fabric": "#44474C", "metal": CHROME, "knob": "#1C1C1E"}),
        ("Navy", {"fabric": NAVY, "metal": BLACK, "knob": "#1C1C1E"}),
        ("Sage", {"fabric": SAGE, "metal": CHROME, "knob": "#1C1C1E"})],
       note="front at -z, seat at 0.47 m, five-star base with casters")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
