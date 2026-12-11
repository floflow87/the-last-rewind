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

enum ST { IDLE, WALK, JUMP, ATTACK, HITSTUN, AIRBORNE, KNOCKDOWN, GETUP, TAUNT, DODGE, LAND, DEAD, PICKUP }

var level_w := 2572
var debug := false
var shake := 0.0
var combo := 0
var combo_timer := 0
var best_combo := 0
var tokens := MAX_TOKENS
var super_flash := 0
var arena_l := 0.0
var arena_r := 640.0
var score := 0
var lives := 3                  # essais restants (affichés ×3 dans le cadre)
var lives_lost := 0
var shards := 0                 # Éclats ramassés
var time_frames := 0
var game: Node = null          # le contrôleur de jeu (pour créer des effets)

# Paladium (écran de titre / hub) : progression sauvegardée et retour sans repasser par le logo
const SAVE_PATH := "user://progression.cfg"
var skip_splash := false
var hero := "nyssa"

# LES ÉGARÉS JOUABLES. "ready" = planches d'animation tournées (vidéos Higgsfield) et prêtes dans assets/characters/<id>.
# Tant qu'un héros n'est pas prêt, il reste visible au Paladium mais ne peut pas être choisi.
const HEROES := {
	"nyssa": {"name": "NYSSA", "full": "NYSSA DES SABLES", "ready": true, "portrait": "res://assets/characters/nyssa/portrait.png", "hp": 120, "speed": 1.0, "scale": 1.0,
		"body": [24, 66], "color": Color("2ec4b6"),
		"moves": ["Combo des lames", "Lanceur", "Attaque aérienne (3 max)", "Rebond aérien (après une touche)",
			"Piqué (en l'air)", "Faucheuse (relance au sol)", "Glissade", "Roulade d'esquive", "Ramasser un objet",
			"Provocation : +½ barre de super", "Super : Tempête de lames", "Super aérien : Chute de la dune"]},
	"gravel": {"name": "GRAVEL", "full": "SERGENT GRAVEL", "ready": false, "portrait": "res://assets/ui/gravel_portrait.png", "hp": 150, "speed": 0.84, "scale": 1.06,
		"body": [28, 70], "color": Color("8fbf4a"),
		"moves": ["Combo de la crosse", "Uppercut au fusil", "Botte plongeante", "Relance (après une touche)",
			"Chute du coude (en l'air)", "Coup de rangers (relance au sol)", "Placage d'épaule (blindé)", "Plongeon à couvert",
			"Ramasser un objet", "Provocation : pompe rechargée (+½ barre)", "Super : Barrage", "Super aérien : Largage"]},
}


func hero_data(id := "") -> Dictionary:
	return HEROES.get(hero if id == "" else id, HEROES.nyssa)


# ------------------------------------------------------------------ coop : jusqu'à 4 joueurs, un périphérique chacun
const MAX_PLAYERS := 4
const DEV_ANY := -2           # J1 en partie lancée directement (bancs) : clavier + première manette
const DEV_KEYS := -1          # le clavier
const PLAYER_COLORS := [Color("2ec4b6"), Color("ff5a6e"), Color("9be15d"), Color("ffc94a")]
var slots: Array = []         # [{dev, hero, bot}] ; slots[0] = J1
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
		slots.append({"dev": -10 - slots.size(), "hero": hero, "bot": true})
		bots += 1


## Périphérique d'un évènement : -1 clavier, sinon numéro de manette
func dev_of(ev: InputEvent) -> int:
	return ev.device if (ev is InputEventJoypadButton or ev is InputEventJoypadMotion) else DEV_KEYS


## Ce périphérique n'appartient encore à aucun joueur ?
func dev_free(dev: int) -> bool:
	if slots.is_empty() or slots[0].dev == DEV_ANY:
		return false
	for s in slots:
		if s.dev == dev:
			return false
	return true


## Un nouveau joueur rejoint la partie avec ce périphérique. Renvoie son numéro (0..3), ou -1.
func join(dev: int) -> int:
	if slots.size() >= MAX_PLAYERS or not dev_free(dev):
		return -1
	slots.append({"dev": dev, "hero": hero, "bot": false})
	print("[coop] J%d rejoint (%s)" % [slots.size(), "clavier" if dev == DEV_KEYS else "manette n°%d" % dev])
	return slots.size() - 1


## Un périphérique libre qui pourrait rejoindre (pour l'invitation du HUD) : -1 clavier, n° de manette, -99 aucun
func free_dev() -> int:
	if slots.size() >= MAX_PLAYERS:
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
	combo = 0
	combo_timer = 0
	best_combo = 0
	tokens = MAX_TOKENS
	super_flash = 0
	arena_l = 0.0
	arena_r = GAME_W
	score = 0
	lives = 3
	lives_lost = 0
	shards = 0
	time_frames = 0


func _ready() -> void:
	load_progress()
	for id in Input.get_connected_joypads():
		print("[manette] n°%d : %s" % [id, Input.get_joy_name(id)])
	Input.joy_connection_changed.connect(func(id: int, ok: bool) -> void:
		print("[manette] n°%d %s : %s" % [id, "branchée" if ok else "débranchée", Input.get_joy_name(id)]))
	for a in OS.get_cmdline_user_args():
		if a == "--demo":
			demo = true
		elif a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--hero="):
			hero = a.substr(7)     # banc : jouer directement avec ce héros
		elif a == "--lowres":
			lowres = true
		elif a.begins_with("--coop="):
			coop_bots = clampi(int(a.substr(7)), 0, MAX_PLAYERS - 1)
		elif a.begins_with("--fakepad="):
			fake_pad = a.substr(10)
		elif a.begins_with("--step="):
			shot_step = int(a.substr(7))


# ------------------------------------------------------------------ progression (mondes terminés)
func load_progress() -> void:
	var cf := ConfigFile.new()
	done_worlds.clear()
	if cf.load(SAVE_PATH) == OK:
		for k in cf.get_section_keys("mondes") if cf.has_section("mondes") else PackedStringArray():
			done_worlds[k] = bool(cf.get_value("mondes", k, false))


func mark_world_done(id: String) -> void:
	if done_worlds.get(id, false):
		return
	done_worlds[id] = true
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)
	cf.set_value("mondes", id, true)
	cf.save(SAVE_PATH)


func world_done(id: String) -> bool:
	return done_worlds.get(id, false)


# ------------------------------------------------------------------ manette (DualSense PS5, DualShock, Xbox...)
# Godot range les boutons à la manière SDL : bas = A (✕ sur PlayStation), droite = B (○), gauche = X (□), haut = Y (△).
# Disposition de jeu, façon Streets of Rage 4 sur PlayStation :
#   □ attaque · ✕ saut · △ super · ○ roulade · R1 provocation · L1 ramasser · R2 courir · OPTIONS pause
const PAD_PS := {"atk": "□", "jump": "✕", "super": "△", "dodge": "○", "taunt": "R1", "pick": "L1", "run": "R2",
	"ok": "✕", "back": "○", "start": "OPTIONS", "move": "Stick L"}
const PAD_XBOX := {"atk": "X", "jump": "A", "super": "Y", "dodge": "B", "taunt": "RB", "pick": "LB", "run": "RT",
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
		return KEYS.get(action, "?")
	return (PAD_PS if pad_ps() else PAD_XBOX).get(action, "?")


## Bouton de manette enfoncé (sur la première manette)
func pad_pressed(b: JoyButton) -> bool:
	var id := pad()
	return id >= 0 and Input.is_joy_button_pressed(id, b)


## Dessine ✕ ○ □ △ en vectoriel (les polices n'ont pas toujours ces signes). Renvoie false pour un autre libellé.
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


func load_json(path: String) -> Variant:
	path = _lowres_path(path)
	return JSON.parse_string(FileAccess.get_file_as_string(path))
