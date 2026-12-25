"""LE CŒUR, décor vivant : découpe dans le décor peint les engrenages qui tournent et les débris qui flottent (scripts/vie.gd les anime),
et prépare la roue à pics du Grand Engrenage (image Higgsfield).

Usage : python tools/build_coeur_vie.py   puis   godot --headless --import"""
import json, os
import numpy as np
from PIL import Image
from build_drakkar import key

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
D = os.path.join(ROOT, "assets", "levels", "coeur")
# engrenages : x, y, rayon (unités de jeu), [chaîne ou pied fixe devant : décalage, demi-largeur]
GEARS = [
    (1550, 125, 29), (1598.5, 66, 20),
    (6649, 72.3, 19.5), (6657, 39, 11), (6662, 100, 8), (6860.8, 43, 17), (6597, 222, 14),
    (8682.7, 72.3, 19.5), (8674.7, 39, 11), (8669.7, 100, 8), (8470.9, 43, 17), (8734.7, 222, 14),
    (7284, 68, 19),
    (9057, 47.8, 34), (9523.5, 37.8, 45), (9568.7, 144.8, 19),
    (9772.6, 47, 39), (9714.8, 125, 32), (9935.6, 123, 117), (10047, 41, 27), (10103.5, 47, 38, 3, 4), (10154.8, 125, 32), (10349.6, 125, 32),
    (10459.6, 41.3, 27), (10571.7, 124, 117), (10734.8, 47, 39), (10792, 124.8, 32), (10982.6, 37, 44), (10937.8, 144.8, 19), (11448.7, 47.8, 34),
    (17765.5, -209.5, 27), (17811, -179.6, 19), (18345, -209, 27), (18297.5, -179, 19),
    (18432.5, -226.5, 28), (18992, -226, 28), (18853, -121, 13),
]
A = [(12937, 190, 30), (12995.6, 160, 30), (12997.4, 214.8, 18), (13142.6, 196.5, 13), (13207, 190, 20), (13241, 215, 10), (13322, 188, 40), (13403.5, 172.6, 46), (13367, 145, 10), (13427, 211, 11), (13355.6, 215, 9)]
B = [(14235.7, 106.5, 30), (14251, 145.6, 20), (14574.8, 159.6, 20), (14645.6, 130, 46), (14682.6, 148, 10), (14665, 177, 11), (14145.7, 191, 18), (14193.5, 174, 10)]
BOBS = A + [(26934.6 - x, y, r) for x, y, r in A] + B + [(29414.3 - x, y, r) for x, y, r in B]
BOBS += [(18169.6, -264.6, 10), (17907.5, -252, 8), (17904, -148, 10), (18214, -157, 8), (18174, -86.7, 11)]


def world():
    l = json.load(open(os.path.join(D, "level.json")))
    im = Image.new("RGBA", (l["level_w"] * 2, 1700))
    x = 0
    for i, y in enumerate(l["street_ys"]):
        t = Image.open(os.path.join(D, "street_%d.png" % i)).convert("RGBA")
        im.paste(t, (x, round((y + l["street_y"] + 324) * 2)))
        x += t.width
    return np.asarray(im)


def center(lum, x, y, r):
    """centre exact : là où les anneaux de l'engrenage sont le plus nets"""
    X, Y, R = x * 2, (y + 324) * 2, r * 2
    best = None
    for step, span in ((3, 9), (1, 3)):
        cx, cy = (X, Y) if best is None else best[1:]
        c = []
        for dy in range(-span, span + 1, step):
            for dx in range(-span, span + 1, step):
                u, v = cx + dx, cy + dy
                x0, y0 = int(u - R), max(0, int(v - R))
                p = lum[y0:int(v + R) + 1, x0:int(u + R) + 1]
                yy, xx = np.mgrid[y0:y0 + p.shape[0], x0:x0 + p.shape[1]]
                d = np.hypot(xx - u, yy - v)
                k = np.minimum(d.astype(int), int(R))
                n = np.bincount(k.ravel(), minlength=int(R) + 1)[:int(R)]
                m = np.bincount(k.ravel(), p.ravel(), minlength=int(R) + 1)[:int(R)] / np.maximum(n, 1)
                c.append((-(n * (m - p.mean()) ** 2).sum() / n.sum(), u, v))
        best = min(c)
    return best[1] / 2, best[2] / 2 - 324


if __name__ == "__main__":
    w = world()
    lum = w[..., :3].mean(-1)
    items = []
    for g in GEARS:
        x, y = center(lum, *g[:3])
        if abs(x - g[0]) > 3:                 # un éclair passe devant et fausse la mesure
            x, y = g[:2]
        print("engrenage %.1f %.1f (%+.1f %+.1f)" % (x, y, x - g[0], y - g[1]))
        items.append({"k": "gear", "x": x, "y": y, "r": g[2], "leg": list(g[3:]) or [0, 0], "m": g[2] + 2})
    for x, y, r in BOBS:
        items.append({"k": "bob", "x": x, "y": y, "r": r, "m": r * 1.35 + 4})
    # planche unique, rangée par hauteur
    order = sorted(items, key=lambda i: -i["m"])
    W, x, y, row = 2048, 0, 0, 0
    for i in order:
        s = int(i["m"] * 4) + 2
        if x + s > W:
            x, y, row = 0, y + row, 0
        i["a"] = [x, y, s]
        x += s
        row = max(row, s)
    atlas = np.zeros((y + row, W, 4), np.uint8)
    for i in items:
        ax, ay, s = i["a"]
        X, Y = round(i["x"] * 2) - s // 2, round((i["y"] + 324) * 2) - s // 2
        y0 = max(0, -Y)
        atlas[ay + y0:ay + s, ax:ax + s] = w[Y + y0:Y + s, X:X + s]
        i["ox"], i["oy"] = X / 2, Y / 2 - 324
        i["x"], i["y"] = round(i["x"], 2), round(i["y"], 2)
        del i["m"]
    Image.fromarray(atlas, "RGBA").save(os.path.join(D, "vie.png"))
    json.dump(items, open(os.path.join(D, "vie.json"), "w"))
    print("planche", atlas.shape, len(items))
    f = Image.fromarray(key(Image.open(os.path.join(ROOT, "docs", "higgsfield", "drakkar", "roue_pics.png")), 1.15).astype(np.uint8), "RGBA")
    f.resize((420, 420), Image.LANCZOS).save(os.path.join(ROOT, "assets", "props", "coeur_roue.png"))
