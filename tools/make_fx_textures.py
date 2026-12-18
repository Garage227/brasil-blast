"""Procedural flipbook pages for fire FX (launch review Phase 1, 2026-12-18).

Writes art/fx/fireball_atlas.png and art/fx/flame_atlas.png: 4x4 frames of 128 px, RGBA,
colour baked in (white-hot core -> orange -> deep red -> sooty rim), alpha shaped by
turbulent noise. combat/effects.gd plays them on camera-facing particles over each
particle's life (particles_anim). Run: python3 tools/make_fx_textures.py
"""
import os
import numpy as np
from PIL import Image

N = 128
G = 4
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "fx")
rng = np.random.default_rng(1974)


def value_noise(size, cells, seed):
    r = np.random.default_rng(seed)
    g = r.random((cells + 1, cells + 1))
    g[-1, :] = g[0, :]
    g[:, -1] = g[:, 0]
    t = np.linspace(0, cells, size, endpoint=False)
    i = t.astype(int)
    f = t - i
    f = f * f * (3 - 2 * f)
    a = g[i][:, i]; b = g[i + 1][:, i]; c = g[i][:, i + 1]; d = g[i + 1][:, i + 1]
    fy = f[:, None]; fx = f[None, :]
    return (a * (1 - fy) + b * fy) * (1 - fx) + (c * (1 - fy) + d * fy) * fx


def fbm(size, seed, octaves=5):
    out = np.zeros((size, size))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += amp * value_noise(size, 4 * 2 ** o, seed + o)
        tot += amp
        amp *= 0.5
    return out / tot


FIRE = np.array([  # (heat, r, g, b)
    (0.00, 0.10, 0.07, 0.06),
    (0.18, 0.32, 0.08, 0.03),
    (0.38, 0.72, 0.18, 0.04),
    (0.58, 0.95, 0.42, 0.08),
    (0.78, 1.00, 0.72, 0.30),
    (1.00, 1.00, 0.96, 0.80),
])


def colour(heat):
    h = np.clip(heat, 0, 1)
    rgb = [np.interp(h, FIRE[:, 0], FIRE[:, k]) for k in (1, 2, 3)]
    return np.stack(rgb, -1)


def page(kind):
    y, x = np.mgrid[0:N, 0:N]
    u = (x + 0.5) / N * 2 - 1
    v = (y + 0.5) / N * 2 - 1
    atlas = np.zeros((N * G, N * G, 4), np.uint8)
    n1 = fbm(N * 2, 11)
    n2 = fbm(N * 2, 77)
    for f in range(G * G):
        t = f / (G * G - 1)
        ox = int(t * N * 0.9)
        noise = n1[ox:ox + N, :N] * 0.6 + n2[:N, ox:ox + N] * 0.4
        noise = np.clip((noise - 0.5) * 2.2 + 0.5, 0, 1)        # punchier lobes
        if kind == "ball":
            d = np.sqrt(u * u + (v * 1.05) ** 2)
            radius = 0.62 + 0.26 * t
            edge = radius + (noise - 0.5) * (0.42 + 0.2 * t)
            body = np.clip((edge - d) / 0.12, 0, 1)
            heat = (1 - d / max(radius, 1e-3)) * (1.3 - 1.2 * t) + (noise - 0.5) * 0.9
            heat = np.clip(heat + 0.25 * (1 - t), 0, 1)
            alpha = body * (1 - 0.55 * t ** 1.5)
        else:  # flame tongue: wide at the base, licking up, flickering
            vv = (v + 1) / 2                     # 0 top .. 1 bottom
            width = 0.15 + 0.55 * vv ** 0.7
            sway = (noise - 0.5) * 0.7 * (1 - vv) + 0.12 * np.sin(f * 1.7) * (1 - vv)
            d = np.abs(u - sway) / width
            body = np.clip((1.0 + (noise - 0.5) * 0.9 - d) / 0.35, 0, 1) * np.clip(vv * 3.2 - 0.2 + (noise - 0.5), 0, 1)
            heat = np.clip((1 - d) * (0.4 + 0.8 * vv) + (noise - 0.5) * 0.5, 0, 1)
            alpha = body * np.clip((1 - vv) * 7.0, 0, 1)        # soft foot, no hard cut
        rgb = colour(heat)
        px = np.concatenate([rgb, alpha[..., None]], -1)
        gx, gy = f % G, f // G
        atlas[gy * N:(gy + 1) * N, gx * N:(gx + 1) * N] = (np.clip(px, 0, 1) * 255).astype(np.uint8)
    return atlas


def ring():
    """A shock/dust ring seen from above: soft annulus with ragged edges."""
    S = 256
    y, x = np.mgrid[0:S, 0:S]
    u = (x + 0.5) / S * 2 - 1
    v = (y + 0.5) / S * 2 - 1
    d = np.sqrt(u * u + v * v)
    ang = np.arctan2(v, u)
    n = fbm(S, 5)
    rag = 0.06 * np.sin(ang * 13 + n * 6) + (n - 0.5) * 0.15
    a = np.clip(1 - np.abs(d - 0.78 - rag) / 0.16, 0, 1) ** 1.5 * (d < 1)
    a += np.clip(0.75 - d, 0, 1) * 0.35 * n
    img = np.zeros((S, S, 4))
    img[..., :3] = 0.78 + (n[..., None] - 0.5) * 0.2
    img[..., 3] = np.clip(a, 0, 1)
    return (img * 255).astype(np.uint8)


def scorch():
    S = 256
    y, x = np.mgrid[0:S, 0:S]
    u = (x + 0.5) / S * 2 - 1
    v = (y + 0.5) / S * 2 - 1
    d = np.sqrt(u * u + v * v)
    n = fbm(S, 31)
    a = np.clip((0.85 + (n - 0.5) * 0.6 - d) / 0.35, 0, 1) * 0.92
    img = np.zeros((S, S, 4))
    img[..., :3] = (0.05 + 0.06 * n)[..., None]
    img[..., 3] = a
    return (img * 255).astype(np.uint8)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(page("ball"), "RGBA").save(os.path.join(OUT, "fireball_atlas.png"))
    Image.fromarray(page("flame"), "RGBA").save(os.path.join(OUT, "flame_atlas.png"))
    Image.fromarray(ring(), "RGBA").save(os.path.join(OUT, "shock_ring.png"))
    Image.fromarray(scorch(), "RGBA").save(os.path.join(OUT, "scorch.png"))
    print("wrote", OUT)
