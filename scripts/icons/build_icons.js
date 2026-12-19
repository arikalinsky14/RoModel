// Rasterize GUI icon SVGs into white alpha masks. See docs/gui-icons.md.
//   node scripts/icons/build_icons.js
// Reads art/gui-icons/choices.json (key -> svg path relative to art/gui-icons/src).
// Writes art/gui-icons/out/<key with / as _>_ink.png (and _accent.png for hud/) plus preview.png.
// Tools: cream glyph on a tier tile; the tile and its border are dropped, then each pixel's ink alpha is
// how close its colour is to cream versus the tile colour (so holes painted in the tile colour go clear).
// HUD: each pixel is split between ink and accent by its position on the ink-accent colour line; pixels far
// from that line (dark cutouts) are transparent.
"use strict";
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const ROOT = path.resolve(__dirname, "..", "..");
const BASE = path.join(ROOT, "art", "gui-icons");
const SRC = path.join(BASE, "src");
const OUT = path.join(BASE, "out");
const SIZE = 128;

const PAGE_FN = async (args) => {
	const { items, size, previews } = args;
	const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
	const CREAM = hex("#F2E8D8");
	const ACCENT = hex("#E8833A");
	const loadImg = (svg) =>
		new Promise((res, rej) => {
			const img = new Image();
			img.onload = () => res(img);
			img.onerror = () => rej(new Error("svg failed to load"));
			img.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(svg);
		});
	const mk = (w, h) => {
		const c = document.createElement("canvas");
		c.width = w;
		c.height = h;
		return c;
	};
	// project colour c onto the line a -> b: returns [t clamped 0..1, distance from the line]
	const along = (c, a, b) => {
		const d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
		const len2 = d[0] * d[0] + d[1] * d[1] + d[2] * d[2];
		const v = [c[0] - a[0], c[1] - a[1], c[2] - a[2]];
		const traw = (v[0] * d[0] + v[1] * d[1] + v[2] * d[2]) / len2;
		const t = Math.min(1, Math.max(0, traw));
		const p = [a[0] + d[0] * t, a[1] + d[1] * t, a[2] + d[2] * t];
		return [t, Math.hypot(c[0] - p[0], c[1] - p[1], c[2] - p[2])];
	};
	const result = {};
	const masks = {};
	for (const it of items) {
		let svg = it.svg.replace(/(<svg[^>]*?)\swidth="[^"]*"\s+height="[^"]*"/, `$1 width="${size}" height="${size}"`);
		let tile = null;
		if (it.kind === "tool") {
			// drop the tile background and its border ring (full-size rects only)
			const m = svg.match(/<rect[^>]*width="64"[^>]*fill="(#[0-9A-Fa-f]{6})"[^>]*\/>/);
			if (!m) throw new Error(it.key + ": no tile rect");
			tile = hex(m[1]);
			svg = svg.replace(/<rect[^>]*width="64"[^>]*\/>/, "").replace(/<rect[^>]*width="62\.5"[^>]*\/>/, "");
		}
		const img = await loadImg(svg);
		const cv = mk(size, size);
		const ctx = cv.getContext("2d", { willReadFrequently: true });
		ctx.drawImage(img, 0, 0, size, size);
		const src = ctx.getImageData(0, 0, size, size);
		const ink = new ImageData(size, size);
		const acc = new ImageData(size, size);
		for (let i = 0; i < src.data.length; i += 4) {
			const a = src.data[i + 3] / 255;
			const c = [src.data[i], src.data[i + 1], src.data[i + 2]];
			let wi = 0;
			let wa = 0;
			if (a > 0) {
				if (it.kind === "tool") {
					// t = 0 at tile colour, 1 at cream
					wi = a * along(c, tile, CREAM)[0];
				} else {
					const [t, dist] = along(c, CREAM, ACCENT);
					if (dist < 70) {
						wi = a * (1 - t);
						wa = a * t;
					}
				}
			}
			for (const [dst, w] of [
				[ink, wi],
				[acc, wa],
			]) {
				dst.data[i] = dst.data[i + 1] = dst.data[i + 2] = 255;
				dst.data[i + 3] = Math.round(w * 255);
			}
		}
		const layers0 = it.kind === "tool" ? { ink } : { ink, accent: acc };
		// trim to the union bounding box of all layers, square it, add a 4% margin, rescale to size
		let x0 = size, y0 = size, x1 = -1, y1 = -1;
		for (const d of Object.values(layers0)) {
			for (let p = 0; p < size * size; p++) {
				if (d.data[p * 4 + 3] > 8) {
					const x = p % size, y = (p / size) | 0;
					x0 = Math.min(x0, x); x1 = Math.max(x1, x);
					y0 = Math.min(y0, y); y1 = Math.max(y1, y);
				}
			}
		}
		const layers = {};
		if (x1 < 0) throw new Error(it.key + ": empty mask");
		const bw = x1 - x0 + 1, bh = y1 - y0 + 1;
		const side = Math.max(bw, bh) * 1.08;
		const sx = x0 + bw / 2 - side / 2, sy = y0 + bh / 2 - side / 2;
		for (const [name, d] of Object.entries(layers0)) {
			const a = mk(size, size);
			a.getContext("2d").putImageData(d, 0, 0);
			const b = mk(size, size);
			const bc = b.getContext("2d");
			bc.imageSmoothingEnabled = true;
			bc.imageSmoothingQuality = "high";
			bc.drawImage(a, sx, sy, side, side, 0, 0, size, size);
			layers[name] = bc.getImageData(0, 0, size, size);
		}
		result[it.key] = {};
		masks[it.key] = {};
		for (const [name, data] of Object.entries(layers)) {
			const c = mk(size, size);
			c.getContext("2d").putImageData(data, 0, 0);
			masks[it.key][name] = c;
			result[it.key][name] = c.toDataURL("image/png");
		}
	}
	// preview sheet
	const tintDraw = (ctx, mask, color, x, y, px) => {
		const t = mk(px, px);
		const tc = t.getContext("2d");
		tc.imageSmoothingQuality = "high";
		tc.drawImage(mask, 0, 0, px, px);
		tc.globalCompositeOperation = "source-in";
		tc.fillStyle = color;
		tc.fillRect(0, 0, px, px);
		ctx.drawImage(t, x, y);
	};
	const sizes = [44, 28];
	const pad = 8;
	const keys = items.map((i) => i.key);
	const tierColor = (k) => ({
		keep: "#2F5A8C", clean: "#2F5A8C", repaint: "#3C4D5E", refinish: "#3C4D5E", reface: "#3C4D5E",
		replace: "#B0443A", remove: "#B0443A",
	})[k.split("/")[1]];
	// one row per key; columns: [44, 28] x variants
	const rowH = 44 + pad * 2;
	const colW = (44 + pad) + (28 + pad);
	const variants = previews;
	const cv = mk(colW * variants.length + pad, rowH * keys.length + pad);
	const ctx = cv.getContext("2d");
	ctx.fillStyle = "#808080";
	ctx.fillRect(0, 0, cv.width, cv.height);
	keys.forEach((k, r) => {
		variants.forEach((v, vi) => {
			const isTool = k.startsWith("tool/");
			if ((v.kind === "tool") !== isTool) return;
			let x = pad + vi * colW;
			const y = pad + r * rowH;
			sizes.forEach((px) => {
				const bg = isTool ? tierColor(k) : v.bg;
				ctx.fillStyle = bg;
				const rad = Math.round(px * 0.25);
				ctx.beginPath();
				ctx.roundRect(x, y + (44 - px) / 2, px, px, isTool ? rad : 3);
				ctx.fill();
				const gy = y + (44 - px) / 2;
				tintDraw(ctx, masks[k].ink, v.ink, x, gy, px);
				if (masks[k].accent) tintDraw(ctx, masks[k].accent, "#E8833A", x, gy, px);
				x += px + pad;
			});
		});
	});
	result.__preview = cv.toDataURL("image/png");
	return result;
};

function parseDataUrl(u) {
	return Buffer.from(u.split(",")[1], "base64");
}

async function main() {
	const choices = JSON.parse(fs.readFileSync(path.join(BASE, "choices.json"), "utf8"));
	const items = Object.keys(choices)
		.sort()
		.map((key) => {
			const file = path.join(SRC, choices[key]);
			if (!fs.existsSync(file)) throw new Error(`${key}: missing ${choices[key]}`);
			return { key, kind: key.startsWith("tool/") ? "tool" : "hud", svg: fs.readFileSync(file, "utf8") };
		});
	const previews = [
		{ kind: "tool", ink: "#F2E8D8", bg: "#000000" },
		{ kind: "hud", ink: "#F2E8D8", bg: "#1E2832" },
		{ kind: "hud", ink: "#3C4D5E", bg: "#F5EFE3" },
	];
	const browser = await chromium.launch();
	try {
		const page = await browser.newPage({ viewport: { width: 400, height: 400 } });
		await page.setContent("<html><body style='background:transparent'></body></html>");
		const res = await page.evaluate(`(${PAGE_FN.toString()})(${JSON.stringify({ items, size: SIZE, previews })})`);
		fs.rmSync(OUT, { recursive: true, force: true });
		fs.mkdirSync(OUT, { recursive: true });
		let n = 0;
		for (const it of items) {
			for (const [layer, url] of Object.entries(res[it.key])) {
				fs.writeFileSync(path.join(OUT, `${it.key.replace("/", "_")}_${layer}.png`), parseDataUrl(url));
				n++;
			}
		}
		fs.writeFileSync(path.join(OUT, "preview.png"), parseDataUrl(res.__preview));
		console.log(`wrote ${n} masks and preview.png to ${path.relative(ROOT, OUT)}`);
	} finally {
		await browser.close();
	}
}

main().catch((e) => {
	console.error(e);
	process.exit(1);
});
