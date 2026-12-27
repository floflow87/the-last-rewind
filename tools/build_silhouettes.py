"""Silhouettes des Égarés verrouillés (choix du héros) : le buste de leur planche d'attente, en ombre
devant une lueur violette. Sortie : assets/ui/<héros>_ombre.png (224 x 224)."""
import json
from PIL import Image, ImageDraw, ImageFilter

N = 224
CROP = {  # centre x et haut du buste, côté du carré, en fraction de la hauteur du personnage
    "flic": 0.50, "meca": 0.46, "barbare": 0.60, "marius": 0.50, "muet": 0.50,
}
for h, side in CROP.items():
    base = f"assets/characters/{h}/"
    d = json.load(open(base + h + ".json"))["anims"]["idle"]
    im = Image.open(base + d["file"]).convert("RGBA")
    r = d.get("res", 1)
    t = d.get("t")
    box = (t[0], t[1], t[0] + t[2], t[1] + t[3]) if t else (0, 0, int(d["w"] * r), int(d["h"] * r))
    a = im.crop(box).getchannel("A").point(lambda v: 255 if v > 110 else 0)
    a = a.crop(a.getbbox())
    if h == "flic":      # petits trous du plastron : refermés
        low = (int(a.width * 0.2), int(a.height * 0.27), int(a.width), int(a.height * 0.7))
        c = a.crop(low)
        a.paste(255, low, c.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.MinFilter(15)))
    s = int(a.height * side)
    # tête : milieu de la matière dans le haut du personnage, sans les armes tendues
    row = a.crop((0, int(a.height * 0.04), a.width, int(a.height * 0.16))).resize((a.width, 1), Image.BOX)
    xs = [(x, row.getpixel((x, 0))) for x in range(a.width)]
    if h == "barbare":
        xs = [p for p in xs if p[0] < a.width * 0.62]
    cx = sum(x * v for x, v in xs) / max(1, sum(v for _, v in xs))
    m = Image.new("L", (s, s), 0)
    m.paste(a, (int(s / 2 - cx), int(s * 0.10)))
    m = m.resize((N, N), Image.LANCZOS)
    out = Image.new("RGB", (N, N), (22, 15, 40))
    glow = Image.new("L", (N, N), 0)
    ImageDraw.Draw(glow).ellipse((22, 6, N - 22, N - 22), fill=190)
    out.paste((92, 70, 150), (0, 0), glow.filter(ImageFilter.GaussianBlur(34)))
    out.paste((8, 5, 16), (0, 0), m)
    out.save(f"assets/ui/{h}_ombre.png")
