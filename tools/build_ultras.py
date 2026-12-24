"""Ultras de Walker et de Kade-Cop, depuis les images Higgsfield de docs/higgsfield/ultras.

camion_*.webp -> assets/fx/camion_{corps0,corps1,corps2,rampe,roue_ar,roue_av}.png + camion.json (4 px par unité de jeu) :
le même camion avec trois gestes du chauffeur ; la rampe et les roues sont détachées pour être animées par scripts/truck.gd.
kade_pointe.webp -> assets/characters/flic/flic_point.png : la pose « doigt pointé vers le sol » (animation "point").

usage : python tools/build_ultras.py
"""
import json
import numpy as np
from PIL import Image

SRC = "docs/higgsfield/ultras/"
RES = 4


def key(im):
    """Fond magenta retiré, bords débarrassés de la couleur du fond."""
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    bg = np.median(np.concatenate([a[:6].reshape(-1, 3), a[-6:].reshape(-1, 3)]), 0)
    m = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
    mb = min(bg[0], bg[2]) - bg[1]
    al = np.clip(1 - (m - 0.3 * mb) / (0.62 * mb), 0, 1)
    c = np.where(al[..., None] > 0.03, (a - (1 - al[..., None]) * bg) / np.maximum(al[..., None], 0.03), 0)
    return np.dstack([np.clip(c, 0, 255), al * 255])


def shrink(a, k):
    """Réduction en alpha prémultiplié : pas de liseré sombre ou rose."""
    p = a.copy()
    p[..., :3] *= p[..., 3:] / 255
    h, w = a.shape[:2]
    size = (max(1, round(w * k)), max(1, round(h * k)))
    q = np.dstack([np.asarray(Image.fromarray(p[..., i]).resize(size, Image.LANCZOS)) for i in range(4)])
    al = np.clip(q[..., 3:], 0, 255)
    rgb = np.where(al > 2, q[..., :3] * 255 / np.maximum(al, 2), 0)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), al]).round().astype(np.uint8), "RGBA")


# ---- camion : repères en pixels de l'image d'origine (2720 x 1530)
X0, Y0, X1, Y1 = 296, 490, 2400, 1350
GROUND = 1341
K = 340.0 * RES / (2388 - 310)            # le camion fait 340 unités de long
WHEELS = {"roue_ar": (708, 1172), "roue_ar2": (1060, 1172), "roue_av": (2038, 1173)}
R = 172
PIVOT = (525, 900)
yy, xx = np.mgrid[0:1530, 0:2720]
ramp = (xx < 1306) & (yy < np.where(xx < 560, 948, np.where(xx < 1026, 934 - (xx - 560) * 0.105, 868)))

for i, n in enumerate(("conduite", "signal", "feu")):
    a = key(Image.open(SRC + "camion_%s.webp" % n))
    if i == 0:
        r = a.copy()
        r[~ramp] = 0
        shrink(r[640:960, X0:1330], K).save("assets/fx/camion_rampe.png")
        for w in ("roue_ar", "roue_av"):
            cx, cy = WHEELS[w]
            d = a.copy()
            d[(xx - cx) ** 2 + (yy - cy) ** 2 > R * R] = 0
            # ne garder que le pneu : l'ombre noire du garde-boue entre les crampons s'en va
            t = d[cy - R:cy + R, cx - R:cx + R]
            rr = np.hypot(*(np.mgrid[-R:R, -R:R] + 0.5))
            t[(rr > 150) & (t[..., :3].max(2) < 34)] = 0
            shrink(t, K).save("assets/fx/camion_%s.png" % w)
    a[ramp] = 0
    for cx, cy in WHEELS.values():
        disk = (xx - cx) ** 2 + (yy - cy) ** 2 <= (R + 3) ** 2
        a[disk & (yy < 1130)] = (16, 7, 16, 255)
        a[disk & (yy >= 1130)] = 0
    a[1180:1260, 866:902] = 0                # bout d'essieu isolé entre les deux pneus
    shrink(a[Y0:Y1, X0:X1], K).save("assets/fx/camion_corps%d.png" % i)

cxm = (310 + 2388) / 2
u = lambda x, y: [round((x - cxm) * K / RES, 2), round((y - GROUND) * K / RES, 2)]
json.dump({"res": RES, "corps": u(X0, Y0), "rampe": u(X0, 640), "pivot": u(*PIVOT), "verin": u(960, 925), "verin_bras": u(900, 870),
           "bouche": u(1300, 760), "culasse": u(310, 760), "pot": u(1490, 525), "rayon": round(R * K / RES, 2),
           "roues": [["roue_ar", *u(*WHEELS["roue_ar"])], ["roue_ar", *u(*WHEELS["roue_ar2"])], ["roue_av", *u(*WHEELS["roue_av"])]]},
          open("assets/fx/camion.json", "w"))

# ---- Kade-Cop : doigt pointé
a = key(Image.open(SRC + "kade_pointe.webp"))
pink = (a[..., 0] > a[..., 2]) & (a[..., 2] > a[..., 1])      # reflet rose du fond sur le contour
a[..., 2] = np.where(pink, a[..., 1] * 0.9, a[..., 2])
a[..., 0] = np.where(pink, np.minimum(a[..., 0], a[..., 1] * 1.9 + 14), a[..., 0])
ys, xs = np.where(a[..., 3] > 40)
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
H = 88                                       # debout, pieds pendants
k = H * RES / (y1 - y0)
foot = xs[ys > y1 - (y1 - y0) * 0.12]
im = shrink(a[y0:y1, x0:x1], k)
w, h = -(-im.width // RES), -(-im.height // RES)
cell = Image.new("RGBA", (w * RES, h * RES))
cell.paste(im, (0, h * RES - im.height))
cell.save("assets/characters/flic/flic_point.png")
J = json.load(open("assets/characters/flic/flic.json"))
J["anims"]["point"] = {"file": "flic_point.png", "frames": 1, "w": w, "h": h, "origin": [round((foot.min() + foot.max()) / 2 * k / RES - x0 * k / RES), h - 1],
                       "fps": 12, "loop": True, "res": RES}
json.dump(J, open("assets/characters/flic/flic.json", "w"), indent=1)
print("camion K=%.3f" % K, "kade", J["anims"]["point"])
