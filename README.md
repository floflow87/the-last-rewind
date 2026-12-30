# THE LAST REWIND - The Lost of Ashes City

Beat'em up 2D en coop (1 à 4 joueurs) : la Déchirure, les Égarés et le Paladium, en pixel art haute définition.
Moteur : **Godot 4.7.2**. Version jouable dans le navigateur : <https://play.thelastrewind.com>. Elle s'installe comme une application (menu INSTALLER LE JEU, ou l'icône d'installation du navigateur) et garde le jeu en cache après la première visite.

## L'histoire

Une Déchirure a fracturé le temps. Des morceaux d'époques se sont échoués les uns sur les autres et forment **Ashes City**,
une ville en **Strates**. Ceux qu'elle a aspirés, les **Égarés**, se retrouvent au **Paladium**, un vieux cinéma refuge
tenu par **Marius**, le projectionniste, le premier des Égarés. Chaque Strate est tenue par une faction ;
les **Éclats** de Résonance qu'on y ramasse sont la monnaie de la ville.

| Strate | Époque | Faction |
|---|---|---|
| Les Ferrailles | 2049 | Les Rats de Ferraille |
| Néon-Boulevard | années 80 | La Meute Chromée |
| Le Bas-Port | années 50 | La Marée Noire |
| Le Métro | New York, 1983 | Les Rois du Tunnel |
| Les Jardins Suspendus | Antiquité parallèle | Les Fils de l'Arène |
| Le Quartier Doré | années 30 | La Maison Valcroze |
| La Cité Kairos | 2080 | Le Consortium Kairos |
| Le Cœur | Hors du temps | Le Pendule |

## Les Égarés

| Héros | Style |
|---|---|
| **Sheira des Sables** | deux sabres courbes, rapide, tout en esquives |
| **Sergent Walker** | fusil à pompe et crosse, lourd, explosif |
| **Maître Bu** | kung-fu à mains nues, enchaînements sans fin, ULTRA à l'encre de Chine |
| Kade-Cop, le Flic Machine | débloqué en finissant la Strate 3 |
| Mary Poppistons | clé à molette et pistolet à rivets ; débloquée en finissant la Strate 5 |
| Lagertha | hache à deux mains, la plus grande et la plus brutale ; débloquée en finissant la Strate 6 |

## Modes

Histoire, Coop, Arcade, Boss Rush, Duel, et le **Dojo** (entraînement, tout débloqué).

Une **nouvelle partie** en Histoire s'ouvre sur la cinématique d'intro (`assets/video/intro_story.ogv`, Theora, environ 91 s, scène `scenes/intro.tscn`), puis enchaîne en fondu au noir sur l'Arène 01, Les Ferrailles. Échap ou Start la passe ; elle n'est jouée ni en reprise ni en Arcade.

## Commandes

| Action | Clavier | Manette PlayStation / Xbox |
|---|---|---|
| Attaque (maintenir = coup chargé) | J | □ / X |
| Saut | K | ✕ / A |
| Super (1 jauge) | L | △ / Y |
| Roulade | I | ○ / B |
| Provocation (rend ½ super, une fois par recharge de la fine jauge violette) | U | L1 / LB |
| Ramasser | Entrée | R1 / RB |
| Saisir | contre l'ennemi | R2 / RT |
| **Ultra** (3 jauges pleines, compétence achetée) | L + I | L2 + R2 / LT + RT |
| Courir | double appui avant | double appui avant |
| **Parade** : rouler vers l'ennemi quand il frappe | direction + I | direction + ○ / B |
| **Rembobinage** (2 jauges, compétence achetée) | R | R3 / RS |
| Pause | Échap | Options / Start |

Langues : français et anglais (Options > Langue). Les textes anglais sont dans `assets/i18n/en.json` : la clé est la phrase française exacte du code ; `--locmiss` affiche dans la console les textes sans traduction.

Saut puis attaque : coups aériens ; ↓ + attaque en l'air : plongée ; ↓ + attaque au sol : relève un ennemi à terre.
Après une touche en l'air, saut = relance du jongle.

## Progression

- **Éclats** : lâchés par les ennemis, ils viennent d'eux-mêmes vers le héros ; chaque Strate finie ajoute une prime de 30. Une histoire suffit à compléter un arbre (1 170 Éclats).
- **Comptoir du projectionniste** (M / △ au choix du héros) : un arbre de compétences par Égaré, en trois paliers, en plein écran dans sa cabine.

  | Palier | Rang (vies en plus) | Compétences |
  |---|---|---|
  | 1 | Égaré (+1) | Coup chargé, Barre de fer |
  | 2 | Survivant (+2) | Double saut, Jauges pleines |
  | 3 | Affranchi (+3) | Rembobinage (150 Éclats, 2 jauges), Ultra (L2 + R2, 3 jauges) |

- **Ultras** : tout se fige, bandes de cinéma ; l'Égaré appelle son renfort, la caméra recule vers le bord d'où il débarque (trois cavalières des sables ; pour Walker, retour au début de la Strate où un commando lance trois missiles depuis son camion ; disciples de Maître Bu), puis l'Égaré enchaîne sa propre séquence et tous les ennemis à l'écran tombent (un boss perd un quart de sa vie).
  Sheira : Tempête des Mille Dunes · Walker : Frappe d'artillerie · Maître Bu : le Coup du Vide.
- **Rembobinage** (compétence du palier 3) : en combat, vide 2 jauges et remonte 3 secondes, 8 secondes d'attente ; au coup fatal de la dernière vie, 30 Éclats rembobinent la bande de 5 secondes (une fois par Strate).
- **Bobines** : une bobine de film cachée par Strate, projetée au Paladium (F / □).
- **Récit** : au retour de chaque Strate, Marius dit quelques mots au Paladium, une fois par partie (textes : `CONTE` dans `scripts/frontend.gd`).
- Une nouvelle partie remet tout à zéro, sauf les films retrouvés.

## Lancer le projet

- Ouvrir le dossier dans Godot 4.7.2, ou lancer `Lancer The Last Rewind.bat`.
- Build web : `ci/build-web.sh` (télécharge Godot et ses modèles d'export, sort dans `dist/`).

### Bancs de test

`godot --path . -- <options>` ; ajouter `--shots=<dossier>` pour enregistrer des captures.

| Option | Teste |
|---|---|
| `--hero=nyssa\|gravel\|wu` | héros joué |
| `--combotest` | route de jongle |
| `--supertest`, `--chargetest`, `--bartest`, `--ultratest` | super, coup chargé, barre de fer, Ultra |
| `--training --trainingtest` | Dojo |
| `--front --fronttest` / `--frontshop` | menus / comptoir de Marius |
| `--frontgo --frontnew` ; `res://scenes/intro.tscn -- --introtest` | nouvelle partie avec cinématique ; indication, touche, Échap, fondu |
| `--bank=N`, `--upg=heros:rang:charge:dsaut`, `--reels=id,id` | données de progression en mémoire |

## Organisation

```
assets/characters/   planches des héros (res 4) et JSON d'animation
assets/fx/           effets en planches (vidéos sur fond noir, jouées en additif)
assets/audio/        musiques et bruitages
scripts/             logique du jeu (game, player, enemy, hud, frontend, pause…)
tools/hd/            chaîne vidéo -> planches (extraction, détourage, assemblage)
docs/                notes de production des héros
ci/                  build web
```

Les personnages, décors et effets viennent de vidéos et d'images générées avec Higgsfield,
puis découpées en planches par les outils de `tools/hd/`.

© Volta Games

## Son

- `assets/audio/music` : `theme` (accueil et Paladium), `map1` (Strate 1 : l'ouverture enchaîne sur la boucle sans blanc, point de boucle à la fin de l'ouverture), `boss01` (fondu de la Strate, puis le thème du boss, qui repart en fondu à sa fin), `game_over`.
- `assets/audio/sfx/coups` : impacts triés en `leger`, `moyen`, `lourd` selon la force du coup.
- `assets/audio/sfx/degats` : cris de douleur d'homme, `court` pour les coups, `long` pour les gros coups et les K.O. (plus graves pour le Colosse et le boss).
- Tout passe par l'autoload `Audio` (`scripts/audio.gd`). `tools/audio/flac2wav.ps1` convertit des FLAC en WAV (Godot ne lit pas le FLAC).

## Landing

Le site vitrine (www.thelastrewind.com) est dans `Landing/` : `Landing/index.html`, `Landing/css/site.css`, `Landing/js/site.js`. Site statique, sans build.
