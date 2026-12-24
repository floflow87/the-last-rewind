#!/usr/bin/env python3
"""Planches d'explosion sans coupure : le nuage d'origine etait tronque par le haut de la video.
Le cadre est agrandi, le voile ovale retire et le sommet du nuage reconstruit (bourrelets en miroir, contour).
Planches d'origine : docs/higgsfield/effets_explosions. Usage : python3 -B tools/build_explosions.py"""
import json, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "fx")
SRC = os.path.join(OUT, "..", "..", "docs", "higgsfield", "effets_explosions")


def cells(n):
    j = json.load(open(f"{SRC}/{n}.json"))
    a = np.asarray(Image.open(f"{SRC}/{n}.webp").convert("RGB")).astype(np.float32) / 255
    w, h, c = j["w"], j["h"], j["cols"]
    return j, [a[k // c * h:k // c * h + h, k % c * w:k % c * w + w].copy() for k in range(j["frames"])]


def save(n, j, fr, **kw):
    h, w = fr[0].shape[:2]
    c = j["cols"]
    sh = np.zeros((((len(fr) - 1) // c + 1) * h, c * w, 3), np.float32)
    for k, f in enumerate(fr):
        sh[k // c * h:k // c * h + h, k % c * w:k % c * w + w] = f
    Image.fromarray((np.clip(sh, 0, 1) * 255).astype(np.uint8)).save(f"{OUT}/{n}.png", optimize=True)
    j = dict(j, w=w, h=h, frames=len(fr), **kw)
    json.dump(j, open(f"{OUT}/{n}.json", "w"), separators=(",", ":"))


def explosion():
    j, fr = cells("explosion")
    h, w = fr[0].shape[:2]
    xs = np.arange(w)
    M = np.max([f.max(2) for f in fr[9:30]], 0)                        # voile : luminosite jamais depassee une fois le nuage coupe
    M = nd.gaussian_filter(nd.grey_closing(M, (9, 9)), 2)
    mid = w * .49
    up = M[:int(h * .5)]
    good = (abs(xs - mid) < 150) & (up.max(0) > .88)
    cut = np.array([np.argmax(up[:, x] > .88) for x in xs]).astype(float)
    cut = np.clip(np.polyval(np.polyfit(xs[good], cut[good], 2), xs), 0, h * .32) + 4      # courbe (ovale) de la coupe
    print("coupe", cut[::48].round())
    PAD = 90
    top = PAD + cut
    yy, xx = np.mgrid[0:h + PAD, 0:w].astype(np.float32)
    # bourrelets : (position dans la largeur du nuage, rayon, hauteur au-dessus de la coupe), du fond vers l'avant
    blobs = [(.50, .17, .15), (.34, .16, .12), (.67, .16, .125), (.20, .14, .06), (.81, .14, .065), (.43, .12, .045),
             (.59, .125, .04), (.08, .105, .015), (.92, .105, .015), (.27, .10, .0), (.74, .10, .0)]
    # largeur du nuage a hauteur de coupe, voile compris, lissee dans le temps (sinon les cotes sautent)
    iv = []
    for f in fr:
        l = nd.grey_opening(f.max(2), (5, 5))
        b = np.array([l[max(0, int(cut[x]) - 16):int(cut[x]) + 24, x].max() for x in xs]) > .16
        b = nd.binary_opening(b, iterations=9) & (abs(xs - mid) < w * .34)
        ix = np.where(b)[0]
        iv.append((ix[0], ix[-1]) if len(ix) else (np.nan, np.nan))
    iv = np.array(iv, float)
    for c in range(2):
        v = np.isfinite(iv[:, c])
        iv[:, c] = np.interp(np.arange(len(fr)), np.where(v)[0], iv[v, c])
        iv[:, c] = nd.gaussian_filter1d(nd.median_filter(iv[:, c], 5), 1.5)
    print("nuage", (iv[:, 1] - iv[:, 0]).round())
    out = []
    for k, f in enumerate(fr):
        g = np.zeros((h + PAD, w, 3), np.float32)
        g[PAD:] = f
        if k < 7:
            out.append(g)                                                # rien n'est encore coupe
            continue
        grow = min(1., .35 + (k - 7) * .13)                              # le sommet gonfle, il n'apparait pas d'un coup
        melt = np.clip((36 - k) / 9., 0, 1)                              # puis ses volutes fondent une a une
        g2 = g.copy()
        x0, x1 = iv[k]
        W = x1 - x0
        z = yy < top[None, :] + 6                                        # tout ce qui est voile est efface
        sparks = (nd.grey_opening(g.max(2), (7, 7)) < .1)                # sauf les etincelles isolees
        g2[z & ~sparks] = 0
        if melt > 0:
            for u, r, e in blobs:
                R = min(max(5., r * W), 46.) * (.7 + .3 * grow) * np.clip(melt * 1.5 - (u * 7 % 1) * .5, 0, 1)
                if R < 3:
                    continue
                cx = x0 + u * W
                cy = top[int(np.clip(cx, 0, w - 1))] - min(e * W, 42.) * grow + R * .15
                d = np.sqrt((xx - cx) ** 2 + ((yy - cy) * 1.08) ** 2)
                a = np.arctan2(yy - cy, xx - cx)
                Rl = R * (1 + .045 * np.sin(a * 5 + u * 20) + .03 * np.sin(a * 9 + u * 41))
                ins = d < Rl
                if not ins.any():
                    continue
                # matiere : un morceau du nuage intact, pris plus bas, retourne pour les bourrelets impairs
                sx = xx if int(u * 100) % 2 else 2 * cx - xx
                sy = np.clip(yy - cy + top[int(np.clip(cx, 0, w - 1))] + R * 1.05 + 8, 0, h + PAD - 1)
                tex = np.stack([nd.map_coordinates(g[..., c], [sy, np.clip(sx, 0, w - 1)], order=1) for c in range(3)], 2)
                tl = tex.max(2)
                tex = np.where((tl > .55)[..., None], tex / np.maximum(tl, .55)[..., None], np.array([1, .43, .03]))
                g2[ins] = tex[ins]
                g2[ins & (d > Rl - min(2.6, R * .2))] = (1, .25, .04)                  # contour des volutes, comme le dessin d'origine
        out.append(g2)
    save("explosion", j, out, ref_h=h, boost=1.15)
    nb = dict(j, file="explosion.png", frames=len(out), w=w, h=h + PAD, fps=34, ref_h=h, boost=1.15)      # petites explosions : meme planche, plus vive
    json.dump(nb, open(f"{OUT}/fire_burst.json", "w"), separators=(",", ":"))


def spikes(n, pad):
    """Eclats : les pointes coupees par le bord sont prolongees en s'affinant."""
    j, fr = cells(n)
    out = []
    for f in fr:
        g = np.pad(f, ((pad, pad), (pad, pad), (0, 0)))
        for rot in range(4):
            g = np.rot90(g, rot).copy() if rot else g
            y = g.shape[0] - pad - 1
            row = g[y].max(1) > .15
            lab, c = nd.label(row)
            for q in range(1, c + 1):
                ix = np.where(lab == q)[0]
                w0, cx = len(ix), ix.mean()
                in_ = np.where(nd.label(g[y - 8].max(1) > .15)[0])[0]
                near = in_[abs(in_ - cx) < w0 * 1.5 + 8]
                sl = np.clip((cx - near.mean()) / 8, -1.2, 1.2) if len(near) else 0
                L = int(min(pad - 2, max(2, w0 * 1.5)))
                for t in range(1, L + 1):
                    ww = w0 * (1 - t / (L + 1))
                    c0 = cx + sl * t
                    a, b = int(round(c0 - ww / 2)), int(round(c0 + ww / 2))
                    for x in range(max(a, 0), min(b + 1, g.shape[1])):
                        s = cx + (x - c0) / max(ww, 1) * (w0 - 1)
                        g[y + t, x] = g[y, int(np.clip(round(s), ix[0], ix[-1]))]
            g = np.rot90(g, -rot).copy() if rot else g
        out.append(g)
    save(n, j, out, ref_h=j["h"], ax=round((j["ax"] * j["w"] + pad) / (j["w"] + 2 * pad), 4), pad=pad)


if __name__ == "__main__":
    explosion()
    spikes("hit_heavy", 24)
    spikes("hit_light", 24)
