"""Kade-Cop, dernières retouches des deux tenues, à relancer après kade_opaque.py ou build_tenues.py flic.

Poses dissoutes dans les éclairs remplacées par leur voisine, taches violettes de l'ancien fond retirées, dôme de la tenue 2 posé sur un corps
opaque, bottes rendues au saut de la tenue 2, flammes du réacteur en pointes. Usage : python tools/kade_retouche.py [flic] [flic_t2]"""
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
import trim_sheets
from tenues_pilote import ROOT, sprite

SWAP = {"flic": {"launcher": {5: 4, 6: 7}}, "flic_t2": {"launcher": {3: 2, 4: 2, 5: 6, 7: 9, 8: 9}}}


def violet(im, keep=0):
    z = np.asarray(im).copy(); R, G, B = (z[..., c].astype(int) for c in range(3))
    p = (R > G * 1.35) & (B > G * 1.2) & (R < 150) & (B < 150) & (z[..., 3] > 0)
    big = ndimage.binary_opening(p, iterations=2); p &= ndimage.binary_dilation(big, iterations=3)
    if keep:      # sous les bottes : tout ce qui est sombre part, il ne reste que la flamme
        p = (z[..., :3].max(-1) < 150) | p; p[:keep] = False; q = (R > G * 1.7) & (R > B * 1.05) & (R > 45) & (R < 165) & (G < 60); q[:max(0, keep - 90)] = False; z[p | q] = 0; return Image.fromarray(z, "RGBA")
    z[p] = 0; lab, n = ndimage.label(z[..., 3] > 60)      # miettes de la traînée
    if n:
        q = np.bincount(lab.ravel()); hot = np.asarray(ndimage.maximum(z[..., 0].astype(int) - z[..., 2], lab, range(n + 1))); bad = (q < 3000) & (hot < 90); bad[0] = False; z[bad[lab]] = 0
    return Image.fromarray(z, "RGBA")


def points(im):
    """flamme coupée net par le bas de l'image : elle finit en pointes"""
    z = np.asarray(im).copy(); h, w = z.shape[:2]; ys, xs = np.where(z[..., 3] > 100); y1 = ys.max(); row = np.where(z[y1 - 3, :, 3] > 100)[0]
    if len(row) < 40: return im
    x0, x1 = row.min(), row.max(); u = (np.arange(w) - x0) / max(1, x1 - x0); tip = np.abs(((u * 3) % 1) - 0.5) * 2; d = np.where((u >= -0.04) & (u <= 1.04), (x1 - x0) * (0.02 + 0.3 * tip ** 1.3 + 0.2 * np.abs(u - 0.5) * 2), 0)
    k = np.clip(((y1 - d)[None, :] - np.arange(h)[:, None]) / 3 + 1, 0, 1); z[..., 3] = (z[..., 3] * k).astype(np.uint8); z[z[..., 3] == 0] = 0
    return Image.fromarray(z, "RGBA")


def under(im):
    """ligne juste sous les bottes : au-dessus de la flamme la plus vive"""
    z = np.asarray(im).astype(int); f = (z[..., 0] > 235) & (z[..., 1] > 130) & (z[..., 3] > 200); r = np.where(f.sum(1) > 6)[0]; b = im.getbbox()
    low = r[r > b[1] + 0.35 * (b[3] - b[1])] if len(r) else r
    return int(low.min()) if len(low) else b[3]


def dome(im):
    """le corps de la pose la plus calme, opaque, devant le dôme"""
    A = [np.asarray(m) for m in im]; j = int(np.argmin([(a[..., 3] > 25).sum() + a[..., 3].astype(int).sum() / 255 for a in A])); a = A[j].copy()
    s = ndimage.binary_opening(a[..., 3] > 170, iterations=3); lab, n = ndimage.label(s); q = np.bincount(lab.ravel()); q[0] = 0; b = lab == q.argmax()
    b = ndimage.binary_fill_holes(ndimage.binary_closing(b, iterations=5)); a[..., 3] = 255; M = Image.fromarray(b.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(0.6)); body = Image.fromarray(a, "RGBA")
    return [Image.composite(body, m, M) for m in im]


def main(d):
    D = os.path.join(ROOT, "assets", "characters", d); jp = os.path.join(D, "flic.json"); J = json.load(open(jp)); A = J["anims"]
    load = lambda n: [sprite(None, t, A[n], i) for t in [Image.open(os.path.join(D, A[n]["file"])).convert("RGBA")] for i in range(A[n]["frames"])]

    def save(n, im):
        a = A[n]; w, h = im[0].size; cols = max(1, 8192 // w); T = Image.new("RGBA", (w * min(cols, len(im)), h * ((len(im) - 1) // cols + 1)))
        for i, m in enumerate(im): T.paste(m, (i % cols * w, i // cols * h))
        T.save(os.path.join(D, a["file"])); a["frames"] = len(im); a.pop("t", None); a.pop("cols", None)
        if cols < len(im): a["cols"] = cols

    L = load("launcher"); L = [L[SWAP[d]["launcher"].get(i, i)] for i in range(len(L))]; save("launcher", L)
    save("hurt", [violet(m) for m in load("hurt")])
    if d == "flic_t2":
        save("super_spin", dome(load("super_spin")))
        save("superair_dive", [points(m) if i >= 9 else violet(m, under(m)) for i, m in enumerate(load("superair_dive"))])
        a, b = A["launcher"], A["jump"]      # même pose que la fin du coup montant, qui a ses bottes
        if not b.get("bottes"):
            foot = np.where(np.asarray(L[-1])[..., 3].max(1) > 200)[0].max() / a["res"]; seq = [-1, -1, -2, -2, -3, -3, -2, -2]
            save("jump", [L[i] for i in seq]); b.update(w=a["w"], h=a["h"], origin=[a["origin"][0], foot + 1.0], bottes=True)
    json.dump(J, open(jp, "w"), indent=1); trim_sheets.trim(jp)


for d in sys.argv[1:] or ["flic", "flic_t2"]: main(d)
