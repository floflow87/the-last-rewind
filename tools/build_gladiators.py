"""Planches des gladiateurs des Jardins, à partir des vidéos Higgsfield sur fond vert
(docs/higgsfield/anims_jardins/). Numéros d'images : ceux de la vidéo à 24 i/s.
Usage : python tools/build_gladiators.py [spear ...]   puis   godot --headless --import
Chaque image est recentrée sur le corps ("follow") quand la vidéo déplace le personnage : c'est le jeu qui le déplace."""
import json, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VID = os.path.join(ROOT, "docs", "higgsfield", "anims_jardins")
OUT = os.path.join(ROOT, "assets", "characters", "enemies")
RES = 3
GAMMA = 0.72
# x, y : pieds dans la vidéo (px) ; scale : unités de jeu par px de vidéo
CFG = {"spear": {"scale": 0.185, "ground": 644, "anims": {
    "idle": {"v": "lancier_1", "x": 420, "f": list(range(0, 36, 3)), "fps": 8, "loop": True},
    "walk": {"v": "lancier_1", "x": 420, "f": list(range(44, 90, 2)), "fps": 14, "loop": True},
    "attack": {"v": "lancier_1", "x": 420, "f": [119, 120, 126, 134, 142, 143, 144, 146, 148, 154, 162, 174, 175, 177, 181], "fps": 14, "phases": [6, 8]},
    "hurt": {"v": "lancier_2", "x": 700, "f": [6, 8, 10], "fps": 14},
    "airborne": {"v": "lancier_2", "follow": True, "lift": 150, "f": [24, 26, 28, 30, 32, 34, 36, 38], "fps": 12},
    "knockdown": {"v": "lancier_2", "follow": True, "f": [39, 40, 42, 44, 46, 48, 50, 52, 54], "fps": 14},
    "getup": {"v": "lancier_2", "follow": True, "f": [76, 78, 80, 82, 84, 86, 92, 98, 100, 101, 102, 103, 104, 108], "fps": 14},
}}}


def key(a):
    """fond vert -> transparence, sans liseré vert"""
    a = a.astype(np.float32)
    g = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    al = np.clip((70 - g) / 45, 0, 1)
    m = Image.fromarray((al * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    al = np.minimum(al, np.maximum(np.asarray(m) / 255.0, 0))
    a[..., 1] = np.minimum(a[..., 1], np.maximum(a[..., 0], a[..., 2]) * 1.02)
    a = 255.0 * np.clip(a / 255.0, 0, 1) ** GAMMA      # éclairci : le jeu renforce les contrastes, il se perdait dans l'ombre
    # ce qui touche le bord gauche ou droit de la vidéo finit en pointes au lieu d'être tranché net
    h, w = al.shape
    zig = 5 + 9 * np.abs(((np.arange(h) / 9.0) % 2) - 1)
    for side in (0, 1):
        edge = al[:, :3] if side == 0 else al[:, -3:]
        if (edge > 0.4).any():
            d = np.arange(w) if side == 0 else w - 1 - np.arange(w)
            al = al * np.clip((d[None, :] - zig[:, None]) / 2.0, 0, 1)
    return np.dstack([a, al * 255])


def body_x(al):
    """centre du corps : les colonnes épaisses (la lance, fine, ne compte pas)"""
    th = (al > 128).sum(0)
    w = np.where(th > 34, th, 0).astype(float)
    return float((w * np.arange(w.size)).sum() / max(1.0, w.sum()))


def frames(video, idx, tmp):
    d = os.path.join(tmp, video)
    if not os.path.isdir(d):
        os.makedirs(d)
        subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(VID, video + ".mp4"), "-start_number", "0", os.path.join(d, "f%03d.png")], check=True)
    return [key(np.asarray(Image.open(os.path.join(d, "f%03d.png" % i)).convert("RGB"))) for i in idx]


def build(k, cfg, tmp):
    os.makedirs(os.path.join(OUT, k), exist_ok=True)
    man = {"anims": {}}
    # écart entre le centre du corps et celui des pieds, en garde : les images recentrées finissent pile sur l'attente
    i0 = cfg["anims"]["idle"]
    off = body_x(frames(i0["v"], i0["f"][:1], tmp)[0][..., 3]) - i0["x"]
    for name, s in cfg["anims"].items():
        fr = frames(s["v"], s["f"], tmp)
        crops = []
        for r in fr:
            al = r[..., 3]
            ax = body_x(al) - off if s.get("follow") else s["x"]
            ay = cfg["ground"]
            if "lift" in s:                         # en l'air : hauteur du corps constante, le jeu gère l'altitude
                rows = np.where((al > 128).sum(1) > 40)[0]
                ay = (rows.min() + rows.max()) / 2 + s["lift"]
            crops.append((r, ax, ay))
        # boîte commune, en px de vidéo relatifs aux pieds
        x0 = min(np.where((r[..., 3] > 8).any(0))[0].min() - ax for r, ax, ay in crops) - 4
        x1 = max(np.where((r[..., 3] > 8).any(0))[0].max() - ax for r, ax, ay in crops) + 4
        y0 = min(np.where((r[..., 3] > 8).any(1))[0].min() - ay for r, ax, ay in crops) - 4
        y1 = max(np.where((r[..., 3] > 8).any(1))[0].max() - ay for r, ax, ay in crops) + 4
        sc = cfg["scale"]
        w, h = int(np.ceil((x1 - x0) * sc)), int(np.ceil((y1 - y0) * sc))
        cols = max(1, min(len(crops), 8192 // (w * RES)))
        rows = (len(crops) + cols - 1) // cols
        sheet = Image.new("RGBA", (w * RES * cols, h * RES * rows))
        for i, (r, ax, ay) in enumerate(crops):
            p = r.copy(); p[..., :3] *= p[..., 3:] / 255.0
            # fenêtre (éventuellement hors de l'image) puis réduction propre
            W, H = int(round(w / sc)), int(round(h / sc))
            pad = np.zeros((H, W, 4), np.float32)
            sx, sy = int(round(ax + x0)), int(round(ay + y0))
            ux0, uy0 = max(0, sx), max(0, sy)
            ux1, uy1 = min(p.shape[1], sx + W), min(p.shape[0], sy + H)
            pad[uy0 - sy:uy1 - sy, ux0 - sx:ux1 - sx] = p[uy0:uy1, ux0:ux1]
            o = np.dstack([np.asarray(Image.fromarray(pad[..., c]).resize((w * RES, h * RES), Image.LANCZOS)) for c in range(4)])
            al = np.clip(o[..., 3:], 0, 255)
            o[..., :3] = np.where(al > 1, o[..., :3] * 255 / np.maximum(al, 1), 0)
            o[..., 3:] = al
            sheet.paste(Image.fromarray(np.clip(o, 0, 255).astype(np.uint8), "RGBA"), ((i % cols) * w * RES, (i // cols) * h * RES))
        fn = "%s_%s.png" % (k, name)
        sheet.save(os.path.join(OUT, k, fn))
        a = {"file": fn, "frames": len(crops), "w": w, "h": h, "origin": [int(round(-x0 * sc)), int(round(-y0 * sc))],
             "fps": s["fps"], "loop": s.get("loop", False), "res": RES}
        if rows > 1: a["cols"] = cols
        if "phases" in s: a["phases"] = s["phases"]
        man["anims"][name] = a
        print(k, name, a)
    mp = os.path.join(OUT, k, k + ".json")
    json.dump(man, open(mp, "w"), indent=1)
    ep = os.path.join(OUT, "enemies.json"); en = json.load(open(ep)); i = man["anims"]["idle"]
    en[k] = {"file": "%s/%s" % (k, i["file"]), "w": i["w"], "h": i["h"], "origin": i["origin"]}
    json.dump(en, open(ep, "w"), indent=1)


with tempfile.TemporaryDirectory() as tmp:
    for k in (sys.argv[1:] or CFG):
        build(k, CFG[k], tmp)
