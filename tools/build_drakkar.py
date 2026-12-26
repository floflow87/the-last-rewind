"""ULTRA de Lagertha et flèches du ciel de Marius : vidéos et images Higgsfield de docs/higgsfield/drakkar -> assets/fx et assets/props.

Usage : python tools/build_drakkar.py [eau]   puis   godot --headless --import"""
import json, os, subprocess, tempfile
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "docs", "higgsfield", "drakkar")
FX = os.path.join(ROOT, "assets", "fx")


def key(im, gamma=0.8, grow=0):
    """fond magenta -> transparence, sans liseré rose"""
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    g = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
    al = np.clip((95 - g) / 60, 0, 1)
    for c in (0, 2): a[..., c] -= np.maximum(g, 0) * (1.0 if c == 2 else 0.8)
    a = 255.0 * np.clip(a / 255.0, 0, 1) ** gamma
    return np.dstack([a, al * 255]).clip(0, 255)


def video(n, idx, gamma=0.8):
    with tempfile.TemporaryDirectory() as t:
        subprocess.check_call(["ffmpeg", "-v", "error", "-i", os.path.join(SRC, n), os.path.join(t, "%03d.png")])
        return [key(Image.open(os.path.join(t, "%03d.png" % (i + 1))), gamma) for i in idx]


def sheet(name, fr, cols, fade=0, **meta):
    al = np.max([f[..., 3] for f in fr], 0) > 60
    ys, xs = np.where(al)
    box = (max(0, xs.min() - 2), max(0, ys.min() - 2), xs.max() + 3, ys.max() + 3)
    w, h = box[2] - box[0], box[3] - box[1]
    out = Image.new("RGBA", (w * cols, h * -(-len(fr) // cols)))
    for i, f in enumerate(fr):
        c = f[box[1]:box[3], box[0]:box[2]].copy()
        if fade:                              # les deux bouts de la vague se fondent dans l'eau
            x = np.arange(w)
            c[..., 3] *= np.clip(np.minimum(x, w - 1 - x) / fade, 0, 1) ** 0.8
        out.paste(Image.fromarray(c.astype(np.uint8), "RGBA"), (i % cols * w, i // cols * h))
    out.save(os.path.join(FX, name + ".png"))
    json.dump({"file": name + ".png", "w": int(w), "h": int(h), "cols": cols, "frames": len(fr), **meta}, open(os.path.join(FX, name + ".json"), "w"))
    print(name, w, h, len(fr), out.size)


def sea():
    """la mer : 20 images qui bouclent (la fin se fond dans le début) et se raboutent de gauche à droite"""
    n, lap, w = 20, 5, 734
    fr = [f[158:] for f in video("mer.mp4", range(47, 47 + 2 * (n + lap), 2), 1.15)]
    out = []
    for i in range(n):
        f = fr[i].copy()
        if i < lap:                           # la boucle : les images d'après la fin se fondent dans le début
            k = (i + 1) / (lap + 1.0)
            f = fr[i] * k + fr[n + i] * (1 - k)
        x = np.linspace(0, 1, 854 - w)[None, :, None]
        g = f[:, :w].copy()
        g[:, :854 - w] = f[:, :854 - w] * x + f[:, w:] * (1 - x)
        y = np.arange(g.shape[0])[:, None]
        g[..., 3] *= np.clip(0.80 + y / 400.0, 0, 1)      # un peu translucide à la surface
        out.append(g)
    h = out[0].shape[0]
    im = Image.new("RGBA", (w * 4, h * 5))
    for i, g in enumerate(out):
        im.paste(Image.fromarray(g.clip(0, 255).astype(np.uint8), "RGBA"), (i % 4 * w, i // 4 * h))
    im.save(os.path.join(FX, "mer.png"))
    json.dump({"file": "mer.png", "w": w, "h": h, "cols": 4, "frames": n}, open(os.path.join(FX, "mer.json"), "w"))
    print("mer", w, h, im.size)


def splash():
    sheet("gerbe", video("gerbe.mp4", [0, 2, 4, 6, 8, 10, 13, 20, 54, 57, 59, 61, 63, 65, 68, 74], 0.9), 4)


if __name__ == "__main__":
    import sys
    sea(); splash()
    if "eau" in sys.argv: sys.exit()
    probe = video("ship.mp4", range(6, 48))
    small = [np.asarray(Image.fromarray(f[..., :3].astype(np.uint8)).resize((214, 120))).astype(float) for f in probe]
    p, i = min((np.abs(small[i] - small[i + p]).mean() + np.abs(small[i + 1] - small[i + p + 1]).mean(), p, i) for p in range(14, 34) for i in range(len(small) - p - 1))[1:]
    print("rame : départ", i + 6, "période", p)
    sail = [round(i + 6 + k * p / 12.0) for k in range(12)]
    roar = [50, 55, 59, 62, 65, 67, 69, 72, 76, 80, 85, 90]
    sheet("drakkar", video("ship.mp4", sail + roar, 1.0), 6, sail=12, roar=12)
    sheet("vague", video("wave.mp4", range(8, 88, 10)), 4, fade=70)
    f = Image.fromarray(key(Image.open(os.path.join(SRC, "arrow.png")), 0.85).astype(np.uint8), "RGBA")
    f = f.crop(Image.fromarray((np.asarray(f)[..., 3] > 60).astype(np.uint8) * 255).getbbox())
    f = f.resize((round(f.width * 400 / f.height), 400), Image.LANCZOS)
    f.save(os.path.join(ROOT, "assets", "props", "coeur_fleche.png"))
    print("flèche", f.size)
