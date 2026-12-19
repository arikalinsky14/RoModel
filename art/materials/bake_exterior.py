"""Bake the 7 exterior surface materials (phase 5 task 12) as seamless 512x512 PNGs, numpy only.

Run: bash scripts/blender.sh --background --python art/materials/bake_exterior.py -- art/out/materials
Writes <id>.png for all, <id>_n.png for siding_vinyl and shingle_asphalt, and a contact sheet
(--sheet <path>) of every new map on swatches tinted with the HouseBuilder part colour.
Same conventions as bake.py: greyscale, light, tinted by the part Color, periodic noise only.
Not registered in Materials.luau yet: a later step adds the mat() rows once asset ids exist.
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake as b  # noqa: E402

N, XX, YY = b.N, b.XX, b.YY
IDS = [
    "siding_vinyl", "shingle_asphalt", "lawn_grass", "concrete_drive", "asphalt_street", "fence_cedar",
    "deck_boards",
]  # fmt: skip
NORMALS = ["siding_vinyl", "shingle_asphalt"]
# studs per tile, part colour (HouseBuilder), for the contact sheet and the report
TILE = {"siding_vinyl": 6, "shingle_asphalt": 6, "lawn_grass": 8, "concrete_drive": 10, "asphalt_street": 12,
        "fence_cedar": 8, "deck_boards": 8}  # fmt: skip
TINT = {"siding_vinyl": (205, 196, 176), "shingle_asphalt": (86, 78, 74), "lawn_grass": (104, 138, 78),
        "concrete_drive": (176, 174, 168), "asphalt_street": (68, 68, 72), "fence_cedar": (150, 112, 78),
        "deck_boards": (140, 104, 72)}  # fmt: skip


def siding_vinyl():
    laps, ph = 16, 32  # 16 laps per tile, about 0.105 m each at 6 studs per tile
    row = YY // ph
    y = (YY % ph) / ph  # 0 top of lap, 1 bottom
    tone = b.rng(201).random(laps) * 0.03
    grain = b.pnoise(3, 96, 202)  # faint embossed wood grain along the lap
    grain = np.where(row % 2 == 0, grain, np.roll(grain, 131, axis=1))
    v = 0.93 - tone[row] + (grain - 0.5) * 0.04 + (b.fbm(4, 4, 203) - 0.5) * 0.03
    v = v - np.clip((y - 0.55) / 0.45, 0, 1) * 0.07  # lap curves away from the light
    shadow = YY % ph >= ph - 3  # shadow line under the lap above the next one
    v = np.where(shadow, v * 0.62, v)
    v = np.where(YY % ph == 0, v * 0.9, v)
    # height: lap face leans out toward the bottom, then drops into the next lap
    h = np.where(shadow, 0.0, 0.55 + 0.45 * y) + (grain - 0.5) * 0.04
    return b.grey(v), h


def shingle_asphalt():
    courses, tabs = 8, 8
    ph, tw = N // courses, N // tabs
    row = YY // ph
    xs = (XX + np.where(row % 2 == 0, 0, tw // 2)) % N  # alternate courses offset half a tab
    tab = xs // tw
    r = b.rng(211).random((courses, tabs))
    gran = b.white(212)
    soft = b.blur(gran, 1)
    wear = b.fbm(5, 5, 213)
    v = 0.78 - r[row, tab] * 0.16 + (gran - 0.5) * 0.14 + (soft - 0.5) * 0.18 + (wear - 0.5) * 0.12
    y = YY % ph
    slot = ((xs % tw) < 3) & (y < ph - 6)  # cutout between tabs
    shade = y >= ph - 5  # lower butt edge is thick and casts a shadow on the course below
    v = np.where(slot, 0.30, v)
    v = np.where(y < 5, v * 0.78, v)  # top of a course sits in the shadow of the one above
    v = np.where(shade, v * 1.05, v)
    h = np.where(slot, 0.0, 0.7) + np.where(y < 5, -0.25, 0) + (soft - 0.5) * 0.2
    return b.grey(v), b.blur(h, 1)


def lawn_grass():
    g = b.white(221)
    blades = b.pnoise(160, 160, 222)
    lean = b.pnoise(96, 24, 223)  # short streaks of lying grass
    patch = b.fbm(4, 4, 224)
    v = 0.80 + (patch - 0.5) * 0.18 + (blades - 0.5) * 0.20 + (lean - 0.5) * 0.12 + (g - 0.5) * 0.10
    v = np.where(b.white(225) > 0.992, v + 0.1, v)  # a few pale blades
    return b.grey(v), None


def concrete_drive():
    # one panel per tile: the control joint groove runs along the tile edge so neighbours form a 10 stud slab grid
    d = np.minimum(np.minimum(XX, N - 1 - XX), np.minimum(YY, N - 1 - YY))
    joint = d < 3
    edge = (d >= 3) & (d < 7)  # troweled edge a little darker next to the groove
    broom = b.pnoise(2, 220, 231)  # fine broom marks across the slab
    v = 0.86 + (b.fbm(3, 3, 232) - 0.5) * 0.10 + (b.fbm(14, 14, 233) - 0.5) * 0.05
    v += (broom - 0.5) * 0.05 + (b.white(234) - 0.5) * 0.04
    v = np.where(b.white(235) > 0.99, v - 0.10, v)  # aggregate specks
    v = np.where(edge, v - 0.04, v)
    v = np.where(joint, 0.42, v)
    h = np.where(joint, 0.0, 0.8) + (broom - 0.5) * 0.04
    return b.grey(v), b.blur(h, 1)


def asphalt_street():
    stone = b.white(241)
    soft = b.blur(stone, 1)
    v = 0.80 + (b.fbm(3, 3, 242) - 0.5) * 0.12 + (b.fbm(18, 18, 243) - 0.5) * 0.06
    v += (stone - 0.5) * 0.10 + (soft - 0.5) * 0.22
    v = np.where(b.white(244) > 0.994, 0.98, v)  # pale aggregate
    return b.grey(v), None


def boards(seed: int, count: int, vertical: bool, base: float, contrast: float, gap: int = 2, joints: bool = False):
    """Boards of N/count px. vertical: boards run up and down (fence); else along x (deck)."""
    bw = N // count
    u = XX if vertical else YY  # across the board
    along = YY if vertical else XX
    idx = u // bw
    r = b.rng(seed)
    tone = r.random(count) * 0.16
    shift = (r.random(count) * N).astype(int)
    a = (along + shift[idx]) % N
    # grain noise is periodic in both axes, so index it directly
    gs = b.pnoise(56, 2, seed + 1)[a % N, u] if vertical else b.pnoise(2, 56, seed + 1)[u, a % N]
    gs2 = b.pnoise(6, 160, seed + 2)[a % N, u] if vertical else b.pnoise(160, 6, seed + 2)[u, a % N]
    v = base - tone[idx] + (gs - 0.5) * contrast + (gs2 - 0.5) * contrast * 0.5
    edge = (u % bw) < gap
    if joints:
        jx = (a < gap + 1) & ~edge
        edge = edge | jx
    v = np.where(edge, 0.30, v)
    h = b.blur((~edge).astype(float), 1) + (gs - 0.5) * 0.06
    return b.grey(v), h


def fence_cedar():
    c, _ = boards(251, 16, True, 0.88, 0.20, gap=2)
    return c, None


def deck_boards():
    c, _ = boards(261, 16, False, 0.86, 0.16, gap=3, joints=True)
    return c, None


BAKERS = {i: globals()[i] for i in IDS}
STRENGTH = {"siding_vinyl": 5.0, "shingle_asphalt": 5.0}


def sheet(maps: dict[str, np.ndarray], normals: dict[str, np.ndarray], out: Path) -> None:
    sw, label, gap, cols = 256, 22, 8, 4
    cells = [(m, maps[m] * (np.array(TINT[m]) / 255.0)) for m in IDS]
    cells += [(m + "_n", normals[m]) for m in NORMALS]
    rows = (len(cells) + cols - 1) // cols
    img = np.full((gap + rows * (sw + label + gap), gap + cols * (sw + gap), 3), 0.55)
    for i, (name, t) in enumerate(cells):
        small = t.reshape(sw, N // sw, sw, N // sw, 3).mean(axis=(1, 3))
        x = gap + (i % cols) * (sw + gap)
        y = gap + (i // cols) * (sw + label + gap)
        img[y + label : y + label + sw, x : x + sw] = small
        img[y : y + label, x : x + sw] = 0.9
        b.draw_text(img, x + 4, y + 4, name, 2)
    out.parent.mkdir(parents=True, exist_ok=True)
    b.write_png(out, img)


def main() -> int:
    argv = sys.argv
    args = argv[argv.index("--") + 1 :] if "--" in argv else argv[1:]
    out = Path(args[0] if args else "art/out/materials")
    sheet_path = Path(args[args.index("--sheet") + 1]) if "--sheet" in args else None
    out.mkdir(parents=True, exist_ok=True)
    maps: dict[str, np.ndarray] = {}
    normals: dict[str, np.ndarray] = {}
    for mid in IDS:
        color, height = BAKERS[mid]()
        maps[mid] = color
        b.write_png(out / f"{mid}.png", color)
        extra = ""
        if mid in NORMALS:
            normals[mid] = b.normal_from_height(height, STRENGTH[mid])
            b.write_png(out / f"{mid}_n.png", normals[mid])
            extra = " +normal"
        print(f"{mid:16} mean {color.mean():.2f} seam {b.seam_ratio(color):.2f}{extra}")
    if sheet_path:
        sheet(maps, normals, sheet_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
