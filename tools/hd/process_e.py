"""Détoure et réduit toutes les images extraites. Sortie : un PNG RGBA par image + meta.json par vidéo."""
import sys, os, json
import numpy as np
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]
REF_H = float(sys.argv[4]) if len(sys.argv) > 4 else 319.0
TARGET_H = float(sys.argv[3]) if len(sys.argv) > 3 else 76          # hauteur debout de Nyssa dans le jeu (px)
FLOOD_T = 18           # seuil de distance au fond pour le remplissage depuis les bords
FLAT_T = 11            # en dessous : pixel de fond, même enfermé

def bg_color(a):
    b = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3), a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
    return np.median(b, 0)

def mask(a):
    d = np.sqrt(((a.astype(np.int32) - bg_color(a)) ** 2).sum(2))
    near = d < FLOOD_T
    reach = np.zeros_like(near)
    reach[0, :] = near[0, :]; reach[-1, :] = near[-1, :]; reach[:, 0] = near[:, 0]; reach[:, -1] = near[:, -1]
    while True:
        grow = reach.copy()
        grow[1:] |= reach[:-1]; grow[:-1] |= reach[1:]; grow[:, 1:] |= reach[:, :-1]; grow[:, :-1] |= reach[:, 1:]
        grow &= near
        if (grow == reach).all():
            break
        reach = grow
    bg = reach | (d < FLAT_T)
    fg = ~bg
    # petits îlots isolés (bruit JPEG) : on retire les pixels sans voisin
    n = np.zeros(fg.shape, np.int8)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx or dy:
                n += np.roll(np.roll(fg, dy, 0), dx, 1)
    fg &= n >= 2
    return fg

def soft_alpha(a, fg):
    """SOFT=1 : opacité progressive (halos électriques, dôme d'énergie) au lieu du tout ou rien.
    L'intérieur du personnage reste opaque ; les lueurs reliées au fond gardent une opacité selon leur écart au fond,
    puis la couleur est « dé-mélangée » du violet. EDGE=n : ce qui touche le bord de la vidéo s'estompe sur n px."""
    bg = bg_color(a)
    af = a.astype(np.float32)
    d = np.sqrt(((af - bg) ** 2).sum(2))
    al = np.clip((d - FLAT_T) / 70.0, 0, 1)
    # intérieur de la silhouette : opaque ; seule une bande au bord du fond garde l'opacité progressive (halos)
    band = ~fg
    for _ in range(int(os.environ.get("BAND", "7"))):
        g_ = band.copy()
        g_[1:] |= band[:-1]; g_[:-1] |= band[1:]; g_[:, 1:] |= band[:, :-1]; g_[:, :-1] |= band[:, 1:]
        band = g_
    al = np.where(fg & ~band, 1.0, np.where(fg, np.maximum(al, 0.35), al))
    if os.environ.get("GLOW"):
        # GLOW=1 : lueurs bleues (électricité, dôme, flammes) = lumière ajoutée au fond violet.
        # Opacité = projection de l'écart au fond sur une couleur de lueur bleu pâle, même à l'intérieur
        # de la silhouette : plus de halo violet sombre opaque autour de la matraque ou des flammes.
        diff = af - bg
        added = diff.min(2) > -16                       # plus clair que le fond sur chaque canal : de la lumière ajoutée
        luma = af @ np.array([0.3, 0.59, 0.11])
        glowish = added & (((diff[..., 2] > diff[..., 0] + 20) & (diff[..., 2] > 18))   # lueur bleue
                           | ((luma < 90) & (af[..., 2] > af[..., 1] + 22)               # frange violette sombre
                              & (diff[..., 2] >= diff[..., 0] - 5)))                      # (pas les bruns de l'armure)
        v = np.array([190.0, 220.0, 255.0]) - bg
        t = np.clip((diff * v).sum(2) / (v * v).sum() * 1.15, 0, 1)
        al = np.where(glowish, t, al)
        # le corps reste plein : tout ce qui est enfermé dans la silhouette du personnage (hors lueurs)
        # est opaque, même une plaque d'armure éclairée en bleu par la matraque ou le dôme
        # (sans les franges violettes proches du fond, qui fermeraient une boucle autour des halos)
        core = fg & ~glowish & (d > 40) & ~(added & (luma < 110) & (af[..., 2] > af[..., 1] + 10))
        for _ in range(3):
            g_ = core.copy(); g_[1:] |= core[:-1]; g_[:-1] |= core[1:]; g_[:, 1:] |= core[:, :-1]; g_[:, :-1] |= core[:, 1:]; core = g_
        for _ in range(3):
            g_ = core.copy(); g_[1:] &= core[:-1]; g_[:-1] &= core[1:]; g_[:, 1:] &= core[:, :-1]; g_[:, :-1] &= core[:, 1:]; core = g_
        # remplissage des trous de la silhouette (remplissage depuis un cadre libre ajouté autour de l'image)
        from PIL import ImageDraw
        # (à résolution divisée par 4 : un bloc est « mur » s'il contient du corps, l'extérieur reste prudent)
        h_, w_ = core.shape
        q4 = 4
        hh, ww = -(-h_ // q4), -(-w_ // q4)
        cp = np.zeros((hh * q4, ww * q4), bool)
        cp[:h_, :w_] = core
        small = cp.reshape(hh, q4, ww, q4).any(axis=(1, 3))
        pad = np.zeros((hh + 2, ww + 2), np.uint8)
        pad[1:-1, 1:-1] = small * 255
        mimg = Image.fromarray(pad).copy()
        ImageDraw.floodfill(mimg, (0, 0), 128)
        outs = np.asarray(mimg)[1:-1, 1:-1] == 128
        out = np.repeat(np.repeat(outs, q4, 0), q4, 1)[:h_, :w_] | (~core & ~fg)
        inside = ~out & fg
        al = np.where(inside & ~band, 1.0, np.where(inside, np.maximum(al, 0.6), al))
    edge = int(os.environ.get("EDGE", "0"))
    if edge:
        h, w = al.shape
        rx = np.clip(np.minimum(np.arange(w), w - 1 - np.arange(w)) / edge, 0, 1)
        ry = np.clip(np.minimum(np.arange(h), h - 1 - np.arange(h)) / edge, 0, 1)
        al = al * (rx[None, :] * ry[:, None]) ** 1.2
    w_ = al[..., None]
    rgb = np.where(w_ > 0.02, (af - bg * (1 - w_)) / np.maximum(w_, 0.02), 0)
    return np.clip(rgb, 0, 255), al


def downscale_soft(rgb, al, scale):
    h, w = al.shape
    nw, nh = round(w * scale), round(h * scale)
    chans = [Image.fromarray((rgb[..., i] * al).astype(np.float32)) for i in range(3)] + [Image.fromarray(al.astype(np.float32))]
    p = np.stack([np.asarray(c.resize((nw, nh), Image.BOX)) for c in chans], 2)
    alpha = p[..., 3]
    out = np.where(alpha[..., None] > 1e-3, p[..., :3] / np.maximum(alpha[..., None], 1e-3), 0)
    alpha = np.where(alpha < 0.04, 0, alpha)
    return Image.fromarray(np.dstack([np.clip(out, 0, 255), alpha * 255]).astype(np.uint8), "RGBA")


def body_mask(a, fg):
    """Pixels du corps seulement (sans traînées blanches ni aura cyan) pour calculer les ancrages."""
    r, g, b = [a[..., i].astype(np.int32) for i in range(3)]
    white = (r > 190) & (g > 190) & (b > 190)
    glow = (g > 170) & (b > 150) & (r < 140)
    return fg & ~white & ~glow

def downscale(a, fg, scale):
    h, w = fg.shape
    nw, nh = round(w * scale), round(h * scale)
    al = fg.astype(np.float32)
    chans = [Image.fromarray(a[..., i].astype(np.float32) * al) for i in range(3)] + [Image.fromarray(al)]
    p = np.stack([np.asarray(c.resize((nw, nh), Image.BOX)) for c in chans], 2)
    alpha = p[..., 3]
    rgb = np.where(alpha[..., None] > 1e-3, p[..., :3] / np.maximum(alpha[..., None], 1e-3), 0)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255).astype(np.uint8), ((alpha > 0.5) * 255).astype(np.uint8)]), "RGBA")

for vid in sorted(os.listdir(SRC)):
    vdir = os.path.join(SRC, vid)
    files = sorted(f for f in os.listdir(vdir) if f.endswith((".jpg", ".png")))
    arrs = [np.asarray(Image.open(os.path.join(vdir, f)).convert("RGB")) for f in files]
    fgs = [mask(a) for a in arrs]
    # échelle d'après la 1re image (Nyssa debout dans presque toutes les vidéos)
    bm0 = body_mask(arrs[0], fgs[0])
    ys, xs = np.where(bm0)
    h0 = ys.max() - ys.min()
    # même cadrage caméra dans la plupart des vidéos : on garde l'échelle de l'attente (h0=319)
    # pour ne pas faire grossir/rétrécir Nyssa selon sa pose ; seules les vidéos dézoomées (sauts) ont leur échelle
    # FIXED=1 : même cadrage pour toutes les vidéos (le héros peut être accroupi sur la 1re image)
    scale = TARGET_H / (REF_H if (h0 > REF_H * 0.8 or os.environ.get("FIXED")) else h0)
    od = os.path.join(OUT, vid)
    os.makedirs(od, exist_ok=True)
    frames = []
    body_ref = None
    for i, (a, fg) in enumerate(zip(arrs, fgs)):
        if os.environ.get("SOFT"):
            rgb_, al_ = soft_alpha(a, fg)
            # BODYREF=<vidéo>:<image> : le personnage ne bouge plus (dôme du super) ; sa silhouette prise juste
            # avant l'effet reste opaque sur les images suivantes, même vue à travers la lueur
            br = os.environ.get("BODYREF", "")
            if br.startswith(vid + ":") and i >= int(br.split(":")[1]):
                if body_ref is None:
                    body_ref = fgs[int(br.split(":")[1])].copy()
                    for _ in range(2):
                        g_ = body_ref.copy(); g_[1:] &= body_ref[:-1]; g_[:-1] &= body_ref[1:]; g_[:, 1:] &= body_ref[:, :-1]; g_[:, :-1] &= body_ref[:, 1:]; body_ref = g_
                al_ = np.where(body_ref, 1.0, al_)
                rgb_ = np.where(body_ref[..., None], a.astype(np.float32), rgb_)   # couleur vraie (vue à travers le dôme)
            img = downscale_soft(rgb_, al_, scale)
        else:
            img = downscale(a, fg, scale)
        img.save(os.path.join(od, f"{i:03d}.png"))
        bm = body_mask(a, fg)
        ys, xs = np.where(bm)
        if len(ys) == 0:
            frames.append(None); continue
        bottom = ys.max()
        feet = xs[ys > bottom - (ys.max() - ys.min()) * 0.25]
        frames.append({"cx": float(np.median(xs)) * scale, "feet_x": float(np.median(feet)) * scale,
                       "bottom": float(bottom) * scale, "top": float(ys.min()) * scale,
                       "left": float(xs.min()) * scale, "right": float(xs.max()) * scale})
    meta = {"scale": scale, "size": list(img.size), "frames": frames}
    json.dump(meta, open(os.path.join(od, "meta.json"), "w"), indent=1)
    print(vid, f"h0={h0} scale={scale:.3f} size={img.size}")
