"""Planche détourée d'une vidéo Higgsfield sur fond violet uni (vidéo de victoire / choix du héros).

usage : python victory_panel.py <dossier_images> <sortie.png> [hauteur=450] [cols=10] [fps=12] [premiere] [derniere]
Écrit <sortie.png> et victory_panel.json à côté : {file, frames, w, h, cols, fps}.
"""
import sys, os, json, glob
import numpy as np
from PIL import Image, ImageFilter, ImageDraw

SRC, OUT = sys.argv[1], sys.argv[2]
H = int(sys.argv[3]) if len(sys.argv) > 3 else 450
COLS = int(sys.argv[4]) if len(sys.argv) > 4 else 10
FPS = int(sys.argv[5]) if len(sys.argv) > 5 else 12
files = sorted(glob.glob(os.path.join(SRC, 'f*.png')))
a0 = int(sys.argv[6]) if len(sys.argv) > 6 else 0
a1 = int(sys.argv[7]) if len(sys.argv) > 7 else len(files)
files = files[a0:a1]


def bgcol(a):
    b = np.concatenate([a[:12].reshape(-1, 3), a[-12:].reshape(-1, 3), a[:, :12].reshape(-1, 3), a[:, -12:].reshape(-1, 3)])
    return np.median(b, 0)


def cut(a):
    bg = bgcol(a)
    d = np.sqrt(((a - bg) ** 2).sum(2))
    al = np.clip((d - 24) / 30, 0, 1)
    m = Image.fromarray((al * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    al = np.minimum(al, np.maximum(np.asarray(m).astype(np.float32) / 255, (al > 0.95) * 1.0))
    if FLOOD:
        # vêtements sombres proches du violet : seul le fond RELIÉ AUX BORDS devient transparent
        near = Image.fromarray(((d < FLOOD_T) * 255).astype(np.uint8)).copy()
        hh, ww = d.shape
        for x in range(0, ww, 16):
            for y in (0, hh - 1):
                if near.getpixel((x, y)) == 255:
                    ImageDraw.floodfill(near, (x, y), 128)
        for y in range(0, hh, 16):
            for x in (0, ww - 1):
                if near.getpixel((x, y)) == 255:
                    ImageDraw.floodfill(near, (x, y), 128)
        outside = Image.fromarray(((np.asarray(near) == 128) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))
        if SOFT:
            # zones fermées très proches du fond (pantalon sombre) : pleines ; traînées de flou : semi-transparentes
            # cœur plein = contours nets + tout ce qu'ils enferment ; le reste (traînées) garde un alpha doux
            out = np.asarray(outside) > 0
            edge = Image.fromarray(((d > 60) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
            fill = Image.fromarray(255 - np.asarray(edge)).copy()     # 255 = pas contour ; on remplit l'extérieur depuis les bords
            for x in range(0, ww, 16):
                for y in (0, hh - 1):
                    if fill.getpixel((x, y)) == 255:
                        ImageDraw.floodfill(fill, (x, y), 128)
            for y in range(0, hh, 16):
                for x in (0, ww - 1):
                    if fill.getpixel((x, y)) == 255:
                        ImageDraw.floodfill(fill, (x, y), 128)
            core = (np.asarray(fill) != 128) & ~out                   # contours + tout ce qu'ils enferment
            core = np.asarray(Image.fromarray((core * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(5))) > 0
            soft = np.clip((d - FLOOD_T) / 70.0, 0, 1) * 0.85
            al = np.where(out, al, np.where(core, 1.0, soft))
        else:
            al = np.where(np.asarray(outside) > 0, al, 1.0)
    w = al[..., None]
    fg = (a - bg * (1 - w)) / np.maximum(w, 0.05)      # retire le violet des bords
    rgb = np.clip(np.where(w > 0.98, a, fg), 0, 255)
    if FLOOD and SOFT:
        rgb = np.where((np.asarray(outside) > 0)[..., None], rgb, a)   # pas de retrait du violet à l'intérieur
    return np.dstack([rgb, al * 255])


FLOOD = os.environ.get('FLOOD', '') == '1'   # détourage par remplissage depuis les bords
SOFT = os.environ.get('SOFT', '') == '1'
FLOOD_T = float(os.environ.get('FLOOD_T', '20'))   # écart de couleur max du fond (traînées de flou : plus haut)
PAD_R = float(os.environ.get('PAD_R', '0'))   # marge à droite (part de la largeur du corps) pour la douille, la fumée...
frames = [cut(np.asarray(Image.open(f).convert('RGB')).astype(np.float32)) for f in files]
ys, xs = [], []
for r in frames:
    # cadrage sur la masse principale (colonnes bien remplies), pas sur les petits éclats isolés
    m = r[..., 3] > 60
    cols = np.where(m.sum(0) > 12)[0]
    yy = np.where(m.sum(1) > 3)[0]
    ys += [yy.min(), yy.max()]
    xs += [cols.min(), cols.max()]
x0, x1, y0, y1 = max(0, min(xs) - 6), max(xs) + 6, max(0, min(ys) - 6), max(ys) + 4
x1 = min(frames[0].shape[1], int(x1 + (x1 - x0) * PAD_R))
sc = H / (y1 - y0)
fw = int(round((x1 - x0) * sc))
rows = (len(frames) + COLS - 1) // COLS
sheet = Image.new('RGBA', (fw * COLS, H * rows))
for k, r in enumerate(frames):
    p = r[y0:y1, x0:x1].copy()
    p[..., :3] *= p[..., 3:] / 255                   # pré-multiplié pour un redimensionnement propre
    im = Image.fromarray(p.astype(np.uint8), 'RGBA').resize((fw, H), Image.LANCZOS)
    q = np.asarray(im).astype(np.float32)
    q[..., :3] = np.where(q[..., 3:] > 0, q[..., :3] * 255 / np.maximum(q[..., 3:], 1), 0)
    sheet.paste(Image.fromarray(np.clip(q, 0, 255).astype(np.uint8), 'RGBA'), ((k % COLS) * fw, (k // COLS) * H))
sheet.save(OUT, optimize=True)
meta = {'file': os.path.basename(OUT), 'frames': len(frames), 'w': fw, 'h': H, 'cols': COLS, 'fps': FPS}
json.dump(meta, open(os.path.join(os.path.dirname(OUT), 'victory_panel.json'), 'w'))
print(meta, sheet.size)
