# Construit les planches d'animation d'un ennemi à partir des images extraites des vidéos.
import sys, json, os
import numpy as np
from PIL import Image, ImageFilter
S = os.environ.get('FRAMES', r'C:/Users/floma/AppData/Local/Temp/claude/s/048462099321/scratchpad/frames')
OUT = os.environ.get('OUT', r'C:/Users/floma/Projets/AshesCity/assets/characters/enemies')
# finesse des planches : RES fois plus de pixels que la taille en jeu (w, h, origin restent en pixels de jeu)
RES = int(os.environ.get('RES', '3'))
MAXW = 8192                       # largeur max d'une planche (web) : au-delà, les images passent à la ligne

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

PAD = 400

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
            for ex0, ey0, ex1, ey1 in spec.get('erase', []):
                # le bras du héros qui frappe entre dans l'image : on l'efface (rectangle en px de la vidéo, bords adoucis)
                xs_ = np.arange(al.shape[1]); ys_ = np.arange(al.shape[0])
                kx = np.clip(np.minimum(xs_ - ex0, ex1 - xs_) / 16, 0, 1)
                ky = np.clip(np.minimum(ys_ - ey0, ey1 - ys_) / 16, 0, 1)
                al = al * (1 - ky[:, None] * kx[None, :])
            fd = vc.get('fade', 0)
            if fd:
                # ce qui sort du cadre de la vidéo (fumée, étincelles, moto éjectée) s'estompe au lieu d'être tranché net
                hh_, ww_ = al.shape
                rx_ = np.clip(np.minimum(np.arange(ww_), ww_ - 1 - np.arange(ww_)) / fd, 0, 1)
                ry_ = np.clip(np.arange(hh_) / fd, 0, 1)
                al = al * (rx_[None, :] ** 1.5) * (ry_[:, None] ** 1.5)
            rgb = despill(a, al, bg)
            r = np.dstack([rgb, al * 255])
            if ref_rx is not None:
                # recalage dans une toile élargie (PAD de chaque côté) : la fumée derrière la moto n'est pas tranchée
                dx = int(np.where(al > 0.5)[1].max() - ref_rx)
                sh = np.zeros((r.shape[0], r.shape[1] + 2 * PAD, 4), r.dtype)
                sh[:, PAD - dx:PAD - dx + r.shape[1]] = r
                r = sh
            rgba.append(r)
        ys, xs = [], []
        for r in rgba:
            yy, xx = np.where(r[..., 3] > 6)
            ys += [yy.min(), yy.max()]; xs += [xx.min(), xx.max()]
        ax = anchor[0] + (PAD if ref_rx is not None else 0)
        x0, x1, y0, y1 = max(0, min(xs) - 4), min(rgba[0].shape[1], max(xs) + 4), max(0, min(ys) - 4), min(720, max(ys) + 2, int(anchor[1]) + 6)
        w = int(round((x1 - x0) * scale)); h = int(round((y1 - y0) * scale))
        pw, ph = w * RES, h * RES
        cols = max(1, min(len(rgba), MAXW // pw))
        rows = (len(rgba) + cols - 1) // cols
        strip = Image.new('RGBA', (pw * cols, ph * rows))
        for k, r in enumerate(rgba):
            im = Image.fromarray(r[y0:y1, x0:x1].astype(np.uint8), 'RGBA')
            # pré-multiplie pour un redimensionnement propre
            p = np.asarray(im).astype(np.float32); p[..., :3] *= p[..., 3:] / 255
            im = Image.fromarray(p.astype(np.uint8), 'RGBA').resize((pw, ph), Image.LANCZOS)
            q = np.asarray(im).astype(np.float32)
            q[..., :3] = np.where(q[..., 3:] > 0, q[..., :3] * 255 / np.maximum(q[..., 3:], 1), 0)
            strip.paste(Image.fromarray(np.clip(q, 0, 255).astype(np.uint8), 'RGBA'), ((k % cols) * pw, (k // cols) * ph))
        fn = f'{key}_{name}.png'
        strip.save(f'{OUT}/{key}/{fn}')
        a = {'file': fn, 'frames': len(rgba), 'w': w, 'h': h,
             'origin': [int(round((ax - x0) * scale)), int(round((anchor[1] - y0) * scale))],
             'fps': spec['fps'], 'loop': spec.get('loop', False)}
        if RES != 1: a['res'] = RES
        if rows > 1: a['cols'] = cols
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
