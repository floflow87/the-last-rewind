class_name Frontend
extends Node2D
## ÉCRANS D'ACCUEIL, avant la partie :
##  1. logo Volta Games sur fond noir aux néons violets ;
##  1b. le menu principal (façon Streets of Rage 4) : HISTOIRE (Reprendre / Nouvelle partie), COOP (Local / En ligne),
##      les autres modes sont grisés pour l'instant ;
##  2. le Paladium, le vieux cinéma-refuge du Lore : on y choisit son Égaré (Nyssa pour l'instant) ;
##  3. le projecteur s'allume, la caméra s'approche de l'écran : chaque diapositive est une Strate (un monde).
##     On fait défiler les diapositives (← →, molette, glisser) ; un monde ne s'affiche que s'il est déverrouillé,
##     c'est-à-dire si le monde précédent est terminé.

const C_INK := Color("0b0816")
const C_TXT := Color("f4ecdf")
const C_LAV := Color("cbc2f7")
const C_LAV_DIM := Color("8f84c9")
const C_TEAL := Color("4fd1c0")
const C_AMBER := Color("f6b74a")
const C_VIOLET := Color("8a3cff")
const C_MAGENTA := Color("d23cff")
const C_BEAM := Color(1.0, 0.86, 0.62)

const WORLDS := [
	{"id": "ferrailles", "n": "LES FERRAILLES", "era": "2049", "faction": "Les Rats de Ferraille",
		"img": "res://assets/ui/world_ferrailles.png", "ready": true,
		"pal": [Color("FF7A2F"), Color("2B1630"), Color("3DE0D0")]},
	{"id": "neon", "n": "NÉON-BOULEVARD", "era": "ANNÉES 80", "faction": "La Meute Chromée",
		"img": "res://assets/ui/world_neon.png", "ready": true,
		"pal": [Color("FF5FA2"), Color("141a3d"), Color("3DE0D0")]},
	{"id": "basport", "n": "LE BAS-PORT", "era": "ANNÉES 50", "faction": "La Marée Noire",
		"img": "res://assets/ui/world_basport.png", "ready": true,
		"pal": [Color("f39a3a"), Color("0f2a2e"), Color("5fa8a0")]},
	{"id": "metro", "n": "LE MÉTRO", "era": "NEW YORK, 1983", "faction": "Les Rois du Tunnel",
		"img": "res://assets/ui/world_metro.png", "ready": true,
		"pal": [Color("f2b33d"), Color("10141c"), Color("2f9a90")]},
	{"id": "jardins", "n": "LES JARDINS SUSPENDUS", "era": "ANTIQUITÉ PARALLÈLE", "faction": "Les Fils de l'Arène",
		"img": "res://assets/ui/world_jardins.png", "ready": true,
		"pal": [Color("e8c15a"), Color("3a1a3a"), Color("6fbf6a")]},
	{"id": "dore", "n": "LE QUARTIER DORÉ", "era": "ANNÉES 30", "faction": "La Maison Valcroze",
		"img": "res://assets/ui/world_dore.png", "ready": true,
		"pal": [Color("e6b84a"), Color("0e1f18"), Color("2f9a6a")]},
	{"id": "kairos", "n": "LA CITÉ KAIROS", "era": "2080", "faction": "Le Consortium Kairos",
		"img": "res://assets/ui/world_kairos.png", "ready": true,
		"pal": [Color("f2e6c8"), Color("0b2a33"), Color("7ee04a")]},
	{"id": "coeur", "n": "LE CŒUR", "era": "HORS DU TEMPS", "faction": "Le Pendule",
		"img": "res://assets/ui/world_coeur.png", "ready": true,
		"pal": [Color("F6B74A"), Color("07060c"), Color("3DE0D0")]},
]
const CARDS := [
	{"id": "gravel", "n": "SERGENT WALKER", "origin": "Une guerre dans la jungle, en 1985",
		"style": "Fusil à pompe · lent · chaque coup fait mal", "stats": [["VITESSE", 2], ["PUISSANCE", 5], ["PORTÉE", 4]],
		"art": "res://assets/ui/gravel_art.png", "portrait": "res://assets/ui/gravel_portrait.png", "art_h": 172.0},
	{"id": "nyssa", "n": "SHEIRA DES SABLES", "origin": "Un royaume antique qui n'a jamais existé",
		"style": "Deux sabres courbes · rapide · tout en esquives", "stats": [["VITESSE", 4], ["PUISSANCE", 2], ["PORTÉE", 3]],
		"art": "res://assets/ui/nyssa_art.png", "portrait": "res://assets/ui/nyssa_portrait.png", "art_h": 206.0},
	{"id": "wu", "n": "MAÎTRE BU", "origin": "Un tournoi clandestin, Hong Kong 1974",
		"style": "Mains nues · très vif · enchaînements sans fin", "stats": [["VITESSE", 5], ["PUISSANCE", 3], ["PORTÉE", 2]],
		"art": "", "portrait": "res://assets/ui/wu_portrait.png", "art_h": 220.0},
	# Égarés à débloquer : "lock" = la Strate à terminer pour les libérer (Strates 3, 5 et 6)
	{"id": "flic", "n": "KADE-COP", "origin": "Une mégapole de 2090 où la loi est automatisée",
		"style": "Cyborg · lourd · la loi a toujours raison", "stats": [["VITESSE", 2], ["PUISSANCE", 4], ["PORTÉE", 4]],
		"art": "", "portrait": "res://assets/ui/flic_portrait.png", "art_h": 240.0, "lock": 2},
	{"id": "meca", "n": "MARY POPPISTONS", "origin": "Agent secret des années 90",
		"style": "Clé à molette · pistolet à rivets · maligne", "stats": [["VITESSE", 4], ["PUISSANCE", 3], ["PORTÉE", 3]],
		"art": "", "portrait": "res://assets/ui/meca_portrait.png", "art_h": 206.0, "lock": 4},
	{"id": "barbare", "n": "LAGERTHA", "origin": "Une ère de magie et d'acier",
		"style": "Hache à deux mains · brutale · charge tout droit", "stats": [["VITESSE", 2], ["PUISSANCE", 5], ["PORTÉE", 4]],
		"art": "", "portrait": "res://assets/ui/barbare_portrait.png", "art_h": 268.0, "lock": 5},
	# Égarés cachés : une silhouette sans nom tant qu'ils ne sont pas libérés (G.free_secret)
	{"id": "marius", "n": "MARIUS KAIROS", "origin": "L'homme qui arrêta le Pendule",
		"style": "Canne-pendule · longue portée · le temps joue pour lui", "stats": [["VITESSE", 3], ["PUISSANCE", 4], ["PORTÉE", 5]],
		"art": "", "portrait": "res://assets/ui/marius_portrait.png", "art_h": 212.0, "secret": true},
	{"id": "muet", "n": "LE MUET", "origin": "Un film de 1928 dont il manque la fin",
		"style": "Tarte, échelle et seau · acrobate · tombe toujours bien", "stats": [["VITESSE", 5], ["PUISSANCE", 2], ["PORTÉE", 4]],
		"art": "", "portrait": "res://assets/ui/muet_portrait.png", "art_h": 212.0, "secret": true},
]
const EMPTY := {"id": "", "n": "AU HASARD", "origin": "", "style": "", "stats": [], "art": "", "portrait": "", "art_h": 200.0}
static var HEROES: Array = CARDS + [EMPTY]          # trois lignes de trois : les huit Égarés et la case « au hasard »


## Les Égarés du générique : les cachés n'y sont que libérés
static func roster() -> Array:
	return CARDS.filter(func(h): return not h.get("secret", false) or G.freed.has(h.id) or "--unlockall" in OS.get_cmdline_user_args())


static func card(id: String) -> Dictionary:
	for h in CARDS:
		if h.id == id:
			return h
	return {}

# MARIUS, le projectionniste : on ne le voit qu'à son comptoir (ni au choix de l'Égaré, ni à celui de la Strate)
const MARIUS_TYPE := 55.0          # lettres par seconde (le texte s'écrit)

# image du hub (1344×752) : elle remplit la hauteur de l'écran
const BG_S := 360.0 / 752.0
# l'écran du cinéma, en perspective, dans l'image source (haut-gauche, haut-droite, bas-droite, bas-gauche)
const SCREEN_SRC := [Vector2(1015, 230), Vector2(1303, 182), Vector2(1306, 402), Vector2(1011, 414)]
const LENS_SRC := Vector2(693, 371)       # objectif du projecteur
const ZOOM_MAX := 2.6
const SLIDE_W := 768                      # résolution de la diapositive projetée
const SLIDE_H := 576
const SLIDE_GAP := 64                     # bande noire entre deux vues du film

# MENU PRINCIPAL. "off" = grisé (pas encore prêt) ; "small" = petite ligne du bas.
const MENU := [
	{"id": "story", "n": "HISTOIRE"},
	{"id": "coop", "n": "COOP"},
	{"id": "arcade", "n": "ARCADE", "unlock": true},      # "unlock" : ouvert quand l'histoire est terminée
	{"id": "rush", "n": "BOSS RUSH", "unlock": true},
	{"id": "training", "n": "DOJO"},                      # l'entraînement : mannequins, vie et super illimitées
	{"id": "options", "n": "OPTIONS", "small": true},
	{"id": "quit", "n": "QUITTER", "small": true},
]
const SUB := {
	"story": [{"id": "resume", "n": "REPRENDRE"}, {"id": "new", "n": "NOUVELLE PARTIE"}],
	"diff": [{"id": "d0", "n": "FACILE"}, {"id": "d1", "n": "NORMAL"}, {"id": "d2", "n": "DIFFICILE"}, {"id": "d3", "n": "LÉGENDE"}],
	"install": [{"id": "pwa", "n": "APPLICATION WEB"}, {"id": "setup", "n": "WINDOWS (SETUP.EXE)"}],
}
const ITCH_URL := "https://floflow87.itch.io/the-last-rewind"     # page itch.io : installateur Windows (setup.exe)
var msel := 0                # choix du menu principal
var msub := ""               # sous-menu ouvert : "", "story", "coop", "options", "confirm_new", "confirm_quit"
var ssel := 0                # choix dans le sous-menu
var mt := 0.0                # temps depuis l'ouverture du sous-menu
var embers: Array = []
# SOURIS : zones cliquables enregistrées pendant le dessin ({r, click, hover}), survol = sélection
var hits: Array = []
var mouse_at := Vector2(-1, -1)      # position de la souris en pixels de jeu

var sound_locked := false    # web : le navigateur bloque le son tant que le joueur n'a pas cliqué ou appuyé
var music_wait := -1.0       # >= 0 : le thème part dans ce délai (le contexte audio reprend après le geste)
var state := "splash"        # splash / title / menu / heroes / to_worlds / worlds / to_heroes / launch
var t := 0.0                 # temps dans l'état courant
var clock := 0.0
var fade := 1.0              # voile noir par-dessus tout
var zk := 0.0                # 0 = salle entière, 1 = zoom sur l'écran
var hsel := 0
var wsel := 0
var slide_x := 0.0           # position animée du film (suit wsel)
var beam := 0.0              # intensité du projecteur (0 éteint, 1 allumé)
var shutter := 0.0           # obturateur pendant un changement de diapositive
var toast := ""
var toast_t := 0.0
var drag_from := -1.0
var stick_lock := false
var dust: Array = []

var f_title: Font
var f_txt: Font
var tex_bg: Texture2D
var tex_logo: Texture2D
var tex_title: Texture2D
var f_osd: Font
var tex_art: Dictionary = {}
var tex_port: Dictionary = {}
var tex_worlds: Dictionary = {}
var slide_idle := {}               # Égarés sans bannière : première image de leur planche
var tex_banner: Dictionary = {}     # bannière de chaque Égaré (Higgsfield), projetée au choix du héros
var tex_tree: Texture2D = null      # fond peint de l'arbre de compétences (cabine du projectionniste)
var tex_skill: Dictionary = {}           # icônes des compétences (Higgsfield), détourées en médaillon rond
var tex_marius_face: Texture2D = null    # avatar de Marius (boîtes de dialogue)
var tex_marius_full: Texture2D = null    # Marius en pied, près du projecteur
var say := ""                       # réplique de Marius en cours (à son comptoir)
var say_t := 0.0                    # temps restant
# ENTRE LES STRATES : au retour au Paladium, Marius dit quelques mots, une fois par partie ; il se trahit un peu plus à chaque fois
const CONTE := {
	"ferrailles": ["Un Éclat ! Pose-le là, à côté du projecteur.", "C'est drôle… ma main savait déjà où le ranger."],
	"neon": ["La Reine payait quelqu'un pour garder ses routes. Un homme en blanc.", "Ne t'assieds pas là, s'il te plaît. Ce fauteuil est pris."],
	"basport": ["De l'eau contre des Éclats… Tout remonte vers la tour Kairos.", "Kairos. J'ai ce nom sur le bout de la langue."],
	"metro": ["Tu as vu qui conduisait les rames ? Personne ?", "C'est comme mon projecteur. Il s'allume seul, tous les dimanches."],
	"jardins": ["On rachetait les vaincus pour en faire une armée. Quel père ferait une chose pareille ?", "Pardon. Je voulais dire : quel homme."],
	"dore": ["Valcroze t'a parlé du Cœur ? Il t'a dit où il se trouve ? Non… Tant mieux.", "Il y a un ciré jaune au vestiaire. Il est trop petit pour toi."],
	"kairos": ["L'homme en blanc est tombé, et le Pendule bat toujours.", "Écoute. Ça vient de derrière l'écran."],
}
const CONTE_VIDEO := "res://assets/video/conte_%s.ogv"      # courte scène après le dialogue, s'il y en a une
var conte := ""                     # Strate dont Marius parle ("" : il se tait)
var conte_i := 0                    # réplique en cours
var conte_t := 0.0
var conte_seen := false             # déjà regardé si Marius avait quelque chose à dire
var conte_vid: VideoStreamPlayer = null
var tex_cire: Texture2D             # le ciré jaune, posé sur le fauteuil « pris » après le Quartier Doré
var _beat_n := -1
var say_age := 0.0                  # temps écoulé (texte qui s'écrit)
var sv: SubViewport
var slide_cv: Node2D
# entrée animée d'un héros dans la salle (vidéo Higgsfield détourée, la même que sur son écran de victoire)
var sel_anim: Dictionary = {}     # héros -> {tex, frames, w, h, cols, fps}
var intro_t := 0.0
const SEL_H := 1.05          # hauteur de la planche / hauteur du héros debout (la planche inclut la fumée au-dessus)
var intro_snd: AudioStreamPlayer      # son de la vidéo d'entrée du héros affiché
var intro_sfx: Dictionary = {}        # héros -> son de sa vidéo d'entrée
var intro_id := ""                    # héros dont la vidéo est en cours
var esc_prev := false
# COMPTOIR DE MARIUS (améliorations) et SALLE DES FILMS (bobines retrouvées), ouverts depuis le choix de l'Égaré
var booth := ""              # "" / "shop" / "films" / "film" (projection en cours)
var bsel := 0
var film_i := 0
var film_card := 0
var film_t := 0.0
var film_vid: VideoStreamPlayer = null   # film de la bobine (vidéo Higgsfield), projeté avant les intertitres
const FILM_VIDEO := "res://assets/video/reel_%s.ogv"
const FILM_RECT := Rect2(0, 72, 768, 432)    # le film (16:9) dans la diapositive 4:3 projetée sur l'écran du Paladium
var buy_flash := 0.0

## Les bobines : une cachée dans chaque Strate (dans un décor cassable). Des intertitres façon cinéma muet.
const FILMS := [
	{"id": "ferrailles", "n": "LA DÉCHIRURE", "cards": [
		"14 novembre 2049, 3 h 12.\nSous Vespéra, le Pendule du consortium Kairos\ndépasse sa limite.",
		"Il devait puiser l'énergie d'autres passés,\nd'autres futurs.\nIl en a aspiré des rues entières.",
		"La ville est recousue à la hâte.\nUn mur de statique se dresse tout autour.\nPersonne n'entre. Personne ne sort.",
		"Vingt ans plus tard, on l'appelle\nASHES CITY."]},
	{"id": "neon", "n": "LA MEUTE CHROMÉE", "cards": [
		"Un club de motards des années 80\nest arrivé entier, motos comprises.",
		"Ils tiennent les seules routes praticables\net vendent l'essence au prix du sang.",
		"Reine Châssis ne parie jamais.\nElle encaisse."]},
	{"id": "basport", "n": "L'EAU ET LE SANG", "cards": [
		"La Marée Noire garde la seule usine\nqui rend l'eau de mer potable.",
		"Une journée d'eau coûte un Éclat.\nUne dette se rembourse sur les docks.",
		"Le Capitaine Sel a une ancre en guise de poing\net une très longue mémoire."]},
	{"id": "metro", "n": "LES ROIS DU TUNNEL", "cards": [
		"New York, 1983. Dix gangs, un seul métro,\net une nuit qui ne finit jamais.",
		"Rail a gagné sa couronne sur la voie.\nIl a arraché le troisième rail à mains nues.",
		"Ses rames roulent encore sous la ville.\nPersonne n'a jamais vu qui les conduit."]},
	{"id": "jardins", "n": "LES FILS DE L'ARÈNE", "cards": [
		"Pour les gladiateurs des Jardins,\nla Déchirure est un jugement des dieux.",
		"Seuls les plus forts méritent de vivre.\nLes autres finissent sur le sable.",
		"Mais qui rachète, chaque nuit,\nles combattants vaincus ?"]},
	{"id": "dore", "n": "LE MARCHÉ DU PARRAIN", "cards": [
		"Don Aurelio Valcroze tient la Bourse aux Éclats,\nla seule banque d'Ashes City.",
		"Il propose toujours un marché d'abord.\nUn laissez-passer contre une tête.",
		"Ce qu'il sait du Cœur,\nil ne le dira qu'à genoux."]},
	{"id": "kairos", "n": "LE PENDULE", "cards": [
		"Le Pendule n'est pas mort.\nIl bat encore, sous la ville.",
		"Il attire les vies les plus intenses,\ncelles qui ont survécu à l'impossible.",
		"Ce n'est pas un hasard.\nKairos l'a réglé ainsi.\nIl se bâtit une armée de légendes."]},
	# La dernière : une minute, racontée par des sous-titres [début, fin, texte] ; gagnée en terminant l'histoire
	{"id": "coeur", "n": "MARIUS", "subs": [
		[0.4, 5.7, "Voici Marius, le vieux projectionniste du Paladium.\nC'est lui qui t'accueille depuis le début."],
		[6.1, 10.0, "Sa mémoire s'efface.\nIl ne sait plus qui il était."],
		[10.3, 16.8, "Un soir, il retrouve une bobine\nqu'il avait lui-même cachée."],
		[17.3, 19.8, "On y voit un homme, de dos."],
		[20.1, 26.0, "Cet homme est un inventeur, et il a une fille.\nTous les dimanches, il l'emmène au cinéma."],
		[26.4, 29.7, "Puis sa fille meurt.\nIl ne l'accepte pas."],
		[30.0, 34.7, "Il construit le Pendule : une machine\npour remonter le temps et la revoir."],
		[35.1, 39.8, "Mais le Pendule déchire le temps.\nC'est la Déchirure : Ashes City naît ce soir-là."],
		[40.1, 41.2, "L'homme se retourne..."],
		[41.3, 46.1, "C'est Marius, vingt ans plus jeune.\nLe créateur du Pendule, c'est lui."],
		[46.4, 50.8, "Et sa machine tourne encore,\ncachée derrière l'écran du Paladium."],
		[51.1, 54.6, "La détruire réparerait le temps,\nmais il perdrait sa fille pour toujours."],
		[54.9, 57.2, "Alors il rembobine tout,\net il oublie encore."],
		[57.5, 59.9, "Et l'histoire recommence."]],
		"tags": [[0.4, 5.7, "AUJOURD'HUI · LE PALADIUM"], [20.1, 26.0, "VINGT ANS PLUS TÔT · L'INVENTEUR ET SA FILLE"],
			[30.0, 34.7, "VINGT ANS PLUS TÔT · LE PENDULE"], [35.1, 39.8, "14 NOVEMBRE 2049 · LA DÉCHIRURE"],
			[41.3, 46.1, "MARIUS KAIROS, CRÉATEUR DU PENDULE"], [46.4, 50.8, "AUJOURD'HUI · DERRIÈRE L'ÉCRAN"]], "cards": [
		"Marius Kairos a créé le Pendule\npour revoir sa fille, morte trop tôt.\nLa Déchirure, c'est lui.",
		"Le Pendule n'est pas un homme :\nc'est sa machine.\nTant qu'elle bat, le temps reste brisé.",
		"À chaque rembobinage,\nMarius oublie tout et t'accueille à nouveau.\nCombien de fois as-tu déjà vu ce film ?"]},
	# Le film de la seconde fin (fin.gd) : gagné en arrêtant le Pendule
	{"id": "fin", "n": "DIMANCHE", "subs": [
		[0.4, 4.0, "Sa fille est là, dans la lumière.\nElle lui dit au revoir."],
		[4.4, 7.6, "Cette fois, Marius frappe."],
		[8.0, 11.6, "La Déchirure se referme.\nLe jour se lève sur Ashes City."],
		[12.0, 15.4, "Les visages reviennent.\nIl n'oubliera plus."],
		[15.8, 19.6, "Et tous les dimanches,\nil garde une place à côté de lui."]],
		"tags": [[0.4, 4.0, "DERRIÈRE L'ÉCRAN DU PALADIUM"], [8.0, 11.6, "LE PREMIER MATIN"]], "cards": [
		"Le Pendule s'est tu.\nLe temps repart, et Marius se souvient."]},
]


var tex_ombre := {}          # silhouettes des Égarés verrouillés


func _ready() -> void:
	# Web : le navigateur coupe le son tant que le joueur n'a ni cliqué ni appuyé sur une touche.
	# Sans geste préalable, le logo puis l'écran titre s'affichent quand même, avec « Clique ou appuie
	# sur une touche » : ce premier geste lance le thème sur l'écran titre (il n'ouvre pas encore le menu).
	sound_locked = "--gate" in OS.get_cmdline_user_args() or (OS.has_feature("web") and not G.skip_splash and not _page_activated())
	if not sound_locked:
		Audio.music("theme", 0.8)      # accueil et Paladium
	var args := OS.get_cmdline_user_args()
	for a in args:
		var keep := a == "--gate" or a.begins_with("--shots=") or a.begins_with("--step=") or a.begins_with("--front") or a.begins_with("--lang=") or a == "--gros" or a == "--locmiss" or a.begins_with("--unlock") or a.begins_with("--fakepad") or a.begins_with("--hero") or a.begins_with("--bank=") or a.begins_with("--reels=") or a.begins_with("--upg=") or a.begins_with("--tenue2=")
		if a.begins_with("--") and not keep:
			# bancs de test du jeu : on file directement dans la partie
			set_process(false)
			set_process_input(false)
			visible = false
			_go_game.call_deferred()
			return
	for a in args:
		if a.begins_with("--unlock="):
			for id in a.substr(9).split(","):
				G.done_worlds[id] = true    # en mémoire seulement (test), rien n'est sauvegardé
	get_tree().paused = false
	Engine.time_scale = 1.0
	G.game = null
	G.slow = false            # outils du dojo : ils ne sortent pas du dojo
	G.debug = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	f_title = Txt.title()
	f_txt = Txt.body()
	tex_bg = G.load_texture("res://assets/ui/paladium.png")
	if ResourceLoader.exists("res://assets/ui/cire.png"):
		tex_cire = G.load_texture("res://assets/ui/cire.png")
	tex_logo = G.load_texture("res://assets/ui/volta_logo.png")
	tex_title = G.load_texture("res://assets/ui/title_bg.png")
	f_osd = Txt.mono()
	for h in HEROES:
		if h.id != "":
			if h.art != "":
				tex_art[h.id] = G.load_texture(h.art)
			tex_port[h.id] = G.load_texture(G.hero_portrait(h.id))
			if _hero_locked(h):
				tex_ombre[h.id] = G.load_texture("res://assets/ui/%s_ombre.png" % h.id)
	for w in WORLDS:
		if w.has("img"):
			tex_worlds[w.id] = G.load_texture(w.img)
			var gp: String = w.img.replace(".png", "_gris.png")
			if ResourceLoader.exists(gp):
				tex_worlds[w.id + "_gris"] = G.load_texture(gp)
	for id in ["nyssa", "gravel", "wu", "flic", "meca", "barbare"]:
		if ResourceLoader.exists("res://assets/ui/banner_%s.png" % id):
			tex_banner[id] = G.load_texture("res://assets/ui/banner_%s.png" % id)
	if ResourceLoader.exists("res://assets/ui/arbre_fond.png"):
		tex_tree = G.load_texture("res://assets/ui/arbre_fond.png")
	# Marius : images 1024 px réduites une fois au chargement (dessinées en petit, sans scintillement)
	tex_marius_face = _shrunk("res://assets/ui/marius_avatar.png", 256)
	tex_marius_full = _shrunk("res://assets/ui/marius_full.png", 400)
	for id in ["charge", "barre", "dsaut", "rembo", "jauge", "ultra"]:
		var ip := "res://assets/ui/skills/%s.png" % id
		if ResourceLoader.exists(ip):
			tex_skill[id] = _shrunk(ip, 96)
	# la diapositive est dessinée dans sa propre image, puis projetée en perspective sur l'écran du cinéma
	sv = SubViewport.new()
	sv.size = Vector2i(SLIDE_W, SLIDE_H)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	add_child(sv)
	slide_cv = Node2D.new()
	slide_cv.draw.connect(_draw_slide)
	sv.add_child(slide_cv)
	for h in HEROES:
		if h.id != "":
			_sel_panel(h)
	intro_snd = AudioStreamPlayer.new()
	for h in HEROES:
		var sp := "res://assets/sfx/%s_intro.mp3" % h.id
		if h.id != "" and ResourceLoader.exists(sp):
			intro_sfx[h.id] = load(sp)
	intro_snd.volume_db = -4.0
	intro_snd.bus = "Effets"
	add_child(intro_snd)
	for i in 40:
		dust.append(Vector3(randf(), randf(), randf_range(0.3, 1.0)))
	for i in 46:
		embers.append(Vector3(randf(), randf(), randf_range(0.4, 1.0)))
	# l'Égaré affiché dans la salle : le dernier choisi (Sheira au départ), même si Walker a la première case
	for i in HEROES.size():
		if HEROES[i].id == G.hero:
			hsel = i
	# premier monde pas encore terminé = diapositive proposée par défaut
	for i in WORLDS.size():
		if _unlocked(i):
			wsel = i
	wsel = mini(wsel, _first_unfinished())
	slide_x = wsel
	if "--frontgo" in args:
		G.intro_pending = "--frontnew" in args   # banc : lancement comme une nouvelle partie en Histoire
		_enter("launch")   # banc : lancement direct de la partie depuis le projecteur
	if G.skip_splash or "--frontintro" in args:
		G.skip_splash = false
		_enter("heroes")


## Web : QUITTER n'a pas de sens dans un navigateur ; à sa place, INSTALLER LE JEU (application web),
## proposé seulement quand le navigateur le permet (Chrome, Edge…) et que le jeu n'est pas déjà installé.
var install_ready := false
var _install_poll := 0.0


func _mlabel(it: Dictionary) -> String:
	return "INSTALLER LE JEU" if it.id == "quit" and OS.has_feature("web") else it.n


func _poll_install(d: float) -> void:
	if not OS.has_feature("web"):
		return
	_install_poll -= d
	if _install_poll <= 0.0:
		_install_poll = 1.0
		install_ready = bool(JavaScriptBridge.eval("window.__installPrompt ? 1 : 0", true))
		pass


func _install() -> void:
	# la fenêtre d'installation du navigateur (le geste du joueur est encore « frais »)
	JavaScriptBridge.eval("(function(){var p=window.__installPrompt;if(!p)return;p.prompt();p.userChoice.then(function(r){if(r.outcome==='accepted')window.__installPrompt=null;});})()", true)


func _page_activated() -> bool:
	# le navigateur laisse-t-il le son démarrer tout seul ? (contexte audio d'essai : « running » si oui)
	# ?gate dans l'adresse force l'écran d'attente (test)
	var r = JavaScriptBridge.eval("(function(){if(new URLSearchParams(location.search).has('gate'))return false;try{var A=window.AudioContext||window.webkitAudioContext;var c=new A();var ok=c.state==='running';c.close();return ok;}catch(e){return true;}})()", true)
	return r != null and bool(r)       # le pont JavaScript rend 0 / 1


func _go_game() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _first_unfinished() -> int:
	for i in WORLDS.size():
		if not G.world_done(WORLDS[i].id):
			return i
	return WORLDS.size() - 1


func _unlocked(i: int) -> bool:
	return i == 0 or G.world_done(WORLDS[i - 1].id) or G.world_done(WORLDS[i].id)      # déjà terminée : toujours ouverte


func _enter(s: String) -> void:
	state = s
	t = 0.0


# ------------------------------------------------------------------ boucle
func _process(d: float) -> void:
	t += d
	clock += d
	toast_t = maxf(0.0, toast_t - d)
	if music_wait >= 0.0:
		music_wait -= d
		if music_wait < 0.0:
			Audio.music("theme")
	_poll_install(d)
	_sel_sound()
	say_t = maxf(0.0, say_t - d)
	say_age += d
	film_t += d
	_conte_tick(d)
	if film_vid != null and booth != "film":
		_film_stop()
	buy_flash = maxf(0.0, buy_flash - d)
	if booth != "" and state != "heroes":
		booth = ""
	match state:
		"splash":
			fade = 0.0
			if t > 0.4:
				_load_sel_anims()
			if t > 4.2:
				_enter("title")
		"title":
			fade = 0.0
		"menu":
			fade = maxf(0.0, fade - d * 3.0)
			mt += d
			for i in embers.size():
				var e: Vector3 = embers[i]
				e.y = fmod(e.y - d * 0.05 * e.z + 1.0, 1.0)
				e.x = fmod(e.x + sin(clock * 0.7 + i) * d * 0.01 + 1.0, 1.0)
				embers[i] = e
		"heroes":
			fade = maxf(0.0, fade - d * 1.6)
			beam = minf(1.0, beam + d * 0.8)
			if booth == "film" and film_card < 0:
				zk = minf(1.0, zk + d * 1.6)      # film d'une bobine : on s'avance face à l'écran du Paladium
			else:
				zk = maxf(0.0, zk - d * 1.4)
		"to_worlds":
			zk = minf(1.0, zk + d * 1.2)
			# le projecteur « change de bobine » pendant le trajet : il s'éteint puis se rallume
			shutter = clampf(1.0 - absf(t - 0.45) / 0.3, 0.0, 1.0)
			if zk >= 1.0:
				_enter("worlds")
		"worlds":
			zk = 1.0
		"to_heroes":
			zk = maxf(0.0, zk - d * 1.4)
			shutter = clampf(1.0 - absf(t - 0.35) / 0.25, 0.0, 1.0)
			if zk <= 0.0:
				_enter("heroes")
		"launch":
			beam = 1.0 + t * 2.0
			fade = clampf((t - 0.35) / 0.5, 0.0, 1.0)
			if t > 0.95:
				# nouvelle partie en Histoire : la cinématique d'intro, puis directement l'Arène 01
				var intro: bool = G.intro_pending and G.mode == "story" and G.world_id == WORLDS[0].id
				G.intro_pending = false
				get_tree().change_scene_to_file("res://scenes/intro.tscn" if intro else "res://scenes/main.tscn")
				set_process(false)
	# le film glisse d'une vue à l'autre ; l'obturateur se ferme un instant au milieu du trajet
	var prev := slide_x
	slide_x = lerpf(slide_x, wsel, minf(1.0, d * 9.0))
	if absf(slide_x - wsel) < 0.002:
		slide_x = wsel
	if state == "worlds":
		var mid := absf(slide_x - roundf(slide_x))
		shutter = maxf(shutter - d * 4.0, clampf(mid * 2.4 - 0.2, 0.0, 0.85) if absf(prev - slide_x) > 0.0005 else 0.0)
	elif state == "heroes":
		shutter = maxf(0.0, shutter - d * 4.0)
	# la bande-annonce repart du début chaque fois qu'on revient sur Gravel
	if HEROES[hsel].id != intro_id:      # autre héros : sa vidéo repart du début, l'ancien son se tait
		intro_id = HEROES[hsel].id
		intro_t = 0.0
		intro_snd.stop()
	if state in ["heroes", "to_worlds"] and sel_anim.has(HEROES[hsel].id):
		if intro_t == 0.0 and intro_sfx.has(intro_id) and not _hero_locked(HEROES[hsel]) and not "--perf" in OS.get_cmdline_user_args():
			intro_snd.stream = intro_sfx[intro_id]
			intro_snd.play()
		intro_t += d
	else:
		intro_t = 0.0
		if intro_snd.playing and state in ["heroes", "title"]:
			intro_snd.stop()
	for i in dust.size():
		var p: Vector3 = dust[i]
		p.x = fmod(p.x + d * 0.03 * p.z, 1.0)
		p.y = fmod(p.y + d * 0.012 + sin(clock + i) * d * 0.01 + 1.0, 1.0)
		dust[i] = p
	# Échap lu directement au clavier (comme dans le menu pause)
	var esc := Input.is_key_pressed(KEY_ESCAPE)
	if esc and not esc_prev:
		_act("back")
	esc_prev = esc
	_bench()
	queue_redraw()
	slide_cv.queue_redraw()


# ------------------------------------------------------------------ entrées
func _input(ev: InputEvent) -> void:
	if sound_locked:
		if ev.is_pressed() and not ev.is_echo() and (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton or ev is InputEventScreenTouch):
			# premier geste : le son se débloque, le thème part ; on arrive (ou on reste) sur l'écran titre
			sound_locked = false
			music_wait = 0.25
			if state == "splash":
				_enter("title")
				t = 1.0
		return
	var a := _action(ev)
	var pad_press: bool = ev is InputEventJoypadButton and ev.pressed
	# menus : quand J1 joue à la manette, les autres manettes ne pilotent pas son menu
	# (sinon la 2e manette qui appuie sur START pour rejoindre lance HISTOIRE en solo)
	if state == "menu" and G.slots.size() > 0 and G.slots[0].dev >= 0 \
			and (ev is InputEventJoypadButton or ev is InputEventJoypadMotion) and G.dev_of(ev) != G.slots[0].dev:
		return
	# coop : au Paladium, seul J1 pilote ; une autre manette qui appuie sur un bouton rejoint l'équipe
	if (a != "" or pad_press) and state in ["heroes", "worlds"] and not (ev is InputEventMouse):
		var d := G.dev_of(ev)
		if G.coop_on and G.slots.size() > 0 and G.slots[0].dev == G.DEV_ANY:
			# écran titre passé à la souris : le premier périphérique qui agit ici devient celui de J1
			G.slots[0].dev = d
		if G.slots.size() > 0 and G.slots[0].dev != G.DEV_ANY and d != G.slots[0].dev:
			if G.dev_free(d) and pad_press:
				var i := G.join(d)
				if i >= 0:
					_toast(Txt.t("J%d rejoint l'équipe avec %s !") % [i + 1, Txt.t(G.hero_data(G.slots[i].hero).name)])
				elif G.join_error == "hero":
					_toast("Aucun Égaré libre : chaque joueur doit avoir le sien.")
			elif not G.dev_free(d) and a in ["left", "right"] and state == "heroes":
				_cycle_hero(d, 1 if a == "right" else -1)
			return
	if a != "":
		_act(a)
		return
	# souris : survol = sélection, clic gauche = valider, clic droit = retour
	if ev is InputEventMouse:
		mouse_at = (make_input_local(ev) as InputEventMouse).position
	if ev is InputEventMouseMotion:
		var h := _hit_at(mouse_at)
		if not h.is_empty() and h.hover.is_valid():
			h.hover.call()
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		_act("back")
		return
	if state == "menu" and ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_act("up")
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_act("down")
	# glisser à la souris ou au doigt, molette : change de diapositive
	if state != "worlds":
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if state in ["splash", "title"] or (state == "heroes" and conte != ""):
				_act("ok")
			elif not (state == "menu" and fade > 0.3) and not (state == "heroes" and fade > 0.5):
				var h := _hit_at(mouse_at)
				if not h.is_empty():
					h.click.call()
		elif state == "heroes" and ev is InputEventMouseButton and ev.pressed:
			if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
				_act("left")
			elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_act("right")
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_act("left")
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_act("right")
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				drag_from = ev.position.x
			elif drag_from >= 0.0:
				var dx: float = ev.position.x - drag_from
				drag_from = -1.0
				if dx < -40:
					_act("right")
				elif dx > 40:
					_act("left")
				elif absf(dx) < 6:
					var h := _hit_at(mouse_at)     # simple clic : flèche, écran, aide
					if not h.is_empty():
						h.click.call()
	elif ev is InputEventScreenDrag and absf(ev.relative.x) > 0.0:
		pass   # le doigt est géré comme la souris (émulation activée par défaut)


var last_dev := G.DEV_ANY


func _action(ev: InputEvent) -> String:
	if not (ev is InputEventMouse):
		last_dev = G.dev_of(ev)
	if ev is InputEventKey and ev.pressed:
		if ev.echo and not (ev.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]):
			return ""
		match ev.keycode:
			KEY_LEFT, KEY_Q, KEY_A: return "left"
			KEY_RIGHT, KEY_D: return "right"
			KEY_UP, KEY_Z, KEY_W: return "up"
			KEY_DOWN, KEY_S: return "down"
			KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_SPACE: return "ok"
			KEY_BACKSPACE, KEY_I: return "back"
			KEY_M: return "shop"
			KEY_F: return "films"
			KEY_T: return "outfit"
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_Y: return "shop"
			JOY_BUTTON_X: return "films"
			JOY_BUTTON_BACK: return "outfit"
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER: return "left"
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER: return "right"
			JOY_BUTTON_DPAD_UP: return "up"
			JOY_BUTTON_DPAD_DOWN: return "down"
			JOY_BUTTON_A, JOY_BUTTON_START: return "ok"
			JOY_BUTTON_B: return "back"
	elif ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_LEFT_X:
		if absf(ev.axis_value) < 0.3:
			stick_lock = false
		elif absf(ev.axis_value) > 0.6 and not stick_lock:
			stick_lock = true
			return "right" if ev.axis_value > 0 else "left"
	elif ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_LEFT_Y:
		if absf(ev.axis_value) < 0.3:
			stick_lock = false
		elif absf(ev.axis_value) > 0.6 and not stick_lock:
			stick_lock = true
			return "down" if ev.axis_value > 0 else "up"
	return ""


## Un seul son de sélection pour tout le hub : dès que quelque chose change à l'écran (menu, sous-menu, option, volume,
## Égaré, Strate, case de l'arbre, bobine, panneau, joueur de la coop), au clavier, à la manette ou à la souris.
const SEL_SCREEN := {"splash": "titre", "title": "titre", "to_heroes": "heroes", "to_worlds": "worlds"}
var sel_was = null              # dernier état connu (null : première image, sans son)
var sel_mute := false           # ce changement-ci a déjà son propre son
var sel_n := 0                  # changements que l'état ne montre pas (cartons d'un film)

func _sel_sound() -> void:
	var now := [SEL_SCREEN.get(state, state), msel, msub, hsel, wsel, booth, bsel, sel_n, G.slots.map(func(x): return x.hero)]
	if msub != "":
		now.append(ssel)
	if msub == "options":
		now.append_array([_options().map(func(o): return o[1]), G.music_vol, G.sfx_vol])
	if sel_was != null and now != sel_was and not sel_mute:
		Audio.cue("select", -3.0, 0.03)
	sel_was = now
	sel_mute = false


func _act(a: String) -> void:
	match state:
		"menu":
			if fade < 0.3:
				_menu_act(a)
		"splash":
			if a == "ok" and t > 0.6:
				_enter("title")
		"title":
			if a == "ok" and t > 1.0:
				# le périphérique qui lance la partie devient J1 ; les autres rejoindront avec OPTIONS / START
				G.slots = [{"dev": last_dev, "hero": G.hero, "bot": false}]
				_open_menu()
			elif a == "ok":
				t = 1.0       # passe la bande-annonce de rembobinage
		"heroes":
			if fade > 0.5:
				return
			if conte != "":
				_conte_act(a)
				return
			if booth != "":
				_booth_act(a)
				return
			match a:
				"shop", "films":
					_open_booth(a)
				"outfit":
					_swap_outfit()
				"left":
					hsel = (hsel + HEROES.size() - 1) % HEROES.size()
				"right":
					hsel = (hsel + 1) % HEROES.size()
				"up":
					hsel = (hsel + HEROES.size() - COLS) % HEROES.size()
				"down":
					hsel = (hsel + COLS) % HEROES.size()
				"back":
					_open_menu()
				"ok":
					if HEROES[hsel].id == "":
						_random_hero()
					elif _hero_locked(HEROES[hsel]):
						_toast(Txt.t("Verrouillé. %s.") % Txt.t(_lock_hint(HEROES[hsel])))
					elif not _hero_ready(HEROES[hsel].id):
						_toast(Txt.t("%s est arrivé, mais ses animations sont encore en tournage.") % Txt.t(HEROES[hsel].n))
					elif G.hero_taken(HEROES[hsel].id, 0):
						_toast(Txt.t("%s est déjà pris par un autre joueur.") % Txt.t(HEROES[hsel].n))
					else:
						G.hero = HEROES[hsel].id
						Audio.cue("hero_ok", -2.0, 0.0)      # perso choisi
						sel_mute = true
						if G.slots.size() > 0:
							G.slots[0].hero = G.hero
						if G.mode != "story":
							G.world_id = WORLDS[0].id      # arcade / boss rush : on part tout de suite
							_enter("launch")
						else:
							_enter("to_worlds")
		"worlds":
			match a:
				"left": wsel = maxi(0, wsel - 1)
				"right": wsel = mini(WORLDS.size() - 1, wsel + 1)
				"back": _enter("to_heroes")
				"ok":
					var w: Dictionary = WORLDS[wsel]
					if not _unlocked(wsel):
						_toast(Txt.t("Strate verrouillée : termine d'abord %s.") % Txt.t(_prev_name(wsel)))
					elif not w.get("ready", false):
						_toast(Txt.t("%s est encore en tournage. Bientôt sur l'écran !") % Txt.t(w.n))
					else:
						G.world_id = w.id
						_enter("launch")


# ------------------------------------------------------------------ 1b. menu principal
func _open_menu() -> void:
	_enter("menu")
	msub = ""
	toast_t = 0.0
	fade = 0.6
	msel = maxi(0, msel)


## Histoire terminée = toutes les Strates déjà tournées sont finies (Arcade et Boss Rush s'ouvrent)
func _story_done() -> bool:
	for w in WORLDS:
		if w.get("ready", false) and not G.world_done(w.id):
			return false
	return true


func _menu_off(it: Dictionary) -> bool:
	if it.id == "quit" and OS.has_feature("web"):
		return false      # INSTALLER LE JEU : le setup.exe est toujours proposé
	if it.get("unlock", false):
		return not (_story_done() or "--unlockall" in OS.get_cmdline_user_args())
	return it.get("off", false)


func _done_count() -> int:
	var n := 0
	for w in WORLDS:
		if G.world_done(w.id):
			n += 1
	return n


func _sub_off(it: Dictionary) -> bool:
	return it.get("off", false) or (it.id == "d3" and G.diff_max() < 3) or (it.id == "resume" and _done_count() == 0) or (it.id == "pwa" and not install_ready)


func _step(list: Array, i: int, dir: int, off: Callable) -> int:
	for k in list.size():
		i = (i + dir + list.size()) % list.size()
		if not off.call(list[i]):
			return i
	return i


func _menu_act(a: String) -> void:
	if msub in ["confirm_new", "confirm_quit"]:
		match a:
			"ok":
				if msub == "confirm_quit":
					get_tree().quit()
					return
				G.reset_progress()
				wsel = 0
				slide_x = 0.0
				_ask_diff()
			"back":
				msub = "story" if msub == "confirm_new" else ""
				mt = 1.0
		return
	if msub == "options":
		var n := _options().size()
		match a:
			"up": ssel = (ssel + n - 1) % n
			"down": ssel = (ssel + 1) % n
			"left":
				if not G.opt_step(_options()[ssel], -1):
					msub = ""
			"right":
				if not G.opt_step(_options()[ssel], 1):
					_toggle_option(ssel)
			"back": msub = ""
			"ok": _toggle_option(ssel)
		return
	if msub != "":
		var list: Array = SUB[msub]
		match a:
			"up": ssel = _step(list, ssel, -1, _sub_off)
			"down": ssel = _step(list, ssel, 1, _sub_off)
			"back", "left": msub = ""
			"ok":
				var it: Dictionary = list[ssel]
				if _sub_off(it):
					_toast({"pwa": "Ce navigateur ne propose pas l'application web (essaie Chrome ou Edge), ou elle est déjà installée."}.get(it.id, "Aucune partie à reprendre."))
				elif it.id == "pwa":
					_install()
					msub = ""
				elif it.id == "setup":
					# page itch.io dans un nouvel onglet : on y télécharge TheLastRewind-Setup.exe
					JavaScriptBridge.eval("window.open('%s','_blank')" % ITCH_URL, true)
					msub = ""
				elif it.id == "resume":
					_to_paladium(false)
				elif it.id == "new":
					if _done_count() > 0:
						msub = "confirm_new"
					else:
						_ask_diff()
				elif msub == "diff":
					G.diff = int(str(it.id).substr(1))
					G.save_options()
					Lecons.forget()          # nouvelle partie : les leçons reprennent au début
					_to_paladium(false)
					G.intro_pending = true
		return
	match a:
		"up": msel = _step(MENU, msel, -1, _menu_off)
		"down": msel = _step(MENU, msel, 1, _menu_off)
		"back":
			_enter("title")
			t = 1.0
		"ok", "right":
			var it: Dictionary = MENU[msel]
			if it.id in SUB:
				msub = it.id
				mt = 0.0
				ssel = _step(SUB[it.id], -1, 1, _sub_off)
			elif it.id == "coop" and a == "ok":
				G.mode = "story"
				_to_paladium(true)
			elif it.id in ["arcade", "rush", "training"] and a == "ok" and not _menu_off(it):
				G.mode = it.id
				_to_paladium(false)
			elif it.id == "options":
				msub = "options"
				mt = 0.0
				ssel = 0
			elif it.id == "quit" and a == "ok" and OS.has_feature("web"):
				msub = "install"      # choix : application web (PWA) ou installateur Windows
				mt = 0.0
				ssel = _step(SUB["install"], -1, 1, _sub_off)
			elif it.id == "quit" and a == "ok":
				msub = "confirm_quit"


## Nouvelle partie : on choisit d'abord la difficulté
func _ask_diff() -> void:
	msub = "diff"
	mt = 0.0
	ssel = mini(G.diff, G.diff_max())


## Vers le Paladium : solo (HISTOIRE) ou coop locale (les autres manettes / le clavier peuvent rejoindre)
func _to_paladium(coop: bool) -> void:
	G.intro_pending = false     # remis à vrai juste après, pour une NOUVELLE PARTIE en Histoire seulement
	if msub != "":
		G.mode = "story"     # HISTOIRE et COOP passent par un sous-menu ; ARCADE et BOSS RUSH non
	G.coop_on = coop
	if not coop and G.slots.size() > 1:
		G.slots = [G.slots[0]]
	_enter("heroes")
	fade = 1.0
	if coop:
		var n := 0
		for id in G.HEROES:
			if G.HEROES[id].ready:
				n += 1
		if n < 2:
			_toast("Coop locale : il faut un 2e Égaré jouable (chacun le sien).")
		else:
			_toast(Txt.t("Coop locale : une autre manette appuie sur %s pour rejoindre") % ("OPTIONS" if G.pad_ps() else "START"))
		G.intro_pending = true      # coop aussi : la cinématique d'ouverture avant l'Arène 01


## Case « au hasard » : la pellicule s'arrête sur un Égaré libre et jouable ; on valide s'il convient
func _random_hero() -> void:
	var l := []
	for i in HEROES.size():
		var id: String = HEROES[i].id
		if id != "" and _hero_ready(id) and not _hero_locked(HEROES[i]) and not G.hero_taken(id, 0):
			l.append(i)
	if not l.is_empty():
		hsel = l.pick_random()


## Coop : J2…J4 changent d'Égaré avec ← → sur leur manette, seulement parmi ceux qui sont libres et jouables
func _cycle_hero(dev: int, dir: int) -> void:
	for si in range(1, G.slots.size()):
		if G.slots[si].dev != dev:
			continue
		var ids: Array = []
		for h in HEROES:
			if h.id != "" and _hero_ready(h.id) and not _hero_locked(h) and not G.hero_taken(h.id, si):
				ids.append(h.id)
		if ids.size() <= 1:
			_toast(Txt.t("J%d : aucun autre Égaré libre pour l'instant.") % (si + 1))
			return
		var k := ids.find(G.slots[si].hero)
		G.slots[si].hero = ids[(k + dir + ids.size()) % ids.size()]
		_toast(Txt.t("J%d joue %s") % [si + 1, Txt.t(G.hero_data(G.slots[si].hero).name)])


func _hero_ready(id: String) -> bool:
	return G.HEROES.has(id) and (G.HEROES[id].ready or ("--hero=" + id) in OS.get_cmdline_user_args())


func _prev_name(i: int) -> String:
	if i == 0:
		return ""
	return WORLDS[i - 1].n if _unlocked(i - 1) else "la Strate précédente"


func _toast(s: String) -> void:
	toast = s
	toast_t = 2.4
	say_t = 0.0       # une seule bulle à la fois


# ------------------------------------------------------------------ caméra (zoom vers l'écran)
func _src(p: Vector2) -> Vector2:
	return Vector2((G.GAME_W - 1344.0 * BG_S) * 0.5, 0) + p * BG_S


func _screen_center() -> Vector2:
	var c := Vector2.ZERO
	for p in SCREEN_SRC:
		c += _src(p)
	return c / 4.0


func _cam() -> Transform2D:
	var e := zk * zk * (3.0 - 2.0 * zk)
	var z := lerpf(1.0, ZOOM_MAX, e)
	var c := _screen_center()
	var to := c.lerp(Vector2(320, 168), e)
	return Transform2D(0.0, Vector2(z, z), 0.0, to - c * z)


# ------------------------------------------------------------------ dessin principal
func _hit(r: Rect2, click: Callable, hover := Callable()) -> void:
	hits.append({"r": r, "click": click, "hover": hover})


func _hit_at(p: Vector2) -> Dictionary:
	for i in range(hits.size() - 1, -1, -1):      # le dernier dessiné est au-dessus
		if hits[i].r.has_point(p):
			return hits[i]
	return {}


func _draw() -> void:
	hits.clear()
	if state == "splash":
		_draw_splash()
		return
	if state == "title":
		_draw_title()
		return
	if state == "menu":
		_draw_menu()
		_draw_toast()
		if fade > 0.0:
			draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, fade))
		return
	var xf := _cam()
	draw_set_transform_matrix(xf)
	# la salle : un peu assombrie, la seule vraie lumière est le faisceau du projecteur
	draw_texture_rect(tex_bg, Rect2(_src(Vector2.ZERO), Vector2(1344, 752) * BG_S), false, Color(0.78, 0.74, 0.86))
	if G.mode == "story" and G.world_done("dore") and conte != "dore" and tex_cire:      # il ne sort du vestiaire qu'après la scène
		draw_texture_rect(tex_cire, Rect2(_src(Vector2(967, 452)), Vector2(tex_cire.get_size()) * BG_S), false, Color(0.88, 0.8, 0.84))
	_draw_beam()
	_draw_projection()
	if zk < 0.99 and conte == "":
		_draw_hero_in_room()
	draw_set_transform(Vector2.ZERO)
	# voile sombre sur les bords quand on est face à l'écran
	if zk > 0.0:
		_vignette(zk)
	if state == "heroes" and conte != "":
		_draw_conte()
	elif state in ["heroes", "to_worlds", "to_heroes"] and zk < 0.6:
		_draw_heroes_ui(1.0 - zk / 0.6)
		if state == "heroes" and booth != "":
			_draw_booth()
	elif state == "heroes" and booth == "film":
		_draw_booth()
	if state in ["worlds", "to_worlds", "launch"] and zk > 0.6:
		_draw_worlds_ui((zk - 0.6) / 0.4)
	if state == "heroes" and say_t > 0.0 and booth == "shop":
		_draw_marius_box(Rect2(334, 4, 234, 50), say, say_age, minf(1.0, say_t * 3.0) * (1.0 - zk))
	_draw_toast()
	if fade > 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, fade))


## Marius parle (à son comptoir) : sa boîte de dialogue remplace la bulle d'info
func _marius(s: String, dur := 3.6) -> void:
	if s != say or say_t <= 0.0:
		say_age = 0.0
	say = s
	say_t = dur
	toast_t = 0.0


## Boîte de dialogue de Marius : son buste détouré à gauche, sans cadre ni fond, qui déborde de la boîte ;
## seul le texte (nom en ambre, réplique qui s'écrit) a un fond. Pendant qu'il parle, il grossit très légèrement.
func _draw_marius_box(r: Rect2, txt: String, age: float, a: float, fs := 8) -> void:
	if a <= 0.01 or txt == "":
		return
	txt = Txt.t(txt)
	var sz := r.size.y + 8.0                        # le buste dépasse un peu de la boîte, en haut comme en bas
	var box := Rect2(r.position.x + sz * 0.72, r.position.y, r.size.x - sz * 0.72, r.size.y)
	_round_rect(box, Color(0.05, 0.03, 0.1, 0.92 * a), 4)
	draw_rect(box.grow(-0.5), Color(C_AMBER, 0.55 * a), false, 1.0)
	var n := mini(txt.length(), int(age * MARIUS_TYPE))
	if tex_marius_face:
		# il parle tant que la réplique s'écrit : léger grossissement (entrée et sortie adoucies) et petit sursaut de la voix
		var talk_end := float(txt.length()) / MARIUS_TYPE
		var talk := clampf(minf(age / 0.15, 1.0 - (age - talk_end) / 0.25), 0.0, 1.0)
		talk = talk * talk * (3.0 - 2.0 * talk)
		var k := 1.0 + 0.05 * talk + 0.012 * talk * sin(clock * 17.0)
		var foot := Vector2(r.position.x + sz * 0.5, r.end.y + 4.0)    # pivot : bas du buste
		var dr := Rect2(foot - Vector2(sz * 0.5, sz) * k, Vector2(sz, sz) * k)
		draw_texture_rect(tex_marius_face, dr, false, Color(1, 1, 1, a))
	var x := r.position.x + sz + 4.0
	var w := r.end.x - x - 6
	_spaced(Vector2(x, r.position.y + 12), "MARIUS · LE PROJECTIONNISTE", 6, Color(C_AMBER, a), 1.1)
	draw_multiline_string(f_txt, Vector2(x, r.position.y + 16 + fs), txt.substr(0, n), HORIZONTAL_ALIGNMENT_LEFT, w, Txt.fs(fs), 4, Color(C_TXT, a))


## Battement de l'écran (deux coups rapprochés), une fois la Cité Kairos tombée et tant que le Cœur bat
func _beat() -> float:
	if G.mode != "story" or not G.world_done("kairos") or G.world_done(G.LAST_WORLD):
		return 0.0
	var c := fmod(clock, 1.4)
	return maxf(exp(-c * 9.0), 0.7 * exp(-(c - 0.28) * 9.0) if c > 0.28 else 0.0)


func _conte_tick(d: float) -> void:
	if state != "heroes" or fade > 0.2 or zk > 0.02:
		return
	if not conte_seen:
		conte_seen = true
		conte = G.conte_next() if G.mode == "story" else ""
		conte_i = 0
		conte_t = 0.0
		if conte != "":
			toast_t = 0.0
	if conte == "":
		return
	conte_t += d
	if conte == "kairos" and conte_i == 1 and int(clock / 1.4) != _beat_n:
		_beat_n = int(clock / 1.4)
		if Audio._cues.has("wood_hit"):
			Audio.sfx(Audio._cues["wood_hit"][0], 0.45, 0.0)       # un cœur sourd, derrière la toile
	# il ne fait pas attendre : la suite vient toute seule
	if conte_vid == null and conte_t > Txt.t(CONTE[conte][conte_i]).length() / MARIUS_TYPE + 3.2:
		_conte_next()


func _conte_act(a: String) -> void:
	if a == "back" or conte_vid != null:
		_conte_end()
	elif a == "ok":
		if conte_t < Txt.t(CONTE[conte][conte_i]).length() / MARIUS_TYPE:
			conte_t = Txt.t(CONTE[conte][conte_i]).length() / MARIUS_TYPE + 0.01      # la phrase s'affiche d'un coup
		else:
			_conte_next()


func _conte_next() -> void:
	conte_i += 1
	conte_t = 0.0
	if conte_i < CONTE[conte].size():
		return
	conte_i -= 1
	var path := CONTE_VIDEO % conte
	var st: VideoStream = load(path) if ResourceLoader.exists(path) else null
	if st == null:
		_conte_end()
		return
	conte_vid = VideoStreamPlayer.new()
	conte_vid.bus = "Musique"
	conte_vid.expand = true
	conte_vid.size = Vector2(640, 360)
	conte_vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	conte_vid.stream = st
	conte_vid.finished.connect(_conte_end)
	add_child(conte_vid)
	conte_vid.play()
	Audio.stop_music(0.4)
	print("[conte] film %s" % path)


func _conte_end() -> void:
	conte = ""
	if conte_vid != null:
		conte_vid.queue_free()
		conte_vid = null
		Audio.music("theme", 0.8)


func _draw_conte() -> void:
	if conte_vid != null:
		return
	draw_rect(Rect2(0, 256, 640, 104), Color(0.02, 0.01, 0.05, 0.5))
	var age := conte_t
	_draw_marius_box(Rect2(84, 270, 470, 62), CONTE[conte][conte_i], age, minf(1.0, (conte_t + float(conte_i)) * 4.0), 12)
	_hints([[G.btn("ok"), "Suite", "ok"]], 500, 340, 1.0)


func _shrunk(path: String, h: int) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var t := G.load_texture(path)
	var img := t.get_image()
	if img == null:
		return t
	if img.is_compressed():
		img.decompress()
	var k := float(h) / img.get_height()
	if k < 1.0:
		img.resize(int(round(img.get_width() * k)), h, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


func _draw_toast() -> void:
	if toast_t > 0.0:
		var a := minf(1.0, toast_t * 3.0)
		var w := Txt.size(f_txt, toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 24
		var cx := 451.0 if booth in ["shop", "films"] and state == "heroes" else 320.0     # au-dessus du guichet
		var ty := 6.0 if booth in ["shop", "films"] and state == "heroes" else 300.0
		_round_rect(Rect2(cx - w / 2, ty, w, 18), Color(0.05, 0.03, 0.1, 0.9 * a), 4)
		_str(f_txt, Vector2(cx - w / 2, ty + 12), toast, 8, Color(C_TXT, a), HORIZONTAL_ALIGNMENT_CENTER, w)


func _quad() -> Array:
	var q := []
	for p in SCREEN_SRC:
		q.append(_src(p))
	return q


func _flicker() -> float:
	return 0.93 + 0.05 * sin(clock * 31.0) + 0.03 * sin(clock * 7.3) + (0.04 if fmod(clock, 2.7) < 0.05 else 0.0)


func _draw_beam() -> void:
	var b := clampf(beam, 0.0, 2.0) * (1.0 - shutter * 0.8) * _flicker()
	if b <= 0.01:
		return
	var lens := _src(LENS_SRC)
	var q := _quad()
	var pts := PackedVector2Array([lens, q[0], q[1], q[2], q[3]])
	var far := Color(C_BEAM, 0.07 * b)
	var cols := PackedColorArray([Color(C_BEAM, 0.42 * b), far, far, far, far])
	draw_polygon(pts, cols)
	# cœur du faisceau, plus serré
	var mid: Vector2 = (q[0] + q[3]) * 0.5
	var core := PackedVector2Array([lens, (q[0] as Vector2).lerp(mid, 0.45), (q[3] as Vector2).lerp(mid, 0.45)])
	draw_polygon(core, PackedColorArray([Color(C_BEAM, 0.3 * b), Color(C_BEAM, 0.04 * b), Color(C_BEAM, 0.04 * b)]))
	draw_circle(lens, 3.0, Color(1, 0.95, 0.8, 0.8 * minf(b, 1.0)))
	draw_circle(lens, 6.0, Color(1, 0.85, 0.6, 0.25 * minf(b, 1.0)))
	# poussière qui danse dans la lumière
	for p in dust:
		var u: float = p.x
		var v: float = p.y
		var a := lens.lerp((q[0] as Vector2).lerp(q[3], v), u)
		draw_circle(a, 0.5 + p.z * 0.4, Color(1, 0.93, 0.8, 0.35 * p.z * b * (1.0 - u * 0.6)))


## Projette la diapositive dans le quadrilatère de l'écran (grille déformée en bilinéaire)
func _draw_projection() -> void:
	var q := _quad()
	var b := clampf(beam, 0.0, 1.6) * (1.0 - shutter) * _flicker()
	var pulse := _beat()
	if pulse > 0.0:                    # après la Cité Kairos, l'écran bat comme un cœur
		b *= 1.0 + 0.4 * pulse
		var mid: Vector2 = (q[0] + q[1] + q[2] + q[3]) * 0.25
		for i in 4:
			q[i] = mid + (q[i] - mid) * (1.0 + 0.045 * pulse)
	var tint := Color(C_BEAM.r * b, C_BEAM.g * b, C_BEAM.b * b * 1.05, 1.0).lerp(Color(b, b, b), 0.45)
	# écran éteint : toile grise sous la lumière ambiante
	draw_colored_polygon(PackedVector2Array(q), Color(0.16, 0.13, 0.17))
	var tex := sv.get_texture()
	var n := 8
	for j in n:
		for i in n:
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			var v0 := float(j) / n
			var v1 := float(j + 1) / n
			var pts := PackedVector2Array([_bil(q, u0, v0), _bil(q, u1, v0), _bil(q, u1, v1), _bil(q, u0, v1)])
			var uvs := PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
			draw_primitive(pts, PackedColorArray([tint, tint, tint, tint]), uvs, tex)


func _bil(q: Array, u: float, v: float) -> Vector2:
	var top: Vector2 = q[0].lerp(q[1], u)
	var bot: Vector2 = q[3].lerp(q[2], u)
	return top.lerp(bot, v)


func _draw_hero_in_room() -> void:
	var h: Dictionary = HEROES[hsel]
	var feet := Vector2(338, 340)
	# flaque de lumière au sol et halo du projecteur sur l'Égaré
	for i in 6:
		var k := 1.0 - i / 6.0
		_ell(feet + Vector2(0, -1), 46.0 * k + 10, 9.0 * k + 3, Color(1, 0.8, 0.55, 0.045))
	_ell(feet, 34, 6, Color(0, 0, 0, 0.45))
	if sel_anim.has(h.id):
		_draw_sel_anim(h, feet)
	elif tex_art.has(h.id):
		var tx: Texture2D = tex_art[h.id]
		var hgt: float = h.art_h + sin(clock * 2.2) * 1.2
		var w := hgt * tx.get_width() / tx.get_height()
		draw_texture_rect(tx, Rect2(feet.x - w * 0.5, feet.y - hgt, w, hgt), false)
	else:
		# Égaré pas encore arrivé : silhouette d'ombre et point d'interrogation
		var pts := PackedVector2Array([feet + Vector2(-22, 0), feet + Vector2(-18, -90), feet + Vector2(-26, -120), feet + Vector2(-14, -160),
			feet + Vector2(0, -176), feet + Vector2(14, -160), feet + Vector2(26, -120), feet + Vector2(18, -90), feet + Vector2(22, 0)])
		draw_colored_polygon(pts, Color(0.03, 0.02, 0.06, 0.85))
		_str(f_title, feet + Vector2(-40, -80), "?", 56, Color(C_LAV, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 80)


## Vidéo d'entrée au choix du héros, dans sa tenue : la sienne (select_panel), sinon sa vidéo de victoire
func _sel_panel(h: Dictionary) -> void:
	sel_anim.erase(h.id)
	var dir := G.hero_dir(h.id)
	var jp := dir + "select_panel.json"
	if not FileAccess.file_exists(jp) and (h.id != "nyssa" or G.outfit(h.id) == 1):
		jp = dir + "victory_panel.json"
	if FileAccess.file_exists(jp):
		var m: Dictionary = G.load_json(jp)
		m["path"] = dir + m.file
		m["tex"] = null      # planche Basis : décodée pendant le logo (voir _process), pas avant le premier écran
		sel_anim[h.id] = m


## Change de tenue l'Égaré affiché : sa vidéo d'entrée, son portrait et sa diapositive suivent
func _swap_outfit() -> void:
	var h: Dictionary = HEROES[hsel]
	if h.id == "" or _hero_locked(h):
		return
	if not G.has_outfit(h.id):
		_toast(Txt.t("%s n'a qu'une tenue pour l'instant.") % Txt.t(h.n))
		return
	if not G.outfit_owned(h.id):
		_toast(Txt.t("Tenue 2 verrouillée. %s.") % Txt.t(" : ").join(_outfit_hint(h.id).map(func(o): return Txt.t(o))))
		return
	G.swap_outfit(h.id)
	_sel_panel(h)
	tex_port[h.id] = G.load_texture(G.hero_portrait(h.id))
	slide_idle.erase(h.id)
	intro_t = 0.0
	sel_n += 1


## Le héros joue sa vidéo d'entrée une fois, puis reste figé sur sa dernière pose (sa garde).
func _load_sel_anims() -> void:
	for id in sel_anim:
		if sel_anim[id].tex == null:
			sel_anim[id].tex = G.load_texture(sel_anim[id].path)
			return     # une planche par image : pas d'à-coup groupé


func _draw_sel_anim(h: Dictionary, feet: Vector2) -> void:
	var m: Dictionary = sel_anim[h.id]
	if m.tex == null:      # logo passé (retour de partie, banc) : on la charge maintenant
		m.tex = G.load_texture(m.path)
	var n: int = m.frames
	var ft: float = intro_t * float(m.fps)
	var fi := mini(int(ft), n - 1)
	var fw: float = m.w
	var fh: float = m.h
	var sc: float = h.art_h * SEL_H / fh
	var col: int = m.cols
	var fx: float = m.get("feet_x", 0.5)     # position du héros dans la largeur de la planche (le mur est à gauche)
	var fy: float = m.get("feet_y", 1.0)     # hauteur des pieds dans la planche (marge sous les traînées de balayage)
	var dst := Rect2(feet.x - fw * sc * fx, feet.y - fh * sc * fy, fw * sc, fh * sc)
	# Égaré verrouillé : sa silhouette seulement, posée devant une lueur
	var tint := Color(0.035, 0.02, 0.07) if _hero_locked(h) else Color.WHITE
	if tint != Color.WHITE:
		for i in 8:
			_ell(feet + Vector2(0, -h.art_h * 0.5), 88.0 - i * 9.0, h.art_h * 0.58 - i * 12.0, Color(0.42, 0.3, 0.72, 0.055))
	draw_texture_rect_region(m.tex, dst, Rect2((fi % col) * fw, (fi / col) * fh, fw, fh), tint)
	# fondu vers l'image suivante : la vidéo (12 i/s) paraît aussi fluide qu'à 60 i/s
	if fi < n - 1:
		var k: float = ft - float(fi)
		var nx := fi + 1
		draw_texture_rect_region(m.tex, dst, Rect2((nx % col) * fw, (nx / col) * fh, fw, fh), Color(tint, k))


func _vignette(k: float) -> void:
	var a := 0.55 * k
	var c0 := Color(0.02, 0.01, 0.05, a)
	var c1 := Color(0.02, 0.01, 0.05, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(110, 0), Vector2(110, 360), Vector2(0, 360)]), PackedColorArray([c0, c1, c1, c0]))
	draw_polygon(PackedVector2Array([Vector2(530, 0), Vector2(640, 0), Vector2(640, 360), Vector2(530, 360)]), PackedColorArray([c1, c0, c0, c1]))
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(640, 0), Vector2(640, 40), Vector2(0, 40)]), PackedColorArray([c0, c0, c1, c1]))
	draw_polygon(PackedVector2Array([Vector2(0, 300), Vector2(640, 300), Vector2(640, 360), Vector2(0, 360)]), PackedColorArray([c1, c1, c0, c0]))


# ------------------------------------------------------------------ 1. logo Volta Games
func _draw_splash() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("050308"))
	# néon : l'enseigne s'allume en grésillant, puis reste stable
	var on := 0.0
	var steps := [0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 0.3, 1.0]
	var st := int((t - 0.5) / 0.06)
	if t > 0.5:
		on = steps[st] if st < steps.size() else 1.0
	var out := clampf((4.2 - t) / 0.6, 0.0, 1.0)
	var c := Vector2(320, 172)
	# halo violet foncé au centre
	for i in 14:
		var r := 30.0 + i * 18.0
		draw_circle(c, r, Color(0.32, 0.08, 0.55, 0.035 * (on * 0.7 + 0.3 * minf(t, 1.0)) * out))
	# cadre en tubes néon (violet, coins magenta)
	var rect := Rect2(c.x - 84, c.y - 41, 168, 82)   # logo réduit : moins agrandi, donc moins pixelisé
	var glow := on * out
	for i in 5:
		var w := 1.0 + i * 2.2
		_neon_rect(rect, Color(C_VIOLET, 0.16 * glow / (i + 1)), w)
	_neon_rect(rect, Color(0.78, 0.6, 1.0, 0.95 * glow), 1.1)
	for k in [Vector2(rect.position.x, rect.position.y), Vector2(rect.end.x, rect.end.y)]:
		for i in 4:
			draw_circle(k, 2.0 + i * 2.5, Color(C_MAGENTA, 0.18 * glow / (i + 1)))
		draw_circle(k, 1.6, Color(1, 0.75, 1, glow))
	# logo blanc avec un halo néon violet
	var lw := 120.0
	var src := Rect2(43, 4, 210, 90)
	var lh := lw * src.size.y / src.size.x
	var lr := Rect2(c.x - lw / 2, c.y - lh / 2 - 4, lw, lh)
	var la := clampf((t - 0.9) / 0.5, 0.0, 1.0) * out
	for i in 16:
		var ang := TAU * i / 16.0
		for r in [1.6, 3.2]:
			draw_texture_rect_region(tex_logo, Rect2(lr.position + Vector2(cos(ang), sin(ang)) * r, lr.size), src, Color(0.62, 0.3, 1.0, 0.07 * la))
	draw_texture_rect_region(tex_logo, lr, src, Color(1, 1, 1, la))
	var pa := clampf((t - 1.8) / 0.6, 0.0, 1.0) * out
	_spaced_c(Vector2(320, c.y + 60), "PRÉSENTE", 7, Color(C_LAV, 0.8 * pa), 3.0)
	# lignes de balayage, très légères
	for y in range(0, 360, 3):
		draw_line(Vector2(0, y), Vector2(640, y), Color(0, 0, 0, 0.07), 1.0)


# ------------------------------------------------------------------ 1 bis. écran-titre : une vieille cassette qu'on rembobine
func _draw_title() -> void:
	var rew := clampf(1.0 - t / 1.0, 0.0, 1.0)     # 1 = bande en train de rembobiner, 0 = lecture
	draw_rect(Rect2(0, 0, 640, 360), Color("050308"))
	# illustration : léger travelling, déformée par la tête de lecture pendant le rembobinage
	var z := 1.04 + sin(clock * 0.18) * 0.012
	var sz := Vector2(640, 358) * z
	var org := Vector2(320, 179) - sz / 2 + Vector2(sin(clock * 0.13) * 4, 0)
	var bands := 24
	for i in bands:
		var v0 := float(i) / bands
		var jit := 0.0
		if rew > 0.0:
			jit = sin(i * 12.9 + clock * 40.0) * 18.0 * rew + (40.0 * rew if (i + int(clock * 30)) % 9 == 0 else 0.0)
		var src := Rect2(0, v0 * 752, 1344, 752.0 / bands)
		draw_texture_rect_region(tex_title, Rect2(org + Vector2(jit, v0 * sz.y), Vector2(sz.x, sz.y / bands + 0.5)), src, Color(0.72, 0.66, 0.82))
	# voile sombre en bas pour le titre
	draw_polygon(PackedVector2Array([Vector2(0, 170), Vector2(640, 170), Vector2(640, 360), Vector2(0, 360)]),
		PackedColorArray([Color(0.02, 0.01, 0.05, 0.0), Color(0.02, 0.01, 0.05, 0.0), Color(0.02, 0.01, 0.05, 0.96), Color(0.02, 0.01, 0.05, 0.96)]))
	draw_rect(Rect2(0, 0, 640, 360), Color(0.1, 0.02, 0.2, 0.18))
	# ombre douce derrière le titre
	var ta0 := clampf((t - 0.5) / 0.5, 0.0, 1.0)
	for i in 8:
		_ell(Vector2(320, 262), 250.0 - i * 22.0, 78.0 - i * 6.0, Color(0.02, 0.01, 0.05, 0.12 * ta0))
	# bruit de bande (traits blancs) pendant le rembobinage
	if rew > 0.0:
		for i in 7:
			var y := fmod(i * 53.0 + clock * 900.0 * (1 + i % 3), 360.0)
			draw_rect(Rect2(0, y, 640, 1.5 + (i % 2)), Color(1, 1, 1, 0.25 * rew))
	# ---- le titre
	var ta := clampf((t - 0.7) / 0.5, 0.0, 1.0)
	_draw_logo(Vector2(320, 262), ta, rew)
	# invite à appuyer, qui clignote doucement
	var pa := clampf((t - 1.6) / 0.4, 0.0, 1.0) * (0.55 + 0.45 * sin(clock * 3.2))
	var k: String = G.btn("ok") if G.pad() >= 0 else "Entrée"
	var label := "Clique ou appuie sur une touche" if sound_locked else "Appuie pour commencer"
	var kw := maxf(13.0, Txt.size(f_txt, k, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 8)
	var lw := Txt.size(f_txt, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	_hints([[k, label]], 320 - (kw + 5 + lw) / 2, 336, pa)
	# affichage du magnétoscope, en haut à gauche
	var osd := "REW" if rew > 0.0 else "PLAY"
	if rew > 0.0 or fmod(clock, 1.2) < 0.8 or t < 4.0:
		# flèches dessinées (pas de caractères ◀ ▶ : la police les affiche en case vide)
		for sh in [[Vector2(1, 1), Color(0, 0, 0, 0.6)], [Vector2.ZERO, Color(0.92, 0.95, 1.0, 0.95)]]:
			var o: Vector2 = sh[0]
			if rew > 0.0:
				G.draw_tri(self, Vector2(22, 22) + o, -1, 4.0, sh[1])
				G.draw_tri(self, Vector2(29, 22) + o, -1, 4.0, sh[1])
			else:
				G.draw_tri(self, Vector2(23, 22) + o, 1, 4.0, sh[1])
			Txt.draw(self, f_osd, Vector2(36, 26) + o, osd, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sh[1])
	var secs := maxf(0.0, t - 1.0)
	var tc := "00:%02d:%02d" % [int(secs / 60.0) % 60, int(secs) % 60] if rew == 0.0 else "--:--:--"
	Txt.draw(self, f_osd, Vector2(19, 41), tc, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0, 0, 0, 0.6))
	Txt.draw(self, f_osd, Vector2(18, 40), tc, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.92, 0.95, 1.0, 0.85))
	Txt.draw(self, f_osd, Vector2(560, 26), "SP", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.92, 0.95, 1.0, 0.85))
	# lignes de balayage
	for y in range(0, 360, 3):
		draw_line(Vector2(0, y), Vector2(640, y), Color(0, 0, 0, 0.08), 1.0)
	# fondu d'entrée depuis le logo
	if t < 0.25:
		draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, 1.0 - t / 0.25))


# ------------------------------------------------------------------ 1b. menu principal (dessin)
const MENU_Y := [96.0, 117.0, 136.0, 155.0, 174.0, 206.0, 220.0]
const MENU_ON := 18          # taille de la ligne choisie, puis des autres
const MENU_OFF := 12


func _draw_menu() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("050308"))
	# l'affiche de l'équipe, décalée à droite comme la jaquette de SoR4 ; léger travelling
	# l'affiche entière tient dans l'écran (personne n'est coupé à droite) ; le bas passe sous le voile du logo
	var z := 0.45
	var org := Vector2(30 + sin(clock * 0.11) * 2.5, 2)
	draw_texture_rect(tex_title, Rect2(org, Vector2(1344, 752) * z), false, Color(0.92, 0.88, 0.98))
	# braises qui montent
	for i in embers.size():
		var e: Vector3 = embers[i]
		var p := Vector2(e.x * 640, e.y * 380 - 10)
		var fl := 0.5 + 0.5 * sin(clock * 6.0 + i)
		draw_circle(p, 2.6 * e.z, Color(1.0, 0.45, 0.15, 0.10 * fl))
		draw_circle(p, 0.9 * e.z, Color(1.0, 0.78, 0.4, 0.75 * fl * e.z))
	# voile sombre à gauche pour le menu, et en bas pour le logo
	var dk := Color(0.02, 0.01, 0.05, 0.96)
	draw_rect(Rect2(0, 0, 112, 360), dk)
	draw_polygon(PackedVector2Array([Vector2(112, 0), Vector2(340, 0), Vector2(340, 360), Vector2(112, 360)]),
		PackedColorArray([dk, Color(dk, 0.0), Color(dk, 0.0), dk]))
	draw_polygon(PackedVector2Array([Vector2(0, 230), Vector2(640, 230), Vector2(640, 360), Vector2(0, 360)]),
		PackedColorArray([Color(0.02, 0.01, 0.05, 0.0), Color(0.02, 0.01, 0.05, 0.0), Color(0.02, 0.01, 0.05, 0.85), Color(0.02, 0.01, 0.05, 0.85)]))
	# logo, en bas à droite de l'affiche
	for i in 6:
		_ell(Vector2(452, 310), 150.0 - i * 20.0, 40.0 - i * 5.0, Color(0.02, 0.01, 0.05, 0.14))
	_base = Transform2D(0.0, Vector2(0.56, 0.56), 0.0, Vector2(452, 300))
	draw_set_transform_matrix(_base)
	_draw_logo(Vector2.ZERO, 1.0, 0.0)
	_base = Transform2D.IDENTITY
	draw_set_transform(Vector2.ZERO)
	# ---- la liste
	if msub in ["story", "diff", "options"]:
		_hit(Rect2(0, 0, 640, 360), func() -> void: msub = "")     # clic à côté : referme le sous-menu
	for i in MENU.size():
		var it: Dictionary = MENU[i]
		var y: float = MENU_Y[i]
		var small: bool = it.get("small", false)
		var off: bool = _menu_off(it)
		var on := i == msel
		var size := (9 if on else 7) if small else (MENU_ON if on else MENU_OFF)
		var col := C_TXT
		if off:
			col = Color(0.62, 0.58, 0.7, 0.42)
		elif on:
			col = Color("ffd166")
		var x := 24.0
		if on and not off:
			var pulse := 0.6 + 0.4 * sin(clock * 5.0)
			for k in 8:
				var ang := TAU * k / 8.0
				_slant(Vector2(x, y) + Vector2(cos(ang), sin(ang)) * 3.0, _mlabel(it), size, Color(1.0, 0.55, 0.1, 0.06 * pulse), false)
			draw_colored_polygon(PackedVector2Array([Vector2(8, y - size * 0.72), Vector2(13, y - size * 0.72), Vector2(11, y), Vector2(6, y)]), C_TEAL)
		_slant(Vector2(x, y), _mlabel(it), size, col, not off)
		if off and it.get("unlock", false) and msub == "":
			var wn := Txt.size(f_title, _mlabel(it), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 1.0
			_padlock(self, Vector2(x + wn + 9, y - size * 0.4), 0.25, Color(C_LAV_DIM, 0.8))
			_str(f_txt, Vector2(x + wn + 15, y - 2), "TERMINE L'HISTOIRE", 6, Color(C_LAV_DIM, 0.85))
		if not off and msub in ["", "story", "diff", "options"]:
			var hr := Rect2(0, y - (9 if small else 14), 70 + Txt.size(f_title, _mlabel(it), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, 12 if small else 17)
			var idx := i
			_hit(hr, func() -> void:
				if msub != "" and msel == idx:
					return
				msub = ""
				msel = idx
				_menu_act("ok"),
				func() -> void:
					if msub == "":
						msel = idx)
	# ---- sous-menu
	if msub in ["story", "diff", "install"]:
		_draw_submenu()
	elif msub == "options":
		_draw_options()
	_hints([[G.btn("ok") if G.pad() >= 0 else "Entrée", "Valider", "ok"], [G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Retour", "back"]], 24, 336, 1.0)
	_spaced(Vector2(24, 300), Txt.t("MODE HISTOIRE · STRATES %d/%d") % [_done_count(), WORLDS.size()], 5, Color(C_TEAL, 0.8), 1.4)
	if msub in ["confirm_new", "confirm_quit"]:
		_draw_menu_confirm()


func _draw_submenu() -> void:
	var list: Array = SUB[msub]
	var k := 1.0 - pow(1.0 - clampf(mt / 0.18, 0.0, 1.0), 3.0)
	var iy: float = MENU_Y[msel]
	var x0 := 24.0 + Txt.size(f_title, MENU[msel].n, HORIZONTAL_ALIGNMENT_LEFT, -1, MENU_ON).x + 34.0 - 16.0 * (1.0 - k)
	var r := Rect2(x0, iy - 32, 190, 26 + list.size() * 28)
	# panneau penché, liseré turquoise
	var sk := 10.0
	var pts := PackedVector2Array([r.position + Vector2(sk, 0), Vector2(r.end.x + sk, r.position.y), Vector2(r.end.x - sk, r.end.y), Vector2(r.position.x - sk, r.end.y)])
	draw_colored_polygon(pts, Color(0.04, 0.03, 0.09, 0.94 * k))
	pts.append(pts[0])
	draw_polyline(pts, Color(C_TEAL, 0.9 * k), 1.2, true)
	draw_line(Vector2(x0 - 22, iy - 6), Vector2(x0 - 6, iy - 6), Color(C_TEAL, k), 1.2)
	_hit(r.grow(10), func() -> void: pass)
	_spaced(Vector2(r.position.x + 12, r.position.y + 14), {"story": "HISTOIRE", "diff": "DIFFICULTÉ"}.get(msub, "INSTALLER"), 6, Color(C_TEAL, k), 1.6)
	var y := r.position.y + 33.0
	for i in list.size():
		var it: Dictionary = list[i]
		var off := _sub_off(it)
		var on := i == ssel
		var xx := r.position.x + 14.0 - (y - r.position.y) * 0.0
		if on and not off:
			draw_colored_polygon(PackedVector2Array([Vector2(xx - 6, y - 12), Vector2(r.end.x - 4, y - 12), Vector2(r.end.x - 8, y + 3), Vector2(xx - 10, y + 3)]), Color(C_TEAL, 0.22 * k))
			draw_rect(Rect2(xx - 9, y - 12, 2, 15), Color(C_TEAL, k))
		var col: Color = Color(0.62, 0.58, 0.7, 0.45 * k) if off else (Color("ffd166", k) if on else Color(C_TXT, k))
		var si := i
		_hit(Rect2(xx - 10, y - 13, r.size.x - 14, 26), func() -> void:
			ssel = si
			_menu_act("ok"),
			func() -> void:
				if not _sub_off(list[si]):
					ssel = si)
		_slant(Vector2(xx, y), _mlabel(it), 11, col, not off)
		_str(f_txt, Vector2(xx + 2, y + 11), _sub_info(it.id), 6, Color(C_LAV, (0.55 if off else 0.9) * k))
		y += 28.0


## OPTIONS : les mêmes réglages que dans le menu pause, valables ensuite en jeu
func _options() -> Array:
	return G.opt_rows()


func _toggle_option(i: int) -> void:
	G.opt_activate(_options()[i])


func _draw_options() -> void:
	var opts := _options()
	var k := 1.0 - pow(1.0 - clampf(mt / 0.18, 0.0, 1.0), 3.0)
	var iy: float = MENU_Y[msel]
	var step := minf(24.0, 236.0 / opts.size())
	var rh := 44 + opts.size() * step + 14
	var r := Rect2(150.0 - 16.0 * (1.0 - k), clampf(iy - 150.0, 12.0, 340.0 - rh), 258, rh)
	var sk := 10.0
	var pts := PackedVector2Array([r.position + Vector2(sk, 0), Vector2(r.end.x + sk, r.position.y), Vector2(r.end.x - sk, r.end.y), Vector2(r.position.x - sk, r.end.y)])
	draw_colored_polygon(pts, Color(0.04, 0.03, 0.09, 0.94 * k))
	pts.append(pts[0])
	draw_polyline(pts, Color(C_TEAL, 0.9 * k), 1.2, true)
	_hit(r.grow(10), func() -> void: pass)
	_spaced(Vector2(r.position.x + 12, r.position.y + 14), "OPTIONS", 6, Color(C_TEAL, k), 1.6)
	var x0 := r.position.x + 14.0
	var x1 := r.end.x - 16.0
	var y := r.position.y + 40.0
	for i in opts.size():
		var oi := i
		var row := Rect2(x0 - 6, y - 12, x1 - x0 + 12, 18)
		_hit(row, func() -> void:
			ssel = oi
			_toggle_option(oi),
			func() -> void: ssel = oi)
		if i == ssel:
			draw_rect(row, Color(C_TEAL, 0.18 * k))
			draw_rect(Rect2(row.position.x, row.position.y, 2, row.size.y), Color(C_TEAL, k))
		_str(f_txt, Vector2(x0, y), opts[i][0], 7, Color(C_TXT, k))
		G.draw_opt_value(self, f_txt, x1, y, opts[i], k, C_TEAL, C_TXT, C_LAV)
		y += step
	_str(f_txt, Vector2(x0, r.end.y - 8), "Réglages valables aussi en jeu (menu pause)", 6, Color(C_LAV, 0.8 * k))


func _sub_info(id: String) -> String:
	match id:
		"pwa":
			return "Depuis le navigateur, mises à jour automatiques" if install_ready else "Indisponible sur ce navigateur"
		"setup":
			return "Version Windows à télécharger sur itch.io"
		"resume":
			var n := _done_count()
			if n == 0:
				return "Aucune partie en cours"
			return Txt.t("%d Strate terminée · suite : %s" if n == 1 else "%d Strates terminées · suite : %s") % [n, Txt.t(WORLDS[_first_unfinished()].n)]
		"new":
			return "Repart des Ferrailles, progression effacée" if _done_count() > 0 else "Commence aux Ferrailles, en 2049"
		"d0", "d1", "d2", "d3":
			return "Termine l'histoire pour l'ouvrir" if _sub_off({"id": id}) else G.DIFF_TXT[int(id.substr(1))]
	return ""


func _draw_menu_confirm() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.02, 0.06, 0.6))
	var r := Rect2(200, 140, 240, 80)
	draw_rect(r, Color(0.05, 0.04, 0.09, 0.98))
	draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), G.C_DANGER)
	draw_rect(r, Color(G.C_DANGER, 0.6), false, 1.0)
	var q := "NOUVELLE PARTIE ?" if msub == "confirm_new" else "QUITTER LE JEU ?"
	var n := _done_count()
	var d := ("La Strate terminée sera effacée." if n == 1 else Txt.t("Les %d Strates terminées seront effacées.") % n) if msub == "confirm_new" else "À bientôt dans Ashes City."
	_slant(r.position + Vector2(18, 25), q, 12, C_TXT)
	_str(f_txt, r.position + Vector2(18, 43), d, 7, C_LAV)
	_hit(Rect2(0, 0, 640, 360), func() -> void: pass)     # la fenêtre bloque les clics derrière
	_hints([[G.btn("ok") if G.pad() >= 0 else "Entrée", "Oui", "ok", true], [G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Non", "back", true]], r.position.x + 18, r.position.y + 66, 1.0)


## Logo THE LAST REWIND centré sur c (écran titre ; réduit dans le menu via _base)
func _draw_logo(c: Vector2, ta: float, rew: float) -> void:
	var shake := Vector2(sin(clock * 37.0), 0) * (1.6 if fmod(clock, 3.1) < 0.12 else 0.0)
	_spaced_c(c + Vector2(0, -50), "THE  LAST", 14, Color(C_TXT, 0.92 * ta), 6.0)
	var big := 76
	var word := "REWIND"
	var w := Txt.size(f_title, word, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var p := c + Vector2(-w / 2 - 8, 18) + shake
	# lueur néon violette
	for i in 10:
		var ang := TAU * i / 10.0
		_slant(p + Vector2(cos(ang), sin(ang)) * 4.0, word, big, Color(C_VIOLET, 0.07 * ta), false)
	# aberration chromatique façon VHS
	var ab := 1.6 + rew * 6.0 + (3.0 if fmod(clock, 3.1) < 0.12 else 0.0)
	_slant(p + Vector2(-ab, 0), word, big, Color(0.2, 0.95, 0.95, 0.55 * ta), false)
	_slant(p + Vector2(ab, 0), word, big, Color(1.0, 0.2, 0.75, 0.55 * ta), false)
	_slant(p, word, big, Color(C_TXT, ta), false)
	# double flèche de rembobinage devant le mot
	var ax := p.x - 34.0
	for k in 2:
		var x0 := ax + k * 13.0
		draw_colored_polygon(PackedVector2Array([Vector2(x0, p.y - 30), Vector2(x0 + 13, p.y - 44), Vector2(x0 + 13, p.y - 16)]), Color(C_AMBER, ta))
	# sous-titre
	draw_line(c + Vector2(-150, 34), c + Vector2(-92, 34), Color(C_TEAL, 0.8 * ta), 1.0)
	draw_line(c + Vector2(92, 34), c + Vector2(150, 34), Color(C_TEAL, 0.8 * ta), 1.0)
	_spaced_c(c + Vector2(0, 38), "THE LOST OF ASHES CITY", 9, Color(C_TEAL, ta), 2.6)


## Coop : l'équipe déjà formée (J1…J4, chacun sur son périphérique) et l'invitation pour le suivant
func _draw_team(x: float, y: float, a: float) -> void:
	_spaced(Vector2(x, y - 9), "ÉQUIPE", 5, Color(C_TEAL, a), 1.3)
	for i in G.MAX_PLAYERS:
		var r := Rect2(x + 34 + i * 24, y - 16, 20, 11)
		var c: Color = G.PLAYER_COLORS[i]
		if i < G.slots.size():
			_round_rect(r, Color(c, a), 2)
			_str(f_txt, Vector2(r.position.x, r.end.y - 2.5), Txt.t("J%d") % (i + 1), 7, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			draw_rect(r, Color(c, 0.35 * a), false, 1.0)
			_str(f_txt, Vector2(r.position.x, r.end.y - 2.5), Txt.t("J%d") % (i + 1), 7, Color(c, 0.4 * a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var d := G.free_dev()
	if d >= 0:
		_str(f_txt, Vector2(x + 34 + 4 * 24 + 4, y - 7.5), "Autre manette : OPTIONS pour rejoindre" if G.pad_ps() else "Autre manette : START pour rejoindre", 6, Color(C_LAV, a * (0.6 + 0.4 * sin(clock * 3.0))))


## Coop : une carte par coéquipier (J2…J4) alignée à droite : portrait cadré à sa couleur, nom, étiquette
func _draw_mates(top_right: Vector2, a: float, hint: bool) -> void:
	var y := top_right.y
	for si in range(1, G.slots.size()):
		if G.slots[si].bot:
			continue
		var pc: Color = G.PLAYER_COLORS[si % G.PLAYER_COLORS.size()]
		var hid: String = G.slots[si].hero
		var pr := Rect2(top_right.x - 34, y, 34, 34)
		draw_rect(pr.grow(2), Color(0.02, 0.01, 0.05, 0.85 * a))
		draw_texture_rect(tex_port.get(hid, tex_port.nyssa), pr, false, Color(1, 1, 1, a))
		draw_rect(pr, Color(pc, a), false, 1.6)
		var tag := Rect2(pr.position.x - 1, pr.position.y - 5, 15, 9)
		draw_rect(tag, Color(pc, a))
		_str(f_txt, Vector2(tag.position.x, tag.end.y - 2), Txt.t("J%d") % (si + 1), 6, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
		_str(f_txt, Vector2(pr.position.x - 118, y + 16), G.hero_data(hid).name, 8, Color(C_TXT, a), HORIZONTAL_ALIGNMENT_RIGHT, 110)
		var sub := Txt.t("J%d  ←  →  changer") % (si + 1) if hint else Txt.t("J%d") % (si + 1)
		_str(f_txt, Vector2(pr.position.x - 118, y + 27), sub, 7, Color(pc, a), HORIZONTAL_ALIGNMENT_RIGHT, 110)
		y += 42


func _neon_rect(r: Rect2, c: Color, w: float) -> void:
	var cut := 10.0
	var pts := PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - cut),
		r.end - Vector2(cut, 0), Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y + cut), r.position + Vector2(cut, 0)])
	draw_polyline(pts, c, w, true)


# ------------------------------------------------------------------ 2. choix de l'Égaré (interface)
const COLS := 3


func _draw_heroes_ui(a: float) -> void:
	var h: Dictionary = HEROES[hsel]
	# panneau gauche penché, comme le menu pause
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(250, 0), Vector2(200, 360), Vector2(0, 360)]), Color(0.04, 0.03, 0.09, 0.78 * a))
	draw_line(Vector2(250, 0), Vector2(200, 360), Color(C_TEAL, 0.8 * a), 1.2)
	_spaced(Vector2(22, 29), "LE PALADIUM", 6, Color(C_TEAL, a), 2.0)
	_slant(Vector2(20, 47), "CHOISIS TON", 13, Color(C_TXT, a))
	_slant(Vector2(24 + Txt.size(f_title, "CHOISIS TON", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 47), "ÉGARÉ", 13, Color(C_AMBER, a))
	# bobines : un cadre de pellicule carré par Égaré, trois lignes de trois (sous le titre)
	var cols := COLS
	var cell := 43.0
	var gap := 10.0
	var x0 := 22.0
	var y0 := 60.0
	for i in HEROES.size():
		var r := Rect2(x0 + (i % cols) * (cell + gap), y0 + (i / cols) * (cell + gap), cell, cell)
		var selc := i == hsel
		draw_rect(r.grow(2), Color(0.02, 0.01, 0.05, 0.9 * a))
		for k in 5:
			draw_rect(Rect2(r.position.x + 3 + k * 8.2, r.position.y - 1.5, 3.4, 2), Color(C_LAV_DIM, 0.6 * a))
			draw_rect(Rect2(r.position.x + 3 + k * 8.2, r.end.y - 0.5, 3.4, 2), Color(C_LAV_DIM, 0.6 * a))
		var inner := r.grow(-2)
		if _hero_locked(HEROES[i]):
			# verrouillé : sa silhouette dans l'ombre, un cadenas dans le coin
			draw_texture_rect(tex_ombre[HEROES[i].id], inner, false, Color(1, 1, 1, a))
			var lc := inner.end - Vector2(8.5, 8.5)
			draw_circle(lc, 7.0, Color(0.04, 0.03, 0.08, 0.9 * a))
			draw_arc(lc, 7.0, 0, TAU, 20, Color(C_AMBER if selc else C_LAV_DIM, 0.9 * a), 1.0)
			_padlock(self, lc + Vector2(0, 0.5), 0.3, Color(C_AMBER if selc else C_LAV, a))
		elif HEROES[i].id != "":
			var ok := _hero_ready(HEROES[i].id)
			draw_texture_rect(tex_port[HEROES[i].id], inner, false, Color(1, 1, 1, a) if ok else Color(0.55, 0.5, 0.6, a))
			if not ok:
				# clap de cinéma : animations en tournage
				draw_rect(Rect2(inner.position.x, inner.end.y - 9, inner.size.x, 9), Color(0.05, 0.03, 0.1, 0.9 * a))
				for k in 6:
					draw_colored_polygon(PackedVector2Array([Vector2(inner.position.x + k * 6.6 + 1, inner.end.y - 9), Vector2(inner.position.x + k * 6.6 + 4.5, inner.end.y - 9),
						Vector2(inner.position.x + k * 6.6 + 2, inner.end.y), Vector2(inner.position.x + k * 6.6 - 1.5, inner.end.y)]), Color(C_AMBER, a))
		else:
			draw_rect(inner, Color(0.09, 0.06, 0.16, a))
			_str(f_title, Vector2(inner.position.x, inner.get_center().y + 7), "?", 18, Color(C_LAV_DIM, 0.8 * a), HORIZONTAL_ALIGNMENT_CENTER, inner.size.x)
		if not selc:
			draw_rect(inner, Color(0.02, 0.01, 0.05, 0.25 * a))     # les autres bobines un peu éteintes
		# paliers débloqués au comptoir de Marius : 1, 2 ou 3 petits éclats dans le coin haut droit
		if HEROES[i].id != "" and not _hero_locked(HEROES[i]):
			var rang: int = G.upgrade(HEROES[i].id).rang
			for k in rang:
				var ec := Vector2(inner.end.x - 4.5 - k * 7.0, inner.position.y + 5.0)
				draw_circle(ec, 4.2, Color(0.02, 0.01, 0.05, 0.75 * a))
				_eclat_icon(ec, 2.8, a)
		if a > 0.5:
			var hi := i
			_hit(r.grow(3), func() -> void:
				if hsel == hi:
					_act("ok")
				else:
					hsel = hi)
		if selc:
			# sélection : un simple trait sous la bobine
			draw_rect(Rect2(r.position.x - 2, r.end.y + 3.5, r.size.x + 4, 2), Color(C_TEAL, a))
		# coop : J2…J4 marquent leur Égaré d'un cadre à leur couleur et d'une étiquette
		for si in range(1, G.slots.size()):
			if G.slots[si].bot or G.slots[si].hero != HEROES[i].id:
				continue
			var pc: Color = G.PLAYER_COLORS[si % G.PLAYER_COLORS.size()]
			var rr := r.grow(1.5 + 2.0 * (si - 1))
			draw_rect(rr, Color(pc, a), false, 1.6)
			var tag := Rect2(rr.position.x - 1, rr.position.y - 5, 15, 9)
			draw_rect(tag, Color(pc, a))
			_str(f_txt, Vector2(tag.position.x, tag.end.y - 2), Txt.t("J%d") % (si + 1), 6, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
	# fiche de l'Égaré sélectionné, sous la pellicule
	var yn := 226.0
	if h.id != "":
		var hide: bool = _hero_locked(h) and h.get("secret", false)       # Égaré caché : ni nom ni histoire
		_slant(Vector2(22, yn), "? ? ?" if hide else h.n, 10, Color(C_TXT, a), false)
		_str(f_txt, Vector2(22, yn + 11), "Personne ne sait qui se cache là" if hide else h.origin, 6, Color(C_LAV, a))
		if not hide:
			_str(f_txt, Vector2(22, yn + 20), h.style, 6, Color(C_LAV_DIM, a))
		if _hero_locked(h):
			_para(22, yn + 28, 186, 13, Color(0.1, 0.08, 0.18, 0.95 * a))
			_padlock(self, Vector2(31, yn + 35), 0.3, Color(C_AMBER, a))
			_str(f_txt, Vector2(40, yn + 37), _lock_hint(h), 6, Color(C_AMBER, a))
		elif not _hero_ready(h.id):
			_para(22, yn + 33, 118, 13, Color(C_AMBER, a))
			_str(f_txt, Vector2(22, yn + 43), "ANIMATIONS EN TOURNAGE", 7, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, 118)
		else:
			var y := yn + 32
			for s in h.stats:
				_str(f_txt, Vector2(22, y), s[0], 6, Color(C_LAV, a))
				for k in 5:
					var c := C_AMBER if k < s[1] else Color(1, 1, 1, 0.14)
					_para(82 + k * 15, y - 5.5, 12, 5, Color(c, a * c.a))
				y += 9
			if G.has_outfit(h.id):      # deux pastilles : la tenue portée est pleine
				var own: bool = G.outfit_owned(h.id)
				_str(f_txt, Vector2(22, y + 4), Txt.t("TENUE %d") % (G.outfit(h.id) + 1), 6, Color(C_LAV, a))
				for k in (2 if own else 1):
					_para(82 + k * 15, y - 1.5, 12, 5, Color(C_TEAL, a) if k == G.outfit(h.id) else Color(1, 1, 1, 0.14 * a))
				if own:
					_hints([["SELECT" if G.pad() >= 0 else "T", "Changer de tenue", "outfit"]], 118, y + 4, a)
				else:
					# à gagner : un cadenas, et ce qu'il faut faire
					_padlock(self, Vector2(103, y + 0.5), 0.3, Color(C_AMBER, a))
					var oh := _outfit_hint(h.id)
					_str(f_txt, Vector2(112, y + 4), oh[0], 6, Color(C_AMBER, a))
					_str(f_txt, Vector2(22, y + 14), oh[1], 6, Color(C_LAV, a))
	else:
		_slant(Vector2(22, yn), "AU HASARD", 10, Color(C_LAV_DIM, a), false)
		_str(f_txt, Vector2(22, yn + 11), "La bobine tourne et s'arrête sur l'un d'eux.", 6, Color(C_LAV, a))
		_str(f_txt, Vector2(22, yn + 20), "Seuls les Égarés libérés sont dans la bobine.", 6, Color(C_LAV_DIM, a))
	_draw_team(22, 333, a)
	_draw_mates(Vector2(620, 44), a, true)
	_hints([["← → ↑ ↓", "Choisir", "right"], [G.btn("ok"), "Valider", "ok"], [G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Retour", "back"]], 12, 349, a)
	if booth == "":
		_hints([[_kshop(), "Comptoir du projectionniste", "shop"], [_kfilms(), "Films", "films"]], 430, 349, a)
	# poche d'Éclats, en haut à droite
	_eclat_icon(Vector2(560, 24), 5.0, a)
	_str(f_title, Vector2(570, 29), Txt.t("%d ÉCLATS") % G.bank, 9, Color(C_AMBER, a))


# ------------------------------------------------------------------ 3. choix du monde (interface autour de l'écran)
func _draw_worlds_ui(a: float) -> void:
	_spaced(Vector2(22, 24), "LE PROJECTEUR", 6, Color(C_TEAL, a), 2.0)
	_slant(Vector2(20, 42), "CHOISIS TA STRATE", 13, Color(C_TXT, a))
	# l'Égaré choisi, en petit
	draw_texture_rect(tex_port.get(G.hero, tex_port.nyssa), Rect2(586, 14, 34, 34), false, Color(1, 1, 1, a))
	draw_rect(Rect2(586, 14, 34, 34), Color(C_TEAL, a), false, 1.0)
	_str(f_txt, Vector2(470, 30), G.hero_data().name, 8, Color(C_TXT, a), HORIZONTAL_ALIGNMENT_RIGHT, 110)
	_str(f_txt, Vector2(470, 41), "J1", 7, Color(C_TEAL, a), HORIZONTAL_ALIGNMENT_RIGHT, 110)
	_draw_mates(Vector2(620, 62), a, false)
	# flèches néon de part et d'autre de l'écran
	var pulse := 0.75 + 0.25 * sin(clock * 4.0)
	if a > 0.5:
		_hit(Rect2(110, 60, 420, 240), func() -> void: _act("ok"))      # l'écran : lancer
	if wsel > 0:
		_arrow(Vector2(66, 172), -1, Color(C_TEAL, a * pulse))
		_hit(Rect2(36, 132, 64, 80), func() -> void: _act("left"))
	if wsel < WORLDS.size() - 1:
		_arrow(Vector2(574, 172), 1, Color(C_TEAL, a * pulse))
		_hit(Rect2(540, 132, 64, 80), func() -> void: _act("right"))
	# repères des bobines : rond plein = déverrouillée, cadenas = verrouillée
	var n := WORLDS.size()
	var x0 := 320.0 - (n - 1) * 9.0
	for i in n:
		var p := Vector2(x0 + i * 18, 322)
		if _unlocked(i):
			draw_circle(p, 3.5 if i == wsel else 2.5, Color(C_AMBER if i == wsel else C_LAV, a))
		else:
			_padlock(self, p, 0.3, Color(C_LAV_DIM if i != wsel else C_TXT, a))
		if i == wsel:
			draw_arc(p, 6.0, 0, TAU, 20, Color(C_TEAL, a), 1.0)
	_hints([["← →" if G.pad() < 0 else "L1 R1", "Changer de bobine"], [G.btn("ok"), "Lancer", "ok"], [G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Retour", "back"]], 186, 346, a)


func _arrow(p: Vector2, dir: float, c: Color) -> void:
	for i in 3:
		var w := 1.5 + i * 2.5
		var cc := Color(c, c.a * (0.9 if i == 0 else 0.15))
		draw_polyline(PackedVector2Array([p + Vector2(-6 * dir, -14), p + Vector2(6 * dir, 0), p + Vector2(-6 * dir, 14)]), cc, w, true)


# ------------------------------------------------------------------ la diapositive projetée (dans sa SubViewport)
func _draw_slide() -> void:
	var cv := slide_cv
	cv.draw_rect(Rect2(0, 0, SLIDE_W, SLIDE_H), Color(0.02, 0.015, 0.03))
	if film_vid != null:
		return        # film d'une bobine en cours : la vidéo occupe l'écran
	if state in ["heroes", "to_heroes"] or (state == "to_worlds" and t < 0.45):
		_slide_hero(cv, HEROES[hsel])
	else:
		var step := float(SLIDE_W + SLIDE_GAP)
		for i in WORLDS.size():
			var ox := (i - slide_x) * step
			if absf(ox) < step:
				cv.draw_set_transform(Vector2(ox, 0))
				_slide_world(cv, i)
				cv.draw_set_transform(Vector2.ZERO)
		# perforations de la pellicule dans la bande noire
	_film_grain(cv)


func _slide_hero(cv: Node2D, h: Dictionary) -> void:
	if h.id != "" and (_hero_locked(h) or not G.HEROES.has(h.id)):
		_slide_static(cv)
		var hide: bool = _hero_locked(h) and h.get("secret", false)
		var pt: Texture2D = tex_ombre[h.id] if _hero_locked(h) else tex_port[h.id]
		var pr := Rect2(SLIDE_W / 2.0 - 110, 70, 220, 220)
		cv.draw_texture_rect(pt, pr, false)
		cv.draw_rect(pr, Color(C_LAV_DIM, 0.8), false, 3.0)
		if _hero_locked(h):
			cv.draw_circle(Vector2(SLIDE_W / 2.0, pr.end.y), 30, Color(0.04, 0.03, 0.08))
			_padlock(cv, Vector2(SLIDE_W / 2.0, pr.end.y + 4), 1.3, Color(C_AMBER, 0.95))
		_cstr(cv, f_txt, Vector2(0, 380), "ÉGARÉ INCONNU" if hide else Txt.t(h.origin).to_upper(), 20, Color(C_AMBER, 0.95))
		_cstr(cv, f_title, Vector2(0, 438), "? ? ?" if hide else h.n, 42, C_TXT)
		_cstr(cv, f_txt, Vector2(0, 482), _lock_hint(h) if _hero_locked(h) else "Bientôt dans Ashes City", 22, Color(C_LAV, 0.9))
		return
	if h.id == "":
		_slide_static(cv)
		_cstr(cv, f_title, Vector2(0, 300), "?", 150, Color(C_LAV, 0.5))
		_cstr(cv, f_txt, Vector2(0, 380), "AU HASARD", 28, Color(C_LAV, 0.8))
		return
	if tex_banner.has(h.id):
		# bannière peinte de son époque d'origine : le héros est dans le tiers gauche, on cadre à gauche
		var bt: Texture2D = tex_banner[h.id]
		var bs := float(SLIDE_H) / bt.get_height()
		var bz := Vector2(bt.get_width(), bt.get_height()) * bs
		cv.draw_texture_rect(bt, Rect2(Vector2(-(bz.x - SLIDE_W) * 0.2, 0), bz), false)
		_band(cv, 400)
		_cstr(cv, f_txt, Vector2(0, 452), "ÉPOQUE D'ORIGINE", 22, Color(C_AMBER, 0.95))
		_cstr(cv, f_title, Vector2(0, 506), h.n, 44, C_TXT)
		return
	if h.id == "gravel":
		_slide_jungle(cv, h)
		return
	if h.id == "wu":
		_slide_dojo(cv, h)
		return
	if h.id != "nyssa":
		_slide_plain(cv, h)
		return
	# l'époque de Nyssa : le royaume des sables, au soleil couchant
	var sky := [Color("3a1440"), Color("a8402c"), Color("f2a24a")]
	cv.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(SLIDE_W, 0), Vector2(SLIDE_W, 330), Vector2(0, 330)]),
		PackedColorArray([sky[0], sky[0], sky[2], sky[2]]))
	cv.draw_circle(Vector2(520, 300), 90, Color("ffd38a"))
	cv.draw_circle(Vector2(520, 300), 120, Color(1, 0.85, 0.5, 0.18))
	# palais à coupoles en contre-jour
	var pal := Color("4a1e2e")
	for b in [[90, 60, 120], [170, 40, 170], [230, 70, 110], [320, 30, 150], [600, 50, 100], [660, 36, 140]]:
		cv.draw_rect(Rect2(b[0], 330 - b[2], b[1], b[2]), pal)
		cv.draw_circle(Vector2(b[0] + b[1] / 2.0, 330 - b[2]), b[1] / 2.0, pal)
		cv.draw_rect(Rect2(b[0] + b[1] / 2.0 - 2, 330 - b[2] - b[1] / 2.0 - 22, 4, 22), pal)
	# dunes
	var dunes := [[330, Color("c9772f"), 18.0, 0.010], [380, Color("a85a28"), 26.0, 0.007], [450, Color("7a3a22"), 30.0, 0.005]]
	for dn in dunes:
		var pts := PackedVector2Array()
		for x in range(0, SLIDE_W + 16, 16):
			pts.append(Vector2(x, dn[0] + sin(x * dn[3] + dn[0]) * dn[2]))
		pts.append(Vector2(SLIDE_W, SLIDE_H))
		pts.append(Vector2(0, SLIDE_H))
		cv.draw_colored_polygon(pts, dn[1])
	_band(cv, 400)
	_cstr(cv, f_txt, Vector2(0, 452), "ÉPOQUE D'ORIGINE", 22, Color(C_AMBER, 0.95))
	_cstr(cv, f_title, Vector2(0, 506), h.n, 44, C_TXT)


## Égaré sans bannière peinte : ses couleurs, et l'Égaré en pied tiré de sa planche
func _slide_plain(cv: Node2D, h: Dictionary) -> void:
	var c: Color = G.hero_data(h.id).color
	var top := c.darkened(0.88)
	var low := c.darkened(0.45)
	cv.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(SLIDE_W, 0), Vector2(SLIDE_W, SLIDE_H), Vector2(0, SLIDE_H)]), PackedColorArray([top, top, low, low]))
	for i in 9:
		cv.draw_colored_polygon(PackedVector2Array([Vector2(i * 110.0 - 60.0, 0), Vector2(i * 110.0 - 20.0, 0), Vector2(i * 110.0 - 160.0, SLIDE_H), Vector2(i * 110.0 - 200.0, SLIDE_H)]), Color(c, 0.07))
	if not slide_idle.has(h.id):
		slide_idle[h.id] = JSON.parse_string(FileAccess.get_file_as_string(G.hero_dir(h.id) + h.id + ".json")).anims.idle
		slide_idle[h.id]["tex"] = G.load_texture(G.hero_dir(h.id) + slide_idle[h.id].file)     # gardée : sinon libérée avant l'affichage
	var a: Dictionary = slide_idle[h.id]
	var tx: Texture2D = a.tex
	var src := Rect2(Vector2.ZERO, Vector2(a.w, a.h) * float(a.get("res", 1)))
	if a.has("t"):      # planche rognée : la première pose a son propre rectangle
		src = Rect2(a.t[0], a.t[1], a.t[2], a.t[3])
	var k := minf(372.0 / src.size.y, SLIDE_W * 0.9 / src.size.x)
	cv.draw_texture_rect_region(tx, Rect2(Vector2(SLIDE_W * 0.5 - src.size.x * k * 0.5, 404 - src.size.y * k), src.size * k), src)
	_band(cv, 400)
	_cstr(cv, f_txt, Vector2(0, 452), "ÉPOQUE D'ORIGINE", 22, Color(C_AMBER, 0.95))
	_cstr(cv, f_title, Vector2(0, 506), h.n, 44, C_TXT)


## L'époque du maître Wu : un tournoi clandestin dans un entrepôt de Hong Kong, 1974
func _slide_dojo(cv: Node2D, h: Dictionary) -> void:
	var top := Color("12060a")
	var low := Color("4a1210")
	cv.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(SLIDE_W, 0), Vector2(SLIDE_W, 340), Vector2(0, 340)]),
		PackedColorArray([top, top, low, low]))
	# poutres de l'entrepôt
	for x in range(-40, SLIDE_W + 40, 130):
		cv.draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 26, 0), Vector2(x + 60, 120), Vector2(x + 44, 120)]), Color("1e0b0c"))
	cv.draw_rect(Rect2(0, 110, SLIDE_W, 14), Color("1e0b0c"))
	# lanternes rouges qui se balancent
	for i in 7:
		var lx := 60.0 + i * 108.0 + sin(clock * 1.3 + i) * 4.0
		var ly := 150.0 + (i % 2) * 26.0
		cv.draw_line(Vector2(lx, 124), Vector2(lx, ly - 22), Color("2a1010"), 2.0)
		cv.draw_circle(Vector2(lx, ly), 60, Color(1, 0.3, 0.15, 0.06))
		cv.draw_circle(Vector2(lx, ly), 30, Color(1, 0.35, 0.2, 0.12))
		cv.draw_rect(Rect2(lx - 16, ly - 22, 32, 44), Color("c8281e"))
		cv.draw_rect(Rect2(lx - 16, ly - 22, 32, 44).grow(-4), Color("e8462c"))
		cv.draw_rect(Rect2(lx - 10, ly - 26, 20, 5), Color("e8b04a"))
		cv.draw_rect(Rect2(lx - 10, ly + 21, 20, 5), Color("e8b04a"))
	# foule en contre-jour autour du ring
	for i in 30:
		var cx := float(i) * 27.0 + (i % 3) * 5.0
		var cy := 318.0 + (i % 4) * 6.0
		cv.draw_circle(Vector2(cx, cy - 26), 11, Color("0c0406"))
		cv.draw_rect(Rect2(cx - 13, cy - 16, 26, 40), Color("0c0406"))
	# ring : plancher et cordes
	cv.draw_colored_polygon(PackedVector2Array([Vector2(60, 340), Vector2(708, 340), Vector2(768, 400), Vector2(0, 400)]), Color("6b3a1e"))
	for k in 3:
		var ry := 300.0 + k * 14.0
		cv.draw_line(Vector2(40, ry), Vector2(728, ry), Color(0.85, 0.2, 0.15, 0.9), 3.0)
	cv.draw_rect(Rect2(36, 286, 10, 60), Color("e8b04a"))
	cv.draw_rect(Rect2(722, 286, 10, 60), Color("e8b04a"))
	_band(cv, 400)
	_cstr(cv, f_txt, Vector2(0, 452), "ÉPOQUE D'ORIGINE", 22, Color(C_AMBER, 0.95))
	_cstr(cv, f_title, Vector2(0, 506), h.n, 44, C_TXT)


## L'époque du Sergent Gravel : jungle de 1985, brume chaude, hélicoptère au loin
func _slide_jungle(cv: Node2D, h: Dictionary) -> void:
	var top := Color("1c2a1a")
	var hor := Color("d98a3a")
	cv.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(SLIDE_W, 0), Vector2(SLIDE_W, 330), Vector2(0, 330)]),
		PackedColorArray([top, top, hor, hor]))
	cv.draw_circle(Vector2(240, 290), 70, Color("ffcf7a"))
	cv.draw_circle(Vector2(240, 290), 110, Color(1, 0.8, 0.45, 0.15))
	# hélicoptère en contre-jour
	var hc := Color("1a1410")
	var hp := Vector2(560, 120)
	cv.draw_colored_polygon(PackedVector2Array([hp + Vector2(-40, -6), hp + Vector2(20, -12), hp + Vector2(34, 4), hp + Vector2(-30, 10)]), hc)
	cv.draw_line(hp + Vector2(-30, 0), hp + Vector2(-90, -6), hc, 6.0)
	cv.draw_line(hp + Vector2(-70, -26), hp + Vector2(60, -22), hc, 3.0)
	cv.draw_line(hp + Vector2(-20, 12), hp + Vector2(26, 12), hc, 3.0)
	# canopée : trois plans de végétation
	var layers := [[300, Color("2e4a24"), 26.0, 0.03], [360, Color("223a1c"), 34.0, 0.022], [430, Color("142812"), 40.0, 0.015]]
	for ly in layers:
		var pts := PackedVector2Array()
		for x in range(0, SLIDE_W + 12, 12):
			pts.append(Vector2(x, ly[0] - absf(sin(x * ly[3] + ly[0])) * ly[2] - absf(sin(x * ly[3] * 2.7)) * ly[2] * 0.4))
		pts.append(Vector2(SLIDE_W, SLIDE_H))
		pts.append(Vector2(0, SLIDE_H))
		cv.draw_colored_polygon(pts, ly[1])
	# palmiers
	for px in [90.0, 650.0]:
		var base := Vector2(px, 430)
		var tip := base + Vector2(18, -210)
		cv.draw_line(base, tip, Color("142812"), 10.0)
		for k in 6:
			var ang := -PI + k * PI / 5.0
			cv.draw_line(tip, tip + Vector2(cos(ang) * 90, sin(ang) * 30 + 30), Color("142812"), 8.0)
	_band(cv, 400)
	_cstr(cv, f_txt, Vector2(0, 452), "ÉPOQUE D'ORIGINE · JUNGLE 1985", 22, Color(C_AMBER, 0.95))
	_cstr(cv, f_title, Vector2(0, 506), h.n, 44, C_TXT)


func _slide_world(cv: Node2D, i: int) -> void:
	var w: Dictionary = WORLDS[i]
	if not _unlocked(i):
		# Strate verrouillée : son affiche en gris, un cadenas par-dessus, et ce qu'il faut finir pour l'ouvrir
		if tex_worlds.has(w.id + "_gris") or tex_worlds.has(w.id):
			var lt: Texture2D = tex_worlds.get(w.id + "_gris", tex_worlds.get(w.id))
			var ls := maxf(float(SLIDE_W) / lt.get_width(), float(SLIDE_H) / lt.get_height())
			var lz := Vector2(lt.get_width(), lt.get_height()) * ls
			cv.draw_texture_rect(lt, Rect2(Vector2((SLIDE_W - lz.x) / 2, (SLIDE_H - lz.y) / 2), lz), false)
			cv.draw_rect(Rect2(0, 0, SLIDE_W, SLIDE_H), Color(0.08, 0.07, 0.1, 0.45))
		else:
			_slide_static(cv)
		cv.draw_circle(Vector2(SLIDE_W / 2.0, 200), 74, Color(0.04, 0.03, 0.08, 0.85))
		_padlock(cv, Vector2(SLIDE_W / 2.0, 214), 3.2, Color(C_AMBER, 0.95))
		_band(cv, 380)
		_cstr(cv, f_txt, Vector2(0, 430), Txt.t("STRATE %d  ·  VERROUILLÉE") % (i + 1), 22, Color(C_LAV, 0.95))
		_cstr(cv, f_title, Vector2(0, 502), w.n, 44 if w.n.length() < 16 else 38, Color(0.62, 0.6, 0.66))
		_cstr(cv, f_txt, Vector2(0, 540), Txt.t("Termine %s pour la projeter.") % Txt.t(_prev_name(i)), 20, Color(C_LAV, 0.9))
		return
	if tex_worlds.has(w.id):
		var tx: Texture2D = tex_worlds[w.id]
		var sc := maxf(float(SLIDE_W) / tx.get_width(), float(SLIDE_H) / tx.get_height())
		var sz := Vector2(tx.get_width(), tx.get_height()) * sc
		cv.draw_texture_rect(tx, Rect2(Vector2((SLIDE_W - sz.x) / 2, (SLIDE_H - sz.y) / 2), sz), false)
	else:
		_slide_palette(cv, w)
	_band(cv, 380)
	_cstr(cv, f_txt, Vector2(0, 430), Txt.t("STRATE %d  ·  %s") % [i + 1, Txt.t(w.era)], 22, Color(w.pal[0].lerp(C_TXT, 0.3), 1.0))
	_cstr(cv, f_title, Vector2(0, 502), w.n, 44 if w.n.length() < 16 else 38, C_TXT)
	_cstr(cv, f_txt, Vector2(0, 540), Txt.t("Faction : ") + Txt.t(w.faction), 20, Color(C_LAV, 0.9))
	var rec: int = G.record(w.id)
	if rec > 0:         # meilleur score de la Strate, à la difficulté choisie
		_cstr(cv, f_txt, Vector2(0, 566), Txt.t("Record (%s) : %d") % [Txt.t(G.DIFFS[G.diff]).to_lower(), rec], 18, Color(C_AMBER, 0.9))
	if G.world_done(w.id):
		_stamp(cv, Vector2(600, 80), "TERMINÉE", C_TEAL)
	elif not w.get("ready", false):
		_stamp(cv, Vector2(590, 80), "EN TOURNAGE", C_AMBER)


## Monde ouvert mais pas encore construit : une affiche aux couleurs de la DA
func _slide_palette(cv: Node2D, w: Dictionary) -> void:
	var c0: Color = w.pal[1]
	var c1: Color = w.pal[0]
	cv.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(SLIDE_W, 0), Vector2(SLIDE_W, 360), Vector2(0, 360)]),
		PackedColorArray([c0, c0, c1.darkened(0.2), c1.darkened(0.2)]))
	cv.draw_rect(Rect2(0, 360, SLIDE_W, SLIDE_H - 360), c0.darkened(0.4))
	cv.draw_line(Vector2(0, 360), Vector2(SLIDE_W, 360), w.pal[2], 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(w.id)
	var x := 0.0
	while x < SLIDE_W:
		var bw := rng.randf_range(30, 70)
		var bh := rng.randf_range(60, 220)
		cv.draw_rect(Rect2(x, 360 - bh, bw - 4, bh), c0.darkened(0.25))
		x += bw


func _slide_static(cv: Node2D) -> void:
	cv.draw_rect(Rect2(0, 0, SLIDE_W, SLIDE_H), Color(0.08, 0.07, 0.1))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(clock * 24.0)
	for k in 500:
		var g := rng.randf_range(0.1, 0.35)
		cv.draw_rect(Rect2(rng.randi_range(0, SLIDE_W), rng.randi_range(0, SLIDE_H), 6, 4), Color(g, g, g * 1.1, 0.8))
	# bandes de statique turquoise (le temps déchiré)
	for k in 3:
		var y := fmod(clock * 90.0 + k * 210.0, SLIDE_H)
		cv.draw_rect(Rect2(0, y, SLIDE_W, 10), Color(C_TEAL, 0.12))


func _film_grain(cv: Node2D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(clock * 24.0) + 7
	for k in 70:
		cv.draw_rect(Rect2(rng.randi_range(0, SLIDE_W), rng.randi_range(0, SLIDE_H), 2, 2), Color(1, 1, 1, rng.randf_range(0.03, 0.12)))
	if rng.randf() < 0.5:
		var x := rng.randf_range(40, SLIDE_W - 40)
		cv.draw_line(Vector2(x, 0), Vector2(x + rng.randf_range(-8, 8), SLIDE_H), Color(1, 1, 1, 0.08), 1.5)
	# vignette du projecteur
	var e := Color(0, 0, 0, 0.55)
	var z := Color(0, 0, 0, 0)
	cv.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(90, 0), Vector2(90, SLIDE_H), Vector2(0, SLIDE_H)]), PackedColorArray([e, z, z, e]))
	cv.draw_polygon(PackedVector2Array([Vector2(SLIDE_W - 90, 0), Vector2(SLIDE_W, 0), Vector2(SLIDE_W, SLIDE_H), Vector2(SLIDE_W - 90, SLIDE_H)]), PackedColorArray([z, e, e, z]))


func _band(cv: Node2D, y: float) -> void:
	var z := Color(0, 0, 0, 0)
	var k := Color(0.02, 0.01, 0.05, 0.85)
	cv.draw_polygon(PackedVector2Array([Vector2(0, y - 40), Vector2(SLIDE_W, y - 40), Vector2(SLIDE_W, y + 20), Vector2(0, y + 20)]), PackedColorArray([z, z, k, k]))
	cv.draw_rect(Rect2(0, y + 20, SLIDE_W, SLIDE_H - y - 20), k)


func _stamp(cv: Node2D, p: Vector2, s: String, c: Color) -> void:
	cv.draw_set_transform(p, -0.18)
	var w := Txt.size(f_title, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 30
	cv.draw_rect(Rect2(-w / 2, -26, w, 46), Color(c, 0.9), false, 4.0)
	Txt.draw(cv, f_title, Vector2(-w / 2, 12), s, HORIZONTAL_ALIGNMENT_CENTER, w, 34, c)
	cv.draw_set_transform(Vector2.ZERO)


func _cstr(cv: Node2D, f: Font, p: Vector2, s: String, size: int, c: Color) -> void:
	Txt.draw(cv, f, Vector2(0, p.y + 2), s, HORIZONTAL_ALIGNMENT_CENTER, SLIDE_W, size, Color(0, 0, 0, 0.6 * c.a))
	Txt.draw(cv, f, Vector2(0, p.y), s, HORIZONTAL_ALIGNMENT_CENTER, SLIDE_W, size, c)


## Égaré pas encore libéré : il faut d'abord terminer sa Strate
# ------------------------------------------------------------------ comptoir de Marius / salle des films
# arbre de compétences : [quoi, nom, description, palier (rang requis - 1), colonne (-1 gauche, 0 pellicule des rangs, 1 droite)]
const SHOP_ROWS := [
	["rang", "ÉGARÉ", "Premier rang de la pellicule.", 0, 0],
	["charge", "COUP CHARGÉ", "Maintiens l'attaque puis relâche : le sort de ton Égaré.", 0, -1],
	["barre", "BARRE DE FER", "Commence chaque Strate une barre de fer en main.", 0, 1],
	["rang", "SURVIVANT", "Deuxième rang de la pellicule.", 1, 0],
	["jauge", "JAUGES PLEINES", "Commence chaque Strate avec ses 3 jauges d'énergie pleines.", 1, -1],
	["dsaut", "DOUBLE SAUT", "Saute une seconde fois en plein vol.", 1, 1],
	["rang", "AFFRANCHI", "Dernier rang de la pellicule.", 2, 0],
	["rembo", "REMBOBINAGE", "2 jauges d'énergie et le temps recule de 3 secondes : tu retrouves ta place et ta vie, eux gardent leurs blessures. Sert aussi à refuser la défaite.", 2, -1],
	["ultra", "ULTRA", "L2 + R2 avec les 3 jauges pleines : l'attaque ultime de ton Égaré.", 2, 1],
]
const TIER_NAMES := [["PALIER I", "LES BASES"], ["PALIER II", "L'ÉLAN"], ["PALIER III", "LA PUISSANCE"]]
const SKILL_NAMES := {"charge": "Coup chargé", "barre": "Barre de fer", "dsaut": "Double saut", "rembo": "Rembobinage", "jauge": "Jauges pleines", "ultra": "Ultra"}


## case de l'arbre au palier t, colonne c (la plus proche si la colonne n'existe pas à ce palier)
func _shop_at(t: int, c: int) -> int:
	var best := -1
	for i in SHOP_ROWS.size():
		if SHOP_ROWS[i][3] == t and (best < 0 or absi(SHOP_ROWS[i][4] - c) < absi(SHOP_ROWS[best][4] - c)):
			best = i
	return best


func _kshop() -> String:
	return "M / △" if G.pad() < 0 else ("△" if G.pad_ps() else "Y")      # clavier : la touche manette est rappelée aussi


func _kfilms() -> String:
	return "F / □" if G.pad() < 0 else ("□" if G.pad_ps() else "X")


func _eclat_icon(c: Vector2, r: float, a := 1.0) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r * 0.8, 0), c + Vector2(0, r * 1.3), c + Vector2(-r * 0.8, 0)])
	draw_colored_polygon(pts, Color(C_AMBER, a))
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c]), Color(1, 0.89, 0.64, a))


func _open_booth(which: String) -> void:
	var h: Dictionary = HEROES[hsel]
	if which == "shop" and (h.id == "" or _hero_locked(h) or not _hero_ready(h.id)):
		_toast("Rien à vendre à un Égaré qui n'est pas encore là.")
		return
	booth = which
	bsel = 0
	say_t = 0.0      # l'accueil du hub ne suit pas dans la cabine


func _shop_state(h: String, i: int) -> String:
	var u := G.upgrade(h)
	var t: int = SHOP_ROWS[i][3]
	if SHOP_ROWS[i][0] == "rang":
		if t < u.rang:
			return "acquis"
		return "ouvert" if t == u.rang else "verrou"
	if u[SHOP_ROWS[i][0]]:
		return "acquis"
	if SHOP_ROWS[i][0] == "ultra" and not G.ULTRA_READY:
		return "bientot"
	return "ouvert" if u.rang > t else "verrou"


func _shop_price(i: int) -> int:
	if SHOP_ROWS[i][0] == "rang":
		return G.RANKS[SHOP_ROWS[i][3]][2]
	return G.SKILLS[SHOP_ROWS[i][0]].prix


func _booth_act(a: String) -> void:
	if a != "ok":
		toast_t = 0.0          # le message précédent ne reste pas sur le panneau suivant
	match booth:
		"shop":
			match a:
				"up": bsel = _shop_at(mini(2, SHOP_ROWS[bsel][3] + 1), SHOP_ROWS[bsel][4])     # palier III en haut
				"down": bsel = _shop_at(maxi(0, SHOP_ROWS[bsel][3] - 1), SHOP_ROWS[bsel][4])
				"left": bsel = _shop_at(SHOP_ROWS[bsel][3], SHOP_ROWS[bsel][4] - 1)
				"right": bsel = _shop_at(SHOP_ROWS[bsel][3], SHOP_ROWS[bsel][4] + 1)
				"back", "shop": booth = ""
				"films": booth = "films"; bsel = 0
				"ok": _buy(bsel)
		"films":
			match a:
				"up": bsel = (bsel + FILMS.size() - 1) % FILMS.size()
				"down": bsel = (bsel + 1) % FILMS.size()
				"back", "films": booth = ""
				"shop": _open_booth("shop")
				"ok":
					if G.reels.has(FILMS[bsel].id):
						booth = "film"
						film_i = bsel
						film_card = 0
						film_t = 0.0
						_film_play()
					else:
						_toast("Celle-là, Marius la garde pour toi. Termine l'histoire." if FILMS[bsel].id == G.LAST_WORLD else "Ce film-là n'existe que si le Pendule s'arrête." if FILMS[bsel].id == Fin.ID else Txt.t("Bobine perdue dans %s. Fouille les caisses et les barils.") % _world_name(FILMS[bsel].id))
		"film":
			match a:
				"ok", "right":
					film_card += 1
					sel_n += 1
					film_t = 0.0
					_film_stop()
					if film_card >= FILMS[film_i].cards.size():
						booth = "films"
				"left":
					if film_card < 0:
						pass              # pendant le film : rien
					elif film_card == 0:
						_film_play()      # retour au film
					else:
						sel_n += 1
						film_card = maxi(0, film_card - 1)
						film_t = 0.0
				"back":
					booth = "films"


const WORLD_NAMES := {"ferrailles": "les Ferrailles", "neon": "Néon-Boulevard", "basport": "le Bas-Port", "jardins": "les Jardins Suspendus",
	"dore": "le Quartier Doré", "metro": "le Métro", "kairos": "la Cité Kairos", "coeur": "le Cœur"}


func _world_name(id: String) -> String:
	return WORLD_NAMES.get(id, id)


func _buy(i: int) -> void:
	var h: Dictionary = HEROES[hsel]
	var st := _shop_state(h.id, i)
	if st == "acquis":
		_toast("Déjà acquis.")
	elif st == "bientot":
		_marius("Je prépare encore cette bobine-là. Bientôt !")
	elif st == "verrou":
		_marius(Txt.t("Je veux d'abord te voir %s.") % Txt.t(G.RANKS[SHOP_ROWS[i][3] if SHOP_ROWS[i][0] != "rang" else G.upgrade(h.id).rang][0]))
	elif G.bank < _shop_price(i):
		_toast(Txt.t("Pas assez d'Éclats : il en manque %d.") % (_shop_price(i) - G.bank))
	elif G.buy(h.id, SHOP_ROWS[i][0]):
		buy_flash = 0.6
		Audio.cue("item_ok", -2.0, 0.0)          # compétence validée chez le projectionniste
		_toast(Txt.t("%s : %s !") % [Txt.t(h.n), Txt.t(SHOP_ROWS[i][1])])


func _booth_frame(title: String, sub: String) -> Rect2:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.55))
	var r := Rect2(278, 34, 346, 292)
	_round_rect(r.grow(1.5), Color(C_AMBER, 0.55), 5)
	_round_rect(r, Color(0.05, 0.035, 0.1, 0.97), 4)
	_spaced(Vector2(r.position.x + 16, r.position.y + 18), "LE PALADIUM · GUICHET", 6, C_TEAL, 2.0)
	_slant(Vector2(r.position.x + 14, r.position.y + 41), title, 14, C_AMBER)
	_str(f_txt, Vector2(r.position.x + 16, r.position.y + 58), sub, 7, C_LAV)
	_eclat_icon(Vector2(r.end.x - 70, r.position.y + 16), 4.5)
	_str(f_title, Vector2(r.end.x - 62, r.position.y + 21), "%d" % G.bank, 11, Color(C_AMBER).lerp(Color.WHITE, buy_flash / 0.6))
	return r


## Comptoir du projectionniste en plein écran : sa cabine peinte (Higgsfield), l'Égaré actif devant le projecteur,
## l'arbre de compétences sur le tableau. Renvoie la zone du tableau.
func _tree_frame(h: Dictionary) -> Rect2:
	if tex_tree != null:
		var sc := maxf(640.0 / tex_tree.get_width(), 360.0 / tex_tree.get_height())
		var sz := Vector2(tex_tree.get_width(), tex_tree.get_height()) * sc
		draw_texture_rect(tex_tree, Rect2((Vector2(640, 360) - sz) * 0.5, sz), false)
		draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.01, 0.05, 0.18))
	else:
		draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.02, 0.07, 0.97))
	# Marius, en pied derrière son comptoir, dans le faisceau du projecteur
	var feet := Vector2(106, 326)
	for i in 6:
		var k := 1.0 - i / 6.0
		_ell(feet + Vector2(0, -1), 44.0 * k + 10, 8.0 * k + 3, Color(1, 0.8, 0.55, 0.05))
	_ell(feet, 32, 6, Color(0, 0, 0, 0.5))
	if tex_marius_full:
		var mh := 222.0 + sin(clock * 1.3) * 0.8
		var mw := mh * tex_marius_full.get_width() / tex_marius_full.get_height()
		draw_texture_rect(tex_marius_full, Rect2(feet.x - mw * 0.47, feet.y - mh * 0.985, mw, mh), false)
	else:
		_draw_hero_still(h, feet)
	var u := G.upgrade(h.id)
	_spaced(Vector2(18, 24), "LE PALADIUM · CABINE", 6, C_TEAL, 2.0)
	_slant(Vector2(16, 44), h.n, 12, C_TXT)
	_str(f_txt, Vector2(18, 57), Txt.t("Rang : %s · %d vies par Strate") % [Txt.t("aucun") if u.rang == 0 else Txt.t(G.RANKS[u.rang - 1][0]).capitalize(), 3 + (G.RANKS[u.rang - 1][1] if u.rang > 0 else 0)], 7, C_LAV)
	# le tableau (zone sombre encadrée de laiton dans l'image)
	var r := Rect2(212, 52, 392, 252)
	_slant(Vector2(r.position.x + 12, r.position.y + 20), "LE PROJECTIONNISTE", 11, C_AMBER)
	_eclat_icon(Vector2(r.end.x - 56, r.position.y + 14), 4.5)
	_str(f_title, Vector2(r.end.x - 48, r.position.y + 19), "%d" % G.bank, 12, Color(C_AMBER).lerp(Color.WHITE, buy_flash / 0.6))
	return r


## ARBRE DE COMPÉTENCES : trois paliers de bas en haut, les rangs sur la pellicule au centre,
## les compétences en médaillons de part et d'autre, la fiche de la case choisie à droite.
const TREE_OX := -9.0                       # tout le bloc de l'arbre, centré dans le tableau peint
const TREE_Y := [263.0, 188.0, 115.0]       # centre de chaque palier (I, II, III)
const TREE_X := {-1: 305.0 + TREE_OX, 0: 370.5 + TREE_OX, 1: 440.0 + TREE_OX}


func _tree_cell(i: int) -> Rect2:
	var y: float = TREE_Y[SHOP_ROWS[i][3]]
	var x: float = TREE_X[SHOP_ROWS[i][4]]
	if SHOP_ROWS[i][0] == "rang":
		return Rect2(x - 33, y - 18, 66, 36)
	return Rect2(x - 13.5, y - 13.5, 27, 27)


func _draw_tree(h: Dictionary, frame: Rect2) -> void:
	var u := G.upgrade(h.id)
	var pane := Rect2(205 + TREE_OX, 79, 406, 219)       # sans fond : le tableau peint en tient lieu
	# la pellicule des rangs : bande sombre, perforations, fil lumineux du tronc
	var strip := Rect2(346 + TREE_OX, pane.position.y, 49, pane.size.y)
	draw_rect(strip, Color(0.04, 0.03, 0.07, 0.95))
	var y := strip.position.y + 3
	while y < strip.end.y - 4:
		draw_rect(Rect2(strip.position.x + 3, y, 3, 5), Color(0.2, 0.17, 0.3))
		draw_rect(Rect2(strip.end.x - 6, y, 3, 5), Color(0.2, 0.17, 0.3))
		y += 9
	draw_rect(Rect2(369.5 + TREE_OX, strip.position.y, 2, strip.size.y), Color(0.18, 0.15, 0.28))
	# lumière qui descend sous le rang choisi
	if SHOP_ROWS[bsel][0] == "rang":
		var c := _tree_cell(bsel)
		draw_polygon(PackedVector2Array([Vector2(c.position.x + 24, c.end.y), Vector2(c.end.x - 24, c.end.y), Vector2(c.end.x - 30, pane.end.y), Vector2(c.position.x + 30, pane.end.y)]),
			PackedColorArray([Color(C_AMBER, 0.55), Color(C_AMBER, 0.55), Color(C_AMBER, 0.0), Color(C_AMBER, 0.0)]))
	# séparations et noms des paliers
	for t in 3:
		var ty: float = TREE_Y[t]
		if t < 2:
			draw_line(Vector2(214 + TREE_OX, ty - 37), Vector2(476 + TREE_OX, ty - 37), Color(0.22, 0.19, 0.32), 1.0)
			# flèche du tronc vers le palier suivant
			var ay := ty - 37
			draw_colored_polygon(PackedVector2Array([Vector2(370.5 + TREE_OX, ay - 3), Vector2(374 + TREE_OX, ay + 2), Vector2(367 + TREE_OX, ay + 2)]), Color(0.32, 0.28, 0.45))
		var lit: bool = t <= u.rang
		_str(f_title, Vector2(214 + TREE_OX, ty - 2), TIER_NAMES[t][0], 11, C_TXT if lit else C_LAV)
		_spaced(Vector2(214 + TREE_OX, ty + 7), TIER_NAMES[t][1], 5, Color(C_LAV_DIM, 0.95), 1.4)
		if t == u.rang and u.rang < 3:
			_spaced(Vector2(214 + TREE_OX, ty + 16), "À DÉBLOQUER", 5, C_TEAL, 1.4)
	# liaisons en pointillés, médaillon -> rang
	for i in SHOP_ROWS.size():
		if SHOP_ROWS[i][0] == "rang":
			continue
		var c := _tree_cell(i)
		var rc := _tree_cell(_shop_at(SHOP_ROWS[i][3], 0))
		var cy := c.get_center().y
		var x0 := c.end.x if SHOP_ROWS[i][4] < 0 else rc.end.x
		var x1 := rc.position.x if SHOP_ROWS[i][4] < 0 else c.position.x
		var col := Color(C_AMBER, 0.85) if SHOP_ROWS[i][0] == "ultra" or _shop_state(h.id, i) == "acquis" else Color(C_LAV_DIM, 0.6)
		draw_dashed_line(Vector2(x0 + 2, cy), Vector2(x1 - 2, cy), col, 1.0, 3.0)
	# les cases
	for i in SHOP_ROWS.size():
		var c := _tree_cell(i)
		var st := _shop_state(h.id, i)
		var sel := i == bsel
		var mono := _mono()
		if SHOP_ROWS[i][0] == "rang":
			# rang acquis : il garde le fond turquoise de la surbrillance
			var lit := sel or st == "acquis"
			var fill := Color(0.06, 0.18, 0.18, 0.98) if lit else Color(0.12, 0.1, 0.2, 0.98)
			var edge := C_TEAL if lit else Color(0.3, 0.27, 0.42)
			if lit:
				for k in 3:
					_round_rect(c.grow(2.0 + k * 1.5), Color(C_TEAL, 0.12 - k * 0.035), 4)
			_round_rect(c, fill, 3)
			draw_rect(c.grow(-0.5), edge, false, 1.2 if lit else 1.0)
			if sel and buy_flash > 0:
				_round_rect(c, Color(C_AMBER, 0.35 * buy_flash / 0.6), 3)
			var nc := C_TXT if sel or st == "acquis" else (C_LAV if st == "ouvert" else C_LAV_DIM)
			_bold_italic(Vector2(c.position.x, c.get_center().y + 1), c.size.x, SHOP_ROWS[i][1], 11, nc)
			var sub := "ACQUIS" if st == "acquis" else Txt.t("%d · +1 vie") % _shop_price(i)
			_str(mono, Vector2(c.position.x, c.end.y - 6), sub, 6, C_TEAL if st == "acquis" else (Color(C_AMBER, 0.95) if sel else C_LAV_DIM), HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
		else:
			var ctr := c.get_center()
			var ultra: bool = SHOP_ROWS[i][0] == "ultra"
			if sel:
				for k in 3:
					draw_circle(ctr, 15.5 + k * 1.6, Color(C_TEAL, 0.14 - k * 0.04))
			elif ultra:
				draw_circle(ctr, 16.5, Color(C_AMBER, 0.12))
			draw_circle(ctr, 13.5, Color(0.1, 0.08, 0.17))
			var ic: Texture2D = tex_skill.get(SHOP_ROWS[i][0])
			var tint := Color.WHITE if st in ["acquis", "ouvert"] else Color(0.55, 0.52, 0.65)
			if ic:
				draw_texture_rect(ic, Rect2(ctr - Vector2(11, 11), Vector2(22, 22)), false, tint)
			var ring := C_TEAL if sel else (C_AMBER if ultra or st == "acquis" else (Color(C_LAV, 0.8) if st == "ouvert" else Color(0.32, 0.29, 0.44)))
			draw_arc(ctr, 13.5, 0, TAU, 40, ring, 1.6 if sel or ultra else 1.1, true)
			if sel and buy_flash > 0:
				draw_circle(ctr, 13.5, Color(C_AMBER, 0.35 * buy_flash / 0.6))
			if st in ["verrou", "bientot"]:
				var bp := ctr + Vector2(9.5, 9.5)
				draw_circle(bp, 4.6, Color(0.1, 0.08, 0.17))
				draw_arc(bp, 4.6, 0, TAU, 16, Color(0.32, 0.29, 0.44), 0.8, true)
				_padlock(self, bp + Vector2(0, 1.6), 0.2, C_LAV)
			elif st == "acquis":
				var bp := ctr + Vector2(9.5, 9.5)
				draw_circle(bp, 4.6, C_TEAL)
				draw_polyline(PackedVector2Array([bp + Vector2(-2.2, 0), bp + Vector2(-0.6, 1.8), bp + Vector2(2.4, -1.8)]), C_INK, 1.2, true)
			var lc := C_AMBER if ultra else (C_TXT if sel or st != "verrou" else C_LAV)
			_str(f_title, Vector2(ctr.x - 40, c.end.y + 10), SHOP_ROWS[i][1], 8, lc, HORIZONTAL_ALIGNMENT_CENTER, 80)
			_str(mono, Vector2(ctr.x - 40, c.end.y + 19), "ACQUIS" if st == "acquis" else "%d" % _shop_price(i), 5, C_TEAL if st == "acquis" else (Color(C_AMBER, 0.85) if ultra else C_LAV_DIM), HORIZONTAL_ALIGNMENT_CENTER, 80)
		var ri := i
		_hit(c.grow(3), func() -> void:
			if bsel == ri:
				_buy(ri)
			else:
				bsel = ri)
	_draw_tree_card(h, Rect2(491 + TREE_OX, pane.position.y, pane.end.x - 491 - TREE_OX, pane.size.y))


## Fiche de la case choisie : palier, nom, description, progression, prix et bouton
func _draw_tree_card(h: Dictionary, r: Rect2) -> void:
	draw_line(r.position, Vector2(r.position.x, r.end.y), Color(C_TEAL, 0.9), 1.2)
	var i := bsel
	var st := _shop_state(h.id, i)
	var t: int = SHOP_ROWS[i][3]
	var rang: bool = SHOP_ROWS[i][0] == "rang"
	var mono := _mono()
	var x := r.position.x + 11
	var w := r.size.x - 20
	_spaced(Vector2(x, r.position.y + 16), "%s · %s" % [Txt.t(["PALIER I", "PALIER II", "PALIER III"][t]), Txt.t("RANG" if rang else "COMPÉTENCE")], 5, C_LAV_DIM, 1.5)
	var nm: String = SHOP_ROWS[i][1]
	var fs := 20
	while fs > 11 and Txt.size(f_title, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 6:
		fs -= 1
	_slant(Vector2(x, r.position.y + 40), nm, fs, C_TEAL)
	var toks := [[SHOP_ROWS[i][2], false]]
	if rang:
		var lives: int = G.RANKS[t][1]
		toks.append(["\n" + Txt.t("+%d vie à chaque Strate." if lives == 1 else "+%d vies à chaque Strate.") % lives, true])
		var opened := []
		for j in SHOP_ROWS.size():
			if SHOP_ROWS[j][3] == t and SHOP_ROWS[j][0] != "rang":
				opened.append(SKILL_NAMES[SHOP_ROWS[j][0]])
		if not opened.is_empty():
			toks.append(["\n\n" + Txt.t("Débloque "), false])
			for k in opened.size():
				toks.append([opened[k], true])
				toks.append([" et " if k == opened.size() - 2 else (", " if k < opened.size() - 2 else "."), false])
	else:
		toks.append(["\n\n" + Txt.t("Demande le rang "), false])
		toks.append([Txt.t(G.RANKS[t][0]).capitalize(), true])
		toks.append([".", false])
	_rich(Vector2(x, r.position.y + 56), w, toks, 7, C_TXT, 10.0)
	# progression de l'arbre de cet Égaré
	var got := 0
	for j in SHOP_ROWS.size():
		if _shop_state(h.id, j) == "acquis":
			got += 1
	_spaced(Vector2(x, r.end.y - 45), Txt.t("PROGRESSION %d / %d") % [got, SHOP_ROWS.size()], 5, C_LAV_DIM, 1.5)
	_round_rect(Rect2(x, r.end.y - 39, w, 3), Color(0.2, 0.17, 0.3), 1.5)
	if got > 0:
		_round_rect(Rect2(x, r.end.y - 39, w * got / SHOP_ROWS.size(), 3), C_TEAL, 1.5)
	# prix et bouton
	var by := r.end.y - 16
	match st:
		"acquis":
			_str(f_title, Vector2(x, by + 4), "ACQUIS", 11, C_TEAL)
		"bientot":
			_str(f_title, Vector2(x, by + 4), "BIENTÔT", 11, Color("e0607e"))
		"verrou":
			_padlock(self, Vector2(x + 4, by + 1), 0.3, C_LAV_DIM)
			var need: String = Txt.t(G.RANKS[t if not rang else maxi(0, t - 1)][0]).capitalize()
			_str(f_txt, Vector2(x + 12, by + 3), Txt.t("%s requis") % need, 7, C_LAV_DIM)
		_:
			var price := _shop_price(i)
			var ok := G.bank >= price
			_eclat_icon(Vector2(x + 4, by), 3.6, 1.0 if ok else 0.5)
			_str(mono, Vector2(x + 12, by + 5), "%d" % price, 13, C_AMBER if ok else Color("e0606a"))
			var k := G.btn("ok")
			var lab := "Débloquer"
			var lw := Txt.size(f_bold(), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
			var kw := maxf(12.0, Txt.size(f_txt, k, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 6)
			var bx := r.end.x - 8 - lw - 4 - kw
			_round_rect(Rect2(bx, by - 6, kw, 12), C_TXT, 6)
			if not G.draw_glyph(self, Vector2(bx + kw / 2, by), k, 3.4, C_INK):
				_str(f_txt, Vector2(bx, by + 2.5), k, 6, C_INK, HORIZONTAL_ALIGNMENT_CENTER, kw)
			_str(f_bold(), Vector2(bx + kw + 4, by + 2.5), lab, 7, C_TXT if ok else C_LAV_DIM)
			_hit(Rect2(bx - 2, by - 8, kw + lw + 10, 16), func() -> void: _buy(bsel))


## Texte à mots en gras (morceaux [texte, gras]) ; "\n" force un retour à la ligne
func _rich(p: Vector2, w: float, toks: Array, size: int, c: Color, lh: float) -> void:
	var x := 0.0
	var y := 0.0
	for tk in toks:
		var f: Font = f_bold() if tk[1] else f_txt
		var parts: PackedStringArray = Txt.t(tk[0]).split("\n")
		for pi in parts.size():
			if pi > 0:
				x = 0.0
				y += lh
			var words: PackedStringArray = parts[pi].split(" ")
			for wi in words.size():
				var word: String = words[wi] + (" " if wi < words.size() - 1 else "")
				if word == "":
					continue
				var ww := Txt.size(f, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
				if x > 0.0 and x + ww - (Txt.size(f, " ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if word.ends_with(" ") else 0.0) > w:
					x = 0.0
					y += lh
					if word.strip_edges() == "":
						continue
				Txt.draw(self, f, p + Vector2(x, y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
				x += ww


var _f_bold: Font
var _f_mono: Font


func f_bold() -> Font:
	if _f_bold == null:
		_f_bold = Txt.heavy()
	return _f_bold


func _mono() -> Font:
	if _f_mono == null:
		_f_mono = Txt.mono()
	return _f_mono


## L'Égaré debout, dans sa garde (dernière image de son entrée, sinon son illustration)
func _draw_hero_still(h: Dictionary, feet: Vector2) -> void:
	if sel_anim.has(h.id):
		var m: Dictionary = sel_anim[h.id]
		if m.tex == null:
			m.tex = G.load_texture(m.path)
		var fw: float = m.w
		var fh: float = m.h
		var sc: float = h.art_h * SEL_H / fh
		var fi: int = m.frames - 1
		var col: int = m.cols
		var dst := Rect2(feet.x - fw * sc * m.get("feet_x", 0.5), feet.y - fh * sc * m.get("feet_y", 1.0), fw * sc, fh * sc)
		draw_texture_rect_region(m.tex, dst, Rect2((fi % col) * fw, (fi / col) * fh, fw, fh))
	elif tex_art.has(h.id):
		var tx: Texture2D = tex_art[h.id]
		var hgt: float = h.art_h + sin(clock * 2.2) * 1.2
		var w := hgt * tx.get_width() / tx.get_height()
		draw_texture_rect(tx, Rect2(feet.x - w * 0.5, feet.y - hgt, w, hgt), false)


func _draw_booth() -> void:
	if booth == "film":
		_draw_film()
		return
	if booth == "shop":
		var h: Dictionary = HEROES[hsel]
		var r := _tree_frame(h)
		_draw_tree(h, r)
		_hints([[_kfilms(), "Films", "films"]], 492, 349, 1.0)
		return
	# salle des films
	var r := _booth_frame("SALLE DES FILMS", "Une bobine est cachée dans chaque Strate. Les deux dernières se gagnent au bout de l'histoire.")
	var found := 0
	for f in FILMS:
		if G.reels.has(f.id):
			found += 1
	_str(f_txt, Vector2(r.end.x - 116, r.position.y + 76), Txt.t("%d / %d BOBINES") % [found, FILMS.size()], 7, C_TEAL, HORIZONTAL_ALIGNMENT_RIGHT, 100)
	for i in FILMS.size():
		var f: Dictionary = FILMS[i]
		var got: bool = G.reels.has(f.id)
		var row := Rect2(r.position.x + 12, r.position.y + 83 + i * 20.6, r.size.x - 24, 19.4)
		var sel := i == bsel
		_round_rect(row, Color(0.12, 0.09, 0.22, 0.95) if sel else Color(0.08, 0.06, 0.15, 0.8), 3)
		if sel:
			draw_rect(Rect2(row.position.x, row.position.y, 2.5, row.size.y), C_TEAL)
		# petite bobine dessinée
		var c := Vector2(row.position.x + 15, row.get_center().y)
		draw_circle(c, 8, C_AMBER if got else Color(0.25, 0.2, 0.35))
		for k in 5:
			draw_circle(c + Vector2.from_angle(k * TAU / 5 + clock * (1.5 if sel and got else 0.0)) * 4.6, 1.8, Color(0.05, 0.035, 0.1))
		draw_circle(c, 1.4, Color(0.05, 0.035, 0.1))
		_str(f_txt, Vector2(row.position.x + 30, row.position.y + 8), Txt.t("BOBINE %d") % (i + 1), 6, C_LAV_DIM)
		_str(f_title, Vector2(row.position.x + 30, row.position.y + 17.5), f.n if got else "? ? ?", 9, C_TXT if got else C_LAV_DIM)
		if got:
			_str(f_title, Vector2(row.end.x - 98, row.position.y + 16), "PROJETER", 8, C_AMBER if sel else C_LAV, HORIZONTAL_ALIGNMENT_RIGHT, 80)
			G.draw_tri(self, Vector2(row.end.x - 11, row.position.y + 13), 1, 3.0, C_AMBER if sel else C_LAV)
		else:
			_str(f_txt, Vector2(row.end.x - 150, row.position.y + 15), "Se débloque à la fin de l'histoire" if f.id == G.LAST_WORLD else "Se gagne en arrêtant le Pendule" if f.id == Fin.ID else Txt.t("Perdue dans ") + Txt.t(_world_name(f.id)), 6, C_LAV_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 140)
		var ri := i
		_hit(row, func() -> void:
			if bsel == ri:
				_booth_act("ok")
			else:
				bsel = ri)
	_hints([[G.btn("ok"), "Projeter", "ok"], [G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Fermer", "back"], [_kshop(), "Comptoir", "shop"]], r.position.x + 14, r.end.y - 9, 1.0)


## Projection d'une bobine : intertitres de cinéma muet, pellicule qui sautille, grain et rayures
## Film de la bobine : joué au centre de l'écran, avant les intertitres (s'il existe pour cette bobine)
func _film_play() -> void:
	var path := FILM_VIDEO % FILMS[film_i].id
	if not ResourceLoader.exists(path):
		return
	var st: VideoStream = load(path)
	if st == null:
		return
	_film_stop()
	film_vid = VideoStreamPlayer.new()
	film_vid.bus = "Musique"
	film_vid.expand = true
	film_vid.position = FILM_RECT.position
	film_vid.size = FILM_RECT.size
	film_vid.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	film_vid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film_vid.stream = st
	film_vid.finished.connect(func() -> void:
		film_card = 0
		film_t = 0.0
		_film_stop())
	sv.add_child(film_vid)      # projeté sur l'écran du cinéma, comme les diapositives
	film_vid.play()
	film_card = -1
	film_t = 0.0
	Audio.stop_music(0.4)
	print("[film] lecture : %s" % path)


func _film_stop() -> void:
	if film_card < 0:
		film_card = 0
	if film_vid == null:
		return
	film_vid.queue_free()
	film_vid = null
	Audio.music("theme", 0.8)


## Sous-titres du film, calés sur la lecture de la vidéo ; "tags" : bandeaux de lieu, de date et de nom, en haut
func _draw_film_subs(f: Dictionary) -> void:
	if film_vid == null or not f.has("subs"):
		return
	var t := film_vid.stream_position
	for tg in f.get("tags", []):
		if t < tg[0] or t > tg[1]:
			continue
		var ta := clampf(minf(t - tg[0], tg[1] - t) / 0.3, 0.0, 1.0)
		var tw := Txt.size(f_title, tg[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_rect(Rect2(320 - tw * 0.5 - 10, 28, tw + 20, 16), Color(0.02, 0.01, 0.05, 0.85 * ta))
		draw_rect(Rect2(320 - tw * 0.5 - 10, 43, tw + 20, 1), Color(C_AMBER, ta))
		_str(f_title, Vector2(0, 39), tg[2], 8, Color(C_AMBER, ta), HORIZONTAL_ALIGNMENT_CENTER, 640)
	for sb in f.subs:
		if t < sb[0] or t > sb[1]:
			continue
		var a := clampf(minf(t - sb[0], sb[1] - t) / 0.2, 0.0, 1.0)
		var lines: PackedStringArray = Txt.t(str(sb[2])).split("\n")
		var y := 320.0 - (lines.size() - 1) * 17.0
		var w := 0.0
		for l in lines:
			w = maxf(w, Txt.size(f_txt, l, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
		draw_rect(Rect2(320 - w * 0.5 - 12, y - 15, w + 24, lines.size() * 17.0 + 5), Color(0.02, 0.01, 0.05, 0.85 * a))
		for i in lines.size():
			_str(f_txt, Vector2(0, y + i * 17.0), lines[i], 13, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, 640)


func _draw_film() -> void:
	var f: Dictionary = FILMS[film_i]
	if film_card < 0:
		# le film passe sur l'écran du Paladium (voir _film_play) : ici, seulement le titre et les touches
		_spaced_c(Vector2(320, 16), Txt.t("BOBINE %d · %s") % [film_i + 1, Txt.t(f.n)], 7, Color(C_AMBER, clampf(film_t / 0.5, 0, 1)), 2.0)
		_hints([[G.btn("ok"), "Passer", "ok"], [G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Quitter la salle", "back"]], 240, 340, 1.0)
		_draw_film_subs(f)
		return
	var flick := 0.9 + 0.1 * sin(clock * 37.0) * sin(clock * 13.0)
	var jump := Vector2(0, round(sin(clock * 21.0) * 0.6))
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.015, 0.03))
	var k := clampf(film_t / 0.5, 0, 1)
	var a := k * flick
	var fr := Rect2(46, 36, 548, 270).grow(0)
	fr.position += jump
	draw_rect(fr, Color(C_TXT, 0.75 * a), false, 1.0)
	draw_rect(fr.grow(-5), Color(C_TXT, 0.45 * a), false, 1.0)
	for cnr in [fr.position, Vector2(fr.end.x, fr.position.y), fr.end, Vector2(fr.position.x, fr.end.y)]:
		draw_circle(cnr, 3.0, Color(C_TXT, 0.75 * a))
	_spaced_c(Vector2(320, fr.position.y + 26) + jump, Txt.t("BOBINE %d · %s") % [film_i + 1, Txt.t(f.n)], 7, Color(C_AMBER, a), 2.0)
	var lines: PackedStringArray = Txt.t(f.cards[film_card]).split("\n")
	var y0 := 182.0 - lines.size() * 12.0
	for i in lines.size():
		_str(f_txt, Vector2(60, y0 + i * 24) + jump, lines[i], 14, Color(C_TXT, a), HORIZONTAL_ALIGNMENT_CENTER, 520)
	# grain et rayures
	var rng := RandomNumberGenerator.new()
	rng.seed = int(clock * 24.0)
	for i in 70:
		draw_rect(Rect2(rng.randf() * 640, rng.randf() * 360, 1, 1), Color(1, 1, 1, rng.randf() * 0.35))
	for i in 2:
		var sx := rng.randf() * 640
		draw_line(Vector2(sx, 0), Vector2(sx + rng.randf_range(-3, 3), 360), Color(1, 1, 1, 0.08), 1.0)
	_str(f_txt, Vector2(0, fr.end.y - 12) + jump, "%d / %d" % [film_card + 1, f.cards.size()], 7, Color(C_LAV_DIM, a), HORIZONTAL_ALIGNMENT_CENTER, 640)
	_hints([[G.btn("ok"), "Suite", "ok"], [G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Quitter la salle", "back"]], 240, 340, 1.0)


func _hero_locked(h: Dictionary) -> bool:
	return h.id != "" and G.hero_locked(h.id)


## Comment gagner la deuxième tenue : [la Strate, ce qu'il faut y faire]
func _outfit_hint(id: String) -> Array:
	var d: Dictionary = G.OUTFITS[id]
	var i := WORLDS.map(func(w): return w.id).find(d.world)
	var where: String = Txt.t("Strate %d") % (i + 1) if not _unlocked(i) else Txt.t(WORLDS[i].n)
	if d.how == "loot":
		return [where, "Cachée dans un objet à casser qui scintille"]
	var dt: String = Txt.t(d.txt)
	return [where, Txt.t("Défi : ") + dt.left(1).to_lower() + dt.substr(1)]


func _lock_hint(h: Dictionary) -> String:
	if h.id == "marius":
		return "Choisis l'autre fin, au bout du Cœur"
	if h.id == "muet":
		return "Retrouve les sept bobines cachées"
	return Txt.t("Termine la Strate %d · %s") % [h.lock + 1, Txt.t(WORLDS[h.lock].n)]


var _lock_tex: Texture2D = null
var _lock_s: Texture2D = null       # version réduite pour les petits cadenas (pas de crénelage)


## Cadenas (image Higgsfield HD) : même place et même taille que l'ancien cadenas dessiné ;
## la couleur demandée le teinte légèrement (plus terne quand l'élément n'est pas sélectionné)
func _padlock(cv: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	if _lock_tex == null:
		_lock_tex = G.load_texture("res://assets/ui/padlock.png")
		_lock_s = G.load_texture("res://assets/ui/padlock_s.png")
	var tx: Texture2D = _lock_s if s < 0.9 else _lock_tex
	var w := 28.0 * s
	var h := w * tx.get_height() / tx.get_width()
	var lum := maxf(col.r, maxf(col.g, col.b))
	var mod := Color(1, 1, 1).lerp(Color(col.r, col.g, col.b), 0.3) * lerpf(0.55, 1.0, clampf(lum, 0.0, 1.0))
	mod.a = col.a
	cv.draw_texture_rect(tx, Rect2(c + Vector2(-w * 0.5, 2.0 * s - h * 0.5), Vector2(w, h)), false, mod)


# ------------------------------------------------------------------ outils de dessin (même style que le menu pause)
func _str(f: Font, p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	Txt.draw(self, f, p, s, align, w, size, c)


var _base := Transform2D.IDENTITY     # repère courant (le logo du menu est dessiné réduit)


## Titre centré dans une largeur w : gras (passe doublée), italique (penché) et ombré
func _bold_italic(p: Vector2, w: float, s: String, size: int, c: Color) -> void:
	var tw := Txt.size(f_title, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var o := p + Vector2((w - tw) * 0.5 - size * 0.1, 0)
	draw_set_transform_matrix(_base * Transform2D(0.0, Vector2.ONE, 0.21, o))
	Txt.draw(self, f_title, Vector2(1.6, 1.6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_INK, 0.9 * c.a))
	Txt.draw(self, f_title, Vector2(2.1, 1.9), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_INK, 0.5 * c.a))
	Txt.draw(self, f_title, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	Txt.draw(self, f_title, Vector2(0.45, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	draw_set_transform_matrix(_base)


func _slant(p: Vector2, s: String, size: int, c: Color, shadow := true) -> void:
	draw_set_transform_matrix(_base * Transform2D(0.0, Vector2.ONE, 0.21, p))
	if shadow:
		Txt.draw(self, f_title, Vector2(1.5, 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(C_INK, c.a))
	Txt.draw(self, f_title, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	draw_set_transform_matrix(_base)


func _spaced(p: Vector2, s: String, size: int, c: Color, gap := 1.2) -> void:
	s = Txt.t(s)
	if size < Txt.MIN_SIZE:
		gap *= 0.55            # lettres agrandies à la taille lisible : on resserre l'espacement
	var x := p.x
	for ch in s:
		Txt.draw(self, f_txt, Vector2(x, p.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
		x += Txt.size(f_txt, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + gap


func _spaced_c(center: Vector2, s: String, size: int, c: Color, gap := 1.2) -> void:
	s = Txt.t(s)
	var w := 0.0
	for ch in s:
		w += Txt.size(f_txt, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + gap
	_spaced(Vector2(center.x - (w - gap) / 2, center.y), s, size, c, gap)


func _round_rect(r: Rect2, c: Color, rad := 2.5) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


func _para(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x + 2, y), Vector2(x + w, y), Vector2(x + w - 2, y + h), Vector2(x, y + h)]), c)


func _ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _hints(items: Array, x: float, y: float, a: float) -> void:
	# pas de légendes évidentes (valider / retour / se déplacer) : seuls les raccourcis propres à l'écran restent
	items = items.filter(func(it): return not (it.size() == 3 and it[2] in ["ok", "back", "right"]))
	for it in items:
		var k: String = it[0]
		var w := maxf(13.0, Txt.size(f_txt, k, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 8)
		if it.size() > 2 and a > 0.5:
			var act: String = it[2]
			_hit(Rect2(x - 3, y - 12, w + 10 + Txt.size(f_txt, it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x, 17), func() -> void: _act(act))
		_round_rect(Rect2(x, y - 9, w, 12), Color(C_TXT, a), 6)
		if not G.draw_glyph(self, Vector2(x + w / 2, y - 3), k, 3.4, Color(C_INK, a)):
			_str(f_txt, Vector2(x, y - 0.5), k, 6, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, w)
		_str(f_txt, Vector2(x + w + 5, y), it[1], 7, Color(C_TXT, a))
		x += w + 5 + Txt.size(f_txt, it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 14


# ------------------------------------------------------------------ banc de test (--fronttest) : touches simulées + captures
var _bt := 0.0
var _done_steps := {}


func _mouse_ev(p: Vector2, button := 0) -> void:
	# position en pixels de jeu (640×360) -> fenêtre
	var wp := p * Vector2(DisplayServer.window_get_size()) / Vector2(640, 360)
	var m := InputEventMouseMotion.new()
	m.position = wp
	m.global_position = wp
	Input.parse_input_event(m)
	if button != 0:
		for pr in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = button
			b.pressed = pr
			b.position = wp
			b.global_position = wp
			Input.parse_input_event(b)


func _bench() -> void:
	if "--frontmouse" in OS.get_cmdline_user_args():
		_bt += get_process_delta_time()
		var steps := [[0.2, "go"], [0.6, "move", Vector2(40, 100)], [0.8, "click", Vector2(40, 100)], [1.1, "shot", "s1_coop"],
			[1.2, "click", Vector2(500, 60)], [1.4, "move", Vector2(40, 78)], [1.5, "click", Vector2(40, 78)], [1.8, "shot", "s2_histoire"],
			[1.9, "click", Vector2(160, 77)], [2.9, "shot", "s3_paladium"], [3.0, "right", Vector2(300, 200)], [3.4, "move", Vector2(40, 100)],
			[3.5, "click", Vector2(40, 100)], [3.7, "click", Vector2(140, 100)], [4.6, "shot", "s4_paladium_coop"],
			[4.7, "click", Vector2(65, 267)], [5.2, "shot", "s5_gravel_clic"]]
		for i in steps.size():
			var st: Array = steps[i]
			if _bt >= st[0] and not _done_steps.has(i):
				_done_steps[i] = true
				match st[1]:
					"go":
						G.slots = [{"dev": G.DEV_KEYS, "hero": G.hero, "bot": false}]
						_open_menu()
					"move": _mouse_ev(st[2])
					"click": _mouse_ev(st[2], MOUSE_BUTTON_LEFT)
					"right": _mouse_ev(st[2], MOUSE_BUTTON_RIGHT)
					"shot":
						if G.shots_dir != "":
							get_viewport().get_texture().get_image().save_png("%s/%s.png" % [G.shots_dir, st[2]])
				print("[souris] %s état=%s choix=%d sous=%s/%d héros=%d coop=%s" % [str(st.slice(1)), state, msel, msub, ssel, hsel, G.coop_on])
		if _bt > 5.4:
			get_tree().quit()
		return
	if "--frontopts" in OS.get_cmdline_user_args():
		# banc : Options du menu principal (2 crans vers le bas), on active l'aide et le ralenti
		_bt += get_process_delta_time()
		var steps := [[0.2, "go"], [0.6, "toopts"], [0.8, "ok"], [1.2, "shot", "o1_options"], [1.3, "down"], [1.4, "right"],
			[1.5, "down"], [1.6, "right"], [1.9, "shot", "o2_actives"],
			# son : musique -2 crans, effets coupés, puis vérification de la version (tout est remis en place à la fin)
			[2.05, "down"], [2.15, "left"], [2.2, "left"], [2.25, "down"], [2.3, "ok"],
			[2.32, "up"], [2.34, "up"], [2.36, "up"], [2.38, "up"], [2.39, "up"], [2.4, "ok"], [4.5, "shot", "o4_son_version"],
						[4.9, "back"], [5.1, "shot", "o3_ferme"]]
		for i in steps.size():
			var st: Array = steps[i]
			if _bt >= st[0] and not _done_steps.has(i):
				_done_steps[i] = true
				if st[1] == "go":
					G.AUDIO_SAVE = false
					G.slots = [{"dev": G.DEV_KEYS, "hero": G.hero, "bot": false}]
					_open_menu()
				elif st[1] == "toopts":
					msel = MENU.map(func(m): return m.id).find("options")
				elif st[1] == "shot":
					if G.shots_dir != "":
						get_viewport().get_texture().get_image().save_png("%s/%s.png" % [G.shots_dir, st[2]])
					print("[options] %s choix=%d sous=%s/%d aide=%s ralenti=%s zones=%s musique=%s/%d effets=%s/%d version=%s %s" % [st[2], msel, msub, ssel, G.show_help, G.slow, G.debug, G.music_on, G.music_vol, G.sfx_on, G.sfx_vol, G.update_state, G.update_latest])
				else:
					_act(st[1])
		if _bt > 5.3:
			G.load_audio()      # banc : les réglages de son du joueur restent ceux du fichier
			get_tree().quit()
		return
	if "--frontcoop" in OS.get_cmdline_user_args():
		# banc : deux manettes simulées, la n°0 lance la partie (COOP), la n°1 rejoint puis change d'Égaré
		_bt += get_process_delta_time()
		var steps := [[0.3, 0, JOY_BUTTON_A], [0.9, 0, JOY_BUTTON_A], [1.6, 0, JOY_BUTTON_A], [2.4, 0, JOY_BUTTON_DPAD_DOWN],
			[2.7, 0, JOY_BUTTON_A], [3.1, 0, JOY_BUTTON_DPAD_DOWN], [3.4, 1, JOY_BUTTON_A], [3.6, -2, 0],
			[6.0, 1, JOY_BUTTON_START], [6.4, 1, JOY_BUTTON_DPAD_RIGHT], [6.8, 1, JOY_BUTTON_A], [7.2, -1, 0], [7.4, 0, JOY_BUTTON_A], [9.2, -3, 0]]
		for i in steps.size():
			var st: Array = steps[i]
			if _bt >= st[0] and not _done_steps.has(i):
				_done_steps[i] = true
				if st[1] == -2:
					print("[coopbanc] menu après le A de la manette 1 : sous=%s état=%s" % [msub, state])
					msub = ""
					if "--frontcoopsouris" in OS.get_cmdline_user_args():
						G.slots[0].dev = G.DEV_ANY      # écran titre passé à la souris
					_to_paladium(true)       # COOP
					print("[coopbanc] COOP : joueurs=%s" % str(G.slots))
					continue
				if st[1] < 0:
					if G.shots_dir != "":
						get_viewport().get_texture().get_image().save_png("%s/%s.png" % [G.shots_dir, "coop" if st[1] == -1 else "coop_arene"])
					print("[coopbanc] capture état=%s intro_pending=%s" % [state, G.intro_pending])
					continue
				for pr in [true, false]:
					var e := InputEventJoypadButton.new()
					e.device = st[1]
					e.button_index = st[2]
					e.pressed = pr
					Input.parse_input_event(e)
				print("[coopbanc] t=%.1f manette %d bouton %d -> état=%s sous=%s coop=%s joueurs=%s" % [st[0], st[1], st[2], state, msub, G.coop_on, str(G.slots)])
		if _bt > 9.5:
			get_tree().quit()
		return
	for ca in OS.get_cmdline_user_args():
		if ca.begins_with("--frontconte="):
			# banc : le récit de Marius après une Strate ; --frontconte=dore --shots=
			_bt += get_process_delta_time()
			if not _done_steps.has("go"):
				_done_steps["go"] = true
				G.done_worlds.clear()
				for w in WORLDS:
					G.done_worlds[w.id] = true
					if w.id == ca.get_slice("=", 1):
						break
				conte_seen = false
				_enter("heroes")
			for st in [2.8, 7.0, 10.5, 13.0, 15.0]:
				if _bt >= st and not _done_steps.has(st):
					_done_steps[st] = true
					print("[conte] t=%.1f strate=%s replique=%d video=%s" % [st, conte, conte_i, conte_vid != null])
					if G.shots_dir != "":
						get_viewport().get_texture().get_image().save_png("%s/%s_%02d.png" % [G.shots_dir, ca.get_slice("=", 1), int(st)])
			if _bt > 28.0 or (_bt > 15.2 and conte == ""):
				get_tree().quit()
			return
	if "--frontmenu" in OS.get_cmdline_user_args():
		_bt += get_process_delta_time()
		var steps := [[0.2, "go", ""], [1.0, "shot", "m1_menu"], [1.1, "down", ""], [1.3, "shot", "m2_coop_choisi"], [2.0, "up", ""], [2.1, "ok", ""], [2.5, "shot", "m4_histoire"], [2.6, "down", ""], [2.7, "ok", ""], [3.0, "shot", "m5_confirm"],
			[3.1, "back", ""], [3.2, "back", ""], [3.3, "down", ""], [3.4, "down", ""], [3.6, "shot", "m6_options"], [3.7, "up", ""],
			[3.9, "ok", ""], [5.2, "shot", "m7_paladium_coop"], [5.3, "back", ""], [6.2, "shot", "m8_retour_menu"]]
		for i in steps.size():
			var st: Array = steps[i]
			if _bt >= st[0] and not _done_steps.has(i):
				_done_steps[i] = true
				if st[1] == "go":
					G.slots = [{"dev": G.DEV_KEYS, "hero": G.hero, "bot": false}]
					_open_menu()
				elif st[1] == "shot":
					if G.shots_dir != "":
						get_viewport().get_texture().get_image().save_png("%s/%s.png" % [G.shots_dir, st[2]])
					print("[menu] %s état=%s choix=%d sous=%s/%d coop=%s" % [st[2], state, msel, msub, ssel, G.coop_on])
				else:
					_act(st[1])
		if _bt > 6.4:
			get_tree().quit()
		return
	if "--frontmenus" in OS.get_cmdline_user_args():
		# banc : tous les menus, une image chacun ; avec --shots=
		_bt += get_process_delta_time()
		var todo := ["menu", "story", "diff", "options", "confirm_new"] + range(HEROES.size()) + ["worlds", "worlds_lock", "shop", "films", "quit"]
		var n := int(_bt / 0.8)
		var w = todo[mini(n, todo.size() - 1)]
		if not _done_steps.has(n):
			_done_steps[n] = true
			booth = ""
			zk = 1.0
			if w is int:
				_enter("heroes")
				hsel = w
			elif w in ["worlds", "worlds_lock"]:
				_enter("worlds")
				wsel = 0 if w == "worlds" else WORLDS.size() - 1
				slide_x = wsel
			elif w in ["shop", "films"]:
				_enter("heroes")
				hsel = 0
				_open_booth(w)
			elif w == "quit":
				get_tree().quit()
			else:
				_open_menu()
				msub = "" if w == "menu" else w
				msel = MENU.map(func(m): return m.id).find("options") if w == "options" else 0
		if fmod(_bt, 0.8) > 0.6 and not _done_steps.has("s%d" % n):
			_done_steps["s%d" % n] = true
			if w is int and w == 3:
				_act("ok")
			if w is int and w == 0:
				_act("outfit")
		if fmod(_bt, 0.8) > 0.7 and not _done_steps.has("p%d" % n) and G.shots_dir != "":
			_done_steps["p%d" % n] = true
			get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [G.shots_dir, n, w])
		return
	if "--frontheros" in OS.get_cmdline_user_args():
		# banc : chaque Égaré à l'écran de choix ; avec --unlockall --shots=
		_bt += get_process_delta_time()
		if state != "heroes":
			_enter("heroes")
			zk = 1.0
		var n := int(_bt / 1.6)
		if n > HEROES.size():
			get_tree().quit()
			return
		if hsel != n:
			hsel = n
		if fmod(_bt, 1.6) > 1.3 and not _done_steps.has(n):
			_done_steps[n] = true
			get_viewport().get_texture().get_image().save_png("%s/hero_%d_%s.png" % [G.shots_dir, n, HEROES[n].id])
		return
	var ff := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--frontfilm="):
			ff = a.substr(12)
	if ff != "":
		# banc : Salle des films, projection de la bobine <id> (film puis intertitres) ; avec --reels=<id>
		_bt += get_process_delta_time()
		if state != "heroes":
			_enter("heroes")
			zk = 1.0
		var steps := [[0.5, "open"], [1.5, "shot"], [6.0, "shot"], [12.0, "shot"], [19.0, "shot"], [22.5, "shot"],
			[22.7, "left"], [23.5, "shot"], [23.7, "ok"], [24.3, "shot"], [24.5, "back"], [25.0, "quit"]]
		if ff == G.LAST_WORLD:      # une minute : une capture toutes les 5 s, puis les trois cartons
			steps = [[0.5, "open"]]
			for i in 12:
				steps.append([4.0 + i * 5.0, "shot"])
			steps += [[62.5, "shot"], [62.7, "ok"], [63.5, "shot"], [63.7, "ok"], [64.5, "shot"], [64.7, "back"], [65.2, "quit"]]
		for i in steps.size():
			var st: Array = steps[i]
			if _bt >= st[0] and not _done_steps.has(i):
				_done_steps[i] = true
				match st[1]:
					"open":
						booth = "films"
						bsel = FILMS.map(func(f): return f.id).find(ff)
						_booth_act("ok")
					"shot":
						if G.shots_dir != "":
							get_viewport().get_texture().get_image().save_png("%s/film_%04.1f.png" % [G.shots_dir, st[0]])
					"quit":
						get_tree().quit()
					_:
						_booth_act(st[1])
				print("[film] t=%.1f %s booth=%s carton=%d vidéo=%s" % [st[0], st[1], booth, film_card, film_vid != null and film_vid.is_playing()])
		return
	# banc : sélection du Sergent Gravel et captures pendant sa bande-annonce
	var fi_hero := "nyssa" if "--frontintro=nyssa" in OS.get_cmdline_user_args() else "gravel"
	if "--frontintro" in OS.get_cmdline_user_args() or "--frontintro=nyssa" in OS.get_cmdline_user_args():
		_bt += get_process_delta_time()
		if state != "heroes":
			_enter("heroes")
			zk = 1.0
		for i in HEROES.size():
			if HEROES[i].id == fi_hero:
				hsel = i
		for tt in [0.3, 2.0, 3.6, 4.8, 5.6, 7.0, 7.6, 8.4, 9.5]:
			if _bt >= tt and not _done_steps.has(tt):
				_done_steps[tt] = true
				print("[intro] %s t=%.1f anim=%s son=%s" % [fi_hero, intro_t, sel_anim.has(fi_hero), intro_snd.playing])
				if G.shots_dir != "":
					get_viewport().get_texture().get_image().save_png("%s/i%03d.png" % [G.shots_dir, int(tt * 10)])
		if _bt > 10.0:
			get_tree().quit()
		return
	if "--frontback" in OS.get_cmdline_user_args():
		_bt += get_process_delta_time()
		if _bt > 1.5:
			print("[front] retour au Paladium : état=%s logo_sauté=%s" % [state, state != "splash"])
			if G.shots_dir != "":
				get_viewport().get_texture().get_image().save_png(G.shots_dir + "/11_retour.png")
			get_tree().quit()
		return
	var shop_bench := "--frontshop" in OS.get_cmdline_user_args()
	if not ("--fronttest" in OS.get_cmdline_user_args() or "--frontlocked" in OS.get_cmdline_user_args() or shop_bench):
		return
	_bt += get_process_delta_time()
	var steps := [[1.6, "shot", "01_logo"], [4.5, "shot", "01a_rembobine"], [6.4, "shot", "01b_titre"], [6.5, "ok", ""], [6.8, "ok", ""], [6.9, "ok", ""], [7.4, "shot", "02_heros"], [7.8, "right", ""], [8.4, "shot", "03_heros_vide"], [8.45, "right", ""], [8.57, "shot", "03b_wu"], [8.59, "left", ""],
		[8.6, "left", ""], [9.0, "ok", ""], [9.55, "shot", "04_zoom"], [10.8, "shot", "05_monde1"], [11.2, "right", ""],
		[11.32, "shot", "06_glisse"], [12.2, "shot", "07_monde2"], [12.4, "right", ""], [13.3, "shot", "08_monde3"],
		[13.5, "ok", ""], [13.7, "shot", "09_refus"], [14.1, "left", ""], [14.3, "left", ""], [15.1, "ok", ""], [15.55, "shot", "10_lancement"]]
	if "--frontlocked" in OS.get_cmdline_user_args():
		# banc : les Égarés verrouillés (flic, mécano, barbare) au choix du héros, puis refus
		steps = [[6.5, "ok", ""], [6.8, "ok", ""], [6.9, "ok", ""], [7.6, "down", ""], [8.4, "shot", "l1_flic"],
			[8.5, "right", ""], [8.6, "right", ""], [9.4, "shot", "l2_barbare"], [9.5, "ok", ""], [9.8, "shot", "l3_refus"]]
	if shop_bench:
		# banc : comptoir de Marius (achat du rang 1 puis refus faute d'Éclats), salle des films, projection
		steps = [[6.5, "ok", ""], [6.7, "ok", ""], [6.8, "ok", ""], [6.9, "ok", ""], [7.6, "shot", "s0_heros"], [7.7, "shop", ""], [8.2, "shot", "s1_comptoir"],
			[8.3, "ok", ""], [8.5, "shot", "s2_achat"], [8.6, "up", ""], [8.7, "up", ""], [8.8, "ok", ""], [8.95, "shot", "s3_refus"], [8.97, "left", ""], [9.06, "shot", "s3b_jauges"],
			[9.1, "films", ""], [9.5, "shot", "s4_films"], [9.6, "ok", ""], [10.4, "shot", "s5_projection"], [10.5, "ok", ""], [11.2, "shot", "s6_carte2"],
			[11.3, "back", ""], [11.4, "back", ""], [11.8, "shot", "s7_ferme"]]
	if "--frontwu" in OS.get_cmdline_user_args():
		# banc : la vidéo d'entrée de Wu en entier au choix du héros
		steps = [[6.5, "ok", ""], [6.8, "ok", ""], [6.9, "ok", ""], [7.6, "right", ""], [7.8, "right", ""]]
		for k in 9:
			steps.append([7.9 + k * 1.2, "shot", "wu_%d" % k])
	for i in steps.size():
		var st: Array = steps[i]
		if _bt >= st[0] and not _done_steps.has(i):
			_done_steps[i] = true
			if st[1] == "shot":
				if G.shots_dir != "":
					get_viewport().get_texture().get_image().save_png("%s/%s.png" % [G.shots_dir, st[2]])
				print("[front] %s état=%s héros=%d monde=%d zoom=%.2f" % [st[2], state, hsel, wsel, zk])
			else:
				_act(st[1])
	if _bt > (18.0 if "--frontwu" in OS.get_cmdline_user_args() else (10.2 if "--frontlocked" in OS.get_cmdline_user_args() else (12.0 if shop_bench else 15.9))):
		get_tree().quit()
