"""Recale l'ancrage horizontal (origin x) des planches d'un héros sur son BASSIN.

Le packer ancre chaque animation sur la médiane des pieds de sa première image : en marche ou en course
les jambes sont écartées, donc le corps n'est pas au-dessus de l'ancrage. Résultat en jeu :
le sprite saute en avant au démarrage, en arrière au passage à la course, et à chaque demi-tour
(le retournement se fait autour de l'ancrage) il saute de deux fois l'écart.

Ici :
  - toutes les animations sont décalées du même pas, pour que le bassin de l'attente tombe sur l'ancrage
    (les coups gardent leur position relative à l'attente) ;
  - les boucles de déplacement (LOOPS) ont leur bassin MOYEN sur l'ancrage ;
  - les animations qui enchaînent sur un déplacement (STARTS) ont le bassin de leur PREMIÈRE image sur l'ancrage.

python align_pelvis.py <dossier> <perso.json>       (réécrit le JSON, les PNG ne changent pas)
"""
import json, os, sys
import numpy as np
from PIL import Image

D, JS = sys.argv[1], sys.argv[2]
LOOPS = ["walk", "run"]
STARTS = ["jump", "land", "launcher", "air_attack", "slide", "dodge", "superair_dive"]


def pelvis(m):
    """Centre de la silhouette dans la bande 50-60 % de sa hauteur (hanches), en pixels de la planche."""
    ys = np.where(m.sum(1) > 0)[0]
    y0, y1 = ys.min(), ys.max()
    h = y1 - y0
    band = m[y0 + int(h * 0.5): y0 + int(h * 0.6)]
    xs = np.where(band.sum(0) > 0)[0]
    return (xs.min() + xs.max()) / 2


man = json.load(open(os.path.join(D, JS)))
if any('t' in _a for _a in man['anims'].values()):
    raise SystemExit("Planches repackées par tools/trim_sheets.py : repartir des planches non repackées (pack_hd), puis relancer trim_sheets.py à la fin.")
A = man["anims"]
off = {}          # anim -> (bassin image 0, bassin moyen), en pixels logiques par rapport à l'ancrage, échelle comprise
for n, a in A.items():
    R = a.get("res", 1)
    al = np.asarray(Image.open(os.path.join(D, a["file"])))[..., 3] > 128
    W = a["w"] * R
    s = a.get("scale", 1.0)
    p = [(pelvis(al[:, i * W:(i + 1) * W]) / R - a["origin"][0]) * s for i in range(a["frames"])]
    off[n] = (p[0], float(np.mean(p)), p[-1])
base = off["idle"][1]
for n, a in A.items():
    s = a.get("scale", 1.0)
    want = off[n][1] if n in LOOPS else off[n][0] if n in STARTS else base
    old = a["origin"][0]
    a["origin"][0] = float(round(old + want / s))
    if n in STARTS:
        # déplacement du corps dans la planche entre la 1re et la dernière image : le jeu l'ajoute à la position
        # à la fin du coup, sinon le perso « revient en arrière » en repassant à l'attente
        a["root_end"] = round(off[n][2] - off[n][0], 1)
    print(f"{n:14s} origine x {old:6.1f} -> {a['origin'][0]:6.1f}   (bassin moyen {off[n][1] - (a['origin'][0] - old) * s:+6.1f}, image 0 {off[n][0] - (a['origin'][0] - old) * s:+6.1f})")
json.dump(man, open(os.path.join(D, JS), "w"), indent=1)
