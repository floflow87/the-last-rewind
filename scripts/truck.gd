class_name Truck
extends Node2D
## Le camion lance-roquettes de l'Ultra de Walker (images : tools/build_ultras.py). Il arrive de la gauche en roulant,
## pile, le chauffeur sort le buste et donne l'ordre, la rampe se lève, trois salves partent, puis il repart en marche arrière.

const T_STOP := 52               # fin du freinage
const T_SIGNAL := 58             # le chauffeur lève le poing
const T_RAMP := [62, 86]         # la rampe se lève
const T_FIRE := [94, 108, 122]   # il tend le bras, une salve à chaque image
const T_DOWN := 136              # la rampe redescend, le chauffeur se rassoit
const T_BACK := 150              # marche arrière
const T_END := 199               # il est sorti de l'écran
const RAMP_UP := 0.42            # inclinaison de la rampe (radians)

static var _m := {}
static var _tex := {}

var t := 0
var gy := 0.0
var x0 := 0.0                    # hors de l'écran, à gauche
var x1 := 0.0                    # là où il s'arrête
var roll := 0.0
var ramp := 0.0
var pose := 0
var nose := 0.0                  # tangage : il pique du nez au freinage, recule sous le tir
var kick := 0.0
var blaze := 0                   # flamme arrière des roquettes


static func spawn(from_x: float, stop_x: float, y: float) -> Truck:
	if _m.is_empty():
		_m = G.load_json("res://assets/fx/camion.json")
		for n in ["corps0", "corps1", "corps2", "rampe", "roue_ar", "roue_av"]:
			_tex[n] = load("res://assets/fx/camion_%s.png" % n)
	var c := Truck.new()
	c.x0 = from_x
	c.x1 = stop_x
	c.gy = y
	c.position = Vector2(from_x, y)
	return c


func _physics_process(_d: float) -> void:
	t += 1
	var px := position.x
	if t <= T_STOP:
		var k := t / float(T_STOP)
		position.x = lerpf(x0, x1, 1.0 - (1.0 - k) * (1.0 - k))
	elif t > T_BACK:
		var s := t - T_BACK
		position.x = x1 - 0.22 * s * s
		if position.x < x0 - 10.0:
			queue_free()
			return
	var dx := position.x - px
	roll += dx / float(_m.rayon)
	# tangage amorti
	if t == T_STOP - 4:
		nose = 0.030
	if t > T_STOP - 4:
		nose = lerpf(nose, 0.0, 0.12)
	kick = lerpf(kick, 0.0, 0.16)
	blaze = maxi(0, blaze - 1)
	ramp = RAMP_UP * smoothstep(float(T_RAMP[0]), float(T_RAMP[1]), float(t)) * (1.0 - smoothstep(float(T_DOWN), float(T_BACK), float(t)))
	pose = 0 if t < T_SIGNAL or t >= T_DOWN else (1 if t < T_FIRE[0] - 4 else 2)
	if t in T_FIRE:
		_fire()
	var g: Node2D = G.game
	if absf(dx) > 0.6 and t % 2 == 0:
		# poussière sous les pneus, fumée de l'échappement
		for w in _m.roues:
			var sm: Fx = g._fx("smoke", position.x + float(w[1]) - signf(dx) * 14.0, gy + 1, randf_range(0, 5), randi_range(22, 38))
			sm.size = randf_range(6, 12) * clampf(absf(dx) / 5.0, 0.5, 1.2)
			sm.vel = Vector2(-dx * 0.12, 0.1)
	if t % 7 == 0:
		var ex: Fx = g._fx("smoke", position.x + float(_m.pot[0]), gy, -float(_m.pot[1]), randi_range(24, 36))
		ex.size = randf_range(5, 8)
		ex.vel = Vector2(-0.4, 0.7)
	if t == 1 or t == T_BACK:
		Audio.cue("metal", -8.0)
	if t == T_STOP - 2:
		Audio.cue("slide", -3.0)
		G.shake = maxf(G.shake, 4.0)
	if t == T_RAMP[0] or t == T_RAMP[1]:
		Audio.cue("metal", -5.0)
	queue_redraw()


## Un point de la rampe, dans le repère du camion
func _on_ramp(p: Array) -> Vector2:
	var pv := Vector2(_m.pivot[0], _m.pivot[1])
	return pv + (Vector2(p[0], p[1]) - pv).rotated(-ramp)


func _fire() -> void:
	var g: Node2D = G.game
	var m := position + _on_ramp(_m.bouche)
	var b := position + _on_ramp(_m.culasse)
	kick = 1.0
	nose = -0.016
	G.shake = maxf(G.shake, 7.0)
	Audio.cue("shotgun", 0.0)
	for k in 2:
		var v := Vector2(cos(ramp), sin(ramp)) * 13.0
		var ms: Fx = g._missile(m.x - 26.0 + k * 10.0, gy + 1.0, gy - m.y + (k - 0.5) * 15.0, v, 60, 15.0)
		ms.delay = k * 5
	blaze = 11
	for k in 20:
		# souffle arrière : panache de fumée dans l'axe de la rampe, il roule au sol derrière le camion
		var a := ramp + randf_range(-0.3, 0.3)
		var sp := randf_range(1.0, 7.0)
		var sm: Fx = g._fx("plume", b.x - 10.0, gy + 1.0, gy - b.y, randi_range(34, 70))
		sm.size = randf_range(10, 22)
		sm.vel = Vector2(-cos(a) * sp, -sin(a) * sp)
		sm.delay = randi_range(0, 5)


func _draw() -> void:
	if _m.is_empty():
		return
	var k := 1.0 / float(_m.res)
	var sc := Vector2(k, k)
	# ombre au sol
	draw_set_transform(Vector2(0, 1), 0.0, Vector2(1.0, 0.055))
	draw_circle(Vector2.ZERO, 168.0, Color(0, 0, 0, 0.42))
	# caisse : elle tangue autour des essieux, les roues restent au sol
	var bounce := sin(t * 1.3) * (0.5 if t < T_STOP or t > T_BACK else 0.25)
	var body := Transform2D(nose, Vector2(-kick * 3.0, bounce - 27.0)) * Transform2D(0.0, Vector2(0, 27.0))
	draw_set_transform_matrix(body)
	draw_texture_rect(_tex["corps%d" % pose], Rect2(Vector2(_m.corps[0], _m.corps[1]), _tex["corps%d" % pose].get_size() * k), false)
	for w in _m.roues:
		var tx: Texture2D = _tex[w[0]]
		draw_set_transform(Vector2(w[1], w[2]), roll, sc)
		draw_texture(tx, -tx.get_size() * 0.5)
	draw_set_transform_matrix(body)
	if ramp > 0.02:
		# vérin
		var a := Vector2(_m.verin[0], _m.verin[1])
		var b := _on_ramp(_m.verin_bras)
		draw_line(a, b, Color(0.07, 0.04, 0.06), 7.0)
		draw_line(a, a.lerp(b, 0.55), Color(0.42, 0.38, 0.2), 4.6)
		draw_line(a.lerp(b, 0.5), b, Color(0.72, 0.72, 0.76), 2.6)
	var pv := Vector2(_m.pivot[0], _m.pivot[1])
	draw_set_transform_matrix(body * Transform2D(-ramp, pv - Vector2(cos(ramp), -sin(ramp)) * kick * 5.0))
	draw_texture_rect(_tex.rampe, Rect2(Vector2(_m.rampe[0], _m.rampe[1]) - pv, _tex.rampe.get_size() * k), false)
	if blaze > 0:
		# flamme arrière, effilée, dans l'axe des tubes
		var o := Vector2(_m.culasse[0], _m.culasse[1]) - pv + Vector2(4, 0)
		var f := blaze / 11.0
		for q in [[1.0, 15.0, Color(1.0, 0.36, 0.06)], [0.74, 10.5, Color(1.0, 0.72, 0.16)], [0.45, 6.0, Color(1.0, 0.97, 0.82)]]:
			var ln: float = q[0] * (78.0 if t % 2 else 66.0) * f
			var w: float = q[1] * (0.5 + 0.5 * f)
			draw_colored_polygon(PackedVector2Array([o + Vector2(0, -w * 0.7), o + Vector2(-ln * 0.3, -w), o + Vector2(-ln * 0.62, -w * 0.5),
				o + Vector2(-ln, 0), o + Vector2(-ln * 0.62, w * 0.5), o + Vector2(-ln * 0.3, w), o + Vector2(0, w * 0.7)]), q[2])
