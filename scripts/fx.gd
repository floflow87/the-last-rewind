class_name Fx
extends Node2D
## Effets : étincelles d'impact, poussière, texte flottant, onde de choc

var kind := "spark"
var gz := 0.0
var life := 10
var life_max := 10
var big := false
var txt := ""
var col := Color.WHITE
var ang := 0.0


func _ready() -> void:
	ang = randf() * TAU
	life_max = life


func _physics_process(_d: float) -> void:
	life -= 1
	if kind == "text":
		gz += 0.6
	if life <= 0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := 1.0 - float(life) / life_max
	var c := Vector2(0, -gz)
	match kind:
		"spark":
			var r := (30.0 if big else 18.0) * (0.35 + t)
			if t < 0.3:
				draw_circle(c, (12.0 if big else 7.0) * (1.0 - t), Color(1, 1, 1, 1 - t))
			var sc := G.C_LUEUR if big else Color.WHITE
			sc.a = 1.0 - t
			for i in 6:
				var a := ang + i * TAU / 6
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * r * 0.4, c + d * r, sc, 3.0 if big else 2.0)
		"text":
			var a := minf(1.0, life / 15.0)
			var f := ThemeDB.fallback_font
			draw_string(f, c + Vector2(-59, 1), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 10, Color(0, 0, 0, a))
			draw_string(f, c + Vector2(-60, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 120, 10, Color(col, a))
		"dust":
			var w := 8.0 + t * 18.0
			_ellipse(Vector2(0, -t * 3), w, 3 + t * 2, Color(0.85, 0.78, 0.68, 0.5 * (1 - t)))
		"wave":
			var w := 20.0 + t * 90.0
			var cc := G.C_STATIQUE
			cc.a = 0.8 * (1 - t)
			var pts := PackedVector2Array()
			for i in 33:
				var a := TAU * i / 32.0
				pts.append(Vector2(cos(a) * w, sin(a) * w * 0.22))
			draw_polyline(pts, cc, 3.0)


func _ellipse(p: Vector2, rx: float, ry: float, col_: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col_)
