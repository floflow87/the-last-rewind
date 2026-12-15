# Repack sans perte des planches d'un personnage : chaque image est recadrée sur ses pixels visibles
# (+ une marge transparente de PAD px pour le lissage), puis rangée serrée dans la planche.
# Le dessin reste identique au pixel près ; la mémoire vidéo baisse (les grandes marges vides disparaissent).
# Le manifeste garde w, h, origin (taille logique de la case) et gagne "t" : 6 entiers par image,
# [sx, sy, sw, sh, dx, dy] = zone dans la nouvelle planche et décalage dans la case d'origine (px de planche).
# Usage : python tools/trim_sheets.py assets/characters/gravel/gravel.json [autres.json ...]
# Une animation déjà repackée ("t" présent) est laissée telle quelle : on peut relancer sans risque.
import sys, json, math
import numpy as np
from PIL import Image

PAD = 2
MAXW = 8192          # largeur max d'une texture (web)


def cells(a, im):
    r = float(a.get('res', 1))
    cw, ch = float(a['w']) * r, float(a['h']) * r
    cols = int(a.get('cols', 100000))
    for i in range(a['frames']):
        x0, y0 = (i % cols) * cw, (i // cols) * ch
        yield i, int(round(x0)), int(round(y0)), int(round(cw)), int(round(ch))


def pack(sizes, width):
    # rangement en étagères, les plus hautes d'abord
    order = sorted(range(len(sizes)), key=lambda k: -sizes[k][1])
    pos = [None] * len(sizes)
    x = y = sh = 0
    for k in order:
        w, h = sizes[k]
        if x + w > width:
            x, y, sh = 0, y + sh, 0
        pos[k] = (x, y)
        x += w
        sh = max(sh, h)
    return pos, y + sh


def trim(path):
    base = path.rsplit('/', 1)[0] + '/'
    man = json.load(open(path, encoding='utf-8'))
    before = after = 0
    for name, a in man['anims'].items():
        if 't' in a or float(a['w']) * a.get('res', 1) % 1 or float(a['h']) * a.get('res', 1) % 1:
            continue
        im = Image.open(base + a['file']).convert('RGBA')
        arr = np.asarray(im)
        before += im.width * im.height * 4
        crops, info = [], []
        for i, x0, y0, cw, ch in cells(a, im):
            c = arr[y0:y0 + ch, x0:x0 + cw]
            ys, xs = np.where(c[..., 3] > 0)
            if len(ys) == 0:
                bx0 = by0 = 0; bx1 = by1 = 1
            else:
                bx0, bx1 = xs.min(), xs.max() + 1
                by0, by1 = ys.min(), ys.max() + 1
            # marge prise dans la case d'origine (pixels transparents autour), sans en sortir
            px0, py0 = max(0, bx0 - PAD), max(0, by0 - PAD)
            px1, py1 = min(c.shape[1], bx1 + PAD), min(c.shape[0], by1 + PAD)
            crop = np.zeros((py1 - py0 + 2 * PAD, px1 - px0 + 2 * PAD, 4), np.uint8)
            # on recopie la zone (marge incluse) au centre ; le liseré extérieur reste transparent
            crop[PAD:PAD + py1 - py0, PAD:PAD + px1 - px0] = c[py0:py1, px0:px1]
            crops.append(crop)
            info.append((px0 - PAD, py0 - PAD))
        sizes = [(c.shape[1], c.shape[0]) for c in crops]
        area = sum(w * h for w, h in sizes)
        width = min(MAXW, max(max(w for w, _ in sizes), int(math.sqrt(area) * 1.15)))
        pos, height = pack(sizes, width)
        used_w = max(p[0] + s[0] for p, s in zip(pos, sizes))
        out = np.zeros((height, used_w, 4), np.uint8)
        t = []
        for c, (px, py), (dx, dy) in zip(crops, pos, info):
            out[py:py + c.shape[0], px:px + c.shape[1]] = c
            t += [int(px), int(py), int(c.shape[1]), int(c.shape[0]), int(dx), int(dy)]
        after += out.shape[0] * out.shape[1] * 4
        if out.shape[0] * out.shape[1] >= im.width * im.height:
            continue            # aucun gain : on garde la planche telle quelle
        Image.fromarray(out, 'RGBA').save(base + a['file'], optimize=True)
        a['t'] = t
        a.pop('cols', None)
    json.dump(man, open(path, 'w', encoding='utf-8'), indent=1, ensure_ascii=False)
    print('%s : %.0f Mo -> %.0f Mo' % (path, before / 1e6, after / 1e6))


if __name__ == '__main__':
    for p in sys.argv[1:]:
        trim(p.replace('\\', '/'))
