"""Les Jardins Suspendus (Strate 4) : assemble les images Higgsfield de docs/higgsfield/decor_jardins/
en un décor continu sur la géométrie des « mondes à étages ».
Rue basse -> grand escalier -> terrasse -> allée verticale -> rue haute -> passerelle au-dessus du vide
-> parvis de l'arène -> rampe -> fosse. Écrit assets/levels/jardins/. Unités de jeu ; images en 2 px par unité."""
import json, os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "docs", "higgsfield", "decor_jardins")
OUT = os.path.join(ROOT, "assets", "levels", "jardins")
R = 2
W, TOPY, H = 6440, -540, 900            # la carte couvre y = -540 .. 360
BAND, EDGE = 104, 12                    # profondeur du sol, bordure devant
A = dict(x0=0, x1=1500, top=246, h=BAND)
S = dict(x0=1500, x1=1900, top=246, h=BAND, rise=120)
B = dict(x0=1900, x1=2800, top=126, h=BAND)
C = dict(x0=2636, x1=4200, top=-294, h=BAND)
# montée en biais : le passage part vers le fond ET vers la droite. ALB / ALT = bord gauche en bas (y 126) et en haut (y -190)
ALB, ALT, ALW, LEAN = 2480, 2612, 216, 132 / 316
V = dict(x0=round(ALB + 38 + LEAN * (126 + 294), 1), x1=round(ALB + ALW - 24 + LEAN * (126 + 294), 1), top=-294, h=126 + BAND + 294, cam="follow",
         slant=round(-LEAN * (126 + BAND + 294), 1))          # slant : décalage du bas par rapport au haut
P = dict(x0=4200, x1=4720, top=-262, h=38, void=True)          # passerelle : on tombe si on est mis à terre au bord
D = dict(x0=4720, x1=5500, top=-294, h=BAND)
Q = dict(x0=5500, x1=5760, top=-294, h=BAND, rise=-90)         # rampe qui descend dans la fosse
F = dict(x0=5760, x1=W, top=-204, h=BAND)


def src(n, crop=True):
    im = Image.open(os.path.join(SRC, n + ".webp")).convert("RGBA")
    if crop:
        im = im.crop(im.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox())
    return im


def fit(im, w=None, h=None):
    """w, h en unités"""
    if w is None: w = h * im.width / im.height
    if h is None: h = w * im.height / im.width
    return im.resize((round(w * R), round(h * R)), Image.LANCZOS)


def dim(im, k, sat=1.0):
    a = im.getchannel("A")
    im = ImageEnhance.Color(im.convert("RGB")).enhance(sat)
    im = ImageEnhance.Brightness(im).enhance(k).convert("RGBA")
    im.putalpha(a)
    return im


def tile(im, w):
    """répète en miroir (raccord exact) sur w pixels"""
    o = Image.new("RGBA", (w, im.height)); x = k = 0
    while x < w:
        o.paste(im if k % 2 == 0 else im.transpose(Image.FLIP_LEFT_RIGHT), (x, 0)); x += im.width; k += 1
    return o


def quilt(im, n, ov=56, flips=(False, True), smin=0.0, smax=0.4):
    """prolonge une matière vers le bas sur n lignes : chaque reprise est cousue le long des joints de mortier
    (coupe de moindre différence), jamais au milieu d'une pierre. smin/smax : début possible de la reprise"""
    if im.mode == "RGBA":                                       # contours transparents : la couleur voisine déborde, pas de noir
        q = np.asarray(im).copy(); solid = q[..., 3] > 250
        for y in range(q.shape[0]):
            xs = np.where(solid[y])[0]
            if len(xs) and len(xs) < q.shape[1]:
                q[y, :xs[0], :3] = q[y, xs[0], :3]; q[y, xs[-1] + 1:, :3] = q[y, xs[-1], :3]
        im = Image.fromarray(q, "RGBA")
    a = np.asarray(im.convert("RGB")).astype(np.float32); h = a.shape[0]
    out = [a]; total = h; g = lambda q: q[::2, ::4].mean(2)
    vars_ = [a[:, ::-1] if f else a for f in flips]; last = None
    while total < n:
        cur = out[-1]; end = cur[-ov:]; best = None
        for k, v in enumerate(vars_):
            for s0 in range(int(h * smin), max(int(h * smin) + 1, min(int(h * smax), h - ov * 2)), 4):
                if last is not None and last[0] == k and abs(last[1] - s0) < 24: continue
                e = np.sort(np.abs(g(end) - g(v[s0:s0 + ov])), axis=0)[:6].mean()
                if best is None or e < best[0]: best = (e, k, s0)
        _, k, s0 = best; last = (k, s0); v = vars_[k][s0:]
        # reprise sombre (mortier) préférée, écart faible exigé
        err = np.abs(end - v[:ov]).mean(2) + 0.35 * (end.mean(2) + v[:ov].mean(2)) * 0.5
        c = err.copy()
        for x in range(1, c.shape[1]):
            q = c[:, x - 1]; m = np.minimum(q, np.minimum(np.r_[1e9, q[:-1]], np.r_[q[1:], 1e9])); c[:, x] += m
        y = int(c[:, -1].argmin()); cut = np.zeros(c.shape[1], int)
        for x in range(c.shape[1] - 1, -1, -1):
            cut[x] = y
            if x: lo = max(0, y - 1); y = lo + int(c[lo:y + 2, x - 1].argmin())
        w = np.clip((np.arange(ov)[:, None] - cut[None, :]) / 2.0 + 0.5, 0, 1)[..., None]
        out[-1] = cur[:-ov]; out.append(np.concatenate([end * (1 - w) + v[:ov] * w, v[ov:]])); total += v.shape[0] - ov
    return Image.fromarray(np.concatenate(out)[:n].astype(np.uint8)).convert("RGBA")


_wide = {}
def wide(im, w, ov=110):
    """prolonge vers la droite, mêmes coutures (déterministe : deux largeurs différentes commencent pareil)"""
    key = id(im)
    if key not in _wide or _wide[key][1].width < w:
        n = max(w, 4096)
        _wide[key] = (im, quilt(im.convert("RGB").transpose(Image.TRANSPOSE), n, ov, (False,), 0.0, 0.45).transpose(Image.TRANSPOSE))
    return _wide[key][1].crop((0, 0, w, im.height))


def vtile(im, h, plain=False):
    """prolonge un mur vers le bas ; plain : sans les niches à lanterne"""
    base = im.crop((0, round(im.height * 0.64), im.width, im.height)) if plain else im
    if h <= base.height: return base.crop((0, 0, base.width, h))
    o = Image.new("RGBA", (im.width, h)); rest = im.crop((0, round(im.height * 0.6), im.width, im.height))
    if plain: return quilt(base, h, 40, (False, True), 0.0, 0.3)
    a = np.asarray(quilt(rest, h - im.height + rest.height, 40, (False, True), 0.0, 0.3))
    o.paste(im.crop((0, 0, im.width, im.height - rest.height)), (0, 0)); o.paste(Image.fromarray(a), (0, im.height - rest.height))
    return o


def objects(n):
    """découpe une planche d'objets alignés"""
    im = src(n); cols = np.asarray(im.getchannel("A")).max(0) > 60
    xs = np.where(cols)[0]; cut = np.where(np.diff(xs) > 25)[0]
    out = []
    for a, b in zip([xs[0]] + [xs[i + 1] for i in cut], [xs[i] for i in cut] + [xs[-1]]):
        o = im.crop((a, 0, b + 1, im.height)); out.append(o.crop(o.getchannel("A").getbbox()))
    return out


street = Image.new("RGBA", (W * R, H * R))
def X(x): return round(x * R)
def Y(y): return round((y - TOPY) * R)
def put(im, x, y): street.alpha_composite(im, (X(x), max(0, Y(y))), (0, max(0, -Y(y))))
def foot(im, x, y): put(im, x, y - im.height / R)              # posé, le bas à y

# ---------------------------------------------------------------- matières
wall = src("18_mur", False)
k = 0.34
wall = wall.resize((round(wall.width * k), round(wall.height * k)), Image.LANCZOS)
CAP = round(200 * k)                                            # frise à la grecque
frieze, blocks = wall.crop((0, 0, wall.width, CAP)), wall.crop((0, CAP + 6, wall.width, wall.height))
low = dim(wall.crop((0, 0, wall.width, 190)), 0.8)              # muret de fond (95 unités)
under = dim(blocks, 0.62)                                       # massifs sous les étages
paving = src("10_dalles", False).crop((0, 560, 3061, 1150)).resize((1240, (BAND + 10) * R), Image.LANCZOS)
paving = dim(paving, 0.86, 0.68)
sand = src("11_sable", False).resize((680 * R, (BAND + 14) * R), Image.LANCZOS)
sand = dim(sand, 0.8, 0.85)
pale = dim(src("20_marches", False).crop((0, 330, 3061, 1312)).resize((900, (BAND + 10) * R), Image.LANCZOS), 0.6, 1.25)
SAN = (214, 160, 92, 255); SAN_D = (120, 78, 60, 255); INK = (38, 22, 34, 255)
dr = ImageDraw.Draw(street)


def edge(x0, x1, y):
    """bordure de pierre au bord d'un étage"""
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y + EDGE) - 1], fill=(176, 122, 74, 255))
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y) + 3], fill=SAN)
    dr.rectangle([X(x0), Y(y + EDGE) - 5, X(x1) - 1, Y(y + EDGE) - 1], fill=SAN_D)
    for x in range(int(x0), int(x1), 40):
        dr.rectangle([X(x), Y(y), X(x) + 1, Y(y + EDGE) - 1], fill=INK)


def massif(x0, x1, y0, y1, plain=False):
    put(vtile(wide(under, X(x1) - X(x0)), Y(y1) - Y(y0), plain), x0, y0)


def floor(x0, x1, top, phase=0):
    t = wide(paving, X(x1) - X(x0) + phase).crop((phase, 0, phase + X(x1) - X(x0), paving.height))
    put(t, x0, top - 10)
    edge(x0, x1, top + BAND)


def seuil(x, top, bot=None, w=18):
    """seuil : une rangée de dalles taillées, encastrée à fleur de sol. Elle part du pied du pilier ; les dalles
    grandissent vers l'avant comme le reste du sol, et la dernière tourne sur la bordure"""
    y0, y1 = Y(top - 8), Y(top + BAND + EDGE if bot is None else bot); ye = y1 - X(EDGE); xa, xb = X(x - w / 2), X(x + w / 2)
    sl = pale.crop((0, 0, xb - xa, ye - y0)); street.paste(sl, (xa, y0))
    y, h = y0, 15.0; k = 0
    while y < ye:
        e = min(ye, round(y + h)); k += 1
        a = np.zeros((e - y, xb - xa, 4), np.uint8); a[..., 3] = (0, 26, 12)[k % 3]; a[..., :3] = (40, 20, 34)
        a[0, :] = (255, 226, 170, 90); a[:, 0] = (255, 226, 170, 70); a[-2:, :] = INK[:3] + (190,); a[:, -1] = INK[:3] + (150,)
        street.alpha_composite(Image.fromarray(a, "RGBA"), (xa, y)); y = e; h *= 1.17
    for xx in (xa - 2, xb): dr.rectangle([xx, y0, xx + 1, ye - 1], fill=INK)
    dr.rectangle([xa - 2, ye, xb + 1, y1 - 1], fill=(160, 112, 72, 255)); dr.rectangle([xa - 2, ye, xb + 1, ye + 3], fill=SAN)
    dr.rectangle([xa - 2, y1 - 5, xb + 1, y1 - 1], fill=SAN_D)
    for xx in (xa - 2, xb): dr.rectangle([xx, ye, xx + 1, y1 - 1], fill=INK)


# ---------------------------------------------------------------- massifs et sols
massif(1500, 3200, 126 + BAND, 360)
massif(2872, 3200, C["top"] + BAND + 10, 360)
massif(3200, 4200, C["top"] + BAND + 10, -30)
massif(4720, W, C["top"] + BAND + 10, 120, True)              # parvis, rampe et fosse : un seul mur, sans niche coupée par la pente
tile_low = tile(low, X(W))
for x0, x1, t in ((0, 1500, 246), (1900, 2470, 126), (2590, 4200, -294), (4720, 5500, -294)):
    put(tile_low.crop((X(x0), 0, X(x1), low.height)), x0, t + 4 - low.height / R)
# grand mur derrière l'escalier (assises fixes) puis derrière la rampe
stair_wall = dim(vtile(wide(blocks, X(400)), X(280)), 0.85)
stair_wall.alpha_composite(dim(tile(frieze, X(400)), 0.92))
put(stair_wall, 1500, -10)
ramp_wall = dim(vtile(wide(blocks, X(262)), X(350)), 0.66)
ramp_wall.alpha_composite(dim(tile(frieze, X(262)), 0.75))
put(ramp_wall, 5500, -540)
floor(0, 1500, 246)
floor(1900, 2872, 126, 300)
# escalier : 16 marches de pierre claire ; la maçonnerie du dessous est d'un seul tenant
n = 16; sw = (S["x1"] - S["x0"]) / n
marche = src("20_marches", False).crop((0, 330, 3061, 1312)).resize((900, (BAND + 10) * R), Image.LANCZOS)
marche = dim(marche, 0.7, 1.0)
pv = tile(marche, X(420))
socle = vtile(wide(under, X(1700)), Y(360) - Y(126 + BAND))
for i in range(n):
    x0 = S["x0"] + i * sw; t = S["top"] - S["rise"] * (i + 0.5) / n
    xa, xb = X(x0), X(x0 + sw)
    yb = Y(t + BAND); y0 = Y(126 + BAND)
    street.paste(socle.crop((xa - X(1500), max(0, yb - y0), xb - X(1500), socle.height)), (xa, max(yb, y0)))
    put(pv.crop((xa - X(1500), 0, xb - X(1500), pv.height)), x0, t - 10)
    dr.rectangle([xa, yb, xb - 1, yb + EDGE * R - 1], fill=(176, 122, 74, 255))      # nez de marche vu de face
    dr.rectangle([xa, yb, xb - 1, yb + 3], fill=SAN)
    dr.rectangle([xa, yb + EDGE * R - 5, xb - 1, yb + EDGE * R - 1], fill=SAN_D)
    a_ = np.zeros((X(BAND + 10 + EDGE), xb - xa, 4), np.uint8)
    a_[:, :2] = (255, 220, 150, 80); a_[:, 2:, 3] = np.linspace(0, 58, xb - xa - 2).astype(np.uint8)
    a_[:, 2:, :3] = (52, 26, 40)
    a_[:14, 2:, 3] = np.maximum(a_[:14, 2:, 3], np.linspace(150, 0, 14).astype(np.uint8)[:, None])      # contact avec le mur
    put(Image.fromarray(a_, "RGBA"), x0, t - 10)
# rampe : le dallage suit la pente, colonne par colonne
pv = wide(paving, 700 + X(5760 - 2429)).crop((700 + X(5500 - 2429), 0, 700 + X(5760 - 2429), paving.height))     # suite exacte du parvis
for i in range(X(260)):
    t = Q["top"] - Q["rise"] * i / X(260)
    street.paste(pv.crop((i, 0, i + 1, pv.height)), (X(Q["x0"]) + i, Y(t - 10)))
    dr.rectangle([X(Q["x0"]) + i, Y(t + BAND), X(Q["x0"]) + i, Y(t + BAND + EDGE)], fill=INK if i % X(40) < 2 else (176, 122, 74, 255))
    dr.rectangle([X(Q["x0"]) + i, Y(t + BAND), X(Q["x0"]) + i, Y(t + BAND) + 3], fill=SAN)
    dr.rectangle([X(Q["x0"]) + i, Y(t + BAND + EDGE) - 4, X(Q["x0"]) + i, Y(t + BAND + EDGE)], fill=SAN_D)

_pil = src("19_pilier"); PK = 72 * R / _pil.width                # 72 unités de large
_pil = dim(_pil.resize((72 * R, round(_pil.height * PK)), Image.LANCZOS), 0.9, 0.9)


def pillar(x, base, top, urn=True, k=1.0):
    """pilier d'angle : cache la coupe d'un mur. Le fût est raccourci ou répété sur ses joints ; top = haut du chapiteau"""
    h = _pil.height; cap0, shaft0, shaft1 = round(h * 0.181), round(h * 0.437), round(h * 0.885)
    head = _pil.crop((0, 0 if urn else cap0, _pil.width, shaft0)); foot_ = _pil.crop((0, shaft1, _pil.width, h))
    lum = np.asarray(_pil.convert("L")).astype(np.float32).mean(1)
    need = X(base - top) - (shaft0 - cap0) - foot_.height
    shaft = _pil.crop((0, shaft0, _pil.width, shaft1))
    o = Image.new("RGBA", (_pil.width, head.height + max(0, need) + foot_.height))
    if need > 0:
        body = quilt(shaft, need + 24, 40, (False, True), 0.0, 0.35) if need + 24 > shaft.height else shaft
        body = body.crop((0, body.height - need, body.width, body.height))
        prof = (np.median(np.asarray(shaft.getchannel("A")).astype(np.float32), axis=0)).astype(np.uint8)      # silhouette droite du fût
        body.putalpha(Image.fromarray(np.repeat(prof[None], body.height, 0))); o.paste(body, (0, head.height))
    o.paste(head, (0, 0)); o.paste(foot_, (0, head.height + need))
    put(dim(o, k), x - 36, base - o.height / R)


# ---------------------------------------------------------------- allée verticale
# passage en biais, vu sous le même angle que les rues (projection oblique, sans fuite) : trois volées et deux paliers.
# Une contremarche est verticale (elle ne se décale pas), un dessus de marche ou un palier part vers le fond : il se décale.
floor(2590, 4200, -294, 700)
floor(4720, 5500, -294, 700 + X(4720 - 2429))                  # même dallage d'un bout à l'autre
FL, LA, NM = 64, 62, 5                                          # hauteur à l'écran d'une volée, d'un palier ; marches par volée
yb, ya = Y(126), Y(C["top"] + BAND); NR = yb - ya
rows = []                                                       # de bas en haut : (nature, avancement 0..1 dans la pièce, n°)
for k in range(3):
    for m in range(NM):
        n0 = round(X(FL) * m / NM); n1 = round(X(FL) * (m + 1) / NM); nr = round((n1 - n0) * 0.46)
        rows += [("r", q / nr, k * NM + m) for q in range(nr)] + [("t", q / (n1 - n0 - nr), k * NM + m) for q in range(n1 - n0 - nr)]
    if k < 2: rows += [("p", q / X(LA), k) for q in range(X(LA))]
assert len(rows) == NR, (len(rows), NR)
deep = np.cumsum([q[0] != "r" for q in rows]).astype(np.float64); SK = X(ALT - ALB) / deep[-1]      # décalage par pixel de profondeur
EL = X(ALB) + deep * SK                                         # bord gauche du passage, ligne par ligne
AWP = X(ALW)
al_ = src("12_allee", False); q_ = al_.width / 675.0            # dalles des paliers : la planche de l'allée (paysage plan : on peut le biaiser)
lands = [al_.crop((round(210 * q_), round(a * q_), round(466 * q_), round(b * q_))) for a, b in ((200, 404), (490, 692))]
lands = [np.asarray(dim(q.resize((AWP, round(q.height * AWP / q.width)), Image.LANCZOS), 0.74, 0.86).convert("RGB")).astype(np.float32) for q in lands]
pal_ = np.asarray(wide(pale, AWP + 400).convert("RGB")).astype(np.float32)
A_ = np.asarray(street).copy(); rng = np.random.default_rng(8)
jo = [int(v) for v in rng.integers(10, 90, 3 * NM)]
for n_r, (kd, f_, idx) in enumerate(rows):
    y = yb - 1 - n_r; x0 = int(round(EL[n_r]))
    if kd == "p":
        L_ = lands[idx % 2]; ln = L_[L_.shape[0] - 1 - int(f_ * (X(LA) - 1)) - 8].copy()
        ln *= 0.8 + 0.2 * min(1.0, f_ * 6)                      # bord avant du palier
        ln *= 1.0 - 0.22 * max(0.0, (f_ - 0.82) / 0.18)         # ombre au pied de la volée suivante
    else:
        b_ = (idx * 37) % (pal_.shape[0] - 30) + int((1 - f_) * 12); o_ = (idx * 83) % 380; ln = pal_[b_, o_:o_ + AWP].copy()
        if kd == "r": ln = ln * 0.56 + np.array([6, 0, 10])
        else: ln = ln * (1.24 - 0.2 * f_)
        if kd == "t" and f_ < 0.17: ln = ln * 0.5 + np.array(SAN[:3]) * 0.5 + 14          # nez de marche éclairé
        if kd == "r" and f_ > 0.8: ln = ln * 0.72
        for xx in range(jo[idx], AWP, 104): ln[xx:xx + 2] = ln[xx:xx + 2] * 0.5
    sh = np.ones(AWP); sh[:70] = np.linspace(0.62, 1.0, 70); ln *= sh[:, None]            # ombre portée du mur de gauche
    A_[y, x0:x0 + AWP, :3] = np.clip(ln, 0, 255); A_[y, x0:x0 + AWP, 3] = 255
# mur de gauche : on voit son flanc, dont les assises fuient dans la même direction que le passage, puis son couronnement
HW, TH = X(78), X(24)
side = wall.crop((0, 0, 1500, min(wall.height, HW + 60))); nc = X(ALT) - X(ALB)
side = np.asarray(dim(side.crop((0, 0, round(nc * 1.9), HW + 60)).resize((nc, HW + 60), Image.LANCZOS), 0.66, 0.92).convert("RGB")).astype(np.float32)
line = lambda c: yb - c * NR / nc                               # base moyenne du mur (droite)
base_y = np.zeros(nc)
for n_r in range(NR): base_y[min(nc - 1, max(0, int(EL[n_r]) - X(ALB)))] = yb - 1 - n_r
for c in range(1, nc):
    if base_y[c] == 0: base_y[c] = base_y[c - 1]
base_y[0] = yb
for c in range(nc):
    t0 = int(line(c)) - HW; b0 = int(base_y[c]); hh_ = min(b0 - t0, side.shape[0]); x = X(ALB) + c
    sg = side[:hh_, c].copy(); sg[-10:] *= np.linspace(1.0, 0.5, 10)[:, None]; A_[t0:t0 + hh_, x, :3] = sg; A_[t0:t0 + hh_, x, 3] = 255
for y in range(ya - HW, yb - HW):
    xr = X(ALB) + int(round((yb - HW - y) * nc / NR)); d_ = yb - HW - y
    ln = np.zeros((TH, 3)); ln[:] = (150, 104, 66); ln[:4] = SAN_D[:3]; ln[-5:] = SAN[:3]
    if d_ % 58 < 2: ln[:] = INK[:3]
    elif d_ % 58 < 5: ln[4:-5] = (186, 134, 84)
    A_[y, xr - TH:xr, :3] = ln; A_[y, xr - TH:xr, 3] = 255; A_[y, xr - TH, :3] = INK[:3]
street.paste(Image.fromarray(A_, "RGBA")); dr = ImageDraw.Draw(street)
# à droite : jardins en terrasses, un gradin par volée (face du muret, puis dessus dallé qui part dans le même biais)
GX = X(2872); HF = X(44); tops = []
grass = np.asarray(dim(tile(lands and Image.fromarray(lands[0].astype(np.uint8)), 900), 0.72, 0.9)).astype(np.float32)
fw = dim(wide(wall.convert("RGB"), 900), 0.8, 0.95).convert("RGBA")
for k in (2, 1, 0):
    yk = yb - X((FL + LA) * k); xk_ = int(EL[min(NR - 1, X((FL + LA) * k))]) + AWP
    yn = max(ya + X(EDGE), yb - X((FL + LA) * (k + 1)))
    A_ = np.asarray(street).copy()
    for y in range(yn, yk - HF):
        d_ = yk - HF - y; xl = xk_ + int(d_ * SK)
        if xl >= GX: break
        g_ = grass[(d_ * 1) % grass.shape[0]][[(q + 90 * k) % 900 for q in range(GX - xl)], :3]
        ln = g_ * (0.8 + 0.2 * min(1, d_ / 30)); m_ = min(len(ln), 12); ln[:m_] = np.array(SAN[:3]) * 0.9; ln[:min(len(ln), 2)] = INK[:3]
        if m_ > 9: ln[9:m_] = SAN_D[:3]
        A_[y, xl:GX, :3] = np.clip(ln, 0, 255); A_[y, xl:GX, 3] = 255
    street.paste(Image.fromarray(A_, "RGBA")); dr = ImageDraw.Draw(street)
    if xk_ < GX:
        street.paste(fw.crop((60 * k, 0, 60 * k + GX - xk_, HF)), (xk_, yk - HF))
        dr.rectangle([xk_, yk - HF, GX, yk - HF + 7], fill=SAN); dr.rectangle([xk_, yk - HF + 8, GX, yk - HF + 10], fill=SAN_D)
        dr.rectangle([xk_, yk - HF, xk_ + 1, yk - 1], fill=INK); dr.rectangle([xk_ + 2, yk - HF + 8, xk_ + 6, yk - 1], fill=(188, 132, 80, 255))
    tops.append((k, xk_ / R, yk / R + TOPY))
gr = np.zeros((16, X(ALW), 4), np.uint8); gr[..., :3] = (30, 14, 28); gr[..., 3] = np.linspace(130, 0, 16).astype(np.uint8)[:, None]
street.alpha_composite(Image.fromarray(gr, "RGBA"), (X(ALB), yb))

# ---------------------------------------------------------------- passerelle
px0, px1 = P["x0"], P["x1"]
AH = 104                                                        # hauteur des arches : jusque sous le bas de l'écran
arch = Image.new("RGBA", (X(520), X(AH)))
arch.alpha_composite(dim(vtile(wide(blocks, X(520)), X(AH)), 0.7))
ad = ImageDraw.Draw(arch)
for i in range(8):                                              # arches ajourées sous le tablier
    x = X(i * 65 + 9)
    ad.rectangle([x, X(28), x + X(47), X(AH)], fill=(0, 0, 0, 0)); ad.pieslice([x, X(6), x + X(47), X(52)], 180, 360, fill=(0, 0, 0, 0))
put(arch, px0, P["top"] + P["h"] + EDGE)
bal = tile(low.crop((0, 0, low.width, X(20))), X(520))
put(bal, px0, P["top"] - 24)
# le tablier est le dallage de la rue, prolongé : mêmes joints, même teinte, aucune coupe
deck = wide(paving, 700 + X(4720 - 2429)).crop((700 + X(4200 - 2429), X(26), 700 + X(4720 - 2429), X(26 + P["h"] + 8)))
put(deck, px0, P["top"] - 6)
edge(px0, px1, P["top"] + P["h"])
for x, sg in ((px0, -1), (px1, 1)):
    # rive du quai de part et d'autre du tablier : bordure de pierre qui tourne le coin, puis pile d'angle jusqu'en bas
    for a_, b_ in ((-304, P["top"] - 24), (P["top"] + P["h"] + EDGE, -294 + BAND + EDGE)):
        xa = X(x) - (12 if sg < 0 else 0)
        dr.rectangle([xa, Y(a_), xa + 11, Y(b_) - 1], fill=(176, 122, 74, 255)); dr.rectangle([xa, Y(a_), xa + 2, Y(b_) - 1], fill=SAN); dr.rectangle([xa + 8, Y(a_), xa + 11, Y(b_) - 1], fill=SAN_D)

# ---------------------------------------------------------------- fosse
pit = src("09_fosse", False); pit = fit(pit, 680)
hh = X(F["top"] + 6 - (F["top"] - 246) + 0)
need = 252 * R
put(dim(pit.crop((0, pit.height - need, pit.width, pit.height)), 0.9), F["x0"], F["top"] + 6 - 252)
put(sand, F["x0"], F["top"] - 2)
edge(F["x0"], W, F["top"] + BAND)
rng = np.random.default_rng(3); dw = X(70); drift = np.asarray(sand.crop((0, 0, dw, X(BAND + 2)))).copy()[:, ::-1]
n_ = rng.random((drift.shape[0] // 3 + 1, dw // 3 + 1)).repeat(3, 0).repeat(3, 1)[:drift.shape[0], :dw]
wave_ = 0.16 * np.sin(np.arange(drift.shape[0]) / 17.0)[:, None] + 0.1 * np.sin(np.arange(drift.shape[0]) / 6.1)[:, None]
drift[..., 3] = 255 * (np.linspace(-0.15, 1.1, dw)[None, :] + wave_ > 0.25 + 0.75 * n_)
for i in range(dw):                                              # il suit la pente
    t = Q["top"] - Q["rise"] * (X(260) - dw + i) / X(260); street.alpha_composite(Image.fromarray(drift[:, i:i + 1]), (X(F["x0"]) - dw + i, Y(t - 2)))

# ---------------------------------------------------------------- façades et objets
G1 = 8
def bat(name, x, w, base, kk=0.94):
    im = dim(fit(src(name), w), kk, 0.94); foot(im, x, base + G1); return im.height / R
for name, x, w, t in (("07_serre", 14, 470, 246), ("01_marche", 520, 480, 246), ("03_forge", 1036, 440, 246),
                      ("04_cascade", 1935, 420, 126),
                      ("06_caserne", 2736, 460, -294), ("02_thermes", 3232, 430, -294), ("05_temple", 3700, 460, -294),
                      ("08_arene", 4860, 500, -294)):
    print(name, round(bat(name, x, w, t)))
for x, t in ((1500, 246), (1900, 126), (4200 - 7, -294), (4720 + 7, -294), (5500, -294), (5760, -204)): seuil(x, t)
col, bra, sta, cyp, bro, ban = objects("16_objets")
FIRES = []
# brasero : la flamme peinte est détachée de sa vasque, c'est elle qui s'anime en jeu (une seule flamme)
ba = np.asarray(bra).astype(np.int32); bh_, bw_ = ba.shape[:2]; yy_, xx_ = np.mgrid[0:bh_, 0:bw_]
hot = (ba[..., 0] > 205) & (ba[..., 0] - ba[..., 2] > 95) & (yy_ < bh_ * 0.372) & (abs(xx_ - bw_ * 0.5) < bw_ * 0.36)
hot |= yy_ < bh_ * 0.31
RIM = 0.365
fa = ba.copy(); fa[~hot] = 0; bb = ba.copy(); bb[hot] = 0
coals = hot & (yy_ > bh_ * 0.335); bb[coals] = (92, 34, 20, 255); bb[coals & ((xx_ // 9 + yy_ // 7) % 3 == 0)] = (214, 92, 30, 255)
flame = Image.fromarray(fa.astype(np.uint8), "RGBA"); bra = Image.fromarray(bb.astype(np.uint8), "RGBA")
def obj(o, x, h, t, flip=False):
    im = dim(fit(o, h=h), 0.92, 0.92)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    foot(im, x - im.width / R / 2, t + 12)
def brazier(x, t):
    obj(bra, x, 84, t); FIRES.append([x, round(t + 12 - 84 * (1 - RIM), 1), 1])      # 3e valeur : flamme en image
obj(col, 502, 128, 246); obj(cyp, 1018, 150, 246); pillar(1500, 256, -14)
pillar(1902, 136, -14)
pillar(2622, -284, -404, True, 0.94); brazier(2690, -294)
obj(col, 3214, 130, -294); obj(cyp, 3682, 150, -294); 
for x in (4186, 4734): pillar(x, -284, -404, True, 0.94)          # piles d'entrée de la passerelle, posées sur le quai
for x in (4186, 4734): pillar(x, 60, -294 + BAND, False, 0.86)   # et leur pied, dans le vide
obj(sta, 4812, 140, -294); obj(sta, 5404, 140, -294, True); brazier(5452, -294); pillar(5512, -284, -540, True, 0.92); pillar(5748, -194, -540, True, 0.8)

for k, x, y in tops:                                           # massifs des terrasses, du fond vers l'avant
    if k == 1: obj(cyp, x + 78, 104, y - 44 - 36); obj(ban, x + 118, 96, y - 44 - 20)
    if k == 0: obj(cyp, x + 142, 122, y - 44 - 46); obj(sta, x + 84, 100, y - 44 - 26)
pillar(2872, 360, -204, False, 0.9)                              # la terrasse s'arrête derrière une seule grande pile
pillar(ALT - 14, -180, -262, False, 0.96)                        # le mur du passage finit sur une pile, et commence par une autre
pillar(ALB - 14, 138, 20, True, 0.98); brazier(2744, 128)

# ---------------------------------------------------------------- eau et feu vivants (scripts/living.gd)
LIVING, PATCH = [], []


def flow(layer, im, rect, name, rule, ox=0.0, oy=0.0, mode="fall", pad=0):
    """découpe une chute d'eau de l'image d'un calque : couleurs de l'eau partout (la roche est remplacée par l'eau voisine),
    transparence = où il y a de l'eau. Le jeu la fait couler par-dessus le décor peint."""
    from scipy import ndimage as nd
    x0, y0, x1, y1 = [round(v) for v in rect]; x0 = max(0, x0); x1 = min(im.width, x1)
    a = np.asarray(im.crop((x0, y0, x1, y1)).convert("RGBA")).astype(np.float32)
    m = rule(a[..., 0], a[..., 1], a[..., 2]) & (a[..., 3] > 200)
    if mode == "fall":                                          # filets verticaux : on referme surtout dans le sens de la chute
        mp = np.pad(m, 12); mp = nd.binary_closing(mp, np.ones((9, 3)), iterations=2); mp = nd.binary_closing(mp, np.ones((3, 5)))
        m = nd.binary_fill_holes(mp)[12:-12, 12:-12] & (a[..., 3] > 200)
        m = nd.binary_opening(m, np.ones((3, 3)))
    else: m = nd.binary_fill_holes(nd.binary_closing(m, iterations=2)) & (nd.binary_opening(m, iterations=2) | nd.binary_fill_holes(m))
    if mode == "fall":
        lb, n_ = nd.label(m); sz = nd.sum(m, lb, range(1, n_ + 1)); m = np.isin(lb, 1 + np.where(sz > max(sz) * 0.12)[0])
    core = nd.binary_erosion(m) if m.sum() > 200 else m
    if mode == "fall":                                          # couleur prise dans l'eau franche : ni pierre, ni feuille, ni creux noir
        lu = a[..., :3].sum(2); core &= (a[..., 2] > a[..., 0] + 4) & (a[..., 2] > a[..., 1] - 26) & (lu > np.median(lu[m]) * 0.62)
    _, ind = nd.distance_transform_edt(~core, return_indices=True); rgb = a[..., :3][ind[0], ind[1]]
    al = np.clip(nd.gaussian_filter(m.astype(np.float32), 0.8) * 2 - 0.9, 0, 1)
    PATCH.append((Image.fromarray(np.dstack([rgb, 10 + 245 * al]).astype(np.uint8), "RGBA"), name))
    LIVING.append({"layer": layer, "img": name, "x": x0 / R + ox, "y": y0 / R + oy, "mode": mode})
    print("eau", name, m.mean().round(2), m.shape)


water = lambda r_, g_, b_: (b_ > r_ + 6) & (g_ > r_ - 4) & (r_ + g_ + b_ > 235)
def on_bat(name, x, w, base, rect):
    """rectangle de l'image source -> pixels de la rue"""
    im = Image.open(os.path.join(SRC, name + ".webp")).convert("RGBA"); bx = im.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox()
    k_ = w * R / (bx[2] - bx[0]); top = Y(base + G1) - round((bx[3] - bx[1]) * k_)
    return (X(x) + (rect[0] - bx[0]) * k_, top + (rect[1] - bx[1]) * k_, X(x) + (rect[2] - bx[0]) * k_, top + (rect[3] - bx[1]) * k_)
q_ = 1100 / 1708 * 1800 / 1100 * 2720 / 1100
for i, (a_, b_, c_, d_) in enumerate(((219, 104, 240, 210), (397, 98, 421, 187), (622, 98, 648, 203), (806, 104, 826, 210), (453, 204, 492, 266), (558, 204, 590, 266), (494, 268, 549, 345), (484, 352, 560, 460))):
    flow("street", street, on_bat("04_cascade", 1935, 420, 126, [v * q_ for v in (a_, b_, c_, d_)]), "eau_rue_%d" % i, water, 0, TOPY)
for i, x_ in enumerate((750, 1905)):
    flow("street", street, on_bat("02_thermes", 3232, 430, -294, (x_, 1060, x_ + 66, 1180)), "eau_lion_%d" % i, water, 0, TOPY)
fl_ = flame.crop(flame.getchannel("A").getbbox()); fk = 84 * R / bh_
fl_ = dim(fl_.resize((round(fl_.width * fk), round(fl_.height * fk)), Image.LANCZOS), 1.0, 1.0)
fp = Image.new("RGBA", (fl_.width + 24, fl_.height + 14)); fp.alpha_composite(fl_, (12, 14)); PATCH.append((fp, "flamme"))
fx0 = (flame.getchannel("A").getbbox()[0] - bw_ / 2) * fk / R - 6; fy1 = flame.getchannel("A").getbbox()[3] * fk / R
for x_, y_, _ in FIRES:
    LIVING.append({"layer": "street", "img": "flamme", "x": x_ + fx0, "y": y_ - 84 * RIM + fy1 - fp.height / R, "mode": "fire"})

# ---------------------------------------------------------------- écriture
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith((".png", ".import")): os.remove(os.path.join(OUT, f))
CH = 1288 * R
jobs = [(street.crop((i * CH, 0, (i + 1) * CH, H * R)), "street_%d" % i) for i in range(W * R // CH)]


def need_w(f): return round(((W - 640) * f + 640) * R) + 8
def extend(im, h, col_):
    """prolonge le bas du calque dans la brume (on le voit de haut depuis les étages)"""
    o = Image.new("RGBA", (im.width, im.height + h), col_)
    o.paste((0, 0, 0, 0), (0, 0, im.width, im.height)); o.alpha_composite(im)
    a = np.asarray(o).astype(np.float32).copy(); m = 60; y = im.height
    r = np.linspace(0, 1, m)[:, None, None]; c = np.array(col_, np.float32)
    a[y - m:y] = a[y - m:y] * (1 - r) + c * r
    return Image.fromarray(a.astype(np.uint8), "RGBA")


sky = src("13_ciel", False); sky = sky.resize((round(sky.width * 880 / sky.height), 880), Image.LANCZOS)
sky = dim(sky, 0.8, 0.9)
hor = src("14_horizon"); hor = hor.resize((round(hor.width * 0.62), round(hor.height * 0.62)), Image.LANCZOS)
hor = extend(dim(hor, 0.72, 0.8), 360, (16, 38, 48, 255))
mid = src("15_mid"); mid = mid.resize((round(mid.width * 0.58), round(mid.height * 0.58)), Image.LANCZOS)
mid = extend(dim(mid, 0.58, 0.8), 640, (30, 22, 38, 255))
hor_t, m = tile(hor, need_w(0.15)), tile(mid, need_w(0.4))
jobs += [(tile(sky, need_w(0.05)), "sky_0"), (hor_t, "city_0")]
def tiled(im, full, rects, layer, pre, rule):
    """les mêmes chutes dans chaque reprise (en miroir une fois sur deux) du calque"""
    for k_ in range(full.width // im.width + 1):
        for i, (a_, b_, c_, d_) in enumerate(rects):
            xa, xb = (a_, c_) if k_ % 2 == 0 else (im.width - c_, im.width - a_)
            if k_ * im.width + xb < full.width: flow(layer, full, (k_ * im.width + xa, b_, k_ * im.width + xb, d_), "%s_%d_%d" % (pre, k_, i), rule)
tiled(mid, m, ((952, 156, 994, 244), (905, 230, 949, 322), (876, 354, 914, 440), (424, 382, 496, 440), (1250, 384, 1322, 440)), "mid", "eau_mid",
      lambda r_, g_, b_: (b_ > r_ + 7) & (b_ > g_ - 8) & (r_ + g_ + b_ > 120))
tiled(hor, hor_t, ((1022, 284, 1058, 364), (980, 358, 1014, 440)), "city", "eau_loin", lambda r_, g_, b_: (b_ > r_ + 6) & (b_ > g_ - 24) & (r_ + g_ + b_ > 285))
flow("city", hor_t, (0, 42, hor_t.width, 236), "mer", lambda r_, g_, b_: (g_ > r_ * 1.75 + 14) & (b_ > g_ - 36) & (b_ > 44) & (b_ > r_ * 1.4 + 12) | ((r_ + g_ + b_ > 480) & (g_ > r_ - 6)), mode="sea")
jobs += [(q, n_) for q, n_ in PATCH]
jobs += [(m.crop((x, 0, min(x + 4096, m.width), m.height)), "mid_%d" % i) for i, x in enumerate(range(0, m.width, 4096))]
with ThreadPoolExecutor(3) as ex:
    list(ex.map(lambda j: j[0].save(os.path.join(OUT, j[1] + ".png")), jobs))

names = [("70_rue_basse", 0, 1500), ("71_escalier", 1500, 400), ("72_terrasse", 1900, 580), ("73_allee", 2480, 220),
         ("74_rue_haute", 2700, 1500), ("75_passerelle", 4200, 520), ("76_parvis", 4720, 1040), ("77_int_fosse", 5760, 680)]
level = {"level_w": W, "floor_y": 236, "res": R, "street_y": TOPY,
         "chunks": {"sky": 1, "city": 1, "mid": sum(j[1].startswith("mid") for j in jobs), "street": W * R // CH, "ground": 0},
         "zones": [{"name": a, "x": b, "w": c} for a, b, c in names],
         "layers": [["sky", 0.05, -40], ["city", 0.15, 14], ["mid", 0.4, 40]]}
world = {"music": "map1", "no_rats": True, "weather": "dust", "void_text": "DANS LE VIDE !", "regions": [A, S, B, C, P, D, Q, F, V],
         "interiors": [[5760, W]],
         "waves": [{"trigger": 320, "list": ["spear", "thief", "spear"]},
                   {"trigger": 1040, "list": ["spear", "net", "grunt_r"]},
                   {"trigger": 1640, "list": ["spear", "spear", "net"]},
                   {"trigger": 2200, "list": ["shield", "net", "spear"]},
                   {"trigger": 2540, "ty": -40, "list": ["spear", "net", "spear", "net"]},
                   {"trigger": 3350, "list": ["shield", "spear", "net", "spear"]},
                   {"trigger": 4470, "list": ["spear", "net", "spear", "thief"]},
                   {"trigger": 5120, "list": ["shield", "net", "shield", "spear"]},
                   {"trigger": 6060, "list": ["shield", "spear", "net", "spear"]},
                   {"trigger": 6070, "list": ["varron"]}],
         "bars": [[700, 300], [5000, -240]],
         "props": [[640, 262, "jardins_amphora", ""], [672, 270, "jardins_amphora", "can"], [780, 334, "jardins_flowers", ""],
                   [1090, 262, "jardins_fruits", "chicken"], [1330, 334, "crate", ""], [1410, 260, "jardins_bust", ""],
                   [1960, 140, "jardins_flowers", ""], [2300, 150, "jardins_bust", "chicken"], [2440, 214, "jardins_amphora", ""],
                   [2860, -276, "jardins_fruits", ""], [3000, -270, "jardins_amphora", "can"], [3370, -206, "jardins_amphora", ""],
                   [3404, -200, "jardins_amphora", "can"], [3900, -210, "jardins_fruits", "chicken"], [4080, -278, "jardins_flowers", ""],
                   [5300, -270, "jardins_amphora", "reel"], [5380, -204, "jardins_amphora", "can"],
                   [5830, -188, "jardins_amphora", ""], [6340, -180, "crate", "chicken"]],
         "wrecks": [[900, 298, "jardins_chariot", False, 0.0, -2.0], [1240, 290, "jardins_cart", False, 0.0, 0.0],
                    [2160, 178, "jardins_column", False, 0.0, 0.0], [3180, -240, "jardins_cage", False, 0.0, 0.0],
                    [3680, -244, "jardins_column", True, 0.0, 0.0], [5020, -240, "jardins_chariot", True, 0.0, 2.0]],
         "cells": [[400, 256, 3, 2], [3480, -284, 3, 3], [4860, -284, 3, 2]],      # charrettes-cachots : x, sol, porte, prisonniers
         "rat_nests": [],
         "zone_names": {"70_rue_basse": "LA RUE DES SERRES", "71_escalier": "LE GRAND ESCALIER", "72_terrasse": "LA TERRASSE",
                        "73_allee": "L'ALLÉE DES VERRIERS", "74_rue_haute": "LES JARDINS HAUTS", "75_passerelle": "LA PASSERELLE",
                        "76_parvis": "LE PARVIS DE L'ARÈNE", "77_int_fosse": "LA FOSSE"}}
json.dump(level, open(os.path.join(OUT, "level.json"), "w"), indent=1)
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), indent=1, ensure_ascii=False)
json.dump({"fires": FIRES, "living": LIVING}, open(os.path.join(OUT, "ambient.json"), "w"))
street.resize((W // 2, H // 2)).save(os.environ.get("APERCU", os.path.join(OUT, "..", "..", "..", "apercu_jardins.png"))) if os.environ.get("APERCU") else None
print("ok", W, H)
