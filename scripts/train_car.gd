class_name TrainCar
extends Node2D
## La rame elle-même, triée en profondeur avec les personnages. Celle du premier plan devient translucide : on se voit derrière.

var trains = null
var tk: Dictionary


func setup(t, d: Dictionary) -> void:
	trains = t
	tk = d
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _draw() -> void:
	if tk.get("st", "") != "pass":
		return
	var d := int(tk.dir)
	var front := d > 0
	var a := 0.62 if front else 1.0
	var l := float(tk.x0)
	var r := float(tk.x1)
	var nose: float = tk.x
	for i in trains.cars.size():
		var tx: Texture2D = trains.cars[i]
		var w: float = trains.widths[i]
		var h: float = tx.get_height() / trains.res
		var x := nose - w if d > 0 else nose
		_piece(tx, x, w, h, d < 0, l, r, a)
		nose -= (w + Trains.GAP) * d
	# traînées de vitesse au ras des roues
	for i in 5:
		var q := fmod(Engine.get_physics_frames() * 37.0 + i * 173.0, trains.length)
		var sx := clampf(tk.x - q * d, l, r)
		draw_line(Vector2(sx, -4 - i * 2), Vector2(clampf(sx - 60 * d, l, r), -4 - i * 2), Color(1.0, 0.8, 0.45, 0.5), 1.5)
	# halo des phares
	if tk.x > l and tk.x < r:
		var hx: float = tk.x
		var lit := Color(1.0, 0.93, 0.7, 0.55)
		var e := clampf(hx + 210.0 * d, l, r)
		draw_polygon(PackedVector2Array([Vector2(hx - 4 * d, -58), Vector2(e, -84), Vector2(e, 6), Vector2(hx - 4 * d, -40)]),
			PackedColorArray([lit, Color(lit, 0.0), Color(lit, 0.0), lit]))


## Une voiture, coupée aux bouches du tunnel
func _piece(tx: Texture2D, x: float, w: float, h: float, flip: bool, l: float, r: float, a: float) -> void:
	var x0 := maxf(x, l)
	var x1 := minf(x + w, r)
	if x1 <= x0:
		return
	var k := tx.get_width() / w
	var s0 := (x0 - x) * k
	var s1 := (x1 - x) * k
	var src := Rect2(s0, 0, s1 - s0, tx.get_height())
	if flip:
		# image retournée : la fenêtre lue l'est aussi
		draw_set_transform(Vector2(x0 + x1, 0), 0.0, Vector2(-1, 1))
		src = Rect2(tx.get_width() - s1, 0, s1 - s0, tx.get_height())
	draw_texture_rect_region(tx, Rect2(x0, -h, x1 - x0, h), src, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
