"""Effets des attaques de boss (planches Higgsfield sur fond vert, docs/higgsfield/effets_boss) -> assets/fx/boss_*.png
Javelot, roulette-lame dentée, chevrons du couloir de charge, pics d'or (4 étapes). 3 px par unité de jeu."""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC, OUT, RES = os.path.join(ROOT, "docs", "higgsfield", "effets_boss"), os.path.join(ROOT, "assets", "fx"), 3


def cut(name):
    """fond vert -> transparence ; un objet par groupe de pixels, de gauche à droite"""
    a = np.asarray(Image.open(os.path.join(SRC, name + ".webp")).convert("RGB")).astype(np.float32)
    g = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    al = np.clip((52 - g) / 34, 0, 1)
    al = np.minimum(al, nd.grey_dilation(nd.grey_erosion(al, 3), 5))
    a[..., 1] = np.minimum(a[..., 1], np.maximum(a[..., 0], a[..., 2]))
    return np.dstack([a, al * 255])


def save(a, box, h, name, w=None):
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").crop(box)
    k = h * RES / im.height if h else w * RES / im.width
    im = im.convert("RGBa").resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS).convert("RGBA")
    im.save(os.path.join(OUT, name + ".png")); print(name, im.size)


def boxes(a, n, gap):
    m = a[..., 3] > 128
    lb, k = nd.label(nd.binary_dilation(m, iterations=gap))
    obs = sorted(nd.find_objects(lb), key=lambda s: -(m[s].sum()))[:n]
    r = []
    for s in sorted(obs, key=lambda s: s[1].start):
        ys, xs = np.where(m[s]); r.append((s[1].start + xs.min(), s[0].start + ys.min(), s[1].start + xs.max() + 1, s[0].start + ys.max() + 1))
    return r


a = cut("javelot_piece"); b = boxes(a, 3, 2)
save(a, b[0], 92, "boss_javelin")
a = cut("roulette_lame"); b = boxes(a, 2, 2)
save(a, b[0], 50, "boss_blade")
a = cut("fleches"); b = boxes(a, 2, 1)
save(a, b[0], 24, "boss_arrow_red"); save(a, b[1], 24, "boss_arrow_gold")
a = cut("pics"); a[..., 3] = np.minimum(a[..., 3], nd.grey_dilation(nd.grey_erosion(a[..., 3], (11, 1)), (11, 1)))   # sans le trait de sol
b = boxes(a, 4, 24); print(b)
base = max(q[3] for q in b); top = min(q[1] for q in b); wmax = max(q[2] - q[0] for q in b)
for i, q in enumerate(b):                                         # même cadre pour les quatre étapes : elles poussent sur place
    c = (q[0] + q[2]) // 2; h, w = a.shape[:2]
    fr = np.zeros((base - top, wmax, 4), np.float32); x0 = c - wmax // 2
    s0, s1 = max(q[0], x0), min(q[2], x0 + wmax)
    fr[:, s0 - x0:s1 - x0] = a[top:base, s0:s1]
    save(fr, (0, 0, wmax, base - top), 120, "boss_spikes_%d" % i)
