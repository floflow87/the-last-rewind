"""Le Métro : assemble les images Higgsfield de docs/higgsfield/decor_metro/ en un décor continu.
Hall des guichets -> escalier -> station à deux voies (les rames passent et tuent) -> tunnel -> repaire -> escalier ->
quai aérien -> toit de la rame (elle roule pendant le combat, voir ride.gd) -> dépôt.
Écrit assets/levels/metro/ et les objets metro_* de assets/props/. Unités de jeu ; images en 2 px par unité."""
import json, os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "docs", "higgsfield", "decor_metro")
OBJ = os.path.join(ROOT, "docs", "higgsfield", "objets_metro")
OUT = os.path.join(ROOT, "assets", "levels", "metro")
PROPS = os.path.join(ROOT, "assets", "props")
R = 2
BAND, EDGE = 104, 12
DROP = 16                                   # le toit de la rame est plus bas que le quai
CAR, GAP0, GAP, NCAR = 640, 66, 70, 3        # voitures du toit, vide après le quai, vide entre deux voitures
W, TOPY, H = 8366 + 1440, -140, 660            # la carte couvre y = -140 .. 520
ST, SH = 346, 154                       # station : voie du fond, quai, voie de devant
UP = 126                                # niveau aérien (quai, toit, dépôt)
X1, X2, X3, X4, X5, X6, X7 = 1500, 1800, 3900, 4760, 5500, 5980, 6240
CARS = [X7 + GAP0 + i * (CAR + GAP) for i in range(NCAR)]
X8 = CARS[-1] + CAR
A = dict(x0=0, x1=X1, top=246, h=BAND)
S = dict(x0=X1, x1=X2, top=246, h=BAND, rise=-120)
Q = dict(x0=X2, x1=X3, top=ST, h=SH, cam_dy=52)
B = dict(x0=X3, x1=X5, top=366, h=BAND)
U = dict(x0=X5, x1=X6, top=366, h=BAND, rise=366 - UP)
P = dict(x0=X6, x1=X7, top=UP, h=BAND, cam_dy=20)
T = dict(x0=X7, x1=X8, top=UP + DROP, h=106, cam_dy=44 - DROP, void=True)
D = dict(x0=X8, x1=W, top=UP, h=SH, cam_dy=40)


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


def objects(n, gap=25):
    im = src(n); cols = np.asarray(im.getchannel("A")).max(0) > 60
    xs = np.where(cols)[0]; cut = np.where(np.diff(xs) > gap)[0]
    out = []
    for a, b in zip([xs[0]] + [xs[i + 1] for i in cut], [xs[i] for i in cut] + [xs[-1]]):
        if b - a > 60:
            o = im.crop((a, 0, b + 1, im.height)); out.append(o.crop(o.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox()))
    return out


street = Image.new("RGBA", (W * R, H * R))
def X(x): return round(x * R)
def Y(y): return round((y - TOPY) * R)
def put(im, x, y): street.alpha_composite(im, (X(x), max(0, Y(y))), (0, max(0, -Y(y))))
def foot(im, x, y): put(im, x, y - im.height / R)
dr = ImageDraw.Draw(street)

# ---------------------------------------------------------------- matières
bord = src("21_bord_quai", False)
beton = dim(bord.crop((0, 430, bord.width, 1250)).resize((X(560), X(150)), Image.LANCZOS), 0.5, 0.8)


def ground(n, w, k, sat=1.0, y0=0.0, y1=1.0, h=BAND + 10):
    im = src(n, False); im = im.crop((0, round(im.height * y0), im.width, round(im.height * y1)))
    return dim(im.resize((round(w * R), round(h * R)), Image.LANCZOS), k, sat)


def redresse(n, w=24):
    """carrelage en perspective -> une dalle claire et une dalle grise, à plat : pas de « V » à chaque raccord"""
    im = np.asarray(src(n, False).convert("RGB")).astype(np.float32); h_, w_ = im.shape[:2]
    rng = np.random.default_rng(3); rows = []; y = 0; hh = (BAND + 10) * R; k = 0
    clair, gris = np.array([176, 166, 128.0]), np.array([132, 126, 106.0])
    o = np.zeros((hh, w * R * 48, 3), np.float32)
    while y < hh:                                                # rangées de plus en plus hautes vers l'avant
        th = round(R * (7 + 9 * y / hh)); a, b = y, min(hh, y + th)
        for i in range(48):
            c = (gris if (i * 7 + k * 5) % 11 in (0, 3) else clair) * rng.uniform(0.9, 1.06)
            x = i * w * R; o[a:b, x:x + w * R] = c
            o[a:b, x:x + 2] = c * 1.12; o[a:min(b, a + 1), x:x + w * R] = c * 1.12
            o[a:b, x + w * R - 2:x + w * R] = 52; o[max(a, b - 2):b, x:x + w * R] = 52
            if rng.random() < 0.10:                              # éclats dans la faïence
                q = int(rng.integers(4, 24)); z = int(rng.integers(6, 16)); o[max(a, b - 8):b, x + q:x + q + z] = c * 0.55
        y += th; k += 1
    # l'usure peinte (taches, reflets) vient de l'image
    tex = np.asarray(Image.fromarray(im.astype(np.uint8)).resize((60, 20), Image.BOX).resize((o.shape[1], hh), Image.BICUBIC)).astype(np.float32)
    lum = tex.mean(2, keepdims=True); o *= np.clip(lum / lum.mean(), 0.75, 1.15)
    return Image.fromarray(np.clip(o, 0, 255).astype(np.uint8)).convert("RGBA")


hall = dim(redresse("06_sol_hall"), 0.62, 0.85)
dalle = ground("07_sol_quai", 460, 1.15, 0.9, 0.05, 1)
TRIM = {"fer": ((58, 62, 66), (112, 116, 112), (26, 26, 34)), "or": ((120, 92, 48), (204, 164, 92), (56, 40, 32))}


def edge(x0, x1, y, k, step=48):
    c, hi, lo = TRIM[k]
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y + EDGE) - 1], fill=c + (255,))
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y) + 3], fill=hi + (255,))
    dr.rectangle([X(x0), Y(y + EDGE) - 5, X(x1) - 1, Y(y + EDGE) - 1], fill=lo + (255,))
    for x in range(int(x0), int(x1), step):
        dr.rectangle([X(x), Y(y), X(x) + 1, Y(y + EDGE) - 1], fill=lo + (255,))


def ombre(w, h, a0, c=(6, 6, 12)):
    a = np.zeros((h, w, 4), np.uint8); a[:, :, :3] = c; a[:, :, 3] = np.linspace(a0, 0, h).astype(np.uint8)[:, None]
    return Image.fromarray(a, "RGBA")


def suite(im, w):
    o = Image.new("RGBA", (w, im.height))
    for x in range(0, w, im.width): o.paste(im, (x, 0))
    return o


def floor(tex, x0, x1, top, k, shade=26, rep=tile):
    w = X(x1) - X(x0); t = rep(tex, w); t.alpha_composite(ombre(w, shade * R, 150)); put(t, x0, top - 10); edge(x0, x1, top + BAND, k)


def seuil(x, top, k="fer", w=11, h=BAND + EDGE):
    """barre de seuil en travers du sol : elle annonce le changement de matière"""
    c, hi, lo = TRIM[k]; y0, y1 = Y(top - 2), Y(top + h); xa, xb = X(x - w / 2), X(x + w / 2)
    a = np.zeros((y1 - y0, xb - xa + 28, 4), np.uint8); a[..., :3] = (8, 5, 14)
    r = np.linspace(0, 130, 14).astype(np.uint8); a[:, :14, 3] = r; a[:, -14:, 3] = r[::-1]
    street.alpha_composite(Image.fromarray(a, "RGBA"), (xa - 14, y0))
    dr.rectangle([xa, y0, xb - 1, y1 - 1], fill=c + (255,)); dr.rectangle([xa, y0, xa + 2, y1 - 1], fill=hi + (255,))
    dr.rectangle([xb - 4, y0, xb - 1, y1 - 1], fill=lo + (255,)); dr.rectangle([xa, y1 - 5, xb - 1, y1 - 1], fill=lo + (255,))
    m = (xa + xb) // 2
    for y in range(y0 + 14, y1 - 12, 26):
        dr.ellipse([m - 4, y - 4, m + 3, y + 3], fill=lo + (255,)); dr.ellipse([m - 3, y - 4, m + 1, y], fill=hi + (255,))


acier, faience, banc, signal, barriere = objects("17_objets_quai", 8)
barriere = barriere.crop((0, round(barriere.height * 0.62), round(barriere.width * 0.51), barriere.height)); barriere = barriere.crop(barriere.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox())
halt, sieges, brasero, portique, projo, chevalet = objects("18_objets_depot", 8)


def obj(o, x, h, t, flip=False, k=0.92):
    im = dim(fit(o, h=h), k, 0.95)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    foot(im, x - im.width / R / 2, t + 12)


def pillar(x, base, top, w=46, k=0.85, o=None):
    """pilier qui cache la jonction de deux murs : le fût s'allonge, le chapiteau et le pied non"""
    p = dim(fit(o or acier, w), k, 0.95); h = X(base - top); c0, c1 = round(p.height * 0.25), round(p.height * 0.80)
    q = Image.new("RGBA", (p.width, h)); q.paste(p.crop((0, 0, p.width, c0)), (0, 0)); q.paste(p.crop((0, c1, p.width, p.height)), (0, h - (p.height - c1)))
    q.paste(p.crop((0, c0, p.width, c1)).resize((p.width, h - c0 - (p.height - c1)), Image.LANCZOS), (0, c0))
    put(q, x - w / 2, top)


def room(n, x, w, base, h=252, k=0.9, flip=False, ybot=1.0):
    im = src(n, False); im = im.crop((0, 0, im.width, round(im.height * ybot))); im = dim(fit(im, h=h), k, 0.95)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    put(im.crop((0, 0, min(im.width, X(w)), im.height)), x, base + 4 - h)
    return im.width / R


def salle(noms, x0, x1, base, **kw):
    """salles bout à bout jusqu'à x1 ; renvoie les jonctions"""
    x, i, j = x0, 0, []
    while x < x1 - 1:
        n, f = noms[i % len(noms)]; x += room(n, x, x1 - x, base, flip=f, **kw); i += 1
        if x < x1: j.append(x)
    return j


def steps(z, n, tex, under, k="fer"):
    """escalier en travers de la bande : marches larges, nez clair, ombre de la marche voisine"""
    sw = (z["x1"] - z["x0"]) / n; full = X(z["x1"] - z["x0"]); pv = tile(tex, full); un = tile(under, full); c, hi, lo = TRIM[k]; up = z["rise"] > 0
    for i in range(n):
        x0 = z["x0"] + i * sw; t = z["top"] - z["rise"] * (i + 0.5) / n; xa, xb = X(x0), X(x0 + sw); a = xa - X(z["x0"]); b = xb - X(z["x0"])
        for q in range(0, 4): put((un if q % 2 == 0 else un.transpose(Image.FLIP_TOP_BOTTOM)).crop((a, 0, b, un.height)), x0, t + BAND + q * 150)
        put(pv.crop((a, 0, b, pv.height)), x0, t - 10)
        dr.rectangle([xa, Y(t + BAND), xb - 1, Y(t + BAND + EDGE) - 1], fill=c + (255,)); dr.rectangle([xa, Y(t + BAND), xb - 1, Y(t + BAND) + 3], fill=hi + (255,))
        dr.rectangle([xa, Y(t + BAND + EDGE) - 5, xb - 1, Y(t + BAND + EDGE) - 1], fill=lo + (255,))
        g = np.zeros((X(BAND + 10 + EDGE), xb - xa, 4), np.uint8); g[:, :, :3] = (10, 8, 18)
        r = np.linspace(110, 0, xb - xa).astype(np.uint8); g[:, :, 3] = r[::-1] if up else r
        g[:20, :, 3] = np.maximum(g[:20, :, 3], np.linspace(160, 0, 20).astype(np.uint8)[:, None])
        if up: g[:, :3] = (232, 196, 96, 170)
        else: g[:, -3:] = (232, 196, 96, 170)
        put(Image.fromarray(g, "RGBA"), x0, t - 10)


def murs(x0, x1, y0, y1, k=1.0):
    """grand mur de faïence nue : carreaux de 9 unités, frise tous les 150, crasse diffuse (aucun motif en miroir)"""
    w, h = X(x1 - x0), X(y1 - y0); rng = np.random.default_rng(int(x0)); c = 9 * R; nx, ny = w // c + 1, h // c + 1
    base = np.array([150, 143, 116.0]) * k; o = np.zeros((ny * c, nx * c, 3), np.float32)
    for j in range(ny):
        fr = (ny - j) % 17 in (0, 1)
        for i in range(nx):
            col = (np.array([34, 92, 94.0]) * k if (i % 4) else np.array([92, 44, 66.0]) * k) if fr else base * (0.5 if rng.random() < 0.018 else rng.uniform(0.9, 1.05))
            o[j * c:j * c + c, i * c:i * c + c] = col; o[j * c:j * c + 1, i * c:i * c + c] *= 1.14; o[j * c:j * c + c, i * c:i * c + 1] *= 1.14
            o[j * c + c - 2:j * c + c, i * c:i * c + c] *= 0.6; o[j * c:j * c + c, i * c + c - 2:i * c + c] *= 0.6
    o = o[-h:, :w]; g = Image.fromarray(rng.uniform(150, 255, (max(2, h // 90), max(2, w // 60))).astype(np.uint8)).resize((w, h), Image.BICUBIC)
    o *= (np.asarray(g).astype(np.float32) / 235)[..., None]
    put(Image.fromarray(np.clip(o, 0, 255).astype(np.uint8)).convert("RGBA"), x0, y0)


# ---------------------------------------------------------------- hall et escalier
put(tile(beton, X(X2)), 0, 246 + BAND + EDGE)
jh = salle([("01_guichet", False), ("02_tourniquets", False)], 0, X1, 246)
floor(hall, 0, X1, 246, "fer", rep=suite)
murs(X1, X2, -20, 380)
q_ = src("03_quai_mur", False); af = q_.crop((1366, 510, 1702, 1020)); m_ = Image.new("L", af.size, 0); dm = ImageDraw.Draw(m_)
dm.rounded_rectangle([4, 4, af.width - 5, af.height + 60], 120, fill=255); af.putalpha(m_); af = dim(fit(af, w=66), 0.85, 0.9)
for x, y in ((1560, 130), (1690, 190)): put(af, x, y)
steps(S, 12, dalle, beton)

# ---------------------------------------------------------------- station : voie du fond, quai, voie de devant
murs(X2, X3, -20, 120, 0.45)                                      # sous terre : jamais de ciel au-dessus de la charpente
js = salle([("03_quai_mur", False), ("03_quai_mur", True)], X2, X3, ST, ybot=0.955)
wq = X(X3 - X2)
voie = src("08_voie", False)
arr = dim(voie.crop((0, 200, voie.width, 1130)).resize((X(330), X(44)), Image.LANCZOS), 0.8, 0.9)
dev = dim(voie.crop((0, 60, voie.width, 1250)).resize((X(430), X(64)), Image.LANCZOS), 0.92, 0.95)
put(tile(arr, wq), X2, ST - 2); put(ombre(wq, X(16), 170), X2, ST - 2)
jaune = bord.crop((0, 80, bord.width, 250)); pierre = bord.crop((0, 250, bord.width, 440))
kw = 560
put(tile(dalle, wq), X2, ST + 34)
put(tile(dim(jaune.resize((X(kw), X(7)), Image.LANCZOS), 0.72), wq), X2, ST + 38)      # bande jaune du fond, plus fine
dr.rectangle([X(X2), Y(ST + 36), X(X3) - 1, Y(ST + 38) - 1], fill=(150, 142, 120, 255))
yq = ST + 104
put(tile(dev, wq), X2, yq + 24)
put(tile(dim(jaune.resize((X(kw), X(12)), Image.LANCZOS), 0.92), wq), X2, yq)
put(tile(dim(pierre.resize((X(kw), X(14)), Image.LANCZOS), 0.95), wq), X2, yq + 12)
put(ombre(wq, X(12), 190), X2, yq + 26)
for x, d in ((X2, 1), (X3, -1)):                                 # les voies s'enfoncent dans le noir du tunnel
    n = X(90); g = np.zeros((X(120), n, 4), np.uint8); g[..., :3] = (5, 5, 10); r = (np.linspace(1, 0, n) ** 0.8 * 250).astype(np.uint8)
    g[..., 3] = r if d > 0 else r[::-1]; im = Image.fromarray(g, "RGBA"); xx = x if d > 0 else x - 90
    put(im.crop((0, 0, n, X(38))), xx, ST - 2); put(im.crop((0, 0, n, X(520 - yq - 26))), xx, yq + 26)

# ---------------------------------------------------------------- tunnel et repaire
put(tile(beton, X(X5 - X3)), X3, 366 + BAND + EDGE)
murs(X3, X5, -20, 130, 0.45)
jt = salle([("04_tunnel", False), ("04_tunnel", True)], X3, X4, 366); jr = salle([("23_repaire", False), ("23_repaire", True)], X4, X5, 366)
floor(dalle, X3, X5, 366, "fer")

# ---------------------------------------------------------------- escalier vers le quai aérien
murs(X5, X6, TOPY, 380, 0.85)
for x, y in ((5560, 215), (5690, 130), (5820, 45)): put(af, x, y)
steps(U, 18, dalle, beton)
via = src("16_viaduc"); via = dim(fit(via, w=560), 0.85, 0.95)
rail_h = 0.30                                                     # garde-corps, lanternes et tablier du viaduc
put(tile(beton, X(X7 - X6)), X6, UP + BAND + EDGE); put(tile(beton, X(X7 - X6)), X6, UP + BAND + EDGE + 150); put(tile(beton, X(X7 - X6)), X6, UP + BAND + EDGE + 300)
gc = via.crop((0, 0, via.width, round(via.height * rail_h))); put(tile(gc, X(X7 - X6)), X6, UP + 8 - gc.height / R)
floor(dalle, X6, X7, UP, "fer")

# ---------------------------------------------------------------- toits des deux voitures
toit = src("15_toit"); k_ = 640 / toit.width * R; toit = dim(toit.resize((X(640), round(toit.height * k_)), Image.LANCZOS), 0.95)
print("toit", toit.height / R, "surface", round(472 * 640 / 2492))
for i, x in enumerate(CARS):                                       # entre deux voitures : rien, on voit la voie défiler (ride.gd)
    put(toit if i % 2 == 0 else toit.transpose(Image.FLIP_LEFT_RIGHT), x, UP + DROP - 8)

# ---------------------------------------------------------------- dépôt
jd = salle([("05_depot", True), ("05_depot", False)], X8, W, UP, h=262)
sd = ground("09_sol_depot", 380, 1.12, 0.95, 0.03, 0.97, SH + 4)
wd = X(W - X8); t_ = tile(sd, wd); t_.alpha_composite(ombre(wd, X(24), 150)); put(t_, X8, UP - 4)
put(tile(beton, wd), X8, UP + SH)

# ---------------------------------------------------------------- piliers, seuils, mobilier
for x in jh: pillar(x, 256, -20, 40, 0.8, faience)
pillar(X1, 258, -20, 40, 0.8, faience); pillar(X2, ST + 34, 60, 54)
for x in js: pillar(x, ST + 6, 80, 34, 0.7)
pillar(X3, ST + 34, 60, 54)
for x in jt + [X4] + jr: pillar(x, 378, 100, 40, 0.75)
pillar(X5, 378, 60, 40, 0.8); pillar(X6 + 4, UP + 12, TOPY, 44, 0.8)
pillar(X8 + 10, UP + 10, TOPY, 54, 0.8)
for x in jd: pillar(x, UP + 8, TOPY, 38, 0.6)
seuil(X1, 246, "or"); seuil(X2, 366, "or", h=BAND - 12); seuil(X3, 366, "or"); seuil(X4, 366); seuil(X5, 366); seuil(X6, UP); seuil(X7 - 5, UP); seuil(X8, UP, "or", h=SH)
for x, f in ((250, False), (860, True), (1380, False)): obj(banc, x, 44, 246, f)
obj(barriere, 1130, 46, 246); obj(chevalet, 4080, 40, 366); obj(signal, 4330, 118, 366); obj(sieges, 4860, 60, 366); obj(halt, 5200, 34, 366)
obj(sieges, 5330, 60, 366, True); obj(barriere, 5440, 46, 366); obj(signal, 6190, 112, UP)
obj(portique, X8 + 180, 118, UP); obj(projo, X8 + 500, 110, UP); obj(halt, X8 + 660, 34, UP)

# ---------------------------------------------------------------- calques et rames
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.endswith((".png", ".import")): os.remove(os.path.join(OUT, f))
CH = 1120 * R
jobs = [(street.crop((i * CH, 0, (i + 1) * CH, H * R)), "street_%d" % i) for i in range(-(-W * R // CH))]
sky = src("10_ciel", False); sky = dim(sky.resize((round(sky.width * 860 / sky.height), 860), Image.LANCZOS), 0.95)
jobs.append((tile(sky, round(((W - 640) * 0.02 + 640) * R) + 8), "sky_0"))
bouts = []


def boucle(im):
    """image + son miroir : défile sans fin"""
    return tile(im, im.width * 2)


hor = dim(fit(src("11_horizon"), w=760), 0.8, 0.9); imm = dim(fit(src("12_immeubles"), w=700), 0.78, 0.9)
jobs += [(boucle(hor), "ride_horizon"), (boucle(imm), "ride_immeubles"), (gc, "ride_viaduc"), (boucle(dim(voie.crop((0, 60, voie.width, 1250)).resize((X(430), X(64)), Image.LANCZOS), 0.8, 0.9)), "ride_voie")]
# le tunnel que la rame traverse : la salle voûtée du niveau, qui défile, et sa bouche en béton
tun = src("04_tunnel", False); tun = dim(fit(tun.crop((0, 0, tun.width, round(tun.height * 0.965))), h=256), 0.92, 0.95)
bouche = tile(dim(beton, 1.35), X(64)).resize((X(64), X(256)), Image.LANCZOS); bd_ = ImageDraw.Draw(bouche)
for y_ in range(0, X(256), X(32)):                                  # assises de pierre
    bd_.rectangle([0, y_, bouche.width, y_ + 2], fill=(12, 11, 16, 255)); bd_.rectangle([0, y_ + 3, bouche.width, y_ + 4], fill=(112, 104, 94, 255))
for y_ in range(-X(20), X(256), X(20)):                             # arête rayée
    bd_.polygon([(0, y_ + X(10)), (X(10), y_), (X(10), y_ + X(10)), (0, y_ + X(20))], fill=(186, 140, 38, 255))
for x_ in (0, X(10), bouche.width - 3): bd_.rectangle([x_, 0, x_ + 2, bouche.height], fill=(10, 9, 14, 255))
jobs += [(boucle(tun), "ride_tunnel"), (bouche, "ride_bouche")]
# barrière du bout du quai, vue de biais : elle barre le passage sur toute la profondeur, en tranches triées avec les personnages
# (BP tranches, BD : profondeur couverte, BH : hauteur, BS : décalage en x du fond vers l'avant)
BP, BD, BH = 6, 112, 46; lw = round(X(BD) * 0.62)
pan = Image.new("RGBA", (lw, X(BH))); pd = ImageDraw.Draw(pan)
for y0_, h_ in ((X(2), X(11)), (X(20), X(9))):                       # deux lisses rayées jaune et noir
    pd.rectangle([0, y0_, lw, y0_ + h_], fill=(196, 146, 34, 255))
    for x_ in range(-X(12), lw, X(17)):
        pd.polygon([(x_, y0_ + h_), (x_ + X(8), y0_ + h_), (x_ + X(8) + h_, y0_), (x_ + h_, y0_)], fill=(24, 22, 26, 255))
    pd.rectangle([0, y0_, lw, y0_ + 2], fill=(236, 200, 96, 255)); pd.rectangle([0, y0_ + h_ - 2, lw, y0_ + h_], fill=(70, 48, 20, 255))
    pd.rectangle([0, y0_ - 2, lw, y0_ - 1], fill=(10, 9, 14, 255)); pd.rectangle([0, y0_ + h_ + 1, lw, y0_ + h_ + 2], fill=(10, 9, 14, 255))
for q in range(BP // 2 + 1):                                        # poteaux d'acier
    x_ = min(lw - X(5), q * lw * 2 // BP)
    pd.rectangle([x_, 0, x_ + X(5), X(BH)], fill=(10, 9, 14, 255)); pd.rectangle([x_ + 2, 2, x_ + X(5) - 2, X(BH)], fill=(58, 78, 82, 255)); pd.rectangle([x_ + 2, 2, x_ + 4, X(BH)], fill=(112, 140, 142, 255))
pa = np.asarray(pan)
for i in range(BP):
    n = lw // BP; o = np.zeros((X(BH) + X(BD) // BP + 2, n, 4), np.uint8)
    for u in range(n):
        d_ = round(u * X(BD) / BP / n); o[d_:d_ + X(BH), u] = pa[:, i * n + u]
    jobs.append((Image.fromarray(o, "RGBA"), "barriere_%d" % i))
BS = lw / R
car, tete = fit(src("13_rame"), h=140), fit(src("14_rame_tete"), h=136)
jobs += [(car, "rame"), (tete, "rame_tete"), (dim(fit(acier, h=190), 0.95), "poteau"), (fit(signal, h=112), "signal")]
with ThreadPoolExecutor(4) as ex:
    list(ex.map(lambda j: j[0].save(os.path.join(OUT, j[1] + ".png")), jobs))
print("rame", car.width / R, "tête", tete.width / R, "garde-corps", gc.height / R, "escaliers", hor.height / R, imm.height / R)

# ---------------------------------------------------------------- objets cassables et obstacles (assets/props)
for n, h in (("distributeur", 88), ("poubelle", 42), ("radio", 66), ("tourniquet", 54), ("banc_tag", 48), ("banc_sieges", 43), ("banc_journal", 45)):
    dim(fit(src(n, True, OBJ), h=h, r=3), 1.3 if "banc" in n else 1.0).save(os.path.join(PROPS, "metro_%s.png" % n))
fit(src("20_draisine", True, OBJ), w=196, r=2.5).save(os.path.join(PROPS, "metro_draisine.png"))
f = Image.open(os.path.join(OBJ, "19_epave.webp")).convert("RGBA"); o = Image.open(os.path.join(OBJ, "19_epave_ouverte.webp")).convert("RGBA").resize((2720, 1536))
o = o.crop((0, 0, f.width, f.height)); al = np.asarray(f.getchannel("A")); bb = Image.fromarray((al > 100).astype(np.uint8) * 255).getbbox()
# la porte ouverte est reprise dans l'image fermée : même cadrage, donc même silhouette
gf, go = (np.asarray(q.convert("L")).astype(np.float32) for q in (f, o)); m = al > 200; best = (1e18, 0)
for dy in range(-24, 25, 2):
    e = np.abs(np.roll(go, dy, 0) - gf)[bb[1] + 60:bb[1] + 500, bb[0] + 60:bb[0] + 900].mean()
    best = min(best, (e, dy))
print("épave : décalage", best); a = np.asarray(f).copy(); ob = np.roll(np.asarray(o), best[1], 0)
cx = (bb[0] + bb[2]) // 2; px0, px1, py0, py1 = cx - 262, cx + 262, bb[1] + 170, bb[3] - 14
a[py0:py1, px0:px1, :3] = ob[py0:py1, px0:px1, :3]
for q, nm in ((f, "closed"), (Image.fromarray(a), "open")):
    fit(q.crop(bb), h=122, r=2.5).save(os.path.join(PROPS, "metro_epave_%s.png" % nm))

names = [("90_int_hall", 0, X1), ("91_int_escalier", X1, X2 - X1), ("92_int_quais", X2, X3 - X2), ("93_int_tunnel", X3, X4 - X3), ("94_int_repaire", X4, X5 - X4),
         ("95_int_montee", X5, X6 - X5), ("96_aerien", X6, X7 - X6), ("97_int_toit", X7, X8 - X7), ("98_int_depot", X8, W - X8)]
level = {"level_w": W, "floor_y": 236, "res": R, "street_y": TOPY, "chunks": {"sky": 1, "street": -(-W * R // CH), "ground": 0},
         "zones": [{"name": a_, "x": b_, "w": c_} for a_, b_, c_ in names], "layers": [["sky", 0.02, -10]]}
FAR, NEAR = ST + 36, yq + 8
world = {"music": "map1", "no_rats": True, "void_text": "SOUS LE MÉTRO !", "cell_tex": "metro_epave", "cell_h": 20, "cell_kinds": ["batter", "roller", "chains"],
         "regions": [A, S, Q, B, U, P, T, D], "interiors": [[0, W]],
         "tracks": [{"x0": X2 + 6, "x1": X3 - 6, "y0": ST, "y1": FAR, "base": ST + 38, "dir": -1, "every": 620, "first": 200},
                    {"x0": X2 + 6, "x1": X3 - 6, "y0": NEAR, "y1": ST + SH + 1, "base": ST + SH + 10, "dir": 1, "every": 620, "first": 480},
                    {"x0": X8 + 12, "x1": W + 40, "y0": UP, "y1": UP + 46, "base": UP + 48, "dir": -1, "every": 760, "first": 300},
                    {"x0": X8 + 12, "x1": W + 40, "y0": UP + 102, "y1": UP + SH + 1, "base": UP + SH + 8, "dir": 1, "every": 760, "first": 660}],
         "posts": [[x, ST + 44, "poteau"] for x in (2010, 2480, 3180, 3650)] + [[x, ST + 42, "signal"] for x in (2240, 3420)]
         + [[X7 - 8 - BS + BS * (i + 0.5) / BP, UP - 6 + BD * (i + 1) / BP, "barriere_%d" % i] for i in range(BP)],
         "ride": {"x0": CARS[0], "x1": X8, "top": UP + DROP, "via": UP, "tunnel": 8, "from": 7, "to": 9, "gate": X7 - 8 - BS, "gate_w": BS, "gaps": [[X7, CARS[0]]] + [[x + CAR, x + CAR + GAP] for x in CARS[:-1]]},
         "waves": [{"trigger": 380, "list": ["batter", "thief", "batter"]},
                   {"trigger": 1050, "list": ["batter", "roller", "batter", "knife"]},
                   {"trigger": 2180, "list": ["batter", "roller", "batter"]},
                   {"trigger": 2800, "list": ["chains", "batter", "roller"]},
                   {"trigger": 3480, "list": ["roller", "batter", "chains", "roller"]},
                   {"trigger": 4260, "list": ["batter", "roller", "batter", "chains"]},
                   {"trigger": 5060, "list": ["chains", "roller", "batter", "roller"]},
                   {"trigger": CARS[0] + 262, "list": ["batter", "roller", "batter", "roller"]},
                   {"trigger": CARS[1] - 100, "lock": CARS[1] - GAP // 2 - 320, "list": ["roller", "batter", "chains", "batter", "roller"]},
                   {"trigger": CARS[2] - 100, "lock": CARS[2] - GAP // 2 - 320, "list": ["batter", "roller", "roller", "chains", "batter"]},
                   {"trigger": X8 + 280, "list": ["chains", "batter", "roller", "chains"]},
                   {"trigger": X8 + 1000, "list": ["rail"]}],
         "bars": [[900, 300], [3300, 430], [X8 + 120, UP + 80]],
         "props": [[2110, 397, "metro_banc_journal", ""], [2360, 397, "metro_banc_sieges", ""], [2720, 397, "metro_banc_tag", "can"], [2870, 397, "metro_banc_journal", ""],
                   [3300, 397, "metro_banc_sieges", "chicken"], [3530, 397, "metro_banc_tag", ""], [3840, 397, "metro_banc_journal", ""], [6128, UP + 18, "metro_banc_sieges", ""],
                   [180, 262, "metro_distributeur", "chicken"], [420, 340, "metro_poubelle", ""], [560, 262, "metro_poubelle", "can"], [700, 264, "metro_tourniquet", ""],
                   [752, 264, "metro_tourniquet", ""], [804, 264, "metro_tourniquet", ""], [980, 336, "metro_radio", ""], [1230, 262, "metro_distributeur", "can"], [1420, 340, "metro_poubelle", "chicken"],
                   [1960, 400, "metro_distributeur", ""], [2360, 444, "metro_poubelle", "can"], [2600, 398, "metro_radio", ""], [2960, 442, "metro_poubelle", ""], [3080, 398, "metro_distributeur", "chicken"], [3560, 442, "metro_radio", "can"], [3760, 398, "metro_poubelle", ""],
                   [4020, 456, "metro_poubelle", ""], [4660, 384, "metro_distributeur", "chicken"], [4920, 456, "metro_radio", "can"], [5120, 384, "metro_radio", ""], [5300, 456, "metro_poubelle", "reel"], [5420, 456, "metro_radio", ""],
                   [6060, UP + 18, "metro_distributeur", "can"], [6150, UP + 90, "metro_poubelle", "chicken"],
                   [X8 + 120, UP + 66, "metro_radio", ""], [X8 + 440, UP + 64, "metro_poubelle", "chicken"], [X8 + 740, UP + 60, "metro_radio", "can"], [X8 + 900, UP + 84, "metro_poubelle", ""], [X8 + 1360, UP + 62, "metro_poubelle", "chicken"]],
         "wrecks": [[4180, 420, "metro_draisine", False, 0.0, 0.0]],
         "cells": [[4480, 384, 0, 3]], "rat_nests": [[1650, 330], [4100, 440], [4700, 450]],
         "zone_names": {"90_int_hall": "LE HALL DES GUICHETS", "91_int_escalier": "LA DESCENTE", "92_int_quais": "LES QUAIS", "93_int_tunnel": "LE TUNNEL", "94_int_repaire": "LE REPAIRE DES GANGS",
                        "95_int_montee": "LA SORTIE", "96_aerien": "LE QUAI AÉRIEN", "97_int_toit": "SUR LE TOIT DU MÉTRO", "98_int_depot": "LE DÉPÔT"}}
json.dump(level, open(os.path.join(OUT, "level.json"), "w"), indent=1)
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), indent=1, ensure_ascii=False)
json.dump({}, open(os.path.join(OUT, "ambient.json"), "w"))
if os.environ.get("APERCU"): street.resize((W, H)).save(os.environ["APERCU"])
print("ok", W, H)
