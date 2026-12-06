"""Cel-shaded breakout block generator: materials x sizes x damage stages."""
import numpy as np, json, os, sys, math
from PIL import Image, ImageDraw, ImageChops

D = 8                     # design units per 1x pixel
R, OL, BV = 40, 16, 30    # corner radius, outline, bevel (design units, constant across sizes)
M = OL + BV
STATES = ["0_intact", "1_cracked", "2_damaged", "3_broken", "4_shattered"]
SIZES = [(64, 32), (96, 32), (128, 32), (128, 64), (192, 64), (256, 64), (64, 64), (128, 128), (32, 64), (64, 128)]


def lt(c, t): return tuple(int(v + (255 - v) * t) for v in c)
def dk(c, t): return tuple(int(v * t) for v in c)


def palette(face, outline=None, **kw):
    p = dict(face=face, face_sh=dk(face, 0.9), outline=outline or dk(face, 0.28),
             bev=[lt(face, 0.32), lt(face, 0.16), dk(face, 0.7), dk(face, 0.83)], glint=lt(face, 0.85))
    p.update(kw); return p


def tapered(points, wmax, taper=(0.25, 0.25)):
    pts = np.array(points, float); n = len(pts)
    if n < 2: return []
    t = np.linspace(0, 1, n)
    a0 = t / taper[0] if taper[0] else np.ones(n); a1 = (1 - t) / taper[1] if taper[1] else np.ones(n)
    wid = wmax * np.clip(np.minimum(a0, a1), 0, 1)
    tg = np.gradient(pts, axis=0); tg /= np.linalg.norm(tg, axis=1, keepdims=True) + 1e-9
    nr = np.stack([-tg[:, 1], tg[:, 0]], 1)
    return [tuple(p) for p in np.vstack([pts + nr * wid[:, None] / 2, (pts - nr * wid[:, None] / 2)[::-1]])]


def blob(cx, cy, rx, ry, r, n=8, jit=0.25):
    out = []
    for i in range(n):
        a = i / n * 2 * math.pi + r.uniform(-0.2, 0.2); k = 1 + r.uniform(-jit, jit)
        out.append((cx + math.cos(a) * rx * k, cy + math.sin(a) * ry * k))
    return out


_bev_cache = {}
def bevel_map(W, H):
    if (W, H) not in _bev_cache:
        yy, xx = np.mgrid[0:H, 0:W].astype(np.int32)
        _bev_cache[(W, H)] = np.argmin(np.stack([yy, xx // 2, (H - 1 - yy), (W - 1 - xx) // 2]), 0)
    return _bev_cache[(W, H)]


# ---------------------------------------------------------------- textures
def tex_wood(ctx):
    d, r, W, H, L, A, xy = ctx["d"], ctx["r"], ctx["W"], ctx["H"], ctx["L"], ctx["A"], ctx["xy"]
    GRAIN = (150, 88, 40); knot = None
    if L >= 500:
        ks = min(1.0, A / 512); knot = (r.uniform(0.3, 0.75) * L, r.uniform(0.38, 0.62) * A, ks)
    n = max(2, round((A - 2 * M) / 105))
    acr = np.linspace(M + (A - 2 * M) / (2 * n), A - M - (A - 2 * M) / (2 * n), n) + r.uniform(-14, 14, n)
    for c0 in acr:
        a0 = r.uniform(M - 30, M + 0.35 * (L - 2 * M)); a1 = r.uniform(a0 + 0.45 * (L - 2 * M), L - M + 30)
        al = np.linspace(a0, a1, 80); cc = c0 + 6 * np.sin(al / r.uniform(55, 85) + r.uniform(0, 6))
        if knot:
            ka, kc, ks = knot; dc = cc - kc
            cc = cc + 70 * ks * np.exp(-((al - ka) / (150 * ks)) ** 2) * np.sign(dc) * np.exp(-(dc / (110 * ks)) ** 2)
        d.polygon(tapered([xy(a, c) for a, c in zip(al, cc)], r.uniform(7, 9.5)), fill=GRAIN)
    if knot:
        ka, kc, ks = knot; kx, ky = xy(ka, kc)
        for ra, rc, wd in [(58, 30, 8), (32, 16, 7)]:
            rx, ry = xy(ra * ks, rc * ks); d.ellipse([kx - rx, ky - ry, kx + rx, ky + ry], outline=GRAIN, width=max(5, int(wd * ks)))
        rx, ry = xy(12 * ks, 6 * ks); d.ellipse([kx - rx, ky - ry, kx + rx, ky + ry], fill=GRAIN)


def tex_stone(ctx, density=1.0):
    d, r, W, H, p = ctx["d"], ctx["r"], ctx["W"], ctx["H"], ctx["p"]
    n = int(np.clip((W - 2 * M) * (H - 2 * M) / (150 * 150) * density, 2, 14))
    dark, rim = dk(p["face"], 0.86), lt(p["face"], 0.22)
    for _ in range(n):
        cx, cy = r.uniform(M, W - M), r.uniform(M, H - M)
        rx = r.uniform(28, 70); ry = rx * r.uniform(0.45, 0.8)
        pts = blob(cx, cy, rx, ry, r, n=7, jit=0.3)
        d.polygon([(x, y + 7) for x, y in pts], fill=rim)       # lit lower lip of the pit
        d.polygon(pts, fill=dark)
    for _ in range(n * 2):                                      # speckles
        cx, cy, s = r.uniform(M, W - M), r.uniform(M, H - M), r.uniform(4, 8)
        d.ellipse([cx - s, cy - s * 0.7, cx + s, cy + s * 0.7], fill=dark if r.random() < 0.6 else rim)


def tex_clay(ctx):
    d, r, W, H, L, A, xy, p = ctx["d"], ctx["r"], ctx["W"], ctx["H"], ctx["L"], ctx["A"], ctx["xy"], ctx["p"]
    line = dk(p["face"], 0.84); lite = lt(p["face"], 0.18)
    n = max(1, round((A - 2 * M) / 140))
    for c0 in np.linspace(M + (A - 2 * M) / (2 * n), A - M - (A - 2 * M) / (2 * n), n) + r.uniform(-12, 12, n):
        a0 = r.uniform(M, M + 0.3 * (L - 2 * M)); a1 = r.uniform(a0 + 0.35 * (L - 2 * M), L - M)
        al = np.linspace(a0, a1, 40); cc = c0 + 3 * np.sin(al / 120 + r.uniform(0, 6))
        d.polygon(tapered([xy(a, c + 5) for a, c in zip(al, cc)], 6), fill=lite)
        d.polygon(tapered([xy(a, c) for a, c in zip(al, cc)], 7), fill=line)
    for _ in range(int(np.clip((W - 2 * M) * (H - 2 * M) / (110 * 110), 2, 14))):  # pores
        cx, cy, s = r.uniform(M + 10, W - M - 10), r.uniform(M + 10, H - M - 10), r.uniform(5, 10)
        d.ellipse([cx - s, cy - s * 0.6 + 4, cx + s, cy + s * 0.6 + 4], fill=lite)
        d.ellipse([cx - s, cy - s * 0.6, cx + s, cy + s * 0.6], fill=line)


def ore_nuggets(ctx, col, dark, light, glint=False, size=1.0, density=1.0):
    d, r, W, H = ctx["d"], ctx["r"], ctx["W"], ctx["H"]
    k = max(0.65, min(1.0, min(W, H) / 512)) * size
    n = int(np.clip((W - 2 * M) * (H - 2 * M) / (230 * 230) * density, 2, 10))
    centers = []
    for _ in range(n * 6):
        if len(centers) >= n: break
        c = (r.uniform(M + 40 * k, W - M - 40 * k), r.uniform(M + 34 * k, H - M - 34 * k))
        if all(math.dist(c, o) > 120 * k for o in centers): centers.append(c)
    for cx, cy in centers:
        for _ in range(r.integers(2, 5)):
            x, y = cx + r.uniform(-45, 45) * k, cy + r.uniform(-28, 28) * k; s = r.uniform(14, 28) * k
            pts = blob(x, y, s, s * r.uniform(0.7, 1.0), r, n=r.integers(5, 7), jit=0.22)
            big = [(x + (px - x) * 1.0 + (8 if px > x else -8) * k, y + (py - y) + (7 if py > y else -7) * k) for px, py in pts]
            d.polygon(big, fill=dark)
            d.polygon(pts, fill=col)
            d.polygon([(x + (px - x) * 0.5 - s * 0.25, y + (py - y) * 0.5 - s * 0.3) for px, py in pts], fill=light)
            if glint and r.random() < 0.5:
                gx, gy, g = x - s * 0.35, y - s * 0.45, 9 * k
                d.polygon([(gx, gy - g), (gx + g * 0.3, gy - g * 0.3), (gx + g, gy), (gx + g * 0.3, gy + g * 0.3),
                           (gx, gy + g), (gx - g * 0.3, gy + g * 0.3), (gx - g, gy), (gx - g * 0.3, gy - g * 0.3)], fill=(255, 252, 230))


def tex_iron(ctx):
    tex_stone(ctx, 0.7); ore_nuggets(ctx, (214, 158, 118), (120, 70, 48), (242, 204, 170), size=1.35, density=0.8)
def tex_coal(ctx):
    tex_stone(ctx, 0.7); ore_nuggets(ctx, (46, 46, 54), (22, 22, 26), (104, 106, 122), size=1.45, density=0.8)
def tex_gold(ctx):
    tex_stone(ctx, 0.7); ore_nuggets(ctx, (250, 198, 46), (156, 98, 18), (255, 238, 140), glint=True, size=1.35, density=0.8)


def lava_layers(d, pts, w):
    for f, c in [(1.0, (110, 22, 14)), (0.62, (255, 112, 28)), (0.28, (255, 228, 120))]:
        poly = tapered(pts, w * f, (0.2, 0.2))
        if poly: d.polygon(poly, fill=c)


def tex_magma(ctx):
    d, r, W, H = ctx["d"], ctx["r"], ctx["W"], ctx["H"]
    tex_stone(ctx, 0.6)
    n = int(np.clip((W + H) / 420, 2, 6)); k = max(0.7, min(1.0, min(W, H) / 512))
    for _ in range(n):
        side = r.integers(0, 4)
        x, y = [(r.uniform(M, W - M), M + 4), (M + 4, r.uniform(M, H - M)), (r.uniform(M, W - M), H - M - 4), (W - M - 4, r.uniform(M, H - M))][side]
        ang = math.atan2(H / 2 - y, W / 2 - x) + r.uniform(-0.5, 0.5); pts = [(x, y)]
        for _ in range(r.integers(8, 14)):
            ang += r.normal(0, 0.4); s = r.uniform(32, 56)
            x += math.cos(ang) * s; y += math.sin(ang) * s; pts.append((x, y))
            if r.random() < 0.25:
                ba = ang + r.choice([-1, 1]) * r.uniform(0.6, 1.1); bx, by = x, y; bp = [(bx, by)]
                for _ in range(r.integers(2, 4)):
                    ba += r.normal(0, 0.3); bx += math.cos(ba) * 32; by += math.sin(ba) * 32; bp.append((bx, by))
                lava_layers(d, bp, 16 * k)
        lava_layers(d, pts, r.uniform(26, 34) * k)
    for _ in range(int(np.clip(W * H / 400000, 1, 4))):  # small lava pools
        cx, cy, s = r.uniform(M + 30, W - M - 30), r.uniform(M + 30, H - M - 30), r.uniform(14, 22) * k
        for f, c in [(1.0, (110, 22, 14)), (0.7, (255, 112, 28)), (0.35, (255, 228, 120))]:
            d.polygon(blob(cx, cy, s * f, s * 0.7 * f, np.random.default_rng(int(cx)), n=7, jit=0.15), fill=c)


def tex_crystal(ctx):
    d, r, W, H, p = ctx["d"], ctx["r"], ctx["W"], ctx["H"], ctx["p"]
    f = p["face"]; tones = [lt(f, 0.28), lt(f, 0.12), f, dk(f, 0.88), dk(f, 0.78)]
    nx, ny = max(2, round(W / 190)), max(2, round(H / 170))
    gx = np.linspace(-20, W + 20, nx + 1); gy = np.linspace(-20, H + 20, ny + 1)
    P = np.zeros((ny + 1, nx + 1, 2))
    for j in range(ny + 1):
        for i in range(nx + 1):
            jx = r.uniform(-0.3, 0.3) * (gx[1] - gx[0]) if 0 < i < nx else 0
            jy = r.uniform(-0.3, 0.3) * (gy[1] - gy[0]) if 0 < j < ny else 0
            P[j, i] = (gx[i] + jx, gy[j] + jy)
    for j in range(ny):
        for i in range(nx):
            a, b, c, e = P[j, i], P[j, i + 1], P[j + 1, i + 1], P[j + 1, i]
            tris = [(a, b, c), (a, c, e)] if (i + j) % 2 == 0 else [(a, b, e), (b, c, e)]
            for t in tris:
                cx, cy = np.mean(t, 0); g = 1 - (cx / W * 0.5 + cy / H * 0.8)   # lit from top-left
                idx = int(np.clip(round((1 - g) * 3 + r.uniform(-1.2, 1.2)), 0, 4))
                d.polygon([tuple(v) for v in t], fill=tones[idx])
    shine = lt(f, 0.6)
    for x0, wd in [(0.18, 60), (0.30, 26)]:
        x = W * x0; d.polygon([(x, -10), (x + wd, -10), (x + wd - H * 0.6, H + 10), (x - H * 0.6, H + 10)], fill=shine)
    for _ in range(int(np.clip(W * H / 250000, 1, 4))):
        sx, sy, s = r.uniform(M + 20, W - M - 20), r.uniform(M + 20, H - M - 20), r.uniform(14, 22)
        d.polygon([(sx, sy - s), (sx + s * 0.22, sy - s * 0.22), (sx + s, sy), (sx + s * 0.22, sy + s * 0.22),
                   (sx, sy + s), (sx - s * 0.22, sy + s * 0.22), (sx - s, sy), (sx - s * 0.22, sy - s * 0.22)], fill=(255, 255, 255))


def moss_overlay(img, ctx, outer, inner):
    r, W, H = ctx["r"], ctx["W"], ctx["H"]
    OUTL, DARK, MID, LIGHT = (30, 50, 22), (66, 100, 38), (96, 136, 50), (138, 172, 70)
    k = max(0.6, min(1.0, min(W, H) / 512))
    clumps = []   # (cx, cy, radius)
    span = [(0, 1), (0, r.uniform(0.55, 0.8)), (r.uniform(0.2, 0.45), 1)][r.integers(0, 3)]
    x = W * span[0] - 10
    while x < W * span[1] + 10:   # main cushion along the top edge, uneven depth
        rad = r.uniform(30, 60) * k; clumps.append((x, r.uniform(14, 56) * k, rad))
        if r.random() < 0.5:      # creeping lobe further down the face
            clumps.append((x + r.uniform(-10, 10), r.uniform(70, 120) * k, r.uniform(18, 30) * k))
        x += rad * r.uniform(0.7, 1.1)
    side = r.integers(0, 2)       # moss creeping down one side
    sx = OL + 10 if side == 0 else W - OL - 10
    for j in range(r.integers(1, 4)):
        clumps.append((sx, r.uniform(40, 40 + (H - 120) * 0.6) * (1 + j * 0.3), r.uniform(16, 28) * k))
    for _ in range(r.integers(1, 3)):  # tufts along the lower edge
        bx = r.uniform(0.08, 0.92) * W
        for j in range(r.integers(2, 4)):
            clumps.append((bx + j * r.uniform(18, 30) * k, H - r.uniform(4, 16), r.uniform(14, 26) * k))
    for _ in range(int(np.clip(W * H / 500000, 0, 3))):  # small patches on the face
        px, py = r.uniform(M + 30, W - M - 30), r.uniform(H * 0.4, H - M - 20)
        for j in range(r.integers(2, 4)):
            clumps.append((px + j * 16 * k, py + r.uniform(-8, 8), r.uniform(10, 17) * k))
    def mask(grow=0, dx=0, dy=0, scale=1.0, frac=1.0):
        m = Image.new("L", (W, H), 0); md = ImageDraw.Draw(m)
        for i, (cx, cy, rad) in enumerate(clumps):
            if frac < 1 and (i * 7919) % 100 >= frac * 100: continue
            cx, cy, rr_ = cx + dx * rad, cy + dy * rad, rad * scale + grow
            md.ellipse([cx - rr_, cy - rr_, cx + rr_, cy + rr_], fill=255)
        return m
    mo, mdk = mask(7), mask()
    mm = ImageChops.multiply(mask(0, -0.05, -0.18, 0.92), mdk)     # lit top of each clump
    ml = ImageChops.multiply(mask(0, -0.3, -0.42, 0.38, 0.6), mm)  # small highlight on some clumps
    ring = ImageChops.subtract(outer, inner)
    img.paste(OUTL, (0, 0), ImageChops.multiply(mo, inner))
    img.paste(OUTL, (0, 0), ImageChops.multiply(ring, mo))
    for col, m in [(DARK, mdk), (MID, mm), (LIGHT, ml)]:
        img.paste(col, (0, 0), ImageChops.multiply(m, inner))
    d = ImageDraw.Draw(img)        # a few blade strokes poking out of the cushion
    for cx, cy, rad in clumps[:: max(1, len(clumps) // 6)]:
        if cy > H * 0.6: continue
        bx, by = cx + r.uniform(-rad * 0.4, rad * 0.4), cy + rad * 0.9
        d.line([(bx, by - 6), (bx + r.uniform(-6, 6), by + r.uniform(10, 18) * k)], fill=OUTL, width=5)


STONE = (150, 150, 160)
MATS = {
    "wood":    dict(p=palette((214, 148, 78), outline=(58, 30, 14), bev=[(244, 190, 116), (228, 170, 98), (150, 90, 44), (176, 110, 54)], glint=(255, 240, 214)),
                    tex=tex_wood, style="grain", crack=[(1, (52, 26, 10))], lip=(246, 212, 158), inner=(222, 180, 120), inner_line=(52, 26, 10)),
    "stone":   dict(p=palette(STONE, outline=(44, 44, 54)), tex=tex_stone, style="rock", crack=[(1, (38, 38, 46))], lip=lt(STONE, 0.4), inner=lt(STONE, 0.22), inner_line=(38, 38, 46)),
    "clay":    dict(p=palette((196, 106, 70), outline=(64, 28, 16)), tex=tex_clay, style="rock", crack=[(1, (66, 28, 16))], lip=(236, 160, 120), inner=(222, 140, 100), inner_line=(66, 28, 16)),
    "moss":    dict(p=palette((140, 148, 146), outline=(40, 46, 44)), tex=tex_stone, style="rock", crack=[(1, (36, 40, 38))], lip=lt((140, 148, 146), 0.4), inner=lt((140, 148, 146), 0.22), inner_line=(36, 40, 38), moss=True),
    "iron_ore": dict(p=palette(STONE, outline=(44, 44, 54)), tex=tex_iron, style="rock", crack=[(1, (38, 38, 46))], lip=lt(STONE, 0.4), inner=lt(STONE, 0.22), inner_line=(38, 38, 46)),
    "coal":    dict(p=palette((136, 136, 146), outline=(36, 36, 44)), tex=tex_coal, style="rock", crack=[(1, (30, 30, 36))], lip=lt((136, 136, 146), 0.4), inner=lt((136, 136, 146), 0.2), inner_line=(30, 30, 36)),
    "gold_ore": dict(p=palette((156, 150, 146), outline=(48, 44, 46)), tex=tex_gold, style="rock", crack=[(1, (40, 38, 40))], lip=lt((156, 150, 146), 0.4), inner=lt((156, 150, 146), 0.22), inner_line=(40, 38, 40)),
    "magma":   dict(p=palette((82, 62, 64), outline=(30, 16, 16), bev=[(120, 96, 96), (100, 78, 80), (52, 36, 38), (64, 46, 48)], glint=(200, 170, 160)),
                    tex=tex_magma, style="rock", crack=[(1, (60, 10, 8)), (0.62, (255, 112, 28)), (0.28, (255, 228, 120))], lip=None,
                    inner=(255, 128, 36), inner_line=(255, 222, 110)),
    "crystal": dict(p=palette((156, 92, 214), outline=(52, 22, 86), bev=[(214, 170, 248), (186, 132, 236), (96, 50, 150), (122, 68, 178)], glint=(255, 255, 255)),
                    tex=tex_crystal, style="glass", crack=[(1, (44, 12, 78))], lip=(255, 255, 255), inner=(226, 196, 250), inner_line=(64, 24, 104), no_shadow=True),
}


# ---------------------------------------------------------------- damage
def walk(style, start, ang0, length, r, bounds, lane=None):
    x, y = start; pts = [(x, y)]; trav = 0; ang = ang0
    x0, y0, x1, y1 = bounds
    while trav < length:
        if style == "grain":
            step = r.uniform(18, 34); a = ang0 + r.normal(0, 0.28)
        elif style == "rock":
            step = r.uniform(24, 46)
            ang += r.choice([-1, 1]) * r.uniform(0.45, 0.9) if r.random() < 0.35 else r.normal(0, 0.1)
            ang = ang0 + float(np.clip(ang - ang0, -1.0, 1.0)); a = ang
        else:  # glass: long straight shards
            step = r.uniform(40, 70); ang += r.normal(0, 0.22); ang = ang0 + float(np.clip(ang - ang0, -0.7, 0.7)); a = ang
        nx, ny = x + math.cos(a) * step, y + math.sin(a) * step
        if style == "grain" and lane is not None:
            if abs(math.cos(ang0)) > 0.5: ny += (lane - ny) * 0.08
            else: nx += (lane - nx) * 0.08
        cx, cy = min(max(nx, x0), x1), min(max(ny, y0), y1)
        pts.append((cx, cy)); trav += step; x, y = cx, cy
        if (cx, cy) != (nx, ny) and len(pts) > 3: break
    return pts


def make_crack(style, start, ang0, length, wmax, seed, nbranch, bounds, lane=None):
    r = np.random.default_rng(seed)
    main = walk(style, start, ang0, length, r, bounds, lane)
    spread = {"grain": (0.25, 0.5), "rock": (0.6, 1.1), "glass": (0.5, 0.9)}[style]
    blen = {"grain": 90, "rock": 80, "glass": 110}[style]
    br = []
    for _ in range(nbranch):
        if len(main) < 4: break
        i = int(r.integers(1, len(main) - 2))
        dx, dy = np.subtract(main[i + 1], main[i]); a = math.atan2(dy, dx) + r.choice([-1, 1]) * r.uniform(*spread)
        br.append((i, walk(style if style != "grain" else "glass", main[i], a, blen * r.uniform(0.7, 1.3), r, bounds)))
    return dict(main=main, br=br, w=wmax)


def crack_polys(c, frac):
    n = max(2, math.ceil(frac * len(c["main"])))
    polys = [tapered(c["main"][:n], c["w"] * (0.8 if frac < 1 else 1), (0, 0.85))]
    for i, bp in c["br"]:
        if i < n - 1 and frac >= 1: polys.append(tapered(bp, c["w"] * 0.45, (0, 0.9)))
    return [p for p in polys if p]


def draw_cracks(im, mat, cracks):
    dd = ImageDraw.Draw(im)
    allp = [p for c, f in cracks for p in [(q, c["w"]) for q in crack_polys(c, f)]]
    if mat["lip"]:
        for poly, _ in allp: dd.polygon([(x + 2, y + 5) for x, y in poly], fill=mat["lip"])
    for c, f in cracks:   # layered fills (magma glows)
        for fac, col in mat["crack"]:
            cc = dict(c, w=c["w"] * fac)
            for poly in crack_polys(cc, f): dd.polygon(poly, fill=col)


def chip(im, alpha, poly, anchor, grow, mat, outline, inner_mask):
    W, H = im.size; dd = ImageDraw.Draw(im); ax, ay = anchor
    big = [(ax + (x - ax) * grow, ay + (y - ay) * grow) for x, y in poly]
    m = Image.new("L", (W, H), 0); ImageDraw.Draw(m).polygon(big, fill=255)
    im.paste(mat["inner"], (0, 0), ImageChops.multiply(m, inner_mask))
    dd.line(big[1:-1], fill=mat["inner_line"], width=5, joint="curve")
    dd.line(poly[1:-1], fill=outline, width=OL * 2, joint="curve")
    a = alpha.copy(); ImageDraw.Draw(a).polygon(poly, fill=0); return a


# ---------------------------------------------------------------- block
def make_block(mat_name, w1, h1, seed):
    mat = MATS[mat_name]; p = mat["p"]
    W, H = w1 * D, h1 * D; r = np.random.default_rng(seed)
    vert = H > W; L, A = (H, W) if vert else (W, H)
    xy = (lambda a, c: (c, a)) if vert else (lambda a, c: (a, c))
    def rr(inset, rad):
        m = Image.new("L", (W, H), 0)
        ImageDraw.Draw(m).rounded_rectangle([inset, inset, W - inset - 1, H - inset - 1], rad, fill=255); return m
    outer, inner, face = rr(0, R), rr(OL, R - OL), rr(M, 12)

    img = Image.new("RGBA", (W, H), p["outline"] + (255,))
    near = bevel_map(W, H); bev = np.zeros((H, W, 3), np.uint8)
    for i, c in enumerate(p["bev"]): bev[near == i] = c
    img.paste(Image.fromarray(bev, "RGB"), (0, 0), inner)

    fl = Image.new("RGB", (W, H), p["face"]); d = ImageDraw.Draw(fl)
    if not mat.get("no_shadow"):
        xs = np.linspace(0, W, 80); ph = r.uniform(0, 6); sh_y = H - max(70, H * 0.30)
        d.polygon([(x, sh_y + 10 * math.sin(x / 90 + ph)) for x in xs] + [(W, H), (0, H)], fill=p["face_sh"])
    ctx = dict(d=d, r=r, W=W, H=H, L=L, A=A, xy=xy, p=p)
    mat["tex"](ctx)
    img.paste(fl, (0, 0), face)

    g = ImageDraw.Draw(img)
    gl = min(230, (W - 2 * R) * 0.3); g.line([(R + 30, 32), (R + 30 + gl, 32)], fill=p["glint"], width=9)
    g.ellipse([R + 46 + gl, 27, R + 56 + gl, 37], fill=p["glint"])
    g.line([(30, R + 40), (30, R + 40 + min(90, (H - 2 * R) * 0.35))], fill=p["glint"], width=7)
    if mat.get("moss"): moss_overlay(img, ctx, outer, inner)

    # damage plan (cumulative)
    style = mat["style"]; ws = max(0.7, min(1.0, A / 512)); bounds = (OL + 14, OL + 14, W - OL - 14, H - OL - 14)
    lane = lambda f: M + f * (A - 2 * M)
    lanes = [0.22, 0.5, 0.78] if A >= 400 else [0.3, 0.7, 0.5]; r.shuffle(lanes)
    endA = xy(L - OL - 4, lane(lanes[0])); endB = xy(OL + 4, lane(lanes[1]))
    angA = -math.pi / 2 if vert else math.pi; angB = math.pi / 2 if vert else 0.0
    if style == "grain":
        cA = make_crack("grain", endA, angA, 0.55 * L, 26 * ws, seed + 1, 3, bounds, endA[0] if vert else endA[1])
        cB = make_crack("grain", endB, angB, 0.38 * L, 22 * ws, seed + 2, 2, bounds, endB[0] if vert else endB[1])
        endC = xy(OL + 4, lane(lanes[2]))
        cC = make_crack("grain", endC, angB, 0.22 * L, 16 * ws, seed + 3, 1, bounds, endC[0] if vert else endC[1])
    else:
        cw = 22 if style == "rock" else 30
        cA = make_crack(style, endA, angA + r.uniform(-0.3, 0.3), 0.5 * L, cw * ws, seed + 1, 2, bounds)
        cB = make_crack(style, endB, angB + r.uniform(-0.3, 0.3), 0.38 * L, cw * 0.9 * ws, seed + 2, 2, bounds)
        # third crack enters from a long edge
        sideA = r.uniform(0.35, 0.7) * L
        endC = xy(sideA, A - OL - 4) if r.random() < 0.5 else xy(sideA, OL + 4)
        cang = math.atan2(H / 2 - endC[1], W / 2 - endC[0])
        cC = make_crack(style, endC, cang, 0.7 * A, cw * 0.8 * ws, seed + 3, 1, bounds)

    k = max(0.55, min(1.0, min(W, H) / 512))
    br_poly = [(W + 5, H - 150 * k), (W - 60 * k, H - 118 * k), (W - 82 * k, H - 70 * k), (W - 140 * k, H - 52 * k), (W - 170 * k, H + 5), (W + 5, H + 5)]
    tl_poly = [(-5, 60 * k), (38 * k, 70 * k), (52 * k, 40 * k), (88 * k, 28 * k), (100 * k, -5), (-5, -5)]
    if vert:   # bite out of the right edge
        cy = H * 0.58; bite = [(W + 5, cy - 95 * k), (W - 42 * k, cy - 70 * k), (W - 64 * k, cy - 20 * k), (W - 48 * k, cy + 32 * k), (W - 70 * k, cy + 62 * k), (W + 5, cy + 90 * k)]
        banc = (W, cy)
    else:      # bite out of the top edge
        cx = W * r.uniform(0.5, 0.68); bite = [(cx - 95 * k, -5), (cx - 70 * k, 42 * k), (cx - 20 * k, 64 * k), (cx + 30 * k, 46 * k), (cx + 62 * k, 70 * k), (cx + 92 * k, -5)]
        banc = (cx, 0)

    plan = {1: [(cA, 0.45)], 2: [(cA, 1.0)], 3: [(cA, 1.0), (cB, 1.0)], 4: [(cA, 1.0), (cB, 1.0), (cC, 1.0)]}
    out = {}
    for s, name in enumerate(STATES):
        im = img.copy(); a = outer
        if s: draw_cracks(im, mat, plan[s])
        if s >= 3: a = chip(im, a, br_poly, (W, H), 1.28, mat, p["outline"], inner)
        if s >= 4:
            a = chip(im, a, tl_poly, (0, 0), 1.4, mat, p["outline"], inner)
            a = chip(im, a, bite, banc, 1.3, mat, p["outline"], inner)
        im.putalpha(a); out[name] = im
    return out


def render_material(mat_name, out_root, sizes=SIZES):
    out = os.path.join(out_root, mat_name); os.makedirs(out, exist_ok=True)
    blocks = {}
    base_seed = sum(map(ord, mat_name)) * 31   # stable per material; change for new variations
    for i, (bw, bh) in enumerate(sizes):
        st = make_block(mat_name, bw, bh, base_seed + i * 17)
        for s, im in st.items():
            n = f"{mat_name}_{bw}x{bh}_{s}"; blocks[n] = im
            for suf, sc in [("", 1), ("@2x", 2), ("@4x", 4)]:
                im.resize((bw * sc, bh * sc), Image.LANCZOS).save(f"{out}/{n}{suf}.png", optimize=True)
    for suf, sc in [("", 1), ("@2x", 2)]:
        pad = 2 * sc; y = pad; maxw = 0; place = []
        for (bw, bh) in sizes:
            x = pad
            for s in STATES:
                place.append((f"{mat_name}_{bw}x{bh}_{s}", x, y, bw * sc, bh * sc)); x += bw * sc + pad
            maxw = max(maxw, x); y += bh * sc + pad
        atlas = Image.new("RGBA", (maxw, y), (0, 0, 0, 0)); frames = {}
        for n, px, py, fw, fh in place:
            atlas.paste(blocks[n].resize((fw, fh), Image.LANCZOS), (px, py))
            frames[n] = {"frame": {"x": px, "y": py, "w": fw, "h": fh}, "rotated": False, "trimmed": False,
                         "spriteSourceSize": {"x": 0, "y": 0, "w": fw, "h": fh}, "sourceSize": {"w": fw, "h": fh},
                         "pivot": {"x": 0.5, "y": 0.5}}
        atlas.save(f"{out}/{mat_name}_atlas{suf}.png", optimize=True)
        json.dump({"frames": frames, "meta": {"image": f"{mat_name}_atlas{suf}.png", "format": "RGBA8888",
                   "size": {"w": maxw, "h": y}, "scale": str(sc), "damageStates": STATES,
                   "note": "Sizes are multiples of a 32px grid at 1x. Damage is cumulative 0->4. Collision = full frame."}},
                  open(f"{out}/{mat_name}_atlas{suf}.json", "w"), indent=2)
    return mat_name


if __name__ == "__main__":
    out_root = sys.argv[1]; mats = sys.argv[2:] or list(MATS)
    for m in mats: print(render_material(m, out_root), flush=True)
