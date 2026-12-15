"""Fond les bords de chaque image d'une planche d'effet sur fond noir (explosion, feu) :
les flammes qui touchent le bord du cadre s'éteignent en douceur au lieu d'être tranchées.

usage : python tools/hd/feather_cells.py assets/fx/<nom>.json [part=0.14]
"""
import sys, json, os
import numpy as np
from PIL import Image

jp = sys.argv[1]
PART = float(sys.argv[2]) if len(sys.argv) > 2 else 0.14
m = json.load(open(jp))
if any('t' in _a for _a in m['anims'].values()):
    raise SystemExit("Planches repackées par tools/trim_sheets.py : repartir des planches non repackées (pack_hd), puis relancer trim_sheets.py à la fin.")
pp = os.path.join(os.path.dirname(jp), m["file"])
im = Image.open(pp)
mode = im.mode
a = np.asarray(im.convert("RGBA")).astype(np.float32)
w, h, cols = m["w"], m["h"], m["cols"]
yy = np.minimum(np.arange(h), h - 1 - np.arange(h)) / (h * PART)
xx = np.minimum(np.arange(w), w - 1 - np.arange(w)) / (w * PART)
# le bas reste net : l'effet jaillit du sol
yy[h // 2:] = 1.0
ramp = np.clip(np.minimum(yy[:, None], xx[None, :]), 0, 1) ** 1.4
for i in range(m["frames"]):
    x0, y0 = (i % cols) * w, (i // cols) * h
    a[y0:y0 + h, x0:x0 + w, :3] *= ramp[..., None]
Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA").convert(mode).save(pp)
print(pp, mode, m["frames"])
