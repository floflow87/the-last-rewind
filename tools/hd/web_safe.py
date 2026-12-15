"""Rend les planches sûres pour le web (WebGL) :
  - aucune planche plus large / haute que 8192 px (limite de beaucoup de navigateurs) : les bandes trop longues
    sont repliées sur plusieurs lignes ("cols" dans le JSON, lu par Fighter.src_rect) ;
  - largeur et hauteur multiples de 4 (la compression VRAM / Basis travaille par blocs de 4x4 : sinon la texture
    peut sortir NOIRE dans le navigateur) : on ajoute du transparent à droite / en bas, les images ne bougent pas.

python web_safe.py <perso.json> [...]       (réécrit les PNG concernés et le JSON)
python web_safe.py --pad <image.png> [...]  (arrondit seulement les dimensions à un multiple de 4)
"""
import json, math, os, sys
from PIL import Image

LIMIT = 8192


def pad4(path):
    im = Image.open(path)
    w, h = im.size
    W, H = (w + 3) // 4 * 4, (h + 3) // 4 * 4
    if (W, H) == (w, h):
        return False
    out = Image.new(im.mode if im.mode in ("RGBA", "RGB") else "RGBA", (W, H))
    out.paste(im, (0, 0))
    out.save(path, optimize=True)
    print(f"  {os.path.basename(path)} {w}x{h} -> {W}x{H}")
    return True


args = sys.argv[1:]
if args and args[0] == "--pad":
    for p in args[1:]:
        pad4(p)
    sys.exit()

for jp in args:
    d = os.path.dirname(jp)
    man = json.load(open(jp))
    if any('t' in _a for _a in man['anims'].values()):
        raise SystemExit('Planches repackées par tools/trim_sheets.py : web_safe ne s\'applique qu\'avant le repack.')
    changed = False
    for n, a in man.get("anims", {}).items():
        p = os.path.join(d, a["file"])
        if not os.path.exists(p):
            continue
        R = a.get("res", 1)
        fw, fh = int(round(a["w"] * R)), int(round(a["h"] * R))
        im = Image.open(p)
        cols = a.get("cols", a["frames"])
        if fw * min(cols, a["frames"]) > LIMIT:
            cols = LIMIT // fw
            rows = math.ceil(a["frames"] / cols)
            src_cols = a.get("cols", a["frames"])
            out = Image.new("RGBA", (fw * cols, fh * rows))
            for i in range(a["frames"]):
                cell = im.crop(((i % src_cols) * fw, (i // src_cols) * fh, (i % src_cols + 1) * fw, (i // src_cols + 1) * fh))
                out.paste(cell, ((i % cols) * fw, (i // cols) * fh))
            out.save(p, optimize=True)
            a["cols"] = cols
            changed = True
            print(f"  {n}: {im.size[0]}x{im.size[1]} -> {out.size[0]}x{out.size[1]} ({cols} par ligne)")
        pad4(p)
    if changed:
        json.dump(man, open(jp, "w"), indent=1)
