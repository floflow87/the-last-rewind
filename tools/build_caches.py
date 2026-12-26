"""Les deux Égarés cachés, Marius Kairos (marius) et Le Muet (muet) : vidéos de docs/higgsfield/anims_caches -> planches de héros.

Usage : python tools/build_caches.py [marius|marius_t2|muet|muet_t2|meca|meca_t2] [animation ...]   puis   godot --headless --import
marius_t2 a ses propres prises (marius2_*) ; les images de frappe y tombent au même rang que dans la tenue 1. muet_t2 : la même pellicule virée sépia.
meca et meca_t2 : seulement leur super, le Marteau-piqueur (super_charge, super_spin, super_end)."""
import json, os, shutil, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
import trim_sheets
from tenues_pilote import sprite
import build_heroines as H
from build_gladiators import R


def cfg(h):
    A = {}
    def a(name, v, f, fps, loop=False, **k):
        A[name] = dict(v=h + "_" + v, f=f, fps=fps, **k)
        if loop: A[name]["loop"] = True
    if h == "marius":
        a("idle", "idle", R(0, 96, 2), 12, True)
        a("walk", "walk", (18, 44), 26, True, x="body", k=0.82)      # cadré plus serré que les autres prises
        a("run", "run", (7, 30), 24, True, x="body")
        a("atk1", "atk12", [0, 1, 2, 3, 4, 5, 6, 8, 10, 33, 34, 35, 36], 30)
        a("atk2", "atk12", [48, 49, 50, 51, 52, 53, 54, 56, 60, 84, 85, 86, 87, 88], 30)
        a("atk3", "atk34", [7, 8, 9, 10, 11, 12, 13, 14, 16, 36, 37, 38, 39, 40], 30)
        a("finisher", "atk34", [48, 50, 51, 52, 53, 54, 56, 60, 64, 65, 66, 67, 68, 69, 70, 72, 76, 80, 88, 89, 90, 91, 92], 30)
        a("launcher", "launch", [22, 24, 26, 28, 29, 30, 31, 32, 33, 34, 35, 36, 38, 40, 44, 48, 80, 82, 83, 84, 85, 86, 88], 30)
        a("jump", "jump", R(36, 57), 20, True, plant=True)
        a("land", "jump", [63, 64, 65, 66, 67, 68, 70, 74, 76, 78, 79, 80, 82, 84, 88], 30, plant=True)
        a("air_attack", "air", [24, 28, 29, 30, 31, 32, 33, 34, 36, 38, 40, 44, 48, 52], 30, plant=True)
        a("slide", "slide", [24, 25, 26, 27, 28, 29] + R(30, 80, 2) + [80, 81, 82, 83, 84, 86, 88], 30, k=0.72)
        a("dodge", "dodge", [24, 27, 29, 31, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 50, 52, 54, 56, 57, 58, 59, 60, 62, 78, 79, 80, 81, 82, 84], 30, follow=True)
        a("hurt", "fall", R(1, 9), 24)
        a("airborne", "fall", R(9, 35), 18, follow=True, plant=True)
        a("knockdown", "fall", R(34, 46), 24, follow=True, plant=True)
        a("getup", "fall", R(70, 94), 28, follow=True, plant=True)
        a("shoot", "shoot", [18, 20, 21, 22, 23, 24, 26, 30, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 52, 56, 80, 81, 82, 83, 84, 86], 30)
        a("super_charge", "gears", [0, 1, 3, 5] + R(6, 26), 24)
        a("super_spin", "gears", R(28, 76), 24, True)
        a("super_end", "gears", [77, 78, 79, 81, 82, 83, 84, 86, 88], 24)
        a("superair_dive", "superair", R(40, 56), 24, True, plant=True)
        a("superair_hit", "superair", R(56, 94), 28)
        a("taunt", "taunt", R(0, 94, 2), 24)
        a("call", "call", R(8, 32) + [32] * 14 + R(70, 92), 24)      # au-delà, le pendule sort de l'image
        return {"dir": "anims_caches", "key": "magenta", "gamma": 0.6, "scale": 78 / 393.0, "hero": 80, "anims": A}
    a("idle", "idle", R(0, 96, 2), 12, True)
    a("walk", "walk", (12, 40), 24, True, x="body")
    a("run", "run", (12, 24), 24, True, x="body")
    a("atk1", "atk12", [3, 4, 5, 6, 7, 8, 9, 10, 12, 16, 36, 37, 38, 39, 40], 30)
    a("atk2", "atk12", [51, 52, 53, 54, 55, 56, 57, 58, 60, 64, 80, 81, 82, 83, 84], 30)
    a("atk3", "atk34", [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 16, 32, 34, 36, 38, 40], 30)
    a("finisher", "atk34", [48, 50, 52, 54, 56, 60, 63, 64, 65, 66, 67, 68, 69, 70, 72, 76, 80, 88, 89, 90, 91, 92], 30)
    a("launcher", "launch", [6, 8, 16, 22, 24, 25, 26, 27, 28, 29, 30, 31, 32, 34, 36, 40, 48, 84, 90, 91, 92], 30)
    a("jump", "jump", R(46, 66), 20, True, plant=True)
    a("land", "jump", [70, 71, 72, 73, 74, 76, 78, 80, 81, 82, 83, 84, 86, 88], 30, plant=True)
    a("air_attack", "air", [36, 38, 40, 41, 42, 43, 44, 45, 46, 48, 50, 54, 58, 62, 66], 30, plant=True)
    a("slide", "slide", [22, 23, 24, 25, 26, 27, 28, 29] + R(30, 80, 2) + [82, 83, 84, 85, 86, 87, 88], 30, k=0.83)
    a("dodge", "dodge", [8, 10, 12, 26, 28, 29, 30, 31] + R(32, 56) + [56, 58, 60, 64, 68, 72, 76, 80], 30, follow=True)
    a("hurt", "fall", R(7, 12), 24)
    a("airborne", "fall", R(12, 42), 18, follow=True, plant=True)
    a("knockdown", "fall", R(41, 52), 24, follow=True, plant=True)
    a("getup", "fall", R(63, 86), 28, follow=True, plant=True)
    a("shoot", "shoot", [4, 5, 6, 7, 8, 12, 16, 20, 22, 24, 25, 26, 27, 28, 29, 30, 32, 34, 38, 44, 52, 60, 64, 72, 76, 78, 80, 82, 84], 30, solo=True)
    a("super_charge", "pies", R(5, 28), 24)
    a("super_spin", "pies", R(28, 76), 36, True, solo=True)      # les tartes lancées : c'est le jeu qui les dessine (droite : images 2 + 12n, gauche : 7 + 12n)
    a("super_end", "pies", R(77, 97, 2), 24)
    a("superair_dive", "superair", R(44, 52), 24, True, plant=True)
    a("superair_hit", "superair", R(52, 96), 28)
    a("taunt", "taunt", R(2, 96, 2), 24)
    a("call", "call", R(8, 94), 24)
    return {"dir": "anims_caches", "key": "green", "gamma": 0.9, "scale": 78 / 393.0, "hero": 80, "anims": A}


def cfg2():
    """Marius, tenue 2 : gilet bordeaux et cape"""
    A = {}
    def a(name, v, f, fps, loop=False, **k):
        A[name] = dict(v="marius2_" + v, f=f, fps=fps, **k)
        if loop: A[name]["loop"] = True
    a("idle", "idle", R(0, 96, 2), 12, True)
    a("walk", "walk", (18, 44), 26, True, x="body")
    a("run", "run", (7, 30), 24, True, x="body")
    a("atk1", "atk12", [1, 2, 3, 4, 5, 6, 7, 8, 10, 33, 35, 37, 39], 30)
    a("atk2", "atk12", [52, 55, 59, 64, 65, 66, 67, 68, 70, 87, 89, 91, 92, 93], 30)
    a("atk3", "atk34", [1, 3, 4, 6, 7, 8, 10, 12, 14, 32, 33, 35, 36, 37], 30)
    a("finisher", "atk34", [46, 48, 49, 50, 51, 52, 53, 54, 57, 58, 59, 60, 61, 62, 63, 64, 70, 76, 82, 84, 85, 86, 87], 30)
    a("launcher", "launch", [14, 18, 22, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 35, 37, 40, 80, 81, 82, 83, 84, 85, 86], 30)
    a("jump", "jump", R(30, 58), 20, True, plant=True)
    a("land", "jump", [62, 63, 64, 65, 67, 69, 70, 72, 76, 80, 82, 84, 86, 88, 90], 30, plant=True)
    a("air_attack", "air", [20, 24, 26, 27, 28, 29, 30, 31, 33, 35, 38, 42, 46, 50], 30, plant=True)
    a("slide", "slide", [28, 29, 30, 31, 32, 33] + R(34, 84, 2) + [84, 85, 86, 87, 88, 90, 92], 30)
    a("dodge", "dodge", [18, 20, 24, 30, 34, 36, 38, 40, 42] + R(43, 67) + [68, 70, 72, 76, 80, 82, 84, 86], 30, follow=True)
    a("hurt", "fall", R(3, 13), 24)
    a("airborne", "fall", R(13, 36), 18, follow=True, plant=True)
    a("knockdown", "fall", R(34, 48), 24, follow=True, plant=True)
    a("getup", "fall", R(76, 96), 28, follow=True, plant=True)
    a("shoot", "shoot", [18, 20, 22, 23, 24, 25, 26, 27, 28, 30, 32, 34, 36, 38, 40, 42, 44, 46, 48, 52, 56, 60, 64, 66, 67, 85, 86, 87, 88], 30)
    a("super_charge", "gears", [0, 4, 7, 8, 9, 10] + R(11, 28), 24)
    a("super_spin", "gears", R(28, 76), 24, True)
    a("super_end", "gears", [77, 78, 79, 80, 81, 82, 83, 84, 86, 88], 24)
    a("superair_dive", "superair", R(31, 46), 24, True, plant=True)
    a("superair_hit", "superair", R(48, 92), 28)
    a("taunt", "taunt", R(0, 94, 2), 24)
    a("call", "call", R(8, 92), 24)
    return {"dir": "anims_caches", "key": "green", "gamma": 0.62, "scale": 78 / 393.0, "hero": 80, "anims": A}


def cfg_mary(n):
    """le Marteau-piqueur de Mary ; k ramène la prise à la taille de sa garde"""
    k = {1: 1.069, 2: 1.062}[n]; v = "mary_drill" if n == 1 else "mary2_drill"
    ch, sp, en = (([0, 4, 6] + R(7, 15) + [16, 20, 23], R(24, 72), [74, 78, 79, 80, 81, 83, 84, 85, 86, 87, 88, 90, 92]) if n == 1
        else ([2] + R(4, 17) + [20], R(32, 74), [76, 77, 78, 79, 80, 82, 84, 85, 86, 87, 88, 90]))
    s = lambda f, fps, loop=False: dict(v=v, f=f, fps=fps, loop=loop, k=k)
    return {"dir": "anims_heroines", "key": "green", "gamma": 0.65, "scale": 75 / 427.0, "hero": 75,
            "anims": {"idle": s([0], 12), "super_charge": s(ch, 24), "super_spin": s(sp, 30, True), "super_end": s(en, 24)}}


def grey(only=None):
    """le film muet n'a que des gris : la vidéo laissait des reflets orangés"""
    d = os.path.join(H.G.OUT, "muet")
    for f in os.listdir(d):
        if f.endswith(".png") and (not only or f[5:-4] in only):
            z = np.asarray(Image.open(os.path.join(d, f)).convert("RGBA")).copy(); z[..., :3] = np.asarray(Image.fromarray(z[..., :3]).convert("L"))[..., None]
            Image.fromarray(z, "RGBA").save(os.path.join(d, f))


def sepia():
    """Le Muet, tenue 2 : la pellicule virée sépia, bretelles et tarte à la cerise en rouge passé au pochoir"""
    a, b = os.path.join(H.G.OUT, "muet"), os.path.join(H.G.OUT, "muet_t2")
    os.makedirs(b, exist_ok=True)
    for f in os.listdir(a):
        if f.endswith(".json"): shutil.copy(os.path.join(a, f), b)
        if f.endswith(".png"):
            z = np.asarray(Image.open(os.path.join(a, f)).convert("RGBA")).astype(np.float32); g = z[..., 0] / 255
            ramp = np.array([[26, 12, 8], [116, 66, 34], [206, 150, 86], [255, 240, 205]], np.float32)
            z[..., :3] = np.dstack([np.interp(g, [0, 0.38, 0.72, 1], ramp[:, c]) for c in range(3)])
            Image.fromarray(z.astype(np.uint8), "RGBA").save(os.path.join(b, f))


def two_arms():
    """La Bataille de tartes : la vidéo lui donnait un 3e bras (une tarte dans le dos) aux lancers arrière, et des bras fondus entre deux poses.
    Un seul tour de 12 images, toutes propres : la tarte en main, lancer devant (image 2), lancer derrière (image 7), la tarte en main."""
    d = os.path.join(H.G.OUT, "muet"); jp = os.path.join(d, "muet.json"); J = json.load(open(jp)); a, c = J["anims"]["super_spin"], J["anims"]["super_charge"]
    if a["frames"] != 48: return
    ta, tc = (Image.open(os.path.join(d, x["file"])).convert("RGBA") for x in (a, c)); r = a["res"]; w, h, up = int(a["w"] * r), int((a["h"] + 2) * r), 2 * r      # 2 de plus en haut : le seau
    T = Image.new("RGBA", (w * 12, h)); off = tuple(int((a["origin"][k] - c["origin"][k]) * r) for k in (0, 1))
    for i, (n, j) in enumerate([("c", 22), ("a", 2), ("a", 2), ("a", 3), ("a", 4), ("a", 5), ("a", 6), ("a", 44), ("a", 45), ("a", 46), ("a", 47), ("c", 20)]):
        z = sprite(None, ta, a, j) if n == "a" else sprite(None, tc, c, j); T.paste(z, (i * w, up) if n == "a" else (i * w + off[0], up + off[1]))
    T.save(os.path.join(d, a["file"])); a["frames"] = 12; a["h"] += 2; a["origin"][1] += 2; a.pop("t"); a.pop("cols", None); json.dump(J, open(jp, "w"), indent=1); trim_sheets.trim(jp.replace(os.sep, "/"))


HOME = {"marius": "marius", "marius_t2": "marius", "muet": "muet", "meca": "meca", "meca_t2": "meca"}


def conf(t):
    return cfg(t) if t in ("marius", "muet") else (cfg2() if t == "marius_t2" else cfg_mary(1 if t == "meca" else 2))


def one(t, name):
    """refait une planche dans un dossier à part, puis la pose dans assets/characters/<t>"""
    h = HOME[t]; c = conf(t); out = H.G.OUT
    H.cfg = lambda _h: conf(t)
    if t == "marius_t2": H.VICT = {"marius": "marius2_vict"}
    with tempfile.TemporaryDirectory() as tmp:
        H.G.OUT = tmp; os.makedirs(os.path.join(tmp, h))
        _n, d = H.one(h, name)
        os.makedirs(os.path.join(out, t), exist_ok=True)
        for f in os.listdir(os.path.join(tmp, h)): shutil.move(os.path.join(tmp, h, f), os.path.join(out, t, f))
        H.G.OUT = out
    return name, d


if __name__ == "__main__":
    T = [a for a in sys.argv[1:] if a in HOME]
    only = [a for a in sys.argv[1:] if a not in HOME and a not in ("muet_t2", "deux_bras")]
    with ProcessPoolExecutor(4) as pool:
        J = [(t, pool.submit(one, t, n)) for t in T for n in [x for x in conf(t)["anims"] if x != "idle" or not t.startswith("meca")] + ([] if t.startswith("meca") else ["victory"]) if not only or n in only]
        for t in T:
            jp = os.path.join(H.G.OUT, t, HOME[t] + ".json")
            m = json.load(open(jp)) if os.path.exists(jp) else {"character": HOME[t], "standing_height": conf(t)["hero"], "anims": {}}
            for k, j in J:
                if k == t and j.result()[1]: m["anims"][j.result()[0]] = j.result()[1]
            json.dump(m, open(jp, "w"), indent=1)
    if "muet" in T: grey(only)
    if "muet" in T or "deux_bras" in sys.argv: two_arms()
    if "muet_t2" in sys.argv: sepia()
