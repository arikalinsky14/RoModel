"""Bake the 16 RoModel surface materials as seamless 512x512 PNGs (numpy only, no PIL).

Run: bash scripts/blender.sh --background --python art/materials/bake.py -- art/out/materials
Writes <id>.png (colour map), <id>_n.png for a few materials (normal map, OpenGL style, +Y up),
and preview.png (each colour map tiled 2x2 on a swatch, name drawn in; dev sheet only).

Colour maps meant to be tinted are greyscale, light (about 0.55 to 0.97), because Roblox multiplies
the part Color with the ColorMap. Granite and butcher_block have fixed colour. Everything is built
from periodic noise and integer cell layouts, so every map tiles without a seam.
"""

from __future__ import annotations

import struct
import sys
import zlib
from pathlib import Path

import numpy as np

N = 512
NORMALS = ["tile_ceramic", "tile_mosaic", "plank_oak", "plank_grey", "carpet_oatmeal", "carpet_berber"]
IDS = [
    "tile_ceramic", "tile_mosaic", "plank_oak", "plank_grey", "laminate_wood", "carpet_oatmeal",
    "carpet_berber", "vinyl_sheet", "wallpaper_stripe", "wallpaper_floral", "quartz", "granite",
    "butcher_block", "wood_grain", "fabric_weave", "porcelain",
]  # fmt: skip

YY, XX = np.mgrid[0:N, 0:N]


# ---------- helpers ----------


def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def pnoise(fx: int, fy: int, seed: int) -> np.ndarray:
    """Periodic smooth value noise in 0..1 with fx by fy lattice cells over the tile."""
    g = rng(seed).random((fy, fx))
    u = XX / N * fx
    v = YY / N * fy
    i0 = np.floor(u).astype(int)
    j0 = np.floor(v).astype(int)
    a = u - i0
    b = v - j0
    a = a * a * (3 - 2 * a)
    b = b * b * (3 - 2 * b)
    i1 = (i0 + 1) % fx
    j1 = (j0 + 1) % fy
    i0 %= fx
    j0 %= fy
    top = g[j0, i0] * (1 - a) + g[j0, i1] * a
    bot = g[j1, i0] * (1 - a) + g[j1, i1] * a
    return top * (1 - b) + bot * b


def fbm(fx: int, fy: int, seed: int, octaves: int = 3) -> np.ndarray:
    out = np.zeros((N, N))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += amp * pnoise(fx * 2**o, fy * 2**o, seed + o * 17)
        tot += amp
        amp *= 0.5
    return out / tot


def white(seed: int) -> np.ndarray:
    return rng(seed).random((N, N))


def blur(a: np.ndarray, r: int) -> np.ndarray:
    """Periodic box blur, applied twice for a soft falloff."""
    for _ in range(2):
        for axis in (0, 1):
            acc = np.zeros_like(a)
            for s in range(-r, r + 1):
                acc += np.roll(a, s, axis=axis)
            a = acc / (2 * r + 1)
    return a


def grey(v: np.ndarray) -> np.ndarray:
    return np.repeat(np.clip(v, 0, 1)[:, :, None], 3, axis=2)


def normal_from_height(h: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    # image y grows downward, OpenGL green points up, so +dy height gradient tilts green negative
    nx, ny, nz = -dx * strength, dy * strength, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    out = np.stack([nx / ln, ny / ln, nz / ln], axis=2) * 0.5 + 0.5
    return out


def grid_cells(cell: int):
    """Returns (cell column, cell row, x in cell, y in cell)."""
    return XX // cell, YY // cell, XX % cell, YY % cell


# ---------- materials: each returns (colour HxWx3 0..1, height or None) ----------


def tile_ceramic():
    cell, grout = 128, 5
    cx, cy, px, py = grid_cells(cell)
    # shift so grout lines sit on the seam and wrap cleanly
    inside = (px >= grout // 2 + 1) & (px < cell - grout // 2) & (py >= grout // 2 + 1) & (py < cell - grout // 2)
    shade = rng(1).random((4, 4))[cy, cx] * 0.05
    v = 0.95 - shade + (fbm(6, 6, 3) - 0.5) * 0.03
    col = np.where(inside, v, 0.6 + (fbm(40, 40, 5) - 0.5) * 0.06)
    h = blur(inside.astype(float), 2)
    return grey(col), h


def tile_mosaic():
    cell, grout = 32, 3
    cx, cy, px, py = grid_cells(cell)
    inside = (px >= 2) & (px < cell - 1) & (py >= 2) & (py < cell - 1)
    shade = rng(2).random((16, 16))[cy, cx] * 0.12
    v = 0.93 - shade + (white(4) - 0.5) * 0.015
    col = np.where(inside, v, 0.58)
    h = blur(inside.astype(float), 1)
    return grey(col), h


def planks(rows: int, seed: int, base: float, contrast: float, grain_f: int, gap: int = 3):
    ph = N // rows
    row = YY // ph
    yin = YY % ph
    r = rng(seed)
    offs = (r.random(rows) * N).astype(int)
    tone = r.random((rows, 2)) * 0.12
    xs = (XX + offs[row]) % N
    joint = xs < gap  # one butt joint per plank row, rows are offset from each other
    seg = (xs >= N // 2).astype(int)  # two boards per row: tone differs per half
    edge = (yin < gap) | joint | (np.abs(xs - N // 2) < gap // 2 + 1)
    # grain: noise stretched along x, phase differs per row
    gx = fbm(2, 48, seed + 5, 3)
    gx2 = np.roll(gx, 97, axis=1)
    g = np.where(row % 2 == 0, gx, gx2)
    fine = pnoise(4, 160, seed + 9)
    v = base - tone[row, seg] + (g - 0.5) * contrast + (fine - 0.5) * contrast * 0.5
    col = np.where(edge, 0.45, v)
    h = blur((~edge).astype(float), 1) + (g - 0.5) * 0.08
    return grey(col), h


def plank_oak():
    return planks(4, 11, 0.86, 0.22, 48)


def plank_grey():
    return planks(4, 21, 0.80, 0.08, 24)


def laminate_wood():
    c, _ = planks(4, 31, 0.88, 0.14, 64, gap=2)
    return c, None


def carpet_oatmeal():
    n = white(41)
    v = 0.84 + (blur(n, 1) - 0.5) * 0.7 + (n - 0.5) * 0.18 + (fbm(5, 5, 43) - 0.5) * 0.06
    return grey(v), blur(n, 1) * 0.9 + n * 0.3


def carpet_berber():
    # looped yarn: small bumps from thresholded smooth noise, many tight lumps
    n = pnoise(128, 128, 51)
    m = pnoise(64, 64, 53)
    loops = np.clip(np.abs(n - 0.5) * 2.2 + (m - 0.5) * 0.4, 0, 1)
    v = 0.60 + loops * 0.34 + (white(55) - 0.5) * 0.05
    return grey(v), loops


def vinyl_sheet():
    r = white(61)
    v = 0.94 + (fbm(3, 3, 62) - 0.5) * 0.03
    flecks = r > 0.985
    dark = (white(63) > 0.985) & ~flecks
    v = np.where(flecks, 0.78, v)
    v = np.where(dark, 0.68, v)
    return grey(blur(v, 0) if False else v), None


def wallpaper_stripe():
    w = 32
    xi = XX % (w * 2)
    band = xi < w
    v = np.where(band, 0.95, 0.82)
    v = np.where((xi == w) | (xi == 0), 0.74, v)  # thin edge line
    # soft pin stripe inside each light band
    v = np.where((xi == w // 2), 0.88, v)
    v += (white(71) - 0.5) * 0.02 + (fbm(8, 8, 72) - 0.5) * 0.02
    return grey(v), None


def wallpaper_floral():
    cell = 128
    bg = 0.95 + (white(81) - 0.5) * 0.015
    v = bg.copy()
    r = rng(82)
    # half-drop repeat: flowers at cell centres, offset ones at cell corners
    for oy, ox in ((0.5, 0.5), (0.0, 0.0), (1.0, 0.0), (0.0, 1.0), (1.0, 1.0)):
        cxp, cyp = ox * cell, oy * cell
        for ty in range(-1, N // cell + 1):
            for tx in range(-1, N // cell + 1):
                x0 = cxp + tx * cell
                y0 = cyp + ty * cell
                dx = (XX - x0 + N / 2) % N - N / 2
                dy = (YY - y0 + N / 2) % N - N / 2
                d = np.hypot(dx, dy)
                ang = np.arctan2(dy, dx)
                petal = 0.5 + 0.5 * np.cos(5 * ang)
                rad = 13 + 15 * petal
                flower = d < rad
                core = d < 7
                v = np.where(flower, 0.72, v)
                v = np.where(core, 0.55, v)
    # small leaf dots between flowers on the quarter points
    for oy, ox in ((0.0, 0.5), (0.5, 0.0), (1.0, 0.5), (0.5, 1.0)):
        dx = (XX - ox * cell + cell / 2) % cell - cell / 2
        dy = (YY - oy * cell + cell / 2) % cell - cell / 2
        leaf = np.hypot(dx, dy) < 4
        v = np.where(leaf, 0.80, v)
    _ = r
    return grey(v), None


def quartz():
    r = white(91)
    v = 0.93 + (fbm(4, 4, 92) - 0.5) * 0.04 + (r - 0.5) * 0.03
    v = np.where(white(93) > 0.992, 0.8, v)
    v = np.where(white(94) > 0.992, 1.0, v)
    return grey(v), None


def granite():
    base = np.array([0.46, 0.43, 0.41])
    v = np.zeros((N, N, 3)) + base
    n1 = white(101)
    n2 = white(102)
    n3 = white(103)
    soft = (fbm(10, 10, 104) - 0.5) * 0.05
    v += soft[:, :, None]
    dark = blur(n1, 1) < 0.40
    light = blur(n2, 1) > 0.60
    tan = blur(n3, 1) > 0.62
    v = np.where(dark[:, :, None], np.array([0.16, 0.15, 0.15]), v)
    v = np.where(light[:, :, None], np.array([0.72, 0.70, 0.67]), v)
    v = np.where(tan[:, :, None], np.array([0.60, 0.48, 0.40]), v)
    return np.clip(v, 0, 1), None


def butcher_block():
    w = 32
    col_idx = XX // w
    r = rng(111)
    tone = r.random(N // w) * 0.22
    shift = (r.random(N // w) * N).astype(int)
    ys = (YY + shift[col_idx]) % N
    grain = pnoise(8, 6, 112)
    g = grain[ys, XX]
    fine = pnoise(96, 3, 113)[ys, XX]
    t = 0.80 - tone[col_idx] + (g - 0.5) * 0.12 + (fine - 0.5) * 0.08
    honey = np.array([1.0, 0.76, 0.46])
    v = t[:, :, None] * honey
    seam = (XX % w) < 1
    v = np.where(seam[:, :, None], v * 0.62, v)
    return np.clip(v, 0, 1), None


def wood_grain():
    g = fbm(2, 56, 121, 3)
    ring = np.sin((YY / N * 9 + g * 3.0) * 2 * np.pi) * 0.5 + 0.5
    fine = pnoise(6, 200, 123)
    v = 0.84 + (ring - 0.5) * 0.12 + (fine - 0.5) * 0.10 + (g - 0.5) * 0.10
    return grey(v), None


def fabric_weave():
    p = 8
    u = np.sin(XX / p * 2 * np.pi)
    w = np.sin(YY / p * 2 * np.pi)
    over = ((XX // (p // 2) + YY // (p // 2)) % 2) == 0
    thread = np.where(over, 0.5 + 0.5 * u, 0.5 + 0.5 * w)
    v = 0.78 + thread * 0.14 + (white(131) - 0.5) * 0.05 + (fbm(6, 6, 132) - 0.5) * 0.04
    return grey(v), None


def porcelain():
    v = 0.97 + (fbm(3, 3, 141) - 0.5) * 0.02 + (white(142) - 0.5) * 0.008
    return grey(v), None


BAKERS = {i: globals()[i] for i in IDS}


# ---------- output ----------


def write_png(path: Path, rgb: np.ndarray) -> None:
    a = (np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = a.shape
    raw = b"".join(b"\x00" + a[y].tobytes() for y in range(h))

    def chunk(tag: bytes, data: bytes) -> bytes:
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def seam_ratio(c: np.ndarray) -> float:
    """Wrap-around edge step divided by the typical neighbour step (about 1 when seamless)."""
    g = c.mean(axis=2)
    wrap = np.abs(g[:, 0] - g[:, -1]).mean() + np.abs(g[0, :] - g[-1, :]).mean()
    inner = np.abs(g[:, 1:] - g[:, :-1]).mean() + np.abs(g[1:, :] - g[:-1, :]).mean()
    return float(wrap / max(inner, 1e-9))


FONT = {
    "A": "01110 10001 10001 11111 10001 10001 10001", "B": "11110 10001 10001 11110 10001 10001 11110",
    "C": "01111 10000 10000 10000 10000 10000 01111", "D": "11110 10001 10001 10001 10001 10001 11110",
    "E": "11111 10000 10000 11110 10000 10000 11111", "F": "11111 10000 10000 11110 10000 10000 10000",
    "G": "01111 10000 10000 10011 10001 10001 01111", "H": "10001 10001 10001 11111 10001 10001 10001",
    "I": "11111 00100 00100 00100 00100 00100 11111", "J": "00111 00010 00010 00010 00010 10010 01100",
    "K": "10001 10010 10100 11000 10100 10010 10001", "L": "10000 10000 10000 10000 10000 10000 11111",
    "M": "10001 11011 10101 10101 10001 10001 10001", "N": "10001 11001 10101 10011 10001 10001 10001",
    "O": "01110 10001 10001 10001 10001 10001 01110", "P": "11110 10001 10001 11110 10000 10000 10000",
    "Q": "01110 10001 10001 10001 10101 10010 01101", "R": "11110 10001 10001 11110 10100 10010 10001",
    "S": "01111 10000 10000 01110 00001 00001 11110", "T": "11111 00100 00100 00100 00100 00100 00100",
    "U": "10001 10001 10001 10001 10001 10001 01110", "V": "10001 10001 10001 10001 10001 01010 00100",
    "W": "10001 10001 10001 10101 10101 11011 10001", "X": "10001 10001 01010 00100 01010 10001 10001",
    "Y": "10001 10001 01010 00100 00100 00100 00100", "Z": "11111 00001 00010 00100 01000 10000 11111",
    "_": "00000 00000 00000 00000 00000 00000 11111",
}  # fmt: skip


def draw_text(img: np.ndarray, x: int, y: int, text: str, scale: int = 2) -> None:
    for ch in text.upper():
        rows = FONT.get(ch)
        if rows:
            for ry, line in enumerate(rows.split()):
                for rx, bit in enumerate(line):
                    if bit == "1":
                        img[y + ry * scale : y + (ry + 1) * scale, x + rx * scale : x + (rx + 1) * scale] = 0.05
        x += 6 * scale


def preview(maps: dict[str, np.ndarray], out: Path) -> None:
    sw, label, gap, cols = 256, 22, 8, 4
    rows = (len(IDS) + cols - 1) // cols
    W = cols * (sw + gap) + gap
    H = rows * (sw + label + gap) + gap
    sheet = np.full((H, W, 3), 0.55)
    for i, mid in enumerate(IDS):
        t = maps[mid]
        two = np.tile(t, (2, 2, 1))  # 1024 square, 2x2 tiles
        small = two.reshape(sw, 1024 // sw, sw, 1024 // sw, 3).mean(axis=(1, 3))
        x = gap + (i % cols) * (sw + gap)
        y = gap + (i // cols) * (sw + label + gap)
        sheet[y + label : y + label + sw, x : x + sw] = small
        sheet[y : y + label, x : x + sw] = 0.9
        draw_text(sheet, x + 4, y + 4, mid, 2)
    write_png(out, sheet)


def main() -> int:
    argv = sys.argv
    args = argv[argv.index("--") + 1 :] if "--" in argv else argv[1:]
    out = Path(args[0] if args else "art/out/materials")
    out.mkdir(parents=True, exist_ok=True)
    maps: dict[str, np.ndarray] = {}
    for mid in IDS:
        color, height = BAKERS[mid]()
        maps[mid] = color
        write_png(out / f"{mid}.png", color)
        extra = ""
        if mid in NORMALS and height is not None:
            strength = {"carpet_oatmeal": 3.0, "carpet_berber": 4.0}.get(mid, 6.0)
            write_png(out / f"{mid}_n.png", normal_from_height(height, strength))
            extra = " +normal"
        print(f"{mid:18} mean {color.mean():.2f} seam {seam_ratio(color):.2f}{extra}")
    preview(maps, out / "preview.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
