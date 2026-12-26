"""Tenue 2 d'un héros, étape 1 : rejoue ses planches actuelles sur fond vert, en vidéo, pour que Higgsfield (Seedance, mode video_edit)
change le costume sans toucher aux gestes.  Usage : python tools/tenues_pilote.py HEROS DOSSIER_SORTIE NOM_CLIP anim [anim ...]

Chaque image de planche est tenue HOLD images de vidéo (24 i/s). Le plan (image de vidéo -> animation, image) est rangé à côté du clip
(DOSSIER_SORTIE/NOM_CLIP.json) : tools/build_tenues.py s'en sert pour redécouper le résultat."""
import json, os, subprocess, sys
import numpy as np
from PIL import Image
from scipy import ndimage
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, PX, HOLD = 1280, 720, 5, 2      # PX : pixels de vidéo par unité de jeu
GREEN = (0, 200, 0)
PANELS = ("victory", "select")      # vidéos de victoire et d'entrée (<nom>_panel.json)


def sprite(d, tex, a, i):
    """image i d'une planche, entière (planches rognées comprises)"""
    r = a.get("res", 1)
    if "t" in a:
        t = a["t"][i * 6:i * 6 + 6]
        o = Image.new("RGBA", (round(a["w"] * r), round(a["h"] * r)))
        o.paste(tex.crop((t[0], t[1], t[0] + t[2], t[1] + t[3])), (round(t[4]), round(t[5])))
        return o
    c = a.get("cols", 10 ** 6)
    w, h = round(a["w"] * r), round(a["h"] * r)
    return tex.crop((i % c * w, i // c * h, i % c * w + w, i // c * h + h))


def load(hero, n):
    """fiche et planche d'une animation ; "victory" = la vidéo de victoire (victory_panel), ramenée à la même forme"""
    d = os.path.join(ROOT, "assets", "characters", hero)
    if n in PANELS:
        a = json.load(open(os.path.join(d, n + "_panel.json"))); a["res"] = 1
        a["k"] = 2.0 / PX * (min(1.0, 640.0 / a["w"], 335.0 / a["h"]) if hero == "gravel" else min(0.65, 335.0 / a["h"]))
    else:
        a = json.load(open(os.path.join(d, hero + ".json")))["anims"][n]; a["k"] = min(1.0, 248.0 / a["w"], 134.0 / a["h"])
    return a, Image.open(os.path.join(d, a["file"])).convert("RGBA")


def no_visor(m, n, skin=False):
    """Kade-Cop : la visière rouge éteinte, sinon l'homme sans casque garde un œil rouge (sauf quand la planche porte des éclats rouges).
    Sur le casque elle devient sombre (couleur peau sur le rendu) ; la lueur qui déborde dans le vide disparaît."""
    if n in ("airborne", "hurt"): return m
    a = np.asarray(m).astype(np.int16).copy(); r, g, b, al = (a[..., k] for k in range(4))
    red = (r > (75 if skin else 110)) & (g < r * (0.3 if skin else 0.42)) & (b < r * (0.6 if skin else 0.5)) & (al > 20)
    if skin: red &= b > g
    else: red |= ndimage.binary_dilation((r > 200) & red, iterations=5) & (r > 90) & (g < r * 0.6)
    red = ndimage.binary_opening(red, iterations=1); red = ndimage.binary_fill_holes(red)
    if not red.any(): return m
    solid = np.pad((al > 200) & ~red, 20); solid = ndimage.binary_closing(solid, ndimage.generate_binary_structure(2, 1), iterations=9)[20:-20, 20:-20]
    if not skin:      # l'éclat de l'œil couvre la figure : on garde la forme de la tête, en ovale derrière l'œil
        ys, xs = np.where(red & (r >= r[red].max() - 25)); R = 9 * PX; yy, xx = np.indices(red.shape)
        solid |= ((xx - np.median(xs) + R * 0.45) / R) ** 2 + ((yy - np.median(ys)) / (R * 1.05)) ** 2 < 1
    if skin: a[red & solid & (r > 110), :3] = (104, 66, 48)
    else: a[red & solid, :3] = (52, 34, 30)
    a[ndimage.binary_dilation(red, iterations=2) & ~solid, 3] = 0
    return Image.fromarray(a.astype(np.uint8), "RGBA")


if __name__ == "__main__":
    # "/" : animations jouées côte à côte ; "|" : la suite, avec un autre partage de l'image ; "x1" en tête de partie : une image de vidéo par pose
    hero, out, clip, spec = sys.argv[1], sys.argv[2], sys.argv[3], " ".join(sys.argv[4:])
    os.makedirs(out, exist_ok=True)
    plan, t0, parts = [], 0, []
    for sec in spec.split("|"):
        hold = HOLD
        if sec.split()[0] == "x1": hold, sec = 1, sec.replace("x1", "", 1)
        cols = [[(n,) + load(hero, n) for n in c.split()] for c in sec.split("/")]
        size = lambda a: (round(a["w"] * PX * a["k"]), round(a["h"] * PX * a["k"]))
        ws = [max(size(a)[0] for _, a, _ in c) for c in cols]
        gap = (W - sum(ws)) / (len(ws) + 1)
        assert gap >= 0, (sec, ws)
        T, x = 0, gap
        seqs = []
        for c, cw in zip(cols, ws):
            seq = []
            for n, a, tex in c:
                w, h = size(a); ox, oy = round(x + (cw - w) / 2), H - (20 if n in PANELS else 40) - h
                for i in range(a["frames"]):
                    s = sprite(None, tex, a, i).resize((w, h), Image.LANCZOS)
                    if hero == "flic": s = no_visor(s, n)
                    plan.append([n, i, t0 + len(seq) + hold - 1, ox, oy, w, h]); seq += [(s, ox, oy)] * hold
            seqs.append(seq); x += cw + gap; T = max(T, len(seq))
        parts.append((T, seqs)); t0 += T
    p = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", "24", "-i", "-",
        "-c:v", "libx264", "-crf", "10", "-pix_fmt", "yuv420p", os.path.join(out, clip + ".mp4")], stdin=subprocess.PIPE)
    for k, (T, seqs) in enumerate(parts):
        if k == len(parts) - 1: T += max(0, 97 - t0)
        for t in range(T):
            g = Image.new("RGB", (W, H), GREEN)
            for q in seqs:
                s, ox, oy = q[min(t, len(q) - 1)]; g.paste(s, (ox, oy), s)
            p.stdin.write(g.tobytes())
    p.stdin.close(); p.wait()
    json.dump({"hero": hero, "plan": plan}, open(os.path.join(out, clip + ".json"), "w"))
    n = max(97, t0); print(clip, n, "images", round(n / 24, 2), "s, environ", round(n / 24 * 7.2), "crédits")
