"""La Cité Kairos : assemble les images Higgsfield de docs/higgsfield/decor_kairos/ en un décor continu, deux fois plus long
que les autres mondes. Esplanade -> serre -> sas -> quai -> plateformes volantes (elles filent au-dessus de la ville) -> labo ->
colonne (montée) -> archives -> réacteur -> passerelle (dalles de lumière) -> antichambre -> salle du Pendule.
Écrit assets/levels/kairos/ et les objets kairos_* de assets/props/. Unités de jeu ; images en 2 px par unité."""
import json, os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from scipy import ndimage
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "docs", "higgsfield", "decor_kairos")
OBJ = os.path.join(ROOT, "docs", "higgsfield", "objets_kairos")
OUT = os.path.join(ROOT, "assets", "levels", "kairos")
PROPS = os.path.join(ROOT, "assets", "props")
Image.MAX_IMAGE_PIXELS = None
R, BAND, EDGE = 2, 104, 12
LOW, UP = 246, -454                         # les deux étages de la Cité : la colonne monte de 700
WALL = 262                                  # hauteur des murs
DROP, DECK = 12, 108                        # plateformes volantes : un peu plus basses que le quai
CAR, GAP0, GAP, NCAR = 700, 66, 74, 3
TOPY, H = UP - 270, 520 - (UP - 270)


def src(n, crop=True, d=SRC):
    im = Image.open(os.path.join(d, n + ".webp")).convert("RGBA")
    if crop:
        im = im.crop(im.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox())
    return im


def fit(im, w=None, h=None, r=R):
    if w is None: w = h * im.width / im.height
    if h is None: h = w * im.height / im.width
    return im.resize((round(w * r), round(h * r)), Image.LANCZOS)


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


def redresse(im, y0, y1, back, front, w, inset, hs):
    """un plancher peint en perspective (trapèze) -> presque droit : on y marche sans déborder dans le vide.
    y0, y1 : fond et avant du plancher dans l'image ; back, front : ses bouts (gauche, droite) ; w : largeur voulue ;
    inset : retrait qui reste au fond ; hs : hauteurs voulues (au-dessus, plancher, dessous). Tout en unités."""
    a = np.asarray(im).astype(np.float32).copy(); a[..., :3] *= a[..., 3:] / 255; W_ = round(w * R); out = []
    cuts = [(0, y0, hs[0]), (y0, y1, hs[1]), (y1, im.height, hs[2])]
    for i, (a0, a1, h) in enumerate(cuts):
        n = round(h * R)
        for j in range(n):
            t = (j + 0.5) / n; y = a0 + t * (a1 - a0); k = 0.0 if i == 0 else 1.0 if i == 2 else t
            l, r = (back[q] * (1 - k) + front[q] * k for q in (0, 1)); ins = inset * R * (1 - k)
            u = (np.arange(W_) + 0.5 - ins) / (W_ - 2 * ins); xs = l + u * (r - l); ok = (xs >= 0) & (xs <= im.width - 1)
            if i != 1: ok = (xs >= 0) & (xs <= im.width - 1)
            hy = max(1, int((a1 - a0) / max(n, 1))); y_ = int(min(im.height - 1, y)); row = a[max(0, y_ - hy // 2):y_ + hy // 2 + 1].mean(0)
            x_ = np.clip(xs, 0, im.width - 1.001); f = x_.astype(int); g = (x_ - f)[:, None]
            out.append((row[f] * (1 - g) + row[f + 1] * g) * ok[:, None])
    o = np.stack(out); o[..., :3] /= np.maximum(o[..., 3:], 1) / 255
    return Image.fromarray(np.clip(o, 0, 255).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- murs : (image, bas du mur dans l'image)
MURS = {"01_facade": 0.925, "02_serre": 0.985, "04_sas": 0.93, "22_quai": 0.925, "05_labo": 0.93, "23_archives": 0.975,
        "24_reacteur": 0.93, "25_antichambre": 0.945, "09_salle_pendule": 0.965}
wall = {}
for n, y in MURS.items():
    im = src(n, False); im = im.crop((0, 0, im.width, round(im.height * y)))
    wall[n] = dim(fit(im, h=WALL), {"05_labo": 1.0, "24_reacteur": 0.95, "09_salle_pendule": 0.95}.get(n, 0.8), 1.0)
LW = {n: im.width // R for n, im in wall.items()}

FAC, PAR = LW["01_facade"], 860
E1 = PAR; E2 = E1 + FAC; E3 = E2 + 620; X1 = E3 + FAC                  # esplanade : parapet, façade, parapet, façade
X2 = X1 + 3 * LW["02_serre"]
X3 = X2 + 2 * LW["04_sas"]
X4 = X3 + 2 * LW["22_quai"]
CARS = [X4 + GAP0 + i * (CAR + GAP) for i in range(NCAR)]
X5 = CARS[-1] + CAR
X6 = X5 + 4 * LW["05_labo"]
X7 = X6 + 640
X8 = X7 + 3 * LW["23_archives"]
X9 = X8 + 3 * LW["24_reacteur"]
TW = 150                                                               # une dalle de lumière
# passerelle : (largeur, solide ?) ; les dalles sont dans les vides
SPAN = [(420, 1), (2 * TW, 0), (330, 1), (3 * TW, 0), (330, 1), (2 * TW, 0), (300, 1)]
X10 = X9 + sum(s[0] for s in SPAN)
X11 = X10 + LW["25_antichambre"] + 214
W = X11 + 640
print("zones", X1, X2, X3, X4, CARS, X5, X6, X7, X8, X9, X10, X11, W)

street = Image.new("RGBA", (W * R, H * R))
def X(x): return round(x * R)
def Y(y): return round((y - TOPY) * R)
def put(im, x, y): street.alpha_composite(im, (X(x), max(0, Y(y))), (0, max(0, -Y(y))))
def foot(im, x, y): put(im, x, y - im.height / R)
dr = ImageDraw.Draw(street)
TRIM = {"blanc": ((150, 160, 160), (206, 216, 210), (58, 72, 76)), "acier": ((58, 72, 78), (112, 134, 136), (22, 30, 36)), "or": ((128, 98, 52), (206, 168, 98), (54, 40, 30))}
GLOW = (120, 236, 96)


def ombre(w, h, a0, c=(4, 10, 14)):
    a = np.zeros((h, w, 4), np.uint8); a[:, :, :3] = c; a[:, :, 3] = np.linspace(a0, 0, h).astype(np.uint8)[:, None]
    return Image.fromarray(a, "RGBA")


def edge(x0, x1, y, k, step=64):
    c, hi, lo = TRIM[k]
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y + EDGE) - 1], fill=c + (255,))
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y) + 3], fill=hi + (255,))
    dr.rectangle([X(x0), Y(y) + 10, X(x1) - 1, Y(y) + 12], fill=GLOW + (255,))
    dr.rectangle([X(x0), Y(y + EDGE) - 6, X(x1) - 1, Y(y + EDGE) - 1], fill=lo + (255,))
    for x in range(int(x0), int(x1), step):
        dr.rectangle([X(x), Y(y), X(x) + 1, Y(y + EDGE) - 1], fill=lo + (255,))


bas = src("17_bordure", False); bas = dim(fit(bas.crop((0, 240, bas.width, bas.height)), w=560), 0.42, 0.9)


def floor(n, x0, x1, top, k, tw, light, y0=0.03, y1=0.97, shade=24, under=True):
    im = src(n, False); im = im.crop((0, round(im.height * y0), im.width, round(im.height * y1)))
    im = dim(im.resize((round(tw * R), round((BAND + 10) * R)), Image.LANCZOS), light)
    w = X(x1) - X(x0); t = tile(im, w); t.alpha_composite(ombre(w, shade * R, 165))
    if under: put(tile(bas, w), x0, top + BAND + EDGE)
    put(t, x0, top - 10); edge(x0, x1, top + BAND, k)


def murs(n, x0, x1, base, flip=False):
    """la même salle, une fois sur deux en miroir : raccord exact"""
    x, i = x0, int(flip); j = []
    while x < x1 - 1:
        im = wall[n] if i % 2 == 0 else wall[n].transpose(Image.FLIP_LEFT_RIGHT)
        put(im.crop((0, 0, min(im.width, X(x1 - x)), im.height)), x, base + 4 - WALL); x += LW[n]; i += 1
        if x < x1 - 1: j.append(x)
    return j


def seuil(x, top, k="blanc", w=12, h=BAND + EDGE):
    """barre de seuil en travers du sol : elle annonce le changement de salle"""
    c, hi, lo = TRIM[k]; y0, y1 = Y(top - 2), Y(top + h); xa, xb = X(x - w / 2), X(x + w / 2)
    a = np.zeros((y1 - y0, xb - xa + 28, 4), np.uint8); a[..., :3] = (4, 10, 14)
    r = np.linspace(0, 130, 14).astype(np.uint8); a[:, :14, 3] = r; a[:, -14:, 3] = r[::-1]
    street.alpha_composite(Image.fromarray(a, "RGBA"), (xa - 14, y0))
    dr.rectangle([xa, y0, xb - 1, y1 - 1], fill=c + (255,)); dr.rectangle([xa, y0, xa + 2, y1 - 1], fill=hi + (255,))
    dr.rectangle([xb - 4, y0, xb - 1, y1 - 1], fill=lo + (255,)); dr.rectangle([xa, y1 - 5, xb - 1, y1 - 1], fill=lo + (255,))
    m = (xa + xb) // 2; dr.rectangle([m - 2, y0 + 6, m + 1, y1 - 12], fill=GLOW + (255,))


# pilier : l'un des poteaux clairs de la façade ; le fût s'allonge, la tête et le pied non
fa = src("01_facade", False); PIL = dim(fa.crop((1000, 0, 1130, 1212)), 0.86)


def pillar(x, base, w=34, h=WALL + 6, k=1.0):
    p = dim(PIL.resize((X(w), X(h)), Image.LANCZOS), k); s = Image.new("RGBA", (p.width + 24, p.height)); g = np.zeros((p.height, p.width + 24, 4), np.uint8)
    r = np.linspace(0, 120, 12).astype(np.uint8); g[:, :12, 3] = r; g[:, -12:, 3] = r[::-1]; s = Image.fromarray(g, "RGBA"); s.paste(p, (12, 0)); put(s, x - w / 2 - 6, base - h)


def obj(n, x, h, top, flip=False, k=0.86, dy=12, d=OBJ):
    im = dim(fit(src(n, True, d), h=h), k)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    g = Image.new("RGBA", (im.width + 16, 20)); ImageDraw.Draw(g).ellipse([0, 4, im.width + 15, 19], fill=(4, 10, 14, 130)); put(g, x - im.width / R / 2 - 4, top + dy - 7)
    foot(im, x - im.width / R / 2, top + dy)


# ---------------------------------------------------------------- 1. esplanade
floor("11_sol_esplanade", 0, X1, LOW, "blanc", 640, 0.78)
par = src("03_parapet"); par = dim(fit(par, w=720), 0.82)
put(tile(par, X(E1)), 0, LOW + 8 - par.height / R); put(tile(par, X(E3 - E2)), E2, LOW + 8 - par.height / R)
murs("01_facade", E1, E2, LOW); murs("01_facade", E3, X1, LOW)
for x in (E1, E2, E3, X1): pillar(x, LOW + 10)
seuil(X1, LOW)
# ---------------------------------------------------------------- 2. serre, 3. sas, 4. quai
floor("26_sol_quai", X1, X2, LOW, "blanc", 560, 0.66, 0.5, 0.99); js = murs("02_serre", X1, X2, LOW)
floor("12_sol_labo", X2, X3, LOW, "acier", 520, 1.35); jt = murs("04_sas", X2, X3, LOW, True)
floor("26_sol_quai", X3, X4, LOW, "blanc", 560, 0.72); jq = murs("22_quai", X3, X4, LOW)
for x in js + [X2] + jt + [X3] + jq + [X4 - 17]: pillar(x, LOW + 10, k=0.95)
seuil(X2, LOW, "acier"); seuil(X3, LOW); seuil(X4 - 6, LOW)
# ---------------------------------------------------------------- plateformes volantes
pf = src("18_plateforme"); plat = dim(redresse(pf, 4, 232, (285, 2231), (8, 2508), CAR, 14, (1, DECK, 116)), 0.88)
for i, x in enumerate(CARS): put(plat if i % 2 == 0 else plat.transpose(Image.FLIP_LEFT_RIGHT), x, LOW + DROP - 6)
# des garde-corps de verre au fond et au bord : ce sont des terrasses, pas le toit d'un engin. Rien aux deux bouts, on y saute.
gc = src("08_passerelle").crop((785, 0, 2276, 192))


def garde(w, h, back):
    """un garde-corps de w unités, verre translucide, un poteau lumineux à chaque bout"""
    m = gc.resize((X(w / round(w / (330 * h / 66))), X(h)), Image.LANCZOS); o = Image.new("RGBA", (X(w), X(h))); x_ = 0
    while x_ < o.width: o.paste(m, (x_, 0)); x_ += m.width
    a = np.asarray(o).copy(); c = a[..., :3].astype(int); v = (c[..., 1] - c[..., 0] > 45) & (c[..., 1] > 120) & (c[..., 2] > 100)
    a[..., 3] = np.where(v, a[..., 3] * (0.62 if back else 0.26), a[..., 3]).astype(np.uint8); o = Image.fromarray(a, "RGBA"); d_ = ImageDraw.Draw(o)
    for x0_ in (0, o.width - X(8)):
        d_.rectangle([x0_, 0, x0_ + X(8) - 1, o.height - 1], fill=(26, 34, 40, 255)); d_.rectangle([x0_ + 2, 2, x0_ + X(8) - 3, o.height - 1], fill=(168, 178, 178, 255)); d_.rectangle([x0_ + 5, 8, x0_ + X(8) - 6, o.height - 8], fill=GLOW + (255,))
    return dim(o, 0.88)


for x in CARS: put(garde(CAR - 16, 50, True), x + 8, LOW + DROP - 6 - 44)
RAIL = garde(CAR - 6, 30, False)
# ---------------------------------------------------------------- 5. labo, 6. pont roulant
floor("12_sol_labo", X5, X6, LOW, "acier", 520, 1.2); jl = murs("05_labo", X5, X6, LOW)
for x in [X5 + 17] + jl: pillar(x, LOW + 10, k=0.7)
seuil(X5 + 6, LOW, "acier")
# ---------------------------------------------------------------- 7. colonne
col = src("07_colonne", False); col = dim(fit(col, w=640), 0.62); hc = col.height / R
put(col.transpose(Image.FLIP_TOP_BOTTOM).crop((0, 0, col.width, X(160))), X6, UP - 256 + hc - 0.5); put(col, X6, UP - 256)
liftim = dim(fit(pf, w=640), 0.9); dk = 232 * 640 / pf.width                      # le plancher garde sa perspective, comme le monte-charge
L_ = Image.new("RGBA", (liftim.width, X(DECK + 100))); L_.paste(liftim.crop((0, 0, liftim.width, X(dk))).resize((liftim.width, X(DECK)), Image.LANCZOS), (0, 0))
rest = liftim.crop((0, X(dk), liftim.width, liftim.height)); L_.paste(rest, (0, X(DECK)))
pillar(X6, LOW + 10, k=0.7); pillar(X7, UP + 10, k=0.9)
# ---------------------------------------------------------------- 8. archives, 9. réacteur
floor("27_sol_archives", X7, X8, UP, "blanc", 560, 0.95); ja = murs("23_archives", X7, X8, UP)
floor("28_sol_reacteur", X8, X9, UP, "acier", 560, 0.6); jr = murs("24_reacteur", X8, X9, UP)
for x in ja + [X8] + jr: pillar(x, UP + 10, k=0.8)
seuil(X7 + 6, UP); seuil(X8, UP, "acier")
# ---------------------------------------------------------------- 10. passerelle : des tronçons, et du vide entre eux
ps = src("08_passerelle"); mid = ps.crop((785, 0, 2276, ps.height))
x = X9; DAL = []; SOLID = []
for w, s in SPAN:
    if s:
        # le milieu de la passerelle (d'un poteau à l'autre), sans ses bouts en trapèze
        t = tile(mid.resize((X(330), mid.height), Image.LANCZOS), X(w)); q = Image.new("RGBA", (X(w), X(66 + DECK + 86)))
        for a0, a1, y_, h_ in ((0, 192, 0, 66), (192, 510, 66, DECK), (510, ps.height, 66 + DECK, 86)):
            q.paste(t.crop((0, a0, t.width, a1)).resize((t.width, X(h_)), Image.LANCZOS), (0, X(y_)))
        q = dim(q, 0.8); put(q, x, UP - 6 - 66); SOLID.append((x, x + w))
        for xx in (x, x + w - 6):
            dr.rectangle([X(xx), Y(UP - 6), X(xx + 6) - 1, Y(UP + 102) - 1], fill=(150, 164, 164, 255)); dr.rectangle([X(xx) + 4, Y(UP - 4), X(xx) + 7, Y(UP + 100)], fill=GLOW + (255,))
    else:
        DAL += [x + i * TW for i in range(w // TW)]
    x += w
pillar(X9, UP + 10, k=0.8); pillar(X10, UP + 10, k=0.95); seuil(X9, UP, "acier")
da = src("19_dalle_lumiere"); dalle = redresse(da, 28, 476, (291, 2068), (0, 2358), TW, 4, (4, DECK, 18))
# ---------------------------------------------------------------- 11. antichambre, 12. salle du Pendule
floor("27_sol_archives", X10, X11, UP, "or", 560, 1.0); an = murs("25_antichambre", X10, X11, UP)
floor("13_sol_salle", X11, W, UP, "or", 640, 0.72)
sp = wall["09_salle_pendule"]; put(sp.resize((X(640), X(WALL + 6)), Image.LANCZOS), X11, UP - WALL - 2)
seuil(X10, UP); seuil(X11, UP, "or"); pillar(X11, UP + 10, k=0.95)
for x in an: pillar(x, UP + 10, k=0.95)

# ---------------------------------------------------------------- mobilier posé contre les murs
for x, f in ((240, False), (E2 + 330, True)): obj("banc", x, 50, LOW, f)
for x in (X3 + 330,): obj("banc", x, 50, LOW)
T1, T2 = E1 - 46, E3 + 60                                               # tourelles de l'esplanade (dessinées ici, elles tirent dans kairos.gd)

# ---------------------------------------------------------------- calques
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith((".png", ".import")): os.remove(os.path.join(OUT, f))
CH = 1120 * R; jobs = []; ys = []
for i in range(-(-W * R // CH)):
    c = street.crop((i * CH, 0, min(W * R, (i + 1) * CH), H * R)); b = c.getbbox(); a0, a1 = b[1] // 2 * 2, b[3]
    c = c.crop((0, a0, c.width, a1)); ys.append(a0 / R); jobs.append((c, "street_%d" % i))
sky = src("14_ciel", False); sky = dim(sky.resize((round(sky.width * 800 / sky.height), 800), Image.LANCZOS), 0.8)
jobs.append((tile(sky, round(((W - 640) * 0.004 + 640) * R) + 8), "sky_0"))
hor = dim(fit(src("15_horizon"), w=900), 0.72, 0.9); imm = dim(fit(src("16_immeubles"), w=880), 0.5, 0.85)
jobs += [(tile(hor, hor.width * 2), "ville_loin"), (tile(imm, imm.width * 2), "ville"), (L_, "lift"), (Image.new("RGBA", (4, 4)), "lift_front"), (Image.new("RGBA", (4, 4)), "lift_dock"), (dalle, "dalle")]
# barrière de verre du bout du quai, vue de biais, en tranches triées avec les personnages (voir build_metro.py)
BP, BD, BH = 6, 112, 46; lw = round(X(BD) * 0.62); pan = Image.new("RGBA", (lw, X(BH))); pd = ImageDraw.Draw(pan)
pd.rectangle([0, X(8), lw, X(BH) - 4], fill=(120, 220, 190, 70))
for x_ in range(-X(30), lw, X(26)): pd.polygon([(x_, X(BH) - 4), (x_ + X(6), X(BH) - 4), (x_ + X(26), X(8)), (x_ + X(20), X(8))], fill=(220, 255, 240, 60))
pd.rectangle([0, X(2), lw, X(9)], fill=(20, 30, 34, 255)); pd.rectangle([0, X(2) + 2, lw, X(9) - 2], fill=(198, 208, 204, 255)); pd.rectangle([0, X(5), lw, X(5) + 3], fill=GLOW + (255,))
for q in range(BP // 2 + 1):
    x_ = min(lw - X(6), q * lw * 2 // BP); pd.rectangle([x_, 0, x_ + X(6), X(BH)], fill=(20, 30, 34, 255)); pd.rectangle([x_ + 2, 2, x_ + X(6) - 2, X(BH)], fill=(150, 162, 162, 255)); pd.rectangle([x_ + 2, 2, x_ + 4, X(BH)], fill=(224, 232, 226, 255))
pa = np.asarray(pan)
for i in range(BP):
    n = lw // BP; o = np.zeros((X(BH) + X(BD) // BP + 2, n, 4), np.uint8)
    for u in range(n):
        d_ = round(u * X(BD) / BP / n); o[d_:d_ + X(BH), u] = pa[:, i * n + u]
    jobs.append((Image.fromarray(o, "RGBA"), "barriere_%d" % i))
BS = lw / R
jobs.append((RAIL, "garde_corps"))
# engins animés par kairos.gd
for n, h, d in (("drone", 40, OBJ), ("tourelle", 74, OBJ), ("caisse_labo", 56, OBJ), ("relais", 104, OBJ), ("20_pylone_laser", 96, SRC), ("10_balancier", 300, SRC)):
    jobs.append((fit(src(n, True, d), h=h), n.split("_", 1)[-1] if n[0].isdigit() else n))
with ThreadPoolExecutor(4) as ex:
    list(ex.map(lambda j: j[0].save(os.path.join(OUT, j[1] + ".png")), jobs))

# ---------------------------------------------------------------- objets cassables et cuves (assets/props)
for n, h in (("banc", 48), ("bidon", 48), ("borne", 66), ("caisse_labo", 48), ("chariot", 58), ("distributeur", 88), ("jardiniere", 62), ("vitrine", 82), ("relais", 96)):
    dim(fit(src(n, True, OBJ), h=h, r=3), 0.95).save(os.path.join(PROPS, "kairos_%s.png" % n))
cf = src("06_cuve_fermee"); co = Image.open(os.path.join(SRC, "06b_cuve_ouverte.webp")).convert("RGB")
lab, _ = ndimage.label(np.asarray(co).min(2) > 214)      # le fond blanc, relié au bord
m = lab != lab[0, 0]
lab, n = ndimage.label(np.asarray(co).min(2) > 249)      # le blanc enfermé entre les câbles
for i in np.flatnonzero(ndimage.sum_labels(np.ones(lab.shape), lab, np.arange(n + 1)) > 4000): m &= (lab != i) | (i == 0)
m = ndimage.binary_erosion(m, iterations=2)
co = co.convert("RGBA"); co.putalpha(Image.fromarray(m.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(0.8)))
co = co.crop(co.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox()).resize(cf.size, Image.LANCZOS)
for q, nm in ((cf, "closed"), (co, "open")): fit(q, h=158, r=2.5).save(os.path.join(PROPS, "kairos_cuve_%s.png" % nm))

# ---------------------------------------------------------------- le niveau
names = [("90_esplanade", 0, E3), ("91_int_entree", E3, X1 - E3), ("92_int_serre", X1, X2 - X1), ("93_int_sas", X2, X3 - X2), ("94_int_quai", X3, X4 - X3), ("95_int_vol", X4, X5 - X4), ("96_int_labo", X5, X6 - X5),
         ("97_int_colonne", X6, 640), ("98_int_archives", X7, X8 - X7), ("99_int_reacteur", X8, X9 - X8), ("a0_passerelle", X9, X10 - X9), ("a1_int_antichambre", X10, X11 - X10), ("a2_int_pendule", X11, 640)]
level = {"level_w": W, "floor_y": 236, "res": R, "street_y": TOPY, "street_ys": ys, "chunks": {"sky": 1, "street": len(ys), "ground": 0},
         "zones": [{"name": a, "x": b, "w": c} for a, b, c in names], "layers": [["sky", 0.004, -20]]}
A = dict(x0=0, x1=X4, top=LOW, h=BAND); F = dict(x0=X4, x1=X5, top=LOW + DROP, h=BAND, cam_dy=36, void=True)
B = dict(x0=X5, x1=X6, top=LOW, h=BAND); C = dict(x0=X6, x1=X7, top=LOW, h=BAND, lift=UP); D = dict(x0=X7, x1=X9, top=UP, h=BAND)
P = dict(x0=X9, x1=X10, top=UP, h=BAND - 4, cam_dy=24, void=True); Z = dict(x0=X10, x1=W, top=UP, h=BAND)
q = lambda n, i, dx=0: X1 * 0 + n + i + dx
waves = [
    (300, ["guard", "tracker", "guard"]), (900, ["tracker", "raptor", "guard", "tracker"]), (1650, ["guard", "tracker", "raptor", "guard"]),
    (X1 + 260, ["hound", "hound", "guard"]), (X1 + 900, ["hound", "chemist", "hound", "tracker"]), (X1 + 1500, ["chemist", "guard", "hound", "hound"]),
    (X2 + 240, ["sniper", "guard", "guard"]), (X2 + 850, ["tracker", "sniper", "guard", "tracker"]),
    (X3 + 300, ["flyer", "guard", "tracker"]), (X3 + 900, ["flyer", "flyer", "sniper", "guard"]),
    (CARS[0] + 262, ["flyer", "tracker", "flyer", "guard"]), (CARS[1] - 100, ["tracker", "flyer", "raptor", "tracker", "flyer"], CARS[1] - GAP // 2 - 320),
    (CARS[2] - 100, ["guard", "flyer", "raptor", "flyer", "tracker"], CARS[2] - GAP // 2 - 320),
    (X5 + 300, ["samurai", "chemist", "guard"]), (X5 + 900, ["cowboy", "guard", "wrestler", "hound"]), (X5 + 1500, ["astro", "guard", "chemist", "samurai"]),
    (X6 - 380, ["regent"], X6 - 640),
    (X6 + 300, ["flyer", "raptor", "tracker", "flyer", "guard", "flyer"]),
    (X7 + 300, ["guard", "tracker", "sniper", "guard"]), (X7 + 1150, ["hound", "guard", "samurai", "sniper", "guard"]),
    (X8 + 280, ["exo", "chemist", "tracker"]), (X8 + 1150, ["guard", "astro", "flyer", "hound", "hound"]),
    (DAL[0] + 100, ["flyer", "raptor", "tracker"], DAL[0] + TW - 320), (DAL[2] + 160, ["flyer", "raptor", "flyer", "sniper"], DAL[3] + TW / 2 - 320),
    (X10 + 330, ["guard", "tracker", "hound", "chemist", "cowboy", "flyer", "raptor", "wrestler"], X10 + 60),
    (X11 + 200, ["patron"], X11)]
world = {"music": "map1", "no_rats": True, "void_text": "DANS LE VIDE !", "cell_tex": "kairos_cuve", "cell_h": 22, "cell_kinds": ["cowboy", "samurai", "astro", "wrestler"],
         "regions": [A, F, B, C, D, P, Z], "interiors": [[0, W]],
         "posts": [[X4 - 8 - BS + BS * (i + 0.5) / BP, LOW - 6 + BD * (i + 1) / BP, "barriere_%d" % i] for i in range(BP)] + [[x_ + CAR / 2, LOW + DROP - 6 + DECK + 2, "garde_corps"] for x_ in CARS],
         "ride": {"x0": CARS[0], "x1": X5, "top": LOW + DROP, "via": LOW, "sky": True, "from": 10, "to": 12, "gate": X4 - 8 - BS, "gate_w": BS, "gaps": [[X4, CARS[0]]] + [[x_ + CAR, x_ + CAR + GAP] for x_ in CARS[:-1]]},
         "lifts": [{"region": 3, "wave": 17, "back": 0, "speed": 0.55, "img": "lift"}],
         "waves": [dict(trigger=w[0], list=w[1], **({"lock": w[2]} if len(w) > 2 else {})) for w in waves],
         "cells": [[X5 + 430, LOW + 16, 0, 1], [X5 + 960, LOW + 16, 0, 1], [X5 + 1240, LOW + 16, 0, 1], [X5 + 1560, LOW + 16, 0, 1], [X5 + 1840, LOW + 16, 0, 1]],
         "kairos": {
             "scan": [{"x0": 420, "x1": 1060, "gun": 700}, {"x0": 1420, "x1": 2060, "gun": E2 + 300}],
             "spray": [{"x0": X1 + 40, "x1": X2 - 40, "top": LOW}],
             "laser": [[X2 + 330, 0], [X2 + 560, 1], [X2 + 940, 0], [X2 + 1170, 1]], "laser_top": LOW,
             "crates": {"wave": 15, "x0": X5 + 1200, "x1": X5 + 1900, "top": LOW},
             "low": [X6, X7], "checkpoint": 17, "cp_x": X6 - 60,
             "rift": {"waves": [18, 19], "x0": X7, "x1": X8},
             "volt": {"x0": X8, "x1": X9, "top": UP, "waves": [20, 21]},
             "tiles": {"x": DAL, "w": TW, "top": UP}, "solid": SOLID},
         "bars": [[1500, 300], [X5 + 200, LOW + 60], [X8 + 200, UP + 60]],
         "props": [[180, 262, "kairos_jardiniere", ""], [520, 336, "kairos_borne", "can"], [760, 262, "kairos_distributeur", "chicken"], [1220, 340, "kairos_jardiniere", ""], [1560, 264, "kairos_borne", ""], [1900, 338, "kairos_banc", "can"], [2200, 262, "kairos_jardiniere", "chicken"], [2560, 340, "kairos_caisse_labo", ""],
                   [X1 + 160, 264, "kairos_jardiniere", "can"], [X1 + 420, 338, "kairos_bidon", ""], [X1 + 700, 264, "kairos_chariot", "chicken"], [X1 + 1080, 338, "kairos_jardiniere", ""], [X1 + 1320, 264, "kairos_bidon", "can"], [X1 + 1700, 338, "kairos_chariot", ""],
                   [X2 + 140, 338, "kairos_caisse_labo", "chicken"], [X2 + 760, 264, "kairos_borne", ""], [X2 + 1220, 338, "kairos_caisse_labo", "can"], [X3 + 180, 262, "kairos_distributeur", "chicken"], [X3 + 500, 338, "kairos_banc", ""], [X3 + 860, 262, "kairos_borne", "can"],
                   [CARS[0] + 150, LOW + DROP + 12, "kairos_jardiniere", ""], [CARS[0] + 560, LOW + DROP + 12, "kairos_borne", "can"], [CARS[1] + 200, LOW + DROP + 12, "kairos_banc", ""], [CARS[1] + 520, LOW + DROP + 12, "kairos_jardiniere", "chicken"], [CARS[2] + 170, LOW + DROP + 12, "kairos_jardiniere", ""], [CARS[2] + 540, LOW + DROP + 12, "kairos_distributeur", "can"],
                   [X5 + 160, 338, "kairos_bidon", ""], [X5 + 660, 264, "kairos_chariot", "chicken"], [X5 + 1100, 340, "kairos_chariot", ""], [X5 + 1420, 340, "kairos_bidon", "can"], [X5 + 1980, 264, "kairos_distributeur", "chicken"], [X5 + 2120, 338, "kairos_caisse_labo", "can"],
                   [X7 + 220, UP + 18, "kairos_vitrine", "can"], [X7 + 560, UP + 92, "kairos_vitrine", ""], [X7 + 900, UP + 18, "kairos_vitrine", "chicken"], [X7 + 1300, UP + 90, "kairos_vitrine", "reel"], [X7 + 1650, UP + 18, "kairos_borne", ""],
                   [X8 + 160, UP + 90, "kairos_bidon", "chicken"], [X8 + 640, UP + 18, "kairos_bidon", ""], [X8 + 1020, UP + 90, "kairos_caisse_labo", "can"], [X8 + 1500, UP + 18, "kairos_bidon", ""], [X9 - 120, UP + 90, "kairos_caisse_labo", "chicken"],
                   [X10 + 120, UP + 18, "kairos_vitrine", "chicken"], [X10 + 700, UP + 92, "kairos_vitrine", "can"]],
         "wrecks": [], "rat_nests": [],
         "zone_names": {"90_esplanade": "L'ESPLANADE", "91_int_entree": "L'ESPLANADE", "92_int_serre": "LA GRANDE SERRE", "93_int_sas": "LE SAS", "94_int_quai": "LE QUAI", "95_int_vol": "AU-DESSUS DE LA VILLE", "96_int_labo": "LE LABO",
                        "97_int_colonne": "LA COLONNE", "98_int_archives": "LES ARCHIVES DU TEMPS", "99_int_reacteur": "LE RÉACTEUR", "a0_passerelle": "LA PASSERELLE", "a1_int_antichambre": "L'ANTICHAMBRE", "a2_int_pendule": "LA SALLE DU PENDULE"}}
json.dump(level, open(os.path.join(OUT, "level.json"), "w"), indent=1)
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), indent=1, ensure_ascii=False)
json.dump({}, open(os.path.join(OUT, "ambient.json"), "w"))
if os.environ.get("APERCU"): street.resize((W, H)).save(os.environ["APERCU"])
print("ok", W, H, "tranches", ys)
