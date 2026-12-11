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
var vel := Vector2.ZERO      # braises : vitesse (x au sol, y = vitesse verticale)
var size := 20.0             # rayon / hauteur de base des effets du super aérien de Gravel
var delay := 0               # images avant d'apparaître (anneaux en cascade)
var sheet := {}              # kind "sheet" : planche d'effet (feu, explosion) jouée en additif
var tex: Texture2D
var height := 100.0          # hauteur de l'effet en pixels de jeu
var flip := false


func _ready() -> void:
	ang = randf() * TAU
	life_max = life


func _physics_process(_d: float) -> void:
	if delay > 0:
		delay -= 1
		visible = false
		return
	visible = true
	life -= 1
	if kind == "text":
		gz += 0.6
	elif kind == "ember":
		position.x += vel.x
		gz = maxf(0.0, gz + vel.y)
		vel.y -= 0.16
		vel.x *= 0.97
	elif kind == "smoke":
		gz += 0.45
		position.x += vel.x
	if life <= 0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := 1.0 - float(life) / life_max
	var c := Vector2(0, -gz)
	match kind:
		"sheet":
			# planche tirée d'une vidéo sur fond noir : en mode additif le noir disparaît, le feu éclaire
			var n: int = sheet.frames
			var i := mini(int((life_max - life) * sheet.fps / 60.0), n - 1)
			var w: float = sheet.w
			var h: float = sheet.h
			var src := Rect2((i % int(sheet.cols)) * w, (i / int(sheet.cols)) * h, w, h)
			var k := height / h
			var ax: float = sheet.ax
			if flip:
				ax = 1.0 - ax
			var dst := Rect2(-w * k * ax, -h * k, w * k, h * k)
			if flip:
				dst = Rect2(dst.position.x + dst.size.x, dst.position.y, -dst.size.x, dst.size.y)
			draw_texture_rect_region(tex, dst, src)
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


		# ---------------- super aérien de Gravel (Largage) ----------------
		"flash":
			# éclair blanc de l'impact, bordé d'orange
			var e := 1.0 - pow(1.0 - t, 3.0)
			_ellipse(c, size * (0.4 + 1.1 * e) * 1.25, size * (0.4 + 1.1 * e) * 0.55, Color(1.0, 0.55, 0.15, 0.55 * (1 - t)))
			_ellipse(c, size * (0.3 + 0.9 * e), size * (0.3 + 0.9 * e) * 0.45, Color(1, 0.97, 0.85, (1 - t) * (1 - t)))
		"blast":
			# boule de feu : fumée sombre qui gonfle, flammes orange, cœur jaune-blanc qui s'éteint
			var up := Vector2(0, -t * size * 0.5)
			draw_circle(c + up, size * (0.55 + 0.75 * t), Color(0.12, 0.08, 0.1, 0.55 * (1 - t)))
			draw_circle(c + up * 0.8, size * (0.75 - 0.35 * t), Color(0.95, 0.35, 0.08, 0.9 * (1 - t)))
			draw_circle(c + up * 0.6 + Vector2(size * 0.2 * sin(ang + t * 9.0), 0), size * (0.5 - 0.3 * t), Color(1.0, 0.68, 0.15, 0.95 * (1 - t)))
			if t < 0.45:
				draw_circle(c + up * 0.5, size * 0.32 * (1 - t * 2), Color(1, 1, 0.85, 1 - t * 2))
		"ring":
			# onde de choc à plat sur le sol
			var e := 1.0 - pow(1.0 - t, 2.5)
			var w := size * (0.15 + e)
			var cc := col
			cc.a = col.a * (1 - t)
			var pts := PackedVector2Array()
			for i in 41:
				var a := TAU * i / 40.0
				pts.append(c + Vector2(cos(a) * w, sin(a) * w * 0.26))
			draw_polyline(pts, cc, maxf(1.0, 5.0 * (1 - t)))
		"pillar":
			# langue de feu qui jaillit du sol : silhouette effilée qui ondule (rouge sombre, orange, cœur jaune)
			var h := size * sin(minf(1.0, t * 1.8) * PI * 0.5) * (1.0 - maxf(0.0, t - 0.5) / 0.5)
			if h > 2.0:
				for layer in 3:
					var wk: float = [1.0, 0.72, 0.38][layer]
					var colr: Color = [Color(0.6, 0.07, 0.04, 0.75), Color(1.0, 0.42, 0.08, 0.95), Color(1.0, 0.9, 0.5, 0.95)][layer]
					colr.a *= 1.0 - t * 0.7
					var hh := h * (1.0 - layer * 0.18)
					var left := PackedVector2Array()
					var right := PackedVector2Array()
					for i in 9:
						var k := i / 8.0
						var w := 11.0 * wk * pow(1.0 - k, 0.75) * (1.0 + 0.25 * sin(ang + k * 5.0 + t * 30.0))
						var sway := sin(ang * 2.0 + k * 3.0 + t * 18.0) * 3.0 * k
						left.append(c + Vector2(sway - w, -hh * k))
						right.append(c + Vector2(sway + w, -hh * k))
					right.reverse()
					draw_colored_polygon(left + right, colr)
				_ellipse(c, 14.0 * (1 - t), 4.0 * (1 - t), Color(1.0, 0.8, 0.4, 0.8 * (1 - t)))
		"ember":
			var ec := Color(1.0, 0.75 - 0.4 * t, 0.2, 1 - t)
			draw_line(c, c - Vector2(vel.x, -vel.y) * 2.2, ec, 2.0)
			draw_circle(c, 1.2, Color(1, 0.95, 0.7, 1 - t))
		"smoke":
			draw_circle(c, size * (0.4 + 0.8 * t), Color(0.16, 0.13, 0.16, 0.5 * (1 - t) * minf(1.0, t * 6.0)))
		"crack":
			# fissures rougeoyantes en étoile, à plat sur le sol
			var grow := minf(1.0, t * 5.0)
			var a := minf(1.0, (1 - t) * 2.5)
			for i in 10:
				var an := ang + i * TAU / 10.0
				var l := size * grow * (0.6 + 0.4 * sin(i * 3.7 + ang))
				var d := Vector2(cos(an), sin(an) * 0.28)
				var mid := c + d * l * 0.5 + Vector2(-d.y, d.x) * 3.0
				draw_polyline(PackedVector2Array([c, mid, c + d * l]), Color(0.1, 0.05, 0.05, 0.8 * a), 3.0)
				draw_polyline(PackedVector2Array([c, mid, c + d * l]), Color(1.0, 0.5, 0.1, 0.85 * a * (1 - t)), 1.0)
		"flare":
			# traînée de comète pendant la chute
			_ellipse(c, size * (1 - t) * 0.55, size * (1 - t), Color(1.0, 0.5 + 0.3 * (1 - t), 0.1, 0.7 * (1 - t)))
			_ellipse(c, size * (1 - t) * 0.25, size * (1 - t) * 0.6, Color(1, 0.95, 0.75, 0.8 * (1 - t)))


func _ellipse(p: Vector2, rx: float, ry: float, col_: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col_)
