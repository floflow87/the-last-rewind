# Adoucit les jointures du sol entre deux décors d'une même Strate (entrée / sortie des intérieurs).
# Le sol de part et d'autre est prolongé en miroir, puis les deux sont fondus sur une bande irrégulière
# (bruit à plusieurs échelles : on dirait de la crasse et des gravats qui débordent), avec un peu de saleté sombre.
# Usage : python tools/seam_blend.py   (sauvegarde le sol d'origine dans ferrailles/_avant_jointures/)
import os, json, shutil
import numpy as np
from PIL import Image

L = 'assets/levels/ferrailles/'
BK = L + '_avant_jointures/'
BAND = 110          # demi-largeur de la bande de fondu, en pixels de la planche (×2 = res)
os.makedirs(BK, exist_ok=True)
meta = json.load(open(L + 'level.json'))
n = meta['chunks']['ground']
res = meta.get('res', 1)
for i in range(n):
    f = f'ground_{i}.png'
    if not os.path.exists(BK + f):
        shutil.copy(L + f, BK + f)
ims = [Image.open(BK + f'ground_{i}.png').convert('RGBA') for i in range(n)]
widths = [im.width for im in ims]
H = ims[0].height
a = np.concatenate([np.asarray(im).astype(np.float32) for im in ims], 1)
W = a.shape[1]

# jointures : bords des zones intérieures (le sol y change de matière)
seams = []
z = meta['zones']
for p, q in zip(z, z[1:]):
    if q['name'].split('_')[1] == 'int' or p['name'].split('_')[1] == 'int':
        seams.append(((p['x'] + p['w'] + q['x']) / 2.0) * res)
# position exacte : la colonne où le sol change le plus, près du milieu de l'écart entre les zones
col = a[..., :3].mean(0)
diff = np.abs(np.diff(col, axis=0)).sum(1)
seams = [float(int(s) - 120 + int(np.argmax(diff[int(s) - 120:int(s) + 120]))) + 1 for s in seams]
print('jointures (px):', [int(s) for s in seams])

rng = np.random.default_rng(7)


def noise(h, w, scale):
    g = rng.random((h // scale + 3, w // scale + 3)).astype(np.float32)
    im = Image.fromarray((g * 255).astype(np.uint8)).resize((w + 3 * scale, h + 3 * scale), Image.BICUBIC)
    return np.asarray(im).astype(np.float32)[:h, :w] / 255.0 - 0.5


out = a.copy()
for sx in seams:
    X = int(round(sx))
    x0, x1 = max(0, X - BAND * 2), min(W, X + BAND * 2)
    xs = np.arange(x0, x1)
    mir = np.clip(2 * X - xs, 0, W - 1)
    left = np.where((xs < X)[None, :, None], a[:, x0:x1], a[:, mir])    # sol de gauche prolongé
    right = np.where((xs >= X)[None, :, None], a[:, x0:x1], a[:, mir])  # sol de droite prolongé
    w = x1 - x0
    nz = noise(H, w, 40) * 0.9 + noise(H, w, 12) * 0.45 + noise(H, w, 4) * 0.2
    # la limite ondule selon la profondeur (plus large près de l'écran, comme la perspective du sol)
    depth = (np.arange(H) / H)[:, None]
    t = (xs[None, :] - X) / (BAND * (0.7 + 0.6 * depth))
    m = np.clip(0.5 + t * 0.5 + nz * 0.55, 0, 1)
    m = m * m * (3 - 2 * m)
    mix = left * (1 - m[..., None]) + right * m[..., None]
    # crasse : un peu plus sombre là où les deux sols se rencontrent
    edge = np.exp(-((m - 0.5) ** 2) / 0.04)
    grime = 1.0 - 0.22 * edge * (0.6 + 0.4 * (noise(H, w, 6) + 0.5))
    mix[..., :3] *= grime[..., None]
    mix[..., 3] = np.maximum(left[..., 3], right[..., 3])
    out[:, x0:x1] = mix

x = 0
for i, wd in enumerate(widths):
    Image.fromarray(np.clip(out[:, x:x + wd], 0, 255).astype(np.uint8), 'RGBA').save(L + f'ground_{i}.png')
    x += wd
print('ok')
