class_name Lecons
extends CanvasLayer
## LEÇONS EN JEU : dans une partie Histoire, une consigne à la fois en bas de l'écran. Le jeu ne s'arrête jamais ;
## la leçon se valide dès que le geste est fait, ou s'efface d'elle-même. Chaque leçon n'est donnée qu'une fois.
## Réglage « Leçons en jeu » ; une NOUVELLE PARTIE les reprend depuis le début.

const PATH := "user://lecons.cfg"
const STAY := 60 * 24          # images avant qu'une leçon ignorée laisse la place
const DONE_T := 55             # coche affichée après réussite

# clé, touches, texte
const STEPS := ["bouger", "frapper", "sauter", "lancer", "rouler", "parer", "super", "saisir", "rembo", "ultra"]

static var known := {}
static var loaded := false

var g                          # le contrôleur de jeu (game.gd)
var view: Node2D
var cur := ""
var t := 0
var ok_t := 0
var rest := 60                 # respiration entre deux leçons
var x0 := 0.0
var base := 0
var got := 0
var _air := false


static func _load() -> void:
	if loaded:
		return
	loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in cf.get_value("lecons", "vues", []):
			known[k] = true


static func _save() -> void:
	if G.demo or G.shots_dir != "":
		return
	var cf := ConfigFile.new()
	cf.set_value("lecons", "vues", known.keys())
	cf.save(PATH)


static func forget() -> void:
	loaded = true
	known = {}
	_save()


static func wanted(game: Node) -> bool:
	if "--lecons" in OS.get_cmdline_user_args():
		loaded = true
		return true
	_load()
	return G.mode == "story" and not game.training and not G.demo and G.shots_dir == "" and known.size() < STEPS.size()


func _ready() -> void:
	layer = 2
	g = G.game
	view = Node2D.new()
	add_child(view)
	view.draw.connect(_draw_view)


func _busy() -> bool:
	return not G.opt.tips or Entree.on() or g.ultra_t > 0 or g.rewind_t > 0 or g.game_over or g.finished or g.show_help \
		or (g.kairos is Coeur and g.kairos.talking()) or g.player.state == G.ST.DEAD


func _near() -> bool:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.hp > 0 and absf(e.gx - g.player.gx) < 150.0:
			return true
	return false


## La leçon a-t-elle un sens maintenant ?
func _ripe(k: String) -> bool:
	var p: Player = g.player
	match k:
		"bouger": return true
		"frapper", "lancer", "rouler", "parer", "saisir": return _near()
		"sauter": return _near()
		"super": return p.meter >= G.METER_BAR and _near()
		"rembo": return G.has_skill(p.hero_id, "rembo") and p.meter >= G.METER_BAR * G.REWIND_BARS and p.hp < p.hp_max * 0.7
		"ultra": return G.has_skill(p.hero_id, "ultra") and p.meter >= G.METER_MAX and _near()
	return false


func _begin(k: String) -> void:
	cur = k
	t = 0
	ok_t = 0
	got = 0
	x0 = g.player.gx
	base = {"parer": g.player.parries, "rembo": g.rewinds}.get(k, 0)


func _made() -> bool:
	var p: Player = g.player
	var mv: String = p.move.name if p.move != null else ""
	match cur:
		"bouger": return absf(p.gx - x0) > 70.0
		"frapper": return mv == "finisher"
		"sauter": return p.gz > 4.0 and mv != "" and mv != "rising" and not mv.begins_with("super")
		"lancer": return mv == "rising"
		"rouler": return p.state == G.ST.DODGE
		"parer": return p.parries > base
		"super": return mv.begins_with("super")
		"saisir": return p.state == G.ST.GRAB
		"rembo": return g.rewinds > base
		"ultra": return g.ultra_t > 0
	return true


func _physics_process(_d: float) -> void:
	view.queue_redraw()
	if cur != "" and ok_t == 0 and _made():
		ok_t = 1
		Audio.cue("select", -6.0)
	if _busy():
		return
	if cur == "":
		rest -= 1
		if rest > 0:
			return
		for k in STEPS:
			if not known.has(k) and _ripe(k):
				_begin(k)
				return
		return
	t += 1
	if ok_t > 0:
		ok_t += 1
	if ok_t > DONE_T or t > STAY:
		known[cur] = true
		_save()
		cur = ""
		rest = 100


func _keys() -> Array:
	var a := G.btn("atk")
	var pad := G.pad() >= 0
	match cur:
		"bouger": return [[G.btn("move")], Txt.t("Déplace-toi")] if pad else [["←", "→", "↑", "↓"], Txt.t("Déplace-toi. Deux fois ← ou → : courir")]
		"frapper": return [[a, a, a, a], Txt.t("Enchaîne quatre coups")]
		"sauter": return [[G.btn("jump"), ">", a], Txt.t("Saute, puis frappe en l'air")]
		"lancer": return [[a, "+", G.btn("jump")], Txt.t("Ensemble : l'ennemi s'envole, continue à le frapper")]
		"rouler": return [[G.btn("dodge")], Txt.t("Roule pour esquiver : rien ne te touche")]
		"parer": return [["→", "+", G.btn("dodge")], Txt.t("Roule VERS l'ennemi quand il frappe : c'est une parade")]
		"super": return [[G.btn("super")], Txt.t("Une barre d'énergie pleine : lâche ton super")]
		"saisir": return [[G.btn("grab")], Txt.t("Tout près d'un ennemi : saisis-le")] if pad else [["→"], Txt.t("Reste collé contre lui : tu le saisis")]
		"rembo": return [[G.btn("rewind")], Txt.t("Deux jauges pleines : rembobine, tu reprends ta place et ta vie")]
		"ultra": return [[G.btn("run"), "+", G.btn("grab")] if pad else [G.btn("super"), "+", G.btn("dodge")], Txt.t("Trois barres pleines : ton ULTRA")]
	return [[], ""]


func _draw_view() -> void:
	if cur == "" or _busy():
		return
	var a := clampf(t / 12.0, 0.0, 1.0)
	if ok_t > 0:
		a *= clampf((DONE_T - ok_t) / 14.0, 0.0, 1.0)
	elif t > STAY - 20:
		a *= clampf((STAY - t) / 20.0, 0.0, 1.0)
	if a <= 0.0:
		return
	var f := Txt.bold()
	var ks: Array = _keys()
	var w := 12.0
	var ws := []
	for k in ks[0]:
		var kw := maxf(15.0, Txt.size(f, k, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 8.0) if not k in ["+", ">"] else 9.0
		ws.append(kw)
		w += kw + 3.0
	var tw := Txt.size(f, ks[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	w += 6.0 + tw + 14.0
	var x := roundf((G.GAME_W - w) * 0.5)
	var y := G.GAME_H - 34.0 + 8.0 * (1.0 - a)
	var teal := Color(G.C_STATIQUE, a)
	view.draw_colored_polygon(PackedVector2Array([Vector2(x + 5, y), Vector2(x + w + 5, y), Vector2(x + w - 5, y + 23), Vector2(x - 5, y + 23)]), Color(0.04, 0.03, 0.08, 0.86 * a))
	view.draw_line(Vector2(x - 5, y + 23), Vector2(x + w - 5, y + 23), teal, 1.5)
	if ok_t > 0:       # réussi : le trait se remplit, une coche s'affiche
		var c := Vector2(x + w + 12, y + 11)
		view.draw_circle(c, 7.0, teal)
		view.draw_polyline(PackedVector2Array([c + Vector2(-3, 0), c + Vector2(-0.8, 2.6), c + Vector2(3.4, -2.6)]), Color(0.05, 0.03, 0.1, a), 1.8, true)
	x += 12.0
	for i in ks[0].size():
		var k: String = ks[0][i]
		var c := Vector2(x + ws[i] * 0.5, y + 11.5)
		if k in ["+", ">"]:
			if k == ">":
				G.draw_tri(view, c, 1, 2.6, Color(1, 1, 1, 0.7 * a))
			else:
				Txt.draw(view, f, Vector2(x, y + 15), k, HORIZONTAL_ALIGNMENT_CENTER, ws[i], 9, Color(1, 1, 1, 0.8 * a))
		else:
			view.draw_rect(Rect2(x, y + 4, ws[i], 15), Color(0.93, 0.9, 1.0, a))
			view.draw_rect(Rect2(x, y + 17, ws[i], 2), Color(0.55, 0.5, 0.68, a))
			if not G.draw_glyph(view, c - Vector2(0, 1), k, 3.6, Color(0.08, 0.05, 0.14, a)):
				Txt.draw(view, f, Vector2(x, y + 14), k, HORIZONTAL_ALIGNMENT_CENTER, ws[i], 8, Color(0.08, 0.05, 0.14, a))
		x += ws[i] + 3.0
	Txt.draw(view, f, Vector2(x + 6, y + 15), ks[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, teal if ok_t > 0 else Color(1, 1, 1, a))
