# Bords semi-transparents : leur couleur devient celle des pixels opaques voisins (au lieu de noir).
# Sans ça, la compression (Basis / BC7) arrondit l'alpha vers le haut et fait apparaître des pixels ou blocs sombres.
# Usage : python tools/hd/alpha_bleed.py planche.png [...]
import sys
import numpy as np
from PIL import Image, ImageFilter


def bleed(path):
    im = np.asarray(Image.open(path).convert('RGBA')).astype(np.float32)
    a = im[..., 3:] / 255.0
    solid = (a > 0.8).astype(np.float32)
    rgb = im[..., :3]
    acc = rgb * solid
    w = solid.copy()
    out = rgb.copy()
    todo = a[..., 0] <= 0.8
    for r in (2, 5, 12, 30):
        fa = np.dstack([np.asarray(Image.fromarray(np.clip(acc[..., c], 0, 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(r))).astype(np.float32) for c in range(3)])
        fw = np.asarray(Image.fromarray((w[..., 0] * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(r))).astype(np.float32)[..., None] / 255.0
        ok = todo & (fw[..., 0] > 0.02)
        col = fa / np.maximum(fw, 1e-3)
        out[ok] = col[ok]
        todo &= ~ok
    # le pixel semi-transparent garde un peu de sa propre teinte (anticrénelage)
    k = np.clip(a / 0.8, 0, 1) ** 2
    rgb2 = np.where(a <= 0.8, rgb * k + out * (1 - k), rgb)
    Image.fromarray(np.dstack([np.clip(rgb2, 0, 255), im[..., 3]]).astype(np.uint8), 'RGBA').save(path)


for p in sys.argv[1:]:
    bleed(p)
    print('ok', p)
