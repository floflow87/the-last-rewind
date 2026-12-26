class_name StrikeTrail
## Traînées claires des frappes, là où la planche du héros n'en porte pas (données : assets/fx/strike_trails.json,
## fabriquées par tools/build_strike_trails.py). Cœur blanc, bord à la couleur du héros, elles s'effacent en LIFE images.

const LIFE := 11.0
const COL := {"gravel": Color(1.0, 0.72, 0.3), "wu": Color(0.8, 0.68, 1.0), "flic": Color(0.4, 0.86, 1.0), "meca": Color(1.0, 0.66, 0.35),
	"barbare": Color(0.66, 0.88, 1.0), "marius": Color(1.0, 0.8, 0.3), "muet": Color(0.86, 0.86, 0.86)}
static var _data := {}


static func _of(p) -> Array:
	if p.state != G.ST.ATTACK or p.move == null or p.move.weapon == "bar" or p.ultra_anim != "":
		return []
	var t: int = p.mframe - p.move.startup
	if t < 0 or t > LIFE:
		return []
	if _data.is_empty():
		_data = G.load_json("res://assets/fx/strike_trails.json")
	return _data.get(p.hero_id, {}).get(p.move.anim, [])


## behind = la passe sous le corps (coups droits), sinon la passe par-dessus (balayages, éclat au bout du poing)
static func draw(p, behind: bool) -> void:
	var d := _of(p)
	if d.is_empty():
		return
	var t := float(p.mframe - p.move.startup)
	var f := clampf(1.0 - maxf(0.0, t - 2.0) / (LIFE - 2.0), 0.0, 1.0)
	var col: Color = COL.get(p.hero_id, Color.WHITE)
	if d[0] == "T":
		_thrust(p, Vector2(d[1], -d[2]), d[3], d[4], f, col, behind)
	elif not behind:
		_swing(p, d, clampf((t + 3.0) / 4.0, 0.25, 1.0), f, col)


static func _thrust(p, tip: Vector2, ln: float, wd: float, f: float, col: Color, behind: bool) -> void:
	if behind:
		# trois traits effilés derrière le bras, le plus gros au milieu
		for i in 3:
			var w: float = wd * [1.0, 0.42, 0.42][i] * (0.35 + 0.65 * f)
			var y: float = [0.0, -0.62, 0.66][i] * wd
			var l: float = ln * [1.0, 0.72, 0.6][i]
			var a := tip + Vector2([2.0, -8.0, -12.0][i], y)
			_spike(p, a, l, w, Color(col, 0.75 * f), Color(col, 0.0))
			_spike(p, a, l * 0.8, w * 0.5, Color(1, 1, 1, 0.95 * f), Color(1, 1, 1, 0.0))
		return
	# l'air fendu devant le poing : un croissant qui s'élargit
	var r := wd * (0.75 + 0.8 * (1.0 - f))
	_crescent(p, tip - Vector2(r * 0.55, 0), r, r, -62.0, 62.0, wd * 0.34 * f, Color(col, 0.9 * f), 0.5)
	_crescent(p, tip - Vector2(r * 0.55, 0), r, r, -48.0, 48.0, wd * 0.18 * f, Color(1, 1, 1, f), 0.5)


static func _spike(p, a: Vector2, l: float, w: float, c0: Color, c1: Color) -> void:
	p.draw_polygon(PackedVector2Array([a + Vector2(0, 0), a + Vector2(-w * 0.8, -w * 0.5), a + Vector2(-l, 0), a + Vector2(-w * 0.8, w * 0.5)]), PackedColorArray([c0, c0, c1, c0]))


static func _swing(p, d: Array, k: float, f: float, col: Color) -> void:
	var c := Vector2(d[1], -d[2])
	var r: float = d[3]
	var ky: float = d[7]
	var a1 := lerpf(d[4], d[5], k)
	var a0 := lerpf(d[4], a1, 1.0 - f) if k >= 1.0 else float(d[4])
	if absf(a1 - a0) < 4.0:
		return
	_crescent(p, c, r, r * ky, a0, a1, d[6] * (0.4 + 0.6 * f), Color(col, 0.8 * f), 1.0)
	_crescent(p, c, r - 1.0, (r - 1.0) * ky, lerpf(a0, a1, 0.12), a1, d[6] * 0.55 * (0.4 + 0.6 * f), Color(1, 1, 1, 0.95 * f), 1.0)


## croissant entre deux angles : pointu au départ, le plus épais vers "peak" (1 = juste avant la fin), l'épaisseur va vers l'intérieur
static func _crescent(p, c: Vector2, rx: float, ry: float, a0: float, a1: float, w: float, col: Color, peak: float) -> void:
	if w < 0.3:
		return
	var n := 18
	var prev_o := Vector2.ZERO
	var prev_i := Vector2.ZERO
	var prev_c := col
	for i in n + 1:
		var u := float(i) / n
		var a := deg_to_rad(lerpf(a0, a1, u))
		var th := w * (sin(PI * u) if peak < 1.0 else minf(pow(u, 0.8) * 1.15, (1.0 - u) * 7.0 + 0.12))
		var dv := Vector2(cos(a), -sin(a))
		var o := c + Vector2(dv.x * rx, dv.y * ry)
		var q := c + Vector2(dv.x * (rx - th), dv.y * (ry - th * maxf(0.5, ry / rx)))
		var cc := Color(col, col.a * (1.0 if peak < 1.0 else minf(1.0, 0.15 + u * 1.3)))
		if i > 0 and (o - q).length() + (prev_o - prev_i).length() > 0.2:
			for tri in [[prev_o, o, q, prev_c, cc, cc], [prev_o, q, prev_i, prev_c, cc, prev_c]]:
				if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > 0.02:
					p.draw_primitive(PackedVector2Array([tri[0], tri[1], tri[2]]), PackedColorArray([tri[3], tri[4], tri[5]]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]))
		prev_o = o
		prev_i = q
		prev_c = cc
