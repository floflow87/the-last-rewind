# Construit les planches d'animation d'un ennemi à partir des images extraites des vidéos.
import sys, json, os
import numpy as np
from PIL import Image, ImageFilter
S = os.environ.get('FRAMES', r'C:/Users/floma/AppData/Local/Temp/claude/s/048462099321/scratchpad/frames')
OUT = r'C:/Users/floma/Projets/AshesCity/assets/characters/enemies'

def load(v, i):
    return np.asarray(Image.open(f'{S}/{v}/f{i:03d}.png').convert('RGB')).astype(np.float32)

def bgcol(a):
    b = np.concatenate([a[:12].reshape(-1,3), a[-12:].reshape(-1,3), a[:, :12].reshape(-1,3), a[:, -12:].reshape(-1,3)])
    return np.median(b, 0)

def alpha_of(a, bg):
    d = np.sqrt(((a - bg) ** 2).sum(2))
    al = np.clip((d - 26) / 30, 0, 1)
    # nettoie les poussières isolées
    m = Image.fromarray((al * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))
    al2 = np.asarray(m).astype(np.float32) / 255
    al = np.minimum(al, np.maximum(al2, (al > 0.95) * 1.0))
    if os.environ.get('MATTE') == 'flood':
        # fond sombre proche des vêtements : seul le fond relié au bord de l'image devient transparent,
        # l'intérieur de la silhouette reste opaque (sauf les vrais trous, de la couleur exacte du fond)
        from PIL import ImageDraw
        bgm = Image.fromarray(((d < 22) * 255).astype(np.uint8))
        h, w = d.shape
        arr = np.asarray(bgm)
        for x in range(0, w, 8):
            for y in (0, h - 1):
                if bgm.getpixel((x, y)) == 255:
                    ImageDraw.floodfill(bgm, (x, y), 128)
        for y in range(0, h, 8):
            for x in (0, w - 1):
                if bgm.getpixel((x, y)) == 255:
                    ImageDraw.floodfill(bgm, (x, y), 128)
        out = Image.fromarray(((np.asarray(bgm) == 128) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))
        out = np.asarray(out) > 0
        al_in = np.clip((d - 8) / 10, 0, 1)
        al = np.where(out, al, np.maximum(al, al_in))
    return al

def despill(a, al, bg):
    # retire la teinte violette des bords semi-transparents
    w = al[..., None]
    fg = (a - bg * (1 - w)) / np.maximum(w, 0.05)
    return np.clip(np.where(w > 0.98, a, fg), 0, 255)

def build(key, cfg):
    man = {'anims': {}}
    os.makedirs(f'{OUT}/{key}', exist_ok=True)
    for name, spec in cfg['anims'].items():
        v, idx = spec['src'], spec['frames']
        vc = cfg['videos'][v]
        anchor, scale = vc['anchor'], vc['scale']
        d = vc.get('dir', v)              # plusieurs réglages peuvent lire la même vidéo
        rgba = []
        ref_rx = None
        if vc.get('track') == 'right':
            # la moto avance dans la vidéo : chaque image est recalée sur son bord avant (image de référence : ref)
            a = load(d, vc['ref']); ref_rx = np.where(alpha_of(a, bgcol(a)) > 0.5)[1].max()
        for i in idx:
            a = load(d, i); bg = bgcol(a)
            al = alpha_of(a, bg)
            al[int(anchor[1]) + 14:] = 0   # rien sous le sol (ombre)
            rgb = despill(a, al, bg)
            r = np.dstack([rgb, al * 255])
            if ref_rx is not None:
                dx = int(np.where(al > 0.5)[1].max() - ref_rx)
                sh = np.zeros_like(r)
                if dx > 0:
                    sh[:, :r.shape[1] - dx] = r[:, dx:]
                elif dx < 0:
                    sh[:, -dx:] = r[:, :r.shape[1] + dx]
                else:
                    sh = r
                r = sh
            rgba.append(r)
        ys, xs = [], []
        for r in rgba:
            yy, xx = np.where(r[..., 3] > 40)
            ys += [yy.min(), yy.max()]; xs += [xx.min(), xx.max()]
        x0, x1, y0, y1 = max(0, min(xs) - 4), min(1280, max(xs) + 4), max(0, min(ys) - 4), min(720, max(ys) + 2, int(anchor[1]) + 6)
        w = int(round((x1 - x0) * scale)); h = int(round((y1 - y0) * scale))
        strip = Image.new('RGBA', (w * len(rgba), h))
        for k, r in enumerate(rgba):
            im = Image.fromarray(r[y0:y1, x0:x1].astype(np.uint8), 'RGBA')
            # pré-multiplie pour un redimensionnement propre
            p = np.asarray(im).astype(np.float32); p[..., :3] *= p[..., 3:] / 255
            im = Image.fromarray(p.astype(np.uint8), 'RGBA').resize((w, h), Image.LANCZOS)
            q = np.asarray(im).astype(np.float32)
            q[..., :3] = np.where(q[..., 3:] > 0, q[..., :3] * 255 / np.maximum(q[..., 3:], 1), 0)
            strip.paste(Image.fromarray(np.clip(q, 0, 255).astype(np.uint8), 'RGBA'), (k * w, 0))
        fn = f'{key}_{name}.png'
        strip.save(f'{OUT}/{key}/{fn}')
        a = {'file': fn, 'frames': len(rgba), 'w': w, 'h': h,
             'origin': [int(round((anchor[0] - x0) * scale)), int(round((anchor[1] - y0) * scale))],
             'fps': spec['fps'], 'loop': spec.get('loop', False)}
        if 'phases' in spec: a['phases'] = spec['phases']
        man['anims'][name] = a
        print(key, name, a)
    json.dump(man, open(f'{OUT}/{key}/{key}.json', 'w'), indent=1)

def measure(v, i):
    a = load(v, i); al = alpha_of(a, bgcol(a))
    yy, xx = np.where(al > 0.5)
    foot = xx[yy > yy.max() - 25]
    return xx.min(), xx.max(), yy.min(), yy.max(), int(np.median(foot))

if __name__ == '__main__':
    if sys.argv[1] == 'measure':
        for v, i in [('48', 0), ('48', 20), ('48', 56), ('50', 0), ('50', 20), ('51', 57)]:
            print(v, i, measure(v, i))
    else:
        cfgs = json.load(open(sys.argv[2]))
        for k, c in cfgs.items(): build(k, c)
