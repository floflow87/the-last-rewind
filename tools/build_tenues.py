"""Tenue 2 d'un héros, étape 2 : redécoupe les vidéos rendues par Higgsfield en planches assets/characters/<héros>_t2.
Mêmes cases, mêmes origines, mêmes durées que la tenue d'origine : les coups (scripts/moves.gd) n'ont rien à savoir.

Usage : python tools/build_tenues.py HEROS DOSSIER_PLANS DOSSIER_VIDEOS clip [clip ...]   (voir tools/tenues_pilote.py)"""
import json, os, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
import trim_sheets
from tenues_pilote import ROOT, W, H, load, sprite


def key(a):
    """fond vert -> transparence, sans liseré vert"""
    a = a.astype(np.float32)
    rb = np.maximum(a[..., 0], a[..., 2])
    ex = a[..., 1] - rb                                   # excès de vert : ~190 sur le fond, <= 25 sur le personnage (kaki compris)
    al = np.clip((120 - ex) / 85.0, 0, 1)
    solid = al > 0.55
    lab, n = ndimage.label(solid)
    if n:
        size = ndimage.sum(solid, lab, range(1, n + 1))
        for k in np.where(size < 14)[0]:                  # poussières de compression
            al[ndimage.binary_dilation(lab == k + 1, iterations=2) & (lab != 0) | (lab == k + 1)] = 0
    # couleur des bords : on retire la part de vert, puis le vert ne dépasse jamais les deux autres canaux
    bg = np.array([0, 200, 0], np.float32)
    c = np.where(al[..., None] > 0.02, (a - bg * (1 - al[..., None])) / np.maximum(al[..., None], 0.25), 0)
    c = np.clip(c, 0, 255)
    edge = ndimage.minimum_filter(al, 5) < 0.95
    g = np.minimum(c[..., 1], np.maximum(c[..., 0], c[..., 2]) + np.where(edge, 0, 14))
    c[..., 1] = g
    return np.dstack([c, al * 255])


def frames(path):
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-vf", f"scale={W}:{H}:flags=lanczos", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(r, np.uint8).reshape(-1, H, W, 3)


def small(p, w, h):
    q = p.copy(); q[..., :3] *= q[..., 3:] / 255.0
    o = np.dstack([np.asarray(Image.fromarray(q[..., c]).resize((w, h), Image.LANCZOS)) for c in range(4)])
    al = np.clip(o[..., 3:], 0, 255)
    o[..., :3] = np.where(al > 1, o[..., :3] * 255 / np.maximum(al, 1), 0); o[..., 3:] = al
    return Image.fromarray(np.clip(o, 0, 255).astype(np.uint8), "RGBA")


def masks(hero, n, w, h):
    """silhouettes de la tenue d'origine, au quart, dans la case de la vidéo"""
    a, tex = load(hero, n)
    return [np.asarray(sprite(None, tex, a, i).getchannel("A").resize((w // 4, h // 4), Image.BOX)) > 128 for i in range(a["frames"])]


def quart(m, w, h):
    return np.asarray(Image.fromarray(m.astype(np.uint8) * 255).resize((w // 4, h // 4), Image.BOX)) > 128


def widen(f, k):
    """Seedance resserre l'image d'environ 2 % en largeur, vers le centre : on la rouvre"""
    if k == 1.0: return f
    w = round(W * k); x = (w - W) // 2
    return np.asarray(Image.fromarray(f).resize((w, H), Image.LANCZOS))[:, x:x + W]


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://%s"

[params]

compress/mode=%d
compress/lossy_quality=0.9
mipmaps/generate=false
process/fix_alpha_border=true
detect_3d/compress_to=0
"""


def iou(a, b):
    return (a & b).sum() / max(1, (a | b).sum())


def align(M, C, at):
    """image de vidéo à prendre pour chaque pose : la plus ressemblante autour de l'heure prévue, sans jamais revenir en arrière"""
    n, D = len(M), range(-8, 9)
    sc = np.full((n, len(D)), -9.0)
    for i in range(n):
        for j, dt in enumerate(D):
            t = at[i] + dt
            if 0 <= t < len(C): sc[i, j] = iou(M[i], C[t]) - 0.002 * abs(dt)
            elif t >= len(C) and dt == -8: sc[i, j] = -1.0      # la vidéo rendue finit plus tôt : on garde sa dernière image
    best = sc.copy(); prev = np.zeros((n, len(D)), int)
    for i in range(1, n):
        for j, dt in enumerate(D):
            ok = [k for k, e in enumerate(D) if at[i - 1] + e <= at[i] + dt]
            k = max(ok, key=lambda q: best[i - 1, q]) if ok else 0
            best[i, j] += best[i - 1, k] if ok else -99; prev[i, j] = k
    j = int(best[-1].argmax()); out = [0] * n
    for i in range(n - 1, -1, -1):
        out[i] = min(len(C) - 1, at[i] + D[j]); q = sc[i, j]; j = prev[i, j]
    return out, [iou(M[i], C[out[i]]) for i in range(n)]


def one(job):
    """une animation : ses images recadrées, à la bonne pose"""
    hero, n, F, P, k = job
    P = sorted(P, key=lambda e: e[1]); at = [e[2] for e in P]; ox, oy, w, h = P[0][3:]
    a, _ = load(hero, n); r = a.get("res", 1)
    cw, ch = round(a["w"] * r), round(a["h"] * r)
    lo = max(0, at[0] - 8); K = {}
    y0, x0 = max(0, oy), max(0, ox)
    for t in range(lo, min(lo + len(F), at[-1] + 9)):
        c = key(widen(F[t - lo], k)[y0:oy + h, x0:ox + w])
        K[t] = np.pad(c, ((y0 - oy, h - (y0 - oy) - c.shape[0]), (x0 - ox, w - (x0 - ox) - c.shape[1]), (0, 0)))
        if n in ("enter", "victory"):      # poussières de l'ancien détourage
            lab, m = ndimage.label(K[t][..., 3] > 40); z = np.bincount(lab.ravel()); K[t][(z < 220)[lab]] = 0
    T = max(K) + 1
    C = [quart(K[t][..., 3] > 128, w, h) if t in K else np.zeros((h // 4, w // 4), bool) for t in range(T)]
    M = masks(hero, n, w, h); took, q = align(M, C, at)
    im = [K[t] for t in took]
    for i, t in enumerate(took):
        if q[i] < 0.85 and (M[i] & C[t]).sum() > 0.93 * M[i].sum():      # la bonne pose, mais avec un éclat que l'original n'a plus : on l'ôte
            m = Image.fromarray(M[i].astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(9)).resize((w, h))
            im[i] = im[i].copy(); im[i][np.asarray(m) < 128] = 0
    return n, [small(c, cw, ch) for c in im], [x - y for x, y in zip(took, at)], q


if __name__ == "__main__":
    hero, pdir, vdir, clips = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
    src = json.load(open(os.path.join(ROOT, "assets", "characters", hero, hero + ".json")))
    out = os.path.join(ROOT, "assets", "characters", hero + "_t2"); os.makedirs(out, exist_ok=True)
    jp = os.path.join(out, hero + ".json")
    old = json.load(open(jp))["anims"] if os.path.exists(jp) else {}
    with ProcessPoolExecutor(4) as pool:
        for clip in clips:
            plan = json.load(open(os.path.join(pdir, clip + ".json")))["plan"]
            F = frames(os.path.join(vdir, clip + ".mp4"))
            # resserrement : la largeur qui superpose le mieux une douzaine de poses
            some = plan[::max(1, len(plan) // 12)]; M = {}
            def fit(k):
                s = 0
                for n, i, t, ox, oy, w, h in some:
                    if n not in M: M[n] = masks(hero, n, w, h)
                    c = key(widen(F[min(t, len(F) - 1)], k)[max(0, oy):oy + h, max(0, ox):ox + w])[..., 3] > 128
                    c = np.pad(c, ((max(0, -oy), 0), (max(0, -ox), 0)))
                    c = np.pad(c, ((0, h - c.shape[0]), (0, w - c.shape[1])))
                    s += iou(M[n][i], quart(c, w, h))
                return s / len(some)
            sc = {k: fit(k) for k in (1.0, 1.005, 1.01, 1.015, 1.02, 1.025, 1.03)}
            k = max(sc, key=sc.get); print(clip, len(F), "images, largeur x", k, {a: round(b, 3) for a, b in sc.items()})
            jobs = []
            for n in dict.fromkeys(e[0] for e in plan):
                P = [e for e in plan if e[0] == n]; t = [e[2] for e in P]
                jobs.append((hero, n, F[max(0, min(t) - 8):max(t) + 9], P, k))
            for n, im, dt, q in pool.map(one, jobs):
                print(f"  {n:12} décalage {min(dt)}..{max(dt)}, ressemblance min %.2f (pose %d) moy %.2f" % (min(q), int(np.argmin(q)), sum(q) / len(q)))
                a, _ = load(hero, n); w, h = im[0].size
                cols = a["cols"] if n == "victory" else max(1, 8192 // w)
                S = Image.new("RGBA", (w * min(cols, len(im)), h * ((len(im) - 1) // cols + 1)))
                for i, m in enumerate(im): S.paste(m, (i % cols * w, i // cols * h))
                f = a["file"] if n == "victory" else f"{hero}_{n}.png"
                S.save(os.path.join(out, f))
                if not os.path.exists(os.path.join(out, f + ".import")):
                    open(os.path.join(out, f + ".import"), "w").write(IMPORT % (f"assets/characters/{hero}_t2/{f}", 4 if n == "victory" else 1))  # la victoire en Basis, comme l'originale
                if n == "victory":
                    json.dump({x: v for x, v in a.items() if x not in ("res", "k")}, open(os.path.join(out, "victory_panel.json"), "w"))
                else:
                    old[n] = {x: v for x, v in src["anims"][n].items() if x not in ("t", "cols")} | {"file": f} | ({"cols": cols} if cols < len(im) else {})
    json.dump({**{x: v for x, v in src.items() if x != "anims"}, "anims": {n: old[n] for n in src["anims"] if n in old}}, open(jp, "w"), indent=1)
    trim_sheets.trim(jp)
    print("manquent :", [n for n in src["anims"] if n not in old])
