"""Planche d'effet (feu, explosion) tirée d'une vidéo sur fond NOIR, jouée en jeu en mode additif :
le noir n'ajoute rien, seul le feu éclaire la scène (pas de détourage à faire).

python vfx_sheet.py <dossier_images> <sortie.png> <hauteur_px> [cols=8] [fps=24] [premiere] [derniere] [pas=1]

- cadre commun à toutes les images (ce qui dépasse le seuil de luminosité), ancré au sol : le bas du cadre
  est le point d'où jaillit l'effet, centré horizontalement sur la source ;
- le bruit de compression du noir est écrasé (seuil), les images vides en tête / en queue sont coupées ;
- écrit aussi <sortie>.json : file, frames, w, h, cols, fps, ax (ancre x, 0..1), en pixels de la planche.
"""
import json, os, sys
import numpy as np
from PIL import Image

SRC, OUT, H = sys.argv[1], sys.argv[2], int(sys.argv[3])
COLS = int(sys.argv[4]) if len(sys.argv) > 4 else 8
FPS = int(sys.argv[5]) if len(sys.argv) > 5 else 24
files = sorted(f for f in os.listdir(SRC) if f.endswith(('.png', '.jpg')))
a = int(sys.argv[6]) if len(sys.argv) > 6 else 0
b = int(sys.argv[7]) if len(sys.argv) > 7 else len(files) - 1
STEP = int(sys.argv[8]) if len(sys.argv) > 8 else 1
files = files[a:b + 1:STEP]
NOISE = int(os.environ.get('NOISE', '14'))   # en dessous : noir de compression (voile, étoiles)


def load(f):
    x = np.asarray(Image.open(os.path.join(SRC, f)).convert('RGB')).astype(np.float32)
    x = np.clip((x - NOISE) * 255.0 / (255 - NOISE), 0, 255)
    return x


ims = [load(f) for f in files]
lum = [im.max(2) for im in ims]
# coupe les images vides au début et à la fin
keep = [i for i, l in enumerate(lum) if (l > 40).sum() > 60]
ims = ims[keep[0]:keep[-1] + 1]
lum = lum[keep[0]:keep[-1] + 1]
m = np.zeros_like(lum[0], dtype=bool)
for l in lum:
    m |= l > 40
ys, xs = np.where(m)
y0, y1 = ys.min(), ys.max() + 1
if os.environ.get('Y1'):                    # ligne du sol imposée (ce qui est dessous est coupé)
    y1 = int(os.environ['Y1'])
x0, x1 = xs.min(), xs.max() + 1
# marge autour de la zone lumineuse : les lueurs faibles des bords ne sont pas coupées net
PAD = float(os.environ.get('PAD', '0'))
if PAD > 0:
    Hs, Ws = lum[0].shape
    px, py = int((x1 - x0) * PAD), int((y1 - y0) * PAD)
    x0, x1 = max(0, x0 - px), min(Ws, x1 + px)
    y0 = max(0, y0 - py)
    if not os.environ.get('Y1'):
        y1 = min(Hs, y1 + py)
# ancre : centre horizontal de la source (moyenne des pixels lumineux sur la 1re image vraiment allumée)
first = next(l for l in lum if (l > 120).sum() > 40)
fy, fx = np.where(first > 120)
ax = (float(np.median(fx)) - x0) / (x1 - x0)
sc = H / (y1 - y0)
fw = max(1, int(round((x1 - x0) * sc)))
rows = (len(ims) + COLS - 1) // COLS
sheet = Image.new('RGB', ((fw * COLS + 3) // 4 * 4, (H * rows + 3) // 4 * 4))   # multiples de 4 (web)
EDGE = float(os.environ.get('EDGE', '0'))    # fondu des bords gauche / droite (part de la largeur)
fade = np.ones(x1 - x0, np.float32)
if EDGE > 0:
    t = np.linspace(0, 1, x1 - x0)
    fade = np.clip(np.minimum(t, 1 - t) / EDGE, 0, 1) ** 1.5
# fondu haut / bas (le feu qui touche le bord de la vidéo ne doit pas être coupé net)
TOP = float(os.environ.get('TOP', '0'))
BOT = float(os.environ.get('BOT', '0'))
ty = np.linspace(0, 1, y1 - y0)
vf = np.ones(y1 - y0, np.float32)
if TOP > 0:
    vf = np.minimum(vf, np.clip(ty / TOP, 0, 1) ** 1.6)
if BOT > 0:
    vf = np.minimum(vf, np.clip((1 - ty) / BOT, 0, 1) ** 1.2)
fade2 = vf[:, None] * fade[None, :]
for k, im in enumerate(ims):
    c = Image.fromarray((im[y0:y1, x0:x1] * fade2[..., None]).astype(np.uint8)).resize((fw, H), Image.LANCZOS)
    sheet.paste(c, ((k % COLS) * fw, (k // COLS) * H))
sheet.save(OUT, optimize=True)
meta = {'file': os.path.basename(OUT), 'frames': len(ims), 'w': fw, 'h': H, 'cols': COLS, 'fps': FPS, 'ax': round(ax, 3)}
json.dump(meta, open(os.path.splitext(OUT)[0] + '.json', 'w'))
print(meta, sheet.size)
