class_name PauseMenu
extends Node2D
## MENU PAUSE (Échap ou Start) : le jeu est figé derrière.
## Gauche : titre, contexte du niveau, choix, joueurs. Droite : liste des coups de Nyssa (ou les options).
## Les touches affichées suivent le périphérique : clavier, ou manette dès qu'une manette est branchée.

const C_BG := Color(0.065, 0.05, 0.115, 0.95)
const C_TEAL := Color("4fd1c0")
const C_TXT := Color("f4ecdf")
const C_LAV := Color("cbc2f7")
const C_LAV_DIM := Color("8f84c9")
const C_INK := Color("0b0816")
const C_KEY := Color("f4ecdf")
const C_AMBER := Color("f6b74a")

const ITEMS := ["REPRENDRE", "LISTE DES COUPS", "OPTIONS", "RECOMMENCER", "RETOUR AU PALADIUM", "QUITTER LE JEU"]

var open := false
var sel := 0
var view := "menu"         # menu / moves / remap / options / confirm
var tab := 0               # liste des coups : 0 = clavier, 1 = manette
var rsel := 0              # ligne choisie dans la personnalisation
var capture := false       # en attente de la nouvelle touche
var opt_sel := 0
var confirm_of := ""       # "restart" ou "quit"
var toast := ""
var toast_t := 0.0
var t := 0.0               # temps depuis l'ouverture (petite animation d'entrée)
var stick_lock := false
var f_title: SystemFont
var f_txt: SystemFont
var portrait: Texture2D


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_title = SystemFont.new()
	f_title.font_names = PackedStringArray(["Anton", "Impact", "Haettenschweiler", "Arial Black"])
	f_txt = SystemFont.new()
	f_txt.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	f_txt.font_weight = 600
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait = G.load_texture(G.hero_data().portrait)


func _pad() -> bool:
	return G.pad() >= 0


# ------------------------------------------------------------------ ouverture / fermeture
func can_open() -> bool:
	var g = G.game
	return g != null and Fin.now == null and not g.victory() and not g.game_over and not G.demo and not g.posing and not g.tour


func open_menu() -> void:
	open = true
	sel = 0
	view = "menu"
	t = 0.0
	get_tree().paused = true
	G.game.hud.queue_redraw()   # le HUD (figé) se redessine sans l'aide ni la ligne d'infos
	queue_redraw()


func close_menu() -> void:
	open = false
	get_tree().paused = false
	# la touche qui a validé « Reprendre » ne doit pas déclencher un coup en reprenant
	for p in G.game.players:
		p.prev_held = p._held()
	queue_redraw()


var esc_prev := false
var by := 0              # joueur qui a mis en pause


func _slot_of(dev: int) -> int:
	for i in G.slots.size():
		if G.slots[i].dev == dev:
			return i
	return 0


func _process(d: float) -> void:
	_bench(d)
	# Échap lu directement au clavier : marche même si un autre nœud a déjà consommé l'évènement
	var esc := Input.is_key_pressed(KEY_ESCAPE)
	if esc and not esc_prev:
		_esc()
	esc_prev = esc
	if open:
		t += d
		toast_t = maxf(0.0, toast_t - d)
		queue_redraw()


# ------------------------------------------------------------------ entrées
func _input(ev: InputEvent) -> void:
	if open and ev is InputEventMouse:
		_mouse_input(ev)
		get_viewport().set_input_as_handled()
		return
	if open and capture:
		_capture_input(ev)
		get_viewport().set_input_as_handled()
		return
	var a := _action(ev)
	if a == "":
		return
	if not open:
		if a == "start" and can_open() and not G.dev_free(G.dev_of(ev)):
			by = maxi(0, _slot_of(G.dev_of(ev)))
			open_menu()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	match view:
		"menu": _menu_input(a)
		"options": _options_input(a)
		"confirm": _confirm_input(a)
		"moves": _moves_input(a)
		"remap": _remap_input(a)


## Traduit un évènement clavier / manette en action de menu
func _action(ev: InputEvent) -> String:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_UP, KEY_Z, KEY_W: return "up"
			KEY_DOWN, KEY_S: return "down"
			KEY_LEFT, KEY_Q, KEY_A: return "left"
			KEY_RIGHT, KEY_D: return "right"
			KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_SPACE: return "ok"
			KEY_BACKSPACE, KEY_I: return "back"
	elif ev is InputEventKey and ev.pressed and ev.echo and open:
		match ev.keycode:
			KEY_UP: return "up"
			KEY_DOWN: return "down"
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_START, JOY_BUTTON_TOUCHPAD: return "start"
			JOY_BUTTON_DPAD_UP: return "up"
			JOY_BUTTON_DPAD_DOWN: return "down"
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER: return "left"
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER: return "right"
			JOY_BUTTON_A: return "ok"
			JOY_BUTTON_B: return "back"
	elif ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_LEFT_Y:
		if absf(ev.axis_value) < 0.3:
			stick_lock = false
		elif absf(ev.axis_value) > 0.6 and not stick_lock:
			stick_lock = true
			return "down" if ev.axis_value > 0 else "up"
	elif ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_LEFT_X and open:
		if absf(ev.axis_value) > 0.6 and not stick_lock:
			stick_lock = true
			return "right" if ev.axis_value > 0 else "left"
	return ""


func _esc() -> void:
	if not open:
		if can_open():
			by = maxi(0, _slot_of(G.DEV_KEYS))
			open_menu()
		return
	if capture:
		capture = false
		return
	match view:
		"menu": close_menu()
		"remap": view = "moves"
		_: view = "menu"


func _menu_input(a: String) -> void:
	match a:
		"up": sel = (sel + ITEMS.size() - 1) % ITEMS.size()
		"down": sel = (sel + 1) % ITEMS.size()
		"start", "back": close_menu()
		"ok":
			match sel:
				0: close_menu()
				1:
					view = "moves"
					tab = 1 if _pad() else 0
				2:
					view = "options"
					opt_sel = 0
				3:
					view = "confirm"
					confirm_of = "restart"
				4:
					view = "confirm"
					confirm_of = "paladium"
				5:
					view = "confirm"
					confirm_of = "quit"


func _moves_input(a: String) -> void:
	match a:
		"left", "right": tab = 1 - tab
		"ok":
			view = "remap"
			rsel = 0
		"back", "start": view = "menu"


## Lignes de la personnalisation : actions modifiables + « Réinitialiser »
func _remap_rows() -> Array:
	return (G.BIND_PAD if tab == 1 else G.BIND_KEYS) + ["reset"]


func _remap_input(a: String) -> void:
	var n := _remap_rows().size()
	match a:
		"up": rsel = (rsel + n - 1) % n
		"down": rsel = (rsel + 1) % n
		"left", "right":
			tab = 1 - tab
			rsel = mini(rsel, _remap_rows().size() - 1)
		"back", "start": view = "moves"
		"ok":
			if _remap_rows()[rsel] == "reset":
				G.reset_binds(tab == 1)
				_toast("Touches %s par défaut rétablies" % ("de la manette" if tab == 1 else "du clavier"))
			else:
				capture = true
				t_cap = 0.0


var t_cap := 0.0
# SOURIS : zones cliquables enregistrées au dessin ({r, click, hover})
var hits: Array = []


func _hit(r: Rect2, click: Callable, hover := Callable()) -> void:
	hits.append({"r": r, "click": click, "hover": hover})


func _send(a: String) -> void:
	match view:
		"menu": _menu_input(a)
		"options": _options_input(a)
		"confirm": _confirm_input(a)
		"moves": _moves_input(a)
		"remap": _remap_input(a)


func _mouse_input(ev: InputEventMouse) -> void:
	var p := (make_input_local(ev) as InputEventMouse).position
	if ev is InputEventMouseButton:
		if not ev.pressed:
			return
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			if capture:
				capture = false
			else:
				_send("back")
			return
		if capture:
			return
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_send("up")
			return
		if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_send("down")
			return
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
	for i in range(hits.size() - 1, -1, -1):
		if hits[i].r.has_point(p):
			if ev is InputEventMouseButton:
				hits[i].click.call()
			elif hits[i].hover.is_valid() and not capture:
				hits[i].hover.call()
			return


## Attente de la nouvelle touche : clavier dans l'onglet CLAVIER, bouton de manette dans l'onglet MANETTE.
## Échap (ou OPTIONS / START) annule.
func _capture_input(ev: InputEvent) -> void:
	var act: String = _remap_rows()[rsel]
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ESCAPE:
			return        # géré par _esc (lu au clavier dans _process)
		if tab == 0:
			G.set_key(act, ev.keycode)
			capture = false
			_toast("%s : %s" % [G.BIND_NAMES[act], G.key_name(ev.keycode)])
	elif ev is InputEventJoypadButton and ev.pressed:
		if ev.button_index in [JOY_BUTTON_START, JOY_BUTTON_GUIDE]:
			capture = false
		elif tab == 1:
			G.set_pad(act, ev.button_index)
			capture = false
			_toast("%s : %s" % [G.BIND_NAMES[act], G.pad_name(ev.button_index, _ps())])


## La liste des coups montre toujours une manette PS5 (✕ ○ □ △, L1 R1, R2), quelle que soit la manette branchée
func _ps() -> bool:
	return true


## Périphérique affiché : celui de l'onglet en cours dans la liste des coups, sinon celui qui est branché
func _kind() -> String:
	if view in ["moves", "remap"]:
		return ("ps" if _ps() else "xbox") if tab == 1 else "keys"
	return "keys" if not _pad() else ("ps" if G.pad_ps() else "xbox")


func _confirm_input(a: String) -> void:
	match a:
		"ok":
			if confirm_of == "paladium":
				open = false
				G.game.to_paladium()
			elif confirm_of == "restart":
				open = false
				get_tree().paused = false
				get_tree().reload_current_scene()
			else:
				get_tree().quit()
		"back", "start":
			view = "menu"


func _options() -> Array:
	var g = G.game
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	return [
		["Plein écran", fs],
		["Aide des touches à l'écran", g.show_help],
		["Ralenti ×0,25 (entraînement)", Engine.time_scale < 1.0],
		["Afficher les zones de coups", G.debug],
	] + G.opt_extra_rows()


func _options_input(a: String) -> void:
	var n := _options().size()
	match a:
		"up": opt_sel = (opt_sel + n - 1) % n
		"down": opt_sel = (opt_sel + 1) % n
		"back", "start": view = "menu"
		"left": G.opt_step(_options()[opt_sel], -1)
		"right": G.opt_step(_options()[opt_sel], 1)
		"ok":
			if G.opt_activate(_options()[opt_sel]):
				return
			match opt_sel:
				0:
					var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
				1:
					G.game.show_help = not G.game.show_help
					G.show_help = G.game.show_help
				2:
					Engine.time_scale = 1.0 if Engine.time_scale < 1.0 else 0.25
					G.slow = Engine.time_scale < 1.0
				3: G.debug = not G.debug


func _toast(s: String) -> void:
	toast = s
	toast_t = 2.2


# ------------------------------------------------------------------ outils de dessin
func _str(f: Font, p: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(f, p, s, align, w, size, c)


## Texte penché (titres façon affiche)
func _slant(p: Vector2, s: String, size: int, c: Color, shadow := true) -> void:
	draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, 0.21, p))
	if shadow:
		draw_string(f_title, Vector2(1.5, 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, C_INK)
	draw_string(f_title, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
	draw_set_transform(Vector2.ZERO)


## Texte espacé (petits sur-titres)
func _spaced(p: Vector2, s: String, size: int, c: Color, gap := 1.2) -> void:
	var x := p.x
	for ch in s:
		draw_string(f_txt, Vector2(x, p.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
		x += f_txt.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + gap


func _round_rect(r: Rect2, c: Color, rad := 2.5) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## Touche : petite capsule crème (ambre pour les supers). Renvoie la largeur occupée.
func _key_w(s: String) -> float:
	return maxf(13.0, f_txt.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 7.0)


func _key(x: float, y: float, s: String, c: Color) -> void:
	var w := _key_w(s)
	_round_rect(Rect2(x, y - 9.5, w, 12.5), Color(0, 0, 0, 0.45), 3)
	_round_rect(Rect2(x, y - 10.5, w, 12.5), c, 3)
	if not G.draw_glyph(self, Vector2(x + w / 2, y - 4.3), s, 3.6, C_INK):
		_str(f_txt, Vector2(x, y - 1.5), s, 7, C_INK, HORIZONTAL_ALIGNMENT_CENTER, w)


## Combinaison de touches alignée à droite. Éléments : "k:X" = touche, sinon texte de liaison.
func _combo(right: float, y: float, parts: Array, c: Color) -> void:
	var widths := []
	var total := 0.0
	for p in parts:
		var s: String = p
		var w := _key_w(s.substr(2)) if s.begins_with("k:") else f_txt.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
		widths.append(w)
		total += w + 3.0
	var x := right - total + 3.0
	for i in parts.size():
		var s: String = parts[i]
		if s.begins_with("k:"):
			_key(x, y, s.substr(2), c)
		else:
			_str(f_txt, Vector2(x, y - 2), s, 6, C_LAV)
		x += widths[i] + 3.0


# ------------------------------------------------------------------ touches selon le périphérique
func _k(action: String) -> String:
	if action in ["down", "up", "left", "right"] and _kind() != "keys":
		return "k:" + {"down": "↓", "up": "↑", "left": "←", "right": "→"}[action]
	return "k:" + G.btn_for(action, _kind())


## Glissade : en course. Clavier = double appui sur ← ou → ; manette = gâchette de course + direction.
func _run_keys() -> Array:
	if _kind() == "keys":
		return [_k("left"), _k("left"), "ou", _k("right"), _k("right"), "puis", _k("atk")]
	return [_k("run"), "+", _k("left"), "/", _k("right"), "puis", _k("atk")]


func _moves() -> Array:
	# [nom, touches, super ?] - les noms dépendent du héros, les touches sont les mêmes pour tous
	var n: Array = G.hero_data().moves
	var keys := [[_k("atk"), _k("atk"), _k("atk"), _k("atk")], [_k("atk"), "+", _k("jump")], [_k("jump"), "puis", _k("atk")],
		[_k("atk"), "puis", _k("jump")], ["en l'air", _k("down"), "+", _k("atk")], ["au sol", _k("down"), "+", _k("atk")], _run_keys(),
		[_k("dodge")], [_k("pick")], [_k("taunt")], [_k("super")], [_k("jump"), "puis", _k("super")],
		# saisie (à la Streets of Rage) : « devant » = vers l'ennemi tenu
		[_k("left"), "/", _k("right"), "maintenu contre lui"] if _kind() == "keys" else [_k("grab"), "près de lui"], ["en saisie", _k("atk"), _k("atk"), _k("atk")],
		[_k("right"), "+", _k("atk"), "·", _k("left"), "+", _k("atk")], [_k("up"), "/", _k("down"), "ou s'éloigner"]]
	var out := []
	for i in mini(keys.size(), n.size()):
		out.append([n[i], keys[i], i == 10 or i == 11])
	return out


# ------------------------------------------------------------------ dessin
func _draw() -> void:
	hits.clear()
	if not open:
		return
	var k_in := 1.0 - pow(1.0 - clampf(t / 0.18, 0.0, 1.0), 3.0)
	var W := float(G.GAME_W)
	var H := float(G.GAME_H)
	# voile sur le jeu figé
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.03, 0.1, 0.62 * k_in))
	var dx := -40.0 * (1.0 - k_in)
	draw_set_transform(Vector2(dx, 0))
	_draw_left()
	draw_set_transform(Vector2.ZERO)
	var rx := 30.0 * (1.0 - k_in)
	draw_set_transform(Vector2(rx, 0))
	if view == "options":
		_draw_options()
	elif view == "remap":
		_draw_remap()
	else:
		_draw_moves()
	draw_set_transform(Vector2.ZERO)
	_draw_hints()
	if view == "confirm":
		_draw_confirm()
	if toast_t > 0.0:
		var a := clampf(toast_t / 0.3, 0.0, 1.0)
		var tw := f_txt.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 20
		_round_rect(Rect2(W / 2 - tw / 2 + 60, 8, tw, 16), Color(C_TEAL, 0.95 * a), 3)
		_str(f_txt, Vector2(W / 2 - tw / 2 + 60, 19), toast, 7, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, tw)


func _draw_left() -> void:
	var H := float(G.GAME_H)
	# panneau sombre à bord biseauté + double filet turquoise
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(236, 0), Vector2(176, H), Vector2(0, H)]), C_BG)
	draw_line(Vector2(240, 0), Vector2(180, H), C_TEAL, 3.0)
	draw_line(Vector2(246, 0), Vector2(186, H), Color(C_TEAL, 0.35), 1.0)
	# titre + contexte
	_slant(Vector2(26, 64), "PAUSE", 50, G.C_LUEUR)
	var g = G.game
	var ctx := "LES FERRAILLES · VAGUE %d/%d · %s" % [mini(g.wave_i + 1, g.waves.size()), g.waves.size(), _clock(G.time_frames)]
	_spaced(Vector2(28, 80), ctx, 5, C_TXT, 0.9)
	# choix
	var y := 112.0
	for i in ITEMS.size():
		var s: String = ITEMS[i]
		var soon := false   # le Paladium existe désormais
		var ii := i
		_hit(Rect2(10, y - 17, 190, 22), func() -> void:
			view = "menu"
			capture = false
			sel = ii
			_menu_input("ok"),
			func() -> void:
				if view == "menu":
					sel = ii)
		if i == sel and view != "confirm":
			var pulse := 0.85 + 0.15 * sin(t * 6.0)
			var bx := 14.0
			draw_colored_polygon(PackedVector2Array([Vector2(bx + 5, y - 16), Vector2(bx + 142, y - 16), Vector2(bx + 136, y + 4), Vector2(bx, y + 4)]), Color(C_TEAL, pulse))
			G.draw_tri(self, Vector2(27, y - 6), 1, 3.0, C_INK)
			_slant(Vector2(36, y - 1), s, 11, C_INK, false)
		else:
			_slant(Vector2(30, y - 1), s, 11, C_LAV_DIM if soon else C_LAV)
		if soon:
			var tx := 30.0 + f_title.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + (10.0 if i == sel else 4.0)
			_round_rect(Rect2(tx, y - 11, 36, 9), Color(G.C_ECLAT, 0.9), 2)
			_str(f_txt, Vector2(tx, y - 4.5), "BIENTÔT", 5, C_INK, HORIZONTAL_ALIGNMENT_CENTER, 36)
		y += 22.0
	# joueurs
	_spaced(Vector2(28, 262), "JOUEURS", 5, C_TEAL, 1.3)
	for k in G.MAX_PLAYERS:
		var rr := Rect2(28 + k * 36, 268, 28, 28)
		if k < G.slots.size():
			var col: Color = G.PLAYER_COLORS[k] if G.slots.size() > 1 else C_TEAL
			draw_rect(rr.grow(1.5), col)
			draw_texture_rect(portrait, rr, false)
			var sl: Dictionary = G.slots[k]
			var who: String = "Clavier" if sl.dev == G.DEV_KEYS else ("Ordi" if sl.bot else ("Manette" if sl.dev >= 0 else G.hero_data(sl.hero).name.capitalize()))
			_str(f_txt, Vector2(rr.position.x - 4, rr.end.y + 8), who, 5, col, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x + 8)
		else:
			draw_rect(rr, Color(0.16, 0.13, 0.27, 0.8))
			_dashed(rr, Color(C_LAV_DIM, 0.8))
			_str(f_txt, Vector2(rr.position.x, rr.position.y + 17), "J%d" % (k + 1), 7, C_LAV_DIM, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
	_str(f_txt, Vector2(28, 318), "Mis en pause par J%d" % (by + 1), 5, C_LAV_DIM)


func _dashed(r: Rect2, c: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 4.0)
		for j in n:
			if j % 2 == 0:
				draw_line(a.lerp(b, float(j) / n), a.lerp(b, float(j + 1) / n), c, 1.0)


func _draw_confirm() -> void:
	# fenêtre modale au centre de l'écran
	draw_rect(Rect2(0, 0, G.GAME_W, G.GAME_H), Color(0.03, 0.02, 0.06, 0.55))
	var q: String = {"restart": "RECOMMENCER ?", "paladium": "RETOUR AU PALADIUM ?"}.get(confirm_of, "QUITTER LE JEU ?")
	var r := Rect2(G.GAME_W / 2.0 - 120, G.GAME_H / 2.0 - 40, 240, 80)
	draw_rect(r, Color(0.05, 0.04, 0.09, 0.98))
	draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), G.C_DANGER)
	draw_rect(r, Color(G.C_DANGER, 0.6), false, 1.0)
	_slant(r.position + Vector2(18, 27), q, 17, C_TXT)
	_str(f_txt, r.position + Vector2(18, 43), "La partie en cours sera perdue." if confirm_of == "quit" else "La progression de ce niveau sera perdue.", 7, C_LAV)
	_hit(Rect2(0, 0, G.GAME_W, G.GAME_H), func() -> void: pass)      # la fenêtre bloque les clics derrière
	_combo_left(r.position + Vector2(18, 64), _ok_key(), "Oui")
	_combo_left(r.position + Vector2(90, 64), _back_key(), "Non")
	_hit(Rect2(r.position.x + 12, r.position.y + 50, 64, 20), func() -> void: _confirm_input("ok"))
	_hit(Rect2(r.position.x + 84, r.position.y + 50, 64, 20), func() -> void: _confirm_input("back"))


func _combo_left(p: Vector2, k: String, label: String) -> void:
	_key(p.x, p.y, k, C_KEY)
	_str(f_txt, Vector2(p.x + _key_w(k) + 4, p.y - 2), label, 7, C_TXT)


func _panel() -> Rect2:
	return Rect2(302, 22, 312, 304)


func _draw_panel_head(r: Rect2, over: String, title: String) -> void:
	draw_rect(r, Color(0.05, 0.04, 0.09, 0.93))
	draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), C_TEAL)
	var pr := Rect2(r.position.x + 16, r.position.y + 14, 30, 30)
	draw_rect(pr.grow(1.5), C_TEAL)
	draw_texture_rect(portrait, pr, false)
	_spaced(Vector2(pr.end.x + 9, pr.position.y + 9), over, 5, C_TEAL, 1.3)
	_slant(Vector2(pr.end.x + 9, pr.end.y - 1), title, 19, C_TXT, false)


func _draw_moves() -> void:
	var r := _panel()
	_draw_panel_head(r, "LISTE DES COUPS", G.hero_data().name)
	var x0 := r.position.x + 16
	var x1 := r.end.x - 14
	var y := r.position.y + 66.0
	if view == "moves":
		_draw_tabs(r)
	var mv := _moves()
	var step := minf(16.5, (r.end.y - 22.0 - y) / mv.size())
	for m in mv:
		var sup: bool = m[2]
		_str(f_txt, Vector2(x0, y), m[0], 7, C_AMBER if sup else C_TXT)
		_combo(x1, y + 1, m[1], C_AMBER if sup else C_KEY)
		draw_line(Vector2(x0, y + 4), Vector2(x1, y + 4), Color(1, 1, 1, 0.07), 1.0)
		y += step
	if view == "moves":
		var pulse := 0.75 + 0.25 * sin(t * 5.0)
		_combo_left(Vector2(x0, y + 8), _ok_key(), "Personnaliser les touches %s" % ("de la manette" if tab == 1 else "du clavier"))
		_hit(Rect2(x0 - 4, y - 4, 190, 16), func() -> void: _moves_input("ok"))
		_str(f_txt, Vector2(x1 - 120, y + 6), "Gauche / droite : changer d'onglet", 6, Color(C_TEAL, pulse), HORIZONTAL_ALIGNMENT_RIGHT, 120)
		return
	var note := "Les touches s'adaptent à la manette branchée." if _pad() else "Avec une manette branchée, les touches de la manette s'affichent."
	_str(f_txt, Vector2(x0, y + 4), note + " Les supers coûtent une barre d'Éclats.", 5, C_LAV_DIM)


## Onglets CLAVIER / MANETTE, en haut à droite du panneau
func _draw_tabs(r: Rect2) -> void:
	var names := ["CLAVIER", "MANETTE"]
	var x := r.end.x - 14.0
	for i in [1, 0]:
		var w := f_txt.get_string_size(names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 16
		x -= w
		var tr := Rect2(x, r.position.y + 18, w, 15)
		var ti: int = i
		_hit(tr.grow(2), func() -> void:
			capture = false
			tab = ti
			rsel = mini(rsel, _remap_rows().size() - 1))
		if i == tab:
			_round_rect(tr, C_TEAL, 3)
			_str(f_txt, Vector2(tr.position.x, tr.end.y - 4), names[i], 7, C_INK, HORIZONTAL_ALIGNMENT_CENTER, w)
		else:
			draw_rect(tr, Color(C_TEAL, 0.5), false, 1.0)
			_str(f_txt, Vector2(tr.position.x, tr.end.y - 4), names[i], 7, C_LAV, HORIZONTAL_ALIGNMENT_CENTER, w)
		x -= 4.0


## Personnalisation des touches (onglet clavier ou manette)
func _draw_remap() -> void:
	var r := _panel()
	_draw_panel_head(r, "PERSONNALISER", "TOUCHES")
	_draw_tabs(r)
	var x0 := r.position.x + 16
	var x1 := r.end.x - 14
	var y := r.position.y + 64.0
	var rows := _remap_rows()
	var step := 15.5 if tab == 0 else 19.0
	for i in rows.size():
		var act: String = rows[i]
		var ri := i
		_hit(Rect2(x0 - 6, y - 11, x1 - x0 + 12, step - 1), func() -> void:
			if capture:
				return
			rsel = ri
			_remap_input("ok"),
			func() -> void: rsel = ri)
		if i == rsel:
			draw_rect(Rect2(x0 - 6, y - 11, x1 - x0 + 12, step - 1), Color(C_TEAL, 0.18))
			draw_rect(Rect2(x0 - 6, y - 11, 2, step - 1), C_TEAL)
		if act == "reset":
			_str(f_txt, Vector2(x0, y), "Rétablir les touches par défaut", 7, C_AMBER)
		else:
			_str(f_txt, Vector2(x0, y), G.BIND_NAMES[act], 7, C_TXT)
			if capture and i == rsel:
				var blink := 0.5 + 0.5 * sin(t * 9.0)
				_str(f_txt, Vector2(x1 - 160, y), "Appuie sur %s…" % ("un bouton" if tab == 1 else "une touche"), 7, Color(C_AMBER, blink), HORIZONTAL_ALIGNMENT_RIGHT, 160)
			else:
				var lab := G.btn_for(act, _kind())
				_key(x1 - _key_w(lab), y + 1, lab, C_KEY)
				if tab == 0 and G.keys[act].size() > 1:
					var alt := ""
					for k in G.keys[act].slice(1):
						alt += ("  " if alt != "" else "") + G.key_name(k)
					_str(f_txt, Vector2(x1 - _key_w(lab) - 84, y - 1), "aussi : " + alt, 5, C_LAV_DIM, HORIZONTAL_ALIGNMENT_RIGHT, 78)
		draw_line(Vector2(x0, y + 4), Vector2(x1, y + 4), Color(1, 1, 1, 0.06), 1.0)
		y += step
	var fixed := "Déplacement : stick gauche et croix · Courir : %s (fixes)" % ("R2" if _ps() else "RT") if tab == 1 \
		else "Courir : double appui vers l'avant · les menus gardent Entrée / Échap"
	_str(f_txt, Vector2(x0, y + 2), fixed, 5, C_LAV_DIM)
	var how := "Échap ou clic droit pour annuler" if capture else "%s pour changer · gauche / droite : onglet · %s pour revenir" % [_ok_key(), _back_key()]
	_str(f_txt, Vector2(x0, r.end.y - 10), how, 6, C_LAV_DIM)


func _draw_options() -> void:
	var r := _panel()
	_draw_panel_head(r, "RÉGLAGES", "OPTIONS")
	var x0 := r.position.x + 16
	var x1 := r.end.x - 14
	var y := r.position.y + 72.0
	var opts := _options()
	for i in opts.size():
		var oi := i
		_hit(Rect2(x0 - 6, y - 12, x1 - x0 + 12, 18), func() -> void:
			opt_sel = oi
			_options_input("ok"),
			func() -> void: opt_sel = oi)
		if i == opt_sel:
			draw_rect(Rect2(x0 - 6, y - 12, x1 - x0 + 12, 18), Color(C_TEAL, 0.18))
			draw_rect(Rect2(x0 - 6, y - 12, 2, 18), C_TEAL)
		_str(f_txt, Vector2(x0, y), opts[i][0], 8, C_TXT)
		G.draw_opt_value(self, f_txt, x1, y, opts[i], 1.0, C_TEAL, C_TXT, C_LAV_DIM)
		y += 24.0
	_str(f_txt, Vector2(x0, r.end.y - 14), "%s pour changer · %s pour revenir au menu" % [_ok_key(), _back_key()], 6, C_LAV_DIM)


func _ok_key() -> String:
	return G.btn_for("ok", "ps") if _pad() else G.btn("ok")


func _back_key() -> String:
	return G.btn_for("back", "ps") if _pad() else G.btn("back")


func _draw_hints() -> void:
	return      # légendes Valider / Retour / Reprendre retirées (demande : menus épurés)
	var y := 340.0
	var x := 310.0
	var items := [[_ok_key(), "Valider", "ok"], [_back_key(), "Retour", "back"], [G.btn_for("start", "ps") if _pad() else G.btn("start"), "Reprendre", "start"]]
	for it in items:
		var k: String = it[0]
		var w := maxf(13.0, f_txt.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 8)
		var ha: String = it[2]
		if view != "confirm":
			_hit(Rect2(x - 3, y - 12, w + 10 + f_txt.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x, 17), func() -> void:
				if ha == "start":
					close_menu()
				else:
					_send(ha))
		_round_rect(Rect2(x, y - 9, w, 12), C_KEY, 6)
		if not G.draw_glyph(self, Vector2(x + w / 2, y - 3), k, 3.4, C_INK):
			_str(f_txt, Vector2(x, y - 0.5), k, 6, C_INK, HORIZONTAL_ALIGNMENT_CENTER, w)
		_str(f_txt, Vector2(x + w + 5, y), it[1], 7, C_TXT)
		x += w + 5 + f_txt.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x + 16


func _clock(frames: int) -> String:
	var s := frames / 60
	return "%02d:%02d" % [s / 60, s % 60]


# ------------------------------------------------------------------ banc de test (--pausetest[=options|confirm])
var _bt := 0.0
var _bshot := false


func _key_ev(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
	var r := InputEventKey.new()
	r.keycode = code
	r.pressed = false
	Input.parse_input_event(r)


func _mouse_ev(p: Vector2, button := 0) -> void:
	var wp := p * Vector2(DisplayServer.window_get_size()) / Vector2(G.GAME_W, G.GAME_H)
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


func _bench(d: float) -> void:
	if "--pausemouse" in OS.get_cmdline_user_args():
		_bt += d
		var steps := [[1.0, "open"], [1.2, 0, Vector2(80, 128)], [1.4, 0, Vector2(570, 55)], [1.6, 0, Vector2(360, 297)],
			[1.8, 0, Vector2(400, 92)], [2.0, "shot"], [2.1, 1, Vector2(400, 92)], [2.3, 0, Vector2(80, 150)], [2.5, "shot"],
			[2.6, 0, Vector2(480, 336)], [2.8, "fin"]]
		for st in steps:
			if _bt >= st[0] and _bt - d < st[0]:
				if st[1] is String:
					if st[1] == "open":
						open_menu()
					elif st[1] == "shot" and G.shots_dir != "":
						get_viewport().get_texture().get_image().save_png("%s/pm_%d.png" % [G.shots_dir, int(_bt * 10)])
				else:
					_mouse_ev(st[2], MOUSE_BUTTON_LEFT if st[1] == 0 else MOUSE_BUTTON_RIGHT)
				print("[pause-souris] %s ouvert=%s vue=%s choix=%d onglet=%d ligne=%d attente=%s" % [str(st.slice(1)), open, view, sel, tab, rsel, capture])
		if _bt > 3.0:
			get_tree().quit()
		return
	if "--remaptest" in OS.get_cmdline_user_args():
		# banc : pause > liste des coups > personnaliser > Attaque (5e ligne) > touche H ; puis H doit attaquer en jeu
		_bt += d
		var had := FileAccess.file_exists(G.BINDS_PATH)
		var steps := [[1.0, KEY_ESCAPE], [1.1, KEY_DOWN], [1.2, KEY_ENTER], [1.3, KEY_ENTER], [1.4, KEY_DOWN], [1.5, KEY_DOWN],
			[1.6, KEY_DOWN], [1.7, KEY_DOWN], [1.8, KEY_ENTER], [1.9, KEY_H], [2.0, KEY_ESCAPE], [2.1, KEY_ESCAPE], [2.2, KEY_ESCAPE]]
		for st in steps:
			if _bt >= st[0] and _bt - d < st[0]:
				await _key_ev(st[1])
				print("[remap] touche=%s vue=%s ligne=%d attente=%s attaque=%s" % [OS.get_keycode_string(st[1]), view, rsel, capture, G.keys.atk])
		if _bt >= 2.6 and _bt - d < 2.6:
			var e := InputEventKey.new()
			e.keycode = KEY_H
			e.pressed = true
			Input.parse_input_event(e)
		if _bt >= 2.7 and _bt - d < 2.7:
			var p = G.game.players[0]
			print("[remap] en jeu, H enfoncée : attaque=%s état=%s pause=%s" % [p._held().attack, p.state, get_tree().paused])
			G.reset_binds(false)
			if not had:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(G.BINDS_PATH))
			get_tree().quit()
		return
	if "--pausekeys" in OS.get_cmdline_user_args():
		# simulation de vraies touches : Échap, bas, bas, Entrée (options), Entrée (bascule), I (retour), Échap (reprendre)
		_bt += d
		var steps := [[1.0, KEY_ESCAPE], [1.2, KEY_DOWN], [1.3, KEY_DOWN], [1.4, KEY_ENTER], [1.5, KEY_DOWN], [1.6, KEY_ENTER],
			[1.7, KEY_I], [1.8, KEY_ESCAPE]]
		for st in steps:
			if _bt >= st[0] and _bt - d < st[0]:
				await _key_ev(st[1])
				print("[pause] touche=%s ouvert=%s vue=%s choix=%d option=%d aide=%s jeu_en_pause=%s" % [OS.get_keycode_string(st[1]), open, view, sel, opt_sel, G.game.show_help, get_tree().paused])
		if _bt > 2.2:
			get_tree().quit()
		return
	var arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pausetest"):
			arg = a
	if arg == "":
		return
	_bt += d
	if _bt > 1.0 and not open and not _bshot:
		open_menu()
		if arg.ends_with("pad") or arg.ends_with("keys"):
			sel = 1
			view = "moves"
			tab = 1 if arg.ends_with("pad") else 0
		elif arg.ends_with("remap"):
			sel = 1
			view = "remap"
			tab = 0
			rsel = 4
		elif arg.ends_with("options"):
			sel = 2
			view = "options"
			opt_sel = 1
		elif arg.ends_with("confirm"):
			sel = 3
			view = "confirm"
			confirm_of = "restart"
		else:
			sel = 1
	if _bt > 1.8 and not _bshot:
		_bshot = true
		var dir := G.shots_dir if G.shots_dir != "" else "user://"
		get_viewport().get_texture().get_image().save_png("%s/pause.png" % dir)
		get_tree().quit()
