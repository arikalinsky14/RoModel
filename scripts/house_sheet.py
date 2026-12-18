#!/usr/bin/env python3
"""Draws the 1994 house shell as a top-down plan sheet (phase 5 task 3a).

Usage: python3 scripts/house_sheet.py [out.png] [dump.json]
Without a dump path it runs `lune run scripts/dump_house`. North is up, the street is at the bottom.
"""
import json
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

OUT_DEFAULT = "/mnt/project-files/phase5/house-layout.png"
S = 60  # pixels per metre
EXT_T = 0.12  # exterior wall thickness, metres

FILL = {
    "kitchen": "#F3DDA6", "dining": "#F3DDA6",
    "living": "#CFE5C2", "entry": "#EBCDB0",
    "bath": "#BFDDEA", "hall": "#D5E6EE", "ensuite": "#BFDDEA",
    "bed_main": "#D9CCE8", "bed_2": "#E6DDF0", "bed_3": "#E6DDF0",
    "closet_main": "#C8B8DC", "laundry": "#D3D6C8", "hall_main": "#D5E6EE",
}
WALL = "#2B2B2B"
BEARING = "#A31F1F"
BG = "#FBFAF6"
THRESH = "#F4EFE6"


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    for d in ("/usr/share/fonts/truetype/dejavu/", ""):
        try:
            return ImageFont.truetype(d + name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def load(dump_path):
    if dump_path:
        with open(dump_path) as f:
            return json.load(f)
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = subprocess.run(["lune", "run", "scripts/dump_house"], cwd=root, capture_output=True, text=True, check=True)
    return json.loads(out.stdout)


def main():
    out_path = sys.argv[1] if len(sys.argv) > 1 else OUT_DEFAULT
    data = load(sys.argv[2] if len(sys.argv) > 2 else None)
    G = data["grid"]
    h = data["house"]
    W, H = h["cells"]["x"], h["cells"]["z"]
    lot = h["lot"]
    garage, deck = lot["garage"], lot["deck"]

    zmin = garage["z"] - 0.9
    zmax = H * G + deck["d"] + 0.9
    margin_x, top, bottom = 90, 110, 190
    img_w = int((W * G) * S + 2 * margin_x)
    img_h = int((zmax - zmin) * S + top + bottom)
    img = Image.new("RGB", (img_w, img_h), BG)
    d = ImageDraw.Draw(img)

    def px(x, z):
        return (margin_x + x * S, top + (zmax - z) * S)

    def rect_px(x0, z0, x1, z1):
        a = px(x0, z1)
        b = px(x1, z0)
        return [a[0], a[1], b[0], b[1]]

    def cell_rect(x0, z0, x1, z1):  # inclusive cells
        return rect_px(x0 * G, z0 * G, (x1 + 1) * G, (z1 + 1) * G)

    # room fills
    room_of = {}
    bbox = {}
    for r in data["rooms"]:
        for q in r["rects"]:
            d.rectangle(cell_rect(q["x0"], q["z0"], q["x1"], q["z1"]), fill=FILL.get(r["id"], "#DDDDDD"))
            for z in range(q["z0"], q["z1"] + 1):
                for x in range(q["x0"], q["x1"] + 1):
                    room_of[(x, z)] = r["id"]
        xs0 = min(q["x0"] for q in r["rects"]); xs1 = max(q["x1"] for q in r["rects"])
        zs0 = min(q["z0"] for q in r["rects"]); zs1 = max(q["z1"] for q in r["rects"])
        bbox[r["id"]] = (xs0, zs0, xs1, zs1, r["cells"])

    # lot features first (hatched), then the house on top
    def hatch(rc, label, sub):
        x0, z0, w, dd = rc["x"], rc["z"], rc["w"], rc["d"]
        box = rect_px(x0, z0, x0 + w, z0 + dd)
        bx0, by0, bx1, by1 = [int(v) for v in box]
        layer = Image.new("RGBA", (bx1 - bx0 + 1, by1 - by0 + 1), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        step = 14
        for k in range(-(by1 - by0), bx1 - bx0 + step, step):
            ld.line([(k, 0), (k + (by1 - by0), by1 - by0)], fill=(120, 120, 120, 255), width=1)
        img.paste(layer, (bx0, by0), layer)
        d.rectangle(box, outline="#555555", width=2)
        d.text(((bx0 + bx1) / 2, (by0 + by1) / 2 - 9), label, font=font(15, True), fill="#333333", anchor="mm")
        d.text(((bx0 + bx1) / 2, (by0 + by1) / 2 + 9), sub, font=font(13), fill="#333333", anchor="mm")

    hatch(garage, "Two car garage", "%.1f x %.1f m" % (garage["w"], garage["d"]))
    hatch(deck, "Back deck", "%.1f x %.1f m" % (deck["w"], deck["d"]))

    # redraw room fills over the hatch bleed (deck/garage touch the house wall only)
    for r in data["rooms"]:
        for q in r["rects"]:
            d.rectangle(cell_rect(q["x0"], q["z0"], q["x1"], q["z1"]), fill=FILL.get(r["id"], "#DDDDDD"))

    # interior walls
    runs = {r["id"]: r for r in h["runs"]}
    wall_cells = {}
    for r in h["runs"]:
        for z in range(r["a"]["z"], r["b"]["z"] + 1):
            for x in range(r["a"]["x"], r["b"]["x"] + 1):
                wall_cells[(x, z)] = r
    door_cells = set()
    for dr in h["doors"]:
        r = runs[dr["run"]]
        horizontal = r["a"]["z"] == r["b"]["z"]
        for i in range(dr["at"], dr["at"] + dr["width"]):
            door_cells.add((r["a"]["x"] + i, r["a"]["z"]) if horizontal else (r["a"]["x"], r["a"]["z"] + i))
    for (x, z), r in wall_cells.items():
        if (x, z) in door_cells:
            d.rectangle(cell_rect(x, z, x, z), fill=THRESH)
        else:
            d.rectangle(cell_rect(x, z, x, z), fill=BEARING if r.get("loadBearing") else WALL)

    # door leaves and arcs
    swing_into = {
        "d_bath_hall": "bath", "d_bed2_hall": "bed_2", "d_hall_bed3": "bed_3",
        "d_hall_main_closet": "closet_main", "d_hall_main_ensuite": "ensuite", "d_hall_main_bed_main": "bed_main",
        "d_entry_hall_main": "hall_main", "d_hall_main_laundry": "laundry", "d_hall_main_kitchen": "kitchen", "d_hall_living": "living",
    }
    for dr in h["doors"]:
        r = runs[dr["run"]]
        horizontal = r["a"]["z"] == r["b"]["z"]
        x0 = r["a"]["x"] + (dr["at"] if horizontal else 0)
        z0 = r["a"]["z"] + (0 if horizontal else dr["at"])
        wm = dr["width"] * G
        if horizontal:
            sides = {"s": room_of.get((x0, z0 - 1)), "n": room_of.get((x0, z0 + 1))}
        else:
            sides = {"w": room_of.get((x0 - 1, z0)), "e": room_of.get((x0 + 1, z0))}
        if dr["width"] >= 8:  # cased opening: jambs only
            for t in (0, dr["width"]):
                if horizontal:
                    p = px((x0 + t) * G, z0 * G); q = px((x0 + t) * G, (z0 + 1) * G)
                else:
                    p = px(x0 * G, (z0 + t) * G); q = px((x0 + 1) * G, (z0 + t) * G)
                d.line([p, q], fill=WALL, width=3)
            continue
        want = swing_into.get(dr["id"])
        pick = None
        for k, rid in sides.items():
            if rid == want:
                pick = k
        if pick is None:
            pick = min(sides, key=lambda k: bbox[sides[k]][4] if sides[k] in bbox else 1e9)
        leaf = "#7A5A2A"
        if horizontal:
            hx, hy = px(x0 * G, z0 * G + G / 2)
            L = wm * S
            if pick == "n":
                d.line([(hx, hy), (hx, hy - L)], fill=leaf, width=2)
                d.arc([hx - L, hy - L, hx + L, hy + L], 270, 360, fill=leaf, width=1)
            else:
                d.line([(hx, hy), (hx, hy + L)], fill=leaf, width=2)
                d.arc([hx - L, hy - L, hx + L, hy + L], 0, 90, fill=leaf, width=1)
        else:
            hx, hy = px(x0 * G + G / 2, z0 * G)
            L = wm * S
            if pick == "e":
                d.line([(hx, hy), (hx + L, hy)], fill=leaf, width=2)
                d.arc([hx - L, hy - L, hx + L, hy + L], 270, 360, fill=leaf, width=1)
            else:
                d.line([(hx, hy), (hx - L, hy)], fill=leaf, width=2)
                d.arc([hx - L, hy - L, hx + L, hy + L], 180, 270, fill=leaf, width=1)

    # exterior wall bands
    t = EXT_T
    bands = [
        (-t, -t, W * G + t, 0), (-t, H * G, W * G + t, H * G + t),
        (-t, 0, 0, H * G), (W * G, 0, W * G + t, H * G),
    ]
    for b in bands:
        d.rectangle(rect_px(*b), fill=WALL)
    for w in h["exterior"]:
        ax, az, bx, bz = w["a"]["x"], w["a"]["z"], w["b"]["x"], w["b"]["z"]
        ln = math.hypot(bx - ax, bz - az)
        ux, uz = (bx - ax) / ln, (bz - az) / ln
        nx, nz = w["normal"]["x"], w["normal"]["z"]
        for o in w.get("openings", []):
            cx, cz = ax + ux * o["along"], az + uz * o["along"]
            hw = o["width"] / 2
            p0 = (cx - ux * hw, cz - uz * hw)
            p1 = (cx + ux * hw, cz + uz * hw)
            corners = [p0, p1, (p1[0] + nx * t, p1[1] + nz * t), (p0[0] + nx * t, p0[1] + nz * t)]
            d.polygon([px(*c) for c in corners], fill=BG if o["kind"] == "window" else THRESH)
            if o["kind"] == "window":
                col = "#4A8FB5" if o.get("frosted") else "#2F6E94"
                for f in (0.2, 0.8):
                    q0 = (p0[0] + nx * t * f, p0[1] + nz * t * f)
                    q1 = (p1[0] + nx * t * f, p1[1] + nz * t * f)
                    d.line([px(*q0), px(*q1)], fill=col, width=1)
                for q in (p0, p1):
                    d.line([px(*q), px(q[0] + nx * t, q[1] + nz * t)], fill=col, width=1)
            elif w["room"] == "dining":  # sliding glass door
                for f, shift in ((0.3, 0.0), (0.7, 0.0)):
                    half0 = (p0[0] + nx * t * f, p0[1] + nz * t * f)
                    mid = (cx + nx * t * f, cz + nz * t * f)
                    end = (p1[0] + nx * t * f, p1[1] + nz * t * f)
                    seg = (half0, (mid[0] + ux * hw * 0.1, mid[1] + uz * hw * 0.1)) if f < 0.5 else ((mid[0] - ux * hw * 0.1, mid[1] - uz * hw * 0.1), end)
                    d.line([px(*seg[0]), px(*seg[1])], fill="#2F6E94", width=3)
            else:  # hinged exterior door, swings inward
                hx, hy = px(*p0)
                L = o["width"] * S
                inx, inz = -nx, -nz
                d.line([(hx, hy), (hx + inx * L, hy - inz * L)], fill="#7A5A2A", width=2)
                a_c = math.degrees(math.atan2(-uz, ux)) % 360  # closed leaf, image angle
                a_o = math.degrees(math.atan2(-inz, inx)) % 360  # open leaf
                if abs(((a_o - a_c) % 360) - 90) < 1:
                    d.arc([hx - L, hy - L, hx + L, hy + L], a_c, a_o, fill="#7A5A2A", width=1)
                else:
                    d.arc([hx - L, hy - L, hx + L, hy + L], a_o, a_c, fill="#7A5A2A", width=1)
                if w["room"] == "entry":
                    d.text((cx and px(cx, cz)[0], px(cx, cz)[1] + 18), "Front door", font=font(12), fill="#333333", anchor="mm")
                elif w["room"] == "laundry":
                    pass

    # labels
    for r in data["rooms"]:
        x0, z0, x1, z1, n = bbox[r["id"]]
        wm, hm = (x1 - x0 + 1) * G + 1e-6, (z1 - z0 + 1) * G + 1e-6
        name = next(s["name"] for s in h["seeds"] if s["id"] == r["id"])
        if wm < 2.0:
            name = name.replace(" ", "\n")
        cx, cy = px((x0 + x1 + 1) / 2 * G, (z0 + z1 + 1) / 2 * G)
        narrow = wm < 2.2
        size = "%.1f x %.1f m" % (wm, hm)
        fs = 12 if narrow else 15
        if narrow and wm < 1.5:
            size = "%.1f x\n%.1f m" % (wm, hm)
        nl = name.count("\n")
        d.multiline_text((cx, cy - 10 - 7 * nl), name, font=font(fs + 1, True), fill="#1E1E1E", anchor="mm", align="center")
        d.multiline_text((cx, cy + 8 + 7 * nl), size, font=font(fs - 1), fill="#3A3A3A", anchor="ma", align="center")

    # street label and yard hints
    sx, sy = px(W * G / 2 - 3.5, garage["z"] - 0.45)
    d.text((px(W * G * 0.25, 0)[0], px(0, garage["z"] - 0.45)[1]), "STREET", font=font(18, True), fill="#777777", anchor="mm")
    d.line([px(0, garage["z"] - 0.75), px(W * G, garage["z"] - 0.75)], fill="#999999", width=2)

    # title
    gross = W * G * H * G
    d.text((margin_x, 28), "1994 split bedroom ranch, one storey", font=font(26, True), fill="#1E1E1E")
    d.text(
        (margin_x, 66),
        "%.1f x %.2f m inside the walls, %.1f m2 (%d sq ft) heated, 3 bed 2 bath, attached 2 car garage"
        % (W * G, H * G, gross, round(gross * 10.7639)),
        font=font(16), fill="#444444",
    )

    # scale bar
    bx, by = margin_x, img_h - 120
    d.rectangle([bx, by, bx + S, by + 8], fill=WALL)
    d.rectangle([bx + S / 2, by, bx + S, by + 8], fill="white", outline=WALL)
    d.rectangle([bx, by, bx + S, by + 8], outline=WALL)
    d.text((bx, by + 14), "0", font=font(13), fill="#333333", anchor="ma")
    d.text((bx + S, by + 14), "1 m", font=font(13), fill="#333333", anchor="ma")

    # north arrow
    nx0, ny0 = margin_x + 260, by + 8
    d.polygon([(nx0, ny0 - 44), (nx0 - 10, ny0), (nx0, ny0 - 8), (nx0 + 10, ny0)], fill=WALL)
    d.text((nx0, ny0 - 56), "N", font=font(16, True), fill="#1E1E1E", anchor="mb")

    # legend
    lx, ly = margin_x + 340, by - 26
    items = [
        ("Kitchen, dining", FILL["kitchen"]), ("Living, entry", FILL["living"]), ("Baths, hall", FILL["bath"]),
        ("Bedrooms", FILL["bed_2"]), ("Closet", FILL["closet_main"]), ("Laundry", FILL["laundry"]),
    ]
    for i, (txt, col) in enumerate(items):
        x = lx + (i % 3) * 190
        y = ly + (i // 3) * 26
        d.rectangle([x, y, x + 22, y + 16], fill=col, outline="#777777")
        d.text((x + 30, y + 8), txt, font=font(14), fill="#222222", anchor="lm")
    lx2 = lx + 3 * 190 - 20
    d.rectangle([lx2, ly, lx2 + 22, ly + 16], fill=BEARING)
    d.text((lx2 + 30, ly + 8), "Load bearing wall", font=font(14), fill="#222222", anchor="lm")
    d.rectangle([lx2, ly + 26, lx2 + 22, ly + 42], fill=WALL)
    d.text((lx2 + 30, ly + 34), "Wall", font=font(14), fill="#222222", anchor="lm")
    d.line([(lx2, ly + 60), (lx2 + 22, ly + 60)], fill="#2F6E94", width=1)
    d.line([(lx2, ly + 64), (lx2 + 22, ly + 64)], fill="#2F6E94", width=1)
    d.text((lx2 + 30, ly + 62), "Window", font=font(14), fill="#222222", anchor="lm")

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    img.save(out_path)
    print("wrote", out_path, img.size)


if __name__ == "__main__":
    main()
