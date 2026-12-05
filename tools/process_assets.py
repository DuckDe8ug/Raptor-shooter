#!/usr/bin/env python3
"""Turns the raw AI generations in assets/source_raw/ into game-ready PNGs.
 - chroma-green sprites  -> transparent PNG (colour key + despill), cropped, stored at 2x game size
 - black-background FX   -> additive PNGs (black = no light; the game draws them with ADD blend)
 - backgrounds           -> resized to 540 px wide and mirror-doubled vertically => perfectly seamless tile
Run from the project root:  python3 tools/process_assets.py      (needs Pillow + numpy)
Sprites are stored at 2x resolution; Art.make_sprite() scales them by 0.5 in game."""
import os
import numpy as np
from PIL import Image, ImageFilter

RAW, SPR, BG = "assets/source_raw", "assets/sprites", "assets/backgrounds"
os.makedirs(SPR, exist_ok=True); os.makedirs(BG, exist_ok=True)

def load(name):
    return Image.open(f"{RAW}/{name}.jpg").convert("RGB")

def key_green(img):
    a = np.asarray(img).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    dom = g - np.maximum(r, b)                      # how "green screen" a pixel is
    alpha = np.clip((115.0 - dom) / (115.0 - 35.0), 0.0, 1.0)
    # despill: pull green back down on edge pixels so no green halo remains
    g2 = np.where(dom > 0, np.minimum(g, np.maximum(r, b) + 4.0), g)
    a[..., 1] = g2
    out = np.dstack([a, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    # kill stray low-alpha speckle and shave a 1px fringe
    al = im.getchannel("A").point(lambda v: 0 if v < 24 else v)
    al = al.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.6))
    im.putalpha(al)
    return im

def crop_resize(im, max_dim):
    bbox = im.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    im = im.crop(bbox)
    s = max_dim / max(im.size)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)

def sprite(name, out, game_max_dim, src=None, box=None):
    im = load(src or name)
    if box:
        im = im.crop(box)
    im = crop_resize(key_green(im), game_max_dim * 2)
    im.save(f"{SPR}/{out}.png"); print(out, im.size)

# --- ships (chroma green) : value = max dimension in game px
sprite("player_v2", "player", 112)   # v2 jet; also see tools notes in PROMPTS.md for bank/damage frames
# Legacy v1 is kept as assets/sprites/player_v1.png and is not overwritten here.
sprite("enemy_scout", "enemy_scout", 60)
sprite("enemy_diver", "enemy_diver", 80)
sprite("enemy_gunship", "enemy_gunship", 84)
sprite("enemy_jammer", "enemy_jammer", 96)
sprite("boss_mast_mother", "boss_mast_mother", 210)
sprite("boss_iron_gull", "boss_iron_gull", 270)
sprite("mini_radar_dome", "mini_radar_dome", 150)
sprite("mini_drone_carrier", "mini_drone_carrier", 210)
sprite("boss_zeppelin", "boss_zeppelin", 270)
sprite("pickup_repair", "pickup_repair", 30)
# variety update: new enemy types (minelayer raw also shows falling mines -> crop the plane / one mine)
sprite("enemy_heli", "enemy_heli", 96)
sprite("enemy_sam", "enemy_sam", 92)
sprite("enemy_tank", "enemy_tank", 92)
sprite("enemy_splitter", "enemy_splitter", 80)
sprite("enemy_splitter", "enemy_splitling", 34, box=(420, 460, 610, 720))
sprite("enemy_minelayer", "enemy_minelayer", 110, box=(0, 0, 1024, 775))
sprite("enemy_minelayer", "enemy_mine", 30, box=(470, 770, 560, 840))
sprite("enemy_sniper", "enemy_sniper", 80)
# pickups sheet: three thirds
w, h = load("pickups_sheet").size
for i, n in enumerate(["pickup_radar", "pickup_credit", "pickup_emp"]):
    sprite("pickups_sheet", n, 30, box=(i * w // 3, 0, (i + 1) * w // 3, h))

# --- additive FX (black background)
def additive(img, black=14):
    a = np.asarray(img).astype(np.float32)
    a = np.clip((a - black) * (255.0 / (255.0 - black)), 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGB")

def fx_crop(img, max_dim, thresh=45):
    lum = np.asarray(img).max(axis=2)
    ys, xs = np.where(lum > thresh)
    img = img.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    s = max_dim / max(img.size)
    return img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.LANCZOS)

bs = additive(load("bullets_sheet")); W, H = bs.size
for n, (bx, by), dim in [("bolt_cyan", (0, 0), 100), ("bolt_green", (1, 0), 100),
                         ("orb_orange", (0, 1), 56), ("orb_magenta", (1, 1), 48)]:
    top = 0 if by == 0 else int(H * 0.6)      # the orbs sit low; skip the bolt tips above them
    cell = bs.crop((bx * W // 2, top, (bx + 1) * W // 2, H if by else H // 2))
    im = fx_crop(cell, dim, 45 if by == 0 else 110); im.save(f"{SPR}/{n}.png"); print(n, im.size)

ex = additive(load("explosion_sheet"), 10); W, H = ex.size
sheet = Image.new("RGB", (768, 768))
for i in range(9):
    cx, cy = i % 3, i // 3
    cell = ex.crop((cx * W // 3, cy * H // 3, (cx + 1) * W // 3, (cy + 1) * H // 3)).resize((256, 256), Image.LANCZOS)
    sheet.paste(cell, (cx * 256, cy * 256))
sheet.save(f"{SPR}/explosion_sheet.png"); print("explosion_sheet (3x3 frames of 256px)")

# soft round glow used for engine flames, halos, EMP flash (white, alpha = falloff)
n = 128
yy, xx = np.mgrid[0:n, 0:n]
d = np.sqrt((xx - n / 2 + .5) ** 2 + (yy - n / 2 + .5) ** 2) / (n / 2)
fall = np.clip(1 - d, 0, 1) ** 2.2
glow = np.dstack([np.full((n, n), 255)] * 3 + [fall * 255]).astype(np.uint8)
Image.fromarray(glow, "RGBA").save(f"{SPR}/glow.png"); print("glow")

# --- backgrounds: mirror-double for a seamless vertical tile (540 x 1440)
for name in ["riga", "coast", "forest", "bog", "river", "port", "winter", "dunes"]:
    im = Image.open(f"{RAW}/bg_{name}.jpg").convert("RGB")
    im = im.resize((540, round(im.height * 540 / im.width)), Image.LANCZOS)
    tile = Image.new("RGB", (540, im.height * 2))
    tile.paste(im, (0, 0)); tile.paste(im.transpose(Image.FLIP_TOP_BOTTOM), (0, im.height))
    tile.save(f"{BG}/bg_{name}.png"); print("bg", name, tile.size)
