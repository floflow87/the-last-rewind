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

def alpha_flood(a, bg, thr=20):
    """Fond = tout ce qui touche le bord de l'image en passant par des pixels proches du fond (< thr).
    Les contours sombres du personnage (enfermés dans sa silhouette) restent opaques, et les blocs
    de compression de la vidéo (rectangles à peine plus clairs que le fond) disparaissent."""
    from PIL import ImageDraw
    d = np.sqrt(((a - bg) ** 2).sum(2))
    near = Image.fromarray(((d < thr) * 255).astype(np.uint8)).copy()
    h, w = d.shape
    for x in range(0, w, 8):
        for y in (0, h - 1):
            if near.getpixel((x, y)) == 255:
                ImageDraw.floodfill(near, (x, y), 128)
    for y in range(0, h, 8):
        for x in (0, w - 1):
            if near.getpixel((x, y)) == 255:
                ImageDraw.floodfill(near, (x, y), 128)
    outside = np.asarray(near) == 128
    # seuil fin (contours sombres opaques) près du corps ; tout fond relié au bord et à plus de 2 px du corps : effacé
    al = np.clip((d - 7) / 16, 0, 1)
    body = Image.fromarray(((~outside) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))
    near_body = np.asarray(body) > 0
    return np.where(outside & ~near_body, 0.0, al)


def alpha_of(a, bg, matte=(26, 30)):
    if matte == 'flood':
        return alpha_flood(a, bg)
    # matte = (seuil, rampe) : écart de couleur au fond à partir duquel un pixel devient visible, puis opaque.
    # Fond très propre (vidéos récentes) : seuil bas, sinon les contours noirs deviennent translucides.
    d = np.sqrt(((a - bg) ** 2).sum(2))
    al = np.clip((d - matte[0]) / matte[1], 0, 1)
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
            al = alpha_of(a, bg, cfg.get('matte', (26, 30)))
            al[int(anchor[1]) + 14:] = 0   # rien sous le sol (ombre)
            if 'erase_steam' in spec:      # vapeur grise qui sort par le haut de la vidéo (coupée net) : effacée, le jeu dessine la sienne
                Y, fade = spec['erase_steam']
                sat = a.max(2) - a.min(2)
                steam = (sat < 45) & (a.mean(2) > 55)
                # la tête (casque gris) n'est pas de la vapeur : on n'efface qu'à gauche des cheveux (bruns, saturés)
                hair = (sat > 60) & (al > 0.5)
                hair[int(Y) + 20:] = False
                hair[:, :200] = False
                hx = np.where(hair.any(0))[0]
                head_l = (hx.min() - 10) if hx.size else al.shape[1]
                steam[:, head_l:] = False
                yy = np.arange(al.shape[0])[:, None]
                al = np.where(steam, al * np.clip((yy - Y) / fade, 0, 1), al)
                al[:int(Y), :head_l] = 0.0      # au-dessus des épaules, à gauche de la tête : que de la vapeur (et ses contours)
                # tout nuage de vapeur qui touche le haut de la vidéo (donc coupé net) : effacé en entier, contour compris
                from PIL import ImageDraw
                cand = ((sat < 50) & (a.mean(2) > 45)) | ((al > 0) & (a.mean(2) < 70) & (sat < 60))
                cand[int(Y) + fade:] = False
                hy = np.where(hair.any(1))[0]
                head_t = max(0, hy.min() - 6) if hy.size else 0
                cand[head_t:, head_l:] = False   # jamais le casque (gris lui aussi) ; au-dessus de la tête, la vapeur part
                mk = Image.fromarray((cand * 255).astype(np.uint8)).copy()   # copie modifiable (sinon le remplissage est ignoré)
                for y in range(0, 16, 3):
                    for x in range(0, mk.width, 3):
                        if mk.getpixel((x, y)) == 255:
                            ImageDraw.floodfill(mk, (x, y), 128)
                gone = np.asarray(mk.filter(ImageFilter.MinFilter(1))) == 128
                gone = np.asarray(Image.fromarray((gone * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7))) > 0
                gone[int(Y) + fade:] = False
                al = np.where(gone, 0.0, al)
                # panache blanc collé au casque, coupé par le haut de la vidéo : il se dissipe en fondu vers le haut
                white = (sat < 50) & (a.mean(2) > 125)
                white[head_t + 60:] = False
                wz = np.asarray(Image.fromarray((white * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
                wz[head_t + 60:] = False
                al = np.where(wz, al * np.clip((yy - head_t - 10) / 50.0, 0, 1), al)
                # blocs de fond (violet) restés opaques autour du panache
                dbg = np.abs(a - bg).max(2)
                junk = (dbg < 45) & (yy < head_t + 60)
                al = np.where(junk, 0.0, al)
                # îlots détachés du corps en haut de l'image (morceaux de nuage) : effacés
                body = Image.fromarray(((al > 0.08) * 255).astype(np.uint8)).copy()
                sy, sx = np.where(hair & (al > 0.5))
                if sy.size:
                    ImageDraw.floodfill(body, (int(sx[len(sx) // 2]), int(sy[len(sy) // 2])), 128)
                    lone = (np.asarray(body) == 255) & (yy < head_t + 60)
                    al = np.where(lone, 0.0, al)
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
            yy, xx = np.where(r[..., 3] > (6 if cfg.get('matte') == 'flood' else 40))   # vapeur légère comprise : pas de coupe nette
            ys += [yy.min(), yy.max()]; xs += [xx.min(), xx.max()]
        mg = 14 if cfg.get('matte') == 'flood' else 4   # marge : le fondu des bords ne mord pas sur le dessin
        x0, x1, y0, y1 = max(0, min(xs) - mg), min(1280, max(xs) + mg), max(0, min(ys) - mg), min(720, max(ys) + 2, int(anchor[1]) + 6)
        w = int(round((x1 - x0) * scale)); h = int(round((y1 - y0) * scale))
        cols = max(1, min(len(rgba), 8192 // (w * R)))
        rows = (len(rgba) + cols - 1) // cols
        # largeur / hauteur multiples de 4 : sinon, compressée, la planche sort en carré noir dans le navigateur
        strip = Image.new('RGBA', ((w * R * cols + 3) // 4 * 4, (h * R * rows + 3) // 4 * 4))
        for k, r in enumerate(rgba):
            r = r[y0:y1, x0:x1].copy()
            if cfg.get('matte') == 'flood':
                # bords du cadre (haut, gauche, droite) : fondu sur 10 px, au cas où un effet en sortirait
                hh, ww = r.shape[:2]
                fy = np.clip(np.arange(hh) / 10.0, 0, 1)[:, None]
                fx = np.clip(np.minimum(np.arange(ww), ww - 1 - np.arange(ww)) / 10.0, 0, 1)[None, :]
                r[..., 3] *= fy * fx
            im = Image.fromarray(r.astype(np.uint8), 'RGBA')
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
