"""Halo sombre autour d'un perso (fond de vidéo mal détouré) -> vraie lueur translucide.

Les pixels du halo (teinte bleu-vert, sombres) reliés au bord transparent sont « dé-prémultipliés » sur noir :
opacité = luminosité, couleur ramenée à sa teinte pure. Le personnage (non relié ou d'une autre teinte) ne bouge pas.

python glow_matte.py <planche.png> <largeur_image> <hauteur_image> [teinte_min=160] [teinte_max=240] [v_max=0.62]
"""
import sys
import numpy as np
from PIL import Image


def grow(seed, allow):
    # remplissage depuis seed à travers allow (dilatations successives, 8-voisinage)
    r = seed & allow
    while True:
        d = r.copy()
        d[1:] |= r[:-1]; d[:-1] |= r[1:]; d[:, 1:] |= r[:, :-1]; d[:, :-1] |= r[:, 1:]
        d[1:, 1:] |= r[:-1, :-1]; d[:-1, :-1] |= r[1:, 1:]; d[1:, :-1] |= r[:-1, 1:]; d[:-1, 1:] |= r[1:, :-1]
        d &= allow
        if (d == r).all():
            return r
        r = d

p, FW, FH = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
H0 = float(sys.argv[4]) if len(sys.argv) > 4 else 160
H1 = float(sys.argv[5]) if len(sys.argv) > 5 else 240
VMAX = float(sys.argv[6]) if len(sys.argv) > 6 else 0.62
im = np.asarray(Image.open(p).convert('RGBA')).astype(np.float32)
rgb, al = im[..., :3] / 255.0, im[..., 3] / 255.0
hsv = np.asarray(Image.open(p).convert('RGB').convert('HSV')).astype(np.float32)
hue = hsv[..., 0] * 360 / 255
v = rgb.max(-1)
cand = (al > 0.02) & (((hue >= H0) & (hue <= H1)) | (hsv[..., 1] < 40)) & (v < VMAX)
out = im.copy()
H, W = al.shape
for y in range(0, H, FH):
    for x in range(0, W, FW):
        sl = (slice(y, y + FH), slice(x, x + FW))
        c = cand[sl]
        seed = (al[sl] <= 0.02)
        # croissance depuis le transparent à travers les pixels de halo
        reg = grow(seed, c | seed) & c
        a = np.clip(v[sl] * 1.25, 0, 1)
        col = np.where(a[..., None] > 1e-3, rgb[sl] / np.maximum(a[..., None], 1e-3), 0)
        o = out[sl]
        o[..., :3] = np.where(reg[..., None], np.clip(col, 0, 1) * 255, o[..., :3])
        o[..., 3] = np.where(reg, a * al[sl] * 255, o[..., 3])
        out[sl] = o
Image.fromarray(out.astype(np.uint8)).save(p, optimize=True)
print('ok', p)
