"""Tenue 2, étape 0 : range toutes les animations d'un héros dans le moins de secondes de vidéo possible (elles se paient à la seconde).
Usage : python tools/tenues_rangement.py HEROS  -> une ligne par clip, à passer à tools/tenues_pilote.py"""
import json, os, random, sys
from tenues_pilote import ROOT, PANELS
hero = sys.argv[1]; random.seed(7)
d = os.path.join(ROOT, "assets", "characters", hero)
A = json.load(open(os.path.join(d, hero + ".json")))["anims"]
it = []      # nom, largeur, images de vidéo, tenue de chaque pose
for n, a in A.items():
    h = 1 if a["frames"] >= 17 else 2      # gestes brefs : deux images par pose, sinon la vidéo les avale
    it.append((n, min(248.0, a["w"] * min(1, 134.0 / a["h"])), a["frames"] * h, h))
for n in PANELS:
    p = os.path.join(d, n + "_panel.json")
    if os.path.exists(p):
        a = json.load(open(p)); it.append((n, a["w"] * 0.4 * min(0.65, 335.0 / a["h"]), a["frames"], 1))


def pack(o):
    o = list(o); S = []
    while o:
        f = o.pop(0); T = f[2]; cols = [[f]]; W = f[1]; hold = f[3]
        while True:
            c = [e for e in o if e[3] == hold and e[2] <= T and W + e[1] + 4 * (len(cols) + 2) <= 256]
            if not c or len(cols) == 3: break
            e = random.choice(c[:4]); col = [e]; o.remove(e); t = e[2]; w = e[1]
            while True:
                c = [g for g in o if g[3] == hold and t + g[2] <= T and W + max(w, g[1]) + 4 * (len(cols) + 2) <= 256]
                if not c: break
                g = random.choice(c[:4]); col.append(g); o.remove(g); t += g[2]; w = max(w, g[1])
            cols.append(col); W += w
        S.append((T, hold, cols))
    return S


best = None
for _ in range(20000):
    o = sorted(it, key=lambda e: -e[2] * random.uniform(0.75, 1.3)); s = pack(o); t = sum(x[0] for x in s)
    if best is None or t < best[0]: best = (t, s)
t, s = best
# sections -> clips d'environ six secondes
n = max(1, round(t / 140)); clips = [[] for _ in range(n)]
for x in sorted(s, key=lambda x: -x[0]):
    min(clips, key=lambda c: sum(y[0] for y in c)).append(x)
for i, c in enumerate(clips):
    T = sum(x[0] for x in c)
    print(f"{hero[0]}{i + 1}\t{T}\t" + " | ".join(("x1 " if h == 1 else "") + " / ".join(" ".join(e[0] for e in col) for col in cols) for _, h, cols in c))
