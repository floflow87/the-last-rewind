"""Les Jardins Suspendus : décor PROVISOIRE (formes simples) pour tester l'escalier et l'allée verticale.
Écrit assets/levels/jardins/ : carte (street_N.png), ciel, level.json, world.json, ambient.json.
Géométrie : rue basse -> escalier (monte de 120) -> terrasse -> allée verticale (monte de 420) -> rue haute."""
import json, os, random
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "levels", "jardins")
W, TOPY, H = 4200, -540, 900          # la carte couvre y = -540 .. 360
BAND = 104
RISE, CLIMB = 120, 420
A = dict(x0=0, x1=1500, top=246, h=BAND)
S = dict(x0=1500, x1=1900, top=246, h=BAND, rise=RISE)
B = dict(x0=1900, x1=2700, top=246 - RISE, h=BAND)
C = dict(x0=2540, x1=W, top=246 - RISE - CLIMB, h=BAND)
V = dict(x0=2540, x1=2700, top=C["top"], h=B["top"] + BAND - C["top"], cam="follow")
random.seed(7)

im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)
Y = lambda y: y - TOPY
STONE, STONE_D, SAND, SAND_L = (86, 74, 96), (52, 44, 66), (196, 164, 110), (214, 186, 128)
GLASS, GLASS_L, LEAF, LEAF_D, GOLD = (38, 70, 78), (60, 110, 112), (70, 140, 84), (40, 92, 62), (232, 193, 90)


def top_at(r, x):
    return r["top"] - r.get("rise", 0) * min(1, max(0, (x - r["x0"]) / (r["x1"] - r["x0"])))


def wall(x0, x1, ftop, hgt=150):
    """mur du fond : serre à arcades au-dessus du sol"""
    d.rectangle([x0, Y(ftop - hgt), x1, Y(ftop)], fill=GLASS)
    for x in range(x0 - x0 % 70, x1, 70):
        d.rectangle([x, Y(ftop - hgt), x + 8, Y(ftop)], fill=STONE)                     # colonnes
        d.arc([x + 8, Y(ftop - hgt + 6), x + 70, Y(ftop - hgt + 70)], 180, 360, fill=GLASS_L, width=3)
        d.line([x + 39, Y(ftop - hgt + 10), x + 39, Y(ftop)], fill=GLASS_L, width=1)
    d.rectangle([x0, Y(ftop - hgt - 10), x1, Y(ftop - hgt)], fill=STONE_D)              # corniche
    d.rectangle([x0, Y(ftop - 12), x1, Y(ftop)], fill=STONE_D)                           # plinthe
    for _ in range((x1 - x0) // 45):                                                     # lierre
        x = random.randint(x0, x1)
        y = ftop - hgt + random.randint(-6, 70)
        for k in range(random.randint(3, 8)):
            d.ellipse([x - 7 + random.randint(-5, 5), Y(y + k * 9), x + 7, Y(y + k * 9 + 12)], fill=random.choice([LEAF, LEAF_D]))


def floor(x0, x1, ftop, below=True):
    d.rectangle([x0, Y(ftop), x1, Y(ftop + BAND + 12)], fill=SAND)
    for x in range(x0 - x0 % 64, x1, 64):                                                # dalles
        d.line([x, Y(ftop), x - 30, Y(ftop + BAND + 12)], fill=SAND_L, width=1)
    for y in (ftop + 30, ftop + 68):
        d.line([x0, Y(y), x1, Y(y)], fill=SAND_L, width=1)
    if below:                                                                             # mur de soutènement dessous
        if Y(ftop + BAND + 18) < H:
            d.rectangle([x0, Y(ftop + BAND + 12), x1, H], fill=STONE_D)
            d.rectangle([x0, Y(ftop + BAND + 12), x1, Y(ftop + BAND + 18)], fill=STONE)


# rue basse, terrasse, rue haute
wall(A["x0"], A["x1"], A["top"]); floor(A["x0"], A["x1"], A["top"])
wall(B["x0"], V["x0"] - 34, B["top"]); floor(B["x0"], B["x1"], B["top"])
wall(C["x0"], W, C["top"]); floor(V["x1"], W, C["top"])
# escalier : marches de 25 px de large
n = 16
sw = (S["x1"] - S["x0"]) / n
for i in range(n):
    x0, x1 = S["x0"] + i * sw, S["x0"] + (i + 1) * sw
    t = round(top_at(S, (x0 + x1) / 2))
    d.rectangle([x0, Y(t - 150), x1, Y(t)], fill=GLASS)
    d.rectangle([x0, Y(t - 160), x1, Y(t - 150)], fill=STONE_D)
    d.rectangle([x0, Y(t), x1, H + 4], fill=STONE_D)
    d.rectangle([x0, Y(t), x1, Y(t + BAND + 12)], fill=SAND if i % 2 else SAND_L)
    d.line([x0, Y(t), x0, Y(t + BAND + 12)], fill=STONE, width=2)                        # nez de marche
    d.rectangle([x0, Y(t - 8), x1, Y(t)], fill=STONE)                                    # rampe du fond
# allée verticale : pavés entre deux murs de serre
d.rectangle([V["x0"], Y(V["top"]), V["x1"], Y(B["top"])], fill=(170, 150, 120))
for y in range(V["top"], B["top"], 26):
    d.line([V["x0"], Y(y), V["x1"], Y(y)], fill=(140, 122, 100), width=1)
    off = 20 if (y // 26) % 2 else 0
    for x in range(V["x0"] + off, V["x1"], 40):
        d.line([x, Y(y), x, Y(y + 26)], fill=(140, 122, 100), width=1)
for wx0, wx1 in ((V["x0"] - 34, V["x0"]), (V["x1"], V["x1"] + 34)):
    y_hi = C["top"] + BAND + 12 if wx0 > V["x0"] else C["top"] - 160
    d.rectangle([wx0, Y(y_hi), wx1, Y(B["top"])], fill=GLASS)
    for y in range(int(y_hi), B["top"], 44):
        d.line([wx0, Y(y), wx1, Y(y)], fill=GLASS_L, width=2)
    d.rectangle([wx0, Y(y_hi), wx0 + 4, Y(B["top"])], fill=STONE)
    d.rectangle([wx1 - 4, Y(y_hi), wx1, Y(B["top"])], fill=STONE)
# sol de la rue haute devant l'allée, arche d'entrée en bas, flèches au sol
floor(C["x0"], V["x1"], C["top"], below=False)
d.rectangle([V["x0"] - 34, Y(B["top"] - 24), V["x1"] + 34, Y(B["top"] - 12)], fill=GOLD)
for y in range(B["top"] - 60, V["top"] + BAND + 30, -90):
    cx = (V["x0"] + V["x1"]) // 2
    d.polygon([(cx, Y(y - 26)), (cx - 18, Y(y)), (cx + 18, Y(y))], fill=(206, 186, 150))
# mur du bout de la terrasse (à droite de l'allée) et massif sous la rue haute
d.rectangle([V["x1"] + 34, Y(C["top"] + BAND + 12), W, H], fill=STONE_D)
d.rectangle([V["x1"], Y(B["top"]), V["x1"] + 34, Y(B["top"] + BAND + 12)], fill=STONE)
# jardinières
for x in list(range(120, 1450, 260)) + list(range(1960, 2480, 200)) + list(range(2800, W - 60, 240)):
    ft = A["top"] if x < 1500 else (B["top"] if x < 2540 else C["top"])
    d.rectangle([x, Y(ft - 22), x + 46, Y(ft - 2)], fill=STONE)
    for k in range(7):
        d.ellipse([x - 6 + k * 7, Y(ft - 40 - random.randint(0, 14)), x + 12 + k * 7, Y(ft - 18)], fill=random.choice([LEAF, LEAF_D]))

os.makedirs(OUT, exist_ok=True)
CH = 1400
for i in range(W // CH):
    im.crop((i * CH, 0, (i + 1) * CH, H)).save(os.path.join(OUT, "street_%d.png" % i))

# ciel : dégradé violet -> magenta, mur de statique turquoise à l'horizon (parallaxe 0.05)
sky = Image.new("RGB", (900, 440))
sd = ImageDraw.Draw(sky)
for y in range(440):
    k = y / 439
    sd.line([0, y, 900, y], fill=(int(40 + 150 * k), int(18 + 40 * k), int(70 + 60 * k)))
for x in range(0, 900, 3):
    hgt = random.randint(20, 60)
    sd.line([x, 330 - hgt, x, 330], fill=(61, 224, 208))
sd.rectangle([0, 330, 900, 440], fill=(30, 20, 48))
sky.save(os.path.join(OUT, "sky_0.png"))

level = {"level_w": W, "floor_y": 236, "res": 1, "street_y": TOPY,
         "chunks": {"sky": 1, "street": W // CH, "ground": 0},
         "zones": [{"name": "70_rue_basse", "x": 0, "w": 1500}, {"name": "71_escalier", "x": 1500, "w": 400},
                   {"name": "72_terrasse", "x": 1900, "w": 640}, {"name": "73_allee", "x": 2540, "w": 160},
                   {"name": "74_rue_haute", "x": 2700, "w": 1500}],
         "layers": [["sky", 0.05, -50]]}
world = {"music": "map1", "no_rats": True, "regions": [A, S, B, C, V],
         "waves": [{"trigger": 320, "list": ["grunt", "grunt", "thief"]},
                   {"trigger": 1640, "list": ["grunt", "thief", "skater"]},
                   {"trigger": 2200, "list": ["brute", "grunt", "thief"]},
                   {"trigger": 2540, "ty": -40, "list": ["grunt", "thief", "grunt_r", "grunt"]},
                   {"trigger": 3350, "list": ["brute", "skater", "grunt", "thief"]}],
         "bars": [[700, 300]], "props": [[500, 270, "barrel", "can"], [2300, 150, "crate", "chicken"], [3000, -270, "barrel", "can"]],
         "wrecks": [], "rat_nests": [],
         "zone_names": {"70_rue_basse": "LA RUE DES SERRES", "71_escalier": "LE GRAND ESCALIER", "72_terrasse": "LA TERRASSE",
                        "73_allee": "L'ALLÉE DES VERRIERS", "74_rue_haute": "LES JARDINS HAUTS"}}
json.dump(level, open(os.path.join(OUT, "level.json"), "w"), indent=1)
json.dump(world, open(os.path.join(OUT, "world.json"), "w"), indent=1, ensure_ascii=False)
json.dump({}, open(os.path.join(OUT, "ambient.json"), "w"))
print("ok", W, H)
