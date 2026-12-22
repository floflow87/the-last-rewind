"""Objets des Jardins (images Higgsfield, fond transparent) -> assets/props/jardins_*.png
Cassables : 3 px par unité de jeu. Obstacles (épaves) : 2,5 px par unité (voir Wreck.px)."""
import os
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "docs", "higgsfield", "objets_jardins")
# nom : (hauteur en unités de jeu ou None, longueur ou None, px par unité)
OBJ = {"amphora": (48, None, 3), "bust": (68, None, 3), "fruits": (44, None, 3), "flowers": (46, None, 3),
       "chariot": (None, 142, 2.5), "column": (None, 150, 2.5), "cart": (None, 158, 2.5), "cage": (None, 160, 2.5)}


def clean(al):
    """détourage net : on rogne le bord sombre semi-transparent laissé autour du dessin"""
    m = al.point(lambda v: 255 * (v > 200))
    return m.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.6))


# les deux états de la charrette-cachot : même cadrage, sinon elle sauterait en s'ouvrant
box = None
for n in ("cell_open", "cell_closed"):
    im = Image.open(os.path.join(SRC, n + ".png")).convert("RGBA")
    al = clean(im.getchannel("A")); im.putalpha(al)
    box = box or al.point(lambda v: 255 * (v > 100)).getbbox()
    im = im.crop(box); k = 178 * 2.5 / im.height
    p = im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")
    al = p.getchannel("A"); p = p.convert("RGB").point([round(v * 0.92) for v in range(256)] * 3); p.putalpha(al)
    p.save(os.path.join(ROOT, "assets", "props", "jardins_%s.png" % n)); print(n, p.size)

for n, (h, w, r) in OBJ.items():
    im = Image.open(os.path.join(SRC, n + ".png")).convert("RGBA")
    a = np.asarray(im)[..., 3] > 60
    ys, xs = np.where(a.sum(1) > 3)[0], np.where(a.sum(0) > 3)[0]
    im = im.crop((xs[0], ys[0], xs[-1] + 1, ys[-1] + 1))
    k = h * r / im.height if h else w * r / im.width
    im.putalpha(clean(im.getchannel("A")))
    p = im.convert("RGBa").resize((round(im.width * k), round(im.height * k)), Image.LANCZOS).convert("RGBA")
    al = p.getchannel("A")
    lut = [round(255 * (i / 255) ** (0.6 if h else 0.9)) for i in range(256)] * 3      # le jeu assombrit les objets : on éclaircit
    p = p.convert("RGB").point(lut)
    p.putalpha(al)
    p.save(os.path.join(ROOT, "assets", "props", "jardins_%s.png" % n))
    print(n, p.size, "unités", round(p.width / r), round(p.height / r))
