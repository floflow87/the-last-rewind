extends Node2D
## CONTRÔLEUR DE JEU : décor, caméra, vagues d'ennemis, effets globaux, HUD

var LVL := "res://assets/levels/ferrailles/"   # dossier de la Strate jouée (G.lvl_dir())
var garage_st := 0                  # entrée du repaire : 0 avant, 1 ils entrent, 2 noir, 3 retour de l'image, 4 fini
var garage_t := 0
var fade_rect: ColorRect = null
var street: Street = null           # plaques d'égout, portes et cabines (Néon-Boulevard)
var wdata: Dictionary = {}          # world.json de la Strate (vide pour Les Ferrailles : constantes ci-dessous)
var bg: Node2D                      # toutes les couches de décor (assombries pendant les supers)
var water_cells := {}               # cases de 8 px couvertes par une flaque (bruits de pas dans l'eau)
var parallax: Array = []            # [calque, facteur de défilement]
var lvl_res := 1.0                  # pixels de décor par unité de jeu
var fg: Node2D                      # premier plan, devant les personnages
var ambient: Ambient = null         # décor vivant (pluie, néons, flaques)
var jamb_sp: Sprite2D = null       # pilier de la porte du repaire (masqué une fois dans la salle du boss)
var fg_items: Array = []            # [Sprite2D, x de base]
var zones: Array = []
var focus: Enemy = null             # dernier ennemi touché : nom + barre de vie dans le HUD
var focus_t := 0
var world: Node2D
var cam: Camera2D
var hud: Node2D
var player: Player                  # J1 (raccourci)
var players: Array = []
var _perf := [0.0, 0.0, 0.0, 0.0, 0.0]             # tous les joueurs, J1 en tête
var portrait: Texture2D

# progression : les ennemis se durcissent et se diversifient zone après zone
var waves := [
	{"trigger": 240,  "list": ["grunt", "grunt", "thief"]},
	{"trigger": 900,  "list": ["grunt", "thief", "grunt_r", "grunt"]},
	{"trigger": 1550, "list": ["grunt", "brute", "skater", "thief"]},
	{"trigger": 2600, "list": ["grunt_r", "thief", "skater", "brute", "grunt"]},
	{"trigger": 3650, "list": ["grunt_c", "skater", "brute", "thief", "grunt"]},
	{"trigger": 4400, "list": ["brute", "grunt_c", "skater", "thief", "grunt_c", "grunt_r"]},
	{"trigger": 5150, "list": ["grunt_c", "brute_v", "skater", "thief", "brute", "skater"]},
	{"trigger": 6720, "list": ["boss", "thief", "grunt_r", "brute_v", "skater", "grunt_r"]},
]
# objets cassables : [x, profondeur, type, nourriture dedans]
# barres de fer posées au sol dans Les Ferrailles (3 au plus par niveau) : [x, profondeur]
var BARS := [[900, 322], [2480, 300], [4720, 332]]
var PROPS := [
	[420, 262, "barrel", ""], [470, 330, "crate", "can"], [1020, 300, "barrel", "chicken"],
	[1330, 258, "crate", ""], [1380, 268, "barrel", ""], [1900, 336, "barrel", "can"],
	[3180, 262, "crate", "chicken"], [3400, 320, "barrel", ""], [3850, 266, "barrel", "can"],
	[3900, 340, "crate", "reel"], [4300, 262, "barrel", ""], [4340, 272, "barrel", "chicken"],
	[4880, 330, "crate", "can"], [5400, 262, "barrel", ""], [5600, 336, "barrel", "chicken"],
	[6030, 270, "crate", "can"], [6120, 260, "barrel", ""],
]
# épaves au milieu de la rue (obstacles à contourner) : [x, profondeur, image, retournée, biais, roulis en degrés]
# c'est une casse : la plupart sont jetées en travers, l'arrière vers le fond de la rue, certaines posées de guingois
var WRECKS := [
	[760, 298, "wreck_a", false, -0.22, -3.0], [1560, 300, "wreck_b", true, 0.0, 0.0], [2080, 292, "wreck_a", true, 0.26, 4.0],
	[3300, 296, "wreck_b", false, -0.3, 6.0], [4560, 300, "wreck_a", false, 0.0, -5.0], [5250, 294, "wreck_b", true, -0.18, 0.0],
]
# rats sans épave : ils logent sous les tas de pneus et les barils
var RAT_NESTS := [[1380, 262], [3420, 330], [4320, 256], [5620, 340]]
var ZONE_NAMES := {"04_grillage": "LA CLÔTURE", "05_epaves": "LE CIMETIÈRE DES CARCASSES",
	"06_conteneurs": "LES DOCKS", "07_marche": "LE MARCHÉ DES PILLEURS", "08_presse": "LA PRESSE",
	"09_entrepot": "L'ENTREPÔT", "11_garage": "LE GARAGE", "12_bus": "LE CAMP DU BUS",
	"13_grue": "LA GRUE", "14_station": "LA STATION",
	"30_int_garage": "L'ATELIER", "31_int_entrepot": "LE REPAIRE DU ROI"}
var wave_i := 0
var ground_fx: Node2D               # posé au sol, sous les personnages
var trains: Trains = null            # rames de métro (le Métro)
var ride: Ride = null                # trajet sur le toit de la rame
var kairos: Kairos = null            # pièges et ville de la Cité Kairos
var lifts: Array = []                # tous ceux du niveau ; "lift" est celui dont le tour vient
var lift: Lift = null                # monte-charge de la Strate (Quartier Doré)
var training := false              # mode ENTRAÎNEMENT : le dojo, des mannequins, ni vagues ni défaite
var tour := false                   # banc --tour : la caméra parcourt tout le niveau
var locked := false
var lock_x := 0.0
var cam_y := 0.0                    # mondes à étages : la caméra monte avec le sol (escaliers, allées verticales)
var lock_y := 0.0
var lock_alley := false             # vague verrouillée dans une allée verticale : les renforts viennent du haut et du bas
var spawn_queue: Array = []
var spawn_timer := 0
var go_timer := 0
var finished := false
var show_help := G.show_help     # encart des coups : seulement si on l'active dans Options (menu ou pause)
var kos := 0
var cam_x := 0.0
var frame := 0
var posing := false
var pause_menu: PauseMenu
var bench_len := 0                  # durée d'un banc de test (0 = durée par défaut)
var game_over := false
var combo_script: Dictionary = {}    # banc de test : image -> touches pressées
var victory_t := 0                   # images écoulées sur l'écran de victoire
var freed_hero := {}                 # Égaré libéré par cette Strate (affiché sur l'écran de victoire)
var outfits_new: Array = []          # deuxièmes tenues gagnées pendant cette partie (cartes de l'écran de victoire)
var outfit_t := 0                    # bandeau « tenue gagnée » en cours de partie
var defis: Array = []                # défis de tenue en cours : {hero, p, st: "on" / "rate" / "gagne", t}
var from_checkpoint := false         # partie reprise en route : les défis sur toute la Strate ne comptent pas
# REMBOBINAGE : au coup fatal, si on a assez d'Éclats en poche, le temps recule de 5 s (une fois par Strate)
const REWIND_LEN := 66               # images de l'effet VHS
var rewind_snaps: Array = []         # une photo du combat toutes les 5 images, les 5 dernières secondes
var rewind_t := 0                    # images restantes de l'effet
# ULTRA : tout se fige, bandes noires de cinéma, la cinématique (vidéo Higgsfield en planche) passe plein écran,
# puis tous les ennemis à l'écran tombent d'un coup (les boss encaissent un quart de leur vie)
const ULTRA_IN := 28                 # entrée : gel, assombrissement, bandes qui se referment, titre
const ULTRA_OUT := 34                # sortie : les bandes s'ouvrent, l'onde de choc balaie l'écran
var ultra_t := 0
var super_frame := 0      # super de Bu : cadre de cinéma sur tout l'écran tant qu'il est > 0
var super_frame_in := 0   # images écoulées depuis l'ouverture du cadre (les bandes glissent depuis les bords)
var ultra_len := 0
var ultra_by: Node2D = null
var shake_was := 0.0
var rewind_used := false
var rewind_by: Player = null
var rewind_on := false     # celui en cours est le rembobinage de combat
var rewind_len := REWIND_LEN
var rewind_cd := 0
var rewinds := 0           # rembobinages de combat dans cette Strate


func _ready() -> void:
	randomize()
	G.reset()
	G.game = self
	if "--training" in OS.get_cmdline_user_args():
		G.mode = "training"
	training = G.mode == "training"
	if not training:
		_load_world()
	if training:
		_build_dojo()
	else:
		_build_level()
		Audio.music(wdata.get("music", "map1"), 0.8)     # ouverture puis boucle sans blanc, jusqu'au boss
	# sol vivant : rats qui grouillent, sous les personnages et les épaves
	ground_fx = Node2D.new()
	add_child(ground_fx)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	for w in ([] if training else WRECKS):
		var wr := Wreck.new()
		wr.setup(w[2], w[0], w[1], w[3], w[4], w[5])
		world.add_child(wr)
		if wdata.get("no_rats", false):
			continue
		var col := RatColony.new()
		col.setup(Vector2(w[0], w[1]), randi_range(6, 9), 75.0, Vector2(0, 26))
		ground_fx.add_child(col)
	for n in ([] if training else RAT_NESTS):
		var col := RatColony.new()
		col.setup(Vector2(n[0], n[1]), randi_range(4, 6), 55.0)
		ground_fx.add_child(col)
	if not training and (wdata.has("manholes") or wdata.has("door") or wdata.has("booths") or wdata.has("cells") or wdata.has("glass") or wdata.has("void_text")):
		street = Street.new()
		ground_fx.add_child(street)
		street.setup(wdata, bg)
		_place_lurkers()
	for ld in ([] if training else wdata.get("lifts", [])):
		var lf := Lift.new()
		lf.setup(ld, LVL, lvl_res, world)
		ground_fx.add_child(lf)
		lifts.append(lf)
	if not lifts.is_empty():
		lift = lifts[0]
	if not training and wdata.has("kairos"):
		kairos = Coeur.new() if wdata.has("coeur") else Kairos.new()
		ground_fx.add_child(kairos)
		kairos.setup(wdata.coeur if wdata.has("coeur") else wdata.kairos, LVL, lvl_res, bg, world)
		bg.move_child(kairos.city, parallax.size())
	if not training and wdata.has("tracks"):
		trains = Trains.new()
		ground_fx.add_child(trains)
		trains.setup(wdata.tracks, LVL, lvl_res, world)
	for po in ([] if training else wdata.get("posts", [])):
		# poteaux et signaux du quai, triés en profondeur : la rame du fond passe derrière eux
		var ps := Sprite2D.new()
		ps.texture = G.load_texture(LVL + str(po[2]) + ".png")
		ps.centered = false
		ps.scale = Vector2.ONE / lvl_res
		ps.offset = Vector2(-ps.texture.get_width() * 0.5, -ps.texture.get_height())
		ps.position = Vector2(po[0], po[1])
		ps.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		world.add_child(ps)
	if not training and wdata.has("jamb"):
		# entrée du repaire : le pilier et le linteau de la porte passent devant les personnages
		var jb := Sprite2D.new()
		jb.texture = G.load_texture(LVL + "door_jamb.png")
		jb.centered = false
		jb.scale = Vector2.ONE / lvl_res
		jb.position = Vector2(wdata.jamb[0], wdata.jamb[1])
		jb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(jb)
		jamb_sp = jb
	fg = Node2D.new()
	fg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(fg)
	if not training:
		_build_foreground()
	if ambient != null and ambient.front != null:
		add_child(ambient.front)    # pluie proche : devant les personnages et le premier plan
	for pr in ([] if training else PROPS):
		var o := Prop.new()
		# la bobine cachée de la Strate (une seule fois : déjà retrouvée, la caisse est vide)
		o.setup(pr[2], "" if pr[3] == "reel" and (G.reels.has(G.world_id) or G.mode != "story") else pr[3])
		for oh in G.OUTFITS:         # une deuxième tenue cachée dans cet objet, tant qu'on ne l'a pas
			var od: Dictionary = G.OUTFITS[oh]
			if od.world == G.world_id and od.how == "loot" and G.mode == "story" and not G.outfit_owned(oh) \
					and int(pr[0]) == od.at[0] and int(pr[1]) == od.at[1]:
				o.drop = "outfit:" + oh
		o.gx = pr[0]
		o.gy = pr[1]
		world.add_child(o)
		o.sync_node()
	for b in ([] if training else BARS.slice(0, 3)):
		var pk := Pickup.new()
		pk.setup("bar", b[0], b[1])
		pk.vz = 0.0
		pk.placed = true
		world.add_child(pk)
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	pause_menu = PauseMenu.new()
	layer.add_child(pause_menu)
	if wdata.has("garage"):
		fade_rect = ColorRect.new()
		fade_rect.color = Color(0, 0, 0, 0)
		fade_rect.size = Vector2(4000, 3000)
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(fade_rect)

	# le boss de la Strate est décodé dès le chargement du niveau (pas d'à-coup quand il arrive)
	var t_pre := Time.get_ticks_msec()
	if not training:
		Enemy.preload_kind("boss")
		for w in waves:
			if "queen" in w.list:
				Enemy.preload_kind("queen")      # la Reine Châssis et ses planches à pied
				Enemy.preload_kind("queen_foot")
			if "captain" in w.list:
				Enemy.preload_kind("captain")
			if "varron" in w.list:
				Enemy.preload_kind("varron")
				Enemy.preload_kind("varron2")
				Enemy.preload_kind("lion")
			for bk in ["croupier", "vault", "aurelio", "batter", "chains", "roller", "rail", "guard", "tracker", "exo", "sniper", "hound", "chemist", "flyer", "raptor", "samurai", "cowboy", "wrestler", "astro"] + CoeurFoes.KINDS + ["editor", "marius"]:
				if bk in w.list:
					Enemy.preload_kind(bk)
			if "aurelio" in w.list:
				Enemy.preload_kind("aurelio2")
	print("[chargement] planches du boss : %d ms" % (Time.get_ticks_msec() - t_pre))
	G.init_slots()
	for i in G.slots.size():
		spawn_player(i, 110 - i * 14, 300 - 16 + ((i * 22) % 48))
	_defis_start()
	_coop_scale(false)          # difficulté : valable dès le premier ennemi
	if Lecons.wanted(self):
		add_child(Lecons.new())
	Engine.time_scale = 0.25 if G.slow else 1.0   # le ralenti choisi dans Options vaut aussi au lancement
	player = players[0]
	if "--rush" in OS.get_cmdline_user_args():
		G.mode = "rush"
	if "--arcade" in OS.get_cmdline_user_args():
		G.mode = "arcade"
	if training:
		_setup_training()
	if G.mode == "rush":
		# BOSS RUSH : on démarre devant l'antre du boss, jauge de super pleine
		waves = [{"trigger": 6600, "list": ["boss", "grunt_r", "thief"]}]
		for i in players.size():
			players[i].gx = 6560 - i * 14
			players[i].meter = G.METER_BAR
		cam_x = clampf(6560 - G.GAME_W * 0.4, 0, G.level_w - G.GAME_W)
	# portrait du HUD : la tête de Nyssa, prise dans sa première image d'attente
	var a: Dictionary = player.anims.idle
	var rs := int(a.get("res", 1))
	var img: Image = Fighter.frame_image(a, 0).get_region(Rect2i((int(a.origin[0]) - 14) * rs, 0, 28 * rs, 24 * rs))
	portrait = ImageTexture.create_from_image(img)
	if G.demo:
		show_help = false
	if "--poses" in OS.get_cmdline_user_args():
		show_help = false
		player.gx = 40
		for k in [["grunt", 250.0], ["brute", 400.0]]:
			var e := Enemy.new()
			e.setup(k[0])
			e.puppet = true
			e.gx = k[1]
			e.gy = 300
			e.facing = -1
			world.add_child(e)
			e.sync_node()
		posing = true
	if "--tour" in OS.get_cmdline_user_args():
		show_help = false
		tour = true
	var starts: Array = Array(OS.get_cmdline_user_args()).filter(func(a): return a.begins_with("--startx=")).map(func(a): return float(a.substr(9)))
	if starts.is_empty() and G.checkpoint.get("world", "") == G.world_id and G.mode == "story":
		starts.append(float(G.checkpoint.x))       # long monde : on repart du point de reprise
		from_checkpoint = true
	for sx: float in starts:
		if true:
			# banc : la partie commence à cette abscisse (vagues déjà passées sautées), ex. --demo --startx=2300 pour l'atelier
			while wave_i < waves.size() and waves[wave_i].trigger < sx - 100.0:
				wave_i += 1
			for i in players.size():
				players[i].gx = sx - i * 14
				for r in G.floors:       # mondes à étages : posé sur l'étage le plus haut à cet endroit
					if r.get("cam", "") != "follow" and sx - i * 14 >= float(r.x0) and sx - i * 14 <= float(r.x1):
						players[i].gy = G.floor_top_at(r, sx - i * 14) + float(r.h) * 0.4
						cam_y = G.floor_top_at(r, sx - i * 14) - G.FLOOR_TOP
						if sx < 2700.0:
							break
			cam_x = clampf(sx - G.GAME_W * 0.4, 0, G.level_w - G.GAME_W)
	for ca in OS.get_cmdline_user_args():
		if ca.begins_with("--chrono="):      # banc : secondes déjà écoulées dans la Strate (avec --startx)
			G.time_frames = int(ca.substr(9)) * 60
	if "--gameover" in OS.get_cmdline_user_args():
		# banc de test de l'écran de fin de partie
		show_help = false
		posing = true
		game_over = true
		G.lives = 0
		G.lives_lost = 3
		player.hp = 0
	if "--victory" in OS.get_cmdline_user_args():
		# banc de test de l'écran de victoire (valeurs de partie fictives)
		show_help = false
		for fa in OS.get_cmdline_user_args():        # --freed=flic : montre la carte « Égaré libéré »
			if fa.begins_with("--freed="):
				for h in Frontend.CARDS:
					if h.id == fa.get_slice("=", 1):
						freed_hero = h
		posing = true
		finished = true
		wave_i = waves.size()
		G.score = 31240
		G.pscore = [17900, 12840, 0, 0]
		G.pkos = [24, 17, 0, 0]
		G.pshards = [66, 45, 0, 0]
		G.best_combo = 46
		G.shards = 111
		G.time_frames = 60 * 251
		player.hp = 92
		kos = 41
	if "--hudtest" in OS.get_cmdline_user_args():
		show_help = false
		posing = true
		G.score = 12450
		G.pscore = [7800, 4650, 0, 0]
		player.meter = 240
		player.hp = 70
		G.combo = 27
		G.combo_timer = 9999
		var e := Boss.new()
		e.setup("boss")
		e.puppet = true
		e.gx = 420
		e.gy = 300
		e.facing = -1
		e.hp = 300
		world.add_child(e)
		e.sync_node()
		focus = e
		focus_t = -9999
	if "--gotest" in OS.get_cmdline_user_args():
		go_timer = 9999         # banc : le « GO » reste affiché
		posing = true
		show_help = false
	if "--combotest" in OS.get_cmdline_user_args():
		# banc de test de la route de jongle : un pillard qui ne riposte pas, Nyssa joue la route
		show_help = false
		posing = true
		player.gx = 250
		player.gy = 300
		wave_i = waves.size()
		var e := Enemy.new()
		e.setup("grunt")
		e.gx = 292
		e.gy = 300
		e.hp = 9999
		e.hp_max = 9999
		e.attack_cd = 1 << 30
		e.cd_mul = 99999.0
		e.spd = 0.0
		world.add_child(e)
		e.sync_node()
		var seq := [[10, "a"], [24, "a"], [38, "a"], [50, "j"],
			[74, "a"], [90, "a"], [104, "j"], [116, "a"], [130, "a"], [144, "da"],
			[176, "a"], [190, "a"], [204, "da"], [222, "j"],
			[246, "a"], [262, "a"], [276, "da"], [306, "a"], [320, "a"], [334, "da"], [352, "j"], [376, "a"], [390, "a"]]
		for it in seq:
			combo_script[it[0]] = it[1]
	if "--airtest" in OS.get_cmdline_user_args():
		# banc : les coups aériens, dans le vide : en plein saut, près du sol, plongée, trois à la suite
		show_help = false
		posing = true
		player.gx = 300
		player.gy = 300
		wave_i = waves.size()
		for it in [[10, "j"], [20, "a"], [64, "j"], [88, "a"], [120, "j"], [134, "da"], [190, "j"], [196, "a"], [206, "a"], [216, "a"], [226, "a"]]:
			combo_script[it[0]] = it[1]
		bench_len = 300
	if "--trainingtest" in OS.get_cmdline_user_args():
		# banc : au dojo, on marche vers les mannequins, combo au sol, super, puis on attend leur retour en place
		posing = true
		for k in 40:
			combo_script[10 + k * 2] = "r"
		for k in 6:
			combo_script[100 + k * 9] = "a"
		combo_script[200] = "s"
		bench_len = 420
	if "--bartest" in OS.get_cmdline_user_args():
		# banc : ramasser une barre de fer à ses pieds puis 9 coups (elle casse au 8e) sur deux pillards
		show_help = false
		posing = true
		player.gx = 200
		player.gy = 300
		wave_i = waves.size()
		var bar := Pickup.new()
		bar.setup("bar", 204, 300)
		bar.vz = 0.0
		world.add_child(bar)
		for i in 2:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = 268 + i * 30
			e.gy = 300
			e.hp = 9999
			e.hp_max = 9999
			e.attack_cd = 1 << 30
			e.cd_mul = 99999.0
			e.spd = 0.0
			world.add_child(e)
			e.sync_node()
		combo_script[20] = "p"
		for k in 9:
			combo_script[60 + k * 26] = "a"
		bench_len = 330
	if "--chargetest" in OS.get_cmdline_user_args():
		# banc : attaque maintenue ≈ 0,9 s puis relâchée (coup chargé) sur trois pillards alignés
		show_help = false
		posing = true
		player.gx = 180
		player.gy = 300
		wave_i = waves.size()
		for i in 3:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = 250 + i * 40
			e.gy = 300 + (i - 1) * 3
			e.hp = 9999
			e.hp_max = 9999
			e.attack_cd = 1 << 30
			e.cd_mul = 99999.0
			e.spd = 0.0
			world.add_child(e)
			e.sync_node()
		for f in range(10, 66, 2):
			combo_script[f] = "a"
		bench_len = 170
	if "--divetest" in OS.get_cmdline_user_args():
		# banc : saut puis ↓+coup (attaque plongée) sur deux pillards au sol, puis une plongée dans le vide (impact)
		show_help = false
		posing = true
		player.gx = 200
		player.gy = 300
		wave_i = waves.size()
		for i in 2:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = 262 + i * 26
			e.gy = 300
			e.hp = 9999
			e.hp_max = 9999
			e.attack_cd = 1 << 30
			e.cd_mul = 99999.0
			e.spd = 0.0
			world.add_child(e)
			e.sync_node()
		combo_script[20] = "j"
		combo_script[34] = "da"
		combo_script[150] = "j"
		combo_script[164] = "da"
		bench_len = 260
	if "--supertest" in OS.get_cmdline_user_args():
		# banc : super au sol puis super aérien sur trois pillards qui ne ripostent pas
		show_help = false
		posing = true
		player.gx = 230
		player.gy = 300
		player.meter = G.METER_MAX
		wave_i = waves.size()
		for i in 3:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = 268 + i * 22
			e.gy = 296 + i * 5
			e.hp = 9999
			e.hp_max = 9999
			e.attack_cd = 1 << 30
			e.cd_mul = 99999.0
			e.spd = 0.0
			world.add_child(e)
			e.sync_node()
		combo_script[20] = "s"
		combo_script[200] = "j"
		combo_script[214] = "s"
		bench_len = 330
	if "--coupstest" in OS.get_cmdline_user_args():
		# banc : tous les coups d'un héros, à la suite, sur quatre pillards qui reviennent sans riposter
		show_help = false
		posing = true
		player.gx = 230
		player.gy = 300
		wave_i = waves.size()
		for i in 4:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = 285 + i * 45
			e.gy = 296 + (i % 3) * 5
			e.hp = 9999
			e.hp_max = 9999
			e.attack_cd = 1 << 30
			e.cd_mul = 99999.0
			world.add_child(e)
			e.sync_node()
		for q in [20, 32, 46, 62]:
			combo_script[q] = "a"
		combo_script[470] = "s"
		combo_script[620] = "j"
		combo_script[634] = "s"
		combo_script[1130] = "t"
		bench_len = 1240
	if "--ultratest" in OS.get_cmdline_user_args():
		# banc : Ultra (déclenché à l'image 30) sur quatre pillards éparpillés
		show_help = false
		posing = true
		player.gx = 200
		player.gy = 300
		wave_i = waves.size()
		for i in 4:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = 250 + i * 70
			e.gy = 290 + (i % 2) * 14
			e.attack_cd = 1 << 30
			e.cd_mul = 99999.0
			world.add_child(e)
			e.sync_node()
		bench_len = 900
	if "--movetest" in OS.get_cmdline_user_args():
		# banc : provocation puis super aérien (taille de Nyssa constante, pieds au sol)
		show_help = false
		posing = true
		player.gx = 300
		player.gy = 300
		player.meter = G.METER_MAX
		wave_i = waves.size()
		combo_script[10] = "t"
		combo_script[90] = "j"
		combo_script[104] = "s"
		bench_len = 220
	if "--walktest" in OS.get_cmdline_user_args():
		# banc : marche, double appui -> course, demi-tour en courant, arrêt (fluidité des départs et des demi-tours)
		show_help = false
		posing = true
		player.gx = 200
		player.gy = 300
		wave_i = waves.size()
		for f in range(10, 220):
			if f <= 50 or (f >= 55 and f <= 57) or (f >= 61 and f <= 120):
				combo_script[f] = "r"
			elif f >= 121 and f <= 180:
				combo_script[f] = "l"
		bench_len = 230
		if "--slidetest" in OS.get_cmdline_user_args():
			# variante : placage d'épaule en pleine course, puis attente (le corps ne doit pas revenir en arrière)
			for f in range(108, 220):
				combo_script.erase(f)
			combo_script[108] = "ra"
	var gt := ""
	for ga in OS.get_cmdline_user_args():
		if ga.begins_with("--grabtest"):
			gt = ga.get_slice("=", 1) if "=" in ga else "genou"
	if gt != "":
		# banc de test de la saisie : marcher contre un Pillard, 2 genoux, puis genou / projection avant / arrière ;
		# un 2e Pillard plus loin pour la projection « bowling »
		show_help = false
		posing = true
		player.gx = 262
		player.gy = 300
		wave_i = waves.size()
		for ex in [292, 392]:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = ex
			e.gy = 300
			e.hp = 9999
			e.hp_max = 9999
			e.attack_cd = 1 << 30
			e.cd_mul = 99999.0
			e.spd = 0.0
			e.entering = false
			world.add_child(e)
			e.sync_node()
		if gt == "r2":
			# R2 à distance (Pillard à 45 px, derrière le joueur) : empoignade, puis on ne fait rien -> il se libère
			player.facing = 1
			for e in get_tree().get_nodes_in_group("enemies"):
				e.gx = 217 if e.gx < 300 else 500
			combo_script[20] = "g"
		elif gt == "saut":
			# double saut, puis coup de poing vers la droite et demi-tour vers la gauche en plein coup
			for e in get_tree().get_nodes_in_group("enemies"):
				e.gx = 222 if e.gx < 300 else 500
			combo_script[20] = "j"
			combo_script[36] = "j"
			combo_script[120] = "a"
			combo_script[124] = "l"
		elif gt == "largage":
			# super aérien de Gravel entre deux Pillards : ils ne doivent décoller qu'avec l'explosion au sol
			player.meter = G.METER_MAX
			for e in get_tree().get_nodes_in_group("enemies"):
				e.gx = 222 if e.gx < 300 else 300
			combo_script[20] = "j"
			combo_script[30] = "s"
		else:
			for f in range(10, 30, 3):
				combo_script[f] = "r"
			combo_script[44] = "a"
			combo_script[64] = "a"
			combo_script[90] = {"genou": "a", "avant": "ra", "arriere": "la", "lacher": "u"}[gt]
			if gt == "lacher":
				for f in range(93, 120, 3):
					combo_script[f] = "u"
		bench_len = 230
	if "--bosstest" in OS.get_cmdline_user_args():
		# banc de test du boss : Nyssa immobile et increvable, Moignon déroule son pattern (phase 2 à mi-parcours)
		show_help = false
		posing = true
		bench_len = 1500
		player.gx = 200
		player.gy = 300
		player.hp = 999999
		wave_i = waves.size()
		var b := Boss.new()
		b.setup("boss")
		b.gx = 470
		b.gy = 296
		world.add_child(b)
		b.sync_node()
		if "--fight" in OS.get_cmdline_user_args():
			for f in range(120, 1500, 14):
				combo_script[f] = "a"
	if "--wrecktest" in OS.get_cmdline_user_args():
		# banc : une épave et ses rats, Nyssa à distance (puis elle s'approche à la fin)
		show_help = false
		posing = true
		player.gx = 470
		player.gy = 262
		wave_i = waves.size()
	if "--dodgetest" in OS.get_cmdline_user_args():
		# banc de test de l'esquive : Nyssa enchaîne des coups sur une Patineuse
		show_help = false
		posing = true
		player.gx = 250
		player.gy = 300
		wave_i = waves.size()
		var e := Enemy.new()
		e.setup("skater")
		e.gx = 300
		e.gy = 300
		e.hp = 9999
		e.hp_max = 9999
		e.attack_cd = 1 << 30
		e.cd_mul = 99999.0
		e.spd = 0.0
		world.add_child(e)
		e.sync_node()
		for f in range(10, 400, 55):
			combo_script[f] = "a"
	if "--proptest" in OS.get_cmdline_user_args():
		# banc de test : variantes d'ennemis alignées + la joueuse qui frappe un baril
		show_help = false
		posing = true
		player.gx = 380
		player.gy = 262
		var x := 60.0
		for k in ["grunt", "thief", "skater", "grunt_r", "brute", "brute_v"]:
			var e := Enemy.new()
			e.setup(k)
			e.puppet = true
			e.gx = x
			e.gy = 330
			world.add_child(e)
			e.sync_node()
			x += 90 if k.begins_with("brute") else 72


# ------------------------------------------------------------------ défis des deuxièmes tenues (G.OUTFITS)
func _defis_start() -> void:
	if training or G.mode != "story":
		return
	for p in players:
		var d: Dictionary = G.OUTFITS.get(p.hero_id, {})
		if d.get("how", "") == "defi" and d.world == G.world_id and not G.outfit_owned(p.hero_id) and (not p.bot or G.demo):
			# reprise en route : seul l'enchaînement se juge encore
			defis.append({"hero": p.hero_id, "p": p, "st": "rate" if from_checkpoint and d.defi != "combo" else "on", "t": 0})


func _defis_tick() -> void:
	for f in defis:
		f.t += 1
		if f.st != "on":
			continue
		var lost := false
		match G.OUTFITS[f.hero].defi:
			"vie":
				lost = f.p.lives_lost > 0 or f.p.lives <= 0 or rewind_used or rewinds > 0
			"temps":
				lost = G.time_frames >= G.DEFI_TIME
			"jeun":
				lost = f.p.ate
			"combo":
				if G.combo >= G.DEFI_COMBO:
					_defi_won(f)
		if lost:
			f.st = "rate"
			f.t = 0


## Fin de la Strate : les défis encore tenus sont gagnés
func _defis_end() -> void:
	for f in defis:
		if f.st == "on" and G.OUTFITS[f.hero].defi != "combo":
			_defi_won(f)


func _defi_won(f: Dictionary) -> void:
	f.st = "gagne"
	f.t = 0
	if G.win_outfit(f.hero):
		outfit_won(f.hero)


## Une deuxième tenue vient d'être trouvée ou gagnée : bandeau tout de suite, carte à l'écran de victoire
func outfit_won(id: String) -> void:
	outfits_new.append(id)
	outfit_t = 210
	print("[tenue] %s f=%d" % [id, frame])


## Retour au cinéma-refuge (choix de l'Égaré et des Strates), sans repasser par le logo
func to_paladium() -> void:
	G.checkpoint = {}
	get_tree().paused = false
	Engine.time_scale = 1.0
	if victory() and G.world_id == G.LAST_WORLD and G.mode == "story" and not G.demo:      # bout de l'histoire : le générique d'abord
		get_tree().change_scene_to_file("res://scenes/generique.tscn")
		return
	G.skip_splash = true
	get_tree().change_scene_to_file("res://scenes/boot.tscn")


func victory() -> bool:
	return finished and get_tree().get_nodes_in_group("enemies").is_empty()


func _proptest_tick() -> void:
	if frame % 26 == 5 and player.state != G.ST.ATTACK:
		player.facing = 1
		player.move_start("jab3" if frame > 60 else "jab1")


## ENTRAÎNEMENT : le dojo caché dans l'ancien cinéma, un seul écran (décor peint par Higgsfield)
func _build_dojo() -> void:
	G.level_w = G.GAME_W
	zones = []
	bg = Node2D.new()
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(bg)
	var sp := Sprite2D.new()
	sp.texture = G.load_texture("res://assets/levels/dojo/dojo.png")
	sp.centered = false
	sp.scale = Vector2.ONE * (float(G.GAME_W) / sp.texture.get_width())
	bg.add_child(sp)


## Trois mannequins qui encaissent sans riposter, vie et super des joueurs toujours pleines
const DUMMY_X := [330.0, 420.0, 510.0]
const DUMMY_Y := [300.0, 270.0, 330.0]
var dummies: Array = []
var train_best := 0                 # meilleur combo de la séance
var train_dmg := 0                  # dégâts du combo en cours / du dernier combo
var _train_new := true


func _setup_training() -> void:
	waves = []
	wave_i = 0
	for i in players.size():
		players[i].gx = 150 - i * 20
		players[i].gy = 300 - 16 + ((i * 22) % 48)
		players[i].meter = G.METER_MAX
	for i in DUMMY_X.size():
		dummies.append(_spawn_dummy(i))


func _spawn_dummy(i: int) -> Enemy:
	var e := Enemy.new()
	e.setup("grunt")
	e.gx = DUMMY_X[i]
	e.gy = DUMMY_Y[i]
	e.hp = 9999
	e.hp_max = 9999
	e.attack_cd = 1 << 30
	e.cd_mul = 99999.0
	e.spd = 0.0
	e.facing = -1
	world.add_child(e)
	e.sync_node()
	return e


func _training_tick() -> void:
	for p in players:
		p.hp = p.hp_max
		p.meter = G.METER_MAX
	var dealt := 0
	for i in dummies.size():
		var e: Enemy = dummies[i]
		if not is_instance_valid(e) or e.state == G.ST.DEAD:
			dummies[i] = _spawn_dummy(i)
			continue
		dealt += maxi(0, e.get_meta("prev_hp", e.hp) - e.hp)
		# il ne tombe jamais à zéro, et remis sur pied il revient à sa place
		if e.hp < 4000:
			e.hp = e.hp_max
		e.set_meta("prev_hp", e.hp)
		if e.state == G.ST.IDLE and absf(e.gx - DUMMY_X[i]) > 4.0:
			e.gx += signf(DUMMY_X[i] - e.gx) * minf(1.5, absf(DUMMY_X[i] - e.gx))
			e.facing = -1
	# dégâts du combo : on repart de zéro au premier coup d'un nouveau combo
	if dealt > 0:
		if _train_new:
			train_dmg = 0
			_train_new = false
		train_dmg += dealt
	if G.combo == 0:
		_train_new = true
	train_best = maxi(train_best, G.combo)


## Porte du repaire : les héros s'arrêtent devant, se retournent et entrent ; fondu au noir, puis la salle du boss
## Position à l'écran de la porte du garage quand il ne reste qu'à y entrer (GO flèche vers le haut), sinon -1
func garage_go_x() -> float:
	if fade_rect == null or garage_st != 0 or tour or locked or wave_i != waves.size() - 1:
		return -1.0
	var sx: float = wdata.garage[0] - cam_x
	return sx if sx > 60.0 and sx < G.GAME_W - 60.0 else -1.0


func _garage_tick(lead: float) -> void:
	if fade_rect == null or garage_st == 4 or tour:
		return
	var gd: Array = wdata.garage        # [x de la porte, y devant la porte, x d'arrivée dans le repaire, x de la caméra]
	if garage_st == 0:
		if locked or wave_i != waves.size() - 1 or lead < gd[0] - 70.0:
			return
		if not get_tree().get_nodes_in_group("enemies").is_empty():
			return
		var ps := alive_players()
		for i in ps.size():
			var p = ps[i]
			p.cine = "walk"
			p.cine_t = 0
			p.cine_to = Vector2(gd[0] + (i - (ps.size() - 1) * 0.5) * 26.0, gd[1])
			p.held = null
		garage_st = 1
		garage_t = 0
		return
	garage_t += 1
	if garage_st == 1:
		var done := true
		for p in players:
			if p.cine != "" and not (p.cine == "enter" and p.cine_t > p.cine_len()):
				done = false
		if done or garage_t > 600:
			garage_st = 2
			garage_t = 0
	elif garage_st == 2:
		fade_rect.color.a = minf(1.0, garage_t / 30.0)
		if garage_t == 45:
			var ps := alive_players()
			for i in players.size():
				var p = players[i]
				p.cine = ""
				p.alpha = 1.0
				p.state = G.ST.IDLE
				p.facing = 1
				p.gx = gd[2] + i * 22.0
				p.gy = 300.0 + (i % 2) * 16.0
				p.invuln = 60
				p.sync_node()
			cam_x = gd[3]
			cam.position.x = cam_x
			garage_st = 3
			garage_t = 0
	elif garage_st == 3:
		fade_rect.color.a = maxf(0.0, 1.0 - garage_t / 35.0)
		if garage_t >= 35:
			garage_st = 4


## Néon-Boulevard : ceux qui attendent avant la vague, au téléphone dans une cabine ou adossés à un mur
func _place_lurkers() -> void:
	for i in waves.size():
		var w: Dictionary = waves[i]
		if w.has("booth") and not street.spawners.is_empty():
			var b = street.booth_near(w.trigger + 250.0, true)   # une cabine = un seul ennemi
			if b != null and absf(b.x - (w.trigger + 250.0)) < 500.0:
				var e := Enemy.new()
				e.setup(w.booth)
				e.gx = b.x
				e.gy = G.FLOOR_TOP + 4.0
				e.wave_idx = i
				e.lurk_start("phone")
				street.hold_booth(b.x)
				world.add_child(e)
		for a in w.get("ambush", []):
			var e := Enemy.new()
			e.setup("biker")
			e.gx = a[0]
			e.gy = a[1]
			e.lurk_start("lean")
			world.add_child(e)


## Banc --duel=<ennemi>
func _duel_tick() -> void:
	if "--finale" in OS.get_cmdline_user_args():
		# banc : --finale : vraie dernière vague du niveau, ennemis affaiblis, jusqu'à l'écran de victoire
		if frame == 2:
			wave_i = waves.size() - 1
			player.bot = true
			player.hp = 100
			set_meta("subi", 0)
		if not victory():
			set_meta("subi", int(get_meta("subi", 0)) + maxi(0, 100 - player.hp))     # dégâts encaissés depuis le début
		player.hp = 100
		for e in get_tree().get_nodes_in_group("enemies"):
			if "--full" in OS.get_cmdline_user_args():
				break
			e.hp = mini(e.hp, 8)
		if frame % 100 == 0:
			print("[finale] f=%d vague=%d/%d ennemis=%s fini=%s victoire=%s" % [frame, wave_i, waves.size(), get_tree().get_nodes_in_group("enemies").map(func(e): return "%s:%d(%d,%d,%d e%d)" % [e.kind, e.hp, e.gx, e.gy, e.gz, e.state]), finished, victory()])
			print("   subi=%d joueur %d,%d,%d etat=%d cam=%d jetons=%d" % [int(get_meta("subi", 0)), player.gx, player.gy, player.gz, player.state, cam_x, G.tokens])
		if G.shots_dir != "" and frame % 4 == 0:
			get_viewport().get_texture().get_image().save_png("%s/d%05d.png" % [G.shots_dir, frame])
		if frame >= 3000:
			get_tree().quit()
	for sa in OS.get_cmdline_user_args():
		# banc : --duel=shield (ou net, varron...) : un seul ennemi contre un joueur piloté par l'ordinateur, qui ne meurt pas
		if not sa.begins_with("--duel="):
			continue
		if frame == 2:
			wave_i = waves.size()
			spawn_queue.clear()
			# plusieurs noms séparés par des virgules : les autres arrivent en renfort
			var ks := sa.trim_prefix("--duel=").split(",")
			for i in range(1, ks.size()):
				var dx := Enemy.new()
				dx.setup(ks[i])
				dx.gx = player.gx + [-200.0, 330.0, 380.0, -260.0][(i - 1) % 4]
				dx.gy = player.gy + 12.0 * i
				world.add_child(dx)
			var du := Enemy.new()
			du.setup(ks[0])
			if "--half" in OS.get_cmdline_user_args():
				du.hp = du.hp_max / 2 - 1       # directement à la seconde phase du boss
			for q in ["2", "3"]:
				if "--jauge=" + q in OS.get_cmdline_user_args():
					du.set_meta("jauge", int(q))      # le Patron, directement à cette jauge
			if "--low" in OS.get_cmdline_user_args():
				du.hp = 12                      # fin de combat : victoire
			if du.kind in ["net", "raptor", "flyer", "exo", "samurai", "cowboy", "wrestler", "astro"] + CoeurFoes.KINDS:
				du.throw_cd = 1                 # le filet part tout de suite
			du.gx = player.gx + 260.0
			du.gy = player.gy
			world.add_child(du)
			player.bot = true
		player.hp = maxi(player.hp, 60)
		if victory() and frame % 60 == 0:
			print("[duel] f=%d VICTOIRE" % frame)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.move != null and e.mframe == 1:
				print("[duel] f=%d %s coup %s" % [frame, e.kind, e.move.name])
			if frame % 200 == 0:
				print("[duel] f=%d %s pv=%d/%d etat=%d garde=%d %s" % [frame, e.kind, e.hp, e.hp_max, e.state, e.guard, e.vstat])
		if G.shots_dir != "" and frame % 4 == 0:
			get_viewport().get_texture().get_image().save_png("%s/d%05d.png" % [G.shots_dir, frame])
		if frame == 3000:
			get_tree().quit()


## Banc --holetest (avec --world=neon) : arène du club, renforts par la porte, un ennemi puis le joueur tombent dans une plaque
func _holetest_tick() -> void:
	if "--boothtest" in OS.get_cmdline_user_args():
		_boothtest_tick()
		return
	if "--splashtest" in OS.get_cmdline_user_args() and street != null:
		# plongeon : le joueur est posé au bord de la trappe ouverte la plus proche, puis y glisse ; captures rapprochées
		if frame == 40:
			for e in get_tree().get_nodes_in_group("enemies"):
				e.queue_free()
			var best = null
			for h in street.holes:
				if h[1] and (best == null or absf(h[0].x - player.gx) < absf(best[0].x - player.gx)):
					best = h
			if best != null:
				player.gx = best[0].x
				player.gy = best[0].y
				cam_x = clampf(best[0].x - G.GAME_W * 0.5, 0.0, 100000.0)
		if G.shots_dir != "" and frame >= 40 and frame <= 130 and frame % 4 == 0:
			get_viewport().get_texture().get_image().save_png("%s/w%05d.png" % [G.shots_dir, frame])
		if frame == 140:
			get_tree().quit()
		return
	if "--captaintest" in OS.get_cmdline_user_args():
		# salle des pompes : le Capitaine Sel contre un joueur piloté par l'ordinateur (qui ne meurt pas)
		if frame == 2:
			garage_st = 4
			wave_i = waves.size() - 1
			for e in world.get_children():
				if e is Enemy:
					e.queue_free()
			player.bot = true
			player.gx = float(wdata.garage[2])
			cam_x = float(wdata.garage[3])
		player.hp = maxi(player.hp, 60)
		if frame % 900 == 700:
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.kind != "captain":
					e.queue_free()
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.kind != "captain":
				continue
			if e.move != null and e.mframe == 1:
				print("[capitaine] f=%d coup %s" % [frame, e.move.name])
			if frame % 120 == 0:
				print("[capitaine] f=%d pv=%d/%d etat=%d ennemis=%d joueur=%d actions %s" % [frame, e.hp, e.hp_max, e.state, get_tree().get_nodes_in_group("enemies").size(), player.hp, e.cstat])
			if frame % 200 == 0 and e.invuln == 0 and e.state != G.ST.DEAD:
				e.take_hit(player, Moves.get_move("jab1"))
			if G.shots_dir != "" and e.move != null and e.move.name in ["e_cslam", "e_chook"] and e.mframe % 10 == 0:
				get_viewport().get_texture().get_image().save_png("%s/c%05d.png" % [G.shots_dir, frame])
		if G.shots_dir != "" and frame % 120 == 0:
			get_viewport().get_texture().get_image().save_png("%s/q%05d.png" % [G.shots_dir, frame])
		if frame == 3000 or victory():
			print("[capitaine] fin f=%d victoire=%s" % [frame, victory()])
			get_tree().quit()
		return
	if "--queentest" in OS.get_cmdline_user_args():
		# salle du boss : la Reine Châssis contre un joueur piloté par l'ordinateur (qui ne meurt pas)
		if frame == 2:
			garage_st = 4
			wave_i = waves.size() - 1
			for e in world.get_children():
				if e is Enemy:
					e.queue_free()
			player.bot = true
			player.gx = 8180.0
			cam_x = 8082.0
		player.hp = maxi(player.hp, 60)
		if frame % 900 == 700:
			# le bot ne bat pas les sbires : on les retire pour voir la Reine en rappeler
			for e in get_tree().get_nodes_in_group("enemies"):
				if not e.queen:
					e.queue_free()
		if frame % 25 == 0:
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.queen and e.riding and e.hp > e.hp_max * 0.6:
					e.hp = int(e.hp_max * 0.6)
				if e.queen and (e.riding or frame % 100 == 0) and e.invuln == 0 and e.state != G.ST.DEAD and (not e.riding or e.ride_phase == 0):
					e.take_hit(player, Moves.get_move("jab1"))
		if frame % 60 == 0:
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.queen:
					print("[reine] cam=%d lock=%s/%d arene=%d-%d" % [cam_x, locked, lock_x, G.arena_l, G.arena_r])
					print("[reine] f=%d pv=%d/%d moto=%s kind=%s coup=%s etat=%d passes=%d ennemis=%d joueur=%d" % [frame, e.hp, e.hp_max, e.riding, e.kind, e.atk_move, e.state, e.passes, get_tree().get_nodes_in_group("enemies").size(), player.hp])
					print("[reine] actions %s" % e.qstat)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.queen and e.pull_t == e.PULL_LEN - 1:
				print("[reine] f=%d tire la chaine" % frame)
			if e.queen and e.pull_t > 0 and G.shots_dir != "" and e.pull_t % 12 == 0:
				get_viewport().get_texture().get_image().save_png("%s/p%05d.png" % [G.shots_dir, frame])
			if e.queen and e.move != null and e.mframe == 1:
				print("[reine] f=%d attaque %s" % [frame, e.move.name])
		if G.shots_dir != "" and frame % 120 == 0:
			get_viewport().get_texture().get_image().save_png("%s/q%05d.png" % [G.shots_dir, frame])
		if G.shots_dir != "" and frame % 8 == 0 and world.get_children().any(func(n): return n is Projectile and n.kind == "tire" and n.t > 0):
			get_viewport().get_texture().get_image().save_png("%s/r%05d.png" % [G.shots_dir, frame])
		if frame == 3600 or victory():
			print("[reine] fin f=%d victoire=%s" % [frame, victory()])
			get_tree().quit()
		return
	if "--garagetest" in OS.get_cmdline_user_args():
		# devant le repaire : dernière vague, les héros entrent de dos, fondu, salle du boss
		if frame == 2:
			wave_i = waves.size() - 1
			player.gx = 7560.0
			player.gy = 272.0
			cam_x = 7420.0
			for e in world.get_children():
				if e is Enemy:
					e.queue_free()
		if frame < 130:
			player.gx = minf(player.gx + 2.0, 7790.0)
		if frame % 30 == 0:
			print("[garage] f=%d etat=%d cine=%s x=%d y=%d cam=%d noir=%.2f vague=%d verrou=%s" % [frame, garage_st, player.cine, player.gx, player.gy, cam_x, fade_rect.color.a, wave_i, locked])
		if G.shots_dir != "" and frame % 8 == 0:
			get_viewport().get_texture().get_image().save_png("%s/g%05d.png" % [G.shots_dir, frame])
		if frame == 600:
			get_tree().quit()
		return
	if "--ridetest" in OS.get_cmdline_user_args():
		# vague du motard, du Molotov et du videur (6e vague) : on regarde charger, lancer, cogner
		if frame == 2:
			wave_i = 6
			player.gx = 5050.0
			player.gy = 300.0
			cam_x = 4850.0
		if frame == 20:
			player.gx = 5110.0
		if frame % 60 == 0:
			var ls: Array = []
			for e in get_tree().get_nodes_in_group("enemies"):
				ls.append("%s(%s x=%d st=%d hp=%d%s)" % [e.variant, e.kind, e.gx, e.state, e.hp, " moto" if e.riding else ""])
			print("[moto] f=%d pv=%d %s fx=%d" % [frame, player.hp, ", ".join(ls), world.get_children().filter(func(n): return n is Projectile).size()])
			player.hp = player.hp_max
		if frame == 900:
			get_tree().quit()
		if G.shots_dir != "" and frame % 6 == 0 and frame < 600:
			get_viewport().get_texture().get_image().save_png("%s/r%05d.png" % [G.shots_dir, frame])
		return
	if frame == 2:
		player.gx = 2950.0
		player.gy = 300.0
		cam_x = 2650.0
		wave_i = 3
	if frame == 40 or frame == 70:
		print("[trou] f=%d ennemis=%d portes=%s" % [frame, get_tree().get_nodes_in_group("enemies").size(), street.spawners.map(func(s): return s.open_t)])
	if frame == 90:
		var e = get_tree().get_nodes_in_group("enemies")[0]
		e.entering = false
		e.gx = 2784.0
		e.gy = 318.0
		set_meta("victim", e.get_instance_id())
	if frame == 92:
		e_print("poussé vers le trou")
	if frame == 150:
		print("[trou] KO=%d victime vivante=%s" % [kos, is_instance_id_valid(get_meta("victim"))])
		player.invuln = 0
		player.gx = 2780.0
		player.gy = 318.0
		set_meta("hp0", player.hp)
	if frame == 220:
		print("[trou] joueur pv %d -> %d / %d, état=%d, x=%.0f" % [get_meta("hp0"), player.hp, player.hp_max, player.state, player.gx])
		get_tree().quit()
	if G.shots_dir != "" and frame % 10 == 0:
		get_viewport().get_texture().get_image().save_png("%s/h%05d.png" % [G.shots_dir, frame])


## Banc --boothtest : le Surineur au téléphone dans la cabine, l'embuscade adossée au mur, puis la mêlée
func _boothtest_tick() -> void:
	if frame == 2:
		wave_i = 2
		player.gx = 1760.0
		player.gy = 300.0
		cam_x = 1550.0
	if frame == 30:
		player.gx = 1830.0
	if frame in [3, 40, 80, 120, 200, 400, 700]:
		var ls: Array = []
		for e in world.get_children():
			if e is Enemy:
				ls.append("%s(%s%s x=%d st=%d)" % [e.variant, e.lurk, ("+" + str(e.lurk_out)) if e.lurk_out > 0 else "", e.gx, e.state])
		print("[cabine] f=%d vague=%d %s" % [frame, wave_i, ", ".join(ls)])
	if frame == 700:
		get_tree().quit()
	if G.shots_dir != "" and frame % 10 == 0 and frame < 300:
		get_viewport().get_texture().get_image().save_png("%s/b%05d.png" % [G.shots_dir, frame])


func e_print(msg: String) -> void:
	print("[trou] f=%d %s" % [frame, msg])


## Données de la Strate : assets/levels/<monde>/world.json remplace les vagues, objets et noms des Ferrailles
func _load_world() -> void:
	LVL = G.lvl_dir()
	if not FileAccess.file_exists(LVL + "world.json"):
		return
	wdata = G.load_json(LVL + "world.json")
	G.floors = wdata.get("regions", [])
	for k in ["waves", "bars", "props", "wrecks", "rat_nests", "zone_names"]:
		if not wdata.has(k):
			continue
		match k:
			"waves": waves = wdata.waves
			"bars": BARS = wdata.bars
			"props": PROPS = wdata.props
			"wrecks": WRECKS = wdata.wrecks
			"rat_nests": RAT_NESTS = wdata.rat_nests
			"zone_names": ZONE_NAMES = wdata.zone_names


## Le niveau est fait de couches : ciel, ville lointaine, montagnes de ferraille, sol, rue
func _build_level() -> void:
	var meta: Dictionary = G.load_json(LVL + "level.json")
	G.level_w = int(meta.level_w)
	zones = meta.zones
	bg = Node2D.new()
	add_child(bg)
	# décor haute définition : textures en R pixels par unité de jeu, découpées en bandes
	lvl_res = float(meta.get("res", 1))
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var plans := {}
	for l in meta.layers:
		var ly := _layer(l[0], meta)
		bg.add_child(ly)
		plans[l[0]] = ly
		parallax.append([ly, float(l[1]), float(l[2]) if l.size() > 2 else 0.0])
	var gr := _layer("ground", meta)
	gr.position.y = meta.floor_y
	bg.add_child(gr)
	var st_ly := _layer("street", meta)
	var cuts: Array = meta.get("street_ys", [])     # grandes cartes : chaque tranche est rognée en haut et en bas
	for i in cuts.size():
		st_ly.get_child(i).position.y = float(cuts[i])
	st_ly.position.y = float(meta.get("street_y", 0))     # mondes à étages : la carte monte au-dessus de l'écran de départ
	bg.add_child(st_ly)
	if FileAccess.file_exists(LVL + "vie.json"):
		bg.add_child(Vie.make(st_ly, lvl_res))       # engrenages, débris, énergie : le décor peint s'anime
	if Vortex.LIST.has(G.world_id):
		bg.add_child(Vortex.make(st_ly, lvl_res))    # portails et cœurs : les tourbillons peints tournent
	if wdata.has("ride"):
		# la ville qui défile, entre le ciel et le décor fixe
		ride = Ride.new()
		ride.setup(wdata.ride, LVL, lvl_res)
		bg.add_child(ride)
		bg.move_child(ride, parallax.size())
	var alive: Array = G.load_json(LVL + "ambient.json").get("living", []) if FileAccess.file_exists(LVL + "ambient.json") else []
	for v in alive:
		# eau et feu animés par-dessus leur image peinte, dans le calque où ils sont peints
		var host := st_ly
		for i in meta.layers.size():
			if meta.layers[i][0] == v.layer:
				host = parallax[i][0]
		var lv := Living.make(v, lvl_res)
		if host == st_ly:
			lv.position.y -= st_ly.position.y
		host.add_child(lv)
	if G.world_id != "coeur":
		plans["street"] = st_ly
		Souffle.make(bg, plans, lvl_res)             # nuages, fenêtres, lampes, feuillages : les fonds peints respirent
	var amb := Ambient.new()
	amb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.add_child(amb)
	ambient = amb



func _layer(name: String, meta: Dictionary) -> Node2D:
	var root := Node2D.new()
	var x := 0.0
	for i in int(meta.chunks[name]):
		var sp := Sprite2D.new()
		sp.texture = G.load_texture(LVL + "%s_%d.png" % [name, i])
		sp.centered = false
		sp.scale = Vector2.ONE / lvl_res
		sp.position.x = x
		x += sp.texture.get_width() / lvl_res
		root.add_child(sp)
	return root


## Premier plan : poteaux, chaîne, herbes sombres qui défilent plus vite que l'action
func _build_foreground() -> void:
	var n := 0
	while FileAccess.file_exists(LVL + "fg_%d.png" % n) or ResourceLoader.exists(LVL + "fg_%d.png" % n):
		n += 1
	if n == 0:
		return
	var x := 700.0
	var i := 0
	var span := (G.level_w - G.GAME_W) * 1.3 + G.GAME_W
	while x < span:
		var sp := Sprite2D.new()
		sp.texture = G.load_texture(LVL + "fg_%d.png" % (i % n))
		sp.centered = false
		sp.scale = Vector2.ONE / lvl_res
		var h := sp.texture.get_height() / lvl_res
		# la chaîne pend du haut de l'écran, le reste pousse depuis le bas
		sp.position.y = -6 if (i % n) == int(wdata.get("fg_hang", 2)) else G.GAME_H + 14 - h
		fg.add_child(sp)
		fg_items.append([sp, x])
		x += randf_range(820, 1250)
		i += 1


func zone_name() -> String:
	var cx := cam_x + G.GAME_W / 2.0
	var nm := ""
	for z in zones:
		if cx >= z.x:
			nm = ZONE_NAMES.get(z.name, "")
	return nm


## Les épaves bloquent le passage : on est repoussé hors de leur emprise.
## Un ennemi bloqué de face glisse en profondeur pour faire le tour.
func block(f: Fighter) -> void:
	for w in get_tree().get_nodes_in_group("wrecks"):
		var axis: String = w.push_out(f, f.body_w * 0.5)
		if axis == "x" and f is Enemy and (f.state == G.ST.WALK or f.state == G.ST.IDLE):
			var b: Array = w.box()
			var up: bool = f.gy < (b[2] + b[3]) * 0.5
			f.gy += -1.4 if up else 1.4


## COOP : la difficulté suit le nombre de joueurs encore en jeu.
## Par joueur en plus : +50 % d'ennemis dans la vague, +35 % de PV, +12 % de dégâts, un attaquant simultané de plus.
func _coop_n() -> int:
	return alive_players().size()


func _coop_scale(new_wave := true) -> void:
	var n := _coop_n()
	G.max_tokens = maxi(1, G.MAX_TOKENS + (n - 1) + (1 if G.mode == "arcade" else 0) + int(G.dif("tok")))
	G.tokens = G.max_tokens
	G.foe_dmg = (1.0 + 0.12 * (n - 1)) * (1.2 if G.mode == "arcade" else 1.0) * G.dif("dmg")
	if n <= 1 or not new_wave:
		return
	var pool: Array = spawn_queue.filter(func(k): return not (k in BOSSES))
	var extra := roundi(pool.size() * 0.5 * (n - 1))
	for i in extra:
		spawn_queue.append(pool[i % pool.size()])


const BOSSES := ["boss", "queen", "captain", "varron", "aurelio", "rail", "regent", "patron", "editor", "marius"]
const DIVER_LAST := 300          # 5 s : délai avant que les Plongeurs restants sortent d'eux-mêmes
const DIVER_NEAR := 70.0         # un héros passe à moins de 70 px d'une trappe ouverte : un Plongeur en jaillit
var diver_wait := 0
var diver_cd := 0


## Le Bas-Port : les Plongeurs attendent sous l'eau. L'un d'eux jaillit dès qu'un héros passe près d'une trappe
## ouverte à l'écran ; sinon ils sortent en dernier, 5 s après que tous les autres sont arrivés.
func _diver_tick() -> void:
	if street == null or not ("diver" in spawn_queue):
		return
	diver_wait += 1
	diver_cd -= 1
	if diver_cd <= 0 and diver_wait < DIVER_LAST:
		for p in alive_players():
			var tr = street.trap_close(p.gx, p.gy, DIVER_NEAR, lock_x, lock_x + G.GAME_W)
			if tr != null:
				spawn_queue.erase("diver")
				spawn_enemy("diver", tr)
				diver_cd = 50      # un seul à la fois par trappe
				return


func spawn_enemy(k: String, trap: Variant = null) -> void:
	var side := -1 if randf() < 0.5 else 1
	var x := lock_x - 30 if side < 0 else lock_x + G.GAME_W + 30
	if x < 0:
		x = lock_x + G.GAME_W + 30
	var e: Enemy = Boss.new() if k == "boss" else Enemy.new()
	e.setup(k)
	var n := _coop_n()
	var hp_k := (1.0 + 0.35 * (n - 1)) * (1.25 if G.mode == "arcade" else 1.0) * G.dif("hp")
	if hp_k != 1.0:
		e.hp = roundi(e.hp * hp_k)
		e.hp_max = e.hp
	e.gx = x
	var sbd := G.band(clampf(x, lock_x, lock_x + G.GAME_W), players[0].gy if trains != null else lock_y + 300.0)
	e.gy = randf_range(sbd.x + 10, sbd.y - 10)
	if trains != null:
		e.gy = trains.safe_y(clampf(x, lock_x, lock_x + G.GAME_W), e.gy)      # personne n'entre par la voie
	if lock_alley:
		# allée verticale : il arrive par le haut ou par le bas de l'écran, entre les murs
		var ar: Dictionary = G.floor_region(players[0].gx, players[0].gy) if G.floor_region(players[0].gx, players[0].gy) != null else {}
		for r in G.floors:
			if r.get("cam", "") == "follow" and lock_y + 300.0 >= float(r.top) and lock_y <= float(r.top) + float(r.h):
				ar = r
		if not ar.is_empty():
			e.gy = clampf(lock_y - 12.0 if side < 0 else lock_y + G.GAME_H + 70.0, float(ar.top) + 4, float(ar.top) + float(ar.h) - 4)
			e.gx = randf_range(float(ar.x0) + 24, float(ar.x1) - 24) + G.floor_dx(ar, e.gy)
			e.entering = false
	if ride != null and ride.rolling():
		# sur la rame lancée : ils sautent des passerelles qui enjambent la voie
		e.gx = clampf(players[0].gx + side * randf_range(110, 230), maxf(lock_x, ride.x0) + 40, minf(lock_x + G.GAME_W, ride.x1) - 40)
		e.gx = ride.solid_x(e.gx)
		e.gy = randf_range(sbd.x + 8, sbd.y - 34)
		e.gz = 250.0
		e.dropping = true
		e.entering = false
		e.facing = 1 if players[0].gx >= e.gx else -1
		world.add_child(e)
		return
	# monte-charge : ils sautent des paliers sur la plateforme
	if lift != null and lift.riding:
		var lr := lift.reg
		e.gx = clampf(players[0].gx + side * randf_range(110, 200), float(lr.x0) + 130, float(lr.x1) - 130)
		if lift.twin:
			# une fois sur deux ils se posent en face, et devront bondir
			var sd := lift.side_of(players[0].gx) * (-1 if randf() < 0.65 else 1)
			e.gx = lift.pit().x - randf_range(40, 110) if sd < 0 else lift.pit().y + randf_range(40, 110)
		e.gy = float(lr.top) + randf_range(20, float(lr.h) - 16)
		e.gz = 250.0
		e.dropping = true
		e.entering = false
		e.facing = 1 if players[0].gx >= e.gx else -1
		world.add_child(e)
		return
	# Le Bas-Port : le Plongeur jaillit d'une trappe ouverte sur l'eau, si l'une est à l'écran
	if street != null and k == "diver":
		var tr = trap if trap != null else street.trap_near(lock_x, lock_x + G.GAME_W)
		if tr != null:
			e.gx = tr.x
			e.gy = tr.y
			e.entering = false
			e.emerge_t = Enemy.EMERGE_LEN
			e.facing = 1 if players.is_empty() or players[0].gx >= tr.x else -1
			world.add_child(e)
			return
	# Jardins : les premiers de la vague sortent du cachot, s'il y en a un à l'écran
	if street != null and not (k in BOSSES) and k in wdata.get("cell_kinds", ["spear", "net", "shield"]):
		var cell = street.cell_in(lock_x, lock_x + G.GAME_W, players[0].gy)
		if cell != null:
			street.open_cell(cell)
			e.gx = cell.x
			e.gy = cell.y
			e.facing = 1 if players[0].gx >= cell.x else -1
			e.entering = false
			e.cell_t = Enemy.CELL_LEN
			e.cell_h = float(wdata.get("cell_h", Enemy.CELL_H))
			world.add_child(e)
			return
	# Néon-Boulevard : certains sortent par la porte du club ou d'une cabine téléphonique
	if street != null and not (k in BOSSES) and randf() < 0.55:
		var sp = street.pick_spawner(lock_x, lock_x + G.GAME_W)
		if "--holetest" in OS.get_cmdline_user_args():
			print("[trou] renfort %s : %s" % [k, "porte" if sp != null else "côté"])
		if sp != null:
			street.open(sp)
			e.gx = sp.x + randf_range(-6, 6)
			e.gy = sp.y
			e.entering = false
	world.add_child(e)
	if k in BOSSES and not Entree.start(e):
		Audio.music("boss01", 2.0)   # déjà dévoilé : fondu de la Strate, puis le thème du boss


# ------------------------------------------------------------------ effets
func _fx(kind: String, x: float, y: float, z: float, life: int) -> Fx:
	var f := Fx.new()
	f.kind = kind
	f.position = Vector2(roundf(x), roundf(y) + 2)
	f.gz = z
	f.life = life
	world.add_child(f)
	return f


var _vfx := {}
var _add_mat: ShaderMaterial
var _violet_mat: ShaderMaterial
var _blue_mat: ShaderMaterial
var _green_mat: ShaderMaterial


## Effet en planche (assets/fx/<nom>.png + .json), joué une fois en mode additif, ancré au sol en (x, y)
func fx_sheet(name: String, x: float, y: float, height: float, flip := false, violet := false, blue := false, green := false) -> Fx:
	if not _vfx.has(name):
		if not FileAccess.file_exists("res://assets/fx/%s.json" % name):
			return null
		var m: Dictionary = G.load_json("res://assets/fx/%s.json" % name)
		m["tex"] = load("res://assets/fx/%s" % m.file)
		_vfx[name] = m
	if _add_mat == null:
		# fond noir de la vidéo détouré à la volée (seuil : le gris de compression ne dessine pas de rectangle)
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
render_mode blend_mix;
void fragment() {
	// flammes opaques : l'opacité vient de la luminosité (fond noir de la vidéo -> transparent,
	// feu -> 100 % opaque) ; les bords gardent leur couleur au lieu de virer au noir
	vec4 c = texture(TEXTURE, UV);
	float l = max(c.r, max(c.g, c.b));
	float a = clamp((l - 0.07) / 0.45, 0.0, 1.0);
	COLOR = vec4(min(c.rgb / max(l, 0.3), vec3(1.0)), a * COLOR.a);
}"""
		_add_mat = ShaderMaterial.new()
		_add_mat.shader = sh
	if violet and _violet_mat == null:
		# même détourage, mais la flamme est recolorée en violet (cœur lavande presque blanc)
		var sv := Shader.new()
		sv.code = """shader_type canvas_item;
render_mode blend_mix;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = max(c.r, max(c.g, c.b));
	float a = clamp((l - 0.07) / 0.45, 0.0, 1.0);
	float h = clamp((c.g + c.b * 0.5) / max(l, 0.3), 0.0, 1.0);
	vec3 col = mix(vec3(0.42, 0.08, 0.75), vec3(0.78, 0.45, 1.0), smoothstep(0.1, 0.6, h));
	col = mix(col, vec3(0.97, 0.9, 1.0), smoothstep(0.7, 1.0, h));
	COLOR = vec4(col, a * COLOR.a);
}"""
		_violet_mat = ShaderMaterial.new()
		_violet_mat.shader = sv
	if blue and _blue_mat == null:
		# Kade-Cop : même détourage, flamme recolorée en bleu électrique (cœur presque blanc)
		var sb := Shader.new()
		sb.code = """shader_type canvas_item;
render_mode blend_mix;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = max(c.r, max(c.g, c.b));
	float a = clamp((l - 0.07) / 0.45, 0.0, 1.0);
	float h = clamp((c.g + c.b * 0.5) / max(l, 0.3), 0.0, 1.0);
	vec3 col = mix(vec3(0.05, 0.18, 0.7), vec3(0.25, 0.62, 1.0), smoothstep(0.1, 0.6, h));
	col = mix(col, vec3(0.88, 0.96, 1.0), smoothstep(0.7, 1.0, h));
	COLOR = vec4(col, a * COLOR.a);
}"""
		_blue_mat = ShaderMaterial.new()
		_blue_mat.shader = sb
	if green and _green_mat == null:
		# Cité Kairos : flamme vert acide
		var sg := Shader.new()
		sg.code = """shader_type canvas_item;
render_mode blend_mix;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = max(c.r, max(c.g, c.b));
	float a = clamp((l - 0.07) / 0.45, 0.0, 1.0);
	float h = clamp((c.g + c.b * 0.5) / max(l, 0.3), 0.0, 1.0);
	vec3 col = mix(vec3(0.02, 0.30, 0.16), vec3(0.30, 0.92, 0.25), smoothstep(0.1, 0.6, h));
	col = mix(col, vec3(0.93, 1.0, 0.82), smoothstep(0.7, 1.0, h));
	COLOR = vec4(col, a * COLOR.a);
}"""
		_green_mat = ShaderMaterial.new()
		_green_mat.shader = sg
	var m: Dictionary = _vfx[name]
	var f := _fx("sheet", x, y, 0, int(ceil(m.frames * 60.0 / m.fps)))
	f.sheet = m
	f.tex = m.tex
	f.height = height
	f.flip = flip
	f.material = _green_mat if green else _blue_mat if blue else (_violet_mat if violet else _add_mat)
	return f


## Dragon d'or entier (tête, corps d'écailles, queue) qui jaillit du poing en (x, z) et traverse l'écran
func fx_wyrm(x: float, y: float, z: float, h: float, dir: float, speed := 10.0) -> Fx:
	if _add_mat == null:
		var warm := fx_sheet("wu_palms", x, y, 10.0)      # crée la matière partagée
		if warm != null:
			warm.queue_free()
	var f := _fx("wyrm", x, y, z, int((G.GAME_W + 420.0 * h / 190.0 + 60.0) / speed))
	f.height = h
	f.dir = signf(dir)
	f.wy_speed = speed
	f.wy_phase = randf() * TAU
	f.material = _add_mat
	return f


func fx_spark(x: float, y: float, z: float, big: bool, target: Node2D = null) -> void:
	# éclat d'impact dessiné (vidéo Higgsfield sur fond noir), centré sur le point touché ; variante tirée au hasard
	var hgt := 64.0 if big else 24.0     # coups normaux : petit éclat ; coups lourds : grande explosion
	hgt *= randf_range(0.9, 1.1)
	var f := fx_sheet("hit_heavy" if big else "hit_light", x, y, hgt, randf() < 0.5)
	if f == null:
		_fx("spark", x, y, z, 14 if big else 10).big = big
		return
	f.dy = hgt * 0.5 - z
	if target != null:
		f.follow = target
		f.follow_dz = z - target.gz
		f.follow_dx = x - target.gx


func fx_dust(x: float, y: float) -> void:
	_fx("dust", x, y - 3, 0, 16)


func fx_wave(x: float, y: float) -> void:
	_fx("wave", x, y - 3, 0, 24)


func spawn_player(i: int, x: float, y: float) -> Player:
	var p := Player.new()
	p.pidx = i
	p.gx = x
	p.gy = y
	world.add_child(p)
	players.append(p)
	return p


## Coop : un périphérique libre appuie sur OPTIONS / START (ou Entrée au clavier) et rejoint la partie
func try_join(ev: InputEvent) -> bool:
	if G.demo or victory() or game_over or get_tree().paused or posing or tour:
		return false
	var is_join: bool = (ev is InputEventJoypadButton and ev.pressed and ev.button_index in [JOY_BUTTON_START, JOY_BUTTON_A]) \
		or (ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER, KEY_KP_ENTER])
	if not is_join:
		return false
	var i := G.join(G.dev_of(ev))
	if i < 0:
		if G.join_error == "hero" and join_refused_t <= 0:
			join_refused_t = 120
			fx_text(cam_x + G.GAME_W / 2.0, 200, 120, "AUCUN ÉGARÉ LIBRE", G.C_DANGER)
		return false
	var p := spawn_player(i, cam_x + 50, 300)
	p.invuln = 90
	fx_text(p.gx, p.gy, 90, Txt.t("J%d REJOINT !") % (i + 1), G.PLAYER_COLORS[i])
	get_viewport().set_input_as_handled()
	return true


var join_refused_t := 0


func _input(ev: InputEvent) -> void:
	join_refused_t = maxi(0, join_refused_t - 1)
	try_join(ev)


# ------------------------------------------------------------------ rembobinage
func _rewind_snap() -> void:
	var s := {"p": [], "e": [], "k": [locked, wave_i, lift != null and lift.riding, ride != null and ride.rolling()], "y": _rewind_y()}
	for p in players:
		s.p.append([p, p.gx, p.gy, p.hp, p.meter])
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.state != G.ST.DEAD:
			s.e.append([e, e.gx, e.gy, e.hp])
	rewind_snaps.append(s)
	if rewind_snaps.size() > 60:
		rewind_snaps.pop_front()


## Hauteur du monte-charge en marche : les photos suivent sa plateforme
func _rewind_y() -> float:
	return float(lift.reg.top) if lift != null and lift.riding else 0.0


## Le rembobinage est-il possible ? (compétence acquise, une fois par Strate, assez d'Éclats, assez d'images en mémoire)
func can_rewind(p: Player) -> bool:
	return G.has_skill(p.hero_id, "rembo") and not (rewind_used or training or G.demo or rewind_snaps.size() < 12 or G.bank < G.REWIND_COST or rewind_t > 0)


## Le joueur a accepté de rembobiner (dernière vie, coup fatal) : vrai si le temps recule à la place
func try_rewind(p: Player) -> bool:
	if not can_rewind(p):
		return false
	G.spend_shards(G.REWIND_COST)
	rewind_used = true
	rewind_by = p
	rewind_on = false
	rewind_len = REWIND_LEN
	rewind_t = REWIND_LEN
	world.process_mode = Node.PROCESS_MODE_DISABLED     # tout se fige, puis recule
	G.shake = 0.0
	return true


## REMBOBINAGE EN PLEIN COMBAT (compétence du palier III) : 2 jauges d'énergie, trois secondes en arrière.
## Les héros reprennent leur place et la vie perdue ; les ennemis reculent mais gardent leurs blessures ; les boss se figent.
func _rewind_input() -> void:
	rewind_cd = maxi(0, rewind_cd - 1)
	if rewind_cd == 1:
		Audio.cue("tick", -8.0)
	for p in players:
		if p.buf.rewind <= 0:
			continue
		p.buf.rewind = 0
		if finished or game_over or Entree.on() or p.state == G.ST.DEAD or p.lives <= 0 or p.cine != "" or not G.has_skill(p.hero_id, "rembo"):
			continue
		if kairos is Coeur and kairos.talking():
			continue
		var n := 0           # photos prises dans la même situation (arène, monte-charge, rame)
		var key = rewind_snaps[-1].k if not rewind_snaps.is_empty() else null
		while n < mini(36, rewind_snaps.size()) and rewind_snaps[-1 - n].k == key:
			n += 1
		if p.meter < G.METER_BAR * G.REWIND_BARS and not training:
			fx_text(p.gx, p.gy, 86, "IL FAUT 2 JAUGES", G.C_LUEUR)
		elif rewind_cd > 0 or n < 8:
			fx_text(p.gx, p.gy, 86, "LA BANDE RECHARGE", G.C_LUEUR)
		else:
			p.meter = maxi(0, p.meter - G.METER_BAR * G.REWIND_BARS)
			rewind_snaps = rewind_snaps.slice(rewind_snaps.size() - n)
			rewind_on = true
			rewinds += 1
			rewind_by = p
			rewind_cd = G.REWIND_CD if not training else 60
			rewind_len = 40
			rewind_t = rewind_len
			for q in players:
				if q.state != G.ST.DEAD:
					q.release_grab()
					if street != null:
						street.rescue(q)
			world.process_mode = Node.PROCESS_MODE_DISABLED
			G.shake = 0.0
			Audio.cue("tick", 2.0, 0.0)
			Audio.cue("slide", -4.0, 0.0)
			G.rumble(p, 0.5, 0.3, 0.5)
			if "--rembo" in OS.get_cmdline_user_args():
				print("[rembo] n=%d f=%d pv=%d photos=%d jauge=%d" % [rewinds, frame, p.hp, n, p.meter])
			return


func _rewind_foe(e) -> bool:
	return is_instance_valid(e) and not e.is_boss and e.hp > 0 and e.state in [G.ST.IDLE, G.ST.WALK, G.ST.ATTACK, G.ST.HITSTUN, G.ST.AIRBORNE, G.ST.KNOCKDOWN] \
		and not (e.entering or e.riding or e.fall_on or e.lurk != "" or e.spec != "" or e.hop_t > 0 or e.tele_t > 0 or e.emerge_t > 0 or e.cell_t > 0 or e.dropping or e.puppet or e.kind in Enemy.HOVER)


## Fin du rembobinage actif : on reprend trois secondes plus tôt, avec la vie d'avant et ce que l'on sait maintenant
func _rewind_land(s: Dictionary) -> void:
	for r in s.p:
		var p: Player = r[0]
		if not is_instance_valid(p) or p.state == G.ST.DEAD or p.lives <= 0:
			continue
		p.hp = maxi(p.hp, r[3])
		p.state = G.ST.IDLE
		p.move = null
		p.vz = 0.0
		p.vx = 0.0
		p.gz = 0.0
		p.timer = 0
		p.hitstop = 0
		p.invuln = 50
		for k in p.buf:
			p.buf[k] = 0
	for r in s.e:
		var e = r[0]
		if _rewind_foe(e):
			e.token_release()
			e.state = G.ST.IDLE
			e.move = null
			e.vz = 0.0
			e.vx = 0.0
			e.gz = 0.0
			e.hitstop = 0
			e.attack_cd = maxi(e.attack_cd, 30)
	fx_text(rewind_by.gx, rewind_by.gy, 90, "ON LA REFAIT", G.C_STATIQUE)


## Un pied posé en (x, y) est-il dans une flaque ?
func in_water(x: float, y: float) -> bool:
	if water_cells.is_empty():
		# flaques de la Strate : grille de 8 px (chargée au premier pas)
		water_cells[Vector2i(-99999, -99999)] = true
		var d: Dictionary = G.load_json(LVL + "ambient.json")
		for pt in d.get("puddles", []):
			water_cells[Vector2i(int(pt[0]) / 8, int(pt[1]) / 8)] = true
	var c := Vector2i(int(x) / 8, int(y) / 8)
	for dx in [-1, 0, 1]:
		if water_cells.has(c + Vector2i(dx, 0)):
			return true
	return false


## Place la caméra en cam_x (tremblement, parallaxe, premier plan)
func _apply_cam() -> void:
	var s := Vector2.ZERO
	if G.shake > shake_was + 0.6:          # un choc : la manette le sent aussi
		G.rumble(null, minf(1.0, G.shake * 0.05), minf(1.0, G.shake * 0.09), 0.08 + minf(0.35, G.shake * 0.03))
	shake_was = G.shake
	if G.shake > 0 and not G.opt.shake:
		G.shake = maxf(0, G.shake - 0.5)
	elif G.shake > 0:
		s = Vector2(randf_range(-G.shake, G.shake), randf_range(-G.shake, G.shake) * 0.6)
		G.shake = maxf(0, G.shake - 0.5)
	cam.position = Vector2(roundf(cam_x + s.x), roundf(cam_y + s.y))
	if kairos != null:
		kairos.frame_cam(cam)
	if Entree.on():
		Entree.cur.frame_cam(cam)      # plan serré sur le boss qui se dévoile
	# parallaxe : chaque couche avance à sa vitesse
	for l in parallax:
		l[0].position.x = roundf(cam_x * (1.0 - l[1]))
		l[0].position.y = roundf(cam_y * (1.0 - l[1]) + l[2])
	if jamb_sp != null:
		jamb_sp.visible = fade_rect == null or garage_st < 3
	# pas de premier plan de rue (lampadaires, poteaux) à l'intérieur des bâtiments
	var indoor := false
	for d in wdata.get("interiors", []):
		if cam_x + G.GAME_W > float(d[0]) + 40.0 and cam_x < float(d[1]):
			indoor = true
	for it in fg_items:
		it[0].visible = not indoor
		it[0].position.x = roundf(it[1] - cam_x * 0.3)
		if it[0].position.y < 0:
			# chaîne de grue : la charge se balance doucement
			it[0].rotation = sin(frame * 0.025 + it[1]) * 0.07 + sin(frame * 0.061) * 0.012


func can_ultra() -> bool:
	return ultra_t == 0 and rewind_t == 0 and not finished and not game_over


## Pendant l'Ultra, tout le monde est figé sauf le héros qui la lance (jusqu'à l'onde finale)
func ultra_frozen(n: Node) -> bool:
	return ultra_t > ULTRA_OUT and n != ultra_by


var ultra_targets: Array = []
var ultra_body := 0
var ultra_call := 0          # images du geste d'appel du héros
var ultra_rl := 0            # images de la séquence du renfort (caméra comprise)
var ultra_cam0 := 0.0        # caméra au moment de l'Ultra (on y revient après le renfort)
var ultra_rfx: Fx = null     # le renfort à l'écran
var ultra_hit := {}          # ennemis déjà frappés par le renfort
var ultra_shells: Array = [] # obus en vol : [image d'impact, ennemi ou x]
const ULTRA_PAN := 150.0     # la caméra recule vers le bord d'où arrive le renfort
const ULTRA_PAN_T := 18


## Ultra : une vraie séquence dans l'arène. Tout se fige, le décor s'assombrit, les bandes noires glissent,
## le héros enchaîne sa chorégraphie sur les ennemis figés, puis l'onde finale les balaie tous.
func start_ultra(p: Node2D) -> void:
	ultra_by = p
	ultra_targets = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.state != G.ST.DEAD and not e.entering and absf(e.gx - (cam_x + G.GAME_W * 0.5)) < G.GAME_W * 0.5 + 10:
			ultra_targets.append(e)
	ultra_targets.sort_custom(func(a, b): return absf(a.gx - p.gx) < absf(b.gx - p.gx))
	var n := mini(ultra_targets.size(), 8)
	match p.hero_id:
		"nyssa":
			ultra_body = 14 * n + 40
		"gravel":
			ultra_body = 130
		"flic":
			ultra_body = COP_BODY
		"meca", "barbare":
			ultra_body = Heroines.body(p.hero_id)
		"marius", "muet":
			ultra_body = Caches.body(p.hero_id)
		_:
			ultra_body = INK_T0 + INK_STEP * clampi(n, 5, 8) + INK_REST
	ultra_call = 72 if p.hero_id == "wu" else 54 if p.anims.has("call") else ULTRA_IN
	var rm: Dictionary = _renfort_meta(p.hero_id)
	ultra_rl = 0
	if not rm.is_empty():
		ultra_rl = ULTRA_PAN_T + int(ceil(rm.frames * 60.0 / rm.fps)) + int(rm.get("hold", 0)) + ULTRA_PAN_T
	if p.hero_id == "gravel":
		ultra_rl = CUT_T + Truck.T_END + CUT_T
	if p.hero_id == "wu":
		ultra_rl = 0             # Bu n'appelle personne : il entre seul dans le tableau
		ultra_ink = InkScene.open(self, p)
	ultra_rfxs = []
	ultra_cam0 = cam_x
	ultra_rfx = null
	ultra_hit = {}
	ultra_shells = []
	ultra_len = ultra_call + ultra_rl + ultra_body + ULTRA_OUT
	ultra_t = ultra_len
	p.ultra_anim = "super_charge"
	p.ultra_fi = 0
	G.shake = 0.0
	G.super_flash = 10
	_ultra_dim(true)


func _ultra_dim(on: bool) -> void:
	# assombrit le décor (calques de fond et sol) sans toucher aux personnages ;
	# le premier plan (lampadaires, débris) s'efface pour ne rien cacher de la scène
	if is_instance_valid(fg):
		create_tween().tween_property(fg, "modulate:a", 0.0 if on else 1.0, 0.25)
	for c in get_children():
		if c == world:
			break
		if c is CanvasItem:
			c.modulate = Color(0.42, 0.36, 0.52) if on else Color.WHITE


func _ua(p: Node2D, anim: String, k: float, loop := false) -> void:
	# pose du héros pendant l'Ultra : k = avancement (0..1) ou image (loop)
	if not p.anims.has(anim):
		anim = "atk3" if p.anims.has("atk3") else "idle"
	var nf: int = p.anims[anim].frames
	p.ultra_anim = anim
	p.ultra_fi = (int(k) % nf) if loop else clampi(int(k * nf), 0, nf - 1)


func _ultra_tick() -> void:
	ultra_t -= 1
	var p := ultra_by
	if not is_instance_valid(p):
		ultra_t = 0
	if ultra_t <= ULTRA_OUT:
		ultra_cut = 0.0
		_ultra_uncut()
	var el := ultra_len - ultra_t
	if ultra_t > ULTRA_OUT and is_instance_valid(p):
		if el <= ultra_call:
			if p.hero_id == "flic":
				_ultra_cop_rise(p, el)
			elif p.hero_id == "wu":
				_ua(p, "salut", el / float(ultra_call))         # il salue, ferme les yeux ; le monde devient papier
				ultra_ink.paper = clampf((el - 44) / 18.0, 0.0, 1.0)
			elif p.anims.has("call"):
				_ua(p, "call", el / float(ultra_call))      # le héros appelle son renfort
			else:
				_ua(p, "super_charge", el / float(ultra_call))
			if el == 8 and p.hero_id == "barbare":
				Audio.cue("horn", 4.0, 0.0)              # elle sonne du cor
			if el == 4 and not p.hero_id in ["wu", "muet"]:
				for k in 3:
					p._gold_ring(p.gx, p.gy, 50.0 + k * 34.0, k * 4, 22)
				var fl: Fx = _fx("flash", p.gx, p.gy, 30, 14)
				fl.size = 34.0
		elif el <= ultra_call + ultra_rl:
			_ultra_renfort(p, el - ultra_call)
		else:
			var b := el - ultra_call - ultra_rl
			ultra_cut = maxf(0.0, 1.0 - b / float(CUT_T)) if p.hero_id == "gravel" else 0.0
			match p.hero_id:
				"nyssa":
					_ultra_nyssa(p, b)
				"gravel":
					_ultra_gravel(p, b)
				"flic":
					_ultra_cop(p, b)
				"meca", "barbare":
					Heroines.ultra(self, p, b)
				"marius", "muet":
					Caches.ultra(self, p, b)
				_:
					_ultra_wu(p, b)
	_tick_shells()
	_apply_cam()
	if ultra_ink != null:
		ultra_ink.tick(cam.position)
	if ultra_t <= ULTRA_OUT and ultra_ink != null:
		if is_instance_valid(p):
			p.visible = true
			p.z_index = 0
		for e in _ultra_live():
			ultra_ink.blot(_ink_pt(e) - cam.position, 130.0)
		ultra_ink.close()
		ultra_ink = null
	if ultra_t == ULTRA_OUT:
		# onde finale : tout ce qui est à l'écran tombe ; un boss perd un quart de sa vie
		_ultra_dim(false)
		_fire_on = false
		ultra_rfxs = []
		if is_instance_valid(p):
			p.ultra_anim = ""
			p.ultra_rot = 0.0
			p.ultra_jet = 0.0
			if p.hero_id == "flic":
				p.gz = 0.0
				p.z_index = 0
			match p.hero_id:
				"nyssa":
					p._sands_impact()
				"gravel", "flic":
					p._largage_impact()
				"meca", "barbare":
					p._sands_impact()
				"marius", "muet":
					p.z_index = 0
					Caches.close()
					p._sands_impact()
				_:
					Audio.cue("sword", 2.0, 0.0)
		var hit: Dictionary = Moves.get_move("dive_wave", p.hero_id if is_instance_valid(p) else "").duplicate()
		hit.super_hit = true
		hit.small_spark = true
		hit.hitstop = 6
		hit.launch_vz = 9.0
		hit.launch_vx = 6.0
		for e in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(e) or e.state == G.ST.DEAD or e.entering:
				continue
			if absf(e.gx - (cam_x + G.GAME_W * 0.5)) > G.GAME_W * 0.5 + 40:
				continue
			hit.dmg = maxi(1, e.hp_max / 4) if e.is_boss else e.hp + 999
			e.take_hit(ultra_by, hit)
			fx_spark(e.gx, e.gy + 1, e.body_h * 0.6, true, e)
		G.shake = 14.0
		G.super_flash = 16
		G.combo += 1
		G.combo_timer = 120
	if ultra_t <= 0:
		ultra_by = null
		ultra_targets = []


func _renfort_meta(hero: String) -> Dictionary:
	var jp := "res://assets/fx/renfort_%s.json" % hero
	if not FileAccess.file_exists(jp):
		return {}
	return G.load_json(jp)


## Le renfort. Sheira et Maître Bu : la caméra recule vers le bord gauche, le renfort débarque et frappe
## les ennemis figés, puis la caméra revient. Walker : voir _ultra_truck (les impacts tombent ensuite, voir _ultra_gravel).
var ultra_rfxs: Array = []


## Walker : autre plan, au début de la Strate, sans héros ni ennemis. Les bandes noires se ferment, puis se rouvrent
## sur la rue vide ; le camion y entre en roulant par la gauche, tire, et ressort par la gauche.
const CUT_T := 9                 # fermeture (et ouverture) des bandes

var ultra_cut := 0.0             # 0 = bandes normales, 1 = écran noir (dessiné par le HUD)
var _ultra_hidden: Array = []
var _ultra_camy0 := 0.0


func _ultra_truck(p: Node2D, r: int) -> void:
	_ua(p, "call", 1.0)
	var l := ultra_rl - r
	ultra_cut = clampf(maxf(1.0 - absf(r - CUT_T) / CUT_T, 1.0 - l / float(CUT_T)), 0.0, 1.0)
	if r == CUT_T:
		_ultra_camy0 = cam_y
		cam_x = 0.0
		cam_y = 0.0
		for n in get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(n) and n.visible:
				n.visible = false
				_ultra_hidden.append(n)
		var bd := G.band(320.0, G.FLOOR_TOP + 10.0)
		world.add_child(Truck.spawn(-195.0, 312.0, lerpf(bd.x, bd.y, 0.5)))
	elif l == 0:
		_ultra_uncut()


func _ultra_uncut() -> void:
	# retour à l'arène
	if _ultra_hidden.is_empty():
		return
	cam_x = ultra_cam0
	cam_y = _ultra_camy0
	for n in _ultra_hidden:
		if is_instance_valid(n):
			n.visible = true
	_ultra_hidden = []


func _ultra_renfort(p: Node2D, r: int) -> void:
	if p.hero_id == "gravel":
		_ultra_truck(p, r)
		return
	var rm: Dictionary = _renfort_meta(p.hero_id)
	var d := ultra_rl - 2 * ULTRA_PAN_T
	var pan := maxf(0.0, ultra_cam0 - ULTRA_PAN)
	if r <= ULTRA_PAN_T:
		cam_x = lerpf(ultra_cam0, pan, ease(r / float(ULTRA_PAN_T), -2.0))
	elif r > ULTRA_PAN_T + d:
		cam_x = lerpf(pan, ultra_cam0, ease((r - ULTRA_PAN_T - d) / float(ULTRA_PAN_T), -2.0))
	else:
		cam_x = pan
	if p.anims.has("call"):
		_ua(p, "call", 1.0)
	else:
		_ua(p, "super_charge", 1.0)
	var ts := _ultra_live()
	var gy: float = p.gy
	for e in ts:
		gy = maxf(gy, e.gy)
	var t := r - ULTRA_PAN_T          # images depuis l'arrivée du renfort
	var fi: int = int(t * rm.fps / 60.0)
	match p.hero_id:
		"nyssa":
			# trois cavalières des sables, décalées en profondeur, traversent l'arène dans un nuage de sable
			if t in [0, 9, 18]:
				var k: int = [0, 9, 18].find(t)
				var hk: float = [0.92, 1.0, 1.08][k]
				var f := fx_sheet("renfort_nyssa", pan - rm.w * 0.5, gy + [-18.0, 2.0, 22.0][k], rm.h * hk)
				if f != null:
					f.material = null
					f.vel = Vector2((G.GAME_W + ULTRA_PAN + rm.w * 1.2) / float(d), 0)
					ultra_rfxs.append(f)
			for f in ultra_rfxs:
				if not is_instance_valid(f):
					continue
				var rx: float = f.position.x
				if t % 2 == 0:
					for q in 2:
						var sd: Fx = _fx("sand", rx - rm.w * randf_range(0.2, 0.45), f.position.y + randf_range(4, 26), randf_range(0, 30), randi_range(90, 140))
						sd.size = randf_range(24, 50)
						sd.vel = Vector2(f.vel.x * randf_range(0.05, 0.3), randf_range(0.2, 0.6))
				for e in ts:
					if not ultra_hit.has(e) and rx + rm.w * 0.15 >= e.gx:
						ultra_hit[e] = true
						_ultra_mark(e)
						fx_sheet("hit_light", e.gx, e.gy + 2, 50.0, false)
			if t == d - 30:
				# le nuage énorme : un mur de sable sur toute l'arène
				for q in 46:
					var sd: Fx = _fx("sand", cam_x + randf_range(-20, G.GAME_W + 20), gy + randf_range(-10, 40), randf_range(0, 90), randi_range(70, 110))
					sd.size = randf_range(40, 75)
					sd.vel = Vector2(randf_range(0.5, 2.0), randf_range(0.0, 0.3))
					sd.delay = randi_range(0, 14)
		_:
			# les disciples tombent du ciel et frappent le sol ensemble : l'onde dorée court jusqu'aux ennemis
			if t == 0:
				var f := _renfort_fx("renfort_wu", rm, pan, pan + 40 + rm.w * 0.5, gy + 8)
				if f != null:
					f.material = null
					ultra_rfx = f
			if not is_instance_valid(ultra_rfx):
				return
			var rx: float = ultra_rfx.position.x
			var fl: Array = rm.flash
			var peak := fl.find(fl.max())
			if fi == peak and not ultra_hit.has("onde"):
				ultra_hit["onde"] = true
				G.shake = 10.0
				G.super_flash = 8
				for k in 4:
					p._gold_ring(rx, gy, 90.0 + k * 70.0, k * 3, 30)
				var cr: Fx = _fx("crack", rx, gy, 0, 50)
				cr.size = 80.0
				for e in ts:
					ultra_shells.append([frame + 4 + int(absf(e.gx - rx) / 14.0), e, "onde"])


## Obus et ondes en route : impact à l'heure dite, sur un ennemi (suivi) ou un point du sol
func _tick_shells() -> void:
	for s in ultra_shells.duplicate():
		if frame < s[0]:
			continue
		ultra_shells.erase(s)
		var tgt = s[1]
		if tgt is Node2D:
			if not is_instance_valid(tgt):
				continue
			if s.size() > 2:
				fx_sheet("hit_heavy", tgt.gx, tgt.gy + 2, 100.0, false)
			else:
				fx_sheet("explosion", tgt.gx, tgt.gy + 4, 170.0, randf() < 0.5)
			_ultra_mark(tgt)
		elif s.size() > 2:
			# frappe de missile : explosion énorme, gerbes autour, tout ennemi proche est touché
			var gy0: float = ultra_by.gy if is_instance_valid(ultra_by) else 280.0
			fx_sheet("explosion", tgt, gy0 + 6, 215.0, randf() < 0.5)
			for q in 4:
				var ex := fx_sheet("explosion", tgt + randf_range(-90, 90), gy0 + randf_range(-16, 20), randf_range(140, 190), randf() < 0.5)
				if ex != null:
					ex.delay = 3 + q * 3
			var cr: Fx = _fx("crack", tgt, gy0 + 6, 0, 60)
			cr.size = 90.0
			for e in _ultra_live():
				if absf(e.gx - tgt) < 130.0:
					_ultra_mark(e)
			G.super_flash = 8
			G.shake = 14.0
		else:
			# missile simple : explosion vive et courte, pour qu'on voie arriver le suivant
			fx_sheet("fire_burst", tgt, (ultra_by.gy if is_instance_valid(ultra_by) else 280.0) + randf_range(-10, 14), 150.0, randf() < 0.5)
			for e in _ultra_live():
				if absf(e.gx - tgt) < 60.0:
					_ultra_mark(e)
		G.shake = maxf(G.shake, 8.0)


func _missile(x: float, y: float, z: float, v: Vector2, life: int, h: float) -> Fx:
	# missile peint (vidéo Higgsfield) ; à défaut, le missile dessiné
	var f := fx_sheet("missile", x, y, h)
	if f == null:
		f = _fx("missile", x, y, z, life)
		f.size = h
	else:
		f.material = null
		f.fly = true
		f.gz = z
		f.life = life
		f.life_max = life
	f.vel = v
	return f


func _ground_fire(x: float, y: float, h: float, life: int, delay: int) -> void:
	# flamme au sol peinte (vidéo Higgsfield), en boucle ; à défaut, la flamme dessinée
	var f := fx_sheet("ground_fire", x, y, h, randf() < 0.5)
	if f == null:
		var pl: Fx = _fx("pillar", x, y, 0, life)
		pl.size = h
		pl.delay = delay
		return
	f.loop = true
	f.life = life
	f.life_max = life
	f.delay = delay


func _renfort_fx(name: String, rm: Dictionary, pan: float, x: float, y: float) -> Fx:
	# planche « plein écran » : le cadre de la vidéo est exactement l'écran du jeu, rien n'est coupé
	if not rm.get("full", false):
		return fx_sheet(name, x, y, rm.h)
	var f := fx_sheet(name, pan + G.GAME_W * 0.5, G.GAME_H, G.GAME_H)
	if f != null:
		f.dy = -2.0
		f.z_index = 5
	return f


func _ultra_live() -> Array:
	return ultra_targets.filter(func(e): return is_instance_valid(e))


func _ultra_mark(e: Node2D, big := true) -> void:
	# coup porté sur un ennemi figé : éclat, tremblement, son ; il ne tombe qu'à l'onde finale
	fx_spark(e.gx, e.gy + 1, e.body_h * 0.55, big, e)
	G.shake = maxf(G.shake, 5.0)
	G.combo += 1
	G.combo_timer = 120
	Audio.hit(2 if big else 1, e, e.get("kind") != "skater", e.get("kind") in ["brute", "boss"])


## Sheira : Tempête des Mille Dunes. Elle disparaît dans le sable et réapparaît contre chaque ennemi,
## lame après lame, en alternant les côtés ; puis elle tourbillonne au centre et la tempête se lève.
func _ultra_nyssa(p: Node2D, b: int) -> void:
	var ts := _ultra_live()
	var n := mini(ts.size(), 8)
	if b < n * 14:
		var i := b / 14
		var tt := b % 14
		var e: Node2D = ts[i]
		var side := -1 if i % 2 == 0 else 1
		if tt == 0:
			fx_sheet("hit_light", p.gx, p.gy + 2, 46.0, randf() < 0.5)      # bouffée de sable au départ
			for k in 4:
				var sm: Fx = _fx("smoke", p.gx + randf_range(-10, 10), p.gy, randf_range(2, 14), 26)
				sm.size = 12.0
			p.gx = e.gx + side * 24.0
			p.gy = e.gy
			p.facing = -side
			p._gold_ring(p.gx, p.gy, 34.0, 0, 14)
		_ua(p, "atk3" if i % 2 == 0 else "finisher", tt / 13.0)
		if tt == 5:
			_ultra_mark(e)
			fx_sheet("hit_heavy", e.gx, e.gy + 2, 90.0, p.facing < 0)
	else:
		var c := b - n * 14
		if c == 0:
			p.gx = clampf(cam_x + G.GAME_W * 0.5, 30, G.level_w - 30)
			fx_sheet("hit_heavy", p.gx, p.gy + 4, 120.0)
		_ua(p, "super_spin", c / 2, true)
		if c % 6 == 0:
			p._gold_ring(p.gx, p.gy, 60.0 + c * 3.0, 0, 20)
			for k in 6:
				var a := randf() * TAU
				var em: Fx = _fx("ember", p.gx + cos(a) * 20, p.gy, randf_range(4, 30), 30)
				em.vel = Vector2(cos(a) * 4.0, randf_range(0.5, 2.5))
				em.gold = true
		if c == 26:
			for e in ts:
				fx_sheet("hit_heavy", e.gx, e.gy + 2, 110.0, e.gx < p.gx)


## Walker : Frappe d'artillerie. De retour dans l'arène, les missiles du commando tombent un à un
## sur les ennemis figés, puis toute la zone s'embrase.
func _ultra_gravel(p: Node2D, b: int) -> void:
	var ts := _ultra_live()
	var y0: float = p.gy
	var y1: float = p.gy
	for e in ts:
		y0 = minf(y0, e.gy)
		y1 = maxf(y1, e.gy)
	if b < 100:
		_ua(p, "super_spin", b / 3, true)
	else:
		_ua(p, "finisher", (b - 100) / 29.0)
	if b in [2, 16, 30]:
		# les trois missiles du commando retombent sur la zone des ennemis, un par tiers de l'arène
		var k: int = [2, 16, 30].find(b)
		var xs: Array = []
		for e in ts:
			xs.append(e.gx)
		var lo: float = xs.min() if not xs.is_empty() else cam_x + 200.0
		var hi: float = xs.max() if not xs.is_empty() else cam_x + G.GAME_W - 80.0
		var x: float = lerpf(lo, hi, [0.15, 0.85, 0.5][k]) if hi - lo > 40.0 else lo + [-50.0, 50.0, 0.0][k]
		var y: float = lerpf(y0, y1, 0.5)
		_missile(x - 22 * 7.0, y, 22 * 12.0, Vector2(7.0, -12.0), 22, 34.0)
		ultra_shells.append([frame + 22, x, "frappe"])
	if b == 52:
		_ultra_fire(true)
	if b >= 52 and b % 20 == 12:
		_ultra_flames(y0, y1)
		if randf() < 0.8:
			fx_sheet("fire_burst", cam_x + randf_range(40, G.GAME_W - 40), y1 + 6, randf_range(110, 160), randf() < 0.5)


## Kade-Cop : PROTOCOLE OMÉGA. Ses bottes l'arrachent du sol, il plane, droit, pointe la rue du doigt
## et les missiles s'abattent là où il pointe ; puis les fusées se coupent et il retombe comme un bloc.
const COP_Z := 74.0             # hauteur du vol
const COP_BODY := 156
const COP_SHOTS := [14, 26, 38, 50, 62, 74, 92]


func _ultra_cop_rise(p: Node2D, el: int) -> void:
	if el <= 14:
		_ua(p, "super_charge", lerpf(0.05, 0.34, el / 14.0))      # il fléchit les genoux
		p.ultra_jet = 0.0
		return
	if el == 15:
		p.z_index = 1                # il plane devant les explosions
		G.shake = 5.0
		var cr: Fx = _fx("crack", p.gx, p.gy, 0, 60)
		cr.size = 34.0
		Audio.cue("shotgun", -5.0)
	var k := clampf((el - 14) / float(ultra_call - 14), 0.0, 1.0)
	_ua(p, "air_attack", 0.0)
	p.gz = COP_Z * ease(k, 0.45)
	p.ultra_jet = lerpf(1.35, 0.9, k)
	if el % 3 == 0:
		# le souffle chasse la poussière au ras du sol
		for side in [-1, 1]:
			var sm: Fx = _fx("smoke", p.gx + side * randf_range(4, 16), p.gy - 1, randf_range(0, 6), randi_range(26, 44))
			sm.size = randf_range(8, 15)
			sm.vel = Vector2(side * randf_range(1.2, 2.6), 0)


func _ultra_cop(p: Node2D, b: int) -> void:
	var ts := _ultra_live()
	var y0: float = p.gy
	var y1: float = p.gy
	var xs: Array = []
	for e in ts:
		y0 = minf(y0, e.gy)
		y1 = maxf(y1, e.gy)
		xs.append(e.gx)
	var fall := COP_BODY - 12
	if b < fall:
		p.gz = COP_Z + sin(b * 0.11) * 3.5
		p.ultra_jet = 0.85 + 0.12 * sin(b * 0.7)
		_ua(p, "point", 0.0)             # une seule pose : le doigt vers la rue, il ne bouge plus
		var aim := smoothstep(0.0, 12.0, float(b))
		var kick := 0.0
		for s in COP_SHOTS:
			if b >= s and b < s + 8:
				kick = 1.0 - (b - s) / 8.0      # à peine un sursaut à chaque ordre de tir
		p.ultra_rot = 0.14 * aim - 0.025 * kick
		if b % 4 == 0:
			var em: Fx = _fx("ember", p.gx + randf_range(-30, 30), p.gy, p.gz * 0.6, randi_range(14, 24))
			em.vel = Vector2(randf_range(-0.8, 0.8), -1.5)
			em.gold = true
	else:
		# fusées coupées : il se ramasse et tombe
		var q := (b - fall) / 12.0
		p.ultra_rot = 0.0
		p.ultra_jet = 0.0
		p.gz = COP_Z * (1.0 - q * q)
		_ua(p, "superair_dive", 0.6)
	var i := COP_SHOTS.find(b)
	if i >= 0:
		# un missile par ordre, balayé sur la zone des ennemis ; le dernier est la charge lourde
		var lo: float = xs.min() if not xs.is_empty() else p.gx + p.facing * 60.0
		var hi: float = xs.max() if not xs.is_empty() else p.gx + p.facing * 260.0
		if hi - lo < 90.0:
			var m := (lo + hi) * 0.5
			lo = m - 60.0
			hi = m + 60.0
		var x: float = clampf(lerpf(lo, hi, [0.1, 0.55, 0.9, 0.3, 0.75, 0.0, 0.5][i]), cam_x + 20.0, cam_x + G.GAME_W - 20.0)
		var y: float = lerpf(y0, y1, [0.5, 0.1, 0.8, 0.9, 0.3, 0.6, 0.5][i])
		_missile(x - 22 * 3.0 * p.facing, y, 22 * 13.0, Vector2(3.0 * p.facing, -13.0), 20, 34.0)
		ultra_shells.append([frame + 22, x, "frappe"] if i == COP_SHOTS.size() - 1 else [frame + 22, x])
	if b == 60:
		_ultra_fire(true)
	if b >= 60 and b % 20 == 12:
		_ultra_flames(y0, y1)


func _ultra_flames(y0: float, y1: float) -> void:
	# l'arène en feu : des rangées de flammes sur tout le sol
	for row in 3:
		var ry: float = lerpf(y0 - 18, y1 + 22, row / 2.0)
		var x := cam_x + randf_range(0, 18)
		while x < cam_x + G.GAME_W + 10:
			_ground_fire(x, ry + randf_range(-4, 4), randf_range(40, 70), randi_range(40, 60), randi_range(0, 16))
			x += randf_range(26, 40)


var _fire_on := false


func _ultra_fire(on: bool) -> void:
	# lueur d'incendie sur le décor
	_fire_on = on
	for c in get_children():
		if c == world:
			break
		if c is CanvasItem:
			c.modulate = Color(1.0, 0.55, 0.38) if on else (Color(0.42, 0.36, 0.52) if ultra_t > ULTRA_OUT else Color.WHITE)


## Maître Bu : le Coup du Vide (voir InkScene). Il disparaît ; de grands coups de pinceau traversent l'écran,
## un par ennemi. Il réapparaît de dos et lisse sa barbe. Un sceau s'imprime : ils tombent tous.
const INK_T0 := 14               # il disparaît dans une tache d'encre
const INK_STEP := 9              # un trait toutes les neuf images
const INK_REST := 104            # le silence, la barbe, le sceau
var ultra_ink: InkScene = null


func _ink_pt(e: Node2D) -> Vector2:
	return Vector2(e.gx, e.gy - e.gz - e.body_h * 0.5)


func _ultra_wu(p: Node2D, b: int) -> void:
	var ts := _ultra_live()
	var n := (ultra_body - INK_T0 - INK_REST) / INK_STEP
	var c := b - INK_T0
	var r := c - n * INK_STEP
	ultra_ink.paper = 1.0
	if b == 1:
		ultra_ink.blot(_ink_pt(p) - cam.position, 120.0)
		p.visible = false
		Audio.whiff(2)
		ultra_ink.flick(Vector2(-30, 300), -0.55, 34, 1.15)       # deux coups de pinceau secoué devant la toile vide
	if b == 8:
		ultra_ink.flick(Vector2(670, 330), PI + 0.5, 34, 1.15)
		Audio.whiff(1)
	if c >= 0 and r < 0 and c % INK_STEP == 0:
		var i := c / INK_STEP
		var at := Vector2(cam.position.x + 90.0 + 460.0 * (i * 0.37 - floorf(i * 0.37)), cam.position.y + 190.0 + (i % 3) * 30.0)
		if not ts.is_empty():
			at = _ink_pt(ts[i % ts.size()])
			G.combo += 1
			G.combo_timer = 200
		ultra_ink.stroke(at - cam.position, i)
		G.shake = maxf(G.shake, 4.0)
		Audio.cue("sword", -1.0, 0.12)
	if r >= 14:
		p.visible = true
		_ua(p, "dos", (r - 14) / 62.0)
		ultra_ink.calm = lerpf(1.0, 0.42, clampf((r - 14) / 30.0, 0.0, 1.0))
	if r == 4:
		ultra_ink.flick(Vector2(-20, 60), 0.32, 44, 1.3)          # la dernière gerbe, la plus large
		Audio.whiff(2)
	if r == INK_REST - 30:
		ultra_ink.seal_t = 0
		ultra_ink.seal_x = 92.0 if p.gx - cam.position.x > 320.0 else 548.0
	if r == INK_REST - 24:
		G.shake = 7.0
		Audio.cue("wood_hit", 3.0, 0.0)


func _rewind_tick() -> void:
	rewind_t -= 1
	var n := rewind_snaps.size()
	# on remonte les photos de plus en plus vite, de la plus récente à la plus ancienne
	var k := 1.0 - float(rewind_t) / rewind_len
	var idx := clampi(int(round((n - 1) * (1.0 - k * k * (3.0 - 2.0 * k)))), 0, n - 1)
	var s: Dictionary = rewind_snaps[idx]
	var dy: float = _rewind_y() - s.y if s.y != 0.0 and _rewind_y() != 0.0 else 0.0
	for r in s.p + s.e:
		var f = r[0]
		if is_instance_valid(f) and (not rewind_on or (_rewind_foe(f) if f is Enemy else f.state != G.ST.DEAD)):
			f.gx = r[1]
			f.gy = r[2] + dy
			f.gz = 0.0
			f.position = Vector2(roundf(f.gx), roundf(f.gy))
			f.queue_redraw()
	if rewind_t > 0:
		return
	if rewind_on:
		_rewind_land(s)
		rewind_snaps.clear()
		world.process_mode = Node.PROCESS_MODE_INHERIT
		return
	# fin : on repart de la plus ancienne photo
	for r in s.p:
		var p: Player = r[0]
		if not is_instance_valid(p):
			continue
		p.hp = maxi(r[3], int(p.hp_max * 0.5))
		p.meter = r[4]
		p.state = G.ST.IDLE
		p.move = null
		p.vz = 0.0
		p.vx = 0.0
		p.timer = 0
		p.alpha = 1.0
		p.invuln = 90
	for r in s.e:
		var e = r[0]
		if is_instance_valid(e) and e.state != G.ST.DEAD:
			e.hp = r[3]
			e.state = G.ST.IDLE
			e.move = null
			e.vz = 0.0
			e.vx = 0.0
	rewind_snaps.clear()
	world.process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(rewind_by):
		fx_text(rewind_by.gx, rewind_by.gy, 86, Txt.t("-%d ÉCLATS") % G.REWIND_COST, G.C_ECLAT)


## Banc --tenuetest : annonce du défi, tenue cachée (objet cassé, tenue ramassée), puis écran de victoire
func _tenuetest_tick() -> void:
	if frame == 1:
		wave_i = waves.size()
		bench_len = 5000
		player.bot = false
		for f in defis:
			print("[tenuetest] défi %s : %s" % [f.hero, f.st])
	for pr in get_tree().get_nodes_in_group("props"):
		if pr.drop.begins_with("outfit:"):
			if frame == 5:
				print("[tenuetest] cachée en %d,%d : %s %s" % [pr.gx, pr.gy, pr.kind, pr.drop])
				player.gx = pr.gx - 40
				player.gy = pr.gy + 4
				cam_x = pr.gx - 300
			if frame == 180:
				pr._break(1)
	if frame == 250:
		for pk in get_tree().get_nodes_in_group("pickups"):
			if pk.kind == "outfit":
				print("[tenuetest] au sol en %d,%d z=%d ; joueur %d,%d" % [pk.gx, pk.gy, pk.gz, player.gx, player.gy])
				pk.collect(player)
	if frame == 300 and "--rate" in OS.get_cmdline_user_args():
		player.ate = true
		player.lives_lost = 1
		G.time_frames = G.DEFI_TIME
	if frame == 280 and not "--rate" in OS.get_cmdline_user_args():
		G.combo = G.DEFI_COMBO
		G.combo_timer = 60
	if frame == 380:
		finished = true
		_defis_end()
		victory_t = 300
		print("[tenuetest] gagnées=%s défis=%s" % [G.outfits_owned.keys(), defis.map(func(f): return f.hero + ":" + f.st)])
	if G.shots_dir != "" and frame in [60, 175, 235, 300, 330, 560]:
		get_viewport().get_texture().get_image().save_png("%s/t%03d.png" % [G.shots_dir, frame])
	if frame == 562:
		get_tree().quit()


## Banc : une caisse contient la bobine des Ferrailles ; on la casse, la bobine tombe, on la ramasse
func _reeltest_tick() -> void:
	if frame == 1:
		show_help = false
		posing = true
		wave_i = waves.size()
		bench_len = 200
		player.gx = 200
		player.gy = 300
		var o := Prop.new()
		o.setup("crate", "reel")
		o.gx = 236
		o.gy = 300
		world.add_child(o)
		o.sync_node()
	if frame % 26 == 5 and frame < 120 and player.state != G.ST.ATTACK:
		player.facing = 1
		player.move_start("jab3")
	if frame == 170:
		for pk in get_tree().get_nodes_in_group("pickups"):
			if pk.kind == "reel":
				pk.collect(player)
	if frame in [150, 180]:
		print("[bobine] f=%d bobines=%s au_sol=%d" % [frame, G.reels.keys(), get_tree().get_nodes_in_group("pickups").filter(func(p): return p.kind == "reel").size()])


## Banc : l'Égaré avance, prend un coup fatal à f=200 et le temps recule
func _rewindtest_tick() -> void:
	if frame == 1:
		show_help = false
		posing = true
		wave_i = waves.size()
		bench_len = 360
		player.gx = 140
		player.gy = 300
		for i in 2:
			var e := Enemy.new()
			e.setup("grunt")
			e.gx = 420 + i * 40
			e.gy = 290 + i * 20
			world.add_child(e)
	if frame > 10 and frame < 200 and rewind_t == 0 and not rewind_used:
		player.gx += 1.2
		player.facing = 1
	if frame == 200:
		player.lives = 1          # le rembobinage n'est proposé qu'à la dernière vie
		player.hp = 0
		player.state = G.ST.DEAD
		player.timer = 70
	if frame == 240:
		player.buf.attack = 8     # le joueur accepte la proposition
	if frame % 20 == 0:
		print("[rewind] f=%d x=%.0f pv=%d état=%s poche=%d utilisé=%s offre=%d" % [frame, player.gx, player.hp, G.ST.keys()[player.state], G.bank, rewind_used, player.rewind_offer])


func check_game_over() -> void:
	for p in players:
		if p.lives > 0 or p.state != G.ST.DEAD:
			return
	if not game_over:
		Audio.music("game_over", 0.5)
	game_over = true


func alive_players() -> Array:
	var r := []
	for p in players:
		if p.visible and not (p.state == G.ST.DEAD and p.lives <= 0):
			r.append(p)
	return r if r.size() > 0 else [player]


func fx_text(x: float, y: float, z: float, t: String, c: Color, big := false, size := 19) -> void:
	var f := _fx("text", x, y, z, 90 if big else 50)
	f.fs = size
	f.big = big
	f.txt = t
	f.col = c


# ------------------------------------------------------------------ boucle
func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	match ev.keycode:
		KEY_F1 when training: G.debug = not G.debug
		KEY_F2 when training:
			Engine.time_scale = 0.25 if Engine.time_scale == 1.0 else 1.0
			G.slow = Engine.time_scale < 1.0
		KEY_ESCAPE:
			# en jeu, Échap ouvre le menu pause (voir pause.gd) ; sur les écrans de fin, il quitte
			if victory() or game_over:
				to_paladium()


func _physics_process(_d: float) -> void:
	frame += 1
	_duel_tick()
	if "--perf" in OS.get_cmdline_user_args():
		if frame == 1:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
		if frame > 120:
			_perf[0] += 1
			_perf[1] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			_perf[2] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			_perf[3] += Engine.get_frames_per_second()
			_perf[4] = maxf(_perf[4], Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		if frame == 2400:
			var n: float = _perf[0]
			print("[perf] lowres=%s fps=%.0f process=%.2fms physics=%.2fms pire_process=%.1fms vram=%.0fMo" % [G.lowres, _perf[3] / n, _perf[1] / n, _perf[2] / n, _perf[4],
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
			get_tree().quit()
	if "--keytest" in OS.get_cmdline_user_args():
		# banc : J1 au clavier ; D enfoncé (code logique seul) puis relâché, puis D enfoncé (position physique seule)
		if frame == 1:
			G.slots[0].dev = G.DEV_KEYS
			player.dev = G.DEV_KEYS
			wave_i = waves.size()
		if frame in [20, 60, 80, 120]:
			var ev := InputEventKey.new()
			ev.pressed = frame in [20, 80]
			if frame < 70:
				ev.keycode = KEY_D
			else:
				ev.physical_keycode = KEY_D
			Input.parse_input_event(ev)
		if frame in [19, 59, 79, 119]:
			print("[clavier] f=%d x=%.0f" % [frame, player.gx])
		if frame == 130:
			get_tree().quit()
	var jt := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jointest"):
			jt = a
	if jt != "":
		# banc : J1 au clavier, puis la manette n°1 appuie sur OPTIONS (rejoint), puis sur ✕ (saute)
		if frame == 1:
			G.slots[0].dev = G.DEV_KEYS
			player.dev = G.DEV_KEYS
			if jt.ends_with("=libre"):
				G.slots[0].hero = "?"     # banc : J1 « libère » Nyssa, J2 doit la recevoir
		if frame in [30, 70]:
			var ev := InputEventJoypadButton.new()
			ev.device = 1
			ev.button_index = JOY_BUTTON_START if frame == 30 else JOY_BUTTON_A
			ev.pressed = true
			Input.parse_input_event(ev)
		if frame == 60:
			print("[coop] joueurs=%d pause=%s héros=%s refus=%s" % [players.size(), get_tree().paused, G.slots.map(func(x): return x.hero), G.join_error])
			if G.shots_dir != "":
				get_viewport().get_texture().get_image().save_png(G.shots_dir + "/join.png")
		if frame == 100:
			print("[coop] joueurs=%d (le ✕ d'une manette déjà en jeu ne fait pas rejoindre)" % players.size())
			get_tree().quit()
	if "--walktest" in OS.get_cmdline_user_args() and frame >= 8:
		var cf: Array = player.current_frame()
		print("[walk] f=%d x=%.1f cam=%.1f face=%d %s/%d" % [frame, player.gx, cam_x, player.facing, cf[0], cf[1]])
	if "--grabtest=saut" in OS.get_cmdline_user_args() and frame % 4 == 0 and frame >= 16 and frame < 160:
		var en = get_tree().get_nodes_in_group("enemies")[0]
		print("[saut] f=%d z=%.0f état=%d face=%d coup=%s | ennemi gauche état=%d" % [frame, player.gz, player.state, player.facing, player.move.name if player.move != null else "-", en.state])
	if "--grabtest=largage" in OS.get_cmdline_user_args() and frame >= 28 and frame < 90:
		var en = get_tree().get_nodes_in_group("enemies")[0]
		print("[largage] f=%d joueur z=%.0f état=%d | ennemi z=%.1f état=%d" % [frame, player.gz, player.state, en.gz, en.state])
	if "--grabtest=r2" in OS.get_cmdline_user_args() and frame % 10 == 0 and frame >= 10:
		var en = get_tree().get_nodes_in_group("enemies")[0]
		print("[r2] f=%d joueur=%s/%s face=%d | ennemi x=%.0f état=%d (joueur x=%.0f)" % [frame, player.state, player.grab_act, player.facing, en.gx, en.state, player.gx])
	if "--padj1test" in OS.get_cmdline_user_args():
		# banc : partie lancée au clavier, puis J1 joue à la manette n°0 (croix droite maintenue, puis □)
		if frame == 1:
			G.slots[0].dev = G.DEV_KEYS
			player.dev = G.DEV_KEYS
			G.test_pads = [0]
			set_meta("x0", player.gx)
		if frame in [10, 70, 80]:
			var ev := InputEventJoypadButton.new()
			ev.device = 0
			ev.button_index = JOY_BUTTON_DPAD_RIGHT if frame != 80 else G.padb["atk"]
			ev.pressed = frame != 70
			Input.parse_input_event(ev)
		if frame == 70:
			print("[padj1] J1 clavier + manette : avancé de %.0f px" % (player.gx - float(get_meta("x0"))))
		if frame == 84:
			print("[padj1] □ manette -> état=%s" % player.state)
			get_tree().quit()
	if frame == 90 and "--frontback" in OS.get_cmdline_user_args():
		to_paladium()   # banc : retour au cinéma comme depuis le menu pause
	if "--rewindtest" in OS.get_cmdline_user_args():
		_rewindtest_tick()
	if "--holetest" in OS.get_cmdline_user_args():
		_holetest_tick()
	if "--airtest" in OS.get_cmdline_user_args() and frame == 254:
		player.move_start("rising")
	if "--reeltest" in OS.get_cmdline_user_args():
		_reeltest_tick()
	if "--coupstest" in OS.get_cmdline_user_args() and is_instance_valid(player):
		var es := get_tree().get_nodes_in_group("enemies")
		if es.size() > 0 and frame in [16, 134, 214, 294, 374, 462, 616, 780]:
			es.sort_custom(func(a, b): return absf(a.gx - player.gx) < absf(b.gx - player.gx))
			player.facing = 1 if es[0].gx >= player.gx else -1
		match frame:
			140: player.move_start("charge_spell")
			220: player.move_start("rising")
			300: player.move_start("dash_slide")
			380: player.move_start("finisher")
			465, 615: player.meter = G.METER_MAX
			790:
				player.meter = G.METER_MAX
				start_ultra(player)
	if "--ultratest" in OS.get_cmdline_user_args() and frame == 2:
		# loin dans la Strate, pour que le retour au début se voie
		var ox := 1200.0
		locked = false
		player.gx += ox
		for e in get_tree().get_nodes_in_group("enemies"):
			e.gx += ox
		cam_x = player.gx - G.GAME_W * 0.3
	if "--ultratest" in OS.get_cmdline_user_args() and frame == 30:
		player.meter = G.METER_MAX
		player.buf.ultra = G.BUFFER_FRAMES
	if "--ultratest" in OS.get_cmdline_user_args() and ultra_t == 1:
		var alive := 0
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.hp > 0:
				alive += 1
		print("[ultra] fin : ennemis encore debout = %d" % alive)
	if ultra_t > 0:
		_ultra_tick()
		hud.queue_redraw()
		if G.shots_dir != "" and "--ultratest" in OS.get_cmdline_user_args() and frame % 6 == 0:
			get_viewport().get_texture().get_image().save_png("%s/u%05d.png" % [G.shots_dir, frame])
		return
	if rewind_t > 0:
		_rewind_tick()
		hud.queue_redraw()
		if posing and G.shots_dir != "" and frame % 3 == 0:
			get_viewport().get_texture().get_image().save_png("%s/p%05d.png" % [G.shots_dir, frame])
		return
	_rewind_input()
	if frame % 5 == 0 and not finished:
		_rewind_snap()
	if G.combo_timer > 0:
		G.combo_timer -= 1
		if G.combo_timer == 0:
			G.combo = 0
	G.best_combo = maxi(G.best_combo, G.combo)
	G.super_flash = maxi(0, G.super_flash - 1)
	if super_frame > 0:
		super_frame -= 1
		super_frame_in += 1
	else:
		super_frame_in = 0

	if "--checktest" in OS.get_cmdline_user_args() and players.size() > 1:
		# banc : deux héros côte à côte, J1 appuie sur L1 -> check
		if frame == 2:
			wave_i = waves.size()
			for i in 2:
				players[i].bot = false
				players[i].gx = 220.0 + i * 50.0
				players[i].gy = 300.0
		if frame == 30:
			players[0].buf.taunt = G.BUFFER_FRAMES
		if frame in [40, 52, 62, 90]:
			print("[check] f=%d face=%d,%d x=%d,%d etats=%d,%d avec=%s,%s super=%d,%d" % [frame, players[0].facing, players[1].facing, players[0].gx, players[1].gx, players[0].state, players[1].state, players[0].check_with != null, players[1].check_with != null, players[0].meter, players[1].meter])
		if G.shots_dir != "" and frame >= 28 and frame <= 84 and frame % 4 == 0:
			get_viewport().get_texture().get_image().save_png("%s/c%05d.png" % [G.shots_dir, frame])
		if frame == 100:
			get_tree().quit()
	if tour:
		wave_i = waves.size()
		player.gx = 60 + frame * 6
		player.gy = 300
		if frame % 20 == 0 and G.shots_dir != "":
			get_viewport().get_texture().get_image().save_png("%s/t%05d.png" % [G.shots_dir, frame])
		if player.gx > G.level_w + 200:
			get_tree().quit()
	# vagues : verrouillage de l'arène
	var lead := -INF
	var last := INF
	for p in alive_players():
		lead = maxf(lead, p.gx)
		last = minf(last, p.gx)
	_garage_tick(lead)
	var lp: Fighter = null             # joueur de tête (caméra en hauteur, déclenchement des vagues d'allée)
	for p in alive_players():
		if lp == null or p.gx > lp.gx or (p.gx == lp.gx and p.gy < lp.gy):
			lp = p
	var lreg = G.floor_region(lp.gx, lp.gy) if lp != null else null
	var in_alley: bool = lreg != null and lreg.get("cam", "") == "follow"
	for lf in lifts:
		if not lf.riding and not lf.arrived() and wave_i > lf.wave:
			lf.skip()
	if lift != null and not lift.riding and wave_i > lift.wave:
		for lf in lifts:
			if lf.wave >= wave_i:
				lift = lf
				break
	if not locked and wave_i < waves.size() and lead >= waves[wave_i].trigger \
			and (not waves[wave_i].has("ty") or (lp != null and lp.gy <= float(waves[wave_i].ty))):
		locked = true
		lock_y = roundf(cam_y)
		lock_alley = in_alley
		lock_x = clampf(roundf(cam_x), 0, G.level_w - G.GAME_W)
		# intérieur (atelier, repaire) : l'arène tient entre ses murs, on ne voit pas la rue derrière la cloison
		for z in zones:
			if "_int_" in str(z.name) and lead >= float(z.x) and lead < float(z.x) + float(z.w):
				lock_x = clampf(lock_x, float(z.x), maxf(float(z.x), float(z.x) + float(z.w) - G.GAME_W))
		if waves[wave_i].has("lock"):
			lock_x = float(waves[wave_i].lock)       # cadrage imposé : le vide entre deux voitures au milieu de l'écran
		spawn_queue = waves[wave_i].list.duplicate()
		for e in world.get_children():
			if e is Enemy and e.lurk == "phone" and e.wave_idx == wave_i:
				e.lurk_wake()
				spawn_queue.erase(e.variant)
		_coop_scale()
		spawn_timer = 20
		if lift != null and wave_i == lift.wave:
			lock_x = float(lift.reg.x0)
			lift.start()
	if locked:
		if lift != null and lift.riding:
			lift.tick(spawn_queue.is_empty() and get_tree().get_nodes_in_group("enemies").is_empty())
			lock_y = float(lift.reg.top) - G.FLOOR_TOP
			if get_tree().get_nodes_in_group("enemies").size() >= 3 + _coop_n() - 1:
				spawn_timer = maxi(spawn_timer, 12)        # les suivants attendent sur les paliers
		if spawn_queue.size() > 0 and (Entree.on() or ultra_t > 0 and spawn_queue[0] in BOSSES):
			pass                           # un boss se dévoile, ou attend la fin d'un ULTRA pour le faire
		elif spawn_queue.size() > 0:
			spawn_timer -= 1
			_diver_tick()
			if spawn_timer <= 0:
				var k: String = ""
				for q in spawn_queue:
					if q != "diver" or street == null:
						k = q
						break
				if k != "":
					spawn_queue.erase(k)
					spawn_enemy(k)
					diver_wait = 0
				elif diver_wait >= DIVER_LAST:
					# plus que des Plongeurs : ils sortent en dernier, 5 s après le dernier renfort
					spawn_enemy(spawn_queue.pop_front())
				spawn_timer = maxi(20, 45 - 8 * (_coop_n() - 1))     # coop : les renforts arrivent plus vite
		elif get_tree().get_nodes_in_group("enemies").is_empty() and (lift == null or not lift.riding) and (kairos == null or kairos.may_end()):
			locked = false
			wave_i += 1
			go_timer = 150
			G.tokens = G.max_tokens
			if wave_i >= waves.size():
				finished = true
				_defis_end()
				G.add_shards(G.STRATE_PRIME)
				if not G.demo and G.mode == "story":
					if not G.world_done(G.world_id):
						for h in Frontend.HEROES:       # première victoire ici : un Égaré est peut-être libéré
							if h.has("lock") and not G.freed.has(h.id) and Frontend.WORLDS[h.lock].id == G.world_id \
									and FileAccess.file_exists("res://assets/characters/%s/%s.json" % [h.id, h.id]):   # pas encore de planches : il attendra
								freed_hero = h
					G.mark_world_done(G.world_id)   # la Strate suivante s'allume au Paladium
	go_timer = maxi(0, go_timer - 1)

	# caméra : ne revient jamais en arrière (classique du beat'em up)
	# coop : on suit le joueur de tête sans perdre de vue le dernier
	var target := lead - G.GAME_W * 0.4
	if lead - last > 60.0:
		target = minf((lead + last) * 0.5 - G.GAME_W * 0.5, last - 40.0)
	target = clampf(target, 0, G.level_w - G.GAME_W)
	if fade_rect != null and garage_st < 3 and not tour:
		target = minf(target, wdata.garage[3] - G.GAME_W)     # le repaire ne se voit qu'une fois la porte passée
	if ride != null and ride.rolling():
		target = clampf(target, ride.x0, ride.x1 - G.GAME_W)      # on ne voit jamais les bouts du train pendant qu'il roule
	if locked:
		target = lock_x
	elif in_alley:
		target = (float(lreg.x0) + float(lreg.x1)) * 0.5 + G.floor_dx(lreg, lp.gy) - G.GAME_W * 0.5      # allée verticale : cadrée au milieu
	else:
		target = maxf(target, cam_x)
	cam_x = lerpf(cam_x, target, 0.12)
	# hauteur de la caméra : la bande où marche le joueur de tête garde sa place à l'écran ;
	# dans une allée verticale, la caméra le suit de bas en haut
	var ty := 0.0
	if lreg != null:
		if in_alley:
			ty = clampf(lp.gy - 300.0, float(lreg.top) - G.FLOOR_TOP, float(lreg.top) + float(lreg.h) - G.FLOOR_BOTTOM)
		else:
			ty = G.floor_top_at(lreg, lp.gx) - G.FLOOR_TOP + float(lreg.get("cam_dy", 0.0))
	elif not G.floors.is_empty():
		ty = cam_y
	if locked:
		ty = lock_y
	cam_y = lerpf(cam_y, ty, 0.12) if lift == null or not lift.riding or absf(ty - cam_y) > 3.0 else ty
	# tours d'attaque : recomptés, pour qu'un ennemi disparu avec le sien (chute, sortie de scène) n'endorme pas les autres
	var held := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_token:
			held += 1
	G.tokens = G.max_tokens - held
	G.arena_t = lock_y + 150.0 if locked and lock_alley else -INF
	G.arena_b = lock_y + G.GAME_H - 8.0 if locked and lock_alley else INF
	G.arena_l = cam_x
	G.arena_r = minf(cam_x + G.GAME_W, G.level_w)
	if locked:
		G.arena_l = minf(lock_x, cam_x)       # la caméra glisse jusqu'au cadrage : personne n'est téléporté
		G.arena_r = lock_x + G.GAME_W
	_apply_cam()
	# la cible reste affichée 2 s après le dernier coup
	if focus != null:
		focus_t += 1
		if focus_t > 120 or not is_instance_valid(focus):
			focus = null
	if "--tenuetest" in OS.get_cmdline_user_args():
		_tenuetest_tick()
	outfit_t = maxi(0, outfit_t - 1)
	if not finished and not game_over:
		G.time_frames += 1
		_defis_tick()
	if victory():
		victory_t += 1
		if victory_t == 1:
			Audio.stop_music(1.0)
			Audio.cue("jingle", 0.0, 0.0)       # écran de victoire : le jingle de réussite
	var confirm := Input.is_physical_key_pressed(KEY_J) or G.pad_pressed(JOY_BUTTON_A)
	for sl in G.slots:
		if sl.dev >= 0 and Input.is_joy_button_pressed(sl.dev, JOY_BUTTON_A):
			confirm = true
	if G.pad_pressed(JOY_BUTTON_B) and ((victory() and victory_t > Hud.TALLY_END) or game_over):
		to_paladium()
		return
	if confirm and ((victory() and victory_t > Hud.TALLY_END) or game_over):
		Engine.time_scale = 1.0
		if victory():
			G.checkpoint = {}
		get_tree().reload_current_scene()
		return
	# pendant un super : le décor s'assombrit, les personnages ressortent
	var dark := (0.55 if G.opt.flash else 0.3) * G.super_flash / 14.0
	bg.modulate = Color(1 - dark, 1 - dark, 1 - dark * 0.7)
	hud.queue_redraw()

	if training:
		_training_tick()
	if posing:
		if combo_script.size() > 0 and frame % 4 == 0:
			for e in get_tree().get_nodes_in_group("enemies"):
				print("[combo] f=%d nyssa=%s/%s%s z=%d | ennemi=%s z=%d dx=%d pv=%d | combo=%d" % [frame, G.ST.keys()[player.state], player.move.name if player.move != null else "-", player.grab_act, player.gz, G.ST.keys()[e.state], e.gz, e.gx - player.gx, e.hp, G.combo])
		if "--proptest" in OS.get_cmdline_user_args():
			_proptest_tick()
		if "--wrecktest" in OS.get_cmdline_user_args() and frame > 150:
			player.gx += 2.0   # elle avance : les rats détalent sous l'épave
		if "--bosstest" in OS.get_cmdline_user_args():
			player.hp = 999999
			for e in get_tree().get_nodes_in_group("enemies"):
				if frame == 760:
					e.hp = int(e.hp_max * 0.45)
				if "--bossko" in OS.get_cmdline_user_args() and frame in [100, 330]:
					# banc : renversé (puis mis KO à la 2e fois) pour vérifier les images au sol
					e.act = ""
					e.move = null
					e.state = G.ST.AIRBORNE
					e.vz = 5.0
					e.vx = 2.0
					e.gz = 0.5
					if frame == 330:
						e.hp = 0
				if frame % 30 == 0:
					print("[boss] f=%d act=%s t=%d etat=%s pv=%d phase2=%s dx=%d" % [frame, e.act, e.t, G.ST.keys()[e.state], e.hp, e.phase2, e.gx - player.gx])
		G.arena_l = cam_x if "--ultratest" in OS.get_cmdline_user_args() else 0.0
		G.arena_r = G.arena_l + 640
		if frame % (1 if "--bossko" in OS.get_cmdline_user_args() or ("--every" in OS.get_cmdline_user_args() and frame >= 108 and frame < 160) else 4) == 0 and G.shots_dir != "":
			get_viewport().get_texture().get_image().save_png("%s/p%05d.png" % [G.shots_dir, frame])
		if frame >= (bench_len if bench_len > 0 else (480 if victory() else (420 if combo_script.size() > 0 else 230))):
			get_tree().quit()
	if G.demo_mul > 1.0:                  # banc --costaud : il ne tombe jamais à court
		for q in players:
			if is_instance_valid(q) and q.lives > 0:
				q.lives = maxi(q.lives, 3)
				if frame % 12 == 0 and q.hp > 0:
					q.hp = mini(q.hp + 1, G.hero_data(q.hero_id).hp)
				if frame % 9 == 0:
					q.meter = mini(q.meter + 1, G.METER_MAX)
	if G.demo:
		if G.shots_dir != "" and frame % G.shot_step == 0:
			get_viewport().get_texture().get_image().save_png("%s/f%05d.png" % [G.shots_dir, frame])
		if frame % 120 == 0:
			print("[demo] f=%d x=%d vague=%d ennemis=%d combo=%d meilleur=%d ko=%d eclats=%d pv=%d jauge=%d vies=%d y=%d z=%d etat=%d cam=%d %s" % [frame, player.gx, wave_i, get_tree().get_nodes_in_group("enemies").size(), G.combo, G.best_combo, kos, G.shards, player.hp, player.meter, player.lives, player.gy, player.gz, player.state, cam_x, get_tree().get_nodes_in_group("enemies").map(func(e): return "%s:%d(%d,%d,%d e%d)" % [e.kind, e.hp, e.gx, e.gy, e.gz, e.state])])
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--stopx=") and player.gx > float(a.substr(8)) and not locked:
				print("[demo] fin du tronçon f=%d x=%d vague=%d ko=%d" % [frame, player.gx, wave_i, kos])
				get_tree().quit()
		if frame >= (70000 if G.demo_mul > 1.0 else 4200) or (finished and get_tree().get_nodes_in_group("enemies").is_empty() and victory_t >= (480 if "--film" in OS.get_cmdline_user_args() else 0)):
			print("[demo] fin f=%d eclats=%d vagues=%d/%d ko=%d meilleur_combo=%d défis=%s" % [frame, G.shards, wave_i, waves.size(), kos, G.best_combo, defis.map(func(f): return "%s:%s vies perdues %d" % [f.hero, f.st, f.p.lives_lost])])
			get_tree().quit()
