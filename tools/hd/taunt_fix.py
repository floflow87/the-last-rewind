# Provocation de Nyssa : la vidéo est cadrée ~1,4× plus serrée que l'attente et coupe les jambes au tibia.
# -> chaque image est ramenée à la taille de l'attente (échelle et calage trouvés par comparaison des pixels),
#    puis le bas des jambes et les pieds sont repris de l'attente (mêmes appuis : seuls les bras bougent).
# Usage : python tools/hd/taunt_fix.py   (original gardé dans assets/characters/nyssa/_avant_provoc/)
import os, json, shutil
import numpy as np
from PIL import Image

D = 'assets/characters/nyssa/'
BK = D + '_avant_provoc/'
os.makedirs(BK, exist_ok=True)
for f in ('nyssa_taunt.png', 'nyssa.json'):
    if not os.path.exists(BK + f):
        shutil.copy(D + f, BK + f)
man = json.load(open(D + 'nyssa.json'))
A = man['anims']
ti = json.load(open(BK + 'nyssa.json'))['anims']['taunt']
id_ = A['idle']
R = ti['res']


def cells(fn, a):
    im = Image.open(fn).convert('RGBA')
    W, H = int(a['w'] * R), int(a['h'] * R)
    return [im.crop((i * W, 0, (i + 1) * W, H)) for i in range(a['frames'])]


T = cells(BK + 'nyssa_taunt.png', ti)
I0 = cells(D + id_['file'], id_)[0]
io = np.array(id_['origin']) * R            # pieds de l'attente dans sa cellule
to = np.array(ti['origin']) * R
ia = np.asarray(I0).astype(np.float32)
t0 = np.asarray(T[0]).astype(np.float32)
cut = np.where((t0[..., 3] > 128).any(1))[0].max()   # bord bas (jambes coupées) dans la cellule de la provocation


def score(s, dx, dy):
    # projette l'attente dans le repère de la provocation réduite et compare sur le haut du corps
    h, w = t0.shape[:2]
    tw, th = int(w * s), int(h * s)
    ts = np.asarray(T[0].resize((tw, th), Image.BILINEAR)).astype(np.float32)
    # origine (pieds) de la provocation réduite posée sur celle de l'attente, + décalage
    ox, oy = int(io[0] - to[0] * s + dx), int(io[1] - to[1] * s + dy)
    H, W = ia.shape[:2]
    x0, y0 = max(0, ox), max(0, oy)
    x1, y1 = min(W, ox + tw), min(H, oy + int(cut * s) - 6)
    if x1 - x0 < 40 or y1 - y0 < 40:
        return 1e9
    a = ia[y0:y1, x0:x1]
    b = ts[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
    m = (a[..., 3] > 200) & (b[..., 3] > 200)
    # le bras qui tient la lame bouge : on compare la tête, le buste et les hanches (moitié gauche/centre)
    if m.sum() < 500:
        return 1e9
    return float(np.abs(a[..., :3] - b[..., :3])[m].mean()) + 40.0 * (1 - m.sum() / max(1, ((a[..., 3] > 200) | (b[..., 3] > 200)).sum()))


best = (1e9, 0, 0, 0)
for s in np.arange(0.52, 0.84, 0.02):
    for dx in range(-40, 41, 4):
        for dy in range(-70, 71, 4):
            sc = score(s, dx, dy)
            if sc < best[0]:
                best = (sc, s, dx, dy)
_, s0, dx0, dy0 = best
for s in np.arange(s0 - 0.02, s0 + 0.021, 0.005):
    for dx in range(dx0 - 4, dx0 + 5):
        for dy in range(dy0 - 4, dy0 + 5):
            sc = score(s, dx, dy)
            if sc < best[0]:
                best = (sc, s, dx, dy)
_, s, dx, dy = best
print('échelle %.3f décalage %d,%d écart %.1f' % (s, dx, dy, best[0]))

# repère de sortie = celui de l'attente, élargi pour les bras
h, w = t0.shape[:2]
tw, th = int(w * s), int(h * s)
ox, oy = int(io[0] - to[0] * s + dx), int(io[1] - to[1] * s + dy)
L = min(0, ox); Tp = min(0, oy)
Rt = max(ia.shape[1], ox + tw); B = ia.shape[0]
L = int(np.floor(L / R)) * R; Tp = int(np.floor(Tp / R)) * R
Rt = int(np.ceil(Rt / R)) * R; B = int(np.ceil(B / R)) * R
CW, CH = Rt - L, B - Tp
yc = oy + int(cut * s) - Tp - 4          # ligne de raccord (sous le genou), dans la cellule de sortie
feather = 10
strip = Image.new('RGBA', (CW * len(T), CH))
for k, c in enumerate(T):
    cell = Image.new('RGBA', (CW, CH))
    legs = Image.new('RGBA', (CW, CH))
    legs.paste(I0, (-L, -Tp))
    top = Image.new('RGBA', (CW, CH))
    top.paste(c.resize((tw, th), Image.LANCZOS), (ox - L, oy - Tp))
    la = np.asarray(legs).astype(np.float32)
    ta = np.asarray(top).astype(np.float32)
    y = np.arange(CH)[:, None]
    wtop = np.clip((yc - y) / feather + 0.5, 0, 1)        # 1 au-dessus du raccord, 0 dessous
    # dessous : jambes de l'attente ; dessus : provocation ; fondu sur quelques pixels
    la[..., 3] *= np.clip((y - (yc - feather)) / 3.0, 0, 1)   # jambes entières sous la zone de fondu (pas de bande translucide)
    ta[..., 3] *= wtop
    out = Image.alpha_composite(Image.fromarray(la.astype(np.uint8)), Image.fromarray(ta.astype(np.uint8)))
    strip.paste(out, (k * CW, 0))
strip.save(D + 'nyssa_taunt.png')
A['taunt'].update({'w': CW // R, 'h': CH // R, 'origin': [(io[0] - L) / R, (io[1] - Tp) / R]})
A['taunt'].pop('scale', None)
json.dump(man, open(D + 'nyssa.json', 'w'), indent=1)
print('taunt', A['taunt'])
