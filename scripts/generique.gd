class_name Generique
extends Control
## GÉNÉRIQUE DE FIN : une dernière séance. Après l'écran de victoire du Cœur, en Histoire (voir Game.to_paladium).
## Le titre, les Égarés, les huit Strates avec leur maître, les remerciements, puis le dernier mot, qui dépend de la fin choisie.
## Maintenir valider accélère ; Échap (Start) passe. Ensuite, retour au Paladium.
## Banc : --generique (scène seule) avec --shots=dossier.

const FOES := "res://assets/characters/enemies/"
const BOSSES := {"ferrailles": "boss", "neon": "queen", "basport": "captain", "metro": "rail", "jardins": "varron",
	"dore": "aurelio", "kairos": "patron", "coeur": "marius"}
const HOME := {"gravel": "jardins", "nyssa": "jardins", "wu": "neon", "flic": "kairos", "meca": "dore", "barbare": "coeur", "marius": "coeur", "muet": "ferrailles"}   # affiche derrière chacun
const AMBER := Color(1.0, 0.72, 0.29)
const TEAL := Color(0.35, 0.95, 0.9)
const TXT := Color(0.98, 0.95, 0.9)
const CROSS := 0.6             # fondu d'un plan à l'autre
const TEXT := [
	["", "UN JEU"], ["VOLTA GAMES", "b"], ["", ""],
	["", "MOTEUR"], ["Godot Engine", "n"], ["", ""],
	["", "IMAGES, ANIMATIONS ET FILMS"], ["Higgsfield", "n"], ["", ""],
	["", "ENNEMIS MALTRAITÉS PENDANT LE TOURNAGE"], ["Tous", "n"], ["", ""],
	["", "MERCI"], ["À ceux qui ont ramassé toutes les bobines", "n"], ["À ceux qui sont tombés dans tous les trous", "n"],
	["Et à toi, Égaré", "n"], ["", ""]]

var shots: Array = []          # {kind, len, ...}
var i := 0
var u := 0.0                   # temps dans le plan
var clock := 0.0
var out_t := -1.0
var speed := 1.0
var hint := 4.0
var f_txt := SystemFont.new()
var f_big := SystemFont.new()
var pics := {}                 # affiches et planches, chargées un plan à l'avance
var _shot_t := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	f_txt.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	f_txt.font_weight = 600
	f_big.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	f_big.font_weight = 700
	Audio.music("theme", 0.6)
	shots.append({"kind": "titre", "len": 5.0, "bg": "res://assets/ui/title_bg.png"})
	for h in Frontend.roster():
		shots.append({"kind": "heros", "len": 4.0, "bg": "res://assets/ui/world_%s.png" % HOME.get(h.id, "neon"),
			"who": G.hero_dir(h.id), "id": h.id, "anim": "walk", "n": h.n, "s": h.origin})
	for w in Frontend.WORLDS.size():
		var wd: Dictionary = Frontend.WORLDS[w]
		var b: String = BOSSES[wd.id]
		var t: PackedStringArray = str(Enemy.VARIANTS[b].name).split(" - ")
		shots.append({"kind": "strate", "len": 4.4, "bg": wd.img, "who": FOES + b + "/", "id": b, "anim": "idle",
			"n": t[0], "s": t[1] if t.size() > 1 else "", "w": wd.n, "e": "STRATE %d · %s" % [w + 1, wd.era]})
	shots.append({"kind": "texte", "len": 23.5, "bg": "res://assets/ui/paladium.png"})
	shots.append({"kind": "mot", "len": 7.0, "bg": ""})
	i = shots.size() - 2 if "--suite" in OS.get_cmdline_user_args() else 0
	_load(i)
	_load(i + 1)


func _load(k: int) -> void:
	if k >= shots.size():
		return
	var s: Dictionary = shots[k]
	if s.bg != "" and not pics.has(s.bg):
		pics[s.bg] = load(s.bg)
	if s.has("who") and not s.has("a"):
		var m: Dictionary = G.load_json(s.who + s.id + ".json")
		var a: Dictionary = m.anims.get(s.anim, m.anims.values()[0]).duplicate()
		a.tex = G.load_texture(s.who + a.file)
		s.a = a


func _input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo() or not (ev is InputEventKey or ev is InputEventJoypadButton):
		return
	hint = 3.0
	if ev is InputEventKey and KEY_ESCAPE in [ev.keycode, ev.physical_keycode] or ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START:
		if out_t < 0.0:
			out_t = 0.0
	get_viewport().set_input_as_handled()


func _fast() -> bool:
	return Input.is_physical_key_pressed(KEY_J) or Input.is_physical_key_pressed(KEY_ENTER) or Input.is_physical_key_pressed(KEY_SPACE) or G.pad_pressed(JOY_BUTTON_A)


func _process(d: float) -> void:
	clock += d
	hint = maxf(0.0, hint - d)
	speed = 4.0 if _fast() and clock > 1.0 else 1.0      # la touche qui a quitté l'écran de victoire ne compte pas
	if out_t >= 0.0:
		out_t += d
		if out_t > 0.9:
			_leave()
			return
	else:
		u += d * speed
		if u >= float(shots[i].len):
			if i + 1 < shots.size():
				u = 0.0
				var old: Dictionary = shots[i]
				i += 1
				old.erase("a")                       # planches et affiches libérées au fur et à mesure
				if old.bg != shots[i].bg and (i + 1 >= shots.size() or old.bg != shots[i + 1].bg):
					pics.erase(old.bg)
				_load(i)
				_load.call_deferred(i + 1)
			else:
				out_t = 0.0
	_bench(d)
	queue_redraw()


func _leave() -> void:
	set_process(false)
	print("[generique] fini à %.1f s" % clock)
	G.skip_splash = true
	get_tree().change_scene_to_file("res://scenes/boot.tscn")


# ------------------------------------------------------------------ dessin
func _draw() -> void:
	var s: Dictionary = shots[i]
	var a := clampf(minf(u, float(s.len) - u) / CROSS, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 640, 360), Color(0.02, 0.012, 0.03))
	match s.kind:
		"titre": _title(s, a)
		"texte": _text(s, a)
		"mot": _word(a)
		_: _card(s, a)
	# bandes de cinéma et perforations qui défilent
	for y in [0.0, 334.0]:
		draw_rect(Rect2(0, y, 640, 26), Color(0.01, 0.005, 0.015))
		for k in 34:
			draw_rect(Rect2(fposmod(k * 20.0 - clock * 14.0 * speed, 680.0) - 24.0, y + 9.0, 9, 8), Color(0.2, 0.15, 0.24))
	if hint > 0.0 and out_t < 0.0:
		var ha := clampf(hint / 0.5, 0.0, 1.0)
		draw_string(f_txt, Vector2(0, 328), "%s accélérer   ·   %s passer" % [G.btn("ok"), G.btn("start") if G.pad() >= 0 else "Échap"], HORIZONTAL_ALIGNMENT_RIGHT, 628, 7, Color(TXT, 0.7 * ha))
	if out_t >= 0.0:
		draw_rect(Rect2(0, 0, 640, 360), Color(0, 0, 0, clampf(out_t / 0.8, 0.0, 1.0)))


## L'affiche en plein écran, qui glisse lentement
func _back(path: String, tint: Color, zoom := 1.0) -> void:
	var tx: Texture2D = pics.get(path)
	if tx == null:
		return
	var k := maxf(640.0 / tx.get_width(), 308.0 / tx.get_height()) * (1.10 + 0.04 * u / float(shots[i].len)) * zoom
	var sz := tx.get_size() * k
	var room := sz - Vector2(640, 308)
	draw_texture_rect(tx, Rect2(Vector2(0, 26) - room * Vector2(0.5 + 0.3 * (u / float(shots[i].len) - 0.5) * (1 if i % 2 == 0 else -1), 0.5), sz), false, tint)


func _title(s: Dictionary, a: float) -> void:
	_back(s.bg, Color(0.5, 0.45, 0.6, a))
	_big(Vector2(0, 182), "THE LAST REWIND", 44, Color(TXT, a), HORIZONTAL_ALIGNMENT_CENTER, 640)
	_line("THE LOST OF ASHES CITY", 206, 12, Color(AMBER, a))


## Un Égaré ou un maître de Strate, en grand devant son affiche ; le nom de l'autre côté
func _card(s: Dictionary, a: float) -> void:
	var hero: bool = s.kind == "heros"
	_back(s.bg, Color(0.30, 0.27, 0.36, a) if hero else Color(0.62, 0.58, 0.68, a))
	var right := i % 2 == 0 or not hero
	var slide := 1.0 - pow(1.0 - clampf(u / 0.7, 0.0, 1.0), 3.0)
	var x := lerpf(720.0, 470.0, slide) if right else lerpf(-80.0, 170.0, slide)
	var sh := Color(0.02, 0.01, 0.04, 0.72 * a)          # ombre qui détache le nom de l'affiche
	var x0 := 0.0 if right else 640.0
	var x1 := 400.0 if right else 240.0
	draw_polygon(PackedVector2Array([Vector2(x0, 26), Vector2(x1, 26), Vector2(x1, 334), Vector2(x0, 334)]),
		PackedColorArray([sh, Color(sh, 0.0), Color(sh, 0.0), sh]))
	draw_set_transform(Vector2(x, 322), 0.0, Vector2(1.0, 0.16))
	draw_circle(Vector2.ZERO, 62.0, Color(0, 0, 0, 0.5 * a))
	draw_set_transform(Vector2.ZERO)
	if s.has("a"):
		var an: Dictionary = s.a
		var hh := float(an.origin[1]) - float(an.get("marge", 0))
		var sc := clampf(218.0 / hh, 1.0, 2.7)
		var fr := int(u * float(an.fps)) % int(an.frames)
		var face := -1.0 if right else 1.0        # chacun regarde vers son nom
		draw_set_transform(Vector2(x, 322), 0.0, Vector2(sc * face, sc))
		_frame(an, fr, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
	var tx := 34.0 if right else 330.0
	var in_x := (1.0 - slide) * (-30.0 if right else 30.0)
	var ta := a * clampf((u - 0.3) / 0.4, 0.0, 1.0)
	var top := "LES ÉGARÉS" if hero else str(s.e)
	draw_string(f_txt, Vector2(tx + in_x, 128), top, HORIZONTAL_ALIGNMENT_LEFT, 300, 9, Color(TEAL, ta))
	if not hero:
		_big(Vector2(tx + in_x, 156), s.w, 22, Color(TXT, ta), HORIZONTAL_ALIGNMENT_LEFT, 300)
	var y := 164.0 if hero else 206.0
	draw_rect(Rect2(tx + in_x, y - (28.0 if hero else 22.0), 46.0 * clampf((u - 0.5) / 0.5, 0.0, 1.0), 2), Color(AMBER, ta))
	_big(Vector2(tx + in_x, y), s.n, 26 if hero else 18, Color(AMBER, ta), HORIZONTAL_ALIGNMENT_LEFT, 300)
	draw_string(f_txt, Vector2(tx + in_x, y + 18), s.s, HORIZONTAL_ALIGNMENT_LEFT, 300, 10 if hero else 8, Color(TXT, 0.85 * ta))


func _text(s: Dictionary, a: float) -> void:
	_back(s.bg, Color(0.32, 0.28, 0.4, a))
	var y := 350.0 - u * 35.0
	for l in TEXT:
		var big: bool = l[1] == "b"
		var head: bool = l[0] == ""
		if head:
			y += 12.0
		if y > 14.0 and y < 350.0:
			if head:
				_line(l[1], y, 9, Color(TEAL, a))
			elif big:
				_big(Vector2(0, y + 12), l[0], 30, Color(AMBER, a), HORIZONTAL_ALIGNMENT_CENTER, 640)
			else:
				_line(l[0], y, 15, Color(TXT, a))
		y += 38.0 if big else (20.0 if head else 21.0)


## Le dernier mot : celui de la fin choisie
func _word(a: float) -> void:
	var end := G.last_ending
	var l1 := "Le temps repart." if end == "arreter" else "Le film est rembobiné." if end == "rembobiner" else "La séance est terminée."
	var l2 := "Merci d'avoir joué." if end != "rembobiner" else "On se connaît, non ? Bienvenue au Paladium."
	for g in 40:                                        # lueur du projecteur, sans bord net
		draw_circle(Vector2(320, 180), 40.0 + g * 6.0, Color(1.0, 0.9, 0.7, 0.0045 * a))
	_big(Vector2(0, 178), l1, 24, Color(TXT, a), HORIZONTAL_ALIGNMENT_CENTER, 640)
	_line(l2, 206, 12, Color(AMBER, a * clampf((u - 1.6) / 0.8, 0.0, 1.0)))


func _frame(an: Dictionary, k: int, tint: Color) -> void:
	var o := Vector2(an.origin[0], an.origin[1])
	var r := float(an.get("res", 1))
	if an.has("t"):
		var t: Array = an.t
		var j := k * 6
		draw_texture_rect_region(an.tex, Rect2(-o + Vector2(t[j + 4], t[j + 5]) / r, Vector2(t[j + 2], t[j + 3]) / r), Rect2(t[j], t[j + 1], t[j + 2], t[j + 3]), tint)
		return
	var cols := int(an.get("cols", 100000))
	var cell := Vector2(an.w, an.h)
	draw_texture_rect_region(an.tex, Rect2(-o, cell), Rect2(Vector2(k % cols, k / cols) * cell * r, cell * r), tint)


func _line(t: String, y: float, fs: int, c: Color) -> void:
	draw_string_outline(f_txt, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, 640, fs, 4, Color(0.02, 0.01, 0.04, 0.7 * c.a))
	draw_string(f_txt, Vector2(0, y), t, HORIZONTAL_ALIGNMENT_CENTER, 640, fs, c)


## Titre penché, comme dans les menus ; réduit s'il ne tient pas
func _big(p: Vector2, t: String, fs: int, c: Color, al: HorizontalAlignment, w: float) -> void:
	while fs > 10 and f_big.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 8.0:
		fs -= 1
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.2, 1), p))
	draw_string_outline(f_big, Vector2.ZERO, t, al, w, fs, 5, Color(0.02, 0.01, 0.04, 0.8 * c.a))
	draw_string(f_big, Vector2.ZERO, t, al, w, fs, c)
	draw_set_transform(Vector2.ZERO)


## Banc : une capture au milieu de chaque plan
func _bench(_d: float) -> void:
	if G.shots_dir == "" or not "--generique" in OS.get_cmdline_user_args():
		return
	if shots[i].kind == "texte" and int(u) % 6 == 5 and fmod(u, 1.0) < 0.1:
		get_viewport().get_texture().get_image().save_png("%s/texte_%02d.png" % [G.shots_dir, int(u)])
	if u > 2.0 and int(_shot_t) != i + 1:
		_shot_t = i + 1
		get_viewport().get_texture().get_image().save_png("%s/gen_%02d.png" % [G.shots_dir, i])
		if shots[i].kind != "texte":
			u = maxf(u, float(shots[i].len) - 0.2)
