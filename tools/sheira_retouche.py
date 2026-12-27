"""Tenue 2 de Sheira, à lancer après tools/build_tenues.py nyssa ... : salto refait à partir de la pose groupée (la vidéo y laissait un voile),
relevé au sol sans les poses où la jupette remonte, tête coupée du vol plané, poussières de détourage."""
import json, os
import numpy as np
from PIL import Image
from scipy import ndimage
import trim_sheets
from build_tenues import lining
from tenues_pilote import ROOT, sprite
D = os.path.join(ROOT, "assets", "characters", "nyssa_t2"); JP = os.path.join(D, "nyssa.json")
J = json.load(open(JP)); A = J["anims"]
ORDER = [1, 4, 2, 5, 9, 3, 7, 8, 10]      # ordre de jeu des images du salto (AIR_SEQ dans scripts/moves.gd)


def get(n):
    T = Image.open(os.path.join(D, A[n]["file"])).convert("RGBA")
    return [sprite(None, T, A[n], i) for i in range(A[n]["frames"])]


def put(n, im):
    w, h = im[0].size; cols = max(1, 8192 // w); S = Image.new("RGBA", (w * min(cols, len(im)), h * ((len(im) - 1) // cols + 1)))
    for i, m in enumerate(im): S.paste(m, (i % cols * w, i // cols * h))
    S.save(os.path.join(D, A[n]["file"])); A[n].pop("t", None); A[n].pop("cols", None); A[n]["frames"] = len(im)
    if cols < len(im): A[n]["cols"] = cols


def specks(c, z0=45):
    a = np.asarray(c).copy(); lab, m = ndimage.label(a[..., 3] > 8, np.ones((3, 3))); z = np.bincount(lab.ravel())
    a[(z < z0)[lab]] = 0
    return Image.fromarray(a, "RGBA")


def arc(size, c, R, end, length, wide):
    """traînée d'acier : croissant effilé qui finit à l'angle END (degrés, sens horaire à l'écran)"""
    w, h = size; k = 3; yy, xx = np.indices((h * k, w * k)) / k; dx, dy = xx - c[0], yy - c[1]
    r = np.hypot(dx, dy); t = ((end - np.degrees(np.arctan2(dy, dx))) % 360) / length      # 0 à la lame, 1 au bout de la traînée
    th = wide * np.clip(1 - t, 0, 1) ** 0.7 * np.clip(t * 14, 0, 1); d = R - r      # le bord extérieur est net
    body = (t < 1) & (d > 0) & (d < th); line = (t < 1) & (d > -1.6) & (d < th + 1.6) & (th > 0.8)
    o = np.zeros((h * k, w * k, 4), np.float32); o[line] = (34, 24, 52, 255)
    f = np.clip(d / np.maximum(th, 0.1), 0, 1)[..., None]; col = np.where(f < 0.45, (255, 255, 255), np.where(f < 0.75, (206, 208, 236), (142, 138, 190)))
    o[body, :3] = col[body]
    p = Image.fromarray(o.astype(np.uint8), "RGBA")
    q = np.asarray(p).astype(np.float32); al = q[..., 3:] / 255; q = np.dstack([q[..., :3] * al, q[..., 3:]]).reshape(h, k, w, k, 4).mean((1, 3))
    q[..., :3] = np.where(q[..., 3:] > 1, q[..., :3] * 255 / np.maximum(q[..., 3:], 1), 0)
    return Image.fromarray(q.clip(0, 255).astype(np.uint8), "RGBA")


air = [specks(c) for c in get("airborne")]
air[0] = air[1] = air[2].copy()
salto = get("air_attack"); W, H = salto[0].size; salto[0] = specks(salto[0])
c0 = (round(A["air_attack"]["origin"][0] * 4) + 6, round((A["air_attack"]["origin"][1] - 38) * 4))      # centre de rotation : le bassin en l'air
poses = [air[2], air[4], air[6]]
for i in range(1, 12):
    k = ORDER.index(i) + 1 if i in ORDER else 0; ang = 72 * k
    p = poses[k % 3]; x0, y0, x1, y1 = p.getbbox(); a = np.asarray(p)[..., 3] > 128; cy, cx = ndimage.center_of_mass(a)
    big = Image.new("RGBA", (W, H)); big.paste(p, (round(c0[0] - cx), round(c0[1] - cy)))
    big = big.rotate(-ang, Image.BICUBIC, center=c0)
    S0 = Image.new("RGBA", (W, H))
    if k:      # les deux sabres pointent vers le haut à droite dans la pose groupée
        S0 = Image.alpha_composite(arc((W, H), c0, 158, -52 + ang, 165, 26), arc((W, H), c0, 134, -66 + ang, 110, 12))
    salto[i] = Image.alpha_composite(S0, big)
put("air_attack", salto); put("airborne", air)

g = [specks(c, 70) for c in get("getup")]
for i in (2, 3, 4): g[i] = g[1].copy()
for i, c in enumerate(g):
    a = np.asarray(c).astype(np.float32); r, gg, b = a[..., 0], a[..., 1], a[..., 2]
    k = (gg > r * 0.76) & (b > gg * 0.5) & (r > b + 12) & (r > 105) & (a[..., 3] > 60) & (i < 8)      # jupon resté crème
    k = ndimage.binary_dilation(ndimage.binary_opening(k, iterations=2), iterations=3) & (gg > r * 0.68) & (r > b); k = k[..., None].astype(np.float32)
    L = r / 255; a[..., :3] = a[..., :3] * (1 - k) + np.dstack([L * 176, L * 24, L * 30]) * k
    c = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA"); g[i] = lining(c, 150) if i >= 8 else c
put("getup", g)
for n in ("idle", "walk", "run", "enter", "taunt", "bar_idle", "bar_walk", "atk1", "atk2", "atk3", "hurt", "land", "dodge", "knockdown"):
    put(n, [specks(c, 30) for c in get(n)])
dg = get("dodge")
for i, c in enumerate(dg):      # reflets turquoise de l'ancienne tenue
    a = np.asarray(c).astype(np.float32); r, gg, b = a[..., 0], a[..., 1], a[..., 2]; k = np.clip((np.minimum(gg, b) - r - 12) / 20, 0, 1)[..., None] * (np.minimum(gg, b) < 190)[..., None]
    L = np.maximum(gg, b); a[..., :3] = a[..., :3] * (1 - k) + np.dstack([L * 0.95, L * 0.14, L * 0.16]) * k; dg[i] = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")
put("dodge", dg)
dv = get("superair_dive")
for i in range(4): dv[i] = dv[4].copy()      # même pose ; le fond vert y avait troué la tresse
put("superair_dive", dv); J.pop("tresse", None)
json.dump(J, open(JP, "w"), indent=1); trim_sheets.trim(JP)
