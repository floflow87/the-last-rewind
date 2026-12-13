# Construit la Strate 3, LE BAS-PORT (années 50), à partir des images Higgsfield de BrawlProto/docs/higgsfield/decor_basport.
#   python build_basport.py
# Écrit assets/levels/basport/ (couches, level.json, ambient.json, _build.json) et les accessoires port_* dans assets/props/.
# Images sur fond vert uni (#00FF00) détourées ici ; les *_alpha.png sont déjà détourées (outil Higgsfield).
# world.json (vagues, objets, trappes) est écrit à la main, avec les positions données par _build.json.
import os, json
import numpy as np
from PIL import Image, ImageFilter

P = 'C:/Users/floma/Projets/BrawlProto/docs/higgsfield/decor_basport/'
ROOT = 'C:/Users/floma/Projets/AshesCity/'
L = ROOT + 'assets/levels/basport/'
PR = ROOT + 'assets/props/'
os.makedirs(L, exist_ok=True)
FLOOR = 508          # pied des façades (px, res 2)
SH = 720             # hauteur de l'écran en px
GAIN = np.array([0.93, 0.95, 0.97])
GAP = 36             # unités entre deux façades (le mur du quai passe derrière)
ENTRY = '91_usine_entree'
JAMB_FX = 0.598      # bord droit du portail de l'usine (fraction de la largeur de l'image détourée)

# parcours : (image, largeur en unités, intérieur ?, nom affiché)
ZONES = [
    ('80_entrepot', 540, False, "L'ENTREPÔT 7"),
    ('81_criee', 560, False, 'LA CRIÉE'),
    ('82_bar_ancre', 540, False, "LE BAR DE L'ANCRE"),
    ('83_conteneurs', 560, False, 'LES CONTENEURS'),
    ('87_entrepot_sombre', 560, False, 'LE DOCK ABANDONNÉ'),
    ('84_capitainerie', 540, False, 'LA CAPITAINERIE'),
    ('85_douane', 540, False, 'LA DOUANE'),
    ('104_escalier_voie', 540, False, "L'ESCALIER DE LA VOIE"),
    ('86_conserverie', 560, False, 'LA CONSERVERIE'),
    ('88_cargo', 640, False, 'LE MARIE-SEL'),
    ('89_grue', 540, False, 'SOUS LA GRUE'),
    ('90_citerne', 540, False, "LE COMPTOIR DE L'EAU"),
    (ENTRY, 520, False, "L'USINE DE DESSALEMENT"),
    ('92_int_usine', 720, True, 'LA SALLE DES POMPES'),
]
DARK = {'87_entrepot_sombre': 0.82}


def load_rgba(name):
    """Image détourée en float32 RGBA, recadrée sur son contenu. Renvoie aussi le cadre dans l'image source."""
    if os.path.exists(P + name + '_alpha.png'):
        a = np.asarray(Image.open(P + name + '_alpha.png').convert('RGBA')).astype(np.float32)
    else:
        rgb = np.asarray(Image.open(P + name + '.png').convert('RGB')).astype(np.float32)
        gness = rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])
        al = np.clip((110 - gness) / 60, 0, 1)
        g = np.where(gness > 0, np.maximum(rgb[..., 0], rgb[..., 2]), rgb[..., 1])
        rgb = np.dstack([rgb[..., 0], g, rgb[..., 2]])
        a = np.dstack([rgb, al * 255])
    ys, xs = np.where(a[..., 3] > 128)
    bb = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    return a[bb[1]:bb[3], bb[0]:bb[2]], bb


def resize(rgba, w, h):
    pm = np.dstack([rgba[..., :3] * rgba[..., 3:] / 255, rgba[..., 3]]).astype(np.float32)
    ch = [np.asarray(Image.fromarray(pm[..., c], 'F').resize((w, h), Image.LANCZOS)) for c in range(4)]
    A = np.clip(ch[3], 0, 255)
    return np.dstack([np.clip(np.dstack(ch[:3]) * 255 / np.maximum(A, 1e-3)[..., None], 0, 255), A])


def over(dst, src, x, y):
    H, W = dst.shape[:2]; h, w = src.shape[:2]
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x0 >= x1 or y0 >= y1: return
    s = src[y0 - y:y1 - y, x0 - x:x1 - x]; d = dst[y0:y1, x0:x1]
    sa = s[..., 3:] / 255; da = d[..., 3:] / 255
    na = sa + da * (1 - sa)
    d[..., :3] = (s[..., :3] * sa + d[..., :3] * da * (1 - sa)) / np.maximum(na, 1e-4)
    d[..., 3:] = na * 255


def blobs(rgba, gap=12, min_w=30):
    """objets séparés par des colonnes vides"""
    m = rgba[..., 3] > 100
    cols = np.where(m.any(0))[0]
    runs, st = [], cols[0]
    for a, b in zip(cols[:-1], cols[1:]):
        if b - a > gap: runs.append((st, a + 1)); st = b
    runs.append((st, cols[-1] + 1))
    out = []
    for a, b in runs:
        if b - a < min_w: continue
        sub = rgba[:, a:b]; yy = np.where(sub[..., 3].max(1) > 100)[0]
        out.append(sub[yy.min():yy.max() + 1])
    return out


def drop_floor_glow(rgba):
    """les planches détourées gardent la ligne lumineuse du sol peint sous les objets : on l'efface"""
    a = rgba.copy()
    c = a[..., :3]
    glow = ((c[..., 0] > 150) & (c[..., 2] > 150) & (c[..., 1] < 120)) | ((c[..., 2] > 170) & (c[..., 1] > 150) & (c[..., 0] < 110))
    rows = glow.sum(1) > a.shape[1] * 0.08
    if rows.any():
        y0 = np.where(rows)[0].min()
        a[max(0, y0 - 6):, :, 3] = 0
    return a


def save_png(a, path):
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA').save(path)


def save_strip(name, a, meta):
    for f in os.listdir(L):
        if f.startswith(name + '_') and f.endswith('.png'): os.remove(L + f)
    n = 0
    for x in range(0, a.shape[1], 4096):
        save_png(a[:, x:x + 4096], L + f'{name}_{n}.png'); n += 1
    meta['chunks'][name] = n


def tile_blend(img, need, ov=80):
    out = img.copy()
    ramp = np.linspace(0, 1, ov)[None, :, None]
    while out.shape[1] < need:
        nxt = img.copy()
        seam = out[:, -ov:] * (1 - ramp) + nxt[:, :ov] * ramp
        out = np.concatenate([out[:, :-ov], seam, nxt[:, ov:]], 1)
    return out[:, :need]


def tile(img, need):
    parts, w, k = [], 0, 0
    while w < need:
        parts.append(img[:, ::-1] if k % 2 else img); w += img.shape[1]; k += 1
    return np.concatenate(parts, 1)[:, :need]


def flat(name, w, h, crop_top=0):
    im = Image.open(P + name + '.png').convert('RGB')
    if crop_top: im = im.crop((0, crop_top, im.width, im.height))
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32)


# ------------------------------------------------------------------ disposition
x = 0
zones = []
prev_int = True
for name, w, interior, label in ZONES:
    if not interior and not prev_int and name != ENTRY:
        x += GAP
    zones.append({'name': name, 'x': x, 'w': w, 'interior': interior, 'label': label})
    x += w
    prev_int = interior
LW = x
print('niveau', LW, 'unités')
street = np.zeros((SH, LW * 2, 4), np.float32)
ground = np.zeros((256, LW * 2, 4), np.float32)

# mur du quai continu derrière les façades
wall, _ = load_rgba('93_mur')
WH = 170
wall = resize(wall, round(wall.shape[1] * WH / wall.shape[0]), WH)
wall[..., :3] *= GAIN * 0.88
xx = -40
while xx < LW * 2:
    over(street, wall, xx, FLOOR - WH + 6)
    xx += wall.shape[1] - 8

# sols : pavés et planches du quai, tôles de l'usine
sol = flat('94_sol', round(2688 * 256 / 1152), 256)
ground[:] = tile_blend(np.dstack([sol * GAIN, np.full(sol.shape[:2], 255.0)]), LW * 2)
sol_int = flat('95_sol_int', round(2688 * 256 / 850), 256, crop_top=302)
sol_int = np.dstack([sol_int * GAIN * 0.85, np.full(sol_int.shape[:2], 255.0)])

vents = []
entry = None
for z in zones:
    x0, W = z['x'] * 2, z['w'] * 2
    if z['interior']:
        wi = flat(z['name'], W, FLOOR) * GAIN
        street[:FLOOR, x0:x0 + W, :3] = wi
        street[:FLOOR, x0:x0 + W, 3] = 255
        g = tile_blend(sol_int, W)
        ramp = np.ones(W); e = 18
        ramp[:e] = np.linspace(0.45, 1, e); ramp[-e:] = np.linspace(1, 0.45, e)
        g = g.copy(); g[..., :3] *= ramp[None, :, None]
        ground[:, x0:x0 + W] = g
        continue
    rgba, bb = load_rgba(z['name'])
    h = round(rgba.shape[0] * W / rgba.shape[1])
    if h > FLOOR - 30:            # façade trop haute : on garde la proportion, centrée
        h = FLOOR - 30
        W2 = round(rgba.shape[1] * h / rgba.shape[0])
    else:
        W2 = W
    img = resize(rgba, W2, h)
    img[..., :3] *= GAIN
    if z['name'] in DARK:
        l_ = img[..., :3].mean(2, keepdims=True)
        img[..., :3] = (img[..., :3] * 0.5 + l_ * 0.5) * DARK[z['name']]
        # sol terne devant le dock abandonné (fondu sur les bords)
        gx0, gW = z['x'] * 2, z['w'] * 2
        e = 90
        ramp = np.ones(gW + 2 * e); ramp[:e] = np.linspace(0, 1, e); ramp[-e:] = np.linspace(1, 0, e)
        a0, a1 = max(0, gx0 - e), min(ground.shape[1], gx0 + gW + e)
        r_ = ramp[a0 - (gx0 - e):a1 - (gx0 - e)][None, :, None]
        g = ground[:, a0:a1, :3]
        lg = g.mean(2, keepdims=True)
        dull = np.minimum((lg * 0.85 + g * 0.15) * 0.6, 80.0)
        ground[:, a0:a1, :3] = g * (1 - r_) + dull * r_
    ox = x0 + (W - W2) // 2
    top = FLOOR + 4 - h
    over(street, img, ox, top)
    if z['name'] == ENTRY:
        entry = (ox, top, W2, h, img)
        continue
    # fumée : bosses du toit (cheminées, bouches d'aération), deux ou trois par façade
    al_ = img[..., 3] > 128
    topv = np.where(al_.any(0), al_.argmax(0), h)
    base = np.median(topv[topv < h])
    cand = []
    c = 0
    while c < W2:
        if topv[c] < base - 14:
            c2 = c
            while c2 < W2 and topv[c2] < base - 14: c2 += 1
            if 8 <= c2 - c <= 120:
                cand.append(((ox + (c + c2) / 2) / 2, (top + topv[c:c2].min()) / 2))
            c = c2
        c += 1
    rng = np.random.default_rng(len(vents) + 7)
    rng.shuffle(cand)
    for v in cand[:3]:
        vents.append([round(v[0], 1), round(v[1], 1), 0])
    for fx_ in (0.06, 0.94):
        if rng.random() < 0.4:
            vents.append([round((ox + W2 * fx_) / 2, 1), round((top + h * 0.55) / 2, 1), 1])

# raccords sur les jointures entre deux façades extérieures
objs = []
for o in blobs(drop_floor_glow(load_rgba('102_raccords')[0])):
    s = 0.6
    o = resize(o, round(o.shape[1] * s), round(o.shape[0] * s)); o[..., :3] *= GAIN
    objs.append(o)
k = 0
for a, b in zip(zones[:-1], zones[1:]):
    if a['interior'] or b['interior'] or b['name'] == ENTRY: continue
    sx = (a['x'] + a['w'] + b['x']) / 2
    o = objs[k % len(objs)]
    if (k // len(objs)) % 2: o = o[:, ::-1]
    over(street, o, round(sx * 2 - o.shape[1] / 2), FLOOR + 6 - o.shape[0]); k += 1

meta = {'level_w': LW, 'floor_y': 236, 'res': 2, 'chunks': {}, 'zones': [{'name': z['name'], 'x': z['x'], 'w': z['w']} for z in zones],
        'fg': 5, 'layers': [['sky', 0.05], ['city', 0.15], ['mid', 0.4]]}

# ciel, port au loin, entrepôts du milieu
def need(f): return round(((LW - 640) * f + 640) * 2) + 8
sky = flat('96_ciel', 1680, SH)
sky = np.dstack([sky * 0.92, np.full(sky.shape[:2], 255.0)])
save_strip('sky', tile(sky, need(0.05)), meta)
hz, _ = load_rgba('97_horizon')
hz = resize(hz, round(hz.shape[1] * 0.78), round(hz.shape[0] * 0.78)); hz[..., :3] *= 0.75
city = np.zeros((SH, need(0.15), 4), np.float32)
t = tile(hz, need(0.15))
over(city, t, 0, 560 - t.shape[0])
save_strip('city', city, meta)
md, _ = load_rgba('98_mid')
md = resize(md, round(md.shape[1] * 0.62), round(md.shape[0] * 0.62))
mid = np.zeros((SH, need(0.4), 4), np.float32)
xx, k = 0, 0
while xx < mid.shape[1]:
    o = (md if k % 2 == 0 else md[:, ::-1]).copy(); o[..., :3] *= 0.6
    over(mid, o, xx, 545 - o.shape[0]); xx += o.shape[1] - 10; k += 1
save_strip('mid', mid, meta)
save_strip('street', street, meta)
save_strip('ground', ground, meta)

# entrée de l'usine : le battant droit et le mur de droite passent devant les personnages
ox, top, ew, eh, ent = entry
jx = int(ew * JAMB_FX)
save_png(ent[:, jx:], L + 'door_jamb.png')
ez = [z for z in zones if z['name'] == ENTRY][0]
meta_door = {'x': (ox + jx) / 2, 'y': top / 2, 'gate_x': (ox + ew * 0.5) / 2}
print('chambranle', meta_door)

# premier plan (le dernier objet, la chaîne, pend du haut de l'écran)
fg = blobs(drop_floor_glow(load_rgba('99_fg')[0]))
tall = max(o.shape[0] for o in fg)
for i, o in enumerate(fg[:5]):
    s = 440 / tall
    o = resize(o, round(o.shape[1] * s), round(o.shape[0] * s)); o[..., :3] *= 0.5
    save_png(o, L + f'fg_{i}.png')
meta['fg'] = min(5, len(fg))
json.dump(meta, open(L + 'level.json', 'w'), indent=1)

# obstacles du quai
obs = blobs(drop_floor_glow(load_rgba('100_obstacles')[0]))
k = 2 * 213 / obs[0].shape[1]      # double finesse : wreck.gd dessine les port_* à moitié
for o, n in zip(obs, ['port_truck', 'port_cart', 'port_drums', 'port_crates']):
    o = resize(o, round(o.shape[1] * k), round(o.shape[0] * k))
    o[..., :3] = np.asarray(Image.fromarray(np.clip(o[..., :3], 0, 255).astype(np.uint8)).filter(ImageFilter.UnsharpMask(1.4, 70, 2))).astype(np.float32)
    save_png(o, PR + n + '.png')
    print(n, o.shape)

# trappes du quai (fermée, ouverte sur l'eau) et grille
tr = blobs(load_rgba('101_trappes')[0])
s = 90 / tr[0].shape[1]
hole = None
for o, n in zip(tr, ['port_manhole_closed', 'port_manhole_open', 'port_drain']):
    o2 = resize(o, round(o.shape[1] * s), round(o.shape[0] * s))
    save_png(o2, PR + n + '.png')
    if n == 'port_manhole_open':
        # le trou d'eau : pixels sombres verdâtres, dans la moitié gauche
        c = o2[..., :3]
        wet = (c[..., 1] > c[..., 0] + 8) & (o2[..., 3] > 200)
        ys_, xs_ = np.where(wet)
        hole = [round(float(xs_.mean()) / 2, 1), round(float(ys_.mean()) / 2, 1),
                round(float(xs_.max() - xs_.min()) / 4, 1), round(float(ys_.max() - ys_.min()) / 4, 1)]
    print(n, o2.shape)
print('trou (centre, demi-axes, unités)', hole)

# caisse lancée par le Débardeur, ancre du Capitaine
ac = blobs(load_rgba('103_ancre_caisse')[0])
an = ac[0]; cr = ac[-1]
save_png(resize(an, 160, round(an.shape[0] * 160 / an.shape[1])), PR + 'port_anchor.png')
save_png(resize(cr, 96, round(cr.shape[0] * 96 / cr.shape[1])), PR + 'port_crate.png')

# flaques : reflets vifs du sol
gr = ground[..., :3]
pud = []
lum = gr.max(2)
for xx in range(0, ground.shape[1], 16):
    for yy in range(58, 256, 12):
        if lum[yy, xx] > 205:
            pud.append([float(xx // 2), float(236 + yy // 2), 1 if gr[yy, xx, 2] > gr[yy, xx, 0] else 0])
json.dump({'neons': [], 'puddles': pud, 'vents': vents}, open(L + 'ambient.json', 'w'))
json.dump({'zones': {z['name']: z['label'] for z in zones}, 'jamb': meta_door, 'hole': hole,
           'zone_x': {z['name']: z['x'] for z in zones}, 'level_w': LW}, open(L + '_build.json', 'w', encoding='utf-8'), indent=1, ensure_ascii=False)
print('zones', [(z['name'], z['x'], z['w']) for z in zones])
print('fumées', len(vents), 'flaques', len(pud), 'chunks', meta['chunks'])
