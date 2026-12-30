extends Node
## Réglages et état global du prototype (autoload "G").
## Tous les réglages "feeling" importants sont ici ou dans moves.gd.

const GAME_W := 640            # résolution interne
const GAME_H := 360
const FLOOR_TOP := 246         # limite haute du sol (profondeur)
const FLOOR_BOTTOM := 350      # limite basse du sol
const GRAV := 0.45             # gravité (axe z = hauteur)
const DEPTH_TOL := 14          # tolérance de profondeur pour toucher
const BUFFER_FRAMES := 8       # mémoire des touches
const METER_BAR := 100         # une barre de super
const METER_MAX := 300         # 3 barres max
const METER_GAIN := 0.45       # vitesse de remplissage de la jauge (supers plus longs à charger)
const MAX_TOKENS := 2          # ennemis autorisés à attaquer en même temps
const CHAR_SCALE := 1.26       # taille d'affichage des ennemis (hitbox comprises)
const PLAYER_SCALE := 1.36     # Nyssa, un cran plus grande
const COMBO_WINDOW := 110      # images avant que le compteur de combo retombe

# palette de la bible artistique
const C_NUIT := Color("120E22")
const C_PRUNE := Color("2B1630")
const C_BRAISE := Color("FF7A2F")
const C_LUEUR := Color("FFD166")
const C_STATIQUE := Color("3DE0D0")
const C_NEON := Color("FF5FA2")
const C_ECLAT := Color("F6B74A")
const C_DANGER := Color("E03A3A")

# ------------------------------------------------------------------ ZONES DE SOL (mondes à étages)
# Sans zones (Ferrailles, Néon, Bas-Port) : le sol est la bande FLOOR_TOP..FLOOR_BOTTOM sur toute la rue.
# Avec zones (world.json, "regions") : le sol est l'union de zones [x0, x1] × [top, top + h] ;
#   "rise" : la zone monte de tant de pixels entre x0 et x1 (escalier, rampe) ;
#   "slant" : la zone penche, son bas est décalé de tant par rapport à son haut (passage en biais) ;
#   "cam" = "follow" : allée verticale, la caméra suit le joueur en hauteur (sinon elle cadre la bande).
# Les bandes sont listées avant les allées : à un croisement, c'est la bande qui compte.
var floors: Array = []
var arena_t := -INF            # allée verticale verrouillée : limites en profondeur des joueurs
var arena_b := INF


func floor_top_at(r: Dictionary, x: float) -> float:
	return float(r.top) - float(r.get("rise", 0.0)) * clampf((x - float(r.x0)) / (float(r.x1) - float(r.x0)), 0.0, 1.0)


## Décalage latéral d'une zone en biais à cette profondeur
func floor_dx(r: Dictionary, y: float) -> float:
	return float(r.get("slant", 0.0)) * clampf((y - float(r.top)) / float(r.h), 0.0, 1.0)


func _floor_in(r: Dictionary, x: float, y: float, tol := 0.01) -> bool:
	x -= floor_dx(r, y)
	if x < float(r.x0) - tol or x > float(r.x1) + tol:
		return false
	var t := floor_top_at(r, x)
	return y >= t - tol and y <= t + float(r.h) + tol


## Zone qui contient le point (null hors du sol)
func floor_region(x: float, y: float) -> Variant:
	for r in floors:
		if _floor_in(r, x, y):
			return r
	return null


## Ramène (x, y) sur le sol. (px, py) : position à l'image précédente (on suit la pente d'un escalier,
## et on ne traverse pas un mur pour passer d'une zone à une autre).
func floor_fix(x: float, y: float, px: float, py: float) -> Vector2:
	if floors.is_empty():
		return Vector2(x, clampf(y, FLOOR_TOP, FLOOR_BOTTOM))
	var pr = floor_region(px, py)
	if pr != null and float(pr.get("rise", 0.0)) != 0.0 and x != px:
		y += floor_top_at(pr, x) - floor_top_at(pr, px)
	if pr != null and pr.has("slant") and y != py:
		x += floor_dx(pr, y) - floor_dx(pr, py)       # passage en biais : monter, c'est aussi partir de côté
	if floor_region(x, y) != null:
		return Vector2(x, y)
	var best := Vector2(x, y)
	var bd := INF
	for pass_i in 2:
		for r in floors:
			if pass_i == 0 and (pr == null or not _floor_in(r, px, py, 1.5)):
				continue
			var ox := floor_dx(r, clampf(y, float(r.top), float(r.top) + float(r.h)))
			var cx := clampf(x, float(r.x0) + ox, float(r.x1) + ox)
			var t := floor_top_at(r, cx)
			var c := Vector2(cx, clampf(y, t, t + float(r.h)))
			var d := c.distance_squared_to(Vector2(x, y))
			if d < bd:
				bd = d
				best = c
		if bd < INF:
			break
	# bloqué au bout d'une rue qui se resserre (passerelle) : on glisse en profondeur vers l'entrée
	if absf(best.x - x) > 0.01:
		for r in floors:
			if r.get("void", false) and x >= float(r.x0) and x <= float(r.x1):
				best.y = move_toward(best.y, clampf(best.y, float(r.top) + 1.0, float(r.top) + float(r.h) - 1.0), 1.8)
	return best


## Bande de sol (haut, bas) à cet endroit : remplace FLOOR_TOP / FLOOR_BOTTOM dans les mondes à étages
func band(x: float, y: float) -> Vector2:
	if floors.is_empty():
		return Vector2(FLOOR_TOP, FLOOR_BOTTOM)
	var r = floor_region(x, y)
	if r == null:
		var p := floor_fix(x, y, x, y)
		r = floor_region(p.x, p.y)
		if r == null:
			return Vector2(FLOOR_TOP, FLOOR_BOTTOM)
	var t := floor_top_at(r, clampf(x, float(r.x0), float(r.x1)))
	return Vector2(t, t + float(r.h))


enum ST { IDLE, WALK, JUMP, ATTACK, HITSTUN, AIRBORNE, KNOCKDOWN, GETUP, TAUNT, DODGE, LAND, DEAD, PICKUP, GRAB, GRABBED }

var flip := 1.0             # -1 : l'écran est renversé (Le Cœur) ; haut et bas de la manette suivent l'image
var grav := GRAV            # pesanteur du moment (faible dans la colonne Kairos)
var checkpoint := {}        # point de reprise des longs mondes : {world, x}
var level_w := 2572
var debug := false
# réglages communs au menu principal et au menu pause (Options), gardés pour toute la session
var show_help := false     # encart des coups à l'écran
var slow := false          # ralenti ×0,25 (entraînement)
var shake := 0.0
var combo := 0
var combo_timer := 0
var best_combo := 0
var tokens := MAX_TOKENS
var max_tokens := MAX_TOKENS     # coop : un attaquant de plus par joueur en plus
var foe_dmg := 1.0               # coop : coups ennemis plus forts
var super_flash := 0
var arena_l := 0.0
var arena_r := 640.0
var score := 0                 # score de l'équipe (records, bilan)
var pscore := [0, 0, 0, 0]     # coop : score de chaque joueur
var pkos := [0, 0, 0, 0]       # coop : ennemis vaincus par chaque joueur
var pshards := [0, 0, 0, 0]    # coop : Éclats ramassés par chaque joueur
var lives := 3                  # essais restants (affichés ×3 dans le cadre)
var lives_lost := 0
var shards := 0                 # Éclats ramassés
# Un arbre complet coûte 1 170 Éclats : une histoire (environ 480 K.-O.) doit y suffire avec un seul héros
const ECLAT_VAL := 3            # ce que vaut un Éclat ramassé
const STRATE_PRIME := 30        # prime de fin de Strate
var time_frames := 0
var game: Node = null          # le contrôleur de jeu (pour créer des effets)

# Paladium (écran de titre / hub) : progression sauvegardée et retour sans repasser par le logo
const SAVE_PATH := "user://progression.cfg"
var skip_splash := false
var intro_pending := false   # nouvelle partie en Histoire : la cinématique d'intro passe avant l'Arène 01
var hero := "nyssa"
var demo_mul := 1.0              # banc --costaud=N : dégâts du robot multipliés
var mode := "story"           # "story" (histoire / coop), "arcade" (plus dur, sans Paladium), "rush" (droit au boss)

# LES ÉGARÉS JOUABLES. "ready" = planches d'animation tournées (vidéos Higgsfield) et prêtes dans assets/characters/<id>.
# Tant qu'un héros n'est pas prêt, il reste visible au Paladium mais ne peut pas être choisi.
const HEROES := {
	"nyssa": {"name": "SHEIRA", "full": "SHEIRA DES SABLES", "ready": true, "portrait": "res://assets/ui/nyssa_portrait.png", "hp": 120, "speed": 1.0, "scale": 1.0,
		"body": [24, 66], "color": Color("2ec4b6"),
		"moves": ["Combo des lames", "Lanceur", "Attaque aérienne (3 max)", "Rebond aérien (après une touche)",
			"Attaque plongée (en l'air)", "Faucheuse (relance au sol)", "Glissade", "Roulade d'esquive", "Ramasser un objet",
			"Provocation : +½ barre de super", "Super : Tempête de lames", "Super aérien : Chute de la dune",
			"Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · coups de genou", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
	"gravel": {"name": "WALKER", "full": "SERGENT WALKER", "ready": true, "portrait": "res://assets/ui/gravel_portrait.png", "hp": 150, "speed": 0.84, "scale": 1.0,
		"body": [28, 70], "color": Color("8fbf4a"),
		"moves": ["Combo de la crosse", "Uppercut au fusil", "Botte plongeante", "Relance (après une touche)",
			"Chute du coude plongée (en l'air)", "Coup de rangers (relance au sol)", "Placage d'épaule (blindé)", "Plongeon à couvert",
			"Ramasser un objet", "Provocation : pompe rechargée (+½ barre)", "Super : Salve dévastatrice", "Super aérien : Largage",
			"Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · coups de crosse", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
	# Maître de kung-fu, tiré d'un tournoi clandestin de 1974. Coups écrits (préfixe "wu:" dans moves.gd),
	# animations tournées sur Higgsfield (vidéos 75 à 89) : voir docs/wu_production.md.
	"wu": {"name": "MAÎTRE BU", "full": "MAÎTRE BU", "ready": true, "portrait": "res://assets/ui/wu_portrait.png", "hp": 110, "speed": 1.12, "scale": 0.98,
		"body": [22, 64], "color": Color("e8b04a"),
		"moves": ["Poings du serpent (5 coups)", "Envol de la grue", "Pieds du vent (en l'air)", "Rebond du singe (après une touche)",
			"Talon de la foudre plongé (en l'air)", "Balayage du dragon (relance au sol)", "Coup de pied volant", "Pas de l'ombre",
			"Ramasser un objet", "Provocation : salut du poing (+½ barre)", "Super : Cent poings du dragon", "Super aérien : Chute du phénix",
			"Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · frappes de paume", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
	# Cyborg de police tiré d'une mégapole de 2090, libéré en finissant le Bas-Port (Strate 3).
	# Coups écrits (préfixe "flic:" dans moves.gd), animations tournées sur Higgsfield (vidéos 140 à 153) : voir docs/flic_production.md.
	"flic": {"name": "KADE-COP", "full": "KADE-COP", "ready": true, "portrait": "res://assets/ui/flic_portrait.png", "hp": 160, "speed": 0.8, "scale": 1.08,
		"body": [28, 72], "color": Color("5ab4ff"),
		"moves": ["Combo de la matraque", "Uppercut hydraulique", "Coude blindé (en l'air)", "Relance (après une touche)",
			"Atterrissage forcé (en l'air)", "Interpellation (relance au sol)", "Charge anti-émeute (blindée)", "Roulade tactique",
			"Ramasser un objet", "Provocation : « Circulez » (+½ barre)", "Super : Tolérance zéro", "Super aérien : Descente de police",
			"Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · poing-piston", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
	# Les deux dernières Égarées : planches tools/build_heroines.py, projectiles et ULTRA dans scripts/heroines.gd.
	"meca": {"name": "MARY", "full": "MARY POPPISTONS", "ready": true, "portrait": "res://assets/ui/meca_portrait.png", "hp": 115, "speed": 1.08, "scale": 1.0,
		"body": [22, 66], "color": Color("ff5a9c"),
		"moves": ["Crochet, clé, botte, coup de batte", "Clé montante", "Clé plongeante (en l'air)", "Relance (après une touche)", "Coup de marteau (en l'air)", "Dépannage (relance au sol)", "Glissade sous le capot", "Roulade", "Ramasser un objet", "Provocation : « Approche » (+½ barre)", "Super : le Marteau-piqueur", "Super aérien : la Clé de douze", "Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · coups de clé", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
	"barbare": {"name": "LAGERTHA", "full": "LAGERTHA", "ready": true, "portrait": "res://assets/ui/barbare_portrait.png", "hp": 170, "speed": 0.86, "scale": 1.0,
		"body": [30, 84], "color": Color("ff7a3c"),
		"moves": ["Hampe, fauchage, épaule, couperet", "Hache montante", "Hache tombante (en l'air)", "Relance (après une touche)", "Fendoir (en l'air)", "Pelletée (relance au sol)", "Charge du sanglier (blindée)", "Roulade", "Ramasser un objet", "Provocation : cri de guerre (+½ barre)", "Super : Tourbillon de fer", "Super aérien : le Jugement", "Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · coups de hampe", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
	# Les deux Égarés cachés : planches tools/build_caches.py, projectiles et ULTRA dans scripts/caches.gd.
	"marius": {"name": "MARIUS", "full": "MARIUS KAIROS", "ready": true, "portrait": "res://assets/ui/marius_portrait.png", "hp": 135, "speed": 0.94, "scale": 1.0,
		"body": [26, 72], "color": Color("e8b44a"),
		"moves": ["Canne, canne, gantelet, grand balancier", "Remontoir (lanceur)", "Pendule tombant (en l'air)", "Relance (après une touche)", "Heure de pointe (en l'air)", "Remise à l'heure (relance au sol)", "Le temps presse (planer)", "Cape fermée", "Ramasser un objet", "Provocation : la montre (+½ barre)", "Super : l'Engrenage", "Super aérien : Minuit pile", "Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · coups de gantelet", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
	"muet": {"name": "LE MUET", "full": "LE MUET", "ready": true, "portrait": "res://assets/ui/muet_portrait.png", "hp": 110, "speed": 1.1, "scale": 1.0,
		"body": [24, 72], "color": Color("d8d8d8"),
		"moves": ["Tarte, échelle, savate, moulinet", "Échelle montante", "Plongeon (en l'air)", "Relance (après une touche)", "Piqué au seau (en l'air)", "Coup de barreau (relance au sol)", "Peau de banane", "Cabriole", "Ramasser un objet", "Provocation : coup de seau (+½ barre)", "Super : la Bataille de tartes", "Super aérien : À cheval sur l'échelle", "Saisir un ennemi (il se libère au bout de 2 s)", "Saisie · coups de seau", "Saisie · projeter devant / derrière", "Saisie · lâcher prise"]},
}


func hero_data(id := "") -> Dictionary:
	return HEROES.get(hero if id == "" else id, HEROES.nyssa)


# ------------------------------------------------------------------ coop : jusqu'à 4 joueurs, un périphérique chacun
const MAX_PLAYERS := 4
const DEV_ANY := -2           # J1 en partie lancée directement (bancs) : clavier + première manette
const DEV_KEYS := -1          # le clavier
const PLAYER_COLORS := [Color("2ec4b6"), Color("ff5a6e"), Color("9be15d"), Color("ffc94a")]
var slots: Array = []         # [{dev, hero, bot}] ; slots[0] = J1
var coop_on := true           # coop activée (menu principal : HISTOIRE = solo, COOP > LOCAL = on peut rejoindre)
var coop_bots := 0            # banc --coop=N : N joueurs de plus, pilotés par l'ordinateur


func init_slots() -> void:
	if slots.is_empty():
		slots.append({"dev": DEV_ANY, "hero": hero, "bot": false})
	slots[0].hero = hero
	var bots := 0
	for s in slots:
		if s.bot:
			bots += 1
	while bots < coop_bots and slots.size() < MAX_PLAYERS:
		# comme en vraie coop, chacun son Égaré : le premier jouable encore libre
		var bh := hero
		var duo := ""
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--duo="):
				duo = a.trim_prefix("--duo=")      # banc : le héros du deuxième joueur
		if HEROES.has(duo) and HEROES[duo].ready and not slots.any(func(sl): return sl.hero == duo):
			slots.append({"dev": -10 - slots.size(), "hero": duo, "bot": true})
			bots += 1
			continue
		for id in HEROES:
			if HEROES[id].ready and not slots.any(func(sl): return sl.hero == id):
				bh = id
				break
		slots.append({"dev": -10 - slots.size(), "hero": bh, "bot": true})
		bots += 1


## Périphérique d'un évènement : -1 clavier, sinon numéro de manette
func dev_of(ev: InputEvent) -> int:
	return ev.device if (ev is InputEventJoypadButton or ev is InputEventJoypadMotion) else DEV_KEYS


## Ce périphérique n'appartient encore à aucun joueur ?
## Le périphérique n'est pris par aucun autre joueur que celui du slot donné
func dev_free_for(dev: int, slot: int) -> bool:
	for i in slots.size():
		if i != slot and not slots[i].bot and slots[i].dev == dev:
			return false
	return true


## Première manette branchée qu'aucun autre joueur n'utilise (-1 sinon)
var test_pads: Array = []    # banc --padj1test : manettes simulées
func free_pad(slot: int) -> int:
	for j in Input.get_connected_joypads() + test_pads:
		if dev_free_for(j, slot):
			return j
	return -1


func dev_free(dev: int) -> bool:
	if slots.is_empty() or slots[0].dev == DEV_ANY:
		return false
	for s in slots:
		if s.dev == dev:
			return false
	return true


## Coop : chaque Égaré ne peut être pris que par un seul joueur (les bots des bancs ne comptent pas)
func hero_taken(id: String, except_slot := -1) -> bool:
	for i in slots.size():
		if i != except_slot and not slots[i].bot and slots[i].hero == id:
			return true
	return false


## Premier Égaré jouable encore libre ("" s'il n'y en a plus)
func free_hero(except_slot := -1) -> String:
	for id in HEROES:
		if HEROES[id].ready and not hero_locked(id) and not hero_taken(id, except_slot):
			return id
	return ""


## Un nouveau joueur rejoint la partie avec ce périphérique. Renvoie son numéro (0..3), ou -1.
## -1 avec join_error = "hero" : il n'y a plus d'Égaré libre.
var join_error := ""


func join(dev: int) -> int:
	join_error = ""
	if not coop_on or slots.size() >= MAX_PLAYERS or not dev_free(dev):
		return -1
	var h := free_hero()
	if h == "":
		join_error = "hero"
		return -1
	slots.append({"dev": dev, "hero": h, "bot": false})
	print("[coop] J%d rejoint (%s)" % [slots.size(), "clavier" if dev == DEV_KEYS else "manette n°%d" % dev])
	return slots.size() - 1


## Un périphérique libre qui pourrait rejoindre (pour l'invitation du HUD) : -1 clavier, n° de manette, -99 aucun
func free_dev() -> int:
	if not coop_on or slots.size() >= MAX_PLAYERS or free_hero() == "":
		return -99
	for id in Input.get_connected_joypads():
		if dev_free(id):
			return id
	return DEV_KEYS if dev_free(DEV_KEYS) else -99
var world_id := "ferrailles"
var done_worlds: Dictionary = {}

# mode démo (--demo) : entrées scriptées + captures d'écran, pour les tests automatiques
var demo := false
var shots_dir := ""
var shot_step := 30


func reset() -> void:
	shake = 0.0
	grav = GRAV
	floors = []
	arena_t = -INF
	arena_b = INF
	combo = 0
	combo_timer = 0
	best_combo = 0
	tokens = MAX_TOKENS
	max_tokens = MAX_TOKENS
	foe_dmg = 1.0
	super_flash = 0
	arena_l = 0.0
	arena_r = GAME_W
	score = 0
	pscore = [0, 0, 0, 0]
	pkos = [0, 0, 0, 0]
	pshards = [0, 0, 0, 0]
	lives = 3
	lives_lost = 0
	shards = 0
	time_frames = 0


func _ready() -> void:
	get_tree().root.window_input.connect(_raw_input)
	load_progress()
	load_binds()
	load_audio()
	for id in Input.get_connected_joypads():
		print("[manette] n°%d : %s" % [id, Input.get_joy_name(id)])
	Input.joy_connection_changed.connect(func(id: int, ok: bool) -> void:
		print("[manette] n°%d %s : %s" % [id, "branchée" if ok else "débranchée", Input.get_joy_name(id)]))
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--costaud="):
			demo_mul = float(a.trim_prefix("--costaud="))
		elif a.begins_with("--hero="):
			hero = a.substr(7)     # banc : jouer directement avec ce héros
		elif a == "--lowres":
			lowres = true
		elif a.begins_with("--world="):
			world_id = a.substr(8)     # banc : jouer directement cette Strate
		elif a.begins_with("--coop="):
			coop_bots = clampi(int(a.substr(7)), 0, MAX_PLAYERS - 1)
		elif a.begins_with("--fakepad="):
			fake_pad = a.substr(10)
		elif a.begins_with("--step="):
			shot_step = int(a.substr(7))
	load_options()


# ------------------------------------------------------------------ progression (mondes terminés)
func load_progress() -> void:
	var cf := ConfigFile.new()
	done_worlds.clear()
	if cf.load(SAVE_PATH) == OK:
		for k in cf.get_section_keys("mondes") if cf.has_section("mondes") else PackedStringArray():
			done_worlds[k] = bool(cf.get_value("mondes", k, false))
		bank = int(cf.get_value("eclats", "poche", 0))
		for k in cf.get_section_keys("ameliorations") if cf.has_section("ameliorations") else PackedStringArray():
			upgrades[k] = cf.get_value("ameliorations", k, {})
		for k in cf.get_section_keys("bobines") if cf.has_section("bobines") else PackedStringArray():
			reels[k] = true
	if done_worlds.get(LAST_WORLD, false):
		reels[LAST_WORLD] = true
	for k in cf.get_section_keys("persos") if cf.has_section("persos") else PackedStringArray():
		freed[k] = true
	# sauvegardes d'avant : on déduit les Égarés libérés des Strates finies, ou de la bobine qui prouve que l'histoire l'a été
	for h in Frontend.HEROES:
		if h.has("lock") and (done_worlds.get(Frontend.WORLDS[h.lock].id, false) or reels.has(LAST_WORLD)):
			freed[h.id] = true
	if reels.has(Fin.ID):
		freed["marius"] = true
	if _all_reels():
		freed["muet"] = true
	for k in cf.get_section_keys("tenues") if cf.has_section("tenues") else PackedStringArray():
		outfits[k] = int(cf.get_value("tenues", k, 0))
		if outfits[k] == 1:                       # portée avant qu'elles ne se gagnent : elle reste acquise
			outfits_owned[k] = true
	for k in cf.get_section_keys("tenues_gagnees") if cf.has_section("tenues_gagnees") else PackedStringArray():
		outfits_owned[k] = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tenue2="):            # banc : --tenue2=gravel,flic
			for h in a.substr(9).split(","):
				outfits[h] = 1
				outfits_owned[h] = true
		if a.begins_with("--bank="):              # banc : Éclats en poche (en mémoire seulement)
			bank = int(a.substr(7))
		elif a.begins_with("--upg="):             # banc : --upg=nyssa:2:barre:jauge
			var pa := a.substr(6).split(":")
			upgrades[pa[0]] = {"rang": int(pa[1])}
			for s in SKILLS:
				upgrades[pa[0]][s] = s in pa
		elif a.begins_with("--reels="):
			for r in a.substr(8).split(","):
				reels[r] = true


# ------------------------------------------------------------------ économie des Éclats
# Les Éclats ramassés vont dans la poche, gardée d'une partie à l'autre. On les dépense chez Marius,
# le projectionniste du Paladium (améliorations par héros), ou en combat pour rembobiner le temps.
const RANKS := [["ÉGARÉ", 1, 60], ["SURVIVANT", 2, 150], ["AFFRANCHI", 3, 300]]   # nom, vies en plus, prix
const PRICE_BAR := 40          # commencer chaque Strate avec une barre de fer
const PRICE_GAUGE := 80        # commencer chaque Strate avec ses jauges d'énergie pleines
# ARBRE DE COMPÉTENCES (par Égaré) : le tronc, ce sont les rangs ; chaque compétence demande un rang minimum
#   palier 1 ÉGARÉ     : coup chargé, barre de fer
#   palier 2 SURVIVANT : double saut
#   palier 3 AFFRANCHI : jauges pleines
const SKILLS := {
	"charge": {"rang": 1, "prix": 50},
	"barre": {"rang": 1, "prix": PRICE_BAR},
	"dsaut": {"rang": 2, "prix": 90},
	"jauge": {"rang": 2, "prix": PRICE_GAUGE},
	"rembo": {"rang": 3, "prix": 150},     # palier 3 (660 Éclats rangs compris) : vide 2 jauges
	"ultra": {"rang": 3, "prix": 250},     # palier 3, au bout de l'arbre : L2 + R2 avec les 3 jauges pleines
}
const ULTRA_READY := true      # L2 + R2 (clavier L + I), 3 jauges pleines
const REWIND_COST := 30        # rembobiner 5 secondes au coup fatal (une fois par Strate, compétence « rembo »)
const REWIND_BARS := 2         # jauges d'énergie que vide le rembobinage en plein combat
const REWIND_CD := 480         # puis 8 s d'attente
var bank := 0                  # Éclats en poche
var upgrades := {}             # héros -> {"rang": 0..3, "barre": bool, "jauge": bool}
var freed := {}                # Égarés libérés : ils le restent, même après une nouvelle partie
var reels := {}                # bobines de film retrouvées (id -> true)


# ------------------------------------------------------------------ tenues : 0 = d'origine, 1 = deuxième costume
# Les planches de la deuxième tenue vivent dans assets/characters/<id>_t2, avec les mêmes animations et les mêmes durées.
var outfits := {}              # héros -> 0 / 1


func has_outfit(id: String) -> bool:
	return FileAccess.file_exists("res://assets/characters/%s_t2/%s.json" % [id, id])


func outfit(id: String) -> int:
	return 1 if int(outfits.get(id, 0)) == 1 and has_outfit(id) and outfit_owned(id) else 0


# La deuxième tenue se gagne, une par Strate, en Histoire (coop comprise) :
#   "loot" : cachée dans un objet à casser, "at" = sa place dans la Strate (il brille de temps en temps)
#   "defi" : un défi à réussir avec cet Égaré ("vie", "combo", "temps" ou "jeun")
const DEFI_COMBO := 30               # coups enchaînés
const DEFI_TIME := 60 * 60 * 9       # images (60 par seconde) : 9 minutes
const OUTFITS := {
	"gravel": {"world": "ferrailles", "how": "loot", "at": [5400, 262]},
	"nyssa": {"world": "jardins", "how": "loot", "at": [5830, -188]},
	"barbare": {"world": "kairos", "how": "loot", "at": [2560, 340]},
	"muet": {"world": "coeur", "how": "loot", "at": [8490, 264]},
	"wu": {"world": "neon", "how": "defi", "defi": "vie", "txt": "Aucune vie perdue, aucun rembobinage"},
	"flic": {"world": "metro", "how": "defi", "defi": "combo", "txt": "Enchaîne 30 coups"},
	"meca": {"world": "dore", "how": "defi", "defi": "temps", "txt": "Termine en moins de 9 minutes"},
	"marius": {"world": "kairos", "how": "defi", "defi": "jeun", "txt": "Termine sans rien manger"},
}
var outfits_owned := {}              # héros -> true : elles restent, même après une nouvelle partie


func outfit_owned(id: String) -> bool:
	return outfits_owned.has(id) or not OUTFITS.has(id) or "--unlockall" in OS.get_cmdline_user_args()


## Gagne la deuxième tenue de cet Égaré (vrai si on ne l'avait pas encore)
func win_outfit(id: String) -> bool:
	if outfits_owned.has(id):
		return false
	outfits_owned[id] = true
	if demo or shots_dir != "":
		return true
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("tenues_gagnees", id, true)
	cf.save(SAVE_PATH)
	return true


## Égaré encore prisonnier de sa Strate, ou caché ?
func hero_locked(id: String) -> bool:
	var h := Frontend.card(id)
	return (h.has("lock") or h.get("secret", false)) and not freed.has(id) and not "--unlockall" in OS.get_cmdline_user_args()


## Dossier des planches du héros, dans la tenue choisie
func hero_dir(id: String) -> String:
	return "res://assets/characters/%s%s/" % [id, "_t2" if outfit(id) == 1 else ""]


func hero_portrait(id := "") -> String:
	var h := hero if id == "" else id
	var alt := "res://assets/ui/%s_t2_portrait.png" % h
	return alt if outfit(h) == 1 and ResourceLoader.exists(alt) else str(hero_data(h).portrait)


func swap_outfit(id: String) -> void:
	outfits[id] = 1 - outfit(id)
	if demo or shots_dir != "":
		return
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("tenues", id, outfits[id])
	cf.set_value("tenues_gagnees", id, true)
	cf.save(SAVE_PATH)


func upgrade(h: String) -> Dictionary:
	var u: Dictionary = upgrades.get(h, {})
	var d := {"rang": int(u.get("rang", 0))}
	for s in SKILLS:
		d[s] = bool(u.get(s, false))
	return d


## Compétence achetée ? (le Dojo, la démo et les bancs de test ont tout)
func has_skill(h: String, s: String) -> bool:
	if demo or (game != null and game.training) or shots_dir != "":
		return true
	for a in OS.get_cmdline_user_args():
		if a.ends_with("test"):
			return true
	return bool(upgrade(h).get(s, false))


func add_shards(n: int) -> void:
	bank += n
	_save_eco()


func spend_shards(n: int) -> bool:
	if bank < n:
		return false
	bank -= n
	_save_eco()
	return true


func buy(h: String, what: String) -> bool:
	var u := upgrade(h)
	var price := 0
	match what:
		"rang":
			if u.rang >= RANKS.size():
				return false
			price = RANKS[u.rang][2]
		_:
			if not SKILLS.has(what) or u[what] or u.rang < SKILLS[what].rang or (what == "ultra" and not ULTRA_READY):
				return false
			price = SKILLS[what].prix
	if not spend_shards(price):
		return false
	if what == "rang":
		u.rang += 1
	else:
		u[what] = true
	upgrades[h] = u
	_save_eco()
	return true


func find_reel(id: String) -> bool:
	if reels.has(id):
		return false
	reels[id] = true
	_save_eco()
	if _all_reels():
		free_secret("muet")
	return true


## Les sept bobines cachées dans les Strates (celle du Cœur et celle de la seconde fin se gagnent autrement)
func _all_reels() -> bool:
	for w in Frontend.WORLDS:
		if w.id != LAST_WORLD and not reels.has(w.id):
			return false
	return true


## Libère un Égaré caché : « marius » (arrêter le Pendule) ou « muet » (les sept bobines)
func free_secret(id: String) -> void:
	if freed.has(id):
		return
	freed[id] = true
	if game != null and game.freed_hero.is_empty():
		game.freed_hero = Frontend.card(id)          # sa carte sur l'écran de victoire
	if demo or shots_dir != "":
		return
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("persos", id, true)
	cf.save(SAVE_PATH)


## Les bancs (--shots) et la démo ne touchent pas à la sauvegarde
func _save_eco() -> void:
	if demo or shots_dir != "":
		return
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("eclats", "poche", bank)
	for h in upgrades:
		cf.set_value("ameliorations", h, upgrades[h])
	for r in reels:
		cf.set_value("bobines", r, true)
	cf.save(SAVE_PATH)


const LAST_WORLD := "coeur"        # dernier monde de l'histoire : sa bobine ne se ramasse pas, elle se gagne


func mark_world_done(id: String) -> void:
	if done_worlds.get(id, false):
		return
	done_worlds[id] = true
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("mondes", id, true)
	for h in Frontend.HEROES:                 # l'Égaré prisonnier de cette Strate est libre pour de bon
		if h.has("lock") and Frontend.WORLDS[h.lock].id == id:
			freed[h.id] = true
			cf.set_value("persos", h.id, true)
	if id == LAST_WORLD:                      # histoire terminée : la dernière bobine, celle de Marius, se débloque
		reels[id] = true
		cf.set_value("bobines", id, true)
	cf.save(SAVE_PATH)


## Fin choisie au bout du Cœur : "rembobiner" ou "arreter"
var last_ending := ""           # pour le dernier mot du générique

func save_ending(k: String) -> void:
	last_ending = k
	if game != null and game.player != null and demo:
		return
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("fins", k, true)
	if k == "arreter":                        # le film de cette fin rejoint la Salle des films
		reels[Fin.ID] = true
		cf.set_value("bobines", Fin.ID, true)
	cf.save(SAVE_PATH)
	if k == "arreter":
		free_secret("marius")


func world_done(id: String) -> bool:
	return done_worlds.get(id, false)


## La Strate dont Marius doit parler au retour (la dernière terminée, une fois par partie) ; "" s'il n'a rien à dire
func conte_next() -> String:
	var last := ""
	for w in Frontend.WORLDS:
		if world_done(w.id):
			last = w.id
	if not Frontend.CONTE.has(last):
		return ""
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	if cf.get_value("conte", last, false) and shots_dir == "":
		return ""
	if not demo and shots_dir == "":
		cf.set_value("conte", last, true)
		cf.save(SAVE_PATH)
	return last


## Nouvelle partie : efface les Strates terminées, la poche d'Éclats et les améliorations (les films et les Égarés libérés restent)
func reset_progress() -> void:
	done_worlds.clear()
	bank = 0
	upgrades.clear()
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	for h in freed:                           # y compris ceux déduits d'une ancienne sauvegarde
		cf.set_value("persos", h, true)
	for s in ["mondes", "eclats", "ameliorations", "conte"]:
		if cf.has_section(s):
			cf.erase_section(s)
	cf.save(SAVE_PATH)


# ------------------------------------------------------------------ touches personnalisables (pause > liste des coups)
# Clavier : chaque action a une liste de touches (la première est celle qu'on affiche).
# Manette : un bouton par action ; le déplacement (stick L / croix) et la course (R2) restent fixes.
const BINDS_PATH := "user://controles.cfg"
const BIND_KEYS := ["left", "right", "up", "down", "atk", "jump", "super", "dodge", "taunt", "pick", "rewind"]
const BIND_PAD := ["atk", "jump", "super", "dodge", "taunt", "pick", "rewind"]
const BIND_NAMES := {"left": "Gauche", "right": "Droite", "up": "Haut (vers le fond)", "down": "Bas (vers l'écran)",
	"atk": "Attaque", "jump": "Saut", "super": "Super", "dodge": "Roulade d'esquive", "taunt": "Provocation", "pick": "Ramasser", "rewind": "Rembobiner"}
const DEF_KEYS := {"left": [KEY_LEFT, KEY_Q, KEY_A], "right": [KEY_RIGHT, KEY_D], "up": [KEY_UP, KEY_Z, KEY_W],
	"down": [KEY_DOWN, KEY_S], "atk": [KEY_J], "jump": [KEY_K, KEY_SPACE], "super": [KEY_L], "dodge": [KEY_I, KEY_SHIFT],
	"taunt": [KEY_U], "pick": [KEY_ENTER, KEY_KP_ENTER], "rewind": [KEY_R]}
const DEF_PAD := {"atk": JOY_BUTTON_X, "jump": JOY_BUTTON_A, "super": JOY_BUTTON_Y, "dodge": JOY_BUTTON_B,
	"taunt": JOY_BUTTON_LEFT_SHOULDER, "pick": JOY_BUTTON_RIGHT_SHOULDER, "rewind": JOY_BUTTON_RIGHT_STICK}
var keys: Dictionary = {}
var padb: Dictionary = {}


func load_binds() -> void:
	keys = DEF_KEYS.duplicate(true)
	padb = DEF_PAD.duplicate()
	var cf := ConfigFile.new()
	if cf.load(BINDS_PATH) != OK:
		return
	for a in BIND_KEYS:
		var v = cf.get_value("clavier", a, null)
		if v is Array and not v.is_empty():
			keys[a] = v
	for a in BIND_PAD:
		var v = cf.get_value("manette", a, null)
		if v is int:
			padb[a] = v
	# v2 : provocation passe sur L1 et ramasser sur R1 ; une ancienne sauvegarde restée sur l'ancien réglage suit
	if int(cf.get_value("meta", "version", 1)) < 2 and padb.taunt == JOY_BUTTON_RIGHT_SHOULDER and padb.pick == JOY_BUTTON_LEFT_SHOULDER:
		padb.taunt = JOY_BUTTON_LEFT_SHOULDER
		padb.pick = JOY_BUTTON_RIGHT_SHOULDER
		save_binds()


func save_binds() -> void:
	var cf := ConfigFile.new()
	for a in BIND_KEYS:
		cf.set_value("clavier", a, keys[a])
	for a in BIND_PAD:
		cf.set_value("manette", a, padb[a])
	cf.set_value("meta", "version", 2)
	cf.save(BINDS_PATH)


func reset_binds(pad_side: bool) -> void:
	if pad_side:
		padb = DEF_PAD.duplicate()
	else:
		keys = DEF_KEYS.duplicate(true)
	save_binds()


## Nouvelle touche pour une action. Si une autre action l'utilisait, elle récupère l'ancienne touche (échange).
func set_key(action: String, code: int) -> void:
	var old: Array = keys[action]
	for a in BIND_KEYS:
		if a != action and code in keys[a]:
			var l: Array = keys[a].duplicate()
			l.erase(code)
			if l.is_empty():
				l = [old[0]]
			keys[a] = l
	keys[action] = [code]
	save_binds()


func set_pad(action: String, b: int) -> void:
	for a in BIND_PAD:
		if a != action and padb[a] == b:
			padb[a] = padb[action]
	padb[action] = b
	save_binds()


func key_held(action: String) -> bool:
	for k in keys.get(action, []):
		if _kdown.has(k) or Input.is_key_pressed(k) or Input.is_physical_key_pressed(k):
			return true
	return false


# Touches tenues, suivies à la source (fenêtre racine, avant tout traitement) : le navigateur sur Mac ne
# remonte pas toujours l'état des touches au moteur comme sur PC ; on garde le code logique ET la position
# physique, et on vide tout quand la page perd le focus ou que Cmd est relâché (macOS avale alors les relâchés).
var _kdown := {}


func _raw_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or ev.echo:
		return
	if ev.keycode == KEY_META and not ev.pressed:
		_kdown.clear()
		return
	for code in [ev.keycode, ev.physical_keycode]:
		if code == KEY_NONE:
			continue
		if ev.pressed:
			_kdown[code] = true
		else:
			_kdown.erase(code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_kdown.clear()


func pad_held(pid: int, action: String) -> bool:
	return padb.has(action) and Input.is_joy_button_pressed(pid, padb[action])


func key_name(code: int) -> String:
	match code:
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_ENTER, KEY_KP_ENTER: return Txt.t("Entrée")
		KEY_SPACE: return Txt.t("Espace")
		KEY_SHIFT: return Txt.t("Maj")
		KEY_CTRL: return "Ctrl"
		KEY_ALT: return "Alt"
		KEY_TAB: return "Tab"
		KEY_BACKSPACE: return Txt.t("Retour arr.")
		KEY_ESCAPE: return Txt.t("Échap")
	return OS.get_keycode_string(code)


func pad_name(b: int, ps: bool) -> String:
	var t := {JOY_BUTTON_A: ["✕", "A"], JOY_BUTTON_B: ["○", "B"], JOY_BUTTON_X: ["□", "X"], JOY_BUTTON_Y: ["△", "Y"],
		JOY_BUTTON_LEFT_SHOULDER: ["L1", "LB"], JOY_BUTTON_RIGHT_SHOULDER: ["R1", "RB"], JOY_BUTTON_LEFT_STICK: ["L3", "LS"],
		JOY_BUTTON_RIGHT_STICK: ["R3", "RS"], JOY_BUTTON_BACK: ["Créer", "Vue"], JOY_BUTTON_TOUCHPAD: ["Pavé", "Pavé"],
		JOY_BUTTON_DPAD_UP: ["Haut", "Haut"], JOY_BUTTON_DPAD_DOWN: ["Bas", "Bas"], JOY_BUTTON_DPAD_LEFT: ["Gauche", "Gauche"],
		JOY_BUTTON_DPAD_RIGHT: ["Droite", "Droite"]}
	return Txt.t(t[b][0 if ps else 1]) if t.has(b) else "B%d" % b


## Libellé d'une action pour un périphérique donné : "keys", "ps" ou "xbox" (onglets de la liste des coups)
func btn_for(action: String, kind: String) -> String:
	if kind == "keys":
		if keys.has(action):
			return key_name(keys[action][0])
		return Txt.t(KEYS.get(action, "?"))
	if padb.has(action):
		return pad_name(padb[action], kind == "ps")
	return (PAD_PS if kind == "ps" else PAD_XBOX).get(action, "?")


# ------------------------------------------------------------------ manette (DualSense PS5, DualShock, Xbox...)
# Godot range les boutons à la manière SDL : bas = A (✕ sur PlayStation), droite = B (○), gauche = X (□), haut = Y (△).
# Disposition de jeu, façon Streets of Rage 4 sur PlayStation :
#   □ attaque · ✕ saut · △ super · ○ roulade · L1 provocation · R1 ramasser · L2 courir · R2 saisir · OPTIONS pause
const PAD_PS := {"atk": "□", "jump": "✕", "super": "△", "dodge": "○", "taunt": "L1", "pick": "R1", "run": "L2", "grab": "R2",
	"ok": "✕", "back": "○", "start": "OPTIONS", "move": "Stick L"}
const PAD_XBOX := {"atk": "X", "jump": "A", "super": "Y", "dodge": "B", "taunt": "LB", "pick": "RB", "run": "LT", "grab": "RT",
	"ok": "A", "back": "B", "start": "Start", "move": "Stick L"}
const KEYS := {"atk": "J", "jump": "K", "super": "L", "dodge": "I", "taunt": "U", "pick": "Entrée", "run": "→→",
	"ok": "Entrée", "back": "I", "start": "Échap", "move": "Flèches"}


var fake_pad := ""            # banc --fakepad=ps : affiche les libellés PlayStation sans manette branchée


## Première manette branchée (-1 s'il n'y en a pas)
func pad() -> int:
	if fake_pad != "":
		return 0
	var js := Input.get_connected_joypads()
	return js[0] if js.size() > 0 else -1


## Manette PlayStation ? (DualSense, DualShock : symboles ✕ ○ □ △)
func pad_ps() -> bool:
	var id := pad()
	if id < 0:
		return false
	if fake_pad != "":
		return fake_pad == "ps"
	var n := Input.get_joy_name(id).to_lower()
	for k in ["dualsense", "dualshock", "playstation", "ps5", "ps4", "sony", "wireless controller"]:
		if k in n:
			return true
	return false


## Libellé de la touche d'une action, selon ce qui est branché
func btn(action: String) -> String:
	if pad() < 0:
		return btn_for(action, "keys")
	return btn_for(action, "ps" if pad_ps() else "xbox")


## Bouton de manette enfoncé (sur la première manette)
func pad_pressed(b: JoyButton) -> bool:
	var id := pad()
	return id >= 0 and Input.is_joy_button_pressed(id, b)


## Dessine ✕ ○ □ △ en vectoriel (les polices n'ont pas toujours ces signes). Renvoie false pour un autre libellé.
## Petit triangle plein (dir 1 = vers la droite, -1 = vers la gauche). Jamais de caractères ► ◄ ▶ ◀ dans les textes :
## la police ne les a pas et affiche une case vide à la place.
func draw_tri(ci: CanvasItem, c: Vector2, dir: int, s: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(dir * s, 0), c + Vector2(-dir * s * 0.8, -s), c + Vector2(-dir * s * 0.8, s)]), col)


func draw_glyph(ci: CanvasItem, c: Vector2, label: String, r: float, col: Color) -> bool:
	var w := maxf(1.0, r * 0.32)
	match label:
		"✕":
			ci.draw_line(c + Vector2(-r, -r) * 0.8, c + Vector2(r, r) * 0.8, col, w, true)
			ci.draw_line(c + Vector2(r, -r) * 0.8, c + Vector2(-r, r) * 0.8, col, w, true)
		"○":
			ci.draw_arc(c, r * 0.85, 0, TAU, 20, col, w, true)
		"□":
			ci.draw_rect(Rect2(c - Vector2(r, r) * 0.78, Vector2(r, r) * 1.56), col, false, w)
		"△":
			ci.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 0.95), c + Vector2(r * 0.95, r * 0.7),
				c + Vector2(-r * 0.95, r * 0.7), c + Vector2(0, -r * 0.95)]), col, w, true)
		"←", "→", "↑", "↓":
			# flèche dessinée (le caractère de la police est minuscule et illisible dans une touche)
			var d := {"←": Vector2.LEFT, "→": Vector2.RIGHT, "↑": Vector2.UP, "↓": Vector2.DOWN}[label] as Vector2
			var n := Vector2(-d.y, d.x)
			ci.draw_line(c - d * r, c + d * r * 0.1, col, w * 1.25, true)
			ci.draw_colored_polygon(PackedVector2Array([c + d * r * 1.05, c + n * r * 0.75 - d * r * 0.05,
				c - n * r * 0.75 - d * r * 0.05]), col)
		_:
			return false
	return true


var lowres := false            # banc --lowres : anciennes planches (comparaison de performances)


func _lowres_path(path: String) -> String:
	if lowres and "/characters/" in path and not "/_lowres/" in path:
		var f := path.get_file()
		var alt := path.get_base_dir() + "/_lowres/" + f
		if FileAccess.file_exists(alt):
			return alt
	return path


func load_texture(path: String) -> Texture2D:
	path = _lowres_path(path)
	# Les PNG se chargent directement depuis le disque : pas besoin d'ouvrir l'éditeur pour les importer.
	if ResourceLoader.exists(path):
		var t = load(path)
		if t is Texture2D:
			return t
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	return ImageTexture.create_from_image(img)


## Dossier du niveau de la Strate jouée (Les Ferrailles si elle n'a pas encore de décor)
func lvl_dir() -> String:
	var d := "res://assets/levels/%s/" % world_id
	if FileAccess.file_exists(d + "level.json"):
		return d
	return "res://assets/levels/ferrailles/"


func load_json(path: String) -> Variant:
	path = _lowres_path(path)
	return JSON.parse_string(FileAccess.get_file_as_string(path))


# ------------------------------------------------------------------ son : musique et bruitages réglés à part
const AUDIO_PATH := "user://son.cfg"
const VOL_STEPS := 10
var music_on := true
var music_vol := 8           # 0 à VOL_STEPS
var sfx_on := true
var sfx_vol := 8
var AUDIO_SAVE := true     # bancs : on ne touche pas au fichier du joueur


func load_audio() -> void:
	var cf := ConfigFile.new()
	if cf.load(AUDIO_PATH) == OK:
		music_on = bool(cf.get_value("musique", "actif", true))
		music_vol = clampi(int(cf.get_value("musique", "volume", 8)), 0, VOL_STEPS)
		sfx_on = bool(cf.get_value("effets", "actif", true))
		sfx_vol = clampi(int(cf.get_value("effets", "volume", 8)), 0, VOL_STEPS)
	apply_audio()


func save_audio() -> void:
	if not AUDIO_SAVE:
		return
	var cf := ConfigFile.new()
	cf.set_value("musique", "actif", music_on)
	cf.set_value("musique", "volume", music_vol)
	cf.set_value("effets", "actif", sfx_on)
	cf.set_value("effets", "volume", sfx_vol)
	cf.save(AUDIO_PATH)


## Les deux bus « Musique » et « Effets » (créés au besoin) suivent les réglages
func apply_audio() -> void:
	for b in [["Musique", music_on, music_vol], ["Effets", sfx_on, sfx_vol]]:
		var i := audio_bus(b[0])
		AudioServer.set_bus_mute(i, not b[1] or b[2] == 0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(b[2]) / VOL_STEPS, 0.001)))
	# plafond sur les effets seuls : les explosions des ULTRA faisaient saturer la sortie et écrasaient la musique
	var fxb := audio_bus("Effets")
	if AudioServer.get_bus_effect_count(fxb) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -6.0
		lim.release = 0.12
		AudioServer.add_bus_effect(fxb, lim)


func audio_bus(name: String) -> int:
	var i := AudioServer.get_bus_index(name)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, "Master")
	return i


## Ligne de réglage du son : ✕ coupe / remet, gauche / droite change le volume
func audio_toggle(music: bool) -> void:
	if music:
		music_on = not music_on
	else:
		sfx_on = not sfx_on
	apply_audio()
	save_audio()


func audio_step(music: bool, d: int) -> void:
	if music:
		music_vol = clampi(music_vol + d, 0, VOL_STEPS)
		music_on = music_on or d > 0
	else:
		sfx_vol = clampi(sfx_vol + d, 0, VOL_STEPS)
		sfx_on = sfx_on or d > 0
	apply_audio()
	save_audio()


# ------------------------------------------------------------------ version : vérifier s'il y a plus récent
const GAME_VERSION := "0.4.0"
# numéro de la dernière version en ligne : itch.io le donne sans clé ; le site du jeu sert de secours
const VERSION_URLS := ["https://itch.io/api/1/x/wharf/latest?target=floflow87/the-last-rewind&channel_name=windows", "https://play.thelastrewind.com/version.json"]
const DOWNLOAD_URL := "https://floflow87.itch.io/the-last-rewind"
var update_state := ""       # "", "check", "ok", "new", "err"
var update_latest := ""
var _update_req: HTTPRequest = null
var _update_i := 0


func check_update() -> void:
	if update_state == "check":
		return
	update_state = "check"
	if _update_req == null:
		_update_req = HTTPRequest.new()
		_update_req.timeout = 8.0
		add_child(_update_req)
		_update_req.request_completed.connect(_on_update)
	_update_i = 0
	_ask_version()


func _ask_version() -> void:
	if _update_i >= VERSION_URLS.size() or _update_req.request(VERSION_URLS[_update_i]) != OK:
		update_state = "err"


func _on_update(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	var d = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	var v := str(d.get("latest", d.get("version", ""))) if d is Dictionary else ""
	if v == "":
		_update_i += 1
		_ask_version()
		return
	update_latest = v
	update_state = "new" if version_newer(update_latest, GAME_VERSION) else "ok"
	print("[version] %s, en ligne %s : %s" % [GAME_VERSION, update_latest, update_state])


func version_newer(a: String, b: String) -> bool:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false


## Version en ligne : un rechargement suffit. Version installée : la page de téléchargement.
func apply_update() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("location.reload(true)")
	else:
		OS.shell_open(DOWNLOAD_URL)


func update_label() -> String:
	match update_state:
		"check": return "Vérification…"
		"ok": return "À jour"
		"new": return Txt.t("%s disponible : %s") % [update_latest, Txt.t("recharger") if OS.has_feature("web") else Txt.t("télécharger")]
		"err": return "Hors ligne, réessayer"
	return "Vérifier"


# ------------------------------------------------------------------ réglages du joueur (options.cfg)
const OPT_PATH := "user://options.cfg"
const DIFFS := ["FACILE", "NORMAL", "DIFFICILE", "LÉGENDE"]
# dégâts reçus, vie des ennemis, attaquants en même temps, vies en plus, fenêtre de parade (images)
const DIFF := [
	{"dmg": 0.6, "hp": 0.85, "tok": -1, "lives": 2, "parry": 14},
	{"dmg": 1.0, "hp": 1.0, "tok": 0, "lives": 0, "parry": 10},
	{"dmg": 1.35, "hp": 1.2, "tok": 1, "lives": 0, "parry": 8},
	{"dmg": 1.75, "hp": 1.4, "tok": 2, "lives": -1, "parry": 6},
]
const DIFF_TXT := ["Coups plus légers, deux vies de plus", "L'expérience prévue", "Ils frappent plus fort et à plusieurs", "Une vie de moins, aucune pitié"]
var diff := 1                  # rang dans DIFFS
var opt := {"rumble": true, "shake": true, "flash": true, "big": false, "tips": true}


func load_options() -> void:
	var cf := ConfigFile.new()
	cf.load(OPT_PATH)
	for k in opt:
		opt[k] = bool(cf.get_value("reglages", k, opt[k]))
	diff = clampi(int(cf.get_value("reglages", "difficulte", 1)), 0, DIFFS.size() - 1)
	var l := str(cf.get_value("reglages", "langue", "fr" if OS.get_locale_language() == "fr" else "en"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lang="):
			l = a.substr(7)
		elif a.begins_with("--diff="):
			diff = int(a.substr(7))
		elif a == "--gros":
			opt.big = true
		elif a == "--locmiss":
			Txt.track = true
	Txt.big = opt.big
	Txt.set_lang(l if l in ["fr", "en"] else "en")


func save_options() -> void:
	if demo or shots_dir != "":
		return
	var cf := ConfigFile.new()
	for k in opt:
		cf.set_value("reglages", k, opt[k])
	cf.set_value("reglages", "difficulte", diff)
	cf.set_value("reglages", "langue", Txt.lang)
	cf.save(OPT_PATH)


func dif(k: String) -> float:
	return float(DIFF[diff][k])


## LÉGENDE s'ouvre quand l'histoire est terminée
func diff_max() -> int:
	return 3 if reels.has(LAST_WORLD) or "--unlockall" in OS.get_cmdline_user_args() else 2


func step_diff(d: int) -> void:
	diff = posmod(diff + d, diff_max() + 1)
	save_options()
	if game != null:
		game._coop_scale(false)          # en pleine partie : les coups changent tout de suite


## Vibration de la manette d'un joueur (ou de toutes si who est nul)
func rumble(who, weak: float, strong: float, secs: float) -> void:
	if not opt.rumble or demo:
		return
	for p in (game.players if who == null and game != null else [who]):
		if not is_instance_valid(p) or p.get("dev") == null or p.bot:
			continue
		var id: int = p.dev if p.dev >= 0 else (pad() if p.dev == DEV_ANY else (free_pad(0) if p.pidx == 0 else -1))
		if id >= 0 and fake_pad == "":
			Input.start_joy_vibration(id, clampf(weak, 0, 1), clampf(strong, 0, 1), secs)


# ------------------------------------------------------------------ lignes d'options partagées (accueil et pause)
## [libellé, valeur, genre, clé] : "tog" = interrupteur, "cyc" = choix gauche / droite, "mus" / "sfx" = son, "ver" = version
func opt_rows() -> Array:
	var r := [
		["Langue", {"fr": "FRANÇAIS", "en": "ENGLISH"}.get(Txt.lang, Txt.lang), "cyc", "lang"],
		["Difficulté", DIFFS[diff], "cyc", "diff"],
		["Musique", music_on, "mus"],
		["Effets sonores", sfx_on, "sfx"],
		["Vibrations", opt.rumble, "tog", "rumble"],
		["Secousses de l'écran", opt.shake, "tog", "shake"],
		["Flashs lumineux", opt.flash, "tog", "flash"],
		["Textes agrandis", opt.big, "tog", "big"],
		["Leçons en jeu", opt.tips, "tog", "tips"],
		["Aide des touches à l'écran", show_help, "tog", "help"],
	]
	if not OS.has_feature("web"):
		r.push_front(["Plein écran", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "tog", "full"])
	if game != null and game.training:       # outils du dojo
		r.append(["Ralenti ×0,25", slow, "tog", "slow"])
		r.append(["Afficher les zones de coups", debug, "tog", "debug"])
	elif game == null and not OS.has_feature("steam"):       # sur Steam, c'est Steam qui met à jour
		r.append([Txt.t("Version %s") % GAME_VERSION, false, "ver"])
	return r


func opt_activate(row: Array) -> void:
	match row[2]:
		"mus": audio_toggle(true)
		"sfx": audio_toggle(false)
		"ver":
			if update_state == "new":
				apply_update()
			else:
				check_update()
		"cyc": opt_step(row, 1)
		"tog":
			match row[3]:
				"full": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if row[1] else DisplayServer.WINDOW_MODE_FULLSCREEN)
				"help":
					show_help = not show_help
					if game != null:
						game.show_help = show_help
				"slow":
					slow = not slow
					Engine.time_scale = 0.25 if slow else 1.0
				"debug": debug = not debug
				_:
					opt[row[3]] = not opt[row[3]]
					Txt.big = opt.big
					if row[3] == "tips" and opt.tips:
						Lecons.forget()            # rallumées : on les reprend depuis le début
					if row[3] == "rumble" and opt.rumble and pad() >= 0 and fake_pad == "":
						Input.start_joy_vibration(pad(), 0.4, 0.7, 0.25)     # on la sent tout de suite
			save_options()


## gauche / droite sur une ligne : renvoie false si la ligne n'a rien à régler ainsi
func opt_step(row: Array, d: int) -> bool:
	match row[2]:
		"mus": audio_step(true, d)
		"sfx": audio_step(false, d)
		"cyc":
			if row[3] == "lang":
				Txt.set_lang("en" if Txt.lang == "fr" else "fr")
				save_options()
			else:
				step_diff(d)
		_: return false
	return true


## Valeur à droite de la ligne : interrupteur, jauge de volume, ou état de la version
func draw_opt_value(ci: CanvasItem, f: Font, x1: float, y: float, row: Array, k: float, teal: Color, txt: Color, dim: Color) -> void:
	var kind: String = row[2] if row.size() > 2 else ""
	if kind == "ver":
		var c := Color(1.0, 0.72, 0.29, k) if update_state == "new" else Color(dim, k)
		Txt.draw(ci, f, Vector2(x1 - 150, y), update_label(), HORIZONTAL_ALIGNMENT_RIGHT, 150, 7, c)
		return
	if kind == "cyc":
		var v := str(row[1])
		var vw := maxf(62.0, Txt.size(f, v, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 8.0)
		Txt.draw(ci, f, Vector2(x1 - 9 - vw, y), v, HORIZONTAL_ALIGNMENT_CENTER, vw, 7, Color(1.0, 0.82, 0.4, k))
		draw_tri(ci, Vector2(x1 - 13 - vw, y - 3), -1, 3.0, Color(teal, k))
		draw_tri(ci, Vector2(x1 - 4, y - 3), 1, 3.0, Color(teal, k))
		return
	var on: bool = row[1]
	var sw := Rect2(x1 - 24, y - 9, 24, 11)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(teal, k) if on else Color(0.25, 0.21, 0.38, k)
	sb.set_corner_radius_all(5)
	sb.anti_aliasing = true
	ci.draw_style_box(sb, sw)
	ci.draw_circle(Vector2(sw.end.x - 5.5 if on else sw.position.x + 5.5, sw.position.y + 5.5), 4.0, Color(txt, k))
	if kind == "mus" or kind == "sfx":
		var v: int = music_vol if kind == "mus" else sfx_vol
		var gx := x1 - 34 - VOL_STEPS * 5
		draw_tri(ci, Vector2(gx - 5, y - 2.5), -1, 2.2, Color(dim, k))
		for i in VOL_STEPS:
			var hh := 3.0 + i * 0.6
			var c := Color(teal, k * (1.0 if on else 0.35)) if i < v else Color(0.25, 0.21, 0.38, k)
			ci.draw_rect(Rect2(gx + i * 5, y - hh, 3.5, hh), c)
		draw_tri(ci, Vector2(gx + VOL_STEPS * 5 + 4, y - 2.5), 1, 2.2, Color(dim, k))


## Ajoute des points au total et, si on sait qui les a gagnés, au score de ce joueur
func add_score(n: int, who = null) -> void:
	score += n
	if who != null and is_instance_valid(who) and who.get("pidx") != null and who.team == 0:
		pscore[clampi(who.pidx, 0, 3)] += n


## Index du joueur qui a fait l'action (ou -1)
func pidx_of(who) -> int:
	if who != null and is_instance_valid(who) and who.get("pidx") != null and who.team == 0:
		return clampi(who.pidx, 0, 3)
	return -1


# ------------------------------------------------------------------ records : un par Strate et par difficulté (NORMAL garde l'ancienne clé)
var records := {}


func record_key(w: String) -> String:
	return w if diff == 1 else "%s@%d" % [w, diff]


func record(w: String) -> int:
	if records.is_empty():
		records["_"] = 0
		var cf := ConfigFile.new()
		if cf.load("user://ashes_city.cfg") == OK and cf.has_section("records"):
			for k in cf.get_section_keys("records"):
				records[k] = int(cf.get_value("records", k, 0))
	return int(records.get(record_key(w), 0))
