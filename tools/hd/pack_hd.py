"""Planches HD : mêmes images et mêmes ancrages que les planches d'origine (pack.py / epack.py),
mais R fois plus détaillées et sans réduction de palette.

Le JSON garde les dimensions LOGIQUES (w, h, origin en pixels de jeu) et ajoute "res": R.
Le jeu lit l'image R fois plus grande (Fighter.src_rect) : coups, hitboxes et déplacements ne changent pas.

usage : python pack_hd.py <dossier des images détourées> <dossier de sortie> <nyssa|grunt|brute> <R> <ancien json>
"""
import sys, os, json
import numpy as np
from PIL import Image

PROC, OUT, KIND, R, OLD = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5]
os.makedirs(OUT, exist_ok=True)

NYSSA_V = {
    "marche": "24_nyssa_marche", "combo": "25_nyssa_combo-sol", "course": "26_nyssa_course",
    "attente": "27_nyssa_attente", "glissade": "28_nyssa_glissade", "lanceur": "29_nyssa_lanceur",
    "super": "30_nyssa_super-sol", "air": "31_nyssa_attaque-aerienne", "touche": "32_nyssa_touche-chute",
    "provoc": "33_nyssa_provocation", "roulade": "34_nyssa_roulade", "superair": "35_nyssa_super-aerien",
}
# nom : (vidéo, première, dernière, mode, images/s, boucle, aller-retour)
SPEC = {
    "nyssa": {
        "idle":         ("attente", 30, 47, "fixed", 12, True, False),
        "walk":         ("marche", 11, 23, "fixed", 12, True, False),
        "run":          ("course", 33, 42, "fixed", 14, True, False),
        "atk1":         ("combo", 11, 17, "fixed", 18, False, False),
        "atk2":         ("combo", 23, 30, "fixed", 18, False, False),
        "atk3":         ("combo", 31, 37, "fixed", 18, False, False),
        "finisher":     ("combo", 40, 50, "fixed", 16, False, False),
        "launcher":     ("lanceur", 13, 22, "track", 16, False, False),
        "jump":         ("lanceur", 30, 35, "track", 10, True, False),
        "land":         ("lanceur", 42, 45, "track", 16, False, False),
        "air_attack":   ("air", 24, 35, "track", 18, False, False),
        "slide":        ("glissade", 27, 34, "track", 14, False, False),
        "dodge":        ("roulade", 6, 14, "track", 18, False, False),
        "hurt":         ("touche", 6, 9, "fixed", 14, False, False),
        "airborne":     ("touche", 15, 23, "track", 12, False, False),   # images 15 à 19 : chapeau coupé par le haut de la vidéo, remplacées à la main par 20 à 23 (voir nyssa_airborne.png)
        "knockdown":    ("touche", 24, 30, "fixed", 12, False, False),
        "getup":        ("touche", 46, 56, "fixed", 14, False, False),
        "super_charge": ("super", 4, 9, "fixed", 12, False, False),
        "super_spin":   ("super", 19, 30, "fixed", 16, True, False),
        "superair_dive":("superair", 15, 22, "track", 14, True, False),
        "superair_hit": ("superair", 30, 37, "track", 14, False, False),
        "taunt":        ("provoc", 8, 27, "fixed", 12, False, False),
        # barre de fer en main (lames rangées à la ceinture) : vidéos 91-92
        "bar_idle":     ("91_nyssa_barre-attente-marche", 0, 20, "fixed", 10, True, True),
        "bar_walk":     ("91_nyssa_barre-attente-marche", 30, 49, "fixed", 18, True, False),
        "bar_swing":    ("92_nyssa_barre-coups", 5, 17, "fixed", 18, False, False),
        "bar_swing2":   ("92_nyssa_barre-coups", 33, 49, "fixed", 18, False, False),
        # appel du renfort (Ultra) : vidéo 107, extraite à 12 i/s (sifflet entre les doigts puis garde)
        "call":         ("107_nyssa_appel", 10, 56, "fixed", 16, False, False),
    },
    # Gravel : (vidéo, première, dernière, mode, i/s, boucle, aller-retour[, pas])
    "gravel": {
        "idle":         ("61_gravel_attente", 0, 28, "fixed", 12, True, True),
        "walk":         ("60_gravel_marche24", 60, 83, "fixed", 20, True, False),
        "run":          ("62_gravel_course24", 60, 79, "fixed", 24, True, False),
        "atk1":         ("63_gravel_combo-sol", 17, 25, "fixed", 18, False, False),
        "atk2":         ("63_gravel_combo-sol", 31, 40, "fixed", 18, False, False),
        "atk3":         ("63_gravel_combo-sol", 44, 53, "fixed", 18, False, False),
        "finisher":     ("63_gravel_combo-sol", 72, 86, "fixed", 16, False, False),
        "launcher":     ("64_gravel_uppercut", 17, 26, "track", 16, False, False),
        "jump":         ("64_gravel_uppercut", 28, 38, "track", 10, True, False, 2),
        "land":         ("64_gravel_uppercut", 42, 46, "track", 16, False, False),
        "air_attack":   ("65_gravel_attaque-aerienne", 27, 44, "track", 18, False, False, 2),
        "slide":        ("66_gravel_placage", 18, 32, "track", 14, False, False, 2),
        "dodge":        ("69_gravel_plongeon", 13, 33, "track", 18, False, False, 2),
        "hurt":         ("67_gravel_touche-chute", 3, 9, "fixed", 14, False, False, 2),
        "airborne":     ("67_gravel_touche-chute", 15, 26, "track", 12, False, False),
        "knockdown":    ("67_gravel_touche-chute", 27, 33, "fixed", 12, False, False),
        "getup":        ("67_gravel_touche-chute", 70, 92, "fixed", 14, False, False, 2),
        "super_charge": ("70_gravel_barrage", 5, 16, "fixed", 12, False, False, 2),
        "super_spin":   ("70_gravel_barrage", 18, 47, "fixed", 16, True, False, 2),
        "superair_dive":("71_gravel_largage", 12, 27, "track", 14, True, False, 2),
        "superair_hit": ("71_gravel_largage", 33, 48, "track", 14, False, False, 2),
        "taunt":        ("68_gravel_provocation", 12, 35, "fixed", 12, False, False),
        # barre de fer en main (fusil en bandoulière dans le dos) : vidéos 93-94
        "bar_idle":     ("93_gravel_barre-attente-marche", 0, 20, "fixed", 10, True, True),
        "bar_walk":     ("93_gravel_barre-attente-marche", 30, 41, "fixed", 11, True, False),
        "bar_swing":    ("94_gravel_barre-coups", 4, 13, "fixed", 18, False, False),
        "bar_swing2":   ("94_gravel_barre-coups", 22, 48, "fixed", 18, False, False, 2),
        # appel du renfort (Ultra) : vidéo 108, extraite à 12 i/s (talkie-walkie, ordre en pointant, garde)
        "call":         ("108_gravel_appel", 9, 54, "fixed", 16, False, False),
    },
    # Maître Wu : (vidéo, première, dernière, mode, i/s, boucle, aller-retour[, pas])
    "wu": {
        "idle":         ("75_wu_attente", 0, 16, "fixed", 10, True, True),
        "walk":         ("76_wu_marche24", 54, 83, "fixed", 20, True, False),
        "run":          ("77_wu_course24", 30, 49, "fixed", 24, True, False),
        "atk1":         ("78_wu_poings", 5, 13, "fixed", 20, False, False),
        "atk2":         ("78_wu_poings", 15, 26, "fixed", 20, False, False),
        "atk3":         ("78_wu_poings", 32, 39, "fixed", 18, False, False),
        "atk4":         ("79_wu_pied-retourne", 8, 24, "fixed", 20, False, False),
        "finisher":     ("79_wu_pied-retourne", 26, 52, "fixed", 18, False, False, 2),
        "launcher":     ("80_wu_grue", 12, 27, "track", 18, False, False),
        "jump":         ("80_wu_grue", 33, 38, "track", 10, True, False),
        "land":         ("80_wu_grue", 39, 44, "track", 16, False, False),
        "air_attack":   ("81_wu_pieds-du-vent", 18, 34, "track", 20, False, False),
        "spike":        ("81_wu_pieds-du-vent", 35, 47, "track", 18, False, False),
        "scoop":        ("82_wu_balayage", 10, 36, "fixed", 18, False, False, 2),
        "slide":        ("83_wu_pied-volant", 11, 34, "track", 14, False, False, 2),
        "dodge":        ("84_wu_roulade", 7, 41, "track", 18, False, False, 2),
        "hurt":         ("85_wu_touche-chute", 7, 13, "fixed", 14, False, False),
        "airborne":     ("85_wu_touche-chute", 19, 37, "track", 12, False, False, 2),
        "knockdown":    ("85_wu_touche-chute", 38, 44, "fixed", 12, False, False),
        "getup":        ("85_wu_touche-chute", 74, 91, "fixed", 14, False, False),
        "super_charge": ("87_wu_cent-poings", 12, 23, "fixed", 12, False, False),
        "super_spin":   ("87_wu_cent-poings", 24, 35, "fixed", 18, True, False),
        "superair_dive":("88_wu_phenix", 15, 32, "track", 14, True, False, 2),
        "superair_hit": ("88_wu_phenix", 33, 49, "track", 14, False, False, 2),
        "taunt":        ("86_wu_salut", 8, 56, "fixed", 12, False, False, 2),
        # barre de fer en main : vidéos 105-106 (extraites à 12 i/s)
        "bar_idle":     ("105_wu_barre-attente-marche", 0, 20, "fixed", 10, True, True),
        "bar_walk":     ("105_wu_barre-attente-marche", 38, 50, "fixed", 12, True, False),
        "bar_swing":    ("106_wu_barre-coups", 4, 17, "fixed", 18, False, False),
        "bar_swing2":   ("106_wu_barre-coups", 35, 59, "fixed", 18, False, False),
        # appel du renfort (Ultra) : vidéo 109 extraite à 12 i/s ; l'onde dorée masque le corps, donc dossier
        # « _cut » = images 4-11 puis 23-44 renumérotées 0-29, fond nettoyé autour du corps à partir de 15
        "call":         ("109_wu_appel_cut", 0, 29, "fixed", 12, False, False),
    },
    # Kade-Cop (le Flic Machine) : vidéos 140 à 157, détourage FIXED=1 process_e.py ... 320 499
    # (154-157, filmées plus large : REF 482 / 302 / 505 / 490, EDGE=30)
    "flic": {      # vidéos extraites à 24 i/s, détourage doux (SOFT=1 EDGE=50), planches en résolution 4
        "idle":         ("140_flic_attente", 0, 60, "fixed", 12, True, True, 2),
        "walk":         ("141_flic_marche", 30, 105, "fixed", 24, True, False, 2),
        "run":          ("142_flic_course", 30, 55, "fixed", 24, True, False),
        "atk1":         ("143_flic_matraque", 4, 24, "fixed", 30, False, False),
        "atk2":         ("143_flic_matraque", 28, 50, "fixed", 30, False, False),
        "atk3":         ("143_flic_matraque", 52, 68, "fixed", 30, False, False),
        "finisher":     ("143_flic_matraque", 72, 114, "fixed", 30, False, False),
        "launcher":     ("155_flic_uppercut-large", 20, 40, "track", 30, False, False),
        "jump":         ("155_flic_uppercut-large", 40, 68, "track", 20, True, False),
        "land":         ("155_flic_uppercut-large", 76, 96, "track", 30, False, False),
        "air_attack":   ("154_flic_coup-pied-aerien", 46, 88, "track", 30, False, False, 2),
        "slide":        ("146_flic_charge", 28, 92, "track", 30, False, False, 2),
        "dodge":        ("147_flic_roulade", 12, 80, "track", 30, False, False, 2),
        "hurt":         ("148_flic_touche-chute", 10, 18, "fixed", 24, False, False),
        "airborne":     ("148_flic_touche-chute", 20, 48, "track", 24, False, False),
        "knockdown":    ("148_flic_touche-chute", 52, 64, "fixed", 24, False, False),
        "getup":        ("148_flic_touche-chute", 88, 116, "fixed", 28, False, False),
        "taunt":        ("149_flic_sommation", 8, 92, "fixed", 24, False, False, 2),
        "call":         ("149_flic_sommation", 12, 60, "fixed", 24, False, False, 2),
        "shoot":        ("150_flic_arbitre", 16, 88, "fixed", 30, False, False, 2),
        "super_charge": ("156_flic_tolerance-zero-large", 4, 40, "fixed", 24, False, False),
        "super_spin":   ("156_flic_tolerance-zero-large", 54, 100, "fixed", 30, True, False),
        "superair_dive":("152_flic_descente", 28, 50, "track", 24, True, False),
        "superair_hit": ("157_flic_descente-large", 45, 96, "fixed", 28, False, False, 1, 100),
        "enter":        ("153_flic_entree", 0, 44, "fixed", 24, False, False),
    },
    "grunt": {
        "idle":      ("41_pilleur_attente-attaque", 0, 13, "fixed", 10, True, True),
        "walk":      ("40_pilleur_marche", 20, 35, "fixed", 14, True, False),
        "attack":    ("41_pilleur_attente-attaque", 15, 44, "fixed", 12, False, False),
        "hurt":      ("42_pilleur_touche-chute", 6, 11, "fixed", 16, False, False),
        "airborne":  ("42_pilleur_touche-chute", 15, 23, "track", 12, False, False),
        "knockdown": ("42_pilleur_touche-chute", 22, 26, "fixed", 12, False, False),
        "getup":     ("42_pilleur_touche-chute", 50, 58, "fixed", 12, False, False),
    },
    "brute": {
        "idle":      ("44_colosse_attente-attaque", 2, 12, "fixed", 10, True, False),
        "walk":      ("43_colosse_marche", 42, 56, "fixed", 12, True, False),
        "attack":    ("44_colosse_attente-attaque", 15, 47, "fixed", 12, False, False),
        "hurt":      ("45_colosse_touche-chute", 4, 9, "fixed", 16, False, False),
        "airborne":  ("45_colosse_touche-chute", 21, 30, "track", 12, False, False),
        "knockdown": ("45_colosse_touche-chute", 31, 34, "fixed", 12, False, False),
        "getup":     ("45_colosse_touche-chute", 47, 57, "fixed", 12, False, False),
    },
}


def video(v):
    return NYSSA_V.get(v, v) if KIND == "nyssa" else v


def load(v, i):
    return Image.open(os.path.join(PROC, video(v), f"{i:03d}.png")).convert("RGBA")


def body_anchor(im):
    """Pieds = point le plus bas du corps (sans traînées blanches, aura, poussière ni ombre)."""
    a = np.asarray(im).astype(np.int32)
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    luma = 0.3 * r + 0.59 * g + 0.11 * b
    white = (r > 190) & (g > 190) & (b > 190)
    glow = (g > 170) & (b > 150) & (r < 140)
    dust = (abs(r - g) < 40) & (abs(g - b) < 40) & (r > 120)
    magenta = (r > 150) & (b > 110) & (g < 90)
    body = (al > 128) & ~white & ~dust & (luma > (45 if HERO else 35))
    body &= ~glow if KIND == "nyssa" else ~magenta
    rows = np.where(body.sum(1) >= 2 * R)[0]
    if len(rows) == 0:
        return None
    top, bottom = rows.min(), rows.max()
    ys, xs = np.where(body)
    feet = xs[ys >= bottom - max(3 * R, (bottom - top) * 0.25)]
    return float(np.median(feet)), float(bottom) + 1


def drop_below(im, y):
    a = np.asarray(im).copy()
    a[int(y) + 3 * R:, :, 3] = 0
    return Image.fromarray(a, "RGBA")


old = json.load(open(OLD))["anims"]
HERO = KIND in ("nyssa", "gravel", "wu", "flic")
man = {"character": KIND, "anims": {}} if HERO else {"anims": {}}
if HERO:
    man["standing_height"] = {"nyssa": 76, "gravel": 78, "wu": 72, "flic": 80}[KIND]
ONLY = set(os.environ.get("ONLY", "").split(",")) - {""}
for name, sp in SPEC[KIND].items():
    vk, a, b, mode, fps, loop, pingpong = sp[:7]
    step = sp[7] if len(sp) > 7 else 1
    if ONLY and name not in ONLY or not os.path.isdir(os.path.join(PROC, video(vk))):
        if name in old:
            man["anims"][name] = old[name]      # vidéo pas encore là : planche précédente gardée
        continue
    f0 = body_anchor(load(vk, sp[8] if len(sp) > 8 else 0))   # 9e champ : image de référence des pieds (mode fixed)
    idx = list(range(a, b + 1, step))
    if pingpong:
        idx += list(range(b - 1, a, -1))
    frames, anchors = [], []
    for i in idx:
        im = load(vk, i)
        fa = body_anchor(im)
        if mode == "fixed" or fa is None:
            ax, ay = f0
            im = drop_below(im, max(ay, fa[1] if fa else ay))
        else:
            ax, ay = fa
            im = drop_below(im, ay)
        frames.append(im); anchors.append((ax, ay))
    L = T = 1e9; Rt = B = -1e9
    for im, (ax, ay) in zip(frames, anchors):
        bb = im.getbbox()
        if not bb:
            continue
        L = min(L, bb[0] - ax); T = min(T, bb[1] - ay); Rt = max(Rt, bb[2] - ax); B = max(B, bb[3] - ay)
    # cadre aligné sur la grille logique (multiples de R) : w, h, origine entiers en pixels de jeu
    L = int(np.floor(L / R)) * R; T = int(np.floor(T / R)) * R
    Rt = int(np.ceil(Rt / R)) * R; B = int(np.ceil(B / R)) * R
    fw, fh = Rt - L, B - T
    strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
    for k, (im, (ax, ay)) in enumerate(zip(frames, anchors)):
        ox, oy = int(round(-L - ax)), int(round(-T - ay))
        cell = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
        cell.paste(im, (ox, oy), im)
        strip.paste(cell, (k * fw, 0))
    fn = f"{KIND}_{name}.png"
    strip.save(os.path.join(OUT, fn))
    entry = {"file": fn, "frames": len(frames), "w": fw // R, "h": fh // R, "origin": [-L / R, -T / R],
             "fps": fps, "loop": loop, "res": R}
    # réglages ajoutés à la main dans l'ancien JSON (phases d'attaque, échelle...) : conservés
    for kk, vv in old.get(name, {}).items():
        if kk not in entry and kk != "cols":      # (cols : propre à l'ancienne disposition de la planche)
            entry[kk] = vv
    o = old.get(name, {})
    man["anims"][name] = entry
    print(f"{name:14s} {len(frames):2d} img  logique {entry['w']}x{entry['h']} orig=({entry['origin'][0]:.0f},{entry['origin'][1]:.0f})"
          f"   avant {o.get('w')}x{o.get('h')} orig={o.get('origin')}")
json.dump(man, open(os.path.join(OUT, f"{KIND}.json"), "w"), indent=1)
