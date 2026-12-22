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
B = dict(x0=1900, x1=2700, top=126, h=BAND)
C = dict(x0=2540, x1=4200, top=-294, h=BAND)
V = dict(x0=2540, x1=2700, top=-294, h=126 + BAND + 294, cam="follow")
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


def vtile(im, h):
    """répète vers le bas : coupé sur les joints entre deux assises, puis la partie sans niches prend le relais"""
    lum = np.asarray(im.convert("L")).astype(np.float32).mean(1)
    def joint(y): lo = max(0, y - 14); return lo + int(lum[lo:min(len(lum), y + 14)].argmin())
    y0, y1, y2 = joint(16), joint(int(im.height * 0.64)), joint(im.height - 15)
    first, rest = im.crop((0, y0, im.width, y2)), im.crop((0, y1, im.width, y2))
    o = Image.new("RGBA", (im.width, h)); o.paste(first, (0, 0)); y = first.height; k = 1
    while y < h:
        o.paste(rest if k % 2 == 0 else rest.transpose(Image.FLIP_LEFT_RIGHT), (0, y)); y += rest.height; k += 1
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
SAN = (214, 160, 92, 255); SAN_D = (120, 78, 60, 255); INK = (38, 22, 34, 255)
dr = ImageDraw.Draw(street)


def edge(x0, x1, y):
    """bordure de pierre au bord d'un étage"""
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y + EDGE) - 1], fill=(176, 122, 74, 255))
    dr.rectangle([X(x0), Y(y), X(x1) - 1, Y(y) + 3], fill=SAN)
    dr.rectangle([X(x0), Y(y + EDGE) - 5, X(x1) - 1, Y(y + EDGE) - 1], fill=SAN_D)
    for x in range(int(x0), int(x1), 40):
        dr.rectangle([X(x), Y(y), X(x) + 1, Y(y + EDGE) - 1], fill=INK)


def massif(x0, x1, y0, y1):
    put(vtile(tile(under, X(x1) - X(x0)), Y(y1) - Y(y0)), x0, y0)


def floor(x0, x1, top, phase=0):
    t = tile(paving, X(x1) - X(x0) + phase).crop((phase, 0, phase + X(x1) - X(x0), paving.height))
    put(t, x0, top - 10)
    edge(x0, x1, top + BAND)


# ---------------------------------------------------------------- massifs et sols
massif(1500, 3200, 126 + BAND, 360)
massif(2811, 3200, C["top"] + BAND + 10, 360)
massif(5480, W, C["top"] + BAND + 10, 120)
tile_low = tile(low, X(W))
for x0, x1, t in ((0, 1500, 246), (1900, 2470, 126), (2430, 4200, -294), (4720, 5500, -294)):
    put(tile_low.crop((X(x0), 0, X(x1), low.height)), x0, t + 4 - low.height / R)
# grand mur derrière l'escalier (assises fixes) puis derrière la rampe
stair_wall = dim(vtile(tile(blocks, X(400)), X(280)), 0.85)
stair_wall.alpha_composite(dim(tile(frieze, X(400)), 0.92))
put(stair_wall, 1500, -10)
ramp_wall = dim(vtile(tile(blocks, X(262)), X(350)), 0.66)
ramp_wall.alpha_composite(dim(tile(frieze, X(262)), 0.75))
put(ramp_wall, 5500, -540)
floor(0, 1500, 246)
floor(1900, 2811, 126, 300)
# escalier : 16 marches de pierre claire ; la maçonnerie du dessous est d'un seul tenant
n = 16; sw = (S["x1"] - S["x0"]) / n
marche = src("20_marches", False).crop((0, 330, 3061, 1312)).resize((900, (BAND + 10) * R), Image.LANCZOS)
marche = dim(marche, 0.7, 1.0)
pv = tile(marche, X(420))
socle = vtile(tile(under, X(1700)), Y(360) - Y(126 + BAND))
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
pv = tile(paving, X(260))
for i in range(X(260)):
    t = Q["top"] - Q["rise"] * i / X(260)
    street.paste(pv.crop((i, 0, i + 1, pv.height)), (X(Q["x0"]) + i, Y(t - 10)))
    dr.rectangle([X(Q["x0"]) + i, Y(t + BAND), X(Q["x0"]) + i, Y(t + BAND + EDGE)], fill=(176, 122, 74, 255))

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
    y = head.height + need
    while y > head.height:                                      # du pied vers le haut : la coupe tombe sous le chapiteau
        c = shaft if y - head.height >= shaft.height else shaft.crop((0, shaft.height - (y - head.height), shaft.width, shaft.height))
        y -= c.height; o.paste(c, (0, y))
    o.paste(head, (0, 0)); o.paste(foot_, (0, head.height + need))
    put(dim(o, k), x - 36, base - o.height / R)


# ---------------------------------------------------------------- allée verticale
al = src("12_allee", False); al = al.resize((765, 1360), Image.LANCZOS); al = dim(al, 0.88, 0.85)
y0, y1 = C["top"] + BAND + EDGE, B["top"] - 4
off = 1360 - (Y(y1) - Y(y0)) - 40
put(al.crop((0, off, 765, off + Y(y1) - Y(y0))), 2620 - 765 / 4, y0)
edge(2542, 2698, y1)                                            # marche au pied de l'allée
floor(2429, 4200, -294, 700)
floor(4720, 5500, -294, 260)
dr.rectangle([X(2540), Y(-294 + BAND), X(2700), Y(-294 + BAND + EDGE)], fill=(196, 140, 82, 255))   # seuil ouvert en haut
for i in range(3):
    dr.rectangle([X(2540), Y(-294 + BAND + i * 4), X(2700), Y(-294 + BAND + i * 4) + 1], fill=SAN_D)

# ---------------------------------------------------------------- passerelle
px0, px1 = P["x0"], P["x1"]
arch = Image.new("RGBA", (X(520), X(70)))
arch.alpha_composite(dim(vtile(tile(blocks, X(520)), X(70)), 0.7))
ad = ImageDraw.Draw(arch)
for i in range(8):                                              # arches ajourées sous le tablier
    x = X(i * 65 + 9)
    ad.rectangle([x, X(28), x + X(47), X(70)], fill=(0, 0, 0, 0)); ad.pieslice([x, X(6), x + X(47), X(52)], 180, 360, fill=(0, 0, 0, 0))
put(arch, px0, P["top"] + P["h"] + EDGE)
bal = tile(low.crop((0, 0, low.width, X(20))), X(520))
put(bal, px0, P["top"] - 24)
put(tile(paving.resize((1240, X(P["h"] + 8)), Image.LANCZOS), X(520)), px0, P["top"] - 6)
edge(px0, px1, P["top"] + P["h"])
for x in (px0, px1):                                            # tranches de falaise de part et d'autre
    dr.rectangle([X(x) - 3, Y(-304), X(x) + 3, Y(P["top"] - 6)], fill=SAN_D)
    dr.rectangle([X(x) - 3, Y(P["top"] + P["h"] + EDGE), X(x) + 3, Y(-294 + BAND + EDGE)], fill=SAN_D)

# ---------------------------------------------------------------- fosse
pit = src("09_fosse", False); pit = fit(pit, 680)
hh = X(F["top"] + 6 - (F["top"] - 246) + 0)
need = 252 * R
put(dim(pit.crop((0, pit.height - need, pit.width, pit.height)), 0.9), F["x0"], F["top"] + 6 - 252)
put(sand, F["x0"], F["top"] - 2)

# ---------------------------------------------------------------- façades et objets
G1 = 8
def bat(name, x, w, base, kk=0.94):
    im = dim(fit(src(name), w), kk, 0.94); foot(im, x, base + G1); return im.height / R
for name, x, w, t in (("07_serre", 14, 470, 246), ("01_marche", 520, 480, 246), ("03_forge", 1036, 440, 246),
                      ("04_cascade", 1935, 420, 126),
                      ("06_caserne", 2736, 460, -294), ("02_thermes", 3232, 430, -294), ("05_temple", 3700, 460, -294),
                      ("08_arene", 4860, 500, -294)):
    print(name, round(bat(name, x, w, t)))
col, bra, sta, cyp, bro, ban = objects("16_objets")
FIRES = []
def obj(o, x, h, t, flip=False):
    im = dim(fit(o, h=h), 0.92, 0.92)
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    foot(im, x - im.width / R / 2, t + 12)
def brazier(x, t):
    obj(bra, x, 84, t); FIRES.append([x, t + 12 - 62])
obj(col, 502, 128, 246); obj(cyp, 1018, 150, 246); pillar(1500, 256, -14)
pillar(1902, 136, -14); pillar(2429, 136, -190, False, 0.92); pillar(2811, 136, -190, False, 0.92); obj(cyp, 2374, 150, 126); brazier(2408, 126)
obj(cyp, 2446, 150, -294); brazier(2500, -294); obj(sta, 2620, 140, -294); obj(ban, 2716, 150, -294)
obj(col, 3214, 130, -294); obj(cyp, 3682, 150, -294); obj(bro, 4180, 92, -294)
obj(bro, 4742, 92, -294, True); obj(sta, 4812, 140, -294); obj(sta, 5404, 140, -294, True); brazier(5452, -294); pillar(5512, -284, -540, True, 0.92); pillar(5748, -194, -540, True, 0.8)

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
jobs += [(tile(sky, need_w(0.05)), "sky_0"), (tile(hor, need_w(0.15)), "city_0")]
m = tile(mid, need_w(0.4))
jobs += [(m.crop((x, 0, min(x + 4096, m.width), m.height)), "mid_%d" % i) for i, x in enumerate(range(0, m.width, 4096))]
with ThreadPoolExecutor(3) as ex:
    list(ex.map(lambda j: j[0].save(os.path.join(OUT, j[1] + ".png")), jobs))

names = [("70_rue_basse", 0, 1500), ("71_escalier", 1500, 400), ("72_terrasse", 1900, 640), ("73_allee", 2540, 160),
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
                   [2860, -276, "jardins_fruits", ""], [3000, -270, "barrel", "can"], [3370, -206, "jardins_amphora", ""],
                   [3404, -200, "jardins_amphora", "can"], [3900, -210, "jardins_fruits", "chicken"], [4080, -278, "jardins_flowers", ""],
                   [5300, -270, "barrel", "reel"], [5380, -204, "jardins_amphora", "can"],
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
json.dump({"fires": FIRES}, open(os.path.join(OUT, "ambient.json"), "w"))
street.resize((W // 2, H // 2)).save(os.environ.get("APERCU", os.path.join(OUT, "..", "..", "..", "apercu_jardins.png"))) if os.environ.get("APERCU") else None
print("ok", W, H)
