# Continuité de la rue + intérieurs.
#  1. mur de tôle continu derrière toutes les zones extérieures
#  2. éléments de raccord posés sur chaque jointure entre deux zones
#  3. insertion de deux intérieurs en coupe (atelier du garage, entrepôt final) : tout ce qui suit est décalé
# Repart toujours de ferrailles/_avant_interieurs/ (sauvegarde faite au premier lancement).
import os, shutil, json, re
import numpy as np
from PIL import Image

L = 'C:/Users/floma/Projets/AshesCity/assets/levels/ferrailles/'
P = 'C:/Users/floma/Projets/BrawlProto/docs/higgsfield/decor_peint/'
GD = 'C:/Users/floma/Projets/AshesCity/scripts/'
BK = L + '_avant_interieurs/'
FLOOR = 508
GAIN = np.array([0.92, 0.87, 0.94])
# intérieurs : (x d'insertion dans l'ancien niveau, largeur, image, nom de zone)
INS = [(2244, 700, '30_int_garage', '30_int_garage'), (5650, 760, '31_int_entrepot', '31_int_entrepot')]
TRUNC = 5650          # tout ce qui suit l'entrepôt extérieur est remplacé par l'intérieur final

if not os.path.exists(BK):
    os.makedirs(BK)
    for f in os.listdir(L):
        if (f.endswith('.png') or f.endswith('.json')):
            shutil.copy(L + f, BK + f)
    for f in ('game.gd', 'ambient.gd'):
        shutil.copy(GD + f, BK + f)
    open(BK + '.gdignore', 'w').close()
meta = json.load(open(BK + 'level.json'))
amb = json.load(open(BK + 'ambient.json'))


def strip(name):
    ims = [np.asarray(Image.open(BK + f'{name}_{i}.png').convert('RGBA')).astype(np.float32) for i in range(meta['chunks'][name])]
    return np.concatenate(ims, 1)


def save(name, a):
    for f in os.listdir(L):
        if re.fullmatch(name + r'_\d+\.png', f): os.remove(L + f)
    n = 0
    for x in range(0, a.shape[1], 4096):
        Image.fromarray(np.clip(a[:, x:x + 4096], 0, 255).astype(np.uint8), 'RGBA').save(L + f'{name}_{n}.png'); n += 1
    meta['chunks'][name] = n


def cut(path, thr0=26):
    a = np.asarray(Image.open(path).convert('RGB')).astype(np.float32)
    bg = np.median(a[:3].reshape(-1, 3), 0)
    d = np.sqrt(((a - bg) ** 2).sum(2))
    al = np.clip((d - thr0) / 30, 0, 1)
    k = (1 - al)[..., None] * 0.9
    rgb = np.where(al[..., None] > 0, (a - bg * k) / np.maximum(1 - k, 0.1), a)
    return np.dstack([np.clip(rgb, 0, 255), al * 255])


def resize(rgba, w, h):
    pm = np.dstack([rgba[..., :3] * rgba[..., 3:] / 255, rgba[..., 3]]).astype(np.float32)
    ch = [np.asarray(Image.fromarray(pm[..., c], 'F').resize((w, h), Image.LANCZOS)) for c in range(4)]
    A = np.clip(ch[3], 0, 255)
    return np.dstack([np.clip(np.dstack(ch[:3]) * 255 / np.maximum(A, 1e-3)[..., None], 0, 255), A])


def over(dst, src, x, y):
    """src par-dessus dst à (x, y), avec découpage aux bords."""
    H, W = dst.shape[:2]; h, w = src.shape[:2]
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x0 >= x1 or y0 >= y1: return
    s = src[y0 - y:y1 - y, x0 - x:x1 - x]; d = dst[y0:y1, x0:x1]
    sa = s[..., 3:] / 255; da = d[..., 3:] / 255
    na = sa + da * (1 - sa)
    d[..., :3] = (s[..., :3] * sa + d[..., :3] * da * (1 - sa)) / np.maximum(na, 1e-4)
    d[..., 3:] = na * 255


street = strip('street')[:, :TRUNC * 2]
ground = strip('ground')[:, :TRUNC * 2]

# 1. mur continu (derrière) ----------------------------------------------------------------------
wall = cut(P + '20_mur.png')
ys, xs = np.where(wall[..., 3] > 128)
wall = wall[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
WH = 150
WW = round(wall.shape[1] * WH / wall.shape[0])
wall = resize(wall, WW, WH)
wall[..., :3] *= GAIN * 0.78                       # en retrait : un peu plus sombre que les zones
back = np.zeros_like(street)
x = -40
while x < back.shape[1]:
    over(back, wall, x, FLOOR - WH + 4)
    x += WW - 6
over(back, street, 0, 0)
street = back

# 2. raccords sur les jointures --------------------------------------------------------------------
pk = cut(P + '21_raccords.png')
m = pk[..., 3] > 128
cols = np.where(m.any(0))[0]
runs, st = [], cols[0]
for a, b in zip(cols[:-1], cols[1:]):
    if b - a > 6: runs.append((st, a + 1)); st = b
runs.append((st, cols[-1] + 1))
objs = []
for a, b in runs:
    if b - a < 40: continue
    sub = pk[:, a:b]; yy = np.where(sub[..., 3].max(1) > 128)[0]
    o = sub[yy.min():yy.max() + 1]
    s = 0.72
    o = resize(o, round(o.shape[1] * s), round(o.shape[0] * s)); o[..., :3] *= GAIN
    objs.append(o)
print('raccords', len(objs), [o.shape[:2] for o in objs])
zones = meta['zones']
seams = []
for z, n in zip(zones[:-1], zones[1:]):
    seams.append(((z['x'] + z['w'] + n['x']) / 2))
k = 0
for sx in seams:
    if abs(sx - 2260) < 30: continue                # jointure garage / marché : occupée par l'intérieur
    o = objs[k % len(objs)]
    if (k // len(objs)) % 2: o = o[:, ::-1]
    over(street, o, round(sx * 2 - o.shape[1] / 2), FLOOR + 2 - o.shape[0]); k += 1

# 3. intérieurs -------------------------------------------------------------------------------------
floor = np.asarray(Image.open(P + '32_sol_int.png').convert('RGB')).astype(np.float32)
floor = np.dstack([floor[60:60 + 256] * GAIN, np.full((256, floor.shape[1]), 255.0)])
shift = 0
parts_s, parts_g, inter = [], [], []
prev = 0
for (ox, w, img, name) in INS:
    parts_s.append(street[:, prev * 2:ox * 2]); parts_g.append(ground[:, prev * 2:ox * 2])
    nx = ox + shift
    wi = np.asarray(Image.open(P + img + '.png').convert('RGB')).astype(np.float32)
    W = w * 2; H = round(wi.shape[0] * W / wi.shape[1])
    wi = np.asarray(Image.fromarray(wi.astype(np.uint8)).resize((W, H), Image.LANCZOS)).astype(np.float32) * GAIN
    blk = np.zeros((street.shape[0], W, 4), np.float32)
    top = FLOOR - H
    blk[max(0, top):FLOOR, :, :3] = wi[max(0, -top):]
    blk[:FLOOR, :, 3] = 255
    parts_s.append(blk)
    g = np.zeros((256, W, 4), np.float32); x = 0; t = 0
    while x < W:
        f = floor[:, ::-1] if t % 2 else floor
        g[:, x:x + f.shape[1]] = f[:, :W - x]; x += f.shape[1]; t += 1
    # seuil sombre aux deux bords (sortie / entrée par l'épaisseur du mur)
    ramp = np.ones(W); e = 18
    ramp[:e] = np.linspace(0.45, 1, e); ramp[-e:] = np.linspace(1, 0.45, e)
    g[..., :3] *= ramp[None, :, None]
    parts_g.append(g)
    inter.append((nx, w, name, wi, top))
    shift += w
    prev = ox
parts_s.append(street[:, prev * 2:]); parts_g.append(ground[:, prev * 2:])
street = np.concatenate(parts_s, 1); ground = np.concatenate(parts_g, 1)
old_w = meta['level_w']
meta['level_w'] = street.shape[1] // 2


def sh(x):
    """décale une abscisse de l'ancien niveau vers le nouveau"""
    d = 0
    for (ox, w, _, _) in INS:
        if x >= ox: d += w
    return x + d


nz = []
for z in zones:
    if z['x'] >= TRUNC: continue
    z = dict(z); z['x'] = sh(z['x']); nz.append(z)
for (nx, w, name, _, _) in inter:
    nz.append({'name': name, 'x': nx, 'w': w})
meta['zones'] = sorted(nz, key=lambda z: z['x'])

# couches de fond : prolongées en miroir pour couvrir le niveau plus long
for name, f in meta['layers']:
    a = strip(name)
    need = round(((meta['level_w'] - 640) * f + 640) * 2) + 8
    while a.shape[1] < need:
        a = np.concatenate([a, a[:, ::-1]], 1)
    save(name, a[:, :need])
save('street', street); save('ground', ground)
json.dump(meta, open(L + 'level.json', 'w'), indent=1)

# ambiance : flaques et néons décalés, rien dans les intérieurs ; nouveaux néons repérés
def inside(x):
    return any(nx - 4 <= x <= nx + w + 4 for (nx, w, _, _, _) in inter)
amb['puddles'] = [[sh(p[0]), p[1], p[2]] for p in amb['puddles'] if p[0] < TRUNC]
amb['puddles'] = [p for p in amb['puddles'] if not inside(p[0])]
amb['neons'] = [[sh(n[0]), n[1], sh(n[0]) + n[2] - n[0], n[3]] for n in amb['neons'] if n[0] < TRUNC]
for (nx, w, name, wi, top) in inter:
    pkm = (wi[..., 0] > 190) & (wi[..., 2] > 110) & (wi[..., 1] < 110)
    cols = np.where(pkm.sum(0) > 2)[0]
    if len(cols) == 0: continue
    runs, s0 = [], cols[0]
    for a, b in zip(cols[:-1], cols[1:]):
        if b - a > 10: runs.append((s0, a + 1)); s0 = b
    runs.append((s0, cols[-1] + 1))
    for a, b in runs:
        yy = np.where(pkm[:, a:b].any(1))[0]
        if pkm[:, a:b].sum() < 150: continue
        amb['neons'].append([float(nx + a // 2), float((top + yy.min()) // 2), float(nx + b // 2), float((top + yy.max()) // 2)])
json.dump(amb, open(L + 'ambient.json', 'w'))

# scripts : vagues, objets cassables, feux
g = open(BK + 'game.gd', encoding='utf-8').read()
g = re.sub(r'"trigger": (\d+)', lambda m: '"trigger": %d' % sh(int(m.group(1))), g)
block = re.search(r'const PROPS := \[(.*?)\n\]', g, re.S)
props = re.sub(r'\[(\d+), ', lambda m: '[%d, ' % sh(int(m.group(1))), block.group(1))
g = g.replace(block.group(1), props)
g = g.replace('"14_station": "LA STATION"}', '"14_station": "LA STATION",\n\t"30_int_garage": "L\'ATELIER", "31_int_entrepot": "LE REPAIRE DU ROI"}')
# combats placés dans les intérieurs : l'atelier et l'arène du boss
g = g.replace('"trigger": 2950', '"trigger": 2600').replace('"trigger": 5830', '"trigger": 6720')
open(GD + 'game.gd', 'w', encoding='utf-8').write(g)
a = open(BK + 'ambient.gd', encoding='utf-8').read()
fb = re.search(r'const FIRES := \[(.*?)\]\n', a, re.S)
a = a.replace(fb.group(1), re.sub(r'\[(\d+), ', lambda m: '[%d, ' % sh(int(m.group(1))), fb.group(1)))
a = a.replace('[5515, 209]]', '[5515, 209], [2290, 189]]')   # baril en feu de l'atelier
open(GD + 'ambient.gd', 'w', encoding='utf-8').write(a)
print('level_w', old_w, '->', meta['level_w'], 'zones', [(z['name'], z['x']) for z in meta['zones']])
print('chunks', meta['chunks'])
