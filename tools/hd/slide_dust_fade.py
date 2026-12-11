# Glissade de Nyssa : la fumée sortait du cadre de la vidéo source et finissait sur un bord vertical net.
# On la fait se dissiper : fondu irrégulier (nuage) sur ~40 px de jeu depuis le bord coupé, sur les seuls pixels de poussière.
# Usage : python tools/hd/slide_dust_fade.py   (garde l'original dans assets/characters/nyssa/_avant_fumee/)
import os, json, shutil
import numpy as np
from PIL import Image

D = 'assets/characters/nyssa/'
F = 'nyssa_slide.png'
BK = D + '_avant_fumee/'
os.makedirs(BK, exist_ok=True)
if not os.path.exists(BK + F):
    shutil.copy(D + F, BK + F)
meta = json.load(open(D + 'nyssa.json'))['anims']['slide']
R = meta['res']
fw = meta['w'] * R
im = np.asarray(Image.open(BK + F).convert('RGBA')).astype(np.float32)
H = im.shape[0]
rng = np.random.default_rng(3)


def noise(h, w, s):
    g = rng.random((h // s + 3, w // s + 3)).astype(np.float32)
    n = Image.fromarray((g * 255).astype(np.uint8)).resize((w + 3 * s, h + 3 * s), Image.BICUBIC)
    return np.asarray(n).astype(np.float32)[:h, :w] / 255.0 - 0.5


RAMP = 40 * R
for k in range(meta['frames']):
    c = im[:, k * fw:(k + 1) * fw]
    r, g, b, a = c[..., 0], c[..., 1], c[..., 2], c[..., 3]
    dust = (r > 120) & (r - b > 25) & (np.abs(r - g) < 70) & (a > 0)
    cols = np.where((a > 0).any(0))[0]
    l = cols.min()
    x = np.arange(fw)[None, :].astype(np.float32)
    t = (x - l) / RAMP + noise(H, fw, 14 * R // 3) * 0.55 + noise(H, fw, 5) * 0.15
    m = np.clip(t, 0, 1)
    m = m * m * (3 - 2 * m)
    c[..., 3] = np.where(dust, a * m, a)
    im[:, k * fw:(k + 1) * fw] = c
Image.fromarray(np.clip(im, 0, 255).astype(np.uint8), 'RGBA').save(D + F)
print('ok', meta['frames'], 'images')
