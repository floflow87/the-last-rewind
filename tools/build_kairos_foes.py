"""Rapace (drone aux serres) et objets lancés de la Cité Kairos, à partir des images Higgsfield de docs/higgsfield/objets_kairos/.
Les autres ennemis viennent des vidéos : voir build_gladiators.py."""
import json, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_gladiators as bg

ROOT = bg.ROOT; SRC = os.path.join(ROOT, "docs", "higgsfield", "objets_kairos")
OUT = os.path.join(ROOT, "assets", "characters", "enemies", "raptor"); PR = os.path.join(ROOT, "assets", "props")
RES, CW, CH = 3, 104, 84                        # case, en unités de jeu
bg.KEY = "magenta"


def drone(n):
    a = bg.key(np.asarray(Image.open(os.path.join(SRC, n + ".webp")).convert("RGB")))
    a[..., :3] *= a[..., 3:] / 255.0
    return a


a, b = drone("rapace_ouvert"), drone("rapace_ferme")
ys, xs = np.where(np.maximum(a[..., 3], b[..., 3]) > 60)
box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1); k = 84.0 * RES / (box[2] - box[0])


def frame(src, ang=0.0, dy=0.0):
    im = [Image.fromarray(src[..., c]).crop(box).resize((84 * RES, round((box[3] - box[1]) * k)), Image.LANCZOS) for c in range(4)]
    o = []
    for c in im:                                 # case, puis rotation autour du centre du drone
        p = Image.new("F", (CW * RES, CH * RES)); p.paste(c, (10 * RES, CH * RES - c.height - 6 * RES + round(dy * RES)))
        o.append(np.asarray(p.rotate(ang, Image.BICUBIC, center=(CW * RES / 2, CH * RES * 0.55))))
    o = np.dstack(o); al = np.clip(o[..., 3:], 0, 255)
    o[..., :3] = np.where(al > 1, o[..., :3] * 255 / np.maximum(al, 1), 0); o[..., 3:] = al
    return Image.fromarray(np.clip(o, 0, 255).astype(np.uint8), "RGBA")


ANIMS = {
    "idle": ([(a, s, 0) for s in (0, 1, 2, 1, 0, -1, -2, -1)], 8, True),
    "walk": ([(a, s, 0) for s in (-7, -8, -9, -8)], 8, True),
    "attack": ([(a, s, 0) for s in (0, -3, -6, -9, -11, -12, -2, 3, 2, 0)], 14, False),
    "grab": ([(b, s, 0) for s in (0, 2, 3, 2, 0, -2, -3, -2)], 14, True),
    "hurt": ([(a, 10, 0), (a, 6, 0)], 14, False),
    "airborne": ([(a, s, 0) for s in (14, 26, 38, 50)], 10, False),
    "knockdown": ([(a, 24, 6), (a, 14, 8), (a, 17, 8)], 12, False),
    "getup": ([(a, s, d) for s, d in ((17, 8), (12, 6), (18, 6), (8, 3), (4, 1), (0, 0))], 14, False),
}
os.makedirs(OUT, exist_ok=True); man = {"anims": {}}
for n, (fr, fps, loop) in ANIMS.items():
    sh = Image.new("RGBA", (CW * RES * len(fr), CH * RES))
    for i, f in enumerate(fr): sh.paste(frame(*f), (i * CW * RES, 0))
    fn = "raptor_%s.png" % n; sh.save(os.path.join(OUT, fn))
    man["anims"][n] = {"file": fn, "frames": len(fr), "w": CW, "h": CH, "origin": [CW // 2, CH - 6], "fps": fps, "loop": loop, "res": RES}
man["anims"]["attack"]["phases"] = [6, 7]
json.dump(man, open(os.path.join(OUT, "raptor.json"), "w"), indent=1)
ep = os.path.join(OUT, "..", "enemies.json"); en = json.load(open(ep))
en["raptor"] = {"file": "raptor/raptor_idle.png", "w": CW, "h": CH, "origin": [CW // 2, CH - 6]}
json.dump(en, open(ep, "w"), indent=1)
m = Image.open(os.path.join(SRC, "mine.webp")).convert("RGBA")
m = m.crop(m.getchannel("A").point(lambda v: 255 * (v > 100)).getbbox())
m.resize((96, round(96 * m.height / m.width)), Image.LANCZOS).save(os.path.join(PR, "kairos_mine.png"))
