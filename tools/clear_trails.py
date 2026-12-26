"""Traînées d'armes et de coups peintes dans les planches : grises ou violettes sur fond de nuit, elles se perdaient. On les éclaircit (tous les costumes).

Une traînée se reconnaît à sa matière : lisse, peu colorée (Mary, Lagertha, Marius, Le Muet) ou violette (Bu, Walker), et absente de la pose suivante.
Usage : python tools/clear_trails.py [DOSSIER ...] [--test=image.png]   (une seule fois par planche : la fiche garde "clair")"""
import json, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
import trim_sheets
from tenues_pilote import ROOT, sprite

GREY = ["finisher", "launcher", "super_spin", "superair_hit"]
SPEC = {"meca": ("grey", ["finisher", "launcher", "superair_hit"], (1.0, 0.95, 0.9)), "barbare": ("grey", GREY + ["atk2"], (0.93, 0.98, 1.0)), "muet": ("grey", ["launcher"], (1.0, 1.0, 1.0)),
        "marius": ("gold", ["finisher", "launcher"], (1.0, 0.74, 0.22)),
        "wu": ("violet", ["atk1", "atk2", "atk3", "atk4", "superair_hit"], (0.72, 0.5, 1.0)),
        "gravel": ("violet", ["launcher", "superair_hit"], (0.8, 0.62, 1.0))}


def trail(z, kind, near, res, n, h):
    """masque de la traînée ; near : les poses voisines, qui ne l'ont pas"""
    c = z[..., :3].astype(np.float32); R, G, B = c[..., 0], c[..., 1], c[..., 2]; hi, lo = c.max(-1), c.min(-1); L = c.mean(-1); on = z[..., 3] > 30
    if kind == "gold":      # l'or, large et lisse (la canne et le liseré du manteau sont trop fins), avec les reflets turquoise qu'il entoure
        m = on & (R - B > 34) & (R >= G - 4) & (hi > 95); m = ndimage.binary_opening(np.pad(m, 40), iterations=4 * res)
        lab, k = ndimage.label(m); q = np.bincount(lab.ravel()); q[0] = 0; m = (q > 260 * res * res)[lab]
        if not m.any(): return m[40:-40, 40:-40]
        teal = ndimage.binary_opening(np.pad(on & (G - R > 40) & (hi > 170), 40), iterations=res); m |= ndimage.binary_dilation(teal, iterations=res) & ndimage.binary_dilation(m, iterations=7 * res)
        m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=6 * res)); m = ndimage.binary_dilation(m, iterations=3 * res)[40:-40, 40:-40] & on & (hi > 95)
        if not h.endswith("_t2"): return m
        lab, k = ndimage.label(ndimage.binary_opening((R - G > 40) & (lo < 200), iterations=res)); near = ndimage.binary_dilation(on & (hi < 80), iterations=2 * res); q = np.bincount(lab[near], minlength=k + 1); q[0] = 0
        return m & ~ndimage.binary_dilation((q > 6 * res * res)[lab], iterations=2 * res)      # tenue 2 : le visage et les mains (contre le corps sombre) devant la traînée
    if kind == "violet":
        sat = (B - G) / np.maximum(B, 1); m = np.clip((sat - 0.2) / 0.12, 0, 1) * np.clip((B - R * 0.88) / 12, 0, 1) * (hi > 40)
        near = ndimage.gaussian_filter(ndimage.binary_dilation(ndimage.binary_opening(m > 0.5, iterations=1), iterations=5).astype(np.float32), 2)
        return on * np.maximum(ndimage.uniform_filter(m, 3), near * np.clip((lo - 80) / 50, 0, 1) * (B > R * 0.9))      # le violet, et le blanc qui le prolonge
    m1 = ndimage.uniform_filter(L, 9); tex = np.sqrt(np.maximum(ndimage.uniform_filter(L * L, 9) - m1 * m1, 0))
    m = on & (hi - lo < 62) & (L > 60) & (tex < 22) & (R - B < 24) & (B - R < 11) & (R - G < 30); cand = m.copy()
    if n == "superair_hit": m[:, :int(m.shape[1] * 0.5)] = False
    if n == "super_spin":      # la toupie : tout l'anneau, sauf le buste au milieu
        hh, w = L.shape; y, x = np.mgrid[:hh, :w]; m &= (((x / w - 0.5) / (0.27 if h == "barbare" else 0.2)) ** 2 + ((y / hh - 0.4) / 0.34) ** 2 > 1) & ((np.abs(x / w - 0.5) > 0.13) | (y / hh < 0.82))
    for n in near:      # le corps et l'arme se retrouvent d'une pose à l'autre, pas la traînée
        d = np.abs(n[..., :3].astype(np.float32) - c).max(-1); m &= ~((n[..., 3] > 200) & (d < 14))
    m = ndimage.binary_opening(m, iterations=res); lab, k = ndimage.label(ndimage.binary_dilation(m, iterations=2)); q = np.bincount(lab.ravel()); q[0] = 0
    keep = q > 130 * res * res; m &= keep[lab]
    m = ndimage.binary_propagation(m, mask=ndimage.binary_opening(cand, iterations=2 * res) | m)      # toute la bande, même là où deux poses se ressemblent
    m = ndimage.binary_closing(np.pad(m, 24), iterations=5 * res)[24:-24, 24:-24] & (hi - lo < 85); return ndimage.binary_dilation(m, iterations=res) & on & (hi - lo < 85) & (L > 45)


def light(z, m, tint, kind):
    f = (ndimage.gaussian_filter(m.astype(np.float32), 2.0) if kind != "violet" else m)[..., None]; c = z[..., :3].astype(np.float32) / 255; L = c.max(-1, keepdims=True); a = z[..., 3:].astype(np.float32) / 255
    t = np.array(tint, np.float32); o = z.copy()
    if kind == "grey":
        k = 0.42 + 0.58 * (1 - (1 - np.clip(L, 0, 1)) ** 2.4); new = k * (t * (1 - k ** 4) + k ** 4); na = 1 - (1 - a) ** 1.6
    elif kind == "gold":
        k = np.clip((L - 0.45) / 0.5, 0, 1); new = t * (1 - k ** 1.5) + np.array((1.0, 0.98, 0.84), np.float32) * k ** 1.5; na = 1 - (1 - a) ** 2.2
    else:                # la même teinte, bien plus lumineuse : lilas clair au bord, blanc au cœur
        g = np.clip((L - 0.12) / 0.5, 0, 1); new = t * (1 - g) + g; na = a * np.clip(0.3 + 1.2 * g, 0, 1)
    o[..., :3] = ((c * (1 - f) + np.clip(new, 0, 1) * f) * 255).round(); o[..., 3:] = ((a * (1 - f) + na * f) * 255).round(); return o


def one(job):
    d, n, test = job; h = d.replace("_t2", ""); D = os.path.join(ROOT, "assets", "characters", d); A = json.load(open(os.path.join(D, h + ".json")))["anims"]
    if n not in A or A[n].get("clair"): return d, n, None
    a = A[n]; kind, _, tint = SPEC[h]; t = Image.open(os.path.join(D, a["file"])).convert("RGBA"); Z = [np.asarray(sprite(None, t, a, i)) for i in range(a["frames"])]; N = len(Z); out = []
    for i, z in enumerate(Z):
        near = [Z[(i + s) % N] for s in ((-3, 3) if a.get("loop") else (-3, -2, 2, 3)) if a.get("loop") or 0 <= i + s < N]
        if n in ("super_spin", "atk2") and h != "gravel": near = []
        out.append(trail(z, kind, near, max(1, a.get("res", 1)), n, d if kind == "gold" else h))
    if h == "barbare" and n == "atk2":      # moulinet de hache : la bande, jamais la cape ni la jupe qu'elle entoure
        r = a.get("res", 1); y, x = np.mgrid[:Z[0].shape[0], :Z[0].shape[1]]; x = x / r - a["origin"][0]; y = y / r - a["origin"][1]
        for i, m in enumerate(out):
            m = ndimage.binary_fill_holes(m); body = (y < -30) & (np.abs(x) < 46) if i == 8 else ((x + 3) / 31) ** 2 + ((y + 36) / 46) ** 2 < 1
            out[i] = ndimage.binary_opening(m & ~body, iterations=2 * r) if 3 <= i <= 8 else m & False
    big = max(m.sum() for m in out); out = [light(z, m, tint, kind) if m.sum() > big * (0 if kind == "violet" else 0.3 if kind == "grey" else 0.08) else z for z, m in zip(Z, out)]      # les petites taches (cape, fourrure) ne sont pas des traînées
    if d == "marius_t2" and n == "finisher":      # le crâne a la couleur de la traînée : le corps des deux images d'impact est remis tel quel
        r = a["res"]; P = [((a["origin"][0] - 15 + x) * r, (a["origin"][1] - 85 + y) * r) for x, y in ((31, 18), (36, 15.5), (41.7, 17), (42.7, 23), (40.5, 28), (46, 32), (54, 37), (54, 50), (28, 50), (22, 40), (0, 36), (0, 15.5), (20, 15.5), (26.5, 18.5), (27, 14), (30, 16))]
        k = Image.new("L", (Z[0].shape[1], Z[0].shape[0])); ImageDraw.Draw(k).polygon(P, fill=255); k = np.asarray(k)[..., None] > 0
        for i in (11, 12): out[i] = np.where(k, Z[i], out[i])
    if test: return d, n, (Z, out)
    w, hh = Z[0].shape[1], Z[0].shape[0]; cols = max(1, 8192 // w); T = Image.new("RGBA", (w * min(cols, N), hh * ((N - 1) // cols + 1)))
    for i, m in enumerate(out): T.paste(Image.fromarray(m, "RGBA"), (i % cols * w, i // cols * hh))
    T.save(os.path.join(D, a["file"])); return d, n, cols if cols < N else 0


if __name__ == "__main__":
    test = [a[7:] for a in sys.argv[1:] if a.startswith("--test=")]; ds = [a for a in sys.argv[1:] if not a.startswith("--")] or [h + t for h in SPEC for t in ("", "_t2")]
    jobs = [(d, n, bool(test)) for d in ds for n in SPEC[d.replace("_t2", "")][1] if os.path.isdir(os.path.join(ROOT, "assets", "characters", d))]
    with ProcessPoolExecutor(4) as p: R = [r for r in p.map(one, jobs) if r[2] is not None]
    if test:
        rows = []
        for d, n, (Z, O) in R:
            df = [int(np.abs(a.astype(int) - b).sum()) for a, b in zip(Z, O)]; L = sorted(np.argsort(df)[-6:])
            for q in (Z, O):
                row = Image.new("RGB", (1500, 150), (38, 28, 44)); b = Image.fromarray(np.max([z for z in Z], 0), "RGBA").getbbox()
                for j, i in enumerate(L): m = Image.fromarray(q[i], "RGBA").crop(b); m.thumbnail((246, 148)); row.paste(m, (j * 250, 0), m)
                rows.append(row)
        half = (len(rows) + 3) // 4 * 2; o = Image.new("RGB", (3000, 150 * half))
        for i, r in enumerate(rows): o.paste(r, (i // half * 1500, i % half * 150))
        o.resize((2000, 100 * half)).save(test[0])
    else:
        for d in ds:
            jp = os.path.join(ROOT, "assets", "characters", d, d.replace("_t2", "") + ".json")
            if not os.path.exists(jp): continue
            J = json.load(open(jp))
            for e, n, c in R:
                if e != d: continue
                a = J["anims"][n]; a.pop("t", None); a.pop("cols", None); a["clair"] = True
                if c: a["cols"] = c
            json.dump(J, open(jp, "w"), indent=1); trim_sheets.trim(jp)
