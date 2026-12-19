"""Bake the 3 ceiling surface maps (phase 6 task 12) as seamless 512x512 PNGs, numpy only.

Run: bash scripts/blender.sh --background --python art/materials/bake_ceiling.py -- art/out/materials
Writes popcorn_ceiling.png + popcorn_ceiling_n.png, knockdown_ceiling.png + knockdown_ceiling_n.png and
ceiling_stain.png (an RGBA overlay, NOT tileable: one stain per ceiling piece, alpha 0 at the border), and
a contact sheet (--sheet <path>) with both textures tinted by a paint colour and the stain on top.
Same conventions as bake.py: tileable maps are greyscale and light (mean about 0.9) because Roblox
multiplies the part Color with the ColorMap, so any paint colour tints them. The normal maps are OpenGL
style (+Y up). Suggested tile sizes in studs (1 stud = 0.28 m): popcorn 4 (1.12 m), knockdown 6 (1.68 m);
the stain is one 0.9 m patch (about 3 studs) on a ceiling piece.
Not registered in Materials.luau yet: a later step adds the mat() rows once asset ids exist.
"""

from __future__ import annotations

import struct
import sys
import zlib
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bake as b  # noqa: E402

N, XX, YY = b.N, b.XX, b.YY
IDS = ["popcorn_ceiling", "knockdown_ceiling"]
NORMALS = ["popcorn_ceiling", "knockdown_ceiling"]
STRENGTH = {"popcorn_ceiling": 6.0, "knockdown_ceiling": 3.5}
TILE = {"popcorn_ceiling": 4, "knockdown_ceiling": 6}
PAINT = (232, 226, 210)  # ceiling white used for the contact sheet


def bumps(count: int, rmin: int, rmax: int, seed: int) -> np.ndarray:
    """Max of round bumps at random wrapped positions, height 0..1 (hemisphere profile)."""
    r = b.rng(seed)
    h = np.zeros((N, N))
    for _ in range(count):
        cx, cy = r.integers(0, N, 2)
        rad = int(r.integers(rmin, rmax + 1))
        amp = 0.65 + 0.35 * r.random()
        d = np.arange(-rad, rad + 1)
        dx, dy = np.meshgrid(d, d)
        q = 1 - (dx * dx + dy * dy) / float(rad * rad)
        blob = np.sqrt(np.clip(q, 0, 1)) * amp
        ys = (cy + d) % N
        xs = (cx + d) % N
        sub = h[np.ix_(ys, xs)]
        h[np.ix_(ys, xs)] = np.maximum(sub, blob)
    return h


def popcorn_ceiling():
    h = bumps(3600, 4, 7, 301)
    h = np.maximum(h, 0.0)
    fine = b.white(302)
    v = 0.82 + h * 0.14 + (fine - 0.5) * 0.04 + (b.fbm(4, 4, 303) - 0.5) * 0.04
    v = np.clip(v, 0, 0.99)
    return b.grey(v), b.blur(h, 1) + (fine - 0.5) * 0.04


def knockdown_ceiling():
    # splatter knocked flat: big soft plateaus separated by shallow troughs, plus a few fine pits
    base = b.fbm(10, 10, 311, 4)
    blobs = bumps(260, 9, 22, 312)
    n = base * 0.5 + blobs * 0.7
    plateau = np.clip((n - 0.42) * 4.0, 0, 1)
    plateau = plateau * plateau * (3 - 2 * plateau)
    fine = b.white(313)
    pits = (b.pnoise(96, 96, 314) < 0.2).astype(float)
    h = plateau * (0.85 + (b.pnoise(24, 24, 315) - 0.5) * 0.1) - pits * 0.12
    v = 0.84 + plateau * 0.11 + (fine - 0.5) * 0.04 - pits * 0.05
    v = np.clip(v, 0, 0.99)
    return b.grey(v), b.blur(h, 1)


def stain(out: Path) -> np.ndarray:
    """Brown water stain, RGBA: a blotchy disc with a darker rim, a pale fade and a few drip lobes."""
    cx = cy = N / 2
    ang = np.arctan2(YY - cy, XX - cx)
    d = np.hypot(XX - cx, YY - cy)
    r = b.rng(321)
    lobes = sum(r.random() * 0.06 * np.cos(k * ang + r.random() * 6.28) for k in range(2, 7))
    wob = (b.fbm(6, 6, 322) - 0.5) * 0.22
    edge = 0.78 + lobes + wob  # relative radius of the stain edge, 1.0 = half the tile
    rel = d / (N / 2)
    inside = np.clip((edge - rel) / 0.10, 0, 1)  # soft outer edge
    rim = np.exp(-(((rel - (edge - 0.07)) / 0.05) ** 2))  # darker tide line just inside the edge
    centre = np.clip(1 - rel / edge, 0, 1)
    mottle = (b.fbm(9, 9, 323) - 0.5) * 0.3
    a = inside * (0.30 + 0.28 * centre + 0.38 * rim + mottle)
    a = np.clip(a, 0, 0.92)
    fade = np.clip((1 - rel) / 0.08, 0, 1)  # guarantees alpha 0 at the border
    a = a * fade
    tone = np.clip(rim * 0.8 + (1 - centre) * 0.3, 0, 1)
    col = np.array([0.62, 0.46, 0.22]) * (1 - tone[..., None]) + np.array([0.42, 0.28, 0.12]) * tone[..., None]
    rgba = np.concatenate([col, a[..., None]], axis=2)
    write_rgba(out, rgba)
    return rgba


def write_rgba(path: Path, rgba: np.ndarray) -> None:
    a = (np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = a.shape
    raw = b"".join(b"\x00" + a[y].tobytes() for y in range(h))

    def chunk(tag: bytes, data: bytes) -> bytes:
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def sheet(maps, normals, rgba, out: Path) -> None:
    sw, label, gap = 256, 22, 8
    tint = np.array(PAINT) / 255.0
    cells = []
    for m in IDS:
        cells.append((m, np.tile(maps[m] * tint, (2, 2, 1))))
        cells.append((m + "_n", np.tile(normals[m], (2, 2, 1))))
    base = np.tile(maps["knockdown_ceiling"] * tint, (2, 2, 1))
    big = np.zeros((2 * N, 2 * N, 4))
    big[N // 2 : N // 2 + N, N // 2 : N // 2 + N] = rgba
    al = big[..., 3:4]
    cells.append(("ceiling_stain_on_knockdown", base * (1 - al) + big[..., :3] * al))
    cols = 3
    rows = (len(cells) + cols - 1) // cols
    img = np.full((gap + rows * (sw + label + gap), gap + cols * (sw + gap), 3), 0.55)
    for i, (name, t) in enumerate(cells):
        k = t.shape[0] // sw
        small = t.reshape(sw, k, sw, k, 3).mean(axis=(1, 3))
        x = gap + (i % cols) * (sw + gap)
        y = gap + (i // cols) * (sw + label + gap)
        img[y + label : y + label + sw, x : x + sw] = small
        img[y : y + label, x : x + sw] = 0.9
        b.draw_text(img, x + 4, y + 4, name, 2)
    out.parent.mkdir(parents=True, exist_ok=True)
    b.write_png(out, img)


BAKERS = {i: globals()[i] for i in IDS}


def main() -> int:
    argv = sys.argv
    args = argv[argv.index("--") + 1 :] if "--" in argv else argv[1:]
    out = Path(args[0] if args and not args[0].startswith("--") else "art/out/materials")
    sheet_path = Path(args[args.index("--sheet") + 1]) if "--sheet" in args else None
    out.mkdir(parents=True, exist_ok=True)
    maps, normals = {}, {}
    for mid in IDS:
        color, height = BAKERS[mid]()
        maps[mid] = color
        b.write_png(out / f"{mid}.png", color)
        normals[mid] = b.normal_from_height(height, STRENGTH[mid])
        b.write_png(out / f"{mid}_n.png", normals[mid])
        print(f"{mid:18} mean {color.mean():.2f} seam {b.seam_ratio(color):.2f} +normal")
    rgba = stain(out / "ceiling_stain.png")
    print(f"ceiling_stain      alpha max {rgba[..., 3].max():.2f} border alpha {rgba[0, :, 3].max():.2f}")
    if sheet_path:
        sheet(maps, normals, rgba, sheet_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
