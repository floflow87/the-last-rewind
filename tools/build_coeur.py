"""Le Cœur (monde 8) : assemble les images Higgsfield de docs/higgsfield/decor_coeur/ en un décor continu.
Paladium -> écran crevé -> film muet -> pellicule au-dessus du vide -> atelier -> grand engrenage -> souvenir -> salle du Monteur ->
ville renversée -> puits du balancier (rampe) -> antichambre -> Cœur. Écrit assets/levels/coeur/. Unités de jeu ; images en 2 px par unité.
Les objets cassables viennent de tools/build_coeur_props.py. APERCU=fichier.png : image du niveau entier."""
import json, os
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "docs", "higgsfield", "decor_coeur")
OBJ = os.path.join(ROOT, "docs", "higgsfield", "objets_coeur")
OUT = os.path.join(ROOT, "assets", "levels", "coeur")
Image.MAX_IMAGE_PIXELS = None
R, BAND, EDGE, WALL = 2, 104, 12, 262
LOW, RISE = 246, 300
UP = LOW - RISE
TOPY, H = UP - 270, 520 - (UP - 270)


def src(n, d=SRC, crop=False):
    im = Image.open(os.path.join(d, n + ".webp")).convert("RGBA")
    return im.crop(im.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox()) if crop else im


def fit(im, w=None, h=None, r=R):
    if w is None: w = h * im.width / im.height
    if h is None: h = w * im.height / im.width
    return im.resize((round(w * r), round(h * r)), Image.LANCZOS)


def dim(im, k, sat=1.0):
    a = im.getchannel("A")
    im = ImageEnhance.Brightness(ImageEnhance.Color(im.convert("RGB")).enhance(sat)).enhance(k).convert("RGBA"); im.putalpha(a)
    return im


def flip(im): return im.transpose(Image.FLIP_LEFT_RIGHT)


def tile(im, w):
    o = Image.new("RGBA", (w, im.height)); x = k = 0
    while x < w: o.paste(im if k % 2 == 0 else flip(im), (x, 0)); x += im.width; k += 1
    return o


# ---------------------------------------------------------------- murs : (bas du mur dans l'image, clarté)
MURS = {"01_paladium": (0.985, 0.85), "02_ecran_creve": (0.985, 0.95), "02_ecran_creve_b": (0.985, 0.85), "03_film_muet": (0.905, 0.95), "03_film_muet_b": (0.925, 0.9),
        "04_atelier": (0.96, 0.9), "04_atelier_b": (0.955, 0.9), "05_engrenages": (0.905, 0.72), "05_engrenages_b": (0.96, 0.72), "06_souvenir": (0.95, 1.0),
        "07_ville_renversee": (0.985, 0.95), "07_ville_renversee_b": (0.985, 0.9), "08_puits": (0.94, 0.72), "08_puits_b": (0.945, 0.72), "09_salle_coeur": (0.93, 0.8), "09_salle_coeur_b": (0.93, 0.9)}
wall = {}
for n, (y, k) in MURS.items():
    im = src(n); wall[n] = dim(fit(im.crop((0, 0, im.width, round(im.height * y))), h=WALL), k)
wall["02_ecran_creve_b"] = wall["02_ecran_creve_b"].resize((640 * R, WALL * R), Image.LANCZOS)
LW = {n: im.width // R for n, im in wall.items()}
RUB = 900                                                          # une longueur de pellicule
SEQ = {"pala": [("01_paladium", 0), ("01_paladium", 1), ("02_ecran_creve", 0)],
       "muet": [("03_film_muet", 0), ("03_film_muet", 1), ("03_film_muet_b", 0), ("03_film_muet_b", 1)],
       "atelier": [("04_atelier", 0), ("04_atelier_b", 0), ("04_atelier_b", 1), ("04_atelier", 1)],
       "roues": [("05_engrenages", 0), ("05_engrenages_b", 0), ("05_engrenages_b", 1), ("05_engrenages", 1)],
       "souv": [("06_souvenir", 0)], "mont": [("02_ecran_creve_b", 0)],
       "ville": [("07_ville_renversee", 0), ("07_ville_renversee", 1), ("07_ville_renversee_b", 0), ("07_ville_renversee_b", 1)],
       "anti": [("09_salle_coeur_b", 0)], "coeur": [("09_salle_coeur", 0)]}
Z = {}; x = 0
for n in ("pala", "muet", "film", "atelier", "roues", "souv", "mont", "ville", "puits", "anti", "coeur"):
    w = RUB * 2 + 60 if n == "film" else 2400 if n == "puits" else sum(LW[a] for a, _ in SEQ[n])
    Z[n] = (x, x + w); x += w
W = x
print("zones", Z, W)

street = Image.new("RGBA", (W * R, H * R)); dr = ImageDraw.Draw(street)
def X(v): return round(v * R)
def Y(v): return round((v - TOPY) * R)
def put(im, x, y): street.alpha_composite(im, (X(x), max(0, Y(y))), (0, max(0, -Y(y))))


def ombre(w, h, a0, c=(6, 4, 8)):
    a = np.zeros((h, w, 4), np.uint8); a[..., :3] = c; a[..., 3] = np.linspace(a0, 0, h).astype(np.uint8)[:, None]
    return Image.fromarray(a, "RGBA")


TRIM = {"bois": ((78, 44, 34), (150, 96, 62), (30, 16, 16)), "laiton": ((126, 88, 42), (214, 162, 84), (50, 32, 20)), "gris": ((92, 92, 92), (172, 172, 172), (34, 34, 34)), "pierre": ((118, 104, 92), (186, 170, 150), (46, 38, 36))}


def edge(im, k, w):
    c, hi, lo = TRIM[k]; d = ImageDraw.Draw(im); y = X(BAND + 10)
    d.rectangle([0, y, w, y + X(EDGE) - 1], fill=c + (255,)); d.rectangle([0, y, w, y + 3], fill=hi + (255,)); d.rectangle([0, y + X(EDGE) - 6, w, y + X(EDGE) - 1], fill=lo + (255,))
    for q in range(0, w, X(48)): d.rectangle([q, y, q + 1, y + X(EDGE) - 1], fill=lo + (255,)); d.ellipse([q + X(24) - 3, y + 7, q + X(24) + 3, y + 13], fill=hi + (255,))


def plancher(n, w, k, tw, light, y0=0.03, y1=0.97, sat=1.0):
    im = src(n); im = im.crop((0, round(im.height * y0), im.width, round(im.height * y1)))
    im = dim(im.resize((X(tw), X(BAND + 10)), Image.LANCZOS), light, sat)
    o = Image.new("RGBA", (X(w), X(BAND + 10 + EDGE))); o.paste(tile(im, X(w)), (0, 0)); o.alpha_composite(ombre(X(w), X(26), 170)); edge(o, k, X(w))
    return o


def sol(n, z, top, *a, **kw):
    x0, x1 = z; put(plancher(n, x1 - x0, *a, **kw), x0, top - 10)
    dr.rectangle([X(x0), Y(top + BAND + EDGE), X(x1) - 1, H * R], fill=(10, 7, 10, 255))


def murs(z, base):
    x = Z[z][0]; j = []
    for n, f in SEQ[z]:
        im = wall[n]; put(flip(im) if f else im, x, base + 4 - WALL); x += LW[n]; j.append((x, n))
    # un pilier là où deux images différentes se touchent ; en miroir, le raccord est déjà exact
    return [a[0] for a, b in zip(j, j[1:]) if a[1] != b[1]]


PIL = {"bois": dim(src("01_paladium").crop((1112, 0, 1290, 1290)), 0.95), "fer": dim(src("08_puits").crop((1460, 0, 1590, 1205)), 1.0), "gris": dim(src("08_puits").crop((1460, 0, 1590, 1205)), 0.9, 0.0),
       "pierre": dim(src("09_salle_coeur").crop((520, 170, 665, 1180)), 0.95)}


def pillar(x, base, k, w=40, h=WALL + 8):
    p = PIL[k].resize((X(w), X(h)), Image.LANCZOS); g = np.zeros((p.height, p.width + 24, 4), np.uint8)
    r = np.linspace(0, 130, 12).astype(np.uint8); g[:, :12, 3] = r; g[:, -12:, 3] = r[::-1]; s = Image.fromarray(g, "RGBA"); s.paste(p, (12, 0)); put(s, x - w / 2 - 6, base + 10 - h)


def seuil(x, top, k, w=12):
    """barre de seuil en travers du sol : elle annonce le changement de salle"""
    c, hi, lo = TRIM[k]; y0, y1 = Y(top - 2), Y(top + BAND + EDGE); xa, xb = X(x - w / 2), X(x + w / 2)
    a = np.zeros((y1 - y0, xb - xa + 28, 4), np.uint8); r = np.linspace(0, 130, 14).astype(np.uint8); a[:, :14, 3] = r; a[:, -14:, 3] = r[::-1]
    street.alpha_composite(Image.fromarray(a, "RGBA"), (max(0, xa - 14), y0))
    dr.rectangle([xa, y0, xb - 1, y1 - 1], fill=c + (255,)); dr.rectangle([xa, y0, xa + 3, y1 - 1], fill=hi + (255,)); dr.rectangle([xb - 4, y0, xb - 1, y1 - 1], fill=lo + (255,)); dr.rectangle([xa, y1 - 5, xb - 1, y1 - 1], fill=lo + (255,))
    for y in range(y0 + 16, y1 - 12, 36): dr.ellipse([(xa + xb) // 2 - 3, y, (xa + xb) // 2 + 3, y + 6], fill=hi + (255,))


# ---------------------------------------------------------------- les salles de plain-pied
for z, n, tw, k, light, sat in (("pala", "12_sol_bois", 640, "bois", 1.25, 1.0), ("muet", "14_sol_paves", 620, "gris", 0.62, 0.0), ("atelier", "12_sol_bois", 640, "laiton", 1.05, 0.75), ("roues", "13_sol_laiton", 640, "laiton", 0.8, 1.0),
                                ("souv", "12_sol_bois", 640, "bois", 1.45, 1.1), ("mont", "12_sol_bois", 640, "bois", 1.25, 1.0), ("ville", "14_sol_paves", 620, "pierre", 0.62, 0.0), ("anti", "13_sol_laiton", 640, "laiton", 0.9, 1.0), ("coeur", "13_sol_laiton", 640, "laiton", 0.95, 1.0)):
    top = UP if z in ("anti", "coeur") else LOW
    sol(n, Z[z], top, k, tw, light, sat=sat)
    for x in murs(z, top): pillar(x, top, {"pala": "bois", "muet": "gris"}.get(z, "fer"))
# teinte chaude sur les pavés de la ville renversée : ce ne sont plus ceux du film
q = street.crop((X(Z["ville"][0]), Y(LOW - 10), X(Z["ville"][1]), Y(LOW + BAND))); a = np.asarray(q).astype(np.float32).copy(); a[..., :3] *= (1.12, 0.98, 0.9); street.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA"), (X(Z["ville"][0]), Y(LOW - 10)))

# ---------------------------------------------------------------- la pellicule : le plancher peint, étiré à la bande de jeu
ru = src("11_ruban"); fx0, fx1 = Z["film"]; T0, T1, T2 = 485, 876, 976      # haut du ruban, bord avant, bas de la poutre
strip = Image.new("RGBA", (X(RUB), X(BAND + 14 + 34)))
strip.paste(ru.crop((0, T0, ru.width, T1)).resize((X(RUB), X(BAND + 14)), Image.LANCZOS), (0, 0)); strip.paste(ru.crop((0, T1, ru.width, T2)).resize((X(RUB), X(34)), Image.LANCZOS), (0, X(BAND + 14)))
strip = dim(strip, 0.92); put(tile(strip, X(fx1 - fx0)), fx0, LOW - 8)
# les images du film, en unités : quadrilatères [haut gauche, haut droite, bas droite, bas gauche] dans la demi-image 1530 × 250
CADRES = [(160, 387, 365, 126), (402, 630, 628, 384), (648, 886, 888, 645), (900, 1126, 1145, 905), (1143, 1375, 1400, 1160)]
yh = lambda y: LOW - 8 + (y - 7.5) / 195.5 * (BAND + 14)
HOLES = []
for i in range(2):
    for c in (0, 2, 4):
        q = [v / 1530 * RUB for v in CADRES[c]]
        if i % 2: q = [RUB - q[1], RUB - q[0], RUB - q[3], RUB - q[2]]
        HOLES.append([round(fx0 + i * RUB + v, 1) for v in q])
HY = [round(yh(52), 1), round(yh(167), 1)]

# ---------------------------------------------------------------- le puits : un grand mur, une rampe qui le longe
px0, px1 = Z["puits"]; PW = px1 - px0
rows = []
for j in range(3):                                               # trois rangs de tôles, en miroir l'un de l'autre
    r_ = Image.new("RGBA", (X(PW), X(WALL))); x = 0
    for i in range(-(-PW // LW["08_puits"])):
        im = wall["08_puits" if (i + j) % 2 == 0 else "08_puits_b"]; r_.paste(flip(im) if (i // 2) % 2 else im, (X(x), 0)); x += LW["08_puits"]
    if j % 2: r_ = r_.transpose(Image.FLIP_TOP_BOTTOM)
    put(r_, px0, UP + 4 - WALL + j * WALL)
for i in range(1, -(-PW // LW["08_puits"])):
    for j in range(3): pillar(px0 + i * LW["08_puits"], UP - 6 + j * WALL, "fer", 44, WALL + 2)
ramp = np.asarray(plancher("13_sol_laiton", PW, "laiton", 640, 0.85)); hh = ramp.shape[0]; st = np.asarray(street).copy()
xs = np.arange(X(PW)); ys0 = np.round((LOW - 10 - RISE * (xs / R) / PW - TOPY) * R).astype(int)
for u in xs:
    y0 = ys0[u]; X_ = X(px0) + u; m = ramp[:, u]
    # l'ombre de la rampe sur le mur, la rampe, puis la charpente sombre dessous
    st[y0 - 40:y0, X_, :3] = (st[y0 - 40:y0, X_, :3] * np.linspace(1, 0.45, 40)[:, None]).astype(np.uint8)
    st[y0:y0 + hh, X_] = m; b = st[y0 + hh:, X_]; b[:, :3] = (b[:, :3] * 0.32).astype(np.uint8); b[:, 3] = 255
street = Image.fromarray(st, "RGBA"); dr = ImageDraw.Draw(street)

# ---------------------------------------------------------------- piliers et seuils entre les salles
for a, k, t, s in (("muet", "bois", LOW, "bois"), ("atelier", "fer", LOW, "laiton"), ("roues", "fer", LOW, "laiton"), ("souv", "bois", LOW, "bois"), ("mont", "bois", LOW, "bois"), ("ville", "bois", LOW, "pierre"), ("puits", "fer", LOW, "laiton"), ("anti", "fer", UP, "laiton"), ("coeur", "pierre", UP, "laiton")):
    pillar(Z[a][0], t, k, 46); seuil(Z[a][0], t, s)
pillar(fx0 - 18, LOW, "gris", 40); seuil(fx0 - 5, LOW, "gris"); seuil(fx1 + 5, LOW, "laiton")

# ---------------------------------------------------------------- mobilier posé contre les murs
def obj(n, x, h, top, fl=False, k=0.86, sat=1.0, dy=10):
    im = dim(fit(src(n, OBJ, True), h=h), k, sat); im = flip(im) if fl else im
    g = Image.new("RGBA", (im.width + 16, 20)); ImageDraw.Draw(g).ellipse([0, 4, im.width + 15, 19], fill=(4, 4, 8, 130)); put(g, x - im.width / R / 2 - 4, top + dy - 7); put(im, x - im.width / R / 2, top + dy - im.height / R)
M, A_, G_, V = Z["muet"][0], Z["atelier"][0], Z["roues"][0], Z["ville"][0]
for x in (330, 760): obj("fauteuils", x, 46, LOW)
for x in (M + 500, M + 1300, M + 2100): obj("reverbere", x, 168, LOW, k=0.95, sat=0.0)
obj("horloge", Z["souv"][0] + 110, 104, LOW); obj("projecteur", Z["mont"][0] + 80, 96, LOW)
obj("mannequin", A_ + 760, 84, LOW); obj("etabli", A_ + 1240, 66, LOW); obj("mannequin", A_ + 1860, 84, LOW, True)

# ---------------------------------------------------------------- calques
os.makedirs(OUT, exist_ok=True)
CH = 1120 * R; jobs = []; ys = []
for i in range(-(-W * R // CH)):
    c = street.crop((i * CH, 0, min(W * R, (i + 1) * CH), H * R)); b = c.getbbox(); a0, a1 = b[1] // 2 * 2, b[3]
    ys.append(a0 / R); jobs.append((c.crop((0, a0, c.width, a1)), "street_%d" % i))
vd = src("10_vide"); jobs.append((dim(vd.resize((X(1000), X(1000 * vd.height / vd.width)), Image.LANCZOS), 0.95), "vide"))
sky = Image.new("RGBA", (round(((W - 640) * 0.004 + 640) * R) + 8, 800), (6, 5, 12, 255)); jobs.append((sky, "sky_0"))
jobs.append((dim(fit(src("engrenage", OBJ, True), h=300), 0.9), "disque")); jobs.append((fit(src("balancier", OBJ, True), h=360), "balancier"))
with ThreadPoolExecutor(4) as ex: list(ex.map(lambda j: j[0].save(os.path.join(OUT, j[1] + ".png")), jobs))

# ---------------------------------------------------------------- le niveau
P, F, S_, MO, PU, AN, CO = Z["pala"][0], Z["film"][0], Z["souv"][0], Z["mont"][0], Z["puits"][0], Z["anti"][0], Z["coeur"][0]
LBL = {"pala": "LE PALADIUM", "muet": "LE FILM MUET", "film": "LA PELLICULE", "atelier": "L'ATELIER DE L'INVENTEUR", "roues": "LE GRAND ENGRENAGE", "souv": "UN DIMANCHE AU CINÉMA", "mont": "LA SALLE DE MONTAGE", "ville": "LA VILLE RENVERSÉE", "puits": "LE PUITS DU BALANCIER", "anti": "LE SEUIL", "coeur": "LE CŒUR"}
names = {k: ("9%x_" % i) + ("int_" if k in ("mont", "coeur") else "") + k for i, k in enumerate(Z)}
level = {"level_w": W, "floor_y": 236, "res": R, "street_y": TOPY, "street_ys": ys, "chunks": {"sky": 1, "street": len(ys), "ground": 0},
         "zones": [{"name": names[k], "x": a, "w": b - a} for k, (a, b) in Z.items()], "layers": [["sky", 0.004, -20]]}
regions = [dict(x0=0, x1=F, top=LOW, h=BAND), dict(x0=F, x1=A_, top=LOW, h=BAND, cam_dy=24, void=True), dict(x0=A_, x1=PU, top=LOW, h=BAND),
           dict(x0=PU, x1=AN, top=LOW, h=BAND, rise=RISE, cam_dy=26), dict(x0=AN, x1=W, top=UP, h=BAND)]
waves = [(330, ["extra", "usher", "extra"]), (980, ["usher", "extra", "stunt", "extra"]), (1640, ["extra", "usher", "stunt", "extra", "usher"]),
         (M + 300, ["extra", "extra", "stunt"]), (M + 1000, ["extra", "camera", "extra", "stunt"]), (M + 1750, ["camera", "extra", "stunt", "extra", "extra"]),
         (F + 330, ["reeler", "stunt", "extra"]), (F + 1180, ["reeler", "usher", "stunt", "reeler"]),
         (A_ + 300, ["automat", "extra", "automat"]), (A_ + 1050, ["clocker", "automat", "usher", "automat"]), (A_ + 1850, ["automat", "clocker", "reeler", "camera"]),
         (G_ + 420, ["counter", "clocker", "reeler"]), (G_ + 1240, ["automat", "stunt", "counter", "clocker", "reeler"]), (G_ + 2060, ["reeler", "camera", "automat", "stunt", "reeler"]),
         (MO + 200, ["editor"], MO),
         (V + 300, ["usher", "stunt", "camera", "extra"]), (V + 1050, ["stunt", "automat", "extra", "clocker", "stunt"]), (V + 1800, ["counter", "camera", "reeler", "usher", "stunt"]),
         (PU + 420, ["automat", "extra", "reeler"]), (PU + 1200, ["counter", "clocker", "stunt", "camera"]), (PU + 1950, ["reeler", "automat", "usher", "stunt", "clocker"]),
         (AN + 300, ["counter", "camera", "clocker", "automat", "stunt", "reeler", "usher", "counter"]),
         (CO + 220, ["marius"], CO)]
wi = {}
for i, w in enumerate(waves):
    for k, (a, b) in Z.items():
        if a <= w[0] < b: wi.setdefault(k, []).append(i)
ed, ma = wi["mont"][0], wi["coeur"][0]; hy = lambda t, x: round(LOW - RISE * (x - PU) / PW) + t
CX = (S_ + 110, LOW)
world = {"music": "map1", "no_rats": True, "void_text": "HORS DE L'IMAGE !", "regions": regions, "interiors": [[0, W]],
         "waves": [dict(trigger=w[0], list=w[1], **({"lock": w[2]} if len(w) > 2 else {})) for w in waves],
         "kairos": {}, "coeur": {
             "nb": [M, F], "cards": {str(wi["muet"][0]): "« Des figurants !\nIls jouent toujours la même scène. »", str(wi["muet"][1]): "« On tourne !\nNe regardez pas la caméra. »", str(wi["muet"][2]): "« Le film saute.\nQuelqu'un coupe dans la pellicule. »"},
             "vide": [[F, A_]], "holes": HOLES, "hy": HY,
             "gears": [[G_ + 420, LOW + 54, 1], [G_ + 1240, LOW + 54, -1], [G_ + 2060, LOW + 54, 1]],
             "seuil": [AN, CO], "dream": [S_, MO], "lines": [[S_ + 60, "« Papa ! La séance va commencer ! »"], [S_ + 250, "Tous les dimanches, ils venaient ici."], [S_ + 430, "Son ciré jaune est resté au portemanteau."]],
             "flip": wi["ville"][1:3], "pends": [[PU + 420, 0], [PU + 1200, 1], [PU + 1950, 0]],
             "stages": [[max(0, ed - 2), ed + 1, ["editor"]], [ma - 2, 99, ["marius"]]], "checkpoint": ed + 1, "cp_x": V + 40, "last": ma, "end_x": CO},
         "bars": [[1500, 300], [A_ + 200, LOW + 60], [PU + 2100, hy(60, PU + 2100)]],
         "props": [[180, LOW + 90, "coeur_popcorn", ""], [560, LOW + 18, "coeur_bobines", "can"], [860, LOW + 92, "coeur_fauteuils", ""], [1210, LOW + 18, "coeur_popcorn", "chicken"], [1500, LOW + 92, "coeur_bobines", ""], [1840, LOW + 18, "coeur_projecteur", "can"],
                   [M + 180, LOW + 92, "coeur_bobines", ""], [M + 700, LOW + 18, "coeur_projecteur", "chicken"], [M + 1180, LOW + 92, "coeur_horloge", ""], [M + 1600, LOW + 18, "coeur_bobines", "can"], [M + 2300, LOW + 92, "coeur_projecteur", "chicken"],
                   [A_ + 140, LOW + 92, "coeur_bobines", "can"], [A_ + 540, LOW + 18, "coeur_etabli", ""], [A_ + 900, LOW + 92, "coeur_mannequin", "chicken"], [A_ + 1480, LOW + 92, "coeur_etabli", "can"], [A_ + 2100, LOW + 18, "coeur_mannequin", ""], [A_ + 2380, LOW + 92, "coeur_horloge", "chicken"],
                   [G_ + 120, LOW + 18, "coeur_mannequin", "can"], [G_ + 840, LOW + 92, "coeur_horloge", "chicken"], [G_ + 1640, LOW + 18, "coeur_bobines", ""], [G_ + 2420, LOW + 92, "coeur_horloge", "can"],
                   [MO + 560, LOW + 14, "coeur_bobines", "chicken"],
                   [V + 200, LOW + 92, "coeur_fauteuils", ""], [V + 760, LOW + 18, "coeur_horloge", "chicken"], [V + 1500, LOW + 92, "coeur_popcorn", "can"], [V + 2260, LOW + 18, "coeur_horloge", ""], [V + 2440, LOW + 92, "coeur_popcorn", "chicken"],
                   [PU + 180, hy(90, PU + 180), "coeur_bobines", ""], [PU + 820, hy(18, PU + 820), "coeur_mannequin", "can"], [PU + 1560, hy(90, PU + 1560), "coeur_etabli", ""], [PU + 2280, hy(18, PU + 2280), "coeur_mannequin", "chicken"],
                   [AN + 90, UP + 92, "coeur_horloge", "chicken"], [AN + 560, UP + 18, "coeur_bobines", "chicken"]],
         "wrecks": [], "rat_nests": [], "zone_names": {names[k]: v for k, v in LBL.items()}}
json.dump(level, open(os.path.join(OUT, "level.json"), "w"), indent=1)
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), indent=1, ensure_ascii=False)
json.dump({}, open(os.path.join(OUT, "ambient.json"), "w"))
if os.environ.get("APERCU"): street.resize((W, H), Image.LANCZOS).save(os.environ["APERCU"])
print("ok", W, H, "vagues", len(waves), wi)
