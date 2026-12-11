"""Assemble les animations de Nyssa en bandes PNG + nyssa.json pour Godot.

Modes d'ancrage :
  fixed : coordonnées de la vidéo (caméra fixe) ; ancre = pieds de Nyssa sur la 1re image de la vidéo.
          Pour les animations sur place : le mouvement filmé est conservé tel quel.
  track : ancre recalculée à chaque image (pieds / point le plus bas du corps).
          Pour les animations où le moteur gère lui-même le déplacement (sauts, roulade, glissade).
"""
import sys, os, json
import numpy as np
from PIL import Image

PROC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)

V = {
    "marche": "24_nyssa_marche", "combo": "25_nyssa_combo-sol", "course": "26_nyssa_course",
    "attente": "27_nyssa_attente", "glissade": "28_nyssa_glissade", "lanceur": "29_nyssa_lanceur",
    "super": "30_nyssa_super-sol", "air": "31_nyssa_attaque-aerienne", "touche": "32_nyssa_touche-chute",
    "provoc": "33_nyssa_provocation", "roulade": "34_nyssa_roulade", "superair": "35_nyssa_super-aerien",
}
# nom: (vidéo, première, dernière, mode, images/s, boucle)
ANIMS = {
    "idle":         ("attente", 30, 47, "fixed", 12, True),
    "walk":         ("marche", 11, 23, "fixed", 12, True),
    "run":          ("course", 33, 42, "fixed", 14, True),
    "atk1":         ("combo", 11, 17, "fixed", 18, False),
    "atk2":         ("combo", 23, 30, "fixed", 18, False),
    "atk3":         ("combo", 31, 37, "fixed", 18, False),
    "finisher":     ("combo", 40, 50, "fixed", 16, False),
    "launcher":     ("lanceur", 13, 22, "track", 16, False),
    "jump":         ("lanceur", 30, 35, "track", 10, True),
    "land":         ("lanceur", 42, 45, "track", 16, False),
    "air_attack":   ("air", 24, 35, "track", 18, False),
    "slide":        ("glissade", 27, 34, "track", 14, False),
    "dodge":        ("roulade", 6, 14, "track", 18, False),
    "hurt":         ("touche", 6, 9, "fixed", 14, False),
    "airborne":     ("touche", 15, 23, "track", 12, False),
    "knockdown":    ("touche", 24, 30, "fixed", 12, False),
    "getup":        ("touche", 46, 56, "fixed", 14, False),
    "super_charge": ("super", 4, 9, "fixed", 12, False),
    "super_spin":   ("super", 19, 30, "fixed", 16, True),
    "superair_dive":("superair", 15, 22, "track", 14, True),
    "superair_hit": ("superair", 30, 37, "track", 14, False),
    "taunt":        ("provoc", 8, 27, "fixed", 12, False),
}

metas = {k: json.load(open(os.path.join(PROC, v, "meta.json"))) for k, v in V.items()}

def load(vkey, i):
    return Image.open(os.path.join(PROC, V[vkey], f"{i:03d}.png")).convert("RGBA")

# ---- palette commune ----
samples = []
for name, (vk, a, b, *_r) in ANIMS.items():
    for i in range(a, b + 1, 2):
        arr = np.asarray(load(vk, i))
        samples.append(arr[arr[..., 3] > 0][:, :3])
pix = np.concatenate(samples)
side = int(np.ceil(np.sqrt(len(pix))))
pad = np.zeros((side * side, 3), np.uint8); pad[: len(pix)] = pix
pal_img = Image.fromarray(pad.reshape(side, side, 3)).quantize(colors=96, method=Image.Quantize.MEDIANCUT)

def quant(im):
    q = im.convert("RGB").quantize(palette=pal_img, dither=Image.Dither.NONE).convert("RGBA")
    q.putalpha(im.getchannel("A"))
    return q

def body_anchor(im):
    """Pieds = point le plus bas du corps (sans traînées blanches, aura cyan ni ombre sombre)."""
    a = np.asarray(im).astype(np.int32)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    luma = 0.3 * r + 0.59 * g + 0.11 * b
    white = (r > 190) & (g > 190) & (b > 190)
    glow = (g > 170) & (b > 150) & (r < 140)
    dust = (abs(r - g) < 40) & (abs(g - b) < 40) & (r > 120)  # poussière beige/grise
    body = (al > 0) & ~white & ~glow & ~dust & (luma > 45)
    # on ignore les lignes de moins de 2 px (bruit)
    rows = np.where(body.sum(1) >= 2)[0]
    if len(rows) == 0:
        return None
    top, bottom = rows.min(), rows.max()
    ys, xs = np.where(body)
    feet = xs[ys >= bottom - max(3, (bottom - top) * 0.25)]
    return float(np.median(feet)), float(bottom) + 1

def drop_below(im, y):
    """Efface ce qui est sous les pieds (ombre de la vidéo, à 3 px près pour la poussière)."""
    a = np.asarray(im).copy()
    a[int(y) + 3:, :, 3] = 0
    return Image.fromarray(a, "RGBA")

manifest = {"character": "nyssa", "standing_height": 76, "anims": {}}
for name, (vk, a, b, mode, fps, loop) in ANIMS.items():
    f0 = body_anchor(load(vk, 0))
    frames, anchors = [], []
    for i in range(a, b + 1):
        im = load(vk, i)
        fa = body_anchor(im)
        if mode == "fixed" or fa is None:
            ax, ay = f0
            im = drop_below(im, max(ay, fa[1] if fa else ay))
        else:
            ax, ay = fa
            im = drop_below(im, ay)
        frames.append(quant(im)); anchors.append((ax, ay))
    # boîte commune relative à l'ancre
    L = T = 1e9; R = B = -1e9
    for im, (ax, ay) in zip(frames, anchors):
        bb = im.getbbox()
        if not bb: continue
        L = min(L, bb[0] - ax); T = min(T, bb[1] - ay); R = max(R, bb[2] - ax); B = max(B, bb[3] - ay)
    L, T, R, B = int(np.floor(L)), int(np.floor(T)), int(np.ceil(R)), int(np.ceil(B))
    fw, fh = R - L, B - T
    strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
    for k, (im, (ax, ay)) in enumerate(zip(frames, anchors)):
        ox, oy = int(round(-L - ax)), int(round(-T - ay))
        strip.alpha_composite(im, (k * fw + ox, oy)) if ox >= 0 and oy >= 0 else strip.paste(im, (k * fw + ox, oy), im)
    # nettoyage : rien ne doit déborder sur la case voisine
    strip.save(os.path.join(OUT, f"nyssa_{name}.png"))
    manifest["anims"][name] = {"file": f"nyssa_{name}.png", "frames": len(frames), "w": fw, "h": fh,
                               "origin": [-L, -T], "fps": fps, "loop": loop}
    print(f"{name:14s} {len(frames):2d} img  {fw}x{fh}  origine=({-L},{-T})")

json.dump(manifest, open(os.path.join(OUT, "nyssa.json"), "w"), indent=1)
