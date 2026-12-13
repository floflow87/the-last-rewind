# Ajoute l'animation "enter" (le héros se retourne et entre de dos) à la planche HD d'un héros.
# usage : MATTE=flood FRAMES=<dossier des images> python build_hero_enter.py <héros> <vidéo> <première> <dernière> [fps]
import sys, os, json
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
import build_enemy as b

hero, v, i0, i1 = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
fps = int(sys.argv[5]) if len(sys.argv) > 5 else 15
STAB = os.environ.get('STAB', '0') == '1'          # trajectoire tenue (centre du buste lissé)
SHRINK = float(os.environ.get('SHRINK', '1'))      # taille finale relative (1 = celle de la vidéo)
D = f'C:/Users/floma/Projets/AshesCity/assets/characters/{hero}/'
man = json.load(open(D + f'{hero}.json'))
idle = man['anims']['idle']
R = idle.get('res', 1)
# hauteur du héros debout (px logiques) et dans la 1re image de la vidéo (px vidéo)
h_idle = man.get('standing_height', idle['h'] - 2)
a = b.load(v, i0); al = b.alpha_of(a, b.bgcol(a))
yy, xx = np.where(al > 0.5)
h_vid = yy.max() - yy.min()
scale = h_idle / h_vid
foot_y = yy.max()
foot_x = np.median(xx[yy > yy.max() - 25])
print('échelle', round(scale, 4), 'pieds', foot_x, foot_y)
rgba = []
for i in range(i0, i1 + 1):
    a = b.load(v, i); bg = b.bgcol(a)
    al = b.alpha_of(a, bg)
    al[int(foot_y) + 14:] = 0
    rgba.append(np.dstack([b.despill(a, al, bg), al * 255]))
# chaque image est calée sur ses propres pieds : c'est le jeu qui fait monter le héros vers le fond
feet = []
L = Rr = H = 0
for r in rgba:
    yy, xx = np.where(r[..., 3] > 40)
    yb = yy.max()
    fx = np.median(xx[yy > yb - 25])
    if STAB:
        # centre du buste (moitié haute) : les pieds qui alternent ne le font plus zigzaguer
        top = yy < yy.min() + (yb - yy.min()) * 0.5
        fx = float(np.mean(xx[top]))
    feet.append([fx, yb])
    L = max(L, fx - xx.min()); Rr = max(Rr, xx.max() - fx); H = max(H, yb - yy.min())
if STAB:
    # trajectoire lissée (moyenne glissante sur 7 images)
    xs = np.array([f[0] for f in feet]); k = 3
    sm = [xs[max(0, i - k):i + k + 1].mean() for i in range(len(xs))]
    for f, x in zip(feet, sm): f[0] = x
    L = Rr = 0
    for r, (fx, yb) in zip(rgba, feet):
        yy, xx = np.where(r[..., 3] > 40)
        L = max(L, fx - xx.min()); Rr = max(Rr, xx.max() - fx)
L, Rr, H = int(L) + 4, int(Rr) + 4, int(H) + 4
crops = []
for r, (fx, yb) in zip(rgba, feet):
    pad = np.zeros((720 + 2 * H, 1280 + 2 * (L + Rr), 4), np.float32)
    pad[H:H + 720, L + Rr:L + Rr + 1280] = r
    cx, cy = int(round(fx)) + L + Rr, int(yb) + H
    crops.append(pad[cy - H:cy + 3, cx - L:cx + Rr])
if SHRINK < 1:
    # il s'éloigne : rapetisse progressivement jusqu'à SHRINK à la dernière image (autour de ses pieds)
    n_ = len(crops)
    for k, c in enumerate(crops):
        t = k / max(1, n_ - 1); f = 1 - (1 - SHRINK) * (t * t * (3 - 2 * t))
        hh, ww = c.shape[:2]
        im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), 'RGBA')
        sw, sh = max(1, round(ww * f)), max(1, round(hh * f))
        im = im.resize((sw, sh), Image.LANCZOS)
        out = Image.new('RGBA', (ww, hh))
        out.paste(im, (round(L - L * f), hh - sh))
        crops[k] = np.asarray(out).astype(np.float32)
rgba = crops
x0, y0 = 0, 0
foot_x, foot_y = L, H
x1, y1 = L + Rr, H + 3
S = scale * R
w = int(round((x1 - x0) * S)); h = int(round((y1 - y0) * S))
n = len(rgba)
cols = min(n, max(1, 16000 // w))
strip = Image.new('RGBA', (w * cols, h * ((n + cols - 1) // cols)))
for k, r in enumerate(rgba):
    p = r.astype(np.float32); p[..., :3] *= p[..., 3:] / 255
    q = np.asarray(Image.fromarray(np.clip(p, 0, 255).astype(np.uint8), 'RGBA').resize((w, h), Image.LANCZOS)).astype(np.float32)
    q[..., :3] = np.where(q[..., 3:] > 0, q[..., :3] * 255 / np.maximum(q[..., 3:], 1), 0)
    strip.paste(Image.fromarray(np.clip(q, 0, 255).astype(np.uint8), 'RGBA'), ((k % cols) * w, (k // cols) * h))
fn = f'{hero}_enter.png'
strip.save(D + fn)
man['anims']['enter'] = {'file': fn, 'frames': len(rgba), 'w': w / R, 'h': h / R,
                         'origin': [round(float(foot_x - x0) * scale, 2), round(float(foot_y - y0) * scale, 2)],
                         'fps': fps, 'loop': False, 'res': R, 'cols': cols}
json.dump(man, open(D + f'{hero}.json', 'w', newline='\n'), indent=1)
print(man['anims']['enter'])
