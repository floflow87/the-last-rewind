"""Assemble les animations des ennemis (vidéos Higgsfield découpées) en bandes PNG + <type>.json pour Godot."""
import sys, os, json
import numpy as np
from PIL import Image

PROC, OUT = sys.argv[1], sys.argv[2]

# type -> (dossier, {anim: (vidéo, première, dernière, mode, fps, boucle, aller-retour)}, phases de l'attaque)
SPEC = {
    "grunt": ("pilleur", {
        "idle":      ("41_pilleur_attente-attaque", 0, 13, "fixed", 10, True, True),
        "walk":      ("40_pilleur_marche", 20, 35, "fixed", 14, True, False),
        "attack":    ("41_pilleur_attente-attaque", 15, 44, "fixed", 12, False, False),
        "hurt":      ("42_pilleur_touche-chute", 6, 11, "fixed", 16, False, False),
        "airborne":  ("42_pilleur_touche-chute", 15, 23, "track", 12, False, False),
        "knockdown": ("42_pilleur_touche-chute", 22, 26, "fixed", 12, False, False),
        "getup":     ("42_pilleur_touche-chute", 50, 58, "fixed", 12, False, False),
    }, [15, 19]),
    "brute": ("colosse", {
        "idle":      ("44_colosse_attente-attaque", 2, 12, "fixed", 10, True, False),
        "walk":      ("43_colosse_marche", 42, 56, "fixed", 12, True, False),
        "attack":    ("44_colosse_attente-attaque", 15, 47, "fixed", 12, False, False),
        "hurt":      ("45_colosse_touche-chute", 4, 9, "fixed", 16, False, False),
        "airborne":  ("45_colosse_touche-chute", 21, 30, "track", 12, False, False),
        "knockdown": ("45_colosse_touche-chute", 31, 34, "fixed", 12, False, False),
        "getup":     ("45_colosse_touche-chute", 47, 57, "fixed", 12, False, False),
    }, [20, 24]),
}


def body_anchor(im):
    a = np.asarray(im).astype(np.int32)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    luma = 0.3 * r + 0.59 * g + 0.11 * b
    white = (r > 190) & (g > 190) & (b > 190)
    dust = (abs(r - g) < 40) & (abs(g - b) < 40) & (r > 120)
    magenta = (r > 150) & (b > 110) & (g < 90)          # anneaux de l'onde de choc
    body = (al > 0) & ~white & ~dust & ~magenta & (luma > 35)
    rows = np.where(body.sum(1) >= 2)[0]
    if len(rows) == 0:
        return None
    top, bottom = rows.min(), rows.max()
    ys, xs = np.where(body)
    feet = xs[ys >= bottom - max(3, (bottom - top) * 0.25)]
    return float(np.median(feet)), float(bottom) + 1


def drop_below(im, y):
    a = np.asarray(im).copy()
    a[int(y) + 3:, :, 3] = 0
    return Image.fromarray(a, "RGBA")


for kind, (folder, anims, phases) in SPEC.items():
    src = os.path.join(PROC, folder)
    od = os.path.join(OUT, kind)
    os.makedirs(od, exist_ok=True)
    load = lambda v, i: Image.open(os.path.join(src, v, f"{i:03d}.png")).convert("RGBA")
    # palette commune à l'ennemi
    samples = []
    for (v, a, b, *_r) in anims.values():
        for i in range(a, b + 1, 2):
            arr = np.asarray(load(v, i))
            samples.append(arr[arr[..., 3] > 0][:, :3])
    pix = np.concatenate(samples)
    side = int(np.ceil(np.sqrt(len(pix))))
    pad = np.zeros((side * side, 3), np.uint8); pad[: len(pix)] = pix
    pal = Image.fromarray(pad.reshape(side, side, 3)).quantize(colors=64, method=Image.Quantize.MEDIANCUT)

    def quant(im):
        q = im.convert("RGB").quantize(palette=pal, dither=Image.Dither.NONE).convert("RGBA")
        q.putalpha(im.getchannel("A"))
        return q

    man = {"anims": {}}
    for name, (v, a, b, mode, fps, loop, pingpong) in anims.items():
        f0 = body_anchor(load(v, 0))
        idx = list(range(a, b + 1))
        if pingpong:
            idx += list(range(b - 1, a, -1))
        frames, anchors = [], []
        for i in idx:
            im = load(v, i)
            fa = body_anchor(im)
            if mode == "fixed" or fa is None:
                ax, ay = f0
                im = drop_below(im, max(ay, fa[1] if fa else ay))
            else:
                ax, ay = fa
                im = drop_below(im, ay)
            frames.append(quant(im)); anchors.append((ax, ay))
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
            cell = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
            cell.paste(im, (ox, oy), im)
            strip.paste(cell, (k * fw, 0))
        strip.save(os.path.join(od, f"{kind}_{name}.png"))
        man["anims"][name] = {"file": f"{kind}_{name}.png", "frames": len(frames), "w": fw, "h": fh,
                              "origin": [-L, -T], "fps": fps, "loop": loop}
        if name == "attack":
            man["anims"][name]["phases"] = phases
        print(f"{kind} {name:10s} {len(frames):2d} img {fw}x{fh} origine=({-L},{-T})")
    json.dump(man, open(os.path.join(od, f"{kind}.json"), "w"), indent=1)
