"""Mary Poppistons (meca) et Lagertha (barbare) : vidéos Higgsfield 480p de docs/higgsfield/anims_heroines -> planches de héros.

Usage : python tools/build_heroines.py [meca|barbare] [animation ...]   puis   godot --headless --import"""
import json, os, shutil, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
import build_gladiators as G
from build_gladiators import R

G.OUT = os.path.join(G.ROOT, "assets", "characters")
G.RES = 4
VICT = {"meca": "mary_vict", "barbare": "lagertha_vict", "marius": "marius_vict", "muet": "muet_vict"}


def cycle(tmp, v, a, lo, hi):
    """boucle la plus fidèle d'une marche : image de départ et période où la vidéo se ressemble le plus"""
    f = G.frames(v, range(a, 96), tmp)
    q = [np.asarray(Image.fromarray(np.clip(x[..., :3] * x[..., 3:] / 255, 0, 255).astype(np.uint8)).resize((160, 90))).astype(float) for x in f]
    best = min(((sum(np.abs(q[i + d] - q[i + d + p]).mean() for d in (0, 1, 2)), i, p) for p in range(lo, hi) for i in range(len(q) - p - 3)))
    print(v, "boucle", best[1] + a, "+", best[2])
    return R(best[1] + a, best[1] + a + best[2])


def cfg(h):
    m = h == "meca"
    n = "mary_" if m else "lagertha_"
    A = {}
    def a(name, v, f, fps, loop=False, **k):
        A[name] = dict(v=n + v, f=f, fps=fps, **k)
        if loop: A[name]["loop"] = True
    a("idle", "idle", R(0, 96, 2), 12, True)
    a("walk", "walk", (18, 40), 24, True, x="body")
    a("run", "run", (12, 30), 24, True, x="body")
    if m:
        a("atk1", "atk12", R(3, 11) + [12, 33, 34, 35, 36, 37], 30)
        a("atk2", "atk12", [46, 47, 48, 49, 50, 57, 58, 59, 60, 61, 62, 64, 90, 91, 92, 93, 94], 30)
        a("atk3", "atk34", R(6, 13) + [14, 16, 32, 33, 34, 35, 36], 30)
        a("finisher", "atk34", [49, 50, 51, 52, 53, 60, 61, 62, 63, 64, 65, 66, 67, 68, 72, 78, 88, 89, 90, 91, 92, 93], 30)
        a("launcher", "launch", [1, 2, 3, 4, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 36, 40, 46, 84, 85, 86, 87, 88, 90], 30)
        a("jump", "jump", R(34, 60), 20, True, plant=True)
        a("land", "jump", [63, 64, 65, 66, 67, 70, 74, 78, 80, 82, 83, 84, 85, 86, 88], 30, plant=True)
        a("air_attack", "air", [24, 30, 36, 37, 38, 39, 40, 41, 42, 44, 48, 54, 78, 79, 80], 30, plant=True)
        a("slide", "slide", [26, 27, 28, 29] + R(30, 80, 2) + [80, 81, 82, 84, 86, 87, 88, 89], 30)
        a("dodge", "dodge", [3, 4, 6, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 56, 58, 60, 61, 62, 64, 78, 80, 81, 82, 83], 30, follow=True)
        a("hurt", "fall", R(1, 12), 24)
        a("airborne", "fall", R(13, 31), 18, follow=True, plant=True)
        a("knockdown", "fall", R(30, 40), 24, follow=True, plant=True)
        a("getup", "fall", R(68, 96), 28, follow=True, plant=True)
        a("shoot", "shoot", [14, 15, 16, 17, 18, 19, 20, 22, 24, 56, 57, 58, 59, 60, 61, 62, 63, 64, 66, 70, 75, 76, 77, 78, 79, 80, 82], 30)
        a("super_charge", "super", R(4, 46), 24)
        a("super_spin", "super", R(50, 73), 30, True, x="body")
        a("superair_dive", "superair", R(38, 55), 24, True, plant=True)
        a("superair_hit", "superair", R(56, 96), 28)
        a("taunt", "taunt", R(0, 96, 2), 24)
        a("call", "call", R(38, 52) + R(52, 62, 2), 24)
        a("build", "build", R(4, 96), 24)
    else:
        a("atk1", "atk12", [2, 4, 5, 6, 7, 8, 9, 10, 12, 32, 33, 34, 35, 36], 30)
        a("atk2", "atk12", [46, 47, 48, 49, 50, 57, 58, 59, 60, 61, 62, 63, 64, 66, 84, 85, 86, 87, 88], 30)
        a("atk3", "atk34", [4, 5, 6, 7, 8, 9, 10, 12, 14, 16, 18, 30, 32, 33, 34, 35], 30)
        a("finisher", "atk34", [44, 45, 46, 47, 48, 49, 50, 60, 61, 62, 63, 64, 65, 66, 68, 70, 72, 78, 86, 87, 88, 89, 90, 91, 92], 30)
        a("launcher", "launch", [6, 7, 8, 9, 10, 12, 16, 34, 35, 36, 37, 38, 39, 40, 41, 42, 44, 48, 82, 83, 84, 85, 86, 87, 88], 30)
        a("jump", "jump", R(28, 58), 20, True, plant=True)
        a("land", "jump", [62, 63, 64, 65, 66, 67, 68, 70, 74, 78, 80, 82, 83, 84, 86, 88], 30, plant=True)
        a("air_attack", "air", [14, 24, 27, 28, 29, 30, 31, 32, 33, 34, 38, 44, 50, 68, 69, 70], 30, plant=True)
        a("slide", "slide", R(26, 83, 2) + [83, 84, 85, 86, 88], 30, follow=True)
        a("dodge", "dodge", [2, 4, 5, 6, 8, 28, 29, 30, 31, 32, 34, 36, 38, 40, 42, 44, 46, 48, 50, 52, 53, 54, 56, 58, 62, 73, 74, 75, 76, 77, 78], 30, follow=True)
        a("hurt", "fall", R(1, 13), 24)
        a("airborne", "fall", R(23, 44), 18, follow=True, plant=True)
        a("knockdown", "fall", R(42, 54), 24, follow=True, plant=True)
        a("getup", "fall", R(70, 96), 28, follow=True, plant=True)
        a("shoot", "shoot", [16, 18, 20, 22, 24, 26, 36, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 50, 54, 60, 78, 80, 82, 84, 86], 30, solo=True)
        a("super_charge", "super", R(4, 37), 24)
        a("super_spin", "super", R(40, 73), 30, True, x="body")
        a("superair_dive", "superair", R(32, 56), 24, True, plant=True)
        a("superair_hit", "superair", R(59, 94), 28)
        a("taunt", "taunt", R(0, 94, 2), 24)
        a("call", "call", R(3, 48), 24)
        a("split", "split", R(2, 96), 24)
    # hauteurs en jeu : Mary 75 unités, Lagertha 93 ; dans les vidéos agrandies (1280 x 720) elles font toutes deux environ 427 px
    return {"dir": "anims_heroines", "key": "green", "gamma": 0.65 if m else 0.56, "scale": (75 if m else 93) / 427.0, "hero": 75 if m else 93, "anims": A}


def victory(h, tmp):
    v = VICT[h]
    f = G.frames(v, R(0, 96, 2), tmp)
    x0 = min(np.where((q[..., 3] > 8).any(0))[0].min() for q in f) - 6
    x1 = max(np.where((q[..., 3] > 8).any(0))[0].max() for q in f) + 6
    fx, ground = G.feet(f[-1])
    k = 360 / 700.0
    w, hh, cols = int((x1 - x0) * k), 360, 12
    S = Image.new("RGBA", (w * cols, hh * 4))
    for i, q in enumerate(f):
        p = q.copy(); p[..., :3] *= p[..., 3:] / 255.0
        p = p[720 - 700:, max(0, x0):x1]
        o = np.dstack([np.asarray(Image.fromarray(p[..., c]).resize((w, hh), Image.LANCZOS)) for c in range(4)])
        al = np.clip(o[..., 3:], 0, 255); o[..., :3] = np.where(al > 1, o[..., :3] * 255 / np.maximum(al, 1), 0); o[..., 3:] = al
        S.paste(Image.fromarray(np.clip(o, 0, 255).astype(np.uint8), "RGBA"), ((i % cols) * w, (i // cols) * hh))
    d = os.path.join(G.OUT, h)
    S.save(os.path.join(d, h + "_victory_panel.png"))
    top = np.where((f[-1][..., 3] > 128).sum(1) > 6)[0].min()
    json.dump({"file": h + "_victory_panel.png", "frames": 48, "w": w, "h": hh, "cols": cols, "fps": 12, "feet_x": round((fx - x0) / (x1 - x0), 3),
               "height": round(float(ground - top) * k, 1), "feet_y": round(float(ground - 20) / 700, 3)}, open(os.path.join(d, "victory_panel.json"), "w"))


def one(h, name):
    """une planche (ou "victory") ; rend sa fiche"""
    with tempfile.TemporaryDirectory() as tmp:
        c = cfg(h)
        G.GAMMA, G.DIR, G.KEY = c["gamma"], c["dir"], c["key"]
        if name == "victory":
            victory(h, tmp)
            return name, None
        s = c["anims"][name]
        if name in ("walk", "run"):
            s["f"] = cycle(tmp, s["v"], s.pop("from", 10), *s["f"])
        out = G.OUT
        G.OUT = os.path.join(tmp, "out")
        idle = dict(c["anims"]["idle"], f=[0])
        c["anims"] = {"idle": idle, name: s} if name != "idle" else {"idle": s}
        G.build(h, c, tmp)
        d = json.load(open(os.path.join(G.OUT, h, h + ".json")))["anims"][name]
        os.makedirs(os.path.join(out, h), exist_ok=True)
        shutil.move(os.path.join(G.OUT, h, d["file"]), os.path.join(out, h, d["file"]))
        G.OUT = out
        return name, d


def run(HS):
    hs = [a for a in sys.argv[1:] if a in HS] or list(HS)
    only = [a for a in sys.argv[1:] if a not in hs]
    with ProcessPoolExecutor(4) as pool:
        jobs = [(h, pool.submit(one, h, n)) for h in hs for n in list(cfg(h)["anims"]) + ["victory"] if not only or n in only]
        for h in hs:
            jp = os.path.join(G.OUT, h, h + ".json")
            old = json.load(open(jp))["anims"] if os.path.exists(jp) else {}
            for k, j in jobs:
                if k == h and j.result()[1]: old[j.result()[0]] = j.result()[1]
            c = cfg(h)
            json.dump({"character": h, "standing_height": c["hero"], "anims": {n: old[n] for n in c["anims"] if n in old}}, open(jp, "w"), indent=1)


if __name__ == "__main__":
    run(("meca", "barbare"))
