extends Control
## CINÉMATIQUE D'INTRO du mode Histoire : jouée à chaque NOUVELLE PARTIE, juste après la sélection
## (jamais en reprise ni en Arcade). Plein écran ; bandes noires et sous-titres sont déjà dans la vidéo.
## Échap (ou Start à la manette) la passe ; « Échap pour passer » s'affiche 3 s au début,
## puis 3 s de nouveau si le joueur appuie sur une autre touche.
## À la fin (ou si on la passe) : fondu au noir, puis l'Arène 01, Les Ferrailles.

const VIDEO := "res://assets/video/intro_story.ogv"
const NEXT := "res://scenes/main.tscn"
# SOUS-TITRES : ceux de la vidéo sont gravés en français ; on repeint la bande noire et on les écrit dans la langue du joueur
const SUBS := [
	[0.55, 5.05, "2049. Le consortium Kairos veut dompter le temps."], [5.55, 10.05, "Une nuit, à 03:11:59, quelqu'un abaisse le levier."],
	[11.35, 15.85, "Le temps se déchire. Des époques entières s'écrasent sur la ville."], [16.35, 20.65, "Un mur de statique se dresse : plus personne ne quitte Ashes City."],
	[21.35, 25.45, "Vingt ans plus tard, les gangs de toutes les époques ont pris la ville."], [25.75, 29.05, "Et tout là-haut, quelqu'un tire les ficelles…"],
	[29.35, 32.5, "Le consortium Kairos : il dirige les malfrats et amasse les Éclats de temps."],
	[33.55, 38.25, "Loin de là, au Paladium, un vieux cinéma oublié, un projecteur se rallume tout seul…"], [38.75, 43.65, "… et recrache un soldat de 1985 : le Sergent Walker."],
	[44.55, 49.45, "Puis d'autres héros, arrachés à leur époque, débarquent à leur tour."], [49.95, 54.65, "Sheira, Kade-Cop, Maître Bu, Mary Poppistons et Lagertha."],
	[55.55, 60.25, "Six étrangers. Aucun ne fait confiance aux autres."], [60.75, 65.65, "Jusqu'à ce que les Rats de Ferraille enfoncent la porte…"],
	[77.95, 83.25, "Marius, le projectionniste : « Ces Éclats… ils peuvent tout rembobiner. »"], [83.75, 87.45, "« Mais pour ça, il faudra traverser chaque Strate de la ville. »"],
	[88.15, 91.45, "Strate 01 : les Ferrailles."]]
const HINT := "Échap pour passer"
const HINT_SHOW := 3.0       # durée d'affichage de l'indication
const HINT_FADE := 0.35      # fondu d'entrée / de sortie de l'indication
const OUT_FADE := 0.8        # fondu au noir final

var player: VideoStreamPlayer
var overlay: Control
var f_hud := Txt.bold()   # même police que le HUD
var hint_left := HINT_SHOW
var hint_a := 0.0
var out_t := -1.0               # >= 0 : fondu au noir en cours
var vol0 := 0.0
var bench_t := 0.0              # banc --introtest
var bench_i := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Audio.stop_music(0.4)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	player = VideoStreamPlayer.new()
	player.bus = "Musique"
	player.set_anchors_preset(Control.PRESET_FULL_RECT)
	player.expand = true
	player.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # le projet est en « nearest » pour le pixel art
	add_child(player)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	var st: VideoStream = load(VIDEO) if ResourceLoader.exists(VIDEO) else null
	if st == null:
		push_warning("Cinématique introuvable : %s" % VIDEO)
		_go()
		return
	player.stream = st
	vol0 = player.volume_db
	player.finished.connect(_leave)
	player.play()
	print("[intro] lecture : %s" % VIDEO)


func _input(ev: InputEvent) -> void:
	if out_t >= 0.0 or not ev.is_pressed() or ev.is_echo():
		return
	var skip := false
	if ev is InputEventKey:
		skip = ev.keycode == KEY_ESCAPE or ev.physical_keycode == KEY_ESCAPE
	elif ev is InputEventJoypadButton:
		skip = ev.button_index == JOY_BUTTON_START
	elif not (ev is InputEventMouseButton):
		return      # mouvements de stick ou de souris : on ne rallume pas l'indication
	get_viewport().set_input_as_handled()
	if skip:
		_leave()
	else:
		hint_left = HINT_SHOW


func _process(d: float) -> void:
	if "--introtest" in OS.get_cmdline_user_args():
		_bench(d)
	hint_left = maxf(0.0, hint_left - d)
	var want := 1.0 if hint_left > 0.0 and out_t < 0.0 else 0.0
	hint_a = move_toward(hint_a, want, d / HINT_FADE)
	if out_t >= 0.0:
		out_t += d
		var k := clampf(out_t / OUT_FADE, 0.0, 1.0)
		player.volume_db = lerpf(vol0, -60.0, k)
		if out_t >= OUT_FADE + 0.1:
			_go()
	overlay.queue_redraw()


func _draw_overlay() -> void:
	var sz := overlay.size
	if player.is_playing():
		overlay.draw_rect(Rect2(0, sz.y * 0.8735, sz.x, sz.y * 0.1265 + 1.0), Color.BLACK)      # le sous-titre gravé disparaît
		var vt := player.stream_position
		for sb in SUBS:
			if vt >= sb[0] and vt <= sb[1]:
				var sa := clampf(minf(vt - sb[0], sb[1] - vt) / 0.25, 0.0, 1.0)
				Txt.draw(overlay, f_hud, Vector2(20, sz.y * 0.945), sb[2], HORIZONTAL_ALIGNMENT_CENTER, sz.x - 40, 11, Color(1, 1, 1, sa))
	if hint_a > 0.0:
		var fs := 8
		var w := Txt.size(f_hud, HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(sz.x - w - 14, sz.y - 12)
		var a := hint_a * hint_a * (3.0 - 2.0 * hint_a)   # adouci
		Txt.draw(overlay, f_hud, p + Vector2(0, 1), HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6 * a))
		Txt.draw(overlay, f_hud, p, HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9 * a))
	if out_t >= 0.0:
		overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, clampf(out_t / OUT_FADE, 0.0, 1.0)))


## Fin de la vidéo ou passage : fondu au noir (image et son), puis l'arène
func _leave() -> void:
	if out_t < 0.0:
		out_t = 0.0


func _go() -> void:
	set_process(false)
	set_process_input(false)
	if player:
		player.stop()
	print("[intro] fin : chargement de l'Arène 01")
	get_tree().change_scene_to_file(NEXT)


## Banc (--introtest --shots=dir) : captures, une touche quelconque à 5 s, Échap à 8 s
func _bench(d: float) -> void:
	bench_t += d
	var steps := [[0.15, "shot", "a_debut"], [1.0, "shot", "b_indic"], [3.6, "shot", "c_sans"], [5.0, "key", ""],
		[5.4, "shot", "d_retour"], [8.0, "esc", ""], [8.4, "shot", "e_fondu"], [8.85, "shot", "f_noir"]]
	while bench_i < steps.size() and bench_t >= steps[bench_i][0]:
		var s: Array = steps[bench_i]
		bench_i += 1
		match s[1]:
			"shot":
				if G.shots_dir != "":
					get_viewport().get_texture().get_image().save_png("%s/%s.png" % [G.shots_dir, s[2]])
				print("[intro] %s t=%.2f video=%.2f indic=%.2f" % [s[2], bench_t, player.stream_position, hint_a])
			"key", "esc":
				var ev := InputEventKey.new()
				ev.keycode = KEY_ESCAPE if s[1] == "esc" else KEY_SPACE
				ev.physical_keycode = ev.keycode
				ev.pressed = true
				Input.parse_input_event(ev)
