#!/usr/bin/env python3
"""Seamless procedural textures (numpy). Output PNGs in game/assets/textures (imported VRAM-compressed by Godot)."""
import os, numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "assets", "textures"); os.makedirs(OUT, exist_ok=True)
N = 512

def pnoise(n, beta, seed):
    """periodic (tileable) power-law noise in [0,1]"""
    rng = np.random.default_rng(seed)
    f = np.fft.fftfreq(n)[:, None] ** 2 + np.fft.fftfreq(n)[None, :] ** 2
    f[0, 0] = 1
    spec = (rng.standard_normal((n, n)) + 1j * rng.standard_normal((n, n))) / f ** (beta / 2)
    spec[0, 0] = 0
    x = np.real(np.fft.ifft2(spec)); x -= x.min(); return x / x.max()
def band(n, lo, hi, seed):
    rng = np.random.default_rng(seed)
    fx = np.fft.fftfreq(n) * n; r = np.sqrt(fx[:, None] ** 2 + fx[None, :] ** 2)
    spec = (rng.standard_normal((n, n)) + 1j * rng.standard_normal((n, n))) * ((r >= lo) & (r <= hi))
    x = np.real(np.fft.ifft2(spec)); x -= x.min(); return x / (x.max() + 1e-9)
def cells(n, count, seed):
    rng = np.random.default_rng(seed); pts = rng.random((count, 2)) * n
    yy, xx = np.mgrid[0:n, 0:n]; d = np.full((n, n), 1e9); d2 = np.full((n, n), 1e9)
    for px, py in pts:
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                dd = (xx - px - ox) ** 2 + (yy - py - oy) ** 2
                d2 = np.where(dd < d, d, np.minimum(d2, dd)); d = np.minimum(d, dd)
    return np.sqrt(d), np.sqrt(d2)
def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h); l = np.sqrt(dx ** 2 + dy ** 2 + 1)
    return np.stack([(-dx / l) * 0.5 + 0.5, (-dy / l) * 0.5 + 0.5, nz / l * 0.5 + 0.5], -1)
def save(name, arr):
    arr = np.clip(arr, 0, 1); img = Image.fromarray((arr * 255).astype(np.uint8)); img.save(os.path.join(OUT, name + ".png"), optimize=True)
def rgb(base, var, h): return np.clip(np.array(base)[None, None, :] * (1 - var + var * 2 * h[..., None]), 0, 1)

# asphalt: fine aggregate + larger tone variation + few cracks
fine = band(N, 80, 256, 1); mid = pnoise(N, 2.2, 2); spk = (band(N, 120, 256, 3) > 0.72) * 0.25
h = 0.55 * fine + 0.35 * mid + spk
d1, d2 = cells(N, 14, 4); crack = np.clip(1 - (d2 - d1) / 2.5, 0, 1) * (pnoise(N, 2.0, 5) > 0.55)
h = h - crack * 0.5
save("asphalt", rgb([0.20, 0.20, 0.21], 0.35, h)); save("asphalt_n", normal_from_height(h, 3.0))
# concrete
h = 0.6 * pnoise(N, 2.4, 6) + 0.4 * band(N, 60, 256, 7)
save("concrete", rgb([0.62, 0.61, 0.58], 0.18, h)); save("concrete_n", normal_from_height(h, 1.5))
# grass
blades = band(N, 90, 256, 8); patch = pnoise(N, 2.5, 9)
g = np.stack([0.20 + 0.10 * patch + 0.07 * blades, 0.30 + 0.12 * patch + 0.10 * blades, 0.13 + 0.05 * blades], -1)
save("grass", g); save("grass_n", normal_from_height(blades * 0.7 + patch * 0.3, 2.0))
# sand with ripples
yy, xx = np.mgrid[0:N, 0:N] / N; rip = 0.5 + 0.5 * np.sin(2 * np.pi * (yy * 18 + 1.2 * pnoise(N, 3.0, 10)))
h = 0.5 * band(N, 100, 256, 11) + 0.35 * rip + 0.15 * pnoise(N, 2.5, 12)
save("sand", rgb([0.86, 0.77, 0.58], 0.12, h)); save("sand_n", normal_from_height(h, 1.2))
# rock
d1, d2 = cells(N, 30, 13); strata = 0.5 + 0.5 * np.sin(2 * np.pi * (yy * 9 + 0.8 * pnoise(N, 2.5, 14)))
h = 0.4 * pnoise(N, 2.0, 15) + 0.25 * strata + 0.2 * np.clip((d2 - d1) / 12, 0, 1) + 0.15 * band(N, 60, 256, 16)
save("rock", rgb([0.50, 0.47, 0.43], 0.35, h)); save("rock_n", normal_from_height(h, 4.0))
# dirt
h = 0.5 * pnoise(N, 2.2, 17) + 0.3 * band(N, 70, 256, 18) + 0.2 * (band(N, 30, 60, 19) > 0.7)
save("dirt", rgb([0.42, 0.32, 0.22], 0.3, h))
# generic noise RGBA for shaders (R low, G mid, B high, A cells)
d1, d2 = cells(N, 40, 20)
nz = np.stack([pnoise(N, 3.0, 21), pnoise(N, 2.0, 22), band(N, 60, 256, 23), np.clip(d1 / 40, 0, 1)], -1)
save("noise", nz)
# leaves / foliage detail
lv = band(N, 40, 120, 24); save("foliage", rgb([0.20, 0.42, 0.14], 0.4, lv))
print("textures:", sorted(os.listdir(OUT)))
