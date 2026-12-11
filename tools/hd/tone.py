"""Éclaircit des planches (tons moyens) et ravive un peu les couleurs, sans toucher à l'alpha.

usage : python tone.py <gamma (<1 = plus clair)> <saturation> <fichiers.png...>
"""
import sys
import numpy as np
from PIL import Image

G, SAT = float(sys.argv[1]), float(sys.argv[2])
for f in sys.argv[3:]:
    im = Image.open(f).convert('RGBA'); a = np.asarray(im).astype(np.float32)
    rgb = (a[..., :3] / 255.0) ** G
    lum = (rgb * [0.3, 0.59, 0.11]).sum(2, keepdims=True)
    rgb = np.clip(lum + (rgb - lum) * SAT, 0, 1)
    a[..., :3] = rgb * 255
    Image.fromarray(a.round().astype(np.uint8), 'RGBA').save(f)
    print(f)
