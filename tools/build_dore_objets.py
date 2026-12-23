"""Objets du Quartier Doré (images Higgsfield, fond transparent) -> assets/props/dore_*.png
Cassables : 3 px par unité de jeu. Obstacles et limousine : 2,5 px par unité."""
import os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "docs", "higgsfield", "objets_dore")
OUT = os.path.join(ROOT, "assets", "props")
# source : (nom, hauteur en unités ou None, longueur ou None, px par unité)
OBJ = {"whisky": ("whisky", 46, None, 3), "champagne": ("champagne", 58, None, 3), "slot": ("slot", 74, None, 3),
       "buste": ("bust", 68, None, 3), "chariot": ("trolley", 56, None, 3),
       "taxi": ("taxi", None, 176, 2.5), "roulette": ("roulette", None, 150, 2.5), "piano": ("piano", None, 158, 2.5)}


def clean(al):
    """détourage net : on rogne le bord sombre semi-transparent laissé autour du dessin"""
    m = al.point(lambda v: 255 * (v > 200))
    return m.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.6))


def fix_taxi(im):
    """l'image a une calandre et des phares à l'arrière aussi : on les remplace par la caisse"""
    k = im.width / 900.0
    B = lambda *b: tuple(round(v * k) for v in b)
    patch = im.crop(B(189, 219, 229, 302)).transpose(Image.FLIP_LEFT_RIGHT)
    d = ImageDraw.Draw(im)
    d.rectangle(B(40, 212, 149, 326), fill=(0, 0, 0, 0))
    d.polygon([B(x, y) for x, y in ((40, 212), (152, 212), (150, 262), (156, 300), (150, 326), (40, 326))], fill=(0, 0, 0, 0))
    m = Image.new("L", patch.size, 0)
    ImageDraw.Draw(m).polygon([(round((x - 149) * k), round((y - 219) * k)) for x, y in ((149, 219), (189, 219), (189, 302), (160, 302), (152, 268))], fill=255)
    im.paste(patch, B(149, 219), m)
    d.line([B(x, y) for x, y in ((150, 215), (152, 268), (160, 302))], fill=(38, 22, 30, 255), width=round(2.4 * k))
    return im


def shrink(im, k, g):
    im.putalpha(clean(im.getchannel("A")))
    p = im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")
    al = p.getchannel("A")
    p = p.convert("RGB").point([round(255 * (i / 255) ** g) for i in range(256)] * 3)      # le jeu assombrit les objets
    p.putalpha(al)
    return p


def load(n): return Image.open(os.path.join(SRC, n + ".webp")).convert("RGBA")


def one(n):
    nm, h, w, r = OBJ[n]
    im = load(n)
    if n == "taxi": im = fix_taxi(im)
    a = np.asarray(im)[..., 3] > 100
    ys, xs = np.where(a.sum(1) > 3)[0], np.where(a.sum(0) > 3)[0]
    im = im.crop((xs[0], ys[0], xs[-1] + 1, ys[-1] + 1))
    p = shrink(im, h * r / im.height if h else w * r / im.width, 0.68 if h else 0.85)
    p.save(os.path.join(OUT, "dore_%s.png" % nm)); print(nm, p.size, "unités", round(p.width / r), round(p.height / r))


def limo(_):
    """les deux états de la limousine : même cadrage, sinon elle sauterait en s'ouvrant"""
    box = (127, 393, 2593, 1228)
    for n, o in (("limo_closed", "cell_closed"), ("limo_open", "cell_open")):
        p = shrink(load(n).crop(box), 104 * 2.5 / (box[3] - box[1]), 0.8)
        p.save(os.path.join(OUT, "dore_%s.png" % o)); print(o, p.size)


# objets repris des planches du décor : (planche, cadre, nom, hauteur en unités, px par unité)
DEC = [("22_objets", (831, 574, 1405, 1282), "palm", 64, 3), ("22_objets", (1423, 868, 2039, 1282), "rope", 36, 3),
       ("22_objets", (2648, 90, 3031, 1282), "banner", 104, 3), ("13_toits", (1484, 698, 2052, 1072), "clim", 48, 3),
       ("13_toits", (2094, 533, 2443, 1072), "projo", 74, 3), ("13_toits", (509, 424, 915, 1070), "chem", 112, 2.5)]


def deco(t):
    f, box, nm, h, r = t
    im = Image.open(os.path.join(ROOT, "docs", "higgsfield", "decor_dore", f + ".webp")).convert("RGBA").crop(box)
    p = shrink(im, h * r / im.height, 0.74); p.save(os.path.join(OUT, "dore_%s.png" % nm)); print(nm, p.size)


with ThreadPoolExecutor(4) as ex:
    list(ex.map(lambda t: t[0](t[1]), [(limo, 0)] + [(one, n) for n in OBJ] + [(deco, t) for t in DEC]))
