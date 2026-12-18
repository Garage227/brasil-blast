"""Leaf and bloom cards for the broadleaf street trees (launch review Phase 1, 2026-12-18):
trees to the kit palm standard (textured alpha-cut cards, foliage.gdshader) instead of the
faceted 'mushroom' clumps. Original, procedural: no source images.
Run: python3 tools/make_tree_textures.py  -> art/kit/trees/*.png (256 px, hard alpha)."""
import math, random
from PIL import Image, ImageDraw

OUT = "art/kit/trees/"
N = 256

def leaf_card(name, palette, n_leaves, leaf_len, leaf_w, seed, accent=None, accent_p=0.0, round_leaf=False, feathery=False):
    rnd = random.Random(seed)
    S = N * 2                                   # draw at 2x, downsample (alpha stays hard after the cut)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = S / 2
    for i in range(n_leaves):
        # Leaves gather in a ragged disc, denser in the middle, so the card edge reads as a clump.
        a = rnd.random() * math.tau
        r = (rnd.random() ** 0.7) * S * 0.44
        x, y = cx + math.cos(a) * r, cy + math.sin(a) * r
        ang = rnd.random() * math.tau
        L = leaf_len * S * rnd.uniform(0.7, 1.2)
        W = leaf_w * S * rnd.uniform(0.7, 1.2)
        col = palette[rnd.randrange(len(palette))]
        if accent and rnd.random() < accent_p:
            col = accent[rnd.randrange(len(accent))]
        shade = rnd.uniform(0.85, 1.12) * (1.05 - 0.25 * (y / S))     # lit from above
        c = tuple(max(0, min(255, int(v * shade))) for v in col) + (255,)
        if feathery:
            # Flamboyant: a fern-like frond of tiny leaflets along a rib.
            for k in range(9):
                t = (k / 8.0 - 0.5) * L
                px, py = x + math.cos(ang) * t, y + math.sin(ang) * t
                for sgn in (-1, 1):
                    qx = px + math.cos(ang + sgn * 1.2) * W * 0.9
                    qy = py + math.sin(ang + sgn * 1.2) * W * 0.9
                    d.line([(px, py), (qx, qy)], fill=c, width=max(2, int(W * 0.35)))
            continue
        pts = []
        for k in range(10):
            t = k / 9.0 * math.pi
            lx = math.cos(t) * L * 0.5
            ly = math.sin(t) * W * 0.5 * (1.0 if round_leaf else (0.6 + 0.4 * math.sin(t)))
            pts.append((lx, ly))
        pts += [(x2, -y2) for (x2, y2) in reversed(pts[1:-1])]
        ca, sa = math.cos(ang), math.sin(ang)
        poly = [(x + px * ca - py * sa, y + px * sa + py * ca) for (px, py) in pts]
        d.polygon(poly, fill=c)
        # A darker midrib.
        mid = tuple(int(v * 0.7) for v in c[:3]) + (255,)
        d.line([(x - ca * L * 0.45, y - sa * L * 0.45), (x + ca * L * 0.45, y + sa * L * 0.45)], fill=mid, width=2)
    img = img.resize((N, N), Image.LANCZOS)
    px = img.load()
    for yy in range(N):
        for xx in range(N):
            r_, g_, b_, a_ = px[xx, yy]
            px[xx, yy] = (r_, g_, b_, 255 if a_ > 110 else 0)
    img.save(OUT + name + ".png")

def bark(name, base, seed):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (64, 256), base + (255,))
    d = ImageDraw.Draw(img)
    for i in range(70):
        x = rnd.randrange(64)
        y0 = rnd.randrange(256)
        L = rnd.randrange(20, 90)
        k = rnd.uniform(0.6, 1.25)
        c = tuple(max(0, min(255, int(v * k))) for v in base) + (255,)
        d.line([(x, y0), (x + rnd.randrange(-3, 4), y0 + L)], fill=c, width=rnd.choice([1, 2, 3]))
    img.save(OUT + name + ".png")

GREEN = [(44, 92, 36), (58, 110, 42), (36, 80, 32), (70, 122, 48), (50, 100, 38)]
DARK = [(30, 70, 30), (40, 84, 34), (26, 60, 28), (48, 94, 38)]
leaf_card("amendoeira", GREEN, 70, 0.16, 0.09, 1, accent=[(176, 56, 26), (210, 110, 30), (190, 80, 24)], accent_p=0.16, round_leaf=True)
leaf_card("figueira", DARK, 140, 0.09, 0.05, 2)
leaf_card("flamboyant_folha", [(64, 118, 44), (78, 130, 50), (56, 104, 40)], 60, 0.18, 0.025, 3, feathery=True)
leaf_card("flamboyant_flor", [(226, 52, 22), (240, 86, 26), (204, 36, 20)], 120, 0.07, 0.06, 4, accent=[(78, 130, 50)], accent_p=0.25, round_leaf=True)
leaf_card("ipe_amarelo", [(250, 210, 40), (240, 190, 26), (255, 226, 80)], 150, 0.06, 0.05, 5, round_leaf=True)
leaf_card("ipe_roxo", [(200, 104, 170), (178, 82, 152), (220, 134, 190)], 150, 0.06, 0.05, 6, round_leaf=True)
bark("casca", (88, 76, 64), 7)
print("tree textures written")
