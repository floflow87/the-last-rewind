class_name Hud
extends Node2D
## HUD et ÉCRAN DE VICTOIRE, d'après le design system « HUD des personnages » / « Écran de victoire ».
## Maquettes en 1280 × 720, reproduites ici à moitié (640 × 360). Formes biseautées à 12°.

const SKEW := 0.2126          # tan(12°)
const C_NYSSA := Color("2ec4b6")
const C_NYSSA_DK := Color("1f8f88")
const C_TXT := Color("f4ecdf")
const C_HP := Color("7ce38b")
const C_HP_EMPTY := Color("4a1a24")
const C_CELL := Color("3a3156")
const C_ENEMY := Color("ffb27a")
const C_INK := Color("0b0816")
const SEGS := 10
const TALLY_STEP := 28        # images entre deux lignes du décompte
const TALLY_END := 40 + TALLY_STEP * 8 + 60

var f_title: Font       # titres : police condensée façon Anton
var f_num: Font         # chiffres et textes : police normale (pas de pixel)
var ghosts := {}              # par joueur : vie fantôme (dégâts récents en blanc), clignotement des vies
var save_best := 0
var new_record := false
var tally: Array = []
var vic_tex: Texture2D       # vidéo Higgsfield de victoire (Nyssa de dos qui se retourne), en planche d'images
var vic: Dictionary = {}
var portrait: Texture2D


func _init() -> void:
	f_title = Txt.title()
	f_num = Txt.bold()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # images HD (avatar, vidéo de victoire) lissées
	portrait = G.load_texture(G.hero_portrait())
	# vidéo de victoire propre au héros (planche détourée), celle de Nyssa par défaut
	var vdir := G.hero_dir(G.hero)
	if not ResourceLoader.exists(vdir + "victory_panel.json") and not FileAccess.file_exists(vdir + "victory_panel.json"):
		vdir = "res://assets/characters/nyssa/"
	vic = G.load_json(vdir + "victory_panel.json")
	vic_tex = G.load_texture(vdir + vic.file)
	save_best = G.record(G.world_id)


func _physics_process(_d: float) -> void:
	if G.game == null:
		return
	for p in G.game.players:
		var i: int = p.pidx
		if not ghosts.has(i):
			ghosts[i] = {"last": p.hp, "ghost": float(p.hp), "hold": 0, "lives": p.lives, "flash": 0}
		var gh: Dictionary = ghosts[i]
		if p.hp < gh.last:
			gh.hold = 30
		gh.last = p.hp
		if gh.hold > 0:
			gh.hold -= 1
		else:
			gh.ghost = move_toward(gh.ghost, p.hp, 2.0)
		gh.ghost = maxf(gh.ghost, p.hp)
		if p.lives < gh.lives:
			gh.flash = 90
		gh.lives = p.lives
		gh.flash = maxi(0, gh.flash - 1)


# ------------------------------------------------------------------ outils de dessin
func _para(x: float, y: float, w: float, h: float, c: Color) -> void:
	# parallélogramme biseauté à 12° (le haut part vers la droite)
	var o := h * SKEW
	draw_colored_polygon(PackedVector2Array([Vector2(x + o, y), Vector2(x + w + o, y), Vector2(x + w, y + h), Vector2(x, y + h)]), c)


func _str(f: Font, p: Vector2, t: String, size: int, c: Color, shadow := 1, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	if shadow > 0:
		Txt.draw(self, f, p + Vector2(shadow, shadow), t, align, w, size, Color(C_INK, c.a))
	Txt.draw(self, f, p, t, align, w, size, c)


func _blink(period: int) -> bool:
	return (Time.get_ticks_msec() / period) % 2 == 0


func _draw() -> void:
	var g = G.game
	if g == null or g.player == null:
		return
	if g.victory():
		_draw_victory()
		return
	for p in g.players:
		_draw_frame(p, Vector2(8 + p.pidx * 158, 6))
	_draw_invite()
	_draw_target()
	# plus de bandeau « Strate · zone · vague · chrono » en jeu (le menu pause garde ces infos)
	_draw_combo()
	_draw_boss()
	if g.training:
		_draw_training()
	var gx: float = g.garage_go_x()
	if gx >= 0.0:
		# devant le garage : le GO montre la porte, flèche vers le haut (on entre dans le repaire)
		if (Engine.get_frames_drawn() / 15) % 2 == 0:
			_draw_go(Vector2(gx - 40, 172), true)
	elif g.go_timer > 0 and not g.finished and (g.go_timer / 15) % 2 == 0:
		_draw_go(Vector2(G.GAME_W - 128, G.GAME_H / 2.0 - 6))
	_draw_defis(g)
	if g.game_over:
		_draw_game_over()
	if g.show_help and not (g.pause_menu != null and g.pause_menu.open):
		_draw_help()
	if g.ultra_t > 0:
		_draw_ultra(g)
	elif g.super_frame > 0:
		_draw_super_frame(g)
	if G.slow:
		_str(Txt.body(), Vector2(G.GAME_W - 90, 82), "RALENTI x0.25", 8, G.C_STATIQUE)
	if g.rewind_t > 0:
		_draw_rewind(g.rewind_t)
	for p in g.get_tree().get_nodes_in_group("players"):
		if p.rewind_offer > 0:
			_draw_rewind_offer(p)
			break


## Rembobinage : l'image d'une vieille cassette qu'on rembobine (teinte froide, lignes, bande de tracking, ◀◀)
## Dernière vie, coup fatal : on DEMANDE au joueur de choisir, rembobiner ou terminer la partie
func _draw_rewind_offer(p) -> void:
	var W := float(G.GAME_W)
	var y := G.GAME_H * 0.5 - 30.0
	var el: int = p.REWIND_OFFER - p.rewind_offer
	var a := clampf(el / 10.0, 0, 1)
	var ok: bool = G.game.can_rewind(p)
	var known: bool = G.has_skill(p.hero_id, "rembo")
	draw_rect(Rect2(W * 0.5 - 150, y - 22, 300, 70), Color(0.03, 0.02, 0.06, 0.82 * a))
	draw_rect(Rect2(W * 0.5 - 150, y - 22, 300, 70), Color(G.C_ECLAT, 0.7 * a), false, 1.0)
	_str(f_title, Vector2(0, y), "PLUS DE VIES" if not ok else "REMBOBINER ?", 20, Color(G.C_ECLAT, a), 1, HORIZONTAL_ALIGNMENT_CENTER, W)
	var why := Txt.t("Remonter 5 secondes pour %d Éclats (une fois par Strate)") % G.REWIND_COST
	if not ok:
		why = "Rembobinage : une compétence à débloquer chez Marius" if not known else "Rembobinage déjà utilisé dans cette Strate" if G.game.rewind_used else Txt.t("Rembobinage : %d Éclats requis (tu en as %d)") % [G.REWIND_COST, G.bank]
	_str(f_num, Vector2(0, y + 14), why, 7, Color(1, 1, 1, 0.85 * a), 1, HORIZONTAL_ALIGNMENT_CENTER, W)
	# les choix s'allument quand on peut y répondre
	var b := a * (1.0 if el >= p.OFFER_ARM else 0.4)
	var choices := Txt.t("%s  Terminer la partie") % G.btn("jump")
	if ok:
		choices = Txt.t("%s  Rembobiner        ") % G.btn("atk") + choices
	_str(f_num, Vector2(0, y + 32), choices, 8, Color(1, 1, 1, b), 1, HORIZONTAL_ALIGNMENT_CENTER, W)


func _draw_rewind(rt: int) -> void:
	var act: bool = G.game.rewind_on
	var k: float = 1.0 - float(rt) / float(G.game.rewind_len)
	var W := float(G.GAME_W)
	var H := float(G.GAME_H)
	var a := minf(1.0, minf(k * 6.0, float(rt) / 8.0))
	draw_rect(Rect2(0, 0, W, H), Color(0.12, 0.1, 0.35, 0.35 * a))
	for y in range(0, int(H), 3):
		draw_rect(Rect2(0, y, W, 1), Color(0, 0, 0, 0.22 * a))
	# bandes de tracking qui remontent l'écran
	var t := Time.get_ticks_msec()
	for i in 2:
		var by := fposmod(H - (t * 0.35 + i * 170.0), H + 40) - 20
		draw_rect(Rect2(0, by, W, 7 + i * 4), Color(1, 1, 1, 0.08 * a))
		for j in 26:
			var nx := fposmod(sin(j * 12.9898 + t * 0.01 + i) * 43758.5453, 1.0) * W
			draw_rect(Rect2(nx, by + randf() * 8, randf_range(4, 22), 1), Color(1, 1, 1, 0.45 * a))
	# ◀◀ REMBOBINAGE + compteur de bande qui recule
	var blink := (t / 250) % 2 == 0
	var p := Vector2(22, H - 30)
	for i in 2:
		var x := p.x + i * 11
		draw_colored_polygon(PackedVector2Array([Vector2(x, p.y - 7), Vector2(x, p.y + 7), Vector2(x - 11, p.y)]), Color(C_TXT, a if blink else a * 0.6))
	_str(f_title, p + Vector2(18, 7), "REMBOBINAGE", 16, Color(C_TXT, a), 2)
	var secs: float = (3.0 if act else 5.0) * (1.0 - k)
	_str(f_num, Vector2(W - 120, H - 22), "-00:00:0%d:%02d" % [int(secs), int(fmod(secs, 1.0) * 30)], 9, Color(C_TXT, a), 1)
	if act:
		return
	_shard_icon(Vector2(W - 120, 22), 5)
	_str(f_num, Vector2(W - 110, 26), Txt.t("-%d ÉCLATS") % G.REWIND_COST, 9, Color(G.C_ECLAT, a), 1)


## Entraînement : bandeau du dojo, dégâts du dernier combo, meilleur combo de la séance
func _draw_training() -> void:
	var g = G.game
	var x := G.GAME_W - 168.0
	var y := 8.0 + _coop_dy()
	_para(x, y, 160, 44, Color(0.04, 0.03, 0.08, 0.82))
	_para(x, y, 3, 44, G.C_STATIQUE)
	_str(f_title, Vector2(x + 9, y + 13), "ENTRAÎNEMENT · DOJO", 9, Color("ffd166"), 1)
	_str(f_num, Vector2(x + 9, y + 26), Txt.t("Dégâts du combo  %d") % g.train_dmg, 7, C_TXT, 1)
	_str(f_num, Vector2(x + 9, y + 37), Txt.t("Meilleur combo  %d") % g.train_best, 7, C_TXT, 1)
	var pad := G.pad() >= 0
	var a := G.btn("atk") if pad else "J"
	var j := G.btn("jump") if pad else "K"
	_para(8, G.GAME_H - 40.0, 400, 22, Color(0.04, 0.03, 0.08, 0.82))
	_para(8, G.GAME_H - 40.0, 3, 22, Color("ffd166"))
	_str(f_num, Vector2(17, G.GAME_H - 31.0), Txt.t("COMBO MORTEL · %s lanceur · ↓+%s piqué (en l'air) ou faucheuse (au sol) · course+%s charge") % [j, a, a], 7, Color("ffd166"), 1)
	_str(f_num, Vector2(17, G.GAME_H - 21.5), Txt.t("%s ×4 coup final · %s super. Varie : trois autres avant de reprendre la même. Anneau doré = relance !") % [a, G.btn("super") if pad else "L"], 6, C_TXT, 1)
	_str(f_num, Vector2(0, G.GAME_H - 6), "Vie et super illimitées · Pause pour quitter le dojo", 6, Color(C_TXT, 0.7), 1, HORIZONTAL_ALIGNMENT_CENTER, G.GAME_W)


# ------------------------------------------------------------------ 1 à 5 : cadre de la joueuse
func _draw_frame(p: Player, o: Vector2) -> void:
	var coop: bool = G.game.players.size() > 1
	var col: Color = G.PLAYER_COLORS[p.pidx] if coop else C_NYSSA
	var gh: Dictionary = ghosts.get(p.pidx, {"ghost": float(p.hp), "flash": 0})
	var hp_ghost: float = gh.ghost
	var out: bool = p.lives <= 0 and p.state == G.ST.DEAD
	var hurt := p.state in [G.ST.HITSTUN, G.ST.AIRBORNE, G.ST.KNOCKDOWN, G.ST.DEAD]
	var full := p.meter >= G.METER_MAX
	# halo turquoise de résonance quand la jauge est pleine
	if full:
		var glow := 0.25 + 0.2 * sin(Time.get_ticks_msec() * 0.008)
		_para(o.x - 3, o.y - 3, 151, 39, Color(G.C_STATIQUE, glow))
	if hurt:
		_para(o.x - 1, o.y - 1, 147, 35, G.C_DANGER)
	# plaque
	_para(o.x, o.y, 145, 33, Color(0.04, 0.03, 0.08, 0.85))
	_para(o.x, o.y + 32, 145, 1, col)
	_para(o.x, o.y, 3, 33, col)
	# 1 · portrait, fond à la couleur du héros (rouge quand elle est touchée)
	var pr := Rect2(o.x + 5, o.y + 2.5, 28, 28)
	draw_rect(pr, G.C_DANGER if hurt else (G.C_STATIQUE if full else col))
	# avatar dessiné du héros de CE joueur (56 px = net en 1280×720)
	var port := _portrait(p.hero_id)
	draw_texture_rect(port, pr, false, Color(1, 0.75, 0.75) if hurt else Color.WHITE)
	draw_rect(pr, C_INK, false, 1.0)
	# 2 · nom
	_str(f_title, o + Vector2(38, 10), (Txt.t("J%d · ") % (p.pidx + 1) if coop else "") + Txt.t(G.hero_data(p.hero_id).name), 9, col, 0)
	# 5 · score
	# score de chaque joueur en coop (individuel), score de l'équipe en solo
	if coop or p.pidx == 0:
		_str(f_num, o + Vector2(80, 9), "%07d" % (G.pscore[p.pidx] if coop else G.score), 7, C_TXT, 0, HORIZONTAL_ALIGNMENT_RIGHT, 58)
	if out:
		_str(f_title, o + Vector2(38, 27), "HORS JEU", 9, G.C_DANGER, 0)
		return
	# 3 · vie à segments (blanc = dégâts récents, rouge clignotant = vie critique)
	var per := float(p.hp_max) / SEGS
	var crit := p.hp <= p.hp_max * 0.3
	for i in SEGS:
		var lo := i * per
		var c := C_HP_EMPTY
		if p.hp > lo + per * 0.5:
			c = G.C_DANGER if crit else C_HP
			if crit and not _blink(160):
				c = Color("ff7a7a")
		elif hp_ghost > lo + per * 0.5:
			c = Color.WHITE
		_para(o.x + 38 + i * 10, o.y + 13, 9, 6, c)
	# 4 · jauge d'Éclats : 3 cellules ambre
	for i in 3:
		var x := o.x + 38 + i * 17
		var fill := clampf(float(p.meter - i * G.METER_BAR) / G.METER_BAR, 0, 1)
		if fill >= 1.0:
			_para(x - 1, o.y + 21, 17, 8, Color(G.C_ECLAT, 0.35))
		_para(x, o.y + 22, 15, 6, C_CELL)
		if fill > 0:
			_para(x, o.y + 22, 15 * fill, 6, G.C_ECLAT if fill >= 1.0 else Color(G.C_ECLAT, 0.8))
	# 4a · fine jauge de nargue : pleine = la prochaine provocation rend une demi-barre de super
	var tk := 1.0 - float(p.taunt_cd) / float(p.TAUNT_CD)
	_para(o.x + 38, o.y + 29.5, 49, 1.6, Color(C_CELL, 0.9))
	if tk > 0.0:
		var tc := Color(0.72, 0.55, 1.0, 0.55) if tk < 1.0 else Color(0.8, 0.62, 1.0, 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008))
		_para(o.x + 38, o.y + 29.5, 49 * tk, 1.6, tc)
	# 4c · rembobinage : la double flèche s'allume quand la bande est prête
	if G.has_skill(p.hero_id, "rembo"):
		var rk: float = 1.0 - float(G.game.rewind_cd) / G.REWIND_CD
		var ready_: bool = rk >= 1.0 and p.meter >= G.METER_BAR * G.REWIND_BARS
		var rc := Color(G.C_STATIQUE, 1.0 if ready_ else 0.3 + 0.25 * rk)
		for i in 2:
			G.draw_tri(self, Vector2(o.x + 152 + i * 5.5, o.y + 27), -1, 3.2, rc)
	# 4b · Éclats en poche (à dépenser chez Marius ou pour rembobiner), qui pulse à chaque Éclat ramassé
	if not G.game.training:
		var pulse := clampf(1.0 - (Time.get_ticks_msec() - _bank_t) / 300.0, 0, 1)
		_shard_icon(Vector2(o.x + 99, o.y + 25), 3.6 + pulse * 1.5)
		_str(f_num, o + Vector2(105, 28), str(G.bank), 7, G.C_ECLAT.lerp(Color.WHITE, pulse), 0)
		if G.bank != _bank_seen:
			if G.bank > _bank_seen:
				_bank_t = Time.get_ticks_msec()
			_bank_seen = G.bank
	_draw_lives(p, col, int(gh.flash), Vector2(o.x, o.y + 36))


var _bank_seen := -1
var _bank_t := 0


## Éclat : un losange de verre ambré
func _shard_icon(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r * 0.8, 0), c + Vector2(0, r * 1.3), c + Vector2(-r * 0.8, 0)])
	draw_colored_polygon(pts, G.C_ECLAT)
	draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c]), Color("ffe3a3"))
	pts.append(pts[0])
	draw_polyline(pts, C_INK, 1.0)


## Vies : un bandeau sous le cadre, une tête de Nyssa par essai (grisée quand il est perdu)
var _ports := {}

## Portrait du héros d'un joueur (mis en cache), celui de J1 par défaut
func _portrait(id: String) -> Texture2D:
	if id == "" or id == G.hero:
		return portrait
	if not _ports.has(id):
		var hd: Dictionary = G.hero_data(id)
		_ports[id] = G.load_texture(G.hero_portrait(id)) if hd.has("portrait") else portrait
	return _ports[id]


func _draw_lives(p: Player, col: Color, lives_flash: int, o: Vector2) -> void:
	var total := p.lives + p.lives_lost
	var w := 44.0 + total * 17.0
	var hot := lives_flash > 0 and (lives_flash / 8) % 2 == 0
	_para(o.x, o.y, w, 17, Color(0.04, 0.03, 0.08, 0.85))
	_para(o.x, o.y, 3, 17, G.C_DANGER if hot else col)
	_str(f_title, o + Vector2(7, 12.5), "VIES", 9, G.C_DANGER if hot else C_TXT, 0)
	for i in total:
		var r := Rect2(o.x + 33 + i * 17, o.y + 2, 13, 13)
		var alive := i < p.lives
		draw_rect(r, col if alive else Color(0.18, 0.15, 0.24))
		draw_texture_rect(_portrait(p.hero_id), r, false, Color.WHITE if alive else Color(0.3, 0.27, 0.35, 0.8))
		draw_rect(r, C_INK, false, 1.0)
		if not alive:
			draw_line(r.position + Vector2(2, 2), r.end - Vector2(2, 2), G.C_DANGER, 1.5)
			draw_line(Vector2(r.end.x - 2, r.position.y + 2), Vector2(r.position.x + 2, r.end.y - 2), G.C_DANGER, 1.5)
	_str(f_title, o + Vector2(36 + total * 17, 12.5), "×%d" % p.lives, 9, Color("ffd166") if not hot else G.C_DANGER, 1)
	if p.weapon == "bar":
		# arme en main : petite barre et coups restants, en rouge sur les deux derniers
		var bx := o.x + w + 8
		_para(bx, o.y, 58, 17, Color(0.04, 0.03, 0.08, 0.85))
		draw_line(Vector2(bx + 6, o.y + 11), Vector2(bx + 28, o.y + 6), Color(0.25, 0.18, 0.14), 4.0)
		draw_line(Vector2(bx + 6, o.y + 11), Vector2(bx + 28, o.y + 6), Color(0.85, 0.5, 0.25), 2.0)
		_str(f_title, Vector2(bx + 33, o.y + 12.5), "×%d" % p.weapon_uses, 9, G.C_DANGER if p.weapon_uses <= 2 else Color("ffd166"), 0)


## Coop : invitation à rejoindre dans le premier emplacement libre, quand un périphérique libre est branché
func _draw_invite() -> void:
	var d := G.free_dev()
	if d == -99 or G.demo:
		return
	var i: int = G.game.players.size()
	var o := Vector2(8 + i * 158, 6)
	var a := 0.55 + 0.35 * sin(Time.get_ticks_msec() * 0.005)
	_para(o.x, o.y, 120, 22, Color(0.04, 0.03, 0.08, 0.6))
	_para(o.x, o.y, 3, 22, Color(G.PLAYER_COLORS[i], a))
	_str(f_title, o + Vector2(8, 10), Txt.t("J%d") % (i + 1), 9, Color(G.PLAYER_COLORS[i], a), 0)
	var k := "Entrée" if d == G.DEV_KEYS else ("OPTIONS" if G.pad_ps() else "START")
	_str(f_txt_small(), o + Vector2(26, 9.5), Txt.t("Appuie sur %s pour rejoindre") % k, 6, Color(C_TXT, a), 0)


func f_txt_small() -> Font:
	return f_num


# ------------------------------------------------------------------ 6 : cible
func _draw_target() -> void:
	var e = G.game.focus
	if not is_instance_valid(e) or e.is_boss:
		return
	var y := 73.0 + _coop_dy()
	_str(f_title, Vector2(20, y), e.display_name, 7, C_ENEMY)
	_para(19, y + 3, 77, 6, C_INK)
	_para(20, y + 4, 75, 4, Color("2a1420"))
	_para(20, y + 4, 75.0 * maxf(0, e.hp) / e.hp_max, 4, G.C_DANGER)


## En coop, les cadres des joueurs occupent toute la largeur : les infos descendent d'un cran
func _coop_dy() -> float:
	return 22.0 if G.game.players.size() > 1 or G.free_dev() != -99 else 0.0


# ------------------------------------------------------------------ infos de niveau + chrono
func _clock(frames: int) -> String:
	var s := frames / 60
	return "%02d:%02d" % [s / 60, s % 60]


func _draw_level_info() -> void:
	var g = G.game
	var t := Txt.t("%s · VAGUE %d/%d · %s") % [g.zone_name(), mini(g.wave_i + 1, g.waves.size()), g.waves.size(), _clock(G.time_frames)]
	_str(f_num, Vector2(0, 50 + _coop_dy()), t, 7, C_TXT, 1, HORIZONTAL_ALIGNMENT_CENTER, G.GAME_W)


# ------------------------------------------------------------------ 7 : combo
func _draw_combo() -> void:
	if G.combo < 2:
		return
	var dy: float = _coop_dy() + (20.0 if G.game.training else 0.0)      # au dojo, sous le bandeau
	var pop := 1.0 + 0.3 * clampf((G.combo_timer - (G.COMBO_WINDOW - 8)) / 8.0, 0.0, 1.0)
	var size := int(32 * pop)
	var right := G.GAME_W - 15.0
	var num := str(G.combo)
	var nw := Txt.size(f_title, num, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var hw := Txt.size(f_title, "HITS", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var x0 := right - hw - 3 - nw
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.17, Vector2(0, 75 + dy)))
	_str(f_title, Vector2(x0 - 4, 0), num, size, Color("ffd166"), 2)
	_str(f_title, Vector2(right - hw - 2, 0), "HITS", 11, C_TXT, 1)
	draw_set_transform(Vector2.ZERO)
	var msg := ""
	if G.combo >= 50:
		msg = "DÉVASTATEUR !"
	elif G.combo >= 25:
		msg = "SUPERBE !"
	elif G.combo >= 10:
		msg = "BIEN JOUÉ !"
	if msg != "":
		_str(f_title, Vector2(right - 150, 87 + dy), msg, 8, G.C_NEON, 1, HORIZONTAL_ALIGNMENT_RIGHT, 150)
	draw_rect(Rect2(right - 55, 91 + dy, 55, 2), Color(0, 0, 0, 0.6))
	var k := clampf(float(G.combo_timer) / G.COMBO_WINDOW, 0, 1)
	draw_rect(Rect2(right - 55, 91 + dy, 55 * k, 2), C_TXT)
	# COMBO MORTEL : les relances encore disponibles (en or) et celles qui doivent attendre (éteintes)
	var f: Enemy = G.game.focus if is_instance_valid(G.game.focus) else null
	if f != null and not f.is_boss and f.hp > 0 and (f.gz > 0.5 or f.state == G.ST.KNOCKDOWN) and (f.perfects > 0 or G.game.training):
		var y := 99.0 + dy
		_para(right - 72, y, 76, 65, Color(0.04, 0.03, 0.08, 0.82))
		_para(right + 2, y, 2, 65, Color("ffd166"))
		y += 10.0
		for n in Fighter.RELANCES:
			var used: bool = n in f.recent
			if not used:
				draw_rect(Rect2(right - 66, y - 5, 4, 4), Color("ffd166"))
			_str(f_num, Vector2(right - 58, y), Fighter.RELANCES[n], 7, Color(C_TXT, 0.35) if used else Color("ffd166"), 1)
			y += 10.0


# ------------------------------------------------------------------ barre de boss
func _draw_boss() -> void:
	var boss: Enemy = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_boss and e.state != G.ST.DEAD:
			boss = e
	if boss == null:
		return
	var x := roundf((G.GAME_W - 305.0) / 2.0)
	var y := G.GAME_H - 26.0
	_str(f_title, Vector2(0, y - 3), boss.display_name, 8, C_ENEMY, 1, HORIZONTAL_ALIGNMENT_CENTER, G.GAME_W)
	_para(x - 1, y - 1, 307, 9, C_INK)
	_para(x, y, 305, 7, Color("7a1f2b"))
	var bar: Color = G.C_BRAISE
	var left := 1
	if is_instance_valid(boss.regent) and boss.regent.gauges_max() == 3:
		# trois jauges, l'une derrière l'autre : la couleur du fond est celle de la suivante
		var cols := [Color("d8344a"), Color("f2a53a"), Color("5fd66a")]
		left = boss.regent.gauges()
		bar = cols[left - 1]
		if left > 1:
			_para(x, y, 305, 7, (cols[left - 2] as Color).darkened(0.35))
		for i in 3:
			_para(x + 311 + i * 13, y - 1, 11, 9, C_INK)
			_para(x + 312 + i * 13, y, 9, 7, cols[2 - i] if i >= 3 - left else Color("2a2430"))
	_para(x, y, 305.0 * maxf(0, boss.hp) / boss.hp_max, 7, bar)
	if boss.power_t > 0:
		# Don Aurelio gavé d'Éclat : sa vie est plaquée d'or, le filet turquoise dit combien de temps encore
		_para(x, y, 305.0 * maxf(0, boss.hp) / boss.hp_max, 7, Color("ffd35a"))
		_para(x, y + 9, 305.0 * boss.power_t / Enemy.POWER_LEN, 3, Color("3de0d0"))


# ------------------------------------------------------------------ fin de partie
func _draw_game_over() -> void:
	draw_rect(Rect2(0, 0, G.GAME_W, G.GAME_H), Color(0.07, 0.05, 0.13, 0.7))
	_str(f_title, Vector2(0, 170), "GAME OVER", 44, G.C_DANGER, 2, HORIZONTAL_ALIGNMENT_CENTER, G.GAME_W)
	_str(f_num, Vector2(0, 196), Txt.t("%s  ·  %s recommencer  ·  %s Paladium") % [_score_line(), G.btn("ok"), G.btn("back") if G.pad() >= 0 else Txt.t("Échap")], 8, C_TXT, 1, HORIZONTAL_ALIGNMENT_CENTER, G.GAME_W)


## Fin de partie : le score de chacun en coop, celui de l'équipe en solo
func _score_line() -> String:
	if G.game.players.size() <= 1:
		return Txt.t("Score %d") % G.score
	var parts := []
	for p in G.game.players:
		parts.append(Txt.t("J%d") % (p.pidx + 1) + " %d" % G.pscore[p.pidx])
	return Txt.t("Score ") + "  ·  ".join(parts)


func _draw_help() -> void:
	var lines := [
		"DÉPLACER : flèches / ZQSD   (double appui = courir)",
		"J attaque (x4 = combo)   K saut   J+K lanceur   K pendant le combo = lanceur",
		"En l'air : J (jusqu'à 3x)   L super (sol / air)   U provocation (+1 super)",
		"I ou Maj : roulade   ·   Entrée sur un objet au sol : le ramasser",
		"COMBO MORTEL : K lanceur, ↓+J piqué / faucheuse, course+J charge, J J J J coup final, L super : varie, au ras du sol",
		"F1 hitbox   F2 ralenti   R recommencer   Échap pause",
	]
	if G.pad() >= 0:
		# manette branchée : l'aide passe aux boutons de la manette
		var a := G.btn("atk")
		var j := G.btn("jump")
		lines = [
			Txt.t("DÉPLACER : %s / croix   ·   %s maintenu = courir") % [G.btn("move"), G.btn("run")],
			Txt.t("%s attaque (x4 = combo)   %s saut   %s+%s lanceur") % [a, j, a, j],
			Txt.t("En l'air : %s (jusqu'à 3x)   %s super (sol / air)   %s provocation (+1 super)") % [a, G.btn("super"), G.btn("taunt")],
			Txt.t("%s : roulade   ·   %s sur un objet au sol : le ramasser   ·   %s : pause") % [G.btn("dodge"), G.btn("pick"), G.btn("start")],
			Txt.t("COMBO MORTEL : %s lanceur, ↓+%s piqué / faucheuse, course+%s charge, %s ×4 coup final, %s super") % [j, a, a, a, G.btn("super")],
		]
	var y0 := G.GAME_H - 12 - lines.size() * 11
	draw_rect(Rect2(6, y0 - 10, 420, lines.size() * 11 + 12), Color(0, 0, 0, 0.6))
	for j in lines.size():
		Txt.draw(self, _sym_font(), Vector2(10, y0 + j * 11), lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)


var _symf: Font


## Police de l'aide : sait afficher ✕ ○ □ △
func _sym_font() -> Font:
	if _symf == null:
		_symf = Txt.body()
	return _symf


# ------------------------------------------------------------------ ÉCRAN DE VICTOIRE
func _build_tally() -> void:
	var p: Player = G.game.player
	var secs := G.time_frames / 60
	var life := int(round(100.0 * maxf(0, p.hp) / p.hp_max))
	tally = [
		["Score du niveau", G.score],
		[Txt.t("Ennemis vaincus %d") % G.game.kos, G.game.kos * 50],
		[Txt.t("Éclats récoltés %d") % G.shards, G.shards / G.ECLAT_VAL * 10],
		[Txt.t("Temps %s") % _clock(G.time_frames), maxi(0, 12000 - secs * 20)],
		[Txt.t("Meilleur combo %d") % G.best_combo, G.best_combo * 100],
		[Txt.t("Vie restante %d %%") % life, life * 50],
		["Aucune vie perdue" if G.lives_lost == 0 else Txt.t("Vies perdues %d") % G.lives_lost, 5000 if G.lives_lost == 0 else 0],
	]
	if G.game.players.size() > 1:
		# coop : une colonne de points par joueur ; temps et meilleur combo sont des primes d'équipe, comptées à chacun
		var pls: Array = G.game.players.duplicate()
		pls.sort_custom(func(x, y): return x.pidx < y.pidx)
		var col := func(f: Callable) -> Array: return pls.map(f)
		tally = [
			["Score", col.call(func(pl): return G.pscore[pl.pidx])],
			["Ennemis vaincus", col.call(func(pl): return G.pkos[pl.pidx] * 50)],
			["Éclats récoltés", col.call(func(pl): return G.pshards[pl.pidx] / G.ECLAT_VAL * 10)],
			[Txt.t("Temps %s") % _clock(G.time_frames), col.call(func(_pl): return maxi(0, 12000 - secs * 20))],
			[Txt.t("Meilleur combo %d") % G.best_combo, col.call(func(_pl): return G.best_combo * 100)],
			["Vie restante", col.call(func(pl): return int(round(100.0 * maxf(0, pl.hp) / pl.hp_max)) * 50)],
			["Aucune vie perdue", col.call(func(pl): return 5000 if pl.lives_lost == 0 else 0)],
		]
		tally_heads = pls.map(func(pl): return [pl.pidx, G.hero_data(pl.hero_id).name])
		var tots: Array = []
		for c in pls.size():
			var sm := 0
			for r in tally:
				sm += r[1][c]
			tots.append(sm)
		tally.append(["TOTAL", tots])
		var avg := 0
		for v in tots:
			avg += v
		_set_record(int(avg / tots.size()))
		return
	var total := 0
	for r in tally:
		total += r[1]
	tally.append(["TOTAL", total])
	_set_record(total)


var tally_heads: Array = []     # coop : [index du joueur, nom du héros] de chaque colonne


## Total retenu pour le rang et le record (en coop : la moyenne des colonnes)
var tally_total := 0


func _set_record(total: int) -> void:
	tally_total = total
	new_record = total > save_best
	if new_record and not G.demo and not ("--victory" in OS.get_cmdline_user_args()):
		var cf := ConfigFile.new()
		cf.load("user://ashes_city.cfg")
		cf.set_value("records", G.record_key(G.world_id), total)
		G.records[G.record_key(G.world_id)] = total
		cf.save("user://ashes_city.cfg")


func _rank(total: int) -> Array:
	if total >= 60000:
		return ["S", 3]
	if total >= 45000:
		return ["A", 2]
	if total >= 30000:
		return ["B", 1]
	return ["C", 0]


func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func _draw_victory() -> void:
	var g = G.game
	var t: int = g.victory_t
	if tally.is_empty():
		_build_tally()
	var ease := clampf(t / 20.0, 0, 1)
	draw_rect(Rect2(0, 0, G.GAME_W, G.GAME_H), Color(0.07, 0.05, 0.13, 0.78 * ease))
	# bande de couleur du héros qui glisse depuis la gauche
	var slide := (1.0 - ease) * -340
	var h := float(G.GAME_H)
	var o := h * SKEW
	draw_colored_polygon(PackedVector2Array([Vector2(-60 + o + slide, 0), Vector2(270 + o + slide, 0), Vector2(270 + slide, h), Vector2(-60 + slide, h)]), Color(Color("2ec4b6").darkened(0.35), 0.92))   # même bande turquoise pour tous les héros
	draw_colored_polygon(PackedVector2Array([Vector2(260 + o + slide, 0), Vector2(269 + o + slide, 0), Vector2(269 + slide, h), Vector2(260 + slide, h)]), G.C_STATIQUE)
	# mouvement de victoire : la vidéo Higgsfield (de dos, elle se retourne, fait tournoyer ses lames)
	var nf: int = vic.frames
	var fi := mini(int(t * vic.fps / 60.0), nf - 1)   # lue une fois, puis figée sur la pose finale
	var fw: float = vic.w
	var fh: float = vic.h
	var sc: float = vic.get("height", 318.0) / fh  # planche HD réduite (plus petite si la vidéo source est peu définie)
	var fx: float = vic.get("feet_x", 0.5)        # position du héros dans la largeur de la planche
	var dst := Rect2(128 + slide - fw * sc * fx, 356 - fh * sc * vic.get("feet_y", 1.0), fw * sc, fh * sc)
	var col: int = vic.cols
	draw_texture_rect_region(vic_tex, dst, Rect2((fi % col) * fw, (fi / col) * fh, fw, fh))
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.17, Vector2(20 + slide, 36)))
	_str(f_title, Vector2(6, 0), G.hero_data().name, 15, Color.WHITE, 2)
	draw_set_transform(Vector2.ZERO)
	if t < 12:
		return
	# titre
	var wt := "MONDE 1 · LES FERRAILLES"
	for wi in Frontend.WORLDS.size():
		if Frontend.WORLDS[wi].id == G.world_id:
			wt = Txt.t("MONDE %d · %s") % [wi + 1, Txt.t(Frontend.WORLDS[wi].n)]
	_str(f_num, Vector2(345, 28), wt, 7, G.C_STATIQUE, 0)
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.17, Vector2(330, 58)))
	_str(f_title, Vector2(8, 0), "ZONE NETTOYÉE !", 22, Color("ffd166"), 2)
	draw_set_transform(Vector2.ZERO)
	# décompte ligne par ligne, chiffres qui défilent
	var x0 := 335.0
	var coop := not tally_heads.is_empty()
	var crowd := tally_heads.size() > 2                 # à trois ou quatre joueurs : colonnes serrées, chiffres plus petits
	var x1 := 548.0 if crowd else 528.0
	var cw := 64.0 if not crowd else (46.0 if tally_heads.size() == 3 else 38.0)
	var cols_x := [x1]                                  # bord droit de chaque colonne de chiffres
	while cols_x.size() < tally_heads.size():
		cols_x.push_front(float(cols_x[0]) - cw)
	var fl := 7 if crowd else 9
	if coop:
		# en-têtes des colonnes : J1 · SHEIRA, J2 · WALKER, à la couleur de chaque joueur
		for c in tally_heads.size():
			var pc: Color = G.PLAYER_COLORS[int(tally_heads[c][0]) % G.PLAYER_COLORS.size()]
			_str(f_num, Vector2(cols_x[c] - cw + 2, 86), ("J%d · %s" % [int(tally_heads[c][0]) + 1, tally_heads[c][1]]) if not crowd else Txt.t("J%d") % (int(tally_heads[c][0]) + 1), 6, pc, 0, HORIZONTAL_ALIGNMENT_RIGHT, cw - 2)
	for i in tally.size() - 1:
		var t0 := 40 + i * TALLY_STEP
		if t < t0:
			break
		var k := clampf((t - t0) / 18.0, 0, 1)
		var y := 98.0 + i * 19
		var lab: String = tally[i][0]
		Txt.draw(self, Txt.body(), Vector2(x0, y), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fl, C_TXT)
		var lw := Txt.size(Txt.body(), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fl).x
		var dx := x0 + lw + 5
		while dx < cols_x[0] - cw + 12.0:
			draw_rect(Rect2(dx, y - 2, 1, 1), Color(C_TXT, 0.35))
			dx += 3
		var vals: Array = tally[i][1] if coop else [tally[i][1]]
		for c in vals.size():
			var v := int(vals[c] * k)
			_str(f_num, Vector2(cols_x[c] - 60, y), ("" if i == 0 else "+ ") + _fmt(v), 11 if not coop else (7 if crowd else 10), Color("ffd166"), 1, HORIZONTAL_ALIGNMENT_RIGHT, 60)
	var tt := 40 + (tally.size() - 1) * TALLY_STEP
	if t < tt:
		return
	var total: int = tally_total
	var yt := 98.0 + (tally.size() - 1) * 19 - 6
	draw_rect(Rect2(x0, yt, x1 - x0, 1.5), C_TXT)
	_str(f_title, Vector2(x0, yt + 22), "TOTAL", 15, C_TXT, 1)
	var kt := clampf((t - tt) / 25.0, 0, 1)
	if coop:
		for c in tally[-1][1].size():
			_str(f_num, Vector2(cols_x[c] - 64, yt + 22), _fmt(int(tally[-1][1][c] * kt)), 9 if crowd else 14, Color("ffd166"), 2, HORIZONTAL_ALIGNMENT_RIGHT, 64)
	else:
		_str(f_num, Vector2(x1 - 140, yt + 24), _fmt(int(total * kt)), 20, Color("ffd166"), 2, HORIZONTAL_ALIGNMENT_RIGHT, 140)
	if t < tt + 30:
		return
	# rang, qui tombe en tournant
	var rk := _rank(total)
	var kr := clampf((t - tt - 30) / 10.0, 0, 1)
	var c := Vector2(590, 122)
	_str(f_num, c + Vector2(-40, -48), "RANG", 6, G.C_STATIQUE, 0, HORIZONTAL_ALIGNMENT_CENTER, 80)
	var r := 37.0 * (2.0 - kr)
	draw_circle(c, r + 6, Color(1, 0.82, 0.4, 0.2 * kr))
	draw_circle(c, r, Color(0.04, 0.03, 0.08, 0.85))
	draw_arc(c, r, 0, TAU, 40, Color("ffd166"), 3.0)
	draw_set_transform(c, -0.14 * kr, Vector2.ONE * (2.0 - kr))
	var lw2 := Txt.size(f_title, rk[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
	_str(f_title, Vector2(-lw2 / 2, 19), rk[0], 52, Color("ffd166"), 2)
	draw_set_transform(Vector2.ZERO)
	for i in 3:
		_star(c + Vector2(-22 + i * 22, 56), 8, Color("ffd166") if i < rk[1] else Color(0.3, 0.25, 0.4))
	if t < tt + 50:
		return
	# badges
	var bx := x0
	if new_record:
		bx = _badge(bx, 268, "NOUVEAU RECORD !", G.C_NEON)
	if rk[0] == "S":
		bx = _badge(bx, 268, "RANG S", G.C_STATIQUE)
	_badge(bx, 268, Txt.t("+%d ÉCLATS · PRIME +%d") % [G.shards, G.STRATE_PRIME], G.C_ECLAT)
	# cartes gagnées : l'Égaré libéré, puis les nouvelles tenues, l'une après l'autre
	var won: Array = [] if g.freed_hero.is_empty() else [[g.freed_hero, ""]]
	for oid in g.outfits_new:
		won.append([Frontend.card(oid), oid])
	if not won.is_empty() and t > tt + 62:
		var wi := (t - tt - 62) / 170
		var wk := wi % won.size()
		_draw_freed(won[wk][0], (t - tt - 62) % 170 if won.size() > 1 else t - tt - 62, won[wk][1])
	Txt.draw(self, Txt.body(), Vector2(x0, 300), "Prochaine Strate :", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("cfc3e6"))
	_str(f_title, Vector2(x0 + 78, 300), _next_world_name(), 9, G.C_NEON, 0)
	if t > TALLY_END:
		_button(Vector2(x0, 330), G.btn("ok") if G.pad() >= 0 else "J", "Rejouer le niveau")
		_button(Vector2(x0 + 120, 330), G.btn("back") if G.pad() >= 0 else Txt.t("Échap"), "Générique de fin" if G.world_id == G.LAST_WORLD and G.mode == "story" else "Retour au Paladium")


## Défi de tenue : l'annonce au départ, puis un rappel discret en bas à droite ; et le bandeau « tenue gagnée »
func _draw_defis(g) -> void:
	if g.ultra_t > 0 or g.super_frame > 0 or g.game_over:
		return
	var W := float(G.GAME_W)
	var y := float(G.GAME_H) - 10.0
	for f in g.defis:
		var d: Dictionary = G.OUTFITS[f.hero]
		var nm: String = Frontend.card(f.hero).n
		if f.st == "gagne" or (f.st == "rate" and f.t > 240):
			continue
		var txt: String = Txt.t("DÉFI · ") + Txt.t(d.txt)
		var col := G.C_ECLAT
		if f.st == "rate":
			txt = Txt.t("DÉFI MANQUÉ · ") + Txt.t(d.txt)
			col = G.C_DANGER
		elif d.defi == "temps":
			txt += Txt.t(" · reste ") + _clock(G.DEFI_TIME - G.time_frames)
		elif d.defi == "combo":
			txt += Txt.t(" · record %d") % G.best_combo
		var w := Txt.size(f_num, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 14.0
		_para(W - w - 8.0, y - 9.0, w, 12, Color(0.04, 0.03, 0.08, 0.72))
		_para(W - w - 8.0, y - 9.0, 3, 12, col)
		_str(f_num, Vector2(W - w, y), txt, 6, C_TXT if f.st == "on" else col, 0)
		y -= 15.0
		if f.st == "on" and f.t < 260 and not Entree.on():
			var a := clampf(f.t / 15.0, 0, 1) * clampf((260 - f.t) / 20.0, 0, 1)
			_outfit_banner(Txt.t("DÉFI DE TENUE · ") + Txt.t(nm), d.txt, _t2_tex(f.hero), a, true)
	if g.outfit_t > 0 and not g.outfits_new.is_empty() and not Entree.on():
		var id: String = g.outfits_new[-1]
		var a2 := clampf((210 - g.outfit_t) / 8.0, 0, 1) * clampf(g.outfit_t / 20.0, 0, 1)
		_outfit_banner("NOUVELLE TENUE !", Txt.t("%s · à enfiler au Paladium") % Txt.t(Frontend.card(id).n), _t2_tex(id), a2, false)


## Portrait de la deuxième tenue, gardé en mémoire (sinon libéré avant l'affichage)
func _t2_tex(id: String) -> Texture2D:
	var k := "res://assets/ui/%s_t2_portrait.png" % id
	if not _freed_tex.has(k):
		_freed_tex[k] = load(k)
	return _freed_tex[k]


func _outfit_banner(title: String, sub: String, tx: Texture2D, a: float, hidden: bool) -> void:
	var w := maxf(Txt.size(f_title, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, Txt.size(f_num, sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x) + 62.0
	var r := Rect2((G.GAME_W - w) * 0.5, 66, w, 38)
	_para(r.position.x, r.position.y, r.size.x, r.size.y, Color(G.C_NUIT, 0.9 * a))
	_para(r.position.x, r.position.y, 4, r.size.y, Color(G.C_ECLAT, a))
	var pr := Rect2(r.position.x + 11, r.position.y + 5, 28, 28)
	# en jeu pour la gagner : la tenue reste dans l'ombre
	draw_texture_rect(tx, pr, false, Color(0.5, 0.45, 0.62, a) if hidden else Color(1, 1, 1, a))
	draw_rect(pr, Color(G.C_ECLAT, a), false, 1.0)
	_str(f_title, Vector2(pr.end.x + 9, r.position.y + 18), title, 12, Color(G.C_ECLAT, a), 0)
	_str(f_num, Vector2(pr.end.x + 9, r.position.y + 30), sub, 7, Color(C_TXT, a), 0)


## Carte « Égaré libéré » : le nouveau héros jouable gagné en terminant la Strate pour la première fois.
## Elle tombe sous le rang avec un éclair blanc, son portrait sort du gris comme au choix des héros.
var _freed_tex: Dictionary = {}

## Nom de la Strate qui suit celle qu'on vient de jouer
func _next_world_name() -> String:
	for i in Frontend.WORLDS.size() - 1:
		if Frontend.WORLDS[i].id == G.world_id:
			return Frontend.WORLDS[i + 1].n
	return Frontend.WORLDS[0].n


func _draw_freed(h: Dictionary, t: int, outfit := "") -> void:
	var fk: String = "res://assets/ui/%s_t2_portrait.png" % outfit if outfit != "" else str(h.portrait)
	if not _freed_tex.has(fk):
		_freed_tex[fk] = load(fk)
	var k := clampf(t / 14.0, 0, 1)
	var pop := 1.0 + 0.25 * (1.0 - k) * (1.0 - k)
	var c := Vector2(590, 246)
	var w := 92.0 * pop
	var hh := 112.0 * pop
	var r := Rect2(c.x - w / 2, c.y - hh / 2 + (1.0 - k) * -30, w, hh)
	# rayons ambre derrière la carte
	var rot := t * 0.012
	for i in 10:
		var a := rot + i * TAU / 10
		var p1 := r.get_center() + Vector2(cos(a - 0.09), sin(a - 0.09)) * 78
		var p2 := r.get_center() + Vector2(cos(a + 0.09), sin(a + 0.09)) * 78
		draw_colored_polygon(PackedVector2Array([r.get_center(), p1, p2]), Color(G.C_ECLAT, 0.12 * k))
	_para(r.position.x, r.position.y, r.size.x, r.size.y, Color(G.C_NUIT, 0.94))
	var pr := Rect2(r.position.x + 12, r.position.y + 14, r.size.x - 24, r.size.x - 24)
	var gray := clampf((t - 16) / 24.0, 0, 1)        # le portrait passe du grisé verrouillé aux couleurs
	draw_texture_rect(_freed_tex[fk], pr, false, Color(0.32, 0.3, 0.38).lerp(Color.WHITE, gray))
	draw_rect(pr, G.C_ECLAT, false, 1.5)
	_str(f_num, Vector2(r.position.x, r.position.y + 10), "ÉGARÉ LIBÉRÉ !" if outfit == "" else "NOUVELLE TENUE !", 6, G.C_ECLAT, 0, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_str(f_title, Vector2(r.position.x, r.end.y - 9), h.n, 9, C_TXT, 1, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# éclair à l'arrivée
	if t < 8 and G.opt.flash:
		draw_rect(Rect2(0, 0, G.GAME_W, G.GAME_H), Color(1, 1, 1, 0.35 * (1.0 - t / 8.0)))


func _badge(x: float, y: float, txt: String, c: Color) -> float:
	var w := Txt.size(f_title, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 14
	_para(x, y - 11, w, 14, c)
	Txt.draw(self, f_title, Vector2(x + 8, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, G.C_NUIT)
	return x + w + 6


func _button(p: Vector2, key: String, label: String) -> void:
	var kw := maxf(14, Txt.size(Txt.body(), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 8)
	draw_rect(Rect2(p.x, p.y - 10, kw, 14), C_TXT)
	if not G.draw_glyph(self, Vector2(p.x + kw / 2, p.y - 3), key, 4.0, G.C_NUIT):
		Txt.draw(self, Txt.body(), Vector2(p.x, p.y), key, HORIZONTAL_ALIGNMENT_CENTER, kw, 7, G.C_NUIT)
	Txt.draw(self, Txt.body(), Vector2(p.x + kw + 5, p.y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, C_TXT)


func _star(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)
	pts.append(pts[0])
	draw_polyline(pts, C_INK, 1.0)


## « GO ▶▶ » dans le style du logo REWIND : italique, lueur violette, aberration cyan / rose, ambre, double flèche
func _draw_go(p: Vector2, up := false) -> void:
	var big := 44
	var word := "GO"
	var glitch := (Engine.get_frames_drawn() / 4) % 9 == 0
	var sk := Transform2D(0.0, Vector2.ONE, 0.21, Vector2.ZERO)
	for i in 10:
		var ang := TAU * i / 10.0
		_go_word(p + Vector2(cos(ang), sin(ang)) * 4.0, word, big, Color(0.55, 0.2, 0.95, 0.09), sk)
	var ab := 2.0 + (3.0 if glitch else 0.0)
	_go_word(p + Vector2(-ab, 0), word, big, Color(0.2, 0.95, 0.95, 0.6), sk)
	_go_word(p + Vector2(ab, 0), word, big, Color(1.0, 0.2, 0.75, 0.6), sk)
	_go_word(p, word, big, Color(0.965, 0.718, 0.29), sk)
	var w := Txt.size(f_title, word, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	# double flèche « avance rapide » après le mot
	var x0 := p.x + w + 10.0
	if up:
		# double flèche vers le haut : entrer dans le garage
		for k in 2:
			var y := p.y - 4.0 - k * 14.0
			draw_colored_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x0 + 13, y - 13), Vector2(x0 + 26, y)]), Color(0.965, 0.718, 0.29))
		return
	for k in 2:
		var x := x0 + k * 13.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, p.y - 30), Vector2(x + 13, p.y - 17), Vector2(x, p.y - 4)]), Color(0.965, 0.718, 0.29))


func _go_word(p: Vector2, s: String, size: int, c: Color, sk: Transform2D) -> void:
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, 0.21, p))
	Txt.draw(self, f_title, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## ULTRA : pas de vidéo, la séquence se joue dans l'arène ; les bandes noires donnent l'effet de cinéma
const ULTRA_NAMES := {"nyssa": "TEMPÊTE DES MILLE DUNES", "gravel": "FRAPPE D'ARTILLERIE", "wu": "LE COUP DU VIDE", "flic": "PROTOCOLE OMÉGA", "meca": "LE GRAND FOURBI", "barbare": "LE DRAKKAR", "marius": "LE REMBOBINAGE", "muet": "LA FAÇADE"}
## Super de Bu : tout l'écran devient un cadre de cinéma (bandes noires, filet doré, nom du coup)
func _draw_super_frame(g) -> void:
	var k := minf(clampf(g.super_frame_in / 8.0, 0, 1), clampf(g.super_frame / 10.0, 0, 1))
	var W := float(G.GAME_W)
	var Hh := float(G.GAME_H)
	var bh := 30.0 * k
	draw_rect(Rect2(0, 0, W, bh), Color(0, 0, 0, 0.95))
	draw_rect(Rect2(0, Hh - bh, W, bh), Color(0, 0, 0, 0.95))
	var gold := Color(G.C_ECLAT, 0.9 * k)
	draw_line(Vector2(0, bh), Vector2(W, bh), gold, 1.0)
	draw_line(Vector2(0, Hh - bh), Vector2(W, Hh - bh), gold, 1.0)
	# filet sur les côtés : le cadre fait tout le tour de l'écran
	draw_rect(Rect2(3, bh + 3, W - 6, Hh - bh * 2 - 6), Color(G.C_ECLAT, 0.35 * k), false, 1.0)
	_str(f_title, Vector2(0, Hh - bh * 0.5 + 4), "CENT POINGS DU DRAGON", 10, Color(G.C_ECLAT, k), 1, HORIZONTAL_ALIGNMENT_CENTER, W)


func _draw_ultra(g) -> void:
	var el: int = g.ultra_len - g.ultra_t
	var k_in := clampf(el / 12.0, 0, 1)
	var k_out := clampf(g.ultra_t / float(g.ULTRA_OUT), 0, 1)
	var k := minf(k_in, k_out)
	var W := float(G.GAME_W)
	var Hh := float(G.GAME_H)
	# bandes noires légères (24 px), qui glissent depuis les bords
	var bh := lerpf(24.0 * k, Hh * 0.5 + 1.0, ease(g.ultra_cut, 0.7))      # se ferment au changement de plan
	draw_rect(Rect2(0, 0, W, bh), Color(0, 0, 0, 0.94))
	draw_rect(Rect2(0, Hh - bh, W, bh), Color(0, 0, 0, 0.94))
	# titre en grand pendant que le héros se concentre, puis rappel discret dans la bande du bas
	var hero_id: String = g.ultra_by.hero_id if g.ultra_by != null else ""
	var nm: String = ULTRA_NAMES.get(hero_id, "ULTRA")
	var tin: int = g.ULTRA_IN + 10
	if el < tin:
		var a := clampf(el / 6.0, 0, 1) * clampf((tin - el) / 8.0, 0, 1)
		var sc := 1.0 + 0.4 * (1.0 - clampf(el / 8.0, 0, 1))
		_str(f_title, Vector2(0, 62), "ULTRA", int(40 * sc), Color(1.0, 0.35, 0.75, a), 2, HORIZONTAL_ALIGNMENT_CENTER, W)
		_str(f_title, Vector2(0, 82), nm, 13, Color(G.C_ECLAT, a), 1, HORIZONTAL_ALIGNMENT_CENTER, W)
	_str(f_title, Vector2(0, Hh - 8), nm, 9, Color(G.C_ECLAT, 0.85 * k * clampf((el - tin + 8) / 8.0, 0, 1)), 1, HORIZONTAL_ALIGNMENT_CENTER, W)
