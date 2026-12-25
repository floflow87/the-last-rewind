"""Objets du Cœur (docs/higgsfield/objets_coeur) -> assets/props/coeur_*.png : cassables à 3 px par unité, engins à leur taille."""
import os
from PIL import Image, ImageEnhance
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC, OUT = os.path.join(ROOT, "docs/higgsfield/objets_coeur"), os.path.join(ROOT, "assets/props")
# nom : (hauteur en unités, pixels par unité)
OBJ = {"bobines": (46, 3), "etabli": (62, 3), "fauteuils": (50, 3), "horloge": (92, 3), "mannequin": (84, 3), "popcorn": (88, 3), "projecteur": (92, 3), "reverbere": (150, 3),
       "cadran": (90, 3), "engrenage": (42, 4), "balancier": (360, 2), "roue_plate": (60, 3)}
for n, (h, r) in OBJ.items():
    im = Image.open(os.path.join(SRC, n + ".webp")).convert("RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox())
    if n == "reverbere": im = im.crop((0, 0, im.width, im.height))
    im.resize((round(h * r * im.width / im.height), h * r), Image.LANCZOS).save(os.path.join(OUT, "coeur_%s.png" % n))
