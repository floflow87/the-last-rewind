# Construit les planches d'animation d'un ennemi à partir des images extraites des vidéos.
import sys, json, os
import numpy as np
from PIL import Image, ImageFilter
S = os.environ.get('FRAMES', r'C:/Users/floma/AppData/Local/Temp/claude/s/048462099321/scratchpad/frames')
OUT = sys.argv[3] if len(sys.argv) > 3 else r'C:/Users/floma/Projets/AshesCity/assets/characters/enemies'
R = 3   # planches 3x plus détaillées que la taille logique (voir Fighter.src_rect)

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
    return al

def despill(a, al, bg):
    # retire la teinte violette des bords semi-transparents
    w = al[..., None]
    fg = (a - bg * (1 - w)) / np.maximum(w, 0.05)
    return np.clip(np.where(w > 0.98, a, fg), 0, 255)

def body_cx(al, y_hi):
    """Centre horizontal de la masse du corps (pondéré par l'alpha), au-dessus du sol."""
    col = al[:y_hi].sum(0)
    return float((col * np.arange(col.size)).sum() / max(col.sum(), 1))

def build(key, cfg):
    R = cfg.get('res', 3)
    man = {'anims': {}}
    os.makedirs(f'{OUT}/{key}', exist_ok=True)
    for name, spec in cfg['anims'].items():
        v, idx = spec['src'], spec['frames']
        anchor, scale = cfg['videos'][v]['anchor'], cfg['videos'][v]['scale']
        anchor, scale = cfg['videos'][v]['anchor'], cfg['videos'][v]['scale']
        rgba = []
        for i in idx:
            a = load(v, i); bg = bgcol(a)
            al = alpha_of(a, bg)
            al[int(anchor[1]) + 14:] = 0   # rien sous le sol (ombre)
            if 'clip_right' in spec:       # câble ou effet qui sort du cadre : dessiné par le jeu
                al[:, int(spec['clip_right']):] = 0
            rgb = despill(a, al, bg)
            px = np.dstack([rgb, al * 255])
            if spec.get('recenter'):       # cycle de marche / course qui dérive dans la vidéo : on le recale
                dx = int(round(anchor[0] - body_cx(al, int(anchor[1])) + spec.get('cx_off', 0)))
                px = np.roll(px, dx, 1)
                if dx > 0: px[:, :dx] = 0
                elif dx < 0: px[:, dx:] = 0
            rgba.append(px)
        ys, xs = [], []
        for r in rgba:
            yy, xx = np.where(r[..., 3] > 40)
            ys += [yy.min(), yy.max()]; xs += [xx.min(), xx.max()]
        x0, x1, y0, y1 = max(0, min(xs) - 4), min(1280, max(xs) + 4), max(0, min(ys) - 4), min(720, max(ys) + 2, int(anchor[1]) + 6)
        w = int(round((x1 - x0) * scale)); h = int(round((y1 - y0) * scale))
        cols = max(1, min(len(rgba), 8192 // (w * R)))
        rows = (len(rgba) + cols - 1) // cols
        strip = Image.new('RGBA', (w * R * cols, h * R * rows))
        for k, r in enumerate(rgba):
            im = Image.fromarray(r[y0:y1, x0:x1].astype(np.uint8), 'RGBA')
            # pré-multiplie pour un redimensionnement propre
            p = np.asarray(im).astype(np.float32); p[..., :3] *= p[..., 3:] / 255
            im = Image.fromarray(p.astype(np.uint8), 'RGBA').resize((w * R, h * R), Image.LANCZOS)
            q = np.asarray(im).astype(np.float32)
            q[..., :3] = np.where(q[..., 3:] > 0, q[..., :3] * 255 / np.maximum(q[..., 3:], 1), 0)
            strip.paste(Image.fromarray(np.clip(q, 0, 255).astype(np.uint8), 'RGBA'), ((k % cols) * w * R, (k // cols) * h * R))
        fn = f'{key}_{name}.png'
        strip.save(f'{OUT}/{key}/{fn}')
        a = {'file': fn, 'frames': len(rgba), 'w': w, 'h': h,
             'origin': [int(round((anchor[0] - x0) * scale)), int(round((anchor[1] - y0) * scale))],
             'fps': spec['fps'], 'loop': spec.get('loop', False), 'res': R}
        if 'phases' in spec: a['phases'] = spec['phases']
        if rows > 1: a['cols'] = cols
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
