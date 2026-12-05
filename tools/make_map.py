#!/usr/bin/env python3
"""Composite a geographically correct, text-free Latvia briefing map (540x960).

Outline and neighbour land come from Natural Earth 50m (assets/map/countries_ne50.geojson).
The Daugava is from Natural Earth 10m; the Gauja is a short approximate polyline.
Land/sea fill uses painted textures when present, else a procedural grain.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

ROOT = Path(__file__).resolve().parents[1]
GEO = ROOT / "assets/map/countries_ne50.geojson"
DAUGAVA = ROOT / "assets/map/daugava.json"
LAND_TEX = ROOT / "assets/source_raw/tex_latvia_land.jpg"
SEA_TEX = ROOT / "assets/source_raw/tex_baltic_sea.jpg"
OUT_PNG = ROOT / "assets/map/map_latvia.png"
OUT_GD = ROOT / "scripts/data/map_proj.gd"

W, H = 540, 960
SCALE2 = 2  # render at 2x for smoother coasts
# Tight pad around Latvia so the country stays as large as the portrait frame allows.
PAD_W, PAD_E, PAD_S, PAD_N = 0.55, 0.28, 0.22, 0.35
# Vertical placement of the projected map inside the 540x960 plate (leave chrome room).
MARGIN_X = 18
PLATE_TOP = 86
PLATE_BOTTOM = 148  # space under the country for the detail card / buttons

# Approximate Gauja (lon, lat), source in the Vidzeme upland to the mouth at Carnikava.
GAUJA = [
    (26.05, 57.08), (26.20, 57.25), (26.35, 57.40), (26.40, 57.51),
    (26.20, 57.58), (25.90, 57.61), (25.60, 57.60), (25.427, 57.541),
    (25.35, 57.45), (25.274, 57.313), (25.05, 57.23), (24.855, 57.154),
    (24.55, 57.14), (24.284, 57.129),
]

# Campaign sites: lon, lat, label offset hint (ux, uy), last-stand pixel offset.
SITES = [
    (24.0390, 57.0440,  10, -20,  0,  0),   # 1 Daugavgriva
    (23.7700, 56.9680, -18,  16,  0,  0),   # 2 Jurmala
    (24.1052, 56.9496,  16,  14,  0,  0),   # 3 Riga
    (24.8546, 57.1539,   8, -18,  0,  0),   # 4 Sigulda
    (25.2736, 57.3128,  10, -16,  0,  0),   # 5 Cesis
    (23.4970, 56.9470, -16,  18,  0,  0),   # 6 Kemeri
    (21.0108, 56.5046,  -8,  16,  0,  0),   # 7 Liepaja
    (21.5647, 57.3937,   8, -16,  0,  0),   # 8 Ventspils
    (27.3331, 56.5097,   8,  14,  0,  0),   # 9 Rezekne
    (22.5919, 57.7475,   0, -18,  0,  0),   # 10 Kolka
    (26.4330, 56.6330,   8,  16,  0,  0),   # 11 Teici bog
    (24.1052, 56.9496,  18,  28, 14, 18),   # 12 Riga Last Stand (offset)
]


def rings(geom):
    t, c = geom["type"], geom["coordinates"]
    if t == "Polygon":
        return c
    if t == "MultiPolygon":
        out = []
        for poly in c:
            out.extend(poly)
        return out
    return []


def lines(geom):
    t, c = geom["type"], geom["coordinates"]
    if t == "LineString":
        return [c]
    if t == "MultiLineString":
        return c
    return []


def load_countries():
    feats = json.loads(GEO.read_text())["features"]
    return {f["properties"]["iso"]: f["geometry"] for f in feats}


def latvia_bbox(geom):
    xs, ys = [], []
    for ring in rings(geom):
        for x, y in ring:
            xs.append(x)
            ys.append(y)
    return min(xs), min(ys), max(xs), max(ys)


def make_proj(lon0, lat0, lon1, lat1):
    mid = 0.5 * (lat0 + lat1)
    cl = math.cos(math.radians(mid))
    usable_w = (W - 2 * MARGIN_X)
    usable_h = (H - PLATE_TOP - PLATE_BOTTOM)
    xspan = (lon1 - lon0) * cl
    yspan = (lat1 - lat0)
    scale = min(usable_w / xspan, usable_h / yspan)
    # Center the plate in the usable rectangle.
    origin_x = MARGIN_X + 0.5 * (usable_w - xspan * scale)
    origin_y = PLATE_TOP + 0.5 * (usable_h - yspan * scale)

    def to_px(lon, lat, mul=1):
        x = origin_x + (lon - lon0) * cl * scale
        y = origin_y + (lat1 - lat) * scale
        return (x * mul, y * mul)

    return {
        "lon_min": lon0, "lat_min": lat0, "lon_max": lon1, "lat_max": lat1,
        "cos_lat": cl, "origin_x": origin_x, "origin_y": origin_y, "scale": scale,
        "to_px": to_px,
    }


def tile_texture(path: Path, size, procedural, tint=None):
    w, h = size
    if path.is_file():
        im = Image.open(path).convert("RGB")
        # Scale so the short side covers ~70% of the map, then tile.
        tw, th = im.size
        k = max(w, h) / max(tw, th) * 0.85
        im = im.resize((max(8, int(tw * k)), max(8, int(th * k))), Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", (w, h))
        iw, ih = im.size
        for y in range(0, h, ih):
            for x in range(0, w, iw):
                canvas.paste(im, (x, y))
        if tint:
            overlay = Image.new("RGB", (w, h), tint)
            canvas = Image.blend(canvas, overlay, 0.28)
        return canvas
    return procedural(size)


def proc_land(size):
    w, h = size
    rng = np.random.default_rng(7)
    yy, xx = np.mgrid[0:h, 0:w]
    base = 42 + 18 * np.sin(xx / 70.0) + 14 * np.sin(yy / 90.0 + xx / 140.0)
    grain = rng.normal(0, 8, (h, w))
    g = np.clip(base + grain + 18 * ((xx // 40 + yy // 35) % 3), 0, 255)
    r = np.clip(g * 0.55 + 28, 0, 255)
    b = np.clip(g * 0.35 + 16, 0, 255)
    return Image.fromarray(np.dstack([r, g, b]).astype(np.uint8), "RGB")


def proc_sea(size):
    w, h = size
    rng = np.random.default_rng(3)
    yy, xx = np.mgrid[0:h, 0:w]
    base = 78 + 16 * np.sin(xx / 55.0 + yy / 80.0) + 10 * np.sin(yy / 40.0)
    grain = rng.normal(0, 5, (h, w))
    b = np.clip(base + grain + 40, 0, 255)
    g = np.clip(b * 0.62 + 10, 0, 255)
    r = np.clip(b * 0.22 + 8, 0, 255)
    return Image.fromarray(np.dstack([r, g, b]).astype(np.uint8), "RGB")


def fill_mask(size, geom, proj, mul):
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    for ring in rings(geom):
        pts = [proj["to_px"](x, y, mul) for x, y in ring]
        if len(pts) >= 3:
            d.polygon(pts, fill=255)
    return mask


def stroke(draw, geom, proj, mul, fill, width):
    for ring in rings(geom):
        pts = [proj["to_px"](x, y, mul) for x, y in ring]
        if len(pts) >= 2:
            draw.line(pts + [pts[0]], fill=fill, width=width, joint="curve")


def draw_poly_line(draw, pts_ll, proj, mul, fill, width):
    pts = [proj["to_px"](x, y, mul) for x, y in pts_ll]
    if len(pts) >= 2:
        draw.line(pts, fill=fill, width=width, joint="curve")


def main():
    countries = load_countries()
    lva = countries["LVA"]
    lon0, lat0, lon1, lat1 = latvia_bbox(lva)
    lon0 -= PAD_W
    lon1 += PAD_E
    lat0 -= PAD_S
    lat1 += PAD_N
    proj = make_proj(lon0, lat0, lon1, lat1)
    mul = SCALE2
    size = (W * mul, H * mul)

    land = tile_texture(LAND_TEX, size, proc_land)
    sea = tile_texture(SEA_TEX, size, proc_sea, tint=(12, 40, 70))
    # Darker neighbour land (same texture, cooled down).
    neigh = ImageEnhance.Color(land).enhance(0.35)
    neigh = ImageEnhance.Brightness(neigh).enhance(0.62)
    neigh = ImageEnhance.Contrast(neigh).enhance(0.9)
    overlay = Image.new("RGB", size, (28, 36, 32))
    neigh = Image.blend(neigh, overlay, 0.35)

    # Briefing-table backdrop, then sea, then neighbour land, then Latvia.
    table = Image.new("RGB", size, (10, 16, 22))
    img = table.copy()
    img.paste(sea, (0, 0))

    nmask = Image.new("L", size, 0)
    for iso in ("EST", "LTU", "BLR", "RUS"):
        if iso in countries:
            m = fill_mask(size, countries[iso], proj, mul)
            nmask = Image.composite(m, nmask, m)
    # Neighbours should not cover Latvia.
    lmask = fill_mask(size, lva, proj, mul)
    nmask = Image.composite(Image.new("L", size, 0), nmask, lmask)
    img.paste(neigh, (0, 0), nmask)
    img.paste(land, (0, 0), lmask)

    # Soften the Latvia edge slightly into the sea / neighbours.
    blur_edge = lmask.filter(ImageFilter.GaussianBlur(radius=1.2 * mul))
    # Coast highlight: a slightly lighter sea just off the coast is skipped;
    # an ink + gold double stroke reads as a briefing map instead.

    draw = ImageDraw.Draw(img, "RGBA")
    # Neighbour borders, faint.
    for iso in ("EST", "LTU", "BLR", "RUS"):
        if iso in countries:
            stroke(draw, countries[iso], proj, mul, (40, 48, 42, 160), max(1, 1 * mul))

    # Rivers under the Latvia stroke so the mouth meets the coast cleanly.
    if DAUGAVA.is_file():
        dg = json.loads(DAUGAVA.read_text())
        for seg in lines(dg):
            draw_poly_line(draw, seg, proj, mul, (40, 90, 130, 230), max(2, 3 * mul))
            draw_poly_line(draw, seg, proj, mul, (90, 150, 180, 200), max(1, 1 * mul))
    draw_poly_line(draw, GAUJA, proj, mul, (40, 90, 130, 220), max(2, 2 * mul))
    draw_poly_line(draw, GAUJA, proj, mul, (90, 150, 180, 190), max(1, 1 * mul))

    # Latvia outline: dark ink then a thin brass highlight.
    stroke(draw, lva, proj, mul, (28, 22, 14, 255), max(3, 5 * mul))
    stroke(draw, lva, proj, mul, (196, 164, 86, 230), max(2, 2 * mul))

    # Faint briefing grid in projected degrees.
    grid = Image.new("RGBA", size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(grid)
    lon = math.ceil(lon0 * 2) / 2  # 0.5 deg
    while lon <= lon1:
        a = proj["to_px"](lon, lat0, mul)
        b = proj["to_px"](lon, lat1, mul)
        gd.line([a, b], fill=(200, 210, 180, 28), width=1)
        lon += 0.5
    lat = math.ceil(lat0 * 2) / 2
    while lat <= lat1:
        a = proj["to_px"](lon0, lat, mul)
        b = proj["to_px"](lon1, lat, mul)
        gd.line([a, b], fill=(200, 210, 180, 28), width=1)
        lat += 0.5
    img = Image.alpha_composite(img.convert("RGBA"), grid).convert("RGB")

    # Vignette so UI chrome sits on a darker table.
    vig = Image.new("L", size, 0)
    vd = ImageDraw.Draw(vig)
    vd.rectangle([0, 0, size[0], size[1]], fill=0)
    inset = int(20 * mul)
    vd.rounded_rectangle(
        [inset, int(8 * mul), size[0] - inset, size[1] - int(8 * mul)],
        radius=int(18 * mul), fill=255,
    )
    vig = vig.filter(ImageFilter.GaussianBlur(radius=18 * mul))
    dark = Image.new("RGB", size, (8, 10, 14))
    img = Image.composite(img, dark, vig)

    # Downsample to viewport size.
    out = img.resize((W, H), Image.Resampling.LANCZOS)
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    out.save(OUT_PNG, "PNG", optimize=True)

    # Projection constants + site pixels for Godot (and a sanity print).
    lines_gd = [
        "class_name MapProj",
        "extends RefCounted",
        "## Equirectangular projection (standard parallel = mean latitude) used to paint",
        "## assets/map/map_latvia.png and to place campaign markers. Generated by tools/make_map.py.",
        "",
        "const WIDTH := %d" % W,
        "const HEIGHT := %d" % H,
        "const LON_MIN := %.8f" % proj["lon_min"],
        "const LAT_MIN := %.8f" % proj["lat_min"],
        "const LON_MAX := %.8f" % proj["lon_max"],
        "const LAT_MAX := %.8f" % proj["lat_max"],
        "const COS_LAT := %.8f" % proj["cos_lat"],
        "const ORIGIN_X := %.8f" % proj["origin_x"],
        "const ORIGIN_Y := %.8f" % proj["origin_y"],
        "const SCALE := %.8f" % proj["scale"],
        "",
        "static func lonlat_to_px(lon: float, lat: float) -> Vector2:",
        "	return Vector2(ORIGIN_X + (lon - LON_MIN) * COS_LAT * SCALE, ORIGIN_Y + (LAT_MAX - lat) * SCALE)",
        "",
        "## Campaign-order sites. `off` is an extra pixel offset (used by Riga: Last Stand).",
        "## `label` is a suggested label offset in pixels from the marker centre.",
        "const SITES := [",
    ]
    print("sites (px):")
    for i, (lon, lat, lx, ly, ox, oy) in enumerate(SITES, start=1):
        x, y = proj["to_px"](lon, lat, 1)
        x += ox
        y += oy
        lines_gd.append(
            "	{\"lon\": %.6f, \"lat\": %.6f, \"off\": Vector2(%d, %d), \"label\": Vector2(%d, %d)},  # %d"
            % (lon, lat, ox, oy, lx, ly, i)
        )
        print("  %2d  %7.1f %7.1f" % (i, x, y))
    lines_gd += [
        "]",
        "",
        "static func marker_pos(level_number: int) -> Vector2:",
        "	var s: Dictionary = SITES[clampi(level_number, 1, SITES.size()) - 1]",
        "	return lonlat_to_px(float(s[\"lon\"]), float(s[\"lat\"])) + s[\"off\"]",
        "",
        "static func label_off(level_number: int) -> Vector2:",
        "	return SITES[clampi(level_number, 1, SITES.size()) - 1][\"label\"]",
        "",
    ]
    OUT_GD.write_text("\n".join(lines_gd))
    print("wrote", OUT_PNG, OUT_PNG.stat().st_size, "and", OUT_GD)


if __name__ == "__main__":
    main()
