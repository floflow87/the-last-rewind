"""Planche d'un renfort d'Ultra (vidéo Higgsfield sur fond violet uni) : détourage, recadrage commun, réduction.

usage : python tools/hd/renfort_sheet.py <dossier images> <nom> <première> <dernière> <échelle> [fps]
Écrit assets/fx/<nom>.png et .json (format fx_sheet, dessiné en mélange normal) avec "flash" :
la quantité de lumière jaune par image (tirs, impacts) pour caler les coups dans le jeu.
"""
import sys, os, json
import numpy as np
from PIL import Image

SRC, NAME, A, B, SCALE = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5])
FPS = int(sys.argv[6]) if len(sys.argv) > 6 else 12
FULL = os.environ.get("FULL")   # "480x270" : toute l'image de la vidéo, sans recadrage (le cadre = l'écran du jeu)
FEATHER = 0.0 if FULL else 0.09   # fondu près des bords de la vidéo : ce qu'elle coupe (fumée, flamme) s'efface au lieu de trancher
COLS = 8

def mask(a):
    e = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3), a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
    d = np.sqrt(((a.astype(np.int32) - np.median(e, 0)) ** 2).sum(2))
    near = d < 20
    reach = np.zeros_like(near)
    reach[0, :] = near[0, :]; reach[-1, :] = near[-1, :]; reach[:, 0] = near[:, 0]; reach[:, -1] = near[:, -1]
    while True:
        g = reach.copy()
        g[1:] |= reach[:-1]; g[:-1] |= reach[1:]; g[:, 1:] |= reach[:, :-1]; g[:, :-1] |= reach[:, 1:]
        g &= near
        if (g == reach).all():
            break
        reach = g
    fg = ~(reach | (d < 12))
    n = np.zeros(fg.shape, np.int8)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx or dy:
                n += np.roll(np.roll(fg, dy, 0), dx, 1)
    return fg & (n >= 3)

files = sorted(f for f in os.listdir(SRC) if f.endswith((".jpg", ".png")))[A:B + 1]
arrs = [np.asarray(Image.open(os.path.join(SRC, f)).convert("RGB")) for f in files]
fgs = [mask(a) for a in arrs]
ys = np.concatenate([np.where(f)[0] for f in fgs]); xs = np.concatenate([np.where(f)[1] for f in fgs])
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
w, h = round((x1 - x0) * SCALE), round((y1 - y0) * SCALE)
if FULL:
    y0, x0 = 0, 0
    y1, x1 = arrs[0].shape[:2]
    w, h = map(int, FULL.split("x"))
rows = (len(arrs) + COLS - 1) // COLS
sheet = Image.new("RGBA", (w * COLS, h * rows))
H0, W0 = arrs[0].shape[:2]
fy = np.minimum(np.arange(H0), H0 - 1 - np.arange(H0)) / (H0 * max(FEATHER, 1e-3))
fxr = np.minimum(np.arange(W0), W0 - 1 - np.arange(W0)) / (H0 * max(FEATHER, 1e-3))
edge = np.clip(np.minimum(fy[:, None], fxr[None, :]), 0, 1) ** 1.5 if FEATHER else np.ones((H0, W0))
flash, cx = [], []
for i, (a, fg) in enumerate(zip(arrs, fgs)):
    rgba = np.dstack([a, (fg * edge * 255).astype(np.uint8)])[y0:y1, x0:x1]
    im = Image.fromarray(rgba, "RGBA").resize((w, h), Image.LANCZOS)
    sheet.paste(im, ((i % COLS) * w, (i // COLS) * h))
    r, g, b = [a[..., k].astype(int) for k in range(3)]
    flash.append(int((fg & (r > 230) & (g > 190) & (b < 170)).sum()))
    fx = np.where(fg[y0:y1, x0:x1])[1]
    cx.append(round(float(np.median(fx)) / (x1 - x0), 3) if len(fx) else 0.5)
os.makedirs("assets/fx", exist_ok=True)
sheet.save("assets/fx/%s.png" % NAME)
json.dump({"full": bool(FULL), "file": NAME + ".png", "frames": len(arrs), "w": w, "h": h, "cols": COLS, "fps": FPS, "ax": 0.5,
           "flash": flash, "cx": cx}, open("assets/fx/%s.json" % NAME, "w"))
print(NAME, len(arrs), (w, h), "flash max", max(flash), "images", [i for i, v in enumerate(flash) if v > max(flash) * 0.3])
