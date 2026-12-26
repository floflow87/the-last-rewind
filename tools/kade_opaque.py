"""Kade-Cop, tenue 1 : son corps est opaque à 100 % sur toutes les poses.

L'ancien détourage prenait la lueur bleue de la matraque pour du fond : torse et jambes troués (décharge, provocation, appel, tir, coup montant),
corps translucide sous le dôme. Chaque pose est recalée sur son image de tournage (tools/hd/pack_hd.py, SPEC flic) et ses trous reprennent les vrais pixels.

Usage : python tools/kade_opaque.py DOSSIER_VIDEOS [anim ...]   (vidéos Higgsfield du 13 et du 14/12/2026 : 140.mp4 ... 157.mp4)"""
import json, os, re, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
import trim_sheets
from tenues_pilote import ROOT, sprite
DIR = os.path.join(ROOT, "assets", "characters", "flic")
W, H = 1280, 720
TEX = 9.0
CALM = {"super_spin"}      # dôme : le corps ne bouge pas, on le prend sur l'image la plus claire
TODO = ["super_spin", "launcher", "jump", "finisher", "land", "superair_hit", "shoot", "dodge", "enter", "air_attack", "taunt", "call", "super_charge", "superair_dive", "hurt", "airborne"]


def spec():
    t = open(os.path.join(ROOT, "tools", "hd", "pack_hd.py"), encoding="utf-8").read(); t = t[t.index('    "flic": {'):]; t = t[:t.index("\n    },")]
    return {m[1]: (m[2], int(m[3]), int(m[4]), int(m[5] or 1)) for m in re.finditer(r'"(\w+)":\s*\("(\d+)_flic[^"]*", (\d+), (\d+), "\w+", \d+, \w+, \w+(?:, (\d+))?', t)}


def frames(p, want):
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", p, "-vf", f"scale={W}:{H}", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True).stdout
    F = np.frombuffer(r, np.uint8).reshape(-1, H, W, 3); return [F[min(i, len(F) - 1)].copy() for i in want]


def match(S, M, R):
    """décalage qui superpose le mieux S (là où M est vrai) à l'image R : somme des carrés, par FFT"""
    h, w = R.shape[0] + S.shape[0], R.shape[1] + S.shape[1]; f = lambda x: np.fft.rfft2(x, (h, w))
    fr, fr2, fms, fm = f(R), f(R * R), f((S * M)[::-1, ::-1]), f(M[::-1, ::-1].astype(float))
    inv = lambda x: np.fft.irfft2(x, (h, w)); n = max(1, M.sum())
    e = ((S * S * M).sum() - 2 * inv(fr * fms) + inv(fr2 * fm)) / n; inside = inv(np.fft.rfft2(np.ones(R.shape), (h, w)) * fm) / n
    e[inside < 0.97] = 1e9; y, x = np.unravel_index(e.argmin(), e.shape)
    return e[y, x], x - S.shape[1] + 1, y - S.shape[0] + 1


def lum(a): return a[..., :3].astype(float).mean(-1)


def body(raw):
    """silhouette pleine du personnage sur l'image de tournage"""
    r = raw.astype(int); bg = np.median(np.concatenate([r[:40].reshape(-1, 3), r[:, :40].reshape(-1, 3)]), 0)
    d = np.abs(r - bg).max(-1); R, G, B = r[..., 0], r[..., 1], r[..., 2]
    fx = (B > 150) & (B > R + 25) | (R + G + B > 700) | (R > 170) & (R > G * 1.9)                              # éclairs, blanc brûlé, éclats rouges
    L = r.sum(-1) / 3.0; m1 = ndimage.uniform_filter(L, 11); tex = np.sqrt(np.maximum(ndimage.uniform_filter(L * L, 11) - m1 * m1, 0))
    violet = (B > G * 1.2) & (R > G * 0.95) & (R < 165) | (B > R * 1.25)
    halo = violet & (tex < TEX)                                                                                # lueur de l'arme sur le fond : violette et lisse
    halo = ndimage.binary_opening(halo, iterations=3)
    s = (d > 26) & ~fx & ~halo
    s = ndimage.binary_opening(s, iterations=2); s = ndimage.binary_fill_holes(ndimage.binary_closing(np.pad(s, 12), iterations=9)[12:-12, 12:-12]); s = ndimage.binary_opening(s, iterations=6)
    heart = ndimage.binary_dilation(ndimage.binary_opening(s, iterations=16), iterations=8)                      # torse et cuisses
    s &= heart | ~(violet | (d < 40)); s = ndimage.binary_opening(s, iterations=2)
    lab, n = ndimage.label(s)
    if not n: return s
    z = np.bincount(lab.ravel()); z[0] = 0; return lab == z.argmax()


def place(cell, F, s):
    """meilleure image de F (tons ramenés à ceux de la planche) et décalage au pixel"""
    w, h = round(cell.width * s), round(cell.height * s); C = np.asarray(cell.resize((w, h), Image.BOX)); M = C[..., 3] > 250; X = (lum(C) - 18) / 0.82; q = 8
    c = np.asarray(cell.resize((round(cell.width * s / q), round(cell.height * s / q)), Image.BOX)); m = c[..., 3] > 250
    best = min((match((lum(c) - 18) / 0.82, m, lum(np.asarray(Image.fromarray(f).resize((W // q, H // q), Image.BOX)))) + (k,) for k, f in enumerate(F)), key=lambda e: e[0])
    _, x, y, k0 = best; x, y = x * q, y * q; ys, xs = np.where(M); j = slice(None, None, max(1, len(ys) // 5000)); ys, xs = ys[j], xs[j]; v = X[ys, xs]; res = []
    for k in range(max(0, k0 - 1), min(len(F), k0 + 2)):
        L = np.pad(lum(F[k]), 420, mode="edge"); at = lambda X0, Y0: np.minimum(np.abs(L[ys + 420 + Y0, xs + 420 + X0] - v), 60).mean()
        e, a, b = min((at(xx, yy), xx, yy) for yy in range(y - 9, y + 10, 3) for xx in range(x - 9, x + 10, 3)); res.append(min((at(xx, yy), xx, yy, k) for yy in range(b - 2, b + 3) for xx in range(a - 2, a + 3)))
    return min(res)


def cut(img, x, y, w, h, fill):
    o = np.full((h, w) + img.shape[2:], fill, img.dtype); y0, x0 = max(0, y), max(0, x); y1, x1 = min(H, y + h), min(W, x + w)
    o[y0 - y:y1 - y, x0 - x:x1 - x] = img[y0:y1, x0:x1]; return o


def one(job):
    n, v, a0, st, vd = job; a = json.load(open(os.path.join(DIR, "flic.json")))["anims"][n]; t = Image.open(os.path.join(DIR, a["file"])).convert("RGBA")
    im = [sprite(None, t, a, i) for i in range(a["frames"])]; s = 0.94 if v == "155" else 1.55; out = []; log = []
    lo = max(0, a0 - 6); F = frames(os.path.join(vd, v + ".mp4"), range(lo, a0 + st * len(im) + 2)); P = []
    pp = os.path.join(ROOT, "tools", "kade_poses.json"); known = json.load(open(pp)).get(n) if os.path.exists(pp) else None      # calages déjà trouvés
    if known: P = [(e, x, y, k - lo) for e, x, y, k in known]; log = [round(e, 1) for e, *_ in known]
    else:
      for i, c in enumerate(im):
        k0 = max(0, a0 + i * st - lo - 5); e, x, y, k = place(c, F[k0:max(1, a0 + i * st - lo)], s); k += k0; P.append((e, x, y, k)); log.append(round(float(e), 1))
    where = [(round(float(e), 2), int(x), int(y), int(k + lo)) for e, x, y, k in P]
    if n in CALM: j = min(range(len(im)), key=lambda i: P[i][0]); P = [P[j]] * len(im)
    for (e, x, y, k), c in zip(P, im):
        w, h = round(c.width * s), round(c.height * s); raw = F[k]; B = body(raw)
        if n == "shoot": B |= body(F[max(0, k - 3)]) & body(F[min(len(F) - 1, k + 3)])      # éclair du tir : torse brûlé, la pose est tenue
        r = Image.fromarray(cut(raw, x, y, w, h, 0)).resize(c.size, Image.LANCZOS); m = Image.fromarray(cut(B.astype(np.uint8) * 255, x, y, w, h, 0)).resize(c.size, Image.BOX)
        o = np.asarray(c).astype(np.float32); r = np.asarray(r).astype(np.float32); m = np.asarray(m) > 200
        ok = (o[..., 3] > 250) & ndimage.binary_erosion(m, iterations=3) & (np.abs(lum(r) * 0.82 + 18 - lum(o)) < 25)
        if ok.sum() > 500:      # mêmes tons que la planche
            for z in range(3): g = np.polyfit(r[ok][:, z], o[ok][:, z], 1); r[..., z] = r[..., z] * g[0] + g[1]
        m = ndimage.binary_erosion(m, iterations=1); al = np.asarray(Image.fromarray(m.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(0.6))).astype(np.float32) / 255
        oa = o[..., 3] / 255; A = oa + al * (1 - oa); col = (o[..., :3] * oa[..., None] + r.clip(0, 255) * (al * (1 - oa))[..., None]) / np.maximum(A, 0.004)[..., None]
        z = np.dstack([col, A * 255]).clip(0, 255).round().astype(np.uint8); z[A < 0.004] = 0
        if n in ("hurt", "airborne"):      # traînée violette de l'ancien fond, derrière les éclats
            R, G, U = (z[..., d].astype(int) for d in range(3)); p = (R > G * 1.35) & (U > G * 1.25) & (R < 150) & (U < 150) & ~ndimage.binary_dilation(m, iterations=2); z[p] = 0
        out.append(Image.fromarray(z, "RGBA"))
    return n, out, log, where


if __name__ == "__main__":
    vd = sys.argv[1]; jp = os.path.join(DIR, "flic.json"); J = json.load(open(jp)); SP = spec(); todo = sys.argv[2:] or TODO; pp = os.path.join(ROOT, "tools", "kade_poses.json"); KP = json.load(open(pp)) if os.path.exists(pp) else {}
    with ProcessPoolExecutor(4) as pool:
        for n, im, log, where in pool.map(one, [(n, SP[n][0], SP[n][1], SP[n][3], vd) for n in todo]):
            a = J["anims"][n]; w, h = im[0].size; cols = max(1, 8192 // w); T = Image.new("RGBA", (w * min(cols, len(im)), h * ((len(im) - 1) // cols + 1)))
            for i, m in enumerate(im): T.paste(m, (i % cols * w, i // cols * h))
            T.save(os.path.join(DIR, a["file"])); a.pop("t", None); a.pop("cols", None)
            if cols < len(im): a["cols"] = cols
            KP[n] = where
            print(n, "écart moyen", round(sum(log) / len(log), 1), "max", max(log), "pose", log.index(max(log)), flush=True)
    json.dump(KP, open(pp, "w"))
    json.dump(J, open(jp, "w"), indent=1); trim_sheets.trim(jp)
