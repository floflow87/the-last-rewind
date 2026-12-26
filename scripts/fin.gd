class_name Fin
extends CanvasLayer
## LE FILM DE LA SECONDE FIN (« Arrêter le Pendule ») : plein écran, par-dessus l'arène en pause, avec ses sous-titres.
## Les textes sont ceux de la bobine « fin » (Frontend.FILMS), la même que l'on revoit dans la Salle des films.
## Échap (Start à la manette) le passe. À la fin : fondu au blanc, puis l'épilogue du Cœur.

const ID := "fin"
const FADE := 0.8
const HINT_SHOW := 3.0
const INK := Color(0.97, 0.95, 0.88)      # le blanc de l'épilogue
const AMBER := Color(1.0, 0.7, 0.28)

static var now: Fin = null       # film en cours : la pause ne s'ouvre pas par-dessus

var film: Dictionary
var vid: VideoStreamPlayer
var over: Control
var f_txt := SystemFont.new()
var in_t := 0.0
var out_t := -1.0
var hint := HINT_SHOW
var vol0 := 0.0


static func path() -> String:
	return Frontend.FILM_VIDEO % ID


static func play(parent: Node) -> void:
	if now != null or not ResourceLoader.exists(path()):
		return
	now = Fin.new()
	parent.add_child(now)


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	film = Frontend.FILMS[Frontend.FILMS.map(func(f): return f.id).find(ID)]
	f_txt.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	f_txt.font_weight = 700
	vid = VideoStreamPlayer.new()
	vid.bus = "Musique"
	vid.expand = true
	vid.set_anchors_preset(Control.PRESET_FULL_RECT)
	vid.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vid.stream = load(path())
	vid.finished.connect(_leave)
	add_child(vid)
	over = Control.new()
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over)
	add_child(over)
	vol0 = vid.volume_db
	Audio.stop_music(0.4)
	get_tree().paused = true
	vid.play()
	print("[fin] lecture : %s" % path())


func _exit_tree() -> void:
	if now == self:
		now = null
		get_tree().paused = false


func _input(ev: InputEvent) -> void:
	if not ev.is_pressed() or ev.is_echo() or ev is InputEventMouseMotion:
		return
	if ev is InputEventKey and KEY_ESCAPE in [ev.keycode, ev.physical_keycode] or ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_START:
		_leave()
	elif ev is InputEventKey or ev is InputEventJoypadButton:
		hint = HINT_SHOW
	else:
		return
	get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	in_t += dt
	hint = maxf(0.0, hint - dt)
	if out_t >= 0.0:
		out_t += dt
		vid.volume_db = lerpf(vol0, -60.0, clampf(out_t / FADE, 0.0, 1.0))
		if out_t >= FADE + 0.1:
			print("[fin] terminé à %.1f s" % in_t)
			for p in G.game.players if G.game != null else []:             # la touche qui passe le film ne donne pas de coup
				if is_instance_valid(p):
					p.prev_held = p._held()
			queue_free()
	over.queue_redraw()


func _leave() -> void:
	if out_t < 0.0:
		out_t = 0.0


func _draw_over() -> void:
	var sz := over.size
	var t := vid.stream_position if vid.is_playing() else -1.0
	for tg in film.get("tags", []):
		var a := _fade(t, tg[0], tg[1], 0.3)
		if a > 0.0:
			var w := f_txt.get_string_size(tg[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			over.draw_rect(Rect2(sz.x * 0.5 - w * 0.5 - 10, 14, w + 20, 17), Color(0.02, 0.01, 0.05, 0.85 * a))
			over.draw_rect(Rect2(sz.x * 0.5 - w * 0.5 - 10, 30, w + 20, 1), Color(AMBER, a))
			over.draw_string(f_txt, Vector2(0, 26), tg[2], HORIZONTAL_ALIGNMENT_CENTER, sz.x, 9, Color(AMBER, a))
	for sb in film.subs:
		var a := _fade(t, sb[0], sb[1], 0.2)
		if a <= 0.0:
			continue
		var ls: PackedStringArray = str(sb[2]).split("\n")
		var y := sz.y - 24.0 - (ls.size() - 1) * 18.0
		var w := 0.0
		for l in ls:
			w = maxf(w, f_txt.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
		over.draw_rect(Rect2(sz.x * 0.5 - w * 0.5 - 12, y - 16, w + 24, ls.size() * 18.0 + 5), Color(0.02, 0.01, 0.05, 0.85 * a))
		for i in ls.size():
			over.draw_string(f_txt, Vector2(0, y + i * 18.0), ls[i], HORIZONTAL_ALIGNMENT_CENTER, sz.x, 14, Color(1, 1, 1, a))
	var ha := clampf(hint / 0.4, 0.0, 1.0)
	if ha > 0.0 and out_t < 0.0:
		over.draw_string(f_txt, Vector2(0, 14), "%s pour passer" % (G.btn("start") if G.pad() >= 0 else "Échap"), HORIZONTAL_ALIGNMENT_RIGHT, sz.x - 12, 8, Color(1, 1, 1, 0.85 * ha))
	var k := maxf(1.0 - in_t / 0.6, clampf(out_t / FADE, 0.0, 1.0))
	if k > 0.0:
		over.draw_rect(Rect2(Vector2.ZERO, sz), Color(INK, k))


func _fade(t: float, a: float, b: float, d: float) -> float:
	return 0.0 if t < a or t > b else clampf(minf(t - a, b - t) / d, 0.0, 1.0)
