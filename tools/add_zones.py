# Remplace des zones en double de la rue par de nouveaux décors peints (fond violet uni détouré).
# Usage : python add_zones.py   (sauvegarde la rue actuelle dans ferrailles/_avant_zones/)
import sys, os, shutil, json; sys.path.insert(0, '.')
from layerlib import *
P = 'C:/Users/floma/Projets/BrawlProto/docs/higgsfield/decor_peint/'
GAIN = np.array([0.92, 0.87, 0.94])
FLOOR = 508
NEW = {1710: '11_garage', 2852: '12_bus', 3982: '13_grue', 4556: '14_station'}

BK = L + '_avant_zones/'
os.makedirs(BK, exist_ok=True)
for f in os.listdir(L):
    if (f.startswith('street_') or f in ('level.json', 'ambient.json')) and not f.endswith('.import') and not os.path.exists(BK + f):
        shutil.copy(L + f, BK + f)
meta = json.load(open(BK + 'level.json'))
amb = json.load(open(BK + 'ambient.json'))
ims = [Image.open(BK + f'street_{i}.png').convert('RGBA') for i in range(meta['chunks']['street'])]
widths = [i.width for i in ims]
st = Image.new('RGBA', (sum(widths), ims[0].height)); x = 0
for i in ims: st.paste(i, (x, 0)); x += i.width
out = np.asarray(st).astype(float).copy()


def cutout(path):
    a = np.asarray(Image.open(path).convert('RGB')).astype(float)
    bg = np.median(np.concatenate([a[:3].reshape(-1, 3), a[:, :3].reshape(-1, 3), a[:, -3:].reshape(-1, 3)]), 0)
    d = np.sqrt(((a - bg) ** 2).sum(2))
    al = np.clip((d - 26) / 30, 0, 1)
    # désaturation du violet sur les bords semi-transparents
    k = (1 - al)[..., None] * 0.9
    rgb = np.where(al[..., None] > 0, (a - bg * k) / np.maximum(1 - k, 0.1), a)
    ys, xs = np.where(al > 0.5)
    bb = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    rgba = np.dstack([np.clip(rgb, 0, 255), al * 255])[bb[1]:bb[3], bb[0]:bb[2]]
    return rgba, bb


def blobs(mask, gap):
    # groupes de colonnes séparés par plus de 'gap' colonnes vides
    cols = np.where(mask.any(0))[0]
    if len(cols) == 0: return []
    runs, st = [], cols[0]
    for a, b in zip(cols[:-1], cols[1:]):
        if b - a > gap: runs.append((st, a + 1)); st = b
    runs.append((st, cols[-1] + 1))
    res = []
    for a, b in runs:
        m = np.zeros_like(mask); m[:, a:b] = mask[:, a:b]; res.append(m)
    return res


fires, neons = [], []
for zi, z in enumerate(meta['zones']):
    if z['x'] not in NEW: continue
    name = NEW[z['x']]
    x0, x1 = z['x'] * 2, (z['x'] + z['w']) * 2
    out[:FLOOR + 4, x0 - 30:x1 + 30, 3] = 0           # efface l'ancienne zone (et ses débords)
    rgba, bb = cutout(P + name + '.png')
    w = x1 - x0; h = round(rgba.shape[0] * w / rgba.shape[1])
    # redimensionnement prémultiplié
    pm = np.dstack([rgba[..., :3] * rgba[..., 3:] / 255, rgba[..., 3]]).astype(np.float32)
    chans = [np.asarray(Image.fromarray(pm[..., c], 'F').resize((w, h), Image.LANCZOS)) for c in range(4)]
    A = np.clip(chans[3], 0, 255); rgb = np.dstack(chans[:3]) * 255 / np.maximum(A, 1e-3)[..., None]
    rgb = np.clip(rgb * GAIN, 0, 255)
    y0 = FLOOR - h
    sy0 = max(0, -y0); y0c = max(0, y0)
    sub_a = A[sy0:] / 255; sub = rgb[sy0:]
    reg = out[y0c:FLOOR, x0:x1]
    ra = reg[..., 3:] / 255
    na = sub_a[..., None] + ra * (1 - sub_a[..., None])
    reg[..., :3] = (sub * sub_a[..., None] + reg[..., :3] * ra * (1 - sub_a[..., None])) / np.maximum(na, 1e-3)
    reg[..., 3:] = na * 255
    z['name'] = name
    # feux peints : pixels jaune-orange très vifs -> position (x, haut du baril) en unités de jeu
    fl = (rgb[..., 0] > 225) & (rgb[..., 1] > 120) & (rgb[..., 1] < 215) & (rgb[..., 2] < 110) & (A > 200)
    fl[:int(h * 0.45)] = False                         # lampes en hauteur ignorées
    for m in blobs(fl, 8):
        ys, xs = np.where(m)
        if len(xs) < 120: continue
        fires.append([round((x0 + xs.mean()) / 2), round((y0 + ys.max()) / 2), name])
    # tags néon roses
    pk = (rgb[..., 0] > 190) & (rgb[..., 2] > 110) & (rgb[..., 1] < 110) & (A > 200)
    for m in blobs(pk, 10):
        ys, xs = np.where(m)
        if len(xs) < 150: continue
        neons.append([float((x0 + xs.min()) // 2), float((y0 + ys.min()) // 2), float((x0 + xs.max()) // 2), float((y0 + ys.max()) // 2)])

# néons : on retire ceux des zones remplacées et on ajoute les nouveaux
rem = [(z, z + meta['zones'][[q['x'] for q in meta['zones']].index(z)]['w']) for z in NEW]
amb['neons'] = [n for n in amb['neons'] if not any(a - 20 <= n[0] <= b + 20 for a, b in rem)] + neons
im = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), 'RGBA'); x = 0
for i, w in enumerate(widths):
    im.crop((x, 0, x + w, im.height)).save(L + f'street_{i}.png'); x += w
json.dump(meta, open(L + 'level.json', 'w'), indent=1)
json.dump(amb, open(L + 'ambient.json', 'w'))
print('feux', fires); print('neons', neons)
