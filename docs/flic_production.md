# Kade-Cop (le Flic Machine) - fiche de production des animations

**Statut (13/12/2026) : tourné et jouable.**
- Les 14 vidéos sont dans `BrawlProto/docs/higgsfield/animations` (`140_flic_…` à `153_flic_…`, identifiants dans `_jobs_flic.txt`). Référence de profil, avatar et bannière dans `BrawlProto/docs/higgsfield/images/flic/`.
- Détourage : `FIXED=1 process_e.py <images> <sortie> 240 497` (497 px = sa hauteur debout dans les vidéos ; FIXED garde la même échelle même quand il est accroupi sur la première image). Assemblage : spec `flic` de `tools/hd/pack_hd.py`, puis `align_pelvis.py` et `web_safe.py`.
- Planche d'entrée et de victoire : vidéo 153, `FLOOD=1 PAD_R=0.25 victory_panel.py … 360 12 12`.
- Avatar (`assets/ui/flic_portrait.png`) et bannière d'époque (`assets/ui/banner_flic.png`, la mégapole de 2090) générés sur Higgsfield.
- Fiche dans `scripts/globals.gd` (`HEROES.flic`) : 160 PV, vitesse ×0,8. Coups dans `scripts/moves.gd` (préfixe `flic:`), calés sur les images d'impact.
- Il se libère en finissant le Bas-Port (Strate 3, `"lock": 2` dans `HEROES` de `frontend.gd`).
- Coût réel : 4 crédits de référence, 6 d'avatar et de bannière, 490 de vidéos.

## Qui il est (d'après le lore)

**Kade-Cop**, une unité de police cybernétique tirée d'une **mégapole de 2090 où la loi est automatisée**. Il est tombé dans Ashes City en pleine intervention et continue d'appliquer un code pénal qui n'existe plus : il « verbalise » les Rats de Ferraille, lit leurs droits aux hommes de la Marée Noire.

- **Caractère :** voix synthétique, phrases réglementaires, aucun second degré. Personne ne sait s'il reste un homme sous le blindage, lui non plus.
- **Ce qui le relie aux autres Égarés :** Walker le traite de « grille-pain », Bu le salue quand même. Le Capitaine Sel l'a capturé et enchaîné dans la salle des pompes : c'est pour ça qu'il rejoint le Paladium en finissant le Bas-Port.
- **Son obsession :** retrouver son matricule. Sa mémoire est effacée à chaque rembobinage, sauf une plaque gravée « K-90 », qu'il refuse de perdre.

Côté jeu, c'est le **tank** des Égarés : lent, il encaisse, et ses coups paralysent longtemps (hitstun élevé) pour tenir une foule à distance.

## Ses coups (préfixe `flic:`)

| Rôle | Nom | Ce qui le rend différent |
|---|---|---|
| Chaîne au sol (□ ×4) | **Combo de la matraque** | Matraque électrique, revers, poing-piston, décharge qui projette. Chaque coup paralyse longtemps. |
| Coup chargé | **Sommation** | Tir paralysant de l'Arbitre (son pistolet) : il traverse la rue (300 unités) et fige l'ennemi plus d'une seconde. |
| Lanceur | **Uppercut hydraulique** | Il décolle à peine, mais l'ennemi monte haut. |
| Attaque aérienne | **Coude blindé** | Coude plongeant en diagonale. |
| ↓ + □ en l'air | **Atterrissage forcé** | Piqué des deux poings joints. |
| ↓ + □ au sol | **Interpellation** | Il relève par le col un ennemi à terre. |
| En course | **Charge anti-émeute** | Bouclier en avant, blindée, touche plusieurs fois. |
| Saisie | **Poing-piston** | 3 coups lourds, le dernier projette loin. |
| Super | **Tolérance zéro** | Décharge électrique tout autour de lui (devant et derrière), puis onde finale qui projette. |
| Super aérien | **Descente de police** | Il coupe ses rétrofusées et retombe comme un bloc (comète de Walker, onde de choc). |
| Ultra | **Protocole Oméga** | Frappe de drones : la pluie de missiles de l'ultra de Walker, en attendant un renfort à lui. |

## Coût de la production

| Étape | Quantité | Prix |
|---|---|---|
| Image de référence de profil | 1 | 2 crédits |
| Vidéos Seedance 5 s | 14 | environ 35 crédits chacune |
| **Total** | | **environ 495 crédits** |


## Méthode (identique à Walker et Bu)

1. Générer une **référence de profil** : plein pied, tourné vers la droite, fond violet uni `#2B0A33` sans halo, même style que les autres Égarés.
2. **Son look (calqué sur son portrait, `assets/ui/flic_portrait.png`) :** armure de police lourde gris acier et orange usé, casque intégral avec un seul œil rouge, épaulières massives, matraque électrique à la main droite, pistolet « Arbitre » au holster, plaque « K-90 » sur le torse.
3. Pour chaque vidéo : partir de cette référence, caméra fixe, fond violet uni, personnage de profil vers la droite, 5 secondes, 1280×720.
4. Ranger les vidéos dans `BrawlProto/docs/higgsfield/animations` sous les noms `140_flic_…` à `153_flic_…`.
5. Extraire les images avec `tools/frames.ps1`, détourer et assembler avec `tools/hd/pack_hd.py` (entrée `flic` dans `SPEC`), recaler le bassin avec `tools/hd/align_pelvis.py`, puis `web_safe.py`.
6. Passer `"ready": true` dans `HEROES.flic`, puis caler les `anim_phases` des coups `flic:` sur les images d'impact.

## Les 14 vidéos

| # | Vidéo | Planches produites | Ce que fait Kade-Cop |
|---|---|---|---|
| 140 | attente | idle | Garde immobile, l'œil rouge balaie, petit souffle de vapeur aux articulations. |
| 141 | marche | walk | Marche lourde et mécanique, matraque basse. |
| 142 | course | run | Course pesante, buste penché, bras-pistons. |
| 143 | matraque | atk1, atk2, atk3, finisher | Coup de matraque électrique, revers, poing-piston, puis décharge de la matraque à deux mains qui projette. |
| 144 | uppercut | launcher, jump, land | Uppercut hydraulique de bas en haut, petit saut, réception lourde qui fait trembler le sol. |
| 145 | coude | air_attack | En l'air, coude plongeant en diagonale vers le bas. |
| 146 | charge | slide | Charge d'épaule, bouclier anti-émeute en avant. |
| 147 | roulade | dodge | Roulade tactique, relevé en garde. |
| 148 | touche-chute | hurt, airborne, knockdown, getup | Touché, projeté en arrière dans une gerbe d'étincelles, chute, relevé d'un seul bloc. |
| 149 | sommation | taunt | Il pointe la matraque : « Circulez. » L'œil clignote. |
| 150 | arbitre | (coup chargé) | Il dégaine l'Arbitre et tire un trait bleu paralysant. |
| 151 | tolérance zéro | super_charge, super_spin | Il plante la matraque au sol, une décharge bleue l'entoure, puis explose en onde. |
| 152 | descente | superair_dive, superair_hit | Saut sur rétrofusées, coupure, chute en bloc, poings au sol. |
| 153 | entrée et victoire | select_panel, victory_panel | De dos, il se retourne, l'œil s'allume, il salue réglementairement. |

**Gestes communs à toutes les vidéos :** l'œil rouge reste allumé, petites étincelles bleues sur la matraque, jamais de visage visible.
