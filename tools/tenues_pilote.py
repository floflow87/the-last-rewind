"""Tenue 2 d'un héros, étape 1 : rejoue ses planches actuelles sur fond vert, en vidéo, pour que Higgsfield (Seedance, mode video_edit)
change le costume sans toucher aux gestes.  Usage : python tools/tenues_pilote.py HEROS DOSSIER_SORTIE NOM_CLIP anim [anim ...]

Chaque image de planche est tenue HOLD images de vidéo (24 i/s). Le plan (image de vidéo -> animation, image) est rangé à côté du clip
(DOSSIER_SORTIE/NOM_CLIP.json) : tools/build_tenues.py s'en sert pour redécouper le résultat."""
import json, os, subprocess, sys
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, PX, HOLD = 1280, 720, 5, 2      # PX : pixels de vidéo par unité de jeu
GREEN = (0, 200, 0)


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
    if n == "victory":
        a = json.load(open(os.path.join(d, "victory_panel.json"))); a["res"] = 1; a["k"] = 2.0 / PX * min(1.0, 640.0 / a["w"], 335.0 / a["h"])
    else:
        a = json.load(open(os.path.join(d, hero + ".json")))["anims"][n]; a["k"] = 1.0
    return a, Image.open(os.path.join(d, a["file"])).convert("RGBA")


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
                w, h = size(a); ox, oy = round(x + (cw - w) / 2), H - (20 if n == "victory" else 40) - h
                for i in range(a["frames"]):
                    s = sprite(None, tex, a, i).resize((w, h), Image.LANCZOS)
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
