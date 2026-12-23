"""Le Quartier Doré : assemble les images Higgsfield de docs/higgsfield/decor_dore/ en un décor continu.
Avenue du casino -> escalier de la cave -> speakeasy -> salle de jeux -> cuisines -> monte-charge (il monte pendant
le combat) -> toits (verrières qui cèdent) -> rampe -> salle des coffres.
Écrit assets/levels/dore/. Unités de jeu ; images en 2 px par unité."""
import json, os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "docs", "higgsfield", "decor_dore")
OUT = os.path.join(ROOT, "assets", "levels", "dore")
R = 2
BAND, EDGE = 104, 12
TR = -334                               # sol des toits
W, TOPY, H = 8960, TR - 256, 1080       # la carte couvre y = -590 .. 490
A = dict(x0=0, x1=1980, top=246, h=BAND)
S = dict(x0=1980, x1=2280, top=246, h=BAND, rise=-120)
B = dict(x0=2280, x1=4860, top=366, h=BAND)
L = dict(x0=4860, x1=5500, top=366, h=BAND, lift=TR)            # monte-charge : "top" monte jusqu'à "lift"
D = dict(x0=5500, x1=6900, top=TR, h=BAND)
T = dict(x0=6900, x1=7540, top=TR, h=BAND, lift=366, pit=[7189, 7251])      # ascenseurs jumeaux : ils descendent, le vide entre les deux
E = dict(x0=7540, x1=8280, top=366, h=BAND)                                    # antichambre des coffres
F = dict(x0=8280, x1=W, top=366, h=BAND)


def src(n, crop=True):
    im = Image.open(os.path.join(SRC, n + ".webp")).convert("RGBA")
    if crop:
        im = im.crop(im.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox())
    return im


def fit(im, w=None, h=None):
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


def objects(n, gap=25):
    im = src(n); cols = np.asarray(im.getchannel("A")).max(0) > 60
    xs = np.where(cols)[0]; cut = np.where(np.diff(xs) > gap)[0]
    out = []
    for a, b in zip([xs[0]] + [xs[i + 1] for i in cut], [xs[i] for i in cut] + [xs[-1]]):
        if b - a > 60:
            o = im.crop((a, 0, b + 1, im.height)); out.append(o.crop(o.getchannel("A").getbbox()))
    return out


street = Image.new("RGBA", (W * R, H * R))
def X(x): return round(x * R)
def Y(y): return round((y - TOPY) * R)
def put(im, x, y): street.alpha_composite(im, (X(x), max(0, Y(y))), (0, max(0, -Y(y))))
def foot(im, x, y): put(im, x, y - im.height / R)
dr = ImageDraw.Draw(street)

# ---------------------------------------------------------------- matières
wall = fit(src("05_mur", False), h=250)                          # mur de marbre, 250 unités de haut
FR = round(wall.height * 0.21)                                   # frise dorée
panel = wall.crop((0, FR, wall.width, wall.height))


def ground(n, w, k, sat=1.0, y0=0.0, y1=1.0, tint=None):
    im = src(n, False); im = im.crop((0, round(im.height * y0), im.width, round(im.height * y1)))
    im = dim(im.resize((round(w * R), (BAND + 10) * R), Image.LANCZOS), k, sat)
    return im


paves = ground("15_paves", 520, 1.25, 0.9, 0.12, 1)
marbre = ground("16_marbre", 420, 0.62, 0.8, 0.1, 1)


def redresse(n):
    """carrelage en perspective -> colonnes verticales : la fuite des lignes dessinait un « V » à chaque raccord"""
    im = np.asarray(src(n, False).convert("RGB")).astype(np.float32); g = im.mean(2); h, w = g.shape
    ys, per = [], []
    for y in range(int(h * 0.12), h - 12, 24):                    # période horizontale du damier, ligne par ligne
        r = g[y] - g[y].mean(); f = np.abs(np.fft.rfft(r * np.hanning(w), 8 * w)); lo = int(8 * w / 420); hi = int(8 * w / 90)
        ys.append(y); per.append(8 * w / (lo + f[lo:hi].argmax()))
    ys, per = np.array(ys), np.array(per); ok = np.ones(len(ys), bool)
    for _ in range(4):
        c = np.polyfit(ys[ok], per[ok], 1); e = np.abs(np.polyval(c, ys) - per); ok = e < max(4, 2 * np.median(e))
    print(n, "période", round(np.polyval(c, 0.12 * h)), "->", round(np.polyval(c, h)), "lignes sûres", ok.sum(), "/", len(ok))
    P0 = np.polyval(c, h * 0.1); y0 = int(h * 0.1); W2 = int(4 * P0); W2 -= W2 % 2; o = np.zeros((h - y0, W2, 3), np.float32)
    for y in range(y0, h):
        k = np.polyval(c, y) / P0; x = np.clip(w / 2 + (np.arange(W2) - W2 / 2) * k, 0, w - 1.001); i = x.astype(int); t = (x - i)[:, None]
        o[y - y0] = im[y, i] * (1 - t) + im[y, i + 1] * t
    return Image.fromarray(o.astype(np.uint8)).convert("RGBA")


carrel = redresse("17_carrelage")
carrel = np.asarray(carrel.convert("RGB").resize((4 * 54, (BAND + 10) * R), Image.LANCZOS))
carrel = np.median(carrel.reshape(carrel.shape[0], 4, 54, 3), axis=1).astype(np.uint8)      # une période, sans les fêlures
carrel = dim(Image.fromarray(np.tile(carrel, (1, 80, 1))).convert("RGBA"), 0.66, 0.8)
toit = ground("18_toit_sol", 460, 1.25, 0.9, 0.05, 1)
TRIM = {"rue": ((92, 84, 92), (142, 130, 128), (44, 36, 50)), "or": ((140, 96, 44), (226, 178, 92), (70, 44, 34)),
        "toit": ((60, 66, 72), (112, 116, 112), (30, 30, 42))}


def edge(x0, x1, y, k, step=48):
    c, hi, lo = TRIM[k]
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y + EDGE) - 1], fill=c + (255,))
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y) + 3], fill=hi + (255,))
    dr.rectangle([X(x0), Y(y + EDGE) - 5, X(x1) - 1, Y(y + EDGE) - 1], fill=lo + (255,))
    for x in range(int(x0), int(x1), step):
        dr.rectangle([X(x), Y(y), X(x) + 1, Y(y + EDGE) - 1], fill=lo + (255,))


def floor(tex, x0, x1, top, k, rise=0.0, shade=26):
    """sol d'une zone ; avec une pente, colonne par colonne. Ombre de contact au pied du mur."""
    w = X(x1) - X(x0); t = tile(tex, w)
    a = np.zeros((t.height, w, 4), np.uint8); a[:, :, :3] = (10, 6, 18)
    a[:shade * R, :, 3] = np.linspace(150, 0, shade * R).astype(np.uint8)[:, None]
    t.alpha_composite(Image.fromarray(a, "RGBA"))
    if not rise:
        put(t, x0, top - 10); edge(x0, x1, top + BAND, k); return
    c, hi, lo = TRIM[k]
    for i in range(w):
        y = top - rise * i / w
        street.paste(t.crop((i, 0, i + 1, t.height)), (X(x0) + i, Y(y - 10)))
        for q0, q1, q in ((0, EDGE, c), (0, 2, hi), (EDGE - 2.5, EDGE, lo)):
            dr.rectangle([X(x0) + i, Y(y + BAND + q0), X(x0) + i, Y(y + BAND + q1) - 1], fill=q + (255,))


def seuil(x, top, k="or", w=11):
    """barre de seuil en travers du sol : elle annonce le changement de matière (laiton, rivets, ombre de chaque côté)"""
    c, hi, lo = TRIM[k]; y0, y1 = Y(top + 10), Y(top + BAND + EDGE); xa, xb = X(x - w / 2), X(x + w / 2)
    sh = Image.new("RGBA", (xb - xa + 28, y1 - y0)); a = np.zeros((sh.height, sh.width, 4), np.uint8); a[..., :3] = (8, 5, 14)
    r = np.linspace(0, 130, 14).astype(np.uint8); a[:, :14, 3] = r; a[:, -14:, 3] = r[::-1]
    street.alpha_composite(Image.fromarray(a, "RGBA"), (xa - 14, y0))
    dr.rectangle([xa, y0, xb - 1, y1 - 1], fill=c + (255,)); dr.rectangle([xa, y0, xa + 2, y1 - 1], fill=hi + (255,))
    dr.rectangle([xb - 4, y0, xb - 1, y1 - 1], fill=lo + (255,)); dr.rectangle([xa, y1 - 5, xb - 1, y1 - 1], fill=lo + (255,))
    m = (xa + xb) // 2
    for y in range(y0 + 14, y1 - 12, 26):
        dr.ellipse([m - 4, y - 4, m + 3, y + 3], fill=lo + (255,)); dr.ellipse([m - 3, y - 4, m + 1, y], fill=hi + (255,))


lamp, pil, palm, rope, ange, ban = objects("22_objets", 8)
FIRES = []


def obj(o, x, h, t, flip=False, k=0.95):
    im = dim(fit(o, h=h), k, 0.95)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    foot(im, x - im.width / R / 2, t + 12)


def pillar(x, base, top, w=60, k=0.9):
    """pilier de marbre qui cache la jonction de deux murs : le fût s'allonge, le chapiteau et le pied non"""
    p = dim(fit(pil, w), k, 0.95); h = X(base - top)
    c0, c1 = round(p.height * 0.36), round(p.height * 0.80)
    if h <= p.height:
        p = p.resize((p.width, h), Image.LANCZOS); foot(p, x - w / 2, base); return
    o = Image.new("RGBA", (p.width, h)); o.paste(p.crop((0, 0, p.width, c0)), (0, 0)); o.paste(p.crop((0, c1, p.width, p.height)), (0, h - (p.height - c1)))
    o.paste(p.crop((0, c0, p.width, c1)).resize((p.width, h - c0 - (p.height - c1)), Image.LANCZOS), (0, c0))
    put(o, x - w / 2, top)


def bat(n, x, w, base, k=0.95):
    im = dim(fit(src(n), w), k, 0.95); foot(im, x, base + 8); print(n, "haut", im.height // R)


def room(n, x, w, base, h=256, k=0.95, flip=False, ytop=0.0, ybot=1.0):
    """fond d'une salle : image entière, h unités de haut, coupée à w"""
    im = src(n, False); im = im.crop((0, round(im.height * ytop), im.width, round(im.height * ybot)))
    im = dim(fit(im, h=h), k, 0.95)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    put(im.crop((0, 0, min(im.width, X(w)), im.height)), x, base + 4 - h)
    return im.width / R


# ---------------------------------------------------------------- avenue
low = dim(panel.crop((0, 0, panel.width, X(96))), 0.7)
put(tile(low, X(1980)), 0, 246 + 4 - 96)
bat("02_jazz", 14, 500, 246); bat("04_boutiques", 530, 480, 246); bat("01_casino", 1030, 480, 246); bat("06_cave", 1530, 420, 246)
under = dim(panel, 0.4)
put(tile(under, X(1000)).crop((0, 0, X(1000), X(130))), 1300, 246 + BAND + 4)
# façade du casino au-dessus du sous-sol (visible en descendant), puis mur de l'escalier
up = dim(tile(wall, X(1000)), 0.72)
put(up, 1980, -10)
put(dim(tile(panel, X(320)), 0.62), 1980, 172)
floor(paves, 0, 1980, 246, "rue")

# ---------------------------------------------------------------- sous-sol
ws = room("07_speakeasy", 2280, 600, 366)
xj = 2280 + ws
wj = room("08_jeux", xj, 600, 366); room("08_jeux", xj + wj, 600, 366, flip=True)
xk = xj + 2 * wj
wk = room("09_cuisine", xk, 640, 366); room("09_cuisine", xk + wk, 4860 - xk - wk, 366, flip=True)
print("speakeasy", 2280, "jeux", round(xj), "cuisine", round(xk), "fin", round(xk + 2 * wk))
floor(marbre, 2280, xk, 366, "or")
# escalier : marches de marbre, 12 de 25 unités
n = 12; sw = (S["x1"] - S["x0"]) / n
pv = tile(marbre, X(320))
for i in range(n):
    x0 = S["x0"] + i * sw; t = S["top"] - S["rise"] * (i + 0.5) / n; xa, xb = X(x0), X(x0 + sw)
    street.paste(tile(under, X(320)).crop((xa - X(1980), 0, xb - X(1980), X(150))), (xa, Y(t + BAND)))
    put(pv.crop((xa - X(1980), 0, xb - X(1980), pv.height)), x0, t - 10)
    c, hi, lo = TRIM["or"]
    dr.rectangle([xa, Y(t + BAND), xb - 1, Y(t + BAND + EDGE) - 1], fill=c + (255,))
    dr.rectangle([xa, Y(t + BAND), xb - 1, Y(t + BAND) + 3], fill=hi + (255,))
    dr.rectangle([xa, Y(t + BAND + EDGE) - 5, xb - 1, Y(t + BAND + EDGE) - 1], fill=lo + (255,))
    a_ = np.zeros((X(BAND + 10 + EDGE), xb - xa, 4), np.uint8)
    a_[:, :, :3] = (24, 12, 30); a_[:, :, 3] = np.linspace(110, 0, xb - xa).astype(np.uint8)       # l'ombre de la marche du dessus
    a_[:20, :, 3] = np.maximum(a_[:20, :, 3], np.linspace(160, 0, 20).astype(np.uint8)[:, None])
    a_[:, -3:] = (240, 196, 110, 150)                                                               # nez de marche doré
    put(Image.fromarray(a_, "RGBA"), x0, t - 10)

# ---------------------------------------------------------------- gaine du monte-charge
g = src("10_gaine", False); g = dim(g.resize((X(640), round(g.height * X(640) / g.width)), Image.LANCZOS), 0.82, 0.95)
put(g.crop((0, 0, g.width, H * R)), 4860, TOPY)
floor(carrel, xk, 5010, 366, "or")                               # un seul tenant jusqu'à la plateforme : plus de coupure au pilier
put(tile(dim(wall, 0.4), X(60)).resize((X(60), X(390))), 5500, 100)           # la caméra dépasse un peu à droite en entrant

# ---------------------------------------------------------------- toits
put(tile(low, X(1400)), 5500, TR + 4 - 96 + 44)                  # parapet bas
bat("12_penthouse", 5790, 540, TR)
bat("03_banque", 6350, 540, TR)
eau, chem, edic, clim, proj, pann = objects("13_toits", 7)
obj(eau, 5600, 176, TR); obj(clim, 5715, 74, TR)
floor(toit, 5500, 6900, TR, "toit")
dock = street.crop((X(5500), Y(TR - 10), X(5630), Y(TR + BAND + EDGE)))      # palier d'arrivée : montré une fois en haut
obj(proj, 6330, 92, TR); obj(ban, 5782, 140, TR); obj(chem, 5540, 100, TR)

# ---------------------------------------------------------------- gaine des ascenseurs jumeaux, antichambre et salle des coffres
put(tile(under, X(420)).crop((0, 0, X(420), X(130))), 6480, TR + BAND + 6); floor(toit, 6480, 6900, TR, "toit")
g2 = dim(g.transpose(Image.FLIP_LEFT_RIGHT), 0.92)
put(g2.crop((0, 0, g2.width, H * R)), 6900, TOPY)
put(tile(dim(wall, 0.62), X(740)), 7540, 366 + 4 - 250)
put(tile(dim(wall, 0.3), X(740)), 7540, 366 + 4 - 500)
room("14_coffre", 8280, 680, F["top"], h=250, k=0.92, ytop=0.345)
v0 = dim(fit(src("14_coffre", False).crop((0, 0, 2720, 530)), 680), 0.92, 0.95)
foot(v0, 8280, F["top"] + 4 - 250)
floor(marbre, 6900, W, 366, "or")                                 # il court aussi au fond de la gaine : on l'aperçoit en arrivant

# ---------------------------------------------------------------- piliers et mobilier
for x, base, top in ((1980, 256, -20), (2280, 376, 100), (xj, 376, 112), (xk, 376, 112), (4852, 376, 112)):
    pillar(x, base, top)
pillar(5506, TR + 10, TOPY, 54); pillar(6900, TR + 10, TOPY, 56)
for x in (7540, 7786, 8034, 8280): pillar(x, 376, 112)
for x, t, k in ((1980, 246, "or"), (2280, 366, "or"), (xj, 366, "or"), (xk, 366, "or"), (4860, 366, "or"), (6897, TR, "or"), (7540, 366, "or"), (8280, 366, "or")):
    seuil(x, t, k)
for x in (522, 1022, 1516): obj(lamp, x, 168, 246)
obj(palm, 1500, 66, 246); obj(palm, 1050, 60, 246); obj(ange, 1950, 128, 246); obj(palm, xj + 44, 72, 366); obj(palm, xk - 44, 72, 366)
for x in (7663, 7910, 8157): obj(ban, x, 140, 366)
obj(ange, 7580, 128, 366); obj(ange, 8240, 128, 366, True); obj(palm, 7740, 72, 366); obj(palm, 7832, 72, 366); obj(palm, 7990, 72, 366); obj(palm, 8080, 72, 366)
obj(ange, 8316, 132, 366); obj(ange, 8926, 132, 366, True)

# ---------------------------------------------------------------- plateforme du monte-charge (sprites à part)
p = src("11_plateforme", False); K = 640 * R / (2627 - 93)       # montants avant = bords de la gaine
p = p.crop((93, 0, 2627, 1530)); p = dim(p.resize((X(640), round(p.height * K)), Image.LANCZOS), 0.95, 0.95)
y_back, y_front = 787 * K / R, 1204 * K / R                      # bord arrière et avant du plancher, en unités
ext = p.crop((0, 0, p.width, X(26))); o = Image.new("RGBA", (p.width, p.height + X(78)))
for i in range(3): o.paste(ext if i % 2 else ext.transpose(Image.FLIP_TOP_BOTTOM), (0, X(26) * i))
o.paste(p, (0, X(78))); y_back += 78; y_front += 78
print("plancher", round(y_front - y_back), "de profondeur")
al = np.asarray(o).copy(); fr = al.copy(); cw = round(158 * K); yb = X(y_front) - round(26 * K)
fr[:, cw:fr.shape[1] - cw] = 0; fr[yb:] = 0                      # montants avant : passent devant les personnages
al[:yb, :cw, 3] = np.where(fr[:yb, :cw, 3] > 0, 255 * (al[:yb, :cw, 3] > 0), al[:yb, :cw, 3])
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith((".png", ".import")): os.remove(os.path.join(OUT, f))
# treuil : les poulies peintes laissent la place à de vraies roues qui tournent (planche 23_roues) ; leur support reste devant
sup = np.zeros_like(al)
for flip in (False, True):
    v = al[:, ::-1] if flip else al; w_ = sup[:, ::-1] if flip else sup
    m_ = Image.new("L", (al.shape[1], al.shape[0])); md = ImageDraw.Draw(m_); md.ellipse([100, 226, 184, 326], fill=255)
    md.polygon([(80, 336), (80, 420), (240, 420), (240, 283)], fill=0)
    b_ = Image.new("L", m_.size); bd_ = ImageDraw.Draw(b_); bd_.polygon([(150, 262), (164, 262), (182, 330), (130, 330)], fill=255)
    m_, b_ = np.asarray(m_) > 0, np.asarray(b_) > 0
    w_[b_] = v[b_]; v[m_ & ~b_] = 0
Image.fromarray(sup).crop((0, 200, al.shape[1], 360)).save(os.path.join(OUT, "treuil_support.png"))
# traverse d'acier qui porte le treuil, d'un montant arrière à l'autre
bw, bh = X(404), X(20); tr_ = Image.new("RGBA", (bw, bh)); td = ImageDraw.Draw(tr_)
td.rectangle([0, 4, bw - 1, bh - 5], fill=(12, 20, 24, 255)); td.rectangle([0, 6, bw - 1, bh - 7], fill=(24, 52, 50, 255))
td.rectangle([0, 6, bw - 1, 9], fill=(70, 118, 102, 255)); td.rectangle([0, 10, bw - 1, 12], fill=(38, 78, 70, 255))
td.rectangle([0, bh - 12, bw - 1, bh - 7], fill=(14, 32, 34, 255))
for x in [0, bw - 40] + [X(202 + q) - 20 for q in (-140, -84, 0, 84, 140)]:
    td.rectangle([x, 0, x + 39, bh - 1], fill=(48, 28, 20, 255)); td.rectangle([x + 2, 2, x + 37, bh - 3], fill=(172, 118, 52, 255))
    td.rectangle([x + 2, 2, x + 37, 5], fill=(236, 188, 104, 255)); td.rectangle([x + 2, bh - 7, x + 37, bh - 3], fill=(112, 70, 36, 255))
    for q in (8, 30): td.ellipse([x + q - 3, bh // 2 - 3, x + q + 2, bh // 2 + 2], fill=(92, 56, 30, 255))
tr_.save(os.path.join(OUT, "treuil_traverse.png"))
RW = np.asarray(src("23_roues", False)).copy()
for nm, x0_, x1_, y0_, y1_, teeth, ru in (("engrenage", 100, 756, 438, 1094, 48, 36.0), ("poulie", 842, 1501, 436, 1095, 0, 24.0), ("acier", 1591, 2116, 502, 1030, 32, 24.0), ("pignon", 2205, 2618, 561, 974, 16, 12.0)):
    cx_, cy_ = (x0_ + x1_) / 2, (y0_ + y1_) / 2; r_ = (x1_ - x0_ + 1) / 2; h_ = int(r_) + 6
    w_ = Image.fromarray(RW).crop((round(cx_ - h_), round(cy_ - h_), round(cx_ + h_), round(cy_ + h_)))
    if teeth:                                                    # une dent pile à l'angle 0 : les roues engrènent sans se chevaucher
        t_ = np.arange(7200) * 2 * np.pi / 7200; A_ = np.asarray(w_)[..., 3] > 128
        sg = A_[(h_ + r_ * .955 * np.sin(t_)).round().astype(int), (h_ + r_ * .955 * np.cos(t_)).round().astype(int)]
        ph = np.angle(np.sum(sg * np.exp(1j * teeth * t_))) / teeth
        w_ = w_.rotate(np.degrees(ph), Image.BICUBIC)
    k_ = (ru * (1 + 1.1 / (teeth / 6)) if teeth else ru) / r_; n_ = round(2 * h_ * k_ * 4)      # rayon primitif = ru ; 4 px par unité
    dim(w_.resize((n_, n_), Image.LANCZOS), 0.92, 0.95).save(os.path.join(OUT, "roue_%s.png" % nm))
Image.fromarray(al).save(os.path.join(OUT, "lift.png")); Image.fromarray(fr).save(os.path.join(OUT, "lift_front.png"))
dock.transpose(Image.FLIP_LEFT_RIGHT).save(os.path.join(OUT, "lift_dock.png"))
# ascenseurs jumeaux : la même plateforme, dont le tronçon central se décroche au départ
G0, G1 = T["pit"][0] - T["x0"], T["pit"][1] - T["x0"]; full = Image.fromarray(al); gap = Image.new("L", full.size); gd = ImageDraw.Draw(gap)
yb_, yf_ = X(y_back), X(y_front); a0, a1 = X(G0), X(G1)
gd.polygon([(a0 + 8, 0), (a1 - 8, 0), (a1 - 8, yb_ - 8), (a1, yf_), (a1, full.height), (a0, full.height), (a0, yf_), (a0 + 8, yb_ - 8)], fill=255)
mid_ = full.copy(); mid_.putalpha(Image.fromarray(np.minimum(al[..., 3], np.asarray(gap))))
two = al.copy(); two[..., 3] = np.minimum(two[..., 3], 255 - np.asarray(gap)); two = Image.fromarray(two); td = ImageDraw.Draw(two)
c, hi, lo = TRIM["or"]
for sgn, xf in ((-1, a0), (1, a1)):
    xb_ = xf - sgn * -8 if sgn < 0 else xf - 8                    # rive : liseré de laiton, tôle déchirée et bandes de danger
    rail = lambda q: [(xb_ + sgn * q, yb_ - 6), (xf + sgn * q, yf_)]
    td.polygon([(xb_, yb_ - 6), (xf, yf_), (xf + sgn * 20, yf_), (xb_ + sgn * 20, yb_ - 6)], fill=(28, 24, 34, 255))
    for i in range(0, yf_ - yb_, 22):
        q = lambda y: xb_ + (xf - xb_) * (y - yb_) / (yf_ - yb_)
        y0_ = yb_ + i; y1_ = min(yf_, y0_ + 11)
        td.polygon([(q(y0_) + sgn * 3, y0_), (q(y0_) + sgn * 17, y0_ + 5), (q(y1_) + sgn * 17, min(yf_, y1_ + 5)), (q(y1_) + sgn * 3, y1_)], fill=(236, 176, 52, 255))
    td.line(rail(0), fill=hi + (255,), width=4); td.line(rail(20), fill=lo + (255,), width=3)
    td.rectangle([min(xf, xf + sgn * 14), yf_ + 2, max(xf, xf + sgn * 14), yf_ + X(56)], fill=(58, 54, 62, 255)); td.rectangle([min(xf, xf + sgn * 3), yf_ + 2, max(xf, xf + sgn * 3), yf_ + X(56)], fill=(120, 112, 108, 255))
two.save(os.path.join(OUT, "twin.png")); mid_.save(os.path.join(OUT, "twin_dock.png")); Image.fromarray(fr).save(os.path.join(OUT, "twin_front.png"))


# ---------------------------------------------------------------- verrières des toits
def glass(state):
    """verrière vue en plongée : éclairée de l'intérieur ; 0 intacte, 1 fendue, 2 crevée"""
    w, h, s = 132, 50, 12; k = 4
    im = Image.new("RGBA", (w * k, h * k)); d = ImageDraw.Draw(im); rng = np.random.default_rng(7)
    quad = lambda m: [((s + m) * k, m * k), ((w - s - m) * k, m * k), ((w - m * 1.3) * k, (h - m) * k), (m * 1.3 * k, (h - m) * k)]
    d.polygon(quad(0), fill=(28, 18, 30, 255)); d.polygon(quad(1), fill=(176, 126, 60, 255)); d.polygon(quad(5), fill=(28, 18, 30, 255))
    if state < 2:
        q = quad(6); d.polygon(q, fill=(236, 172, 84, 255))
        for i in range(14):                                      # reflets et lueur du casino dessous
            y = (6 + (h - 12) * i / 14) * k; d.line([(8 * k, y), ((w - 8) * k, y)], fill=(255, 206 - i * 5, 120 - i * 4, 90), width=k)
        im2 = Image.new("RGBA", im.size); d2 = ImageDraw.Draw(im2); d2.polygon(q, fill=(255, 255, 255, 255)); im = Image.composite(im, Image.composite(Image.new("RGBA", im.size), im, im2.getchannel("A").point(lambda v: 0)), im2.getchannel("A").point(lambda v: 255))
        d = ImageDraw.Draw(im)
        for i in range(1, 6):                                    # petits bois
            t = i / 6; d.line([((s + 6 + (w - 2 * s - 12) * t) * k, 6 * k), ((8 + (w - 16) * t) * k, (h - 6) * k)], fill=(96, 62, 38, 255), width=2 * k)
        d.line([(12 * k, h * k // 2), ((w - 12) * k, h * k // 2)], fill=(96, 62, 38, 255), width=2 * k)
        for i in range(3): d.line([((24 + i * 36) * k, 10 * k), ((14 + i * 36) * k, 22 * k)], fill=(255, 246, 214, 255), width=2 * k)
        if state:
            for c in ((44, 26), (90, 22), (66, 34)):
                for a in rng.uniform(0, 6.28, 9):
                    x, y = c; r = 0
                    for _ in range(3):
                        nx, ny = x + np.cos(a) * 7, y + np.sin(a) * 4; d.line([(x * k, y * k), (nx * k, ny * k)], fill=(255, 252, 236, 255), width=k); x, y = nx, ny; a += rng.uniform(-0.6, 0.6)
    else:
        d.polygon(quad(6), fill=(20, 10, 24, 255))
        for i in range(12):                                      # la lumière du casino, tout en bas
            r = 1 - i / 12; c = (round(30 + 190 * (i / 12) ** 1.6), round(16 + 120 * (i / 12) ** 1.6), round(26 + 40 * (i / 12) ** 1.6), 255)
            d.ellipse([(w / 2 - 44 * r) * k, (29 - 13 * r) * k, (w / 2 + 44 * r) * k, (29 + 13 * r) * k], fill=c)
        for t, e in ((2, 0.4), (4, 0.62), (3, 0.22)):             # petits bois arrachés
            t /= 6; xa, xb = s + 6 + (w - 2 * s - 12) * t, 8 + (w - 16) * t
            d.line([(xa * k, 6 * k), ((xa + (xb - xa) * e + 3) * k, (6 + (h - 12) * e) * k)], fill=(96, 62, 38, 255), width=2 * k)
        for i in range(15):                                      # quelques éclats, inégaux, restés dans le cadre
            up_ = rng.random() < 0.5; x = rng.uniform(24, w - 24); y = 6 if up_ else h - 6; g_ = rng.uniform(2, 9) * (1 if up_ else -1)
            l, r_, z = rng.uniform(2, 9), rng.uniform(2, 9), rng.uniform(-7, 7)
            d.polygon([((x - l) * k, y * k), ((x + r_) * k, y * k), ((x + z) * k, (y + g_) * k)], fill=(214, 150, 84, 200))
            d.line([((x + r_) * k, y * k), ((x + z) * k, (y + g_) * k)], fill=(255, 232, 180, 255), width=k)
    return im.resize((w * 2, h * 2), Image.LANCZOS)


for i, nm in enumerate(("glass", "glass_crack", "glass_open")):
    glass(i).save(os.path.join(ROOT, "assets", "props", "dore_%s.png" % nm))

# ---------------------------------------------------------------- écriture
CH = 1120 * R
jobs = [(street.crop((i * CH, 0, (i + 1) * CH, H * R)), "street_%d" % i) for i in range(W * R // CH)]
def need_w(f): return round(((W - 640) * f + 640) * R) + 8


def extend(im, h, col_):
    """prolonge le bas du calque dans la brume (on le voit de haut depuis les toits)"""
    o = Image.new("RGBA", (im.width, im.height + h), col_)
    o.paste((0, 0, 0, 0), (0, 0, im.width, im.height)); o.alpha_composite(im)
    a = np.asarray(o).astype(np.float32).copy(); m = 60; y = im.height
    r = np.linspace(0, 1, m)[:, None, None]; c = np.array(col_, np.float32)
    a[y - m:y] = a[y - m:y] * (1 - r) + c * r
    return Image.fromarray(a.astype(np.uint8), "RGBA")


sky = src("19_ciel", False); sky = dim(sky.resize((round(sky.width * 900 / sky.height), 900), Image.LANCZOS), 0.85)
hor = src("20_horizon"); hor = extend(dim(hor.resize((round(hor.width * 0.62), round(hor.height * 0.62)), Image.LANCZOS), 0.62, 0.8), 380, (8, 40, 46, 255))
a = np.asarray(hor).copy(); m = 150                              # le rideau de lumière se fond dans le ciel
a[:m, :, 3] = (a[:m, :, 3] * np.linspace(0, 1, m)[:, None] ** 1.5).astype(np.uint8); hor = Image.fromarray(a, "RGBA")
mid = src("21_mid"); mid = extend(dim(mid.resize((round(mid.width * 0.62), round(mid.height * 0.62)), Image.LANCZOS), 0.72, 0.85), 700, (12, 20, 34, 255))
jobs += [(tile(sky, need_w(0.05)), "sky_0"), (tile(hor, need_w(0.15)), "city_0")]
m = tile(mid, need_w(0.4))
jobs += [(m.crop((x, 0, min(x + 4096, m.width), m.height)), "mid_%d" % i) for i, x in enumerate(range(0, m.width, 4096))]
with ThreadPoolExecutor(4) as ex:
    list(ex.map(lambda j: j[0].save(os.path.join(OUT, j[1] + ".png")), jobs))

xj, xk = round(xj), round(xk)
names = [("80_avenue", 0, 1980), ("81_descente", 1980, 300), ("82_int_speakeasy", 2280, xj - 2280), ("83_int_jeux", xj, xk - xj),
         ("84_int_cuisines", xk, 4860 - xk), ("85_int_montecharge", 4860, 640), ("86_toits", 5500, 1400),
         ("88_int_jumeaux", 6900, 640), ("89_int_antichambre", 7540, 740), ("87_int_coffre", 8280, 680)]
level = {"level_w": W, "floor_y": 236, "res": R, "street_y": TOPY,
         "chunks": {"sky": 1, "city": 1, "mid": sum(j[1].startswith("mid") for j in jobs), "street": W * R // CH, "ground": 0},
         "zones": [{"name": a, "x": b, "w": c} for a, b, c in names],
         "layers": [["sky", 0.05, -40], ["city", 0.15, 10], ["mid", 0.4, 30]]}
world = {"music": "map1", "no_rats": True, "fall_text": "À TRAVERS LA VERRIÈRE !", "cell_tex": "dore_cell", "cell_h": 31,
         "cell_kinds": ["gunner", "knife", "bouncer", "croupier"],
         "regions": [A, S, B, L, D, T, E, F], "void_text": "DANS LE VIDE !", "interiors": [[2280, 5500], [6900, W]],
         "lifts": [{"region": 3, "wave": 6, "back": round(y_back, 1), "speed": 0.5, "img": "lift"},
                   {"region": 5, "wave": 9, "back": round(y_back, 1), "speed": 0.42, "img": "twin", "twin": True}],
         "waves": [{"trigger": 380, "list": ["gunner", "knife", "thief"]},
                   {"trigger": 1120, "list": ["gunner", "croupier", "bouncer"]},
                   {"trigger": 1720, "list": ["croupier", "knife", "gunner", "croupier"]},
                   {"trigger": 2640, "list": ["gunner", "croupier", "knife"]},
                   {"trigger": 3300, "list": ["vault", "croupier", "gunner"]},
                   {"trigger": 4260, "list": ["knife", "gunner", "vault", "knife"]},
                   {"trigger": 5170, "list": ["knife", "gunner", "croupier", "gunner", "bouncer", "croupier", "knife"]},
                   {"trigger": 5900, "list": ["gunner", "croupier", "gunner", "vault"]},
                   {"trigger": 6560, "list": ["gunner", "vault", "croupier", "knife"]},
                   {"trigger": 7150, "list": ["knife", "croupier", "gunner", "knife", "croupier", "bouncer", "knife", "gunner"]},
                   {"trigger": 7900, "list": ["gunner", "vault", "croupier", "vault"]},
                   {"trigger": 8560, "list": ["aurelio"]}],
         "bars": [[900, 300], [5620, TR + 60], [7600, 420]],
         "props": [[400, 262, "dore_palm", ""], [500, 336, "dore_whisky", "can"], [1075, 262, "dore_rope", ""], [1175, 262, "dore_palm", "chicken"],
                   [1130, 338, "dore_champagne", ""], [1350, 262, "dore_rope", ""], [1700, 262, "dore_rope", ""], [1810, 332, "dore_champagne", "can"],
                   [2370, 456, "dore_palm", ""], [2500, 382, "dore_whisky", ""], [xj + 90, 456, "dore_rope", ""], [xj + 600, 456, "dore_champagne", "can"],
                   [xj + 620, 382, "dore_slot", ""], [xj + 1110, 382, "dore_palm", ""], [xk + 330, 382, "dore_whisky", ""], [xk + 640, 456, "dore_trolley", ""],
                   [5700, TR + 90, "dore_clim", ""], [5800, TR + 16, "dore_projo", ""], [6370, TR + 92, "dore_clim", "can"],
                   [6570, TR + 16, "dore_projo", ""], [6850, TR + 88, "dore_whisky", "chicken"],
                   [7850, 456, "dore_rope", ""], [7955, 384, "dore_palm", "can"], [8030, 456, "dore_champagne", ""], [8210, 456, "dore_banner", ""],
                   [8450, 458, "dore_palm", "can"], [8800, 458, "dore_palm", ""],
                   [600, 262, "dore_whisky", ""], [640, 270, "dore_whisky", "can"], [980, 330, "crate", ""], [1290, 262, "dore_bust", ""],
                   [1600, 334, "dore_whisky", "chicken"], [1880, 264, "dore_champagne", ""],
                   [2420, 384, "dore_champagne", ""], [2560, 456, "dore_whisky", ""], [2830, 384, "dore_champagne", "chicken"],
                   [xj + 190, 382, "dore_slot", ""], [xj + 232, 382, "dore_slot", "can"], [xj + 700, 382, "dore_slot", ""], [xj + 1000, 456, "dore_bust", ""],
                   [xk + 150, 384, "dore_trolley", "chicken"], [xk + 520, 456, "dore_trolley", ""], [xk + 760, 384, "dore_trolley", "can"],
                   [5560, TR + 90, "crate", ""], [6120, TR + 18, "dore_whisky", "chicken"], [6700, TR + 86, "dore_bust", "reel"],
                   [7640, 384, "dore_champagne", "chicken"], [7700, 456, "dore_whisky", "can"], [8120, 384, "dore_bust", ""],
                   [8350, 384, "dore_bust", ""], [8890, 384, "dore_bust", "chicken"]],
         "wrecks": [[820, 296, "dore_taxi", False, 0.0, -1.0], [6015, TR + 14, "dore_chem", False, 0.0, 0.0], [2720, 424, "dore_piano", False, 0.0, 0.0],
                    [xj + 440, 420, "dore_roulette", False, 0.0, 0.0], [xj + 880, 426, "dore_roulette", True, 0.0, 0.0]],
         "cells": [[1440, 262, 31, 3], [260, 262, 31, 2]],
         "glass": [[5900, TR + 62], [6240, TR + 40], [6480, TR + 72], [6780, TR + 44]],
         "rat_nests": [],
         "zone_names": {"80_avenue": "L'AVENUE DU CASINO", "81_descente": "LA PORTE DÉROBÉE", "82_int_speakeasy": "LE SPEAKEASY",
                        "83_int_jeux": "LA SALLE DE JEUX", "84_int_cuisines": "LES CUISINES", "85_int_montecharge": "LE MONTE-CHARGE",
                        "86_toits": "LES TOITS", "88_int_jumeaux": "LES ASCENSEURS JUMEAUX", "89_int_antichambre": "L'ANTICHAMBRE", "87_int_coffre": "LA SALLE DES COFFRES"}}
json.dump(level, open(os.path.join(OUT, "level.json"), "w"), indent=1)
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), indent=1, ensure_ascii=False)
json.dump({"fires": FIRES}, open(os.path.join(OUT, "ambient.json"), "w"))
if os.environ.get("APERCU"): street.resize((W // 2, H // 2)).save(os.environ["APERCU"])
print("ok", W, H)
