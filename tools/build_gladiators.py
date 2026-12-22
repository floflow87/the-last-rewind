"""Planches des gladiateurs des Jardins, à partir des vidéos Higgsfield sur fond vert
(docs/higgsfield/anims_jardins/, et anims_dore/ pour le Quartier Doré). Numéros d'images : ceux de la vidéo à 24 i/s.
Usage : python tools/build_gladiators.py [spear ...]   puis   godot --headless --import
Chaque image est recentrée sur le corps ("follow") quand la vidéo déplace le personnage : c'est le jeu qui le déplace."""
import json, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "characters", "enemies")
RES = 3
GAMMA = 0.72
# x, y : pieds dans la vidéo (px) ; scale : unités de jeu par px de vidéo
def R(a, b, s=1):
    return list(range(a, b, s))


# "x" absent : centre des pieds sur l'image "ref" de la vidéo (0 par défaut) ; "ground" absent : bas des pieds de cette image
CFG = {
"gunner": {"scale": 0.182, "dir": "anims_dore", "anims": {
    "idle": {"v": "porteflingue_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "porteflingue_1", "f": R(68, 113, 2), "fps": 15, "loop": True},
    "attack": {"v": "porteflingue_1", "f": [119, 121, 123, 124, 126, 136, 144, 146, 148, 152, 154, 155, 157, 158, 160, 162, 166, 172, 174, 175, 176, 178, 182], "fps": 14, "phases": [6, 16]},
    "hurt": {"v": "porteflingue_2", "f": [3, 6, 11], "fps": 14},
    "airborne": {"v": "porteflingue_2", "follow": True, "lift": 150, "f": R(27, 44, 2), "fps": 12},
    "knockdown": {"v": "porteflingue_2", "follow": True, "f": [44, 45, 46, 47, 48, 50, 52, 54, 60], "fps": 14},
    "getup": {"v": "porteflingue_2", "follow": True, "f": [78, 80, 81, 82, 83, 84, 87, 88, 89, 90, 93, 94, 95, 96, 100], "fps": 14}}},
"spear": {"scale": 0.185, "anims": {
    "idle": {"v": "lancier_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "lancier_1", "f": R(50, 96, 2), "fps": 14, "loop": True},
    "attack": {"v": "lancier_1", "f": [119, 120, 126, 134, 142, 143, 144, 146, 148, 154, 162, 174, 175, 177, 181], "fps": 14, "phases": [6, 8]},
    "hurt": {"v": "lancier_2", "f": [6, 8, 10], "fps": 14},
    "airborne": {"v": "lancier_2", "follow": True, "lift": 150, "f": R(24, 40, 2), "fps": 12},
    "knockdown": {"v": "lancier_2", "follow": True, "f": [39, 40, 42, 44, 46, 48, 50, 52, 54], "fps": 14},
    "getup": {"v": "lancier_2", "follow": True, "f": [76, 78, 80, 82, 84, 86, 92, 98, 100, 101, 102, 103, 104, 108], "fps": 14}}},
"net": {"scale": 0.19, "anims": {
    "idle": {"v": "retiaire_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "retiaire_1", "f": R(68, 100, 2), "fps": 15, "loop": True},
    "attack": {"v": "retiaire_1", "f": [126, 128, 130, 136, 142, 144, 147, 150, 156, 164, 171, 174, 177, 183, 188], "fps": 14, "phases": [6, 9]},
    "throw": {"v": "retiaire_3", "f": [6, 7, 8, 9, 11, 13, 15, 17, 19, 21, 48, 49, 60, 66, 72, 78, 84, 87, 92], "fps": 14, "phases": [11, 12]},
    "hurt": {"v": "retiaire_2", "f": [5, 7, 10], "fps": 14},
    "airborne": {"v": "retiaire_2", "follow": True, "lift": 150, "f": R(33, 47, 2), "fps": 12},
    "knockdown": {"v": "retiaire_2", "follow": True, "f": [48, 50, 51, 53, 55, 57, 60, 66], "fps": 14},
    "getup": {"v": "retiaire_2", "follow": True, "f": [88, 91, 93, 95, 97, 99, 101, 103, 105, 107, 108, 111], "fps": 14}}},
"shield": {"scale": 0.205, "anims": {
    "idle": {"v": "myrmillon_1", "f": R(0, 36, 3), "fps": 7, "loop": True},
    "walk": {"v": "myrmillon_1", "f": R(58, 90, 2), "fps": 11, "loop": True},
    "attack": {"v": "myrmillon_1", "f": [119, 123, 125, 129, 135, 141, 144, 147, 153, 162, 171, 174, 177, 183], "fps": 14, "phases": [6, 8]},
    "bash": {"v": "myrmillon_3", "f": [45, 48, 51, 56, 62, 72, 75, 78, 84, 93, 102, 105, 108, 112, 117], "fps": 14, "phases": [6, 9]},
    "block": {"v": "myrmillon_3", "f": [6, 9, 24, 27, 30, 36, 43], "fps": 14},
    "hurt": {"v": "myrmillon_2", "f": [5, 7, 9], "erase": [[690, 405, 788, 492]], "fps": 14},
    "airborne": {"v": "myrmillon_2", "follow": True, "lift": 150, "f": R(24, 41, 2), "fps": 12},
    "knockdown": {"v": "myrmillon_2", "follow": True, "f": [42, 43, 45, 47, 49, 52, 56, 60], "fps": 14},
    "getup": {"v": "myrmillon_2", "follow": True, "f": [81, 83, 84, 86, 88, 91, 94, 99, 102, 104, 106, 108, 112], "fps": 14}}},
"varron": {"scale": 0.23, "anims": {
    "idle": {"v": "varron_1", "f": R(0, 36, 3), "fps": 8, "loop": True},
    "walk": {"v": "varron_1", "f": R(63, 115, 2), "fps": 16, "loop": True},
    "attack": {"v": "varron_1", "f": [117, 122, 124, 128, 133, 138, 146, 148, 152, 160, 168, 174, 178, 180, 184, 190], "fps": 14, "phases": [6, 8]},
    "block": {"v": "varron_3", "f": [6, 24, 27, 30, 36, 44, 53], "fps": 14},
    "rage": {"v": "varron_3", "f": [48, 53, 55, 56, 57, 61, 62, 64, 68, 72, 76, 80, 84, 87, 89, 91, 93, 94, 95, 96, 97, 98, 99, 102, 106, 111, 117, 126], "fps": 14},
    "hurt": {"v": "varron_2", "f": [5, 7, 10], "fps": 14},
    "airborne": {"v": "varron_2", "follow": True, "lift": 160, "f": [50, 51, 52], "fps": 12},
    "knockdown": {"v": "varron_2", "follow": True, "f": [54, 56, 58, 60, 61, 62, 63, 66], "fps": 14},
    "getup": {"v": "varron_2", "follow": True, "f": [99, 102, 104, 107, 110, 113, 116, 119, 124, 130, 132, 133, 134, 135, 140], "fps": 14}}},
"varron2": {"scale": 0.23, "anims": {
    "idle": {"v": "varron_3", "ref": 144, "f": R(108, 144, 3), "fps": 9, "loop": True},
    "walk": {"v": "varron_4", "ref": 144, "f": R(15, 55, 2), "fps": 17, "loop": True},
    "attack": {"v": "varron_4", "ref": 144, "f": [78, 83, 84, 87, 93, 105, 108, 110, 112, 116, 121, 126, 132, 136, 138, 141], "fps": 14, "phases": [6, 9]},
    "hurt": {"v": "varron_5", "f": [6, 8, 11], "fps": 14},
    "airborne": {"v": "varron_5", "follow": True, "lift": 160, "f": R(22, 44, 3), "fps": 12},
    "knockdown": {"v": "varron_5", "follow": True, "f": [45, 46, 48, 49, 51, 53, 55, 60], "fps": 14},
    "getup": {"v": "varron_5", "follow": True, "f": [74, 76, 78, 82, 87, 89, 92, 96, 99, 101, 102, 104, 108, 114], "fps": 14}}},
}


def feet(r):
    """centre et bas des pieds : les deux blocs opaques du bas de l'image"""
    m = r[..., 3] > 128
    y = np.where(m.sum(1) > 6)[0].max()
    x = np.where(m[y - 22:y + 1].any(0))[0]
    return (x.min() + x.max()) / 2.0, y + 1



def key(a, fine=False):
    """fond vert -> transparence, sans liseré vert"""
    a = a.astype(np.float32)
    g = a[..., 1] - np.maximum(a[..., 0], a[..., 2])
    al = np.clip((70 - g) / 45, 0, 1)
    m = Image.fromarray((al * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    al = np.minimum(al, np.maximum(np.asarray(m) / 255.0, 0))
    if fine:
        al = np.clip((70 - g) / 45, 0, 1)          # filet : les mailles fines ne passent pas au filtre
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


DIR = "anims_jardins"


def frames(video, idx, tmp, fine=False):
    d = os.path.join(tmp, video)
    if not os.path.isdir(d):
        os.makedirs(d)
        subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(ROOT, "docs", "higgsfield", DIR, video + ".mp4"), "-start_number", "0", os.path.join(d, "f%03d.png")], check=True)
    return [key(np.asarray(Image.open(os.path.join(d, "f%03d.png" % i)).convert("RGB")), fine) for i in idx]


def build(k, cfg, tmp):
    global DIR
    DIR = cfg.get("dir", "anims_jardins")
    os.makedirs(os.path.join(OUT, k), exist_ok=True)
    man = {"anims": {}}
    # écart entre le centre du corps et celui des pieds, en garde : les images recentrées finissent pile sur l'attente
    i0 = frames(cfg["anims"]["idle"]["v"], [cfg["anims"]["idle"].get("ref", 0)], tmp)[0]
    off = body_x(i0[..., 3]) - feet(i0)[0]
    for name, s in cfg["anims"].items():
        fr = frames(s["v"], s["f"], tmp, k == "net")
        fx, ground = feet(frames(s["v"], [s.get("ref", 0)], tmp)[0])
        for ex0, ey0, ex1, ey1 in s.get("erase", []):
            for r in fr:
                r[ey0:ey1, ex0:ex1, 3] = 0
        crops = []
        for r in fr:
            al = r[..., 3]
            ax = body_x(al) - off if s.get("follow") else s.get("x", fx)
            ay = s.get("ground", ground)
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


def build_net(tmp):
    """filet ouvert en plein vol : sert de projectile"""
    r = frames("retiaire_3", [50], tmp, True)[0]
    r[300:, :670, 3] = 0
    r[:, :560, 3] = 0
    ys, xs = np.where(r[..., 3] > 40)
    im = Image.fromarray(np.clip(r[ys.min():ys.max() + 1, xs.min():xs.max() + 1], 0, 255).astype(np.uint8), "RGBA")
    im.resize((im.width // 2, im.height // 2), Image.LANCZOS).save(os.path.join(ROOT, "assets", "props", "net.png"))


with tempfile.TemporaryDirectory() as tmp:
    for k in (sys.argv[1:] or CFG):
        build(k, CFG[k], tmp)
        if k == "net":
            build_net(tmp)
