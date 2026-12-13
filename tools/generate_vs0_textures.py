"""Generate the VS-0 look-development textures procedurally (no downloads).

Every material gets three seamlessly tiling maps:
  <name>_albedo.png  sRGB colour
  <name>_normal.png  OpenGL-convention normal map (Godot's convention)
  <name>_mask.png    R = ambient occlusion, G = roughness, B = height
                     (puddles/wear), A = tint mask (1 = painted, takes the
                     material's colour parameter in the shader)

Plus: a weed/grass card atlas, a fog-card noise, dirty-glass grime and the
calibration emblem.

These are placeholders of *final-quality intent*: they set the look and the
shader contract. CC0 photo-scanned textures can replace any of them later
without touching the shaders (same channel layout).

Usage:  python -I tools/generate_vs0_textures.py
Output: game/assets/textures/vs0/
Deterministic (fixed seeds), so re-running reproduces identical files.
"""
from __future__ import annotations

import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "textures", "vs0")
N = 1024


# --------------------------------------------------------------------------
# Tileable building blocks
# --------------------------------------------------------------------------
def spectral_noise(n: int, seed: int, power: float = 2.0, low: float = 1.0,
                   high: float | None = None, aniso=(1.0, 1.0)) -> np.ndarray:
    """Periodic (perfectly tiling) noise from a shaped random spectrum.
    power ~ 1 rough, ~3 smooth. aniso stretches features (x, y)."""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((n, n))
    f = np.fft.fft2(white)
    fy = np.fft.fftfreq(n)[:, None] * n * aniso[1]
    fx = np.fft.fftfreq(n)[None, :] * n * aniso[0]
    r = np.sqrt(fx * fx + fy * fy)
    r[0, 0] = 1.0
    amp = 1.0 / np.power(r, power / 2.0)
    amp[r < low] = 0.0
    if high is not None:
        amp *= np.exp(-(r / high) ** 2)
    out = np.real(np.fft.ifft2(f * amp))
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def blur(a: np.ndarray, sigma_px: float) -> np.ndarray:
    """Periodic Gaussian blur through the FFT (keeps tiling)."""
    n0, n1 = a.shape
    fy = np.fft.fftfreq(n0)[:, None]
    fx = np.fft.fftfreq(n1)[None, :]
    g = np.exp(-2.0 * (math.pi ** 2) * (sigma_px ** 2) * (fx * fx + fy * fy))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))


def normal_from_height(h: np.ndarray, strength: float) -> np.ndarray:
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx, ny, nz = -dx * strength, dy * strength, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], axis=-1) * 0.5 + 0.5


def ao_from_height(h: np.ndarray, radius: float, strength: float) -> np.ndarray:
    return np.clip(1.0 - np.maximum(blur(h, radius) - h, 0.0) * strength, 0.0, 1.0)


def lerp(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(a) == 3 or np.ndim(b) == 3 else t
    return a + (b - a) * t


def rgb(c) -> np.ndarray:
    """sRGB triple (0-1) as broadcastable array."""
    return np.array(c, dtype=np.float64)[None, None, :]


def save_set(name: str, albedo, height, rough, ao=None, tint=None, normal_strength=6.0):
    albedo = np.clip(albedo, 0, 1)
    if ao is None:
        ao = ao_from_height(height, 6.0, 3.0)
    if tint is None:
        tint = np.zeros_like(height)
    nrm = normal_from_height(height, normal_strength)
    Image.fromarray((albedo * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, f"{name}_albedo.png"), optimize=True)
    Image.fromarray((nrm * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, f"{name}_normal.png"), optimize=True)
    mask = np.stack([ao, np.clip(rough, 0, 1), np.clip(height, 0, 1), np.clip(tint, 0, 1)], axis=-1)
    Image.fromarray((mask * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, f"{name}_mask.png"), optimize=True)
    print(f"  {name}")


def grid():
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float64)
    return yy, xx


def per_cell_random(cell_ids: np.ndarray, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    table = rng.random(int(cell_ids.max()) + 1)
    return table[cell_ids]


# --------------------------------------------------------------------------
# Materials (1 texture tile = 1 m unless noted; the shader's tile_m matches)
# --------------------------------------------------------------------------
def brick():
    """Red-brown civic brick, running bond, 4 bricks x 13 courses per metre."""
    yy, xx = grid()
    courses, per_row = 13, 4
    pitch_y = N / courses
    row = np.floor(yy / pitch_y).astype(int)
    off = (row % 2) * (N / per_row / 2)
    xs = (xx + off) % N
    col = np.floor(xs / (N / per_row)).astype(int)
    u = xs - col * (N / per_row)
    v = yy - row * pitch_y
    mortar_w = 9.0
    brick_id = row * per_row + col
    du = np.minimum(u, N / per_row - u)          # distance to vertical joint
    dv = np.minimum(v, pitch_y - v)              # distance to bed joint
    edge = np.minimum(du, dv)
    is_mortar = edge < mortar_w * 0.5
    fine = spectral_noise(N, 11, power=1.2, low=40)
    mid = spectral_noise(N, 12, power=2.2, low=4)
    chip = spectral_noise(N, 13, power=1.6, low=12)
    # chipped arrises: near edges, noise eats into the brick
    chipped = (edge < mortar_w * 0.5 + 7.0 * chip ** 2) & ~is_mortar & (chip > 0.55)
    rnd = per_cell_random(brick_id, 14)
    rnd2 = per_cell_random(brick_id, 15)
    base = rgb((0.40, 0.19, 0.13))
    var = (0.72 + 0.45 * rnd)[..., None]
    hue = lerp(rgb((1.0, 0.92, 0.85)), rgb((0.92, 0.85, 0.95)), rnd2)   # orange <-> purple
    clinker = (rnd > 0.93)[..., None]
    alb = base * var * hue * (0.85 + 0.3 * fine[..., None])
    alb = np.where(clinker, alb * 0.55, alb)
    mortar_col = rgb((0.50, 0.48, 0.44)) * (0.75 + 0.4 * fine[..., None])
    alb = np.where(is_mortar[..., None], mortar_col, alb)
    alb = np.where(chipped[..., None], alb * 0.82 + rgb((0.05, 0.03, 0.02)), alb)
    # vertical rain-runoff streaks and soot
    streak = spectral_noise(N, 16, power=2.0, low=2, aniso=(6.0, 0.15))
    alb *= (0.8 + 0.35 * streak[..., None])
    soot = np.clip(mid - 0.55, 0, 1)[..., None] * 0.9
    alb = alb * (1 - soot) + rgb((0.06, 0.055, 0.05)) * soot
    bevel = np.clip((edge - mortar_w * 0.5) / 6.0, 0, 1)
    height = np.where(is_mortar, 0.28 + 0.08 * fine, 0.62 + 0.25 * bevel + 0.12 * fine - 0.25 * chipped)
    rough = np.where(is_mortar, 0.95, 0.80 + 0.12 * fine) - 0.1 * streak
    save_set("brick", alb, height, rough, normal_strength=7.0)


def clapboard():
    """Painted timber siding, 8 boards per metre. Paint is the tint mask."""
    yy, xx = grid()
    pitch = N / 8
    row = np.floor(yy / pitch).astype(int)
    v = (yy - row * pitch) / pitch                 # 0 top .. 1 bottom of board
    grain = spectral_noise(N, 21, power=1.8, low=3, aniso=(0.08, 4.0))
    grain2 = spectral_noise(N, 22, power=1.2, low=30, aniso=(0.15, 3.0))
    peel_n = spectral_noise(N, 23, power=2.4, low=3)
    peel_f = spectral_noise(N, 24, power=1.4, low=25)
    rnd = per_cell_random(row, 25)
    # paint peels most along the lower lip of each board and in weathered zones
    peel = (peel_n * 0.75 + peel_f * 0.35 + (v > 0.86) * 0.18) > 0.78
    wood = rgb((0.36, 0.33, 0.29)) * (0.7 + 0.5 * grain[..., None]) * (0.85 + 0.2 * grain2[..., None])
    paint = rgb((0.86, 0.85, 0.82)) * (0.9 + 0.1 * rnd[..., None]) * (0.93 + 0.07 * grain2[..., None])
    dirt = np.clip((v - 0.7) / 0.3, 0, 1) ** 2 * 0.35       # grime under each lip
    alb = np.where(peel[..., None], wood, paint)
    alb = alb * (1 - dirt[..., None])
    height = 0.25 + 0.7 * v - 0.05 * peel + 0.03 * grain
    height = np.where(v > 0.965, 0.1, height)                # shadow gap under the lip
    rough = np.where(peel, 0.9, 0.55 + 0.1 * grain2)
    tint = np.where(peel, 0.0, 1.0)
    save_set("clapboard", alb, height, rough, tint=tint, normal_strength=10.0)
    # bare weathered wood (utility poles, plywood) from the same grain
    alb_w = rgb((0.34, 0.31, 0.27)) * (0.65 + 0.55 * grain[..., None]) * (0.85 + 0.25 * grain2[..., None])
    save_set("wood_weathered", alb_w, 0.5 + 0.3 * grain + 0.1 * grain2, 0.88 + 0.08 * grain, normal_strength=5.0)


def concrete():
    """Board-formed concrete: 7 plank imprints per metre, tie holes, runoff."""
    yy, xx = grid()
    pitch = N / 7
    row = np.floor(yy / pitch).astype(int)
    v = (yy - row * pitch)
    seam = np.minimum(v, pitch - v) < 2.5
    grain = spectral_noise(N, 31, power=1.6, low=4, aniso=(0.1, 3.5))
    fine = spectral_noise(N, 32, power=1.0, low=60)
    mid = spectral_noise(N, 33, power=2.2, low=3)
    streak = spectral_noise(N, 34, power=2.0, low=2, aniso=(7.0, 0.12))
    rnd = per_cell_random(row, 35)
    pores = fine > 0.86
    # form-tie holes: 2 per metre horizontally, every other plank row
    tx = (xx % (N / 2)) - N / 4
    ty = ((yy + pitch / 2) % (pitch * 2)) - pitch
    tie = (tx * tx + ty * ty) < 7.0 ** 2
    base = rgb((0.50, 0.50, 0.48)) * (0.88 + 0.14 * rnd[..., None])
    alb = base * (0.9 + 0.12 * grain[..., None]) * (0.8 + 0.3 * mid[..., None])
    alb *= (0.72 + 0.38 * streak[..., None])
    alb = np.where(pores[..., None] | tie[..., None], alb * 0.45, alb)
    alb = np.where(seam[..., None], alb * 0.8, alb)
    height = 0.55 + 0.08 * grain + 0.1 * rnd - 0.25 * pores - 0.4 * tie - 0.1 * seam
    rough = 0.88 + 0.08 * fine - 0.12 * streak
    save_set("concrete", alb, height, rough, normal_strength=5.0)


def asphalt():
    """Road surface; one tile = 4 m. Low areas in height = where puddles form."""
    fine = spectral_noise(N, 41, power=0.6, low=150)            # aggregate
    mid = spectral_noise(N, 42, power=2.0, low=6)
    low = spectral_noise(N, 43, power=3.0, low=1)               # ruts / dips
    warp = spectral_noise(N, 44, power=2.5, low=2)
    crack_src = spectral_noise(N, 45, power=2.6, low=3)
    crack_src = np.roll(crack_src, (warp * 40).astype(int)[0], axis=0) if False else crack_src
    crack = np.abs(crack_src - 0.5) < 0.006 + 0.004 * mid        # thin ridged network
    patch = spectral_noise(N, 46, power=3.2, low=1) > 0.68     # repair patches
    agg = (fine > 0.72)[..., None]
    base = rgb((0.085, 0.085, 0.088)) * (0.8 + 0.4 * mid[..., None])
    base = np.where(patch[..., None], base * 0.7, base)
    alb = np.where(agg, base * 1.9 + 0.02, base)
    alb = np.where(crack[..., None], rgb((0.025, 0.025, 0.025)), alb)
    height = 0.35 + 0.45 * low + 0.06 * fine + 0.05 * mid - 0.3 * crack
    rough = np.clip(0.78 + 0.15 * fine - 0.1 * patch, 0, 1)
    save_set("asphalt", alb, height, rough, normal_strength=4.0)


def pavement():
    """Concrete paving slabs 0.5 m, moss in the joints."""
    yy, xx = grid()
    s = N / 2
    cx, cy = np.floor(xx / s).astype(int), np.floor(yy / s).astype(int)
    lu, lv = xx - cx * s, yy - cy * s
    gap = np.minimum(np.minimum(lu, s - lu), np.minimum(lv, s - lv))
    joint = gap < 5
    sid = cy * 2 + cx
    r1, r2, r3 = per_cell_random(sid, 51), per_cell_random(sid, 52), per_cell_random(sid, 53)
    fine = spectral_noise(N, 54, power=1.0, low=50)
    mid = spectral_noise(N, 55, power=2.2, low=3)
    moss_n = spectral_noise(N, 56, power=1.6, low=10)
    tilt = ((lu / s - 0.5) * (r1 - 0.5) + (lv / s - 0.5) * (r2 - 0.5)) * 0.25
    crackline = (np.abs(lu - lv * (0.6 + r3) - s * 0.2) < 1.5) & (r3 > 0.75)
    base = rgb((0.47, 0.46, 0.43)) * (0.85 + 0.2 * r1[..., None]) * (0.85 + 0.2 * fine[..., None]) * (0.8 + 0.3 * mid[..., None])
    moss = rgb((0.16, 0.19, 0.10)) * (0.7 + 0.5 * moss_n[..., None])
    edge_moss = (gap < 5 + 10 * moss_n ** 3)
    alb = np.where(edge_moss[..., None], moss, base)
    alb = np.where(crackline[..., None], base * 0.35, alb)
    height = np.where(joint, 0.15, 0.6 + tilt + 0.05 * fine) - 0.3 * crackline
    rough = np.where(edge_moss, 0.95, 0.86 + 0.08 * fine)
    save_set("pavement", alb, height, rough, normal_strength=6.0)


def painted_metal():
    """Livery paint over steel; chips expose rust that runs downward."""
    yy, xx = grid()
    chip_n = spectral_noise(N, 61, power=1.8, low=8)
    big = spectral_noise(N, 62, power=2.6, low=2)
    fine = spectral_noise(N, 63, power=1.0, low=60)
    chips = (chip_n * 0.7 + big * 0.45) > 0.83
    # rust streaks: smear the chip mask downward (rows increase downward)
    run = chips.astype(np.float64)
    acc = np.zeros_like(run)
    for k in range(1, 120, 3):
        acc = np.maximum(acc, np.roll(run, k, axis=0) * (1.0 - k / 120.0))
    streak_n = spectral_noise(N, 64, power=1.8, low=4, aniso=(5.0, 0.2))
    streaks = np.clip(acc * streak_n * 1.6, 0, 1)
    paint = rgb((0.82, 0.82, 0.80)) * (0.92 + 0.08 * fine[..., None])
    rust = rgb((0.30, 0.13, 0.06)) * (0.7 + 0.6 * fine[..., None])
    alb = np.where(chips[..., None], rust, paint)
    alb = alb * (1 - streaks[..., None] * 0.6) + rgb((0.28, 0.12, 0.05)) * streaks[..., None] * 0.6
    tint = np.where(chips, 0.0, 1.0 - streaks * 0.7)
    height = np.where(chips, 0.35, 0.6) + 0.04 * fine
    rough = np.where(chips, 0.9, 0.45 + 0.15 * big) + 0.2 * streaks
    save_set("painted_metal", alb, height, rough, tint=tint, normal_strength=5.0)


def shingles():
    """Asphalt roof shingles: 5 courses per metre, 3 tabs per metre, moss."""
    yy, xx = grid()
    pitch = N / 5
    row = np.floor(yy / pitch).astype(int)
    off = (row % 2) * (N / 6)
    xs = (xx + off) % N
    tab = np.floor(xs / (N / 3)).astype(int)
    u = xs - tab * (N / 3)
    v = (yy - row * pitch) / pitch
    slot = (np.abs(u) < 4) & (v > 0.45)
    tid = row * 3 + tab
    rnd = per_cell_random(tid, 71)
    gran = spectral_noise(N, 72, power=0.5, low=200)
    moss_n = spectral_noise(N, 73, power=2.4, low=2)
    base = rgb((0.16, 0.17, 0.17)) * (0.75 + 0.4 * rnd[..., None]) * (0.8 + 0.4 * gran[..., None])
    moss = (moss_n > 0.62)[..., None]
    alb = np.where(moss, rgb((0.17, 0.20, 0.11)) * (0.7 + 0.5 * gran[..., None]), base)
    alb = np.where(slot[..., None] | (v > 0.97)[..., None], alb * 0.35, alb)
    height = 0.3 + 0.6 * v + 0.05 * gran - 0.4 * slot
    height = np.where(v > 0.97, 0.1, height)
    rough = 0.88 + 0.08 * gran
    save_set("shingles", alb, height, rough, normal_strength=8.0)


def interior_plaster():
    """Water-damaged painted plaster for interiors (tinted)."""
    mid = spectral_noise(N, 81, power=2.4, low=2)
    fine = spectral_noise(N, 82, power=1.1, low=40)
    stain_n = spectral_noise(N, 83, power=2.8, low=1)
    stain = np.clip((stain_n - 0.62) * 5, 0, 1)
    ring = (np.abs(stain_n - 0.62) < 0.008)
    alb = rgb((0.78, 0.77, 0.72)) * (0.9 + 0.1 * fine[..., None]) * (0.85 + 0.15 * mid[..., None])
    alb = alb * (1 - stain[..., None] * 0.35) + rgb((0.25, 0.2, 0.1)) * stain[..., None] * 0.35
    alb = np.where(ring[..., None], alb * 0.6, alb)
    tint = 1.0 - stain * 0.8
    save_set("plaster", alb, 0.5 + 0.05 * fine + 0.03 * mid, 0.85 + 0.08 * fine, tint=tint, normal_strength=3.0)


# --------------------------------------------------------------------------
# Special textures
# --------------------------------------------------------------------------
def weeds_atlas():
    """2x2 atlas of alpha-card plants (Nov: half-dead grass, dock, thistle)."""
    size = 1024
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(91)
    q = size // 2
    palettes = [
        [(88, 96, 52), (120, 112, 66), (140, 124, 80), (70, 80, 44)],       # mixed grass
        [(132, 118, 78), (150, 132, 88), (110, 96, 62), (96, 104, 60)],     # dead grass
        [(64, 82, 40), (80, 96, 48), (56, 70, 36), (100, 104, 60)],         # green tufts
        [(90, 84, 56), (70, 74, 46), (116, 100, 70), (60, 64, 40)],          # dock/thistle
    ]
    for qi in range(4):
        ox, oy = (qi % 2) * q, (qi // 2) * q
        pal = palettes[qi]
        n_blades = 70 if qi < 3 else 26
        for _ in range(n_blades):
            bx = ox + q * 0.5 + rng.normal(0, q * 0.12)
            by = oy + q - 4
            length = q * rng.uniform(0.35, 0.92 if qi != 2 else 0.6)
            lean = rng.normal(0, 0.35)
            col = pal[rng.integers(len(pal))]
            width = rng.uniform(3, 7) if qi != 3 else rng.uniform(5, 10)
            pts = []
            for t in np.linspace(0, 1, 9):
                x = bx + math.sin(lean) * length * t + lean * length * 0.35 * t * t
                y = by - math.cos(lean) * length * t
                pts.append((x, y))
            for i in range(len(pts) - 1):
                w = max(1, int(width * (1 - i / len(pts))))
                d.line([pts[i], pts[i + 1]], fill=col + (255,), width=w)
            if qi == 3 and rng.random() < 0.5:      # seed heads / leaves
                tx, ty = pts[-1]
                r = rng.uniform(5, 11)
                d.ellipse([tx - r, ty - r, tx + r, ty + r], fill=(84, 66, 52, 255))
    img = img.filter(ImageFilter.SMOOTH)
    img.save(os.path.join(OUT, "weeds_atlas.png"), optimize=True)
    print("  weeds_atlas")


def fog_noise():
    n = spectral_noise(256, 101, power=3.0, low=1)
    n2 = spectral_noise(256, 102, power=2.0, low=3)
    v = np.clip(n * 0.8 + n2 * 0.3, 0, 1)
    Image.fromarray((v * 255).astype(np.uint8), "L").save(os.path.join(OUT, "fog_noise.png"), optimize=True)
    print("  fog_noise")


def glass_grime():
    """RGBA 512: dirt colour + alpha amount (thicker towards the bottom)."""
    n = 512
    yy = np.mgrid[0:n, 0:n][0] / n
    cloud = spectral_noise(n, 111, power=2.4, low=2)
    streak = spectral_noise(n, 112, power=2.0, low=2, aniso=(6.0, 0.15))
    speck = spectral_noise(n, 113, power=0.8, low=60) > 0.8
    a = np.clip(cloud * 0.55 + streak * 0.35 + yy * 0.25 - 0.25, 0, 1) + speck * 0.3
    col = np.stack([np.full_like(a, 0.32), np.full_like(a, 0.30), np.full_like(a, 0.26)], -1) * (0.8 + 0.3 * cloud[..., None])
    rgba = np.concatenate([col, np.clip(a, 0, 1)[..., None]], -1)
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "glass_grime.png"), optimize=True)
    print("  glass_grime")


def emblem():
    """Signal emblem used by the brightness calibration screen (white+alpha)."""
    s = 512
    img = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(img)
    c = s / 2
    d.ellipse([c - 34, c - 34, c + 34, c + 34], fill=255)
    for i, r in enumerate([96, 150, 204]):
        w = 26 - i * 4
        d.arc([c - r, c - r, c + r, c + r], start=-55, end=55, fill=255, width=w)
        d.arc([c - r, c - r, c + r, c + r], start=125, end=235, fill=255, width=w)
    img = img.filter(ImageFilter.GaussianBlur(1.2))
    rgba = Image.merge("RGBA", (Image.new("L", (s, s), 255),) * 3 + (img,))
    rgba.save(os.path.join(OUT, "emblem.png"), optimize=True)
    print("  emblem")


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    print(f"Writing to {OUT}")
    for fn in (brick, clapboard, concrete, asphalt, pavement, painted_metal, shingles,
               interior_plaster, weeds_atlas, fog_noise, glass_grime, emblem):
        fn()
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".png"))
    print(f"Done: {total / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
