class_name Ride
extends Node2D
## LE TOIT DE LA RAME : pendant deux vagues, le métro aérien file au-dessus de la ville. Le train est immobile dans le niveau,
## c'est la ville qui défile (horizon, immeubles, garde-corps du viaduc) ; la caméra reste entre ses deux bouts.

const VMAX := 9.0
var x0 := 0.0
var x1 := 0.0
var top := 0.0
var w0 := 0                  # première et dernière vague du trajet
var w1 := 0
var v := 0.0
var dist := 0.0
var res := 2.0
var tex := {}
var streaks: Array = []


func setup(d: Dictionary, lvl: String, r: float) -> void:
	x0 = d.x0
	x1 = d.x1
	top = d.top
	w0 = int(d.from)
	w1 = int(d.to)
	res = r
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for n in ["horizon", "immeubles", "viaduc"]:
		tex[n] = G.load_texture(lvl + "ride_%s.png" % n)
	for i in 14:
		streaks.append(Vector2(randf() * 700.0, randf_range(-160.0, 20.0)))


## Le trajet est commencé et la rame n'est pas encore à quai
func rolling() -> bool:
	return G.game.wave_i <= w1 and (G.game.wave_i > w0 or (G.game.wave_i == w0 and G.game.locked)) or v > 0.05


func _physics_process(_d: float) -> void:
	if G.game == null or G.game.ultra_t > 0 or G.game.rewind_t > 0:
		return
	var on: bool = G.game.wave_i <= w1 and (G.game.wave_i > w0 or (G.game.wave_i == w0 and G.game.locked))
	if on and v == 0.0:
		G.game.fx_text(G.game.cam_x + 320.0, top + 20.0, 60, "ACCROCHE-TOI !", Color(1.0, 0.82, 0.3), true)
		Audio.cue("metal", 0.0)
		G.shake = maxf(G.shake, 5.0)
	var v0 := v
	v = move_toward(v, VMAX if on else 0.0, 0.07 if on else 0.11)
	if v0 > 0.0 and v == 0.0:
		G.shake = maxf(G.shake, 4.0)
		Audio.cue("metal", -2.0)
	dist += v
	if v > 6.0 and Engine.get_physics_frames() % 34 == 0:
		G.shake = maxf(G.shake, 1.2)       # les joints des rails
		Audio.cue("metal_hit", -22.0)
	visible = G.game.cam_x + G.GAME_W > x0 - 700.0 and G.game.cam_x < x1 + 100.0
	queue_redraw()


## Un calque qui défile sans fin, posé sur la ligne "y" (bas de l'image)
func _band(n: String, y: float, par: float, spd: float) -> void:
	var t: Texture2D = tex[n]
	var w := t.get_width() / res
	var h := t.get_height() / res
	var cx: float = G.game.cam_x
	var off := fposmod(cx * par + dist * spd, w)
	var x := cx - off - 20.0
	while x < cx + G.GAME_W + 40.0:
		draw_texture_rect(t, Rect2(x, y - h, w, h), false)
		x += w


func _draw() -> void:
	if G.game == null:
		return
	var cy: float = G.game.cam_y
	_band("horizon", cy * 0.75 + 130.0, 0.12, 0.05)
	_band("immeubles", cy * 0.5 + 196.0, 0.35, 0.34)
	draw_rect(Rect2(G.game.cam_x - 20, cy * 0.5 + 194.0, 700, 300), Color(0.045, 0.05, 0.08))
	_band("viaduc", top + 8.0, 1.0, 1.0)
	# l'air file entre la ville et la rame
	if v > 3.0:
		for s in streaks:
			var x: float = G.game.cam_x + 660.0 - fposmod(s.x + dist * 2.4, 720.0)
			draw_line(Vector2(x, top + s.y), Vector2(x + 26.0 + v * 3.0, top + s.y), Color(0.8, 0.9, 1.0, 0.10 * v / VMAX), 1.0)
