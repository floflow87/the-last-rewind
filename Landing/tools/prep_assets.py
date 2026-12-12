"""Prépare les images du site depuis le projet du jeu (AshesCity) et les captures de bancs.

usage : python tools/prep_assets.py <dossier_captures>
Écrit dans assets/ : décors et illustrations en WebP, planches animées des héros (WebP + JSON).
"""
import sys, os, json
from PIL import Image

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))   # le jeu est le dossier parent de Landing
SHOTS = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets")
os.makedirs(os.path.join(OUT, "img"), exist_ok=True)
os.makedirs(os.path.join(OUT, "heroes"), exist_ok=True)


def webp(src, dst, w=None, q=84, crop=None):
    im = Image.open(src)
    im = im.convert("RGBA") if im.mode in ("RGBA", "LA", "P") else im.convert("RGB")
    if crop:
        im = im.crop(crop)
    if w and im.width != w:
        im = im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)
    im.save(os.path.join(OUT, "img", dst), "WEBP", quality=q, method=6)
    print(dst, im.size)


ui = os.path.join(GAME, "assets", "ui")
webp(os.path.join(ui, "title_bg.png"), "keyart.webp", q=88)
webp(os.path.join(ui, "paladium.png"), "paladium.webp")
webp(os.path.join(ui, "world_ferrailles.png"), "ferrailles.webp")
webp(os.path.join(ui, "nyssa_art.png"), "nyssa_art.webp", w=640)
webp(os.path.join(ui, "gravel_art.png"), "gravel_art.webp", w=640)
webp(os.path.join(ui, "volta_logo.png"), "volta.webp", q=95)
for h in ("nyssa", "gravel", "wu"):
    webp(os.path.join(ui, f"{h}_portrait.png"), f"{h}_portrait.webp", q=92)
# Égarés à venir : découpés dans l'illustration du titre (1344x752)
webp(os.path.join(ui, "title_bg.png"), "lost_cyborg.webp", crop=(500, 70, 780, 350))
webp(os.path.join(ui, "title_bg.png"), "lost_barbare.webp", crop=(830, 60, 1110, 340))
webp(os.path.join(ui, "title_bg.png"), "lost_agent.webp", crop=(770, 300, 1050, 580))

# captures de jeu (1280x720)
for src, dst in [("demo/f00300.png", "shot_brawl.webp"), ("demo/f00990.png", "shot_combo.webp"),
                 ("boss/f00570.png", "shot_boss.webp"), ("su/p00112.png", "shot_dragon.webp"),
                 ("su/p00236.png", "shot_phoenix.webp"), ("wc/p00140.png", "shot_juggle.webp")]:
    webp(os.path.join(SHOTS, src), dst, q=82)


def hero_sheet(hid, json_name, scale, step=1, cols=12):
    """Planche animée allégée pour le web : une image sur `step`, réduite de `scale`."""
    d = os.path.join(GAME, "assets", "characters", hid)
    m = json.load(open(os.path.join(d, json_name)))
    src = Image.open(os.path.join(d, m["file"])).convert("RGBA")
    w, h, c = m["w"], m["h"], m["cols"]
    idx = list(range(0, m["frames"], step))
    fw, fh = round(w * scale), round(h * scale)
    rows = (len(idx) + cols - 1) // cols
    sheet = Image.new("RGBA", (fw * cols, fh * rows))
    for k, i in enumerate(idx):
        fr = src.crop(((i % c) * w, (i // c) * h, (i % c) * w + w, (i // c) * h + h)).resize((fw, fh), Image.LANCZOS)
        sheet.paste(fr, ((k % cols) * fw, (k // cols) * fh))
    sheet.save(os.path.join(OUT, "heroes", f"{hid}.webp"), "WEBP", quality=80, method=6)
    meta = {"file": f"{hid}.webp", "frames": len(idx), "w": fw, "h": fh, "cols": cols,
            "fps": m["fps"] / step, "feet_x": m.get("feet_x", 0.5), "feet_y": m.get("feet_y", 1.0)}
    json.dump(meta, open(os.path.join(OUT, "heroes", f"{hid}.json"), "w"))
    print(hid, meta, sheet.size, os.path.getsize(os.path.join(OUT, "heroes", f"{hid}.webp")) // 1024, "Ko")


hero_sheet("nyssa", "select_panel.json", 0.62)
hero_sheet("gravel", "victory_panel.json", 0.62)
hero_sheet("wu", "select_panel.json", 0.74, step=2)
