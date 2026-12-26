"""Effets de Marius et du Muet : docs/higgsfield/caches (façade, engrenage) et la tarte prise dans muet_pies.mp4 -> assets/fx."""
import os, subprocess
import numpy as np
from PIL import Image
from scipy import ndimage
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC, OUT = os.path.join(ROOT, "docs", "higgsfield"), os.path.join(ROOT, "assets", "fx")


def cut(a, mag, h, name, grey=False):
    a = a.astype(np.float32)
    g = np.minimum(a[..., 0], a[..., 2]) - a[..., 1] if mag else a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    al = ndimage.minimum_filter(np.clip((90 - g) / 60, 0, 1), 3)
    if mag:
        for c in (0, 2): a[..., c] -= np.maximum(g, 0)
    else: a[..., 1] = np.minimum(a[..., 1], np.maximum(a[..., 0], a[..., 2]))
    if grey: a[..., :3] = a.mean(-1, keepdims=True)
    lb, n = ndimage.label(al > 0.5); al = np.where(ndimage.binary_dilation(lb == 1 + np.argmax(ndimage.sum(al, lb, range(1, n + 1))), iterations=2), al, 0)
    ys, xs = np.where(al > 0.1); s = slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1)
    p = np.dstack([a * al[..., None], al * 255])[s]; w = round(h * p.shape[1] / p.shape[0])
    o = np.dstack([np.asarray(Image.fromarray(p[..., c]).resize((w, h), Image.LANCZOS)) for c in range(4)])
    o[..., :3] = np.where(o[..., 3:] > 1, o[..., :3] * 255 / np.maximum(o[..., 3:], 1), 0)
    Image.fromarray(np.clip(o, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name)); print(name, w, h)


cut(np.asarray(Image.open(os.path.join(SRC, "caches", "facade.png")).convert("RGB")), True, 900, "facade.png", True)
cut(np.asarray(Image.open(os.path.join(SRC, "caches", "engrenage.png")).convert("RGB")), True, 420, "engrenage.png")
v = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SRC, "anims_caches", "muet_pies.mp4"), "-vf", "select=eq(n\\,43),scale=1280:720:flags=lanczos", "-frames:v", "1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
f = np.frombuffer(v, np.uint8).reshape(720, 1280, 3)
cut(f[:, 960:], False, 72, "tarte.png", True)
