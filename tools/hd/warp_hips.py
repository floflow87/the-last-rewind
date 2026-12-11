# élargit les hanches de Nyssa : étirement horizontal local (gaussien) autour du bassin, suivi par images clés
import sys, os, numpy as np
from PIL import Image
src, dst, K = sys.argv[1], sys.argv[2], float(sys.argv[3])
os.makedirs(dst, exist_ok=True)
# image -> (centre x du bassin, y du bassin, demi-largeur de la zone, hauteur de la zone)
KEYS = [(0, 625, 522, 90, 42), (84, 625, 522, 90, 42), (86, 615, 455, 95, 55), (88, 604, 425, 100, 48),
        (92, 594, 428, 100, 48), (96, 618, 428, 100, 48), (100, 608, 428, 100, 48), (106, 592, 428, 100, 48),
        (112, 570, 428, 100, 48), (118, 565, 428, 100, 48)]
def key(i):
    for a, b in zip(KEYS, KEYS[1:]):
        if a[0] <= i <= b[0]:
            t = (i - a[0]) / max(1, b[0] - a[0])
            return [a[j] + (b[j] - a[j]) * t for j in range(1, 5)]
    return KEYS[-1][1:]
fs = sorted(os.listdir(src))
for i, f in enumerate(fs):
    a = np.asarray(Image.open(os.path.join(src, f)).convert('RGB')).astype(np.float32)
    H, W, _ = a.shape
    cx, cy, sx, sy = key(i)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    g = np.exp(-((yy - cy) / sy) ** 2) * np.exp(-((xx - cx) / (sx * 1.6)) ** 2)
    if i <= 85:                                      # agenouillee : les sabres plantes (x >= 695) ne bougent pas
        g *= np.clip((695 - xx) / 35, 0, 1)
    xs = np.clip(cx + (xx - cx) / (1 + K * g), 0, W - 1.001)
    x0 = np.floor(xs).astype(int); fx = (xs - x0)[..., None]
    out = a[yy.astype(int), x0] * (1 - fx) + a[yy.astype(int), x0 + 1] * fx
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(os.path.join(dst, f))
print(len(fs))
