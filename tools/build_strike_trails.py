"""Traînées de frappe dessinées par le jeu (scripts/strike_trail.gd) là où la planche n'en a pas : assets/fx/strike_trails.json.
T = coup droit [image où le bras est tendu, longueur, largeur] : la pointe est relevée dans la planche (ou donnée à la suite, quand un éclat de tir la cache).
S = balayage [centre x, centre y, rayon, angle de départ, angle d'arrivée, épaisseur, aplatissement] ; 0° = devant, 90° = en haut.
Unités de jeu, pieds en (0, 0). Les mêmes données servent aux deux tenues."""
import json, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tenues_pilote as T
C = {
 "wu": {"atk4": "S", "finisher": ["T", 3, 60, 15], "launcher": ["S", 0, 44, 58, -80, 42, 16, 1], "air_attack": ["T", 0, 46, 13]},
 "meca": {"atk1": ["T", 3, 44, 12], "atk2": ["S", 0, 42, 54, 195, 352, 17, 0.75], "atk3": ["S", 0, 46, 60, -80, 28, 17, 1]},
 "barbare": {"atk1": ["T", 3, 70, 14], "air_attack": ["S", 0, 56, 88, 118, -20, 24, 1], "atk3": ["T", 4, 60, 30]},
 "gravel": {"atk1": ["T", 1, 44, 13], "atk2": ["T", 2, 46, 14], "atk3": ["T", 1, 36, 17], "finisher": ["T", 6, 70, 20, 63, 49], "air_attack": ["T", 1, 60, 17]},
 "flic": {"atk1": ["T", 8, 60, 13], "atk2": ["S", 0, 48, 56, 100, -55, 18, 1], "atk3": ["T", 4, 56, 16], "launcher": ["S", 0, 46, 56, -75, 80, 18, 1], "air_attack": ["T", 7, 60, 18]},
 "marius": {"atk1": ["T", 4, 66, 13], "atk2": ["T", 4, 66, 16], "atk3": ["T", 4, 46, 18], "air_attack": ["S", 0, 48, 74, 120, -18, 20, 1], "slide": ["T", 6, 80, 24]},
 "muet": {"atk1": ["T", 5, 44, 14], "atk2": ["T", 5, 60, 18], "atk3": ["S", 0, 50, 60, -80, 10, 16, 1], "finisher": ["S", 0, 46, 72, 150, 18, 22, 1], "air_attack": ["T", 4, 56, 18]}}
C["wu"]["atk4"] = ["S", 0, 63, 64, 200, 372, 16, 0.3]
out = {}
for h, d in C.items():
    J = json.load(open(os.path.join(T.ROOT, "assets", "characters", h, h + ".json")))["anims"]; out[h] = {}
    for n, v in d.items():
        if v[0] == "T":
            a = J[n]; al = np.asarray(T.sprite(None, Image.open(os.path.join(T.ROOT, "assets", "characters", h, a["file"])).convert("RGBA"), a, v[1]))[..., 3] > 128
            r = a["res"]; xs = np.where(al.sum(0) > 2)[0]; ys = np.where(al[:, xs.max() - 3 * r:xs.max() + 1].any(1))[0]
            v = ["T", v[4], v[5], v[2], v[3]] if len(v) > 4 else ["T", round(xs.max() / r - a["origin"][0], 1), round(a["origin"][1] - ys.mean() / r, 1), v[2], v[3]]
        out[h][n] = v
    print(h, out[h])
json.dump(out, open(os.path.join(T.ROOT, "assets", "fx", "strike_trails.json"), "w"), indent=1)
