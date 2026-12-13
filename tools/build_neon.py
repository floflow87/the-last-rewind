# Construit la Strate 2, NÉON-BOULEVARD, à partir des images Higgsfield de BrawlProto/docs/higgsfield/decor_neon.
#   python build_neon.py
# Écrit assets/levels/neon/ (couches, level.json, ambient.json, world.json) et les accessoires dans assets/props/.
# Images sur fond vert uni (#00FF00) détourées ici ; les planches *_alpha.png sont déjà détourées (outil Higgsfield).
import os, json
import numpy as np
from PIL import Image, ImageFilter

P = 'C:/Users/floma/Projets/BrawlProto/docs/higgsfield/decor_neon/'
ROOT = 'C:/Users/floma/Projets/AshesCity/'
L = ROOT + 'assets/levels/neon/'
PR = ROOT + 'assets/props/'
os.makedirs(L, exist_ok=True)
FLOOR = 508          # pied des façades (px, res 2)
SH = 720             # hauteur de l'écran en px
GAIN = np.array([0.95, 0.92, 0.97])
GAP = 36             # unités entre deux façades (le mur continu passe derrière)

# parcours : (image, largeur en unités, intérieur ?, nom affiché)
ZONES = [
    ('40_arcade', 540, False, "LA SALLE D'ARCADE"),
    ('41_diner', 540, False, 'LE DINER CHROMÉ'),
    ('42_videoclub', 530, False, 'LE VIDÉOCLUB'),
    ('43_cabines', 560, False, 'LES CABINES'),
    ('55_immeuble_sombre', 560, False, 'LES TAUDIS'),
    ('56_entrepot_sombre', 560, False, 'LE MONT-DE-PIÉTÉ'),
    ('45_disco', 560, False, 'LE PALACE'),
    ('46_ruelle', 540, False, 'LA RUELLE DES ENSEIGNES'),
    ('47_motel', 540, False, 'LE MOTEL'),
    ('48_drivein', 560, False, 'LE DRIVE-IN'),
    ('49_bowling', 540, False, 'LE BOWLING'),
    ('51_metro', 580, False, 'SOUS LE MÉTRO AÉRIEN'),
    ('44_motos', 540, False, 'LE GARAGE DE LA MEUTE'),
    ('54_entree_garage', 500, False, "L'ENTRÉE DU REPAIRE"),
    ('53_int_garage', 720, True, 'LE REPAIRE DE LA REINE'),
]
DARK = {'55_immeuble_sombre': 0.8, '56_entrepot_sombre': 0.8}   # partie sombre : moins colorée


def load_rgba(name):
    """Image détourée en float32 RGBA, recadrée sur son contenu. Renvoie aussi le cadre dans l'image source."""
    if os.path.exists(P + name + '_alpha.png'):
        a = np.asarray(Image.open(P + name + '_alpha.png').convert('RGBA')).astype(np.float32)
    else:
        rgb = np.asarray(Image.open(P + name + '.png').convert('RGB')).astype(np.float32)
        gness = rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])
        al = np.clip((110 - gness) / 60, 0, 1)
        # le vert qui bave sur les bords : ramené au niveau des deux autres canaux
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
    """répète une image sans miroir, en fondu sur ov px (les lignes en perspective restent droites)"""
    out = img.copy()
    ramp = np.linspace(0, 1, ov)[None, :, None]
    while out.shape[1] < need:
        nxt = img.copy()
        seam = out[:, -ov:] * (1 - ramp) + nxt[:, :ov] * ramp
        out = np.concatenate([out[:, :-ov], seam, nxt[:, ov:]], 1)
    return out[:, :need]


def tile(img, need):
    """répète une image en miroir jusqu'à la largeur voulue"""
    parts, w, k = [], 0, 0
    while w < need:
        parts.append(img[:, ::-1] if k % 2 else img); w += img.shape[1]; k += 1
    return np.concatenate(parts, 1)[:, :need]


# ------------------------------------------------------------------ disposition
x = 0
zones = []
prev_int = True
for name, w, interior, label in ZONES:
    if not interior and not prev_int and name != '54_entree_garage':
        x += GAP
    zones.append({'name': name, 'x': x, 'w': w, 'interior': interior, 'label': label})
    x += w
    prev_int = interior
LW = x
print('niveau', LW, 'unités')
street = np.zeros((SH, LW * 2, 4), np.float32)
ground = np.zeros((256, LW * 2, 4), np.float32)

# mur continu derrière les façades extérieures
wall, _ = load_rgba('60_mur')
WH = 190
wall = resize(wall, round(wall.shape[1] * WH / wall.shape[0]), WH)
wall[..., :3] *= GAIN * 0.72
xx = -40
while xx < LW * 2:
    over(street, wall, xx, FLOOR - WH + 6)
    xx += wall.shape[1] - 8

# sols
sol = np.asarray(Image.open(P + '62c_sol.png').convert('RGB')).astype(np.float32)
sol = np.asarray(Image.fromarray(sol.astype(np.uint8)).resize((round(1344 * 256 / 576), 256), Image.LANCZOS)).astype(np.float32)
sol = np.dstack([sol * GAIN, np.full(sol.shape[:2], 255.0)])
ground[:] = tile_blend(sol, LW * 2)
sol_int = np.asarray(Image.open(P + '63_sol_int.png').convert('RGB')).astype(np.float32)
sol_int = np.asarray(Image.fromarray(sol_int[150:].astype(np.uint8)).resize((round(1344 * 256 / 426), 256), Image.LANCZOS)).astype(np.float32)
sol_int = np.dstack([sol_int * GAIN * 0.85, np.full(sol_int.shape[:2], 255.0)])

door_rect = None
neons = []
vents = []
rngn = np.random.default_rng(3)
for z in zones:
    x0, W = z['x'] * 2, z['w'] * 2
    if z['interior']:
        wi = np.asarray(Image.open(P + z['name'] + '.png').convert('RGB')).astype(np.float32)
        Hh = FLOOR
        wi = np.asarray(Image.fromarray(wi.astype(np.uint8)).resize((W, Hh), Image.LANCZOS)).astype(np.float32) * GAIN
        street[:FLOOR, x0:x0 + W, :3] = wi
        street[:FLOOR, x0:x0 + W, 3] = 255
        g = ground[:, x0:x0 + W].copy()
        # dalle de béton du garage : les lignes jaunes de la chaussée sont effacées
        c3 = g[..., :3]
        paint = (c3[..., 0] > 110) & (c3[..., 1] > 75) & (c3[..., 2] < 0.62 * c3[..., 0])
        pm = np.asarray(Image.fromarray((paint * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
        # on bouche avec la texture voisine (décalée de quelques rangées), pas avec un flou
        for sh_ in (26, -26, 52, -52):
            src_ = np.roll(c3, sh_, 0)
            okm = pm & ~np.roll(pm, sh_, 0)
            c3[okm] = src_[okm]
            pm = pm & ~okm
        # pas de pluie peinte dans le garage : les traits verticaux fins disparaissent
        c3 = np.asarray(Image.fromarray(np.clip(c3, 0, 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5))).astype(np.float32)
        lum_ = c3.mean(2, keepdims=True)
        c3 = (lum_ * 0.75 + c3 * 0.25) * np.array([0.76, 0.69, 0.62])   # béton gras, gris-brun
        # joints de dalles et taches d'huile
        hh, ww = c3.shape[:2]
        for jy in (70, 150, 236):
            c3[jy:jy + 2] *= 0.72
        for jx in range(110, ww, 230):
            c3[:, jx:jx + 2] *= 0.75
        rngo = np.random.default_rng(11)
        yy_, xx_ = np.mgrid[0:hh, 0:ww].astype(np.float32)
        for _ in range(7):
            ox_, oy_ = rngo.uniform(60, ww - 60), rngo.uniform(40, hh - 20)
            rx_, ry_ = rngo.uniform(30, 70), rngo.uniform(8, 18)
            d_ = ((xx_ - ox_) / rx_) ** 2 + ((yy_ - oy_) / ry_) ** 2
            c3 *= (1 - 0.45 * np.exp(-d_ * 2.2))[..., None]
        g[..., :3] = c3
        ramp = np.ones(W); e = 18
        ramp[:e] = np.linspace(0.45, 1, e); ramp[-e:] = np.linspace(1, 0.45, e)
        g = g.copy(); g[..., :3] *= ramp[None, :, None]
        ground[:, x0:x0 + W] = g
        src = wi
        top = 0
    else:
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
            img[..., :3] = (img[..., :3] * 0.45 + l_ * 0.55) * DARK[z['name']]
            # sol terne : sans néon, rien ne se reflète (fondu sur les bords de la façade)
            gx0, gW = z['x'] * 2, z['w'] * 2
            e = 90
            ramp = np.ones(gW + 2 * e); ramp[:e] = np.linspace(0, 1, e); ramp[-e:] = np.linspace(1, 0, e)
            a0, a1 = max(0, gx0 - e), min(ground.shape[1], gx0 + gW + e)
            r_ = ramp[a0 - (gx0 - e):a1 - (gx0 - e)][None, :, None]
            g = ground[:, a0:a1, :3]
            lg = g.mean(2, keepdims=True)
            dull = (lg * 0.9 + g * 0.1) * 0.62
            dull = np.minimum(dull, 70.0 + (dull - 70.0) * 0.4)       # plus de reflets vifs
            paint = ((g[..., 0] > 120) & (g[..., 1] > 80) & (g[..., 2] < 0.6 * g[..., 0]))[..., None]
            dull = np.where(paint, g * 0.7, dull)                     # la peinture jaune reste jaune
            ground[:, a0:a1, :3] = g * (1 - r_) + dull * r_
            # un spot au mur : lampe chaude au-dessus d'une porte, sa lumière tombe sur le trottoir
            fx = 0.32 if z['name'] == '55_immeuble_sombre' else 0.68
            lx, ly = int(W2 * fx), int(h * 0.48)
            yy_, xx_ = np.mgrid[0:h, 0:W2].astype(np.float32)
            warm = np.array([255.0, 196.0, 120.0])
            d2 = ((xx_ - lx) / 70.0) ** 2 + ((yy_ - ly) / 55.0) ** 2
            halo = np.exp(-d2 * 1.6) * 0.75
            cone = np.clip(1 - np.abs(xx_ - lx) / (14 + (yy_ - ly).clip(0) * 0.55), 0, 1) * ((yy_ > ly) * np.exp(-(yy_ - ly) / 260.0)) * 0.28
            k_ = (halo + cone)[..., None] * (img[..., 3:] > 0)
            img[..., :3] = img[..., :3] + (warm - img[..., :3]) * k_ * 0.6 + warm * k_ * 0.25
            bulb = ((xx_ - lx) / 6.0) ** 2 + ((yy_ - ly) / 4.0) ** 2 < 1
            img[bulb, :3] = [255, 240, 205]
            img[(np.abs(xx_ - lx) < 9) & (yy_ > ly - 8) & (yy_ < ly - 3), :3] = [40, 36, 40]    # applique
            gl = (x0 + (W - W2) // 2 + lx)
            gy_, gx_ = np.mgrid[0:256, 0:160].astype(np.float32)
            pool = np.exp(-(((gx_ - 80) / 70.0) ** 2 + ((gy_ - 10) / 40.0) ** 2) * 2.0)[..., None] * 0.5
            b0 = max(0, gl - 80)
            seg = ground[:, b0:b0 + 160, :3]
            pp = pool[:, :seg.shape[1]]
            ground[:, b0:b0 + 160, :3] = seg + (warm * 0.55 - seg) * pp * 0.6
        ox = x0 + (W - W2) // 2
        top = FLOOR + 4 - h
        over(street, img, ox, top)
        if z['name'] == '45_disco':
            # cadre des portes dans l'image source : (552, 296) - (792, 502)
            k = W2 / (bb[2] - bb[0])
            dx0 = ox + (552 - bb[0]) * k; dx1 = ox + (792 - bb[0]) * k
            dy0 = top + (296 - bb[1]) * k; dy1 = top + (502 - bb[1]) * k
            door_rect = [round(dx0 / 2, 1), round(dy0 / 2, 1), round((dx1 - dx0) / 2, 1), round((dy1 - dy0) / 2, 1)]
        src = img[..., :3]
        x0 = ox
        if z['name'] != '54_entree_garage':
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
            for fx_ in (0.06, 0.94):            # tuyaux le long des murs : petits jets à mi-hauteur
                if rng.random() < 0.5:
                    vents.append([round((ox + W2 * fx_) / 2, 1), round((top + h * 0.55) / 2, 1), 1])
    # néons roses et cyan repérés pour les faire grésiller
    for ci, mask in enumerate([(src[..., 0] > 200) & (src[..., 2] > 140) & (src[..., 1] < 120),
                 (src[..., 2] > 200) & (src[..., 1] > 190) & (src[..., 0] < 120)]):
        cols = np.where(mask.sum(0) > 2)[0]
        if len(cols) == 0: continue
        runs, s0 = [], cols[0]
        for a, b in zip(cols[:-1], cols[1:]):
            if b - a > 10: runs.append((s0, a + 1)); s0 = b
        runs.append((s0, cols[-1] + 1))
        for a, b in runs:
            if mask[:, a:b].sum() < 200: continue
            yy = np.where(mask[:, a:b].any(1))[0]
            broken = 1 if rngn.random() < 0.35 and not z['interior'] else 0
            if broken:
                mid = (a + b) // 2
                sub = mask[:, mid:b]
                ys_, xs_ = np.where(sub)
                px = street[top + ys_, x0 + mid + xs_]
                l_ = px[:, :3].mean(1, keepdims=True)
                px[:, :3] = l_ * 0.28 + np.array([30, 22, 36])        # tube éteint, verre gris sale
                street[top + ys_, x0 + mid + xs_] = px
                neons.append([float((x0 + mid) // 2), float((top + yy.min()) // 2), float((x0 + b) // 2), float((top + yy.max()) // 2), ci, 1])
                b = mid
            neons.append([float((x0 + a) // 2), float((top + yy.min()) // 2), float((x0 + b) // 2), float((top + yy.max()) // 2), ci])

# raccords sur les jointures entre deux façades extérieures
objs = []
for o in blobs(load_rgba('61_raccords')[0]):
    s = 0.62
    o = resize(o, round(o.shape[1] * s), round(o.shape[0] * s)); o[..., :3] *= GAIN
    objs.append(o)
k = 0
for a, b in zip(zones[:-1], zones[1:]):
    if a['interior'] or b['interior']: continue
    sx = (a['x'] + a['w'] + b['x']) / 2
    o = objs[k % len(objs)]
    if (k // len(objs)) % 2: o = o[:, ::-1]
    over(street, o, round(sx * 2 - o.shape[1] / 2), FLOOR + 6 - o.shape[0]); k += 1

meta = {'level_w': LW, 'floor_y': 236, 'res': 2, 'chunks': {}, 'zones': [{'name': z['name'], 'x': z['x'], 'w': z['w']} for z in zones],
        'fg': 5, 'layers': [['sky', 0.05], ['city', 0.15], ['mid', 0.4]]}

# ciel, ville au loin, couche du milieu
def need(f): return round(((LW - 640) * f + 640) * 2) + 8
sky = np.asarray(Image.open(P + '64_ciel.png').convert('RGB')).astype(np.float32)
sky = np.asarray(Image.fromarray(sky.astype(np.uint8)).resize((1680, SH), Image.LANCZOS)).astype(np.float32)
sky = np.dstack([sky * 0.9, np.full(sky.shape[:2], 255.0)])
save_strip('sky', tile(sky, need(0.05)), meta)
hz, _ = load_rgba('65_horizon')
hz = resize(hz, round(hz.shape[1] * 1.55), round(hz.shape[0] * 1.55)); hz[..., :3] *= 0.8
city = np.zeros((SH, need(0.15), 4), np.float32)
t = tile(hz, need(0.15))
over(city, t, 0, 560 - t.shape[0])
save_strip('city', city, meta)
ma, _ = load_rgba('66_mid_a'); mb, _ = load_rgba('67_mid_b')
ma = resize(ma, round(ma.shape[1] * 0.95), round(ma.shape[0] * 0.95)); mb = resize(mb, round(mb.shape[1] * 1.1), round(mb.shape[0] * 1.1))
mid = np.zeros((SH, need(0.4), 4), np.float32)
xx, k = 0, 0
while xx < mid.shape[1]:
    o = [ma, mb, ma[:, ::-1], mb[:, ::-1]][k % 4]
    o = o.copy(); o[..., :3] *= 0.62
    over(mid, o, xx, 545 - o.shape[0]); xx += o.shape[1] - 10; k += 1
save_strip('mid', mid, meta)
save_strip('street', street, meta)
save_strip('ground', ground, meta)

# entrée du garage : le pilier droit et le linteau passent devant les personnages
ez = [z for z in zones if z['name'] == '54_entree_garage'][0]
ent, _ = load_rgba('54_entree_garage')
eh = FLOOR - 30
ew = round(ent.shape[1] * eh / ent.shape[0])
ent = resize(ent, ew, eh); ent[..., :3] *= GAIN
cols_ = (ent[..., 3] > 128).sum(0)
# pilier droit : colonne pleine sur toute la hauteur, dans le dernier quart
pr_ = np.where(cols_[int(ew * 0.75):] > eh * 0.85)[0] + int(ew * 0.75)
jamb = ent[:, pr_.min():].copy()
save_png(jamb, L + 'door_jamb.png')
meta_door = {'x': (ez['x'] * 2 + (ez['w'] * 2 - ew) // 2 + pr_.min()) / 2, 'y': (FLOOR + 4 - eh) / 2}
print('chambranle', meta_door, jamb.shape)

# premier plan
fg = blobs(load_rgba('68_fg')[0])
tall = max(o.shape[0] for o in fg)
for i, o in enumerate(fg[:5]):
    s = 440 / tall
    o = resize(o, round(o.shape[1] * s), round(o.shape[0] * s)); o[..., :3] *= 0.55
    save_png(o, L + f'fg_{i}.png')
meta['fg'] = min(5, len(fg))
json.dump(meta, open(L + 'level.json', 'w'), indent=1)

# obstacles, cabines, portes, plaques
obs = blobs(load_rgba('69_obstacles')[0])
k = 2 * 213 / obs[0].shape[1]      # double finesse (wreck.gd les dessine à moitié) + léger renfort de netteté
for o, n in zip(obs, ['neon_car_a', 'neon_car_b', 'neon_barrier', 'neon_jersey']):
    o = resize(o, round(o.shape[1] * k), round(o.shape[0] * k))
    o[..., :3] = np.asarray(Image.fromarray(np.clip(o[..., :3], 0, 255).astype(np.uint8)).filter(ImageFilter.UnsharpMask(1.4, 70, 2))).astype(np.float32)
    save_png(o, PR + n + '.png')
bo = blobs(load_rgba('70_cabines_portes')[0])
for o, n in zip(bo, ['booth_closed', 'booth_open']):
    s = 210 / o.shape[0]
    save_png(resize(o, round(o.shape[1] * s), round(o.shape[0] * s)), PR + n + '.png')
dd = blobs(load_rgba('71_disco_portes')[0])
save_png(resize(dd[1], 240, 206), PR + 'disco_door_open.png')
eg = blobs(load_rgba('72_egouts')[0])
s = 90 / eg[0].shape[1]       # même échelle pour les trois : la plaque fermée fait 90 px
for o, n in zip(eg, ['manhole_closed', 'manhole_open', 'drain']):
    save_png(resize(o, round(o.shape[1] * s), round(o.shape[0] * s)), PR + n + '.png')

# flaques (pas dans l'eau) : reflets vifs du sol
gr = ground[..., :3]
pud = []
lum = gr.max(2)
for xx in range(0, ground.shape[1], 16):
    for yy in range(58, 256, 12):
        if lum[yy, xx] > 200:
            pud.append([float(xx // 2), float(236 + yy // 2), 1 if gr[yy, xx, 2] > gr[yy, xx, 0] else 0])
json.dump({'neons': neons, 'puddles': pud, 'vents': vents}, open(L + 'ambient.json', 'w'))
json.dump({'zones': {z['name']: z['label'] for z in zones}, 'door_rect': door_rect, 'jamb': meta_door,
           'zone_x': {z['name']: z['x'] for z in zones}}, open(L + '_build.json', 'w', encoding='utf-8'), indent=1, ensure_ascii=False)
print('zones', [(z['name'], z['x'], z['w']) for z in zones])
print('porte', door_rect, 'néons', len(neons), 'flaques', len(pud), 'chunks', meta['chunks'])
