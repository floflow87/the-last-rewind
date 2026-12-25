"""ULTRA de Maître Bu, « Le Coup du Vide » : planches du salut et de la pose de dos, coups de pinceau, papier et sceau.
Sources : docs/higgsfield/anims_coeur/wu1.mp4, wu2.mp4 et docs/higgsfield/ultras/encre_*.webp
Usage : python tools/build_bu_encre.py   puis   godot --headless --import"""
import json, os, shutil, tempfile
import numpy as np
from PIL import Image
import build_gladiators as bg

ROOT = bg.ROOT
WU = os.path.join(ROOT, "assets", "characters", "wu")
CFG = {"scale": 0.161, "gamma": 1.0, "dir": "anims_coeur", "key": "magenta", "anims": {
    "idle": {"v": "wu1", "f": [0], "fps": 8},
    "salut": {"v": "wu1", "f": [0, 2, 4, 6, 8, 10, 12, 14, 18, 26, 32, 35, 38, 42, 46, 52, 56, 60, 63, 66, 70, 78, 86, 94], "fps": 24},
    "dos": {"v": "wu2", "ref": 40, "f": [30, 32, 36, 40, 44, 48, 52, 56, 60, 64, 70, 76, 82, 88, 94], "fps": 12}}}
with tempfile.TemporaryDirectory() as t:
    bg.OUT, bg.RES = t, 4
    json.dump({}, open(os.path.join(t, "enemies.json"), "w"))
    bg.build("wu", CFG, t)
    new = json.load(open(os.path.join(t, "wu", "wu.json")))["anims"]
    p = os.path.join(WU, "wu.json")
    d = json.load(open(p))
    for k in ("salut", "dos"):
        shutil.copy(os.path.join(t, "wu", new[k]["file"]), WU)
        d["anims"][k] = new[k]
    json.dump(d, open(p, "w"))

FX = os.path.join(ROOT, "assets", "fx")


def ink(name, box=None):
    im = np.asarray(Image.open(os.path.join(ROOT, "docs", "higgsfield", "ultras", "encre_%s.webp" % name)).convert("RGB")).astype(np.float32)
    if box: im = im[:, int(im.shape[1] * box[0]):int(im.shape[1] * box[1])]
    return im


def save(rgb, al, out, w):
    ys, xs = np.where(al > 20)
    a = np.dstack([rgb, al])[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    im.resize((w, round(im.height * w / im.width)), Image.LANCZOS).save(os.path.join(FX, out))
    print(out, w, round(im.height * w / im.width))


for name, box, out, w in (("trait", None, "encre_trait.png", 1400), ("taches", (0, .33), "encre_tache.png", 420),
                          ("taches", (.36, .66), "encre_lame.png", 520), ("taches", (.68, 1), "encre_lune.png", 460)):
    im = ink(name, box)
    al = np.clip((235 - im.mean(-1)) * 1.35, 0, 255)
    save(np.full(im.shape, (16, 13, 18), np.float32), al, out, w)
im = ink("sceau")
al = np.clip((im[..., 0] - im[..., 1:].mean(-1) - 25) * 2.2, 0, 255)
save(np.full(im.shape, (196, 32, 24), np.float32), al, "encre_sceau.png", 420)
Image.open(os.path.join(ROOT, "docs", "higgsfield", "ultras", "encre_papier.webp")).convert("RGB").resize((1360, 765), Image.LANCZOS).save(os.path.join(FX, "encre_papier.png"))
