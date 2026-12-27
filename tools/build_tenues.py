"""Tenue 2 d'un héros, étape 2 : redécoupe les vidéos rendues par Higgsfield en planches assets/characters/<héros>_t2.
Mêmes cases, mêmes origines, mêmes durées que la tenue d'origine : les coups (scripts/moves.gd) n'ont rien à savoir.

Usage : python tools/build_tenues.py HEROS DOSSIER_PLANS DOSSIER_VIDEOS clip [clip ...]   (voir tools/tenues_pilote.py)"""
import json, os, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
import trim_sheets
from tenues_pilote import ROOT, W, H, PX, PANELS, load, no_visor, sprite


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


def masks(hero, n, w, h, p=0):
    """silhouettes de la tenue d'origine, au quart, dans la case de la vidéo (p : marge ajoutée à gauche, à droite et en haut)"""
    a, tex = load(hero, n); out = []
    for i in range(a["frames"]):
        m = Image.new("L", (w, h)); m.paste(sprite(None, tex, a, i).getchannel("A").resize((w - 2 * p, h - p), Image.BOX), (p, p))
        out.append(np.asarray(m.resize((w // 4, h // 4), Image.BOX)) > 128)
    return out


MARGE = 16      # unités de jeu ajoutées autour de l'ancienne case : un chapeau ou une tresse dépasse l'ancienne silhouette


def marge(hero, n):
    return 0 if n in PANELS or (hero, n) in HALO else 28 if hero == "wu" else MARGE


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


def plug(im):
    """Kade : l'éclair troue l'ancienne planche au milieu du corps ; les trous du manteau redeviennent bleu nuit"""
    a = np.asarray(im).astype(np.float32); o = a[..., 3] / 255
    full = ndimage.binary_fill_holes(ndimage.binary_closing(np.pad(o > 0.6, 12), iterations=6))[12:-12, 12:-12]
    full = ndimage.binary_opening(full, iterations=5)      # le bâton est coupé : l'éclair ne compte pas comme du corps
    lab, m = ndimage.label(full); z = np.bincount(lab.ravel()); z[0] = 0
    full = ndimage.binary_erosion(lab == z.argmax(), iterations=1)
    k = (np.where(full, 1 - o, 0))[..., None]; navy = np.array([22, 28, 46], np.float32)
    al = np.where(full, 1, o); c = (a[..., :3] * o[..., None] + navy * k) / np.maximum(o[..., None] + k, 0.01)
    return Image.fromarray(np.dstack([np.where(al[..., None] > 0, c, 0), al * 255]).clip(0, 255).astype(np.uint8), "RGBA")


def skin(im):
    """Kade : la peau tirait sur le rouge brique, on la ramène au brun"""
    a = np.asarray(im).astype(np.float32); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    k = np.clip((r - g * 1.45) / (r * 0.2 + 1), 0, 1) * ((r > 38) & (r < 185) & (b < g * 1.25))
    a[..., 1] = g + k * np.maximum(0, r * 0.62 - g); a[..., 2] = b + k * np.maximum(0, r * 0.45 - b)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def blue(im):
    """Kade : l'éclair translucide a bu le fond vert ; le turquoise redevient bleu"""
    a = np.asarray(im).astype(np.float32); r, g, b = a[..., 0], a[..., 1], a[..., 2]
    k = np.clip((g - r - 12) / 20, 0, 1) * np.clip((g - b * 0.86) / (g * 0.06 + 1), 0, 1); v = np.maximum(g, b)
    a[..., 1] = g + k * (v * 0.84 - g); a[..., 2] = b + k * (np.minimum(255, v * 1.05) - b)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def heads(im, ref, todo, reach, far=12):
    """Kade immobile : l'éclat rouge de l'œil a gâché quelques têtes ; on y pose celle de la pose REF, recalée sur le crâne"""
    a = np.asarray(im[ref]).astype(int); r, g, b, al = (a[..., k] for k in range(4)); H0 = im[0].height
    s = ndimage.binary_opening((al > 200) & (r > 60) & (r < 200) & (g > r * 0.5) & (g < r * 0.8) & (b < g * 1.02), iterations=2)
    lab, m = ndimage.label(s); top = np.where(s.any(1))[0][0]; q = lab == lab[top][lab[top] > 0][0]
    ys, xs = np.where(q); u = HEADU; x0, y0 = xs.min() - 2, ys.min() - 3; x1, y1 = xs.max() + 4, min(ys.max(), ys.min() + round(16 * u))
    hd = im[ref].crop((x0, y0, x1, y1)); A = al[y0:y1, x0:x0 + (x1 - x0) // 2] > 128; ext = round(26 * u); out = list(im)
    # les bords du dessous se fondent dans le col
    m = np.full((y1 - y0, x1 - x0), 255, np.uint8); m[-3:] = np.array([190, 120, 50])[:, None]
    for i in todo:
        B = np.asarray(im[i])[..., 3] > 128; best = max(((B[y0 + v:y1 + v, x0 + h:x0 + h + A.shape[1]] == A).mean() - 0.001 * (abs(h) + abs(v)), h, v) for h in range(-far, far + 1) for v in range(-far, far + 1) if y0 + v >= 0 and x0 + h >= 0)
        _, h, v = best; c = np.asarray(im[i]).copy(); c[max(0, y0 + v - 6):y1 + v - 3, x0 + h:x1 + h + ext] = 0; c = Image.fromarray(c)
        under = Image.new("RGBA", c.size); body = im[ref].crop((0, y1 - 3, min(c.width, x1 + round(reach * u)), H0))      # l'éclair trouait le corps : celui de REF passe dessous
        under.paste(body, (h, y1 - 3 + v)); c = Image.alpha_composite(under, c)
        c.paste(Image.composite(hd, c.crop((x0 + h, y0 + v, x1 + h, y1 + v)), Image.fromarray(m)), (x0 + h, y0 + v)); out[i] = c
    return out


def finisher_heads(im):
    """Kade, coup final : la tête nue est nette sur la première pose de l'élan et à la fin de la décharge ; on la repose sur les autres"""
    from PIL import ImageDraw
    out = list(im); a = np.asarray(im[0].convert("RGB")).astype(float).mean(-1)
    m = Image.new("L", im[0].size); ImageDraw.Draw(m).polygon([(100 + x / 2, 80 + y / 2) for x, y in FACE], fill=255); m = m.filter(ImageFilter.GaussianBlur(0.8))
    m = Image.composite(m, Image.new("L", m.size), im[0].getchannel("A").point(lambda v: 255 if v > 40 else 0))
    X0, X1, Y0, Y1 = 172, 236, 186, 250      # l'épaulière sert de repère
    for i in range(1, 17):
        b = np.asarray(im[i].convert("RGB")).astype(float).mean(-1)
        _, h, v = min((np.abs(b[Y0 + v:Y1 + v, X0 + h:X1 + h] - a[Y0:Y1, X0:X1]).mean(), h, v) for h in range(-14, 50) for v in range(-14, 15))
        c = np.asarray(im[i]).copy(); hole = ndimage.binary_dilation(np.roll(np.asarray(m) > 20, (v, h), (0, 1)), iterations=9); al = np.roll(np.asarray(im[0])[..., 3], (v, h), (0, 1))
        c[hole & (al < 40)] = 0; c = Image.fromarray(c)      # éclats qui débordent dans le vide
        c.paste(im[0], (h, v), m); out[i] = c
    out = heads(out, 40, range(17, 39), 10)
    for i in range(17, 39):      # pointe brune de l'éclat, sous le menton
        c = np.asarray(out[i]).copy(); z = c[232:280, 422:480]; r, g = z[..., 0].astype(int), z[..., 1].astype(int)
        z[ndimage.binary_dilation((r > 1.35 * g) & (r > 34) & (r < 150), iterations=2) & (np.arange(48)[:, None] > 14)] = 0; out[i] = Image.fromarray(c)
    t = Image.new("RGBA", im[0].size); t.paste(Image.open(os.path.join(ROOT, "tools", "kade_tete.png")), (287, 142))
    return out[:41] + heads([t] + out[41:], 0, range(1, len(out) - 40), 0, 40)[1:]


def atk2_heads(im):
    """Kade, matraque levée (poses 0 à 7) : la vidéo a gardé un casque gris ; on l'ôte et la tête de la pose 10 passe derrière le col et le poing"""
    from PIL import ImageDraw
    K = 140 / 500; out = list(im)      # tracés relevés sur un agrandissement 500 px de la zone (290, 100, 430, 240)
    def trace(P, dx, dy, soft):
        m = Image.new("L", (im[0].width * 4, im[0].height * 4)); ImageDraw.Draw(m).polygon([(4 * (290 + (x + dx) * K), 4 * (100 + (y + dy) * K)) for x, y in P], fill=255)
        return m.resize(im[0].size, Image.BOX).filter(ImageFilter.GaussianBlur(soft))
    hd = im[10].copy(); hd.putalpha(Image.fromarray(np.minimum(np.asarray(hd)[..., 3], np.asarray(trace(TETE, 0, 0, 0.5)))))
    for i, (dx, dy) in enumerate(((32, 14), (0, 0), (-7, 0), (-13, -5), (-17, -6), (-17, -6), (-17, -6), (-17, -6))):
        c = np.asarray(im[i]).copy(); c[..., 3] = np.minimum(c[..., 3], 255 - np.asarray(trace(CASQUE0 if i == 0 else CASQUE, 0 if i == 0 else dx, 0 if i == 0 else dy, 0.4)))
        u = Image.new("RGBA", im[i].size, (20, 26, 40, 0)); u.putalpha(trace(COU, dx, dy, 0.6))
        h = Image.new("RGBA", im[i].size); h.paste(hd, (round((dx - 56) * K), round((dy - 58) * K)))
        out[i] = Image.alpha_composite(Image.alpha_composite(u, h), Image.fromarray(c))
    return out


CASQUE0 = [(96, 205), (96, 155), (130, 115), (200, 98), (265, 105), (315, 145), (329, 190), (325, 245), (308, 300), (240, 297), (215, 266), (140, 216), (115, 208)]
CASQUE = [(64, 194), (62, 150), (95, 104), (165, 86), (232, 91), (280, 130), (296, 180), (296, 206), (278, 234), (270, 262), (240, 282), (215, 272), (180, 250), (110, 204), (85, 198)]
COU = [(110, 204), (150, 180), (225, 220), (245, 285), (215, 280), (180, 255)]
TETE = [(156, 235), (163, 198), (200, 168), (250, 168), (302, 192), (320, 240), (320, 275), (302, 292), (302, 325), (285, 335), (285, 360), (190, 360), (185, 300), (170, 270)]
FACE = [(262, 130), (300, 116), (330, 112), (350, 125), (388, 165), (388, 235), (345, 222), (318, 226), (270, 200), (262, 160)]
HEADU = 4      # pixels de planche par unité de jeu
HEADS = {"shoot": (12, range(13, 34), 22), "taunt": (10, range(12, 36), 60), "call": (8, range(10, 25), 60)}
PLUG = ("atk3", "finisher", "launcher", "walk", "idle")
HALO = {("flic", "super_spin")}
# images ratées par la vidéo (tête coupée, fumée ou traînée inventée) : on prend la voisine la plus ressemblante
BAD = {"b2": set(range(11, 19)) | set(range(56, 71)), "w2 run": set(range(95, 98))}


def lining(im, leg=128):
    """Sheira : pas de cape derrière les jambes. La vidéo d'entrée a inventé une doublure bordeaux sombre sous la jupette : on l'ôte, avec son liseré"""
    a = np.asarray(im).copy(); r, g, b, al = (a[..., k].astype(int) for k in range(4)); H0 = a.shape[0]
    v = (al > 60) & (r > 34) & (r < 135) & (g < 0.3 * r) & (b > 0.34 * r) & (b < 0.85 * r)
    v = ndimage.binary_opening(v, iterations=2); lab, m = ndimage.label(v)
    if not m: return im
    z = np.bincount(lab.ravel()); z[0] = 0
    v = np.isin(lab, [k for k in range(1, m + 1) if z[k] > 60])
    ys = np.where(al > 128)[0]; v &= np.arange(H0)[:, None] > ys.max() - leg      # jamais le voile ni le haut
    v = ndimage.binary_closing(v, iterations=3) & ndimage.binary_dilation(v, iterations=3) & (r < 150)
    dark = (np.maximum(np.maximum(r, g), b) < 120) & (g < 90)
    v = ndimage.binary_propagation(v, mask=v | (ndimage.binary_dilation(v, iterations=3) & (dark | (al < 200))))
    a[v] = 0
    lab, m = ndimage.label(a[..., 3] > 60); z = np.bincount(lab.ravel()); z[0] = 0
    a[(z < 40)[lab] & ndimage.binary_dilation(v, iterations=6)] = 0
    return Image.fromarray(a, "RGBA")


def sand(im):
    """Sheira, glissade : la poussière translucide a bu le fond vert ; on lui rend son beige"""
    a = np.asarray(im).astype(np.float32); r, g, b = a[..., 0], a[..., 1], a[..., 2]; v = a[..., :3].max(-1)
    k = (np.arange(a.shape[1])[None] < a.shape[1] * 0.42) & (v > 60) & ((g > r * 0.92) | ((b > g * 1.05) & (r > g * 1.02)))
    k = ndimage.gaussian_filter(ndimage.binary_dilation(ndimage.binary_opening(k, iterations=1), iterations=2).astype(np.float32), 1)[..., None].clip(0, 1); k = np.minimum(1, k * 1.8)
    a[..., :3] = a[..., :3] * (1 - k) + np.stack([v, v * 0.80, v * 0.64], -1) * k
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def halo(im, hero, n, w, h, cw, ch):
    """dôme électrique : translucide, donc abîmé par le fond vert. On garde le corps de la vidéo et on remet le dôme d'origine autour"""
    a, tex = load(hero, n)
    O = [sprite(None, tex, a, i).resize((cw, ch), Image.LANCZOS) for i in range(len(im))]
    calm = int(np.argmin([(np.asarray(m)[..., 3] > 60).sum() for m in im]))
    B = ndimage.binary_opening(np.asarray(im[calm])[..., 3] > 150, iterations=3); lab, m = ndimage.label(B)
    z = np.bincount(lab.ravel()); z[0] = 0
    B = ndimage.binary_dilation(lab == z.argmax(), iterations=3)
    M = Image.fromarray(B.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(0.7))
    return [Image.composite(x, o, M) for x, o in zip(im, O)]


def iou(a, b):
    return (a & b).sum() / max(1, (a | b).sum())


def align(M, C, at, bad=(), g=8):
    """image de vidéo à prendre pour chaque pose : la plus ressemblante autour de l'heure prévue, sans jamais revenir en arrière"""
    n, D = len(M), range(-g, g + 1)
    sc = np.full((n, len(D)), -9.0)
    for i in range(n):
        for j, dt in enumerate(D):
            t = at[i] + dt
            if t in bad: continue
            if 0 <= t < len(C): sc[i, j] = iou(M[i], C[t]) - 0.002 * abs(dt)
            elif t >= len(C) and dt == -g: sc[i, j] = -1.0      # la vidéo rendue finit plus tôt : on garde sa dernière image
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
    hero, n, F, P, k, bad, g = job
    P = sorted(P, key=lambda e: e[1]); at = [e[2] for e in P]; ox, oy, w, h = P[0][3:]
    a, _ = load(hero, n); r = a.get("res", 1); mg = marge(hero, n); p = round(mg * PX * a["k"])
    cw, ch = round((a["w"] + 2 * mg) * r), round((a["h"] + mg) * r); ox, oy, w, h = ox - p, oy - p, w + 2 * p, h + p
    lo = max(0, at[0] - g); K = {}
    y0, x0 = max(0, oy), max(0, ox)
    for t in range(lo, min(lo + len(F), at[-1] + g + 1)):
        c = key(widen(F[t - lo], k)[y0:oy + h, x0:ox + w])
        K[t] = np.pad(c, ((y0 - oy, h - (y0 - oy) - c.shape[0]), (x0 - ox, w - (x0 - ox) - c.shape[1]), (0, 0)))
        if (n == "enter" or n in PANELS):      # poussières de l'ancien détourage
            lab, m = ndimage.label(K[t][..., 3] > 40); z = np.bincount(lab.ravel()); K[t][(z < 220)[lab]] = 0
    T = max(K) + 1
    C = [quart(K[t][..., 3] > 128, w, h) if t in K else np.zeros((h // 4, w // 4), bool) for t in range(T)]
    M = masks(hero, n, w, h, p); took, q = align(M, C, at, bad, g)
    im = [K[t] for t in took]
    for i, t in enumerate(took):
        if q[i] < min(0.85, float(np.median(q)) - 0.1) and (M[i] & C[t]).sum() > 0.93 * M[i].sum():      # la bonne pose, mais avec un éclat que l'original n'a plus : on l'ôte
            m = Image.fromarray(M[i].astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(9)).resize((w, h))
            im[i] = im[i].copy(); im[i][np.asarray(m) < 128] = 0
    for i in range(len(im)):      # effets inventés par la vidéo (poussière, traits) : tout îlot loin de la silhouette d'origine
        near = np.asarray(Image.fromarray(M[i].astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(13)).resize((w, h))) > 128
        a = im[i][..., 3] > 60; lab, m = ndimage.label(ndimage.binary_opening(a, iterations=2))
        z = np.bincount(lab.ravel(), minlength=2); z[0] = 0; o = np.bincount(lab[near], minlength=m + 1) / np.maximum(z, 1)[:m + 1] if m else []
        bad = [k for k in range(1, m + 1) if o[k] < 0.35 and k != z.argmax()]
        if bad:
            im[i] = im[i].copy(); im[i][ndimage.binary_dilation(np.isin(lab, bad), iterations=5) & ~ndimage.binary_dilation(lab == z.argmax(), iterations=2)] = 0
        if (hero, n) in (("wu", "run"), ("wu", "dodge")):      # nuage de poussière collé aux pieds
            q3 = im[i].copy(); c3 = q3[..., :3]; mx, mn = c3.max(-1), c3.min(-1)
            low = np.arange(h)[:, None] > h * 0.5; far = ~near & low
            beige = low & (q3[..., 3] > 60) & (mx > 95) & (mx - mn < 0.34 * mx) & (c3[..., 0] >= c3[..., 2])
            lb, nb = ndimage.label(ndimage.binary_closing(beige, iterations=2)); zb = np.maximum(np.bincount(lb.ravel()), 1)
            dust = np.isin(lb, [j for j in range(1, nb + 1) if np.count_nonzero(far & (lb == j)) > 0.2 * zb[j]])
            q3[ndimage.binary_dilation(dust, iterations=2) | far] = 0; im[i] = q3
            if n == "run": q3[:, w - p + 118:] = 0      # le voisin de vidéo touche la pointe du chapeau
    im = [small(c, cw, ch) for c in im]
    if (hero, n) in HALO: im = halo(im, hero, n, w, h, cw, ch)
    if (hero, n) == ("meca", "dodge"):      # la boule garde les cheveux roses : on la passe en turquoise
        for i, c in enumerate(im):
            a = np.asarray(c).astype(np.float32); r, g, b = a[..., 0], a[..., 1], a[..., 2]
            pink = np.clip((np.minimum(r, b) - g - 25) / 50, 0, 1) * (r > b * 0.95)
            t = np.dstack([g, r * 0.8, r * 0.78]); a[..., :3] = a[..., :3] * (1 - pink[..., None]) + t * pink[..., None]
            im[i] = Image.fromarray(a.astype(np.uint8), "RGBA")
    if (hero, n) == ("nyssa", "select"): im = [lining(c) for c in im]
    if (hero, n) == ("nyssa", "bar_swing2"): im = [lining(c, 150) for c in im]
    if (hero, n) == ("nyssa", "super_spin"):      # la vidéo a gardé les cheveux violets
        for i, c in enumerate(im):
            a = np.asarray(c).astype(np.float32); r, g, b = a[..., 0], a[..., 1], a[..., 2]; yy, xx = np.indices(r.shape)
            near = ((xx - r.shape[1] / 2) / (r.shape[1] * 0.17)) ** 2 + ((yy - r.shape[0] * 0.36) / (r.shape[0] * 0.24)) ** 2 < 1
            k = np.clip((np.minimum(r, b) - g - 12) / 18, 0, 1) * near * (b > r * 0.72) * (r > 42); L = (r + b) * 0.2
            a[..., :3] = a[..., :3] * (1 - k[..., None]) + np.dstack([L * 0.9, L * 0.95, L * 1.15]) * k[..., None]
            im[i] = Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")
    if (hero, n) == ("nyssa", "slide"): im = [sand(c) for c in im]
    if hero == "flic" and n in ("victory", "super_charge"):      # reste violet de l'ancien détourage, entre les jambes
        for i, c in enumerate(im):
            q3 = np.asarray(c).copy(); r, g, b = (q3[..., j].astype(int) for j in range(3))
            v = ndimage.binary_opening((r > 1.7 * g + 6) & (b > 1.7 * g + 6) & (r < 110) & (b < 110) & (q3[..., 3] > 60), iterations=1)
            q3[ndimage.binary_dilation(v, iterations=2) & (r > g + 5) & (b > g + 5)] = 0; im[i] = Image.fromarray(q3, "RGBA")
    if hero == "flic" and n in PLUG: im = [plug(c) for c in im]
    if hero == "flic": im = [no_visor(c, n) if n in ("airborne", "hurt") else blue(skin(no_visor(c, n, True))) for c in im]
    if (hero, n) == ("flic", "run"):      # lueur prune devant le visage
        for i, c in enumerate(im):
            q3 = np.asarray(c).copy(); r, g, b = (q3[..., j].astype(int) for j in range(3))
            v = ndimage.binary_opening((g < 0.32 * r) & (b > 0.3 * r) & (r < 170) & (r > 36), iterations=2)
            q3[ndimage.binary_dilation(v, iterations=5) & (g < 0.45 * r) & (b > 0.28 * r)] = 0
            thick = ndimage.binary_dilation(ndimage.binary_opening(q3[..., 3] > 60, iterations=2), iterations=2)
            q3[ndimage.binary_dilation(v, iterations=9) & ~thick] = 0; im[i] = Image.fromarray(q3, "RGBA")
    if (hero, n) == ("flic", "atk2"): im = atk2_heads(im)
    if (hero, n) == ("flic", "finisher"): im = finisher_heads(im)
    if hero == "flic" and n in HEADS: im = heads(im, *HEADS[n])
    return n, im, [x - y for x, y in zip(took, at)], q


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
                P = [e for e in plan if e[0] == n]; t = [e[2] for e in P]; bad = (BAD.get(clip, set()) | BAD.get(clip + " " + n, set())) & set(range(min(t), max(t) + 1)); g = 16 if bad or clip in ("w1", "n1") else 8      # ces deux-là ont pris de l'avance
                jobs.append((hero, n, F[max(0, min(t) - g):max(t) + g + 1], P, k, bad, g))
            for n, im, dt, q in pool.map(one, jobs):
                print(f"  {n:12} décalage {min(dt)}..{max(dt)}, ressemblance min %.2f (pose %d) moy %.2f" % (min(q), int(np.argmin(q)), sum(q) / len(q)))
                a, _ = load(hero, n); w, h = im[0].size
                cols = a["cols"] if n in PANELS else max(1, 8192 // w)
                S = Image.new("RGBA", (w * min(cols, len(im)), h * ((len(im) - 1) // cols + 1)))
                for i, m in enumerate(im): S.paste(m, (i % cols * w, i // cols * h))
                f = a["file"] if n in PANELS else f"{hero}_{n}.png"
                S.save(os.path.join(out, f))
                if not os.path.exists(os.path.join(out, f + ".import")):
                    open(os.path.join(out, f + ".import"), "w").write(IMPORT % (f"assets/characters/{hero}_t2/{f}", 4 if n in PANELS else 1))  # la victoire en Basis, comme l'originale
                if n in PANELS:
                    json.dump({x: v for x, v in a.items() if x not in ("res", "k")}, open(os.path.join(out, n + "_panel.json"), "w"))
                else:
                    mg = marge(hero, n); b = src["anims"][n]
                    old[n] = {x: v for x, v in b.items() if x not in ("t", "cols")} | {"file": f, "marge": mg, "w": b["w"] + 2 * mg, "h": b["h"] + mg, "origin": [b["origin"][0] + mg, b["origin"][1] + mg]} | ({"cols": cols} if cols < len(im) else {})
    json.dump({**{x: v for x, v in src.items() if x != "anims"}, "anims": {n: old[n] for n in src["anims"] if n in old}}, open(jp, "w"), indent=1)
    trim_sheets.trim(jp)
    print("manquent :", [n for n in src["anims"] if n not in old])
