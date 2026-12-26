class_name Fx
extends Node2D
## Effets : étincelles d'impact, poussière, texte flottant, onde de choc

var kind := "spark"
var gz := 0.0
var life := 10
var life_max := 10
var big := false
var fs := 19                     # taille des grandes annonces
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
var gold := false            # variante dorée (supers de Wu)
var violet := false          # variante violette (sorts de Wu)
var blue := false            # variante bleue (Kade-Cop)
var dir := 1.0               # sens (poings fantômes, dragon)
var follow: Node2D = null    # éclat d'impact : reste collé à l'ennemi touché (même projeté)
var follow_dx := 0.0
var follow_dz := 0.0         # hauteur de l'éclat au-dessus des pieds de l'ennemi
var dy := 0.0                # planche : décalage vertical du dessin (sans changer l'ordre de profondeur)
var loop := false            # planche jouée en boucle sur toute la vie (feu au sol), fondu à la fin
var fly := false             # planche qui vole (missile) : boucle, monte/descend avec vel.y, tournée dans le sens du vol
var launch_at := 0           # planche : la vitesse ne s'applique qu'à partir de cette image (dragon qui se déploie)
var travel := 0.0            # distance parcourue sur la durée de vie (sorts chargés qui filent)
var hold_a := -1             # planche : une fois l'image hold_b atteinte, va-et-vient entre hold_a et hold_b
var hold_b := -1             # (dragon de Bu : le corps formé ondule pendant qu'il traverse l'écran)
var lock_y := 0.0            # planche avec "exits" : part de l'ondulation verticale annulée au point de sortie (poing de Bu)


# ---- "wyrm" : le dragon entier de Bu (tête + corps en ruban + queue), courbé le long du trajet de la tête
static var _wy_head: Texture2D = null
static var _wy_body: Texture2D = null
var wy_len := 330.0          # longueur du corps (unités de jeu)
var wy_amp := 16.0           # ampleur de l'ondulation
var wy_speed := 10.0
var wy_phase := 0.0
var wy_d := 0.0              # distance parcourue par la tête depuis le poing


## Hauteur du trajet (y écran, vers le bas) à la distance d du poing
func _wy_y(d: float) -> float:
	return -sin(d * 0.024 + wy_phase) * wy_amp * smoothstep(0.0, 150.0, d)      # départ sans à-coup : le ruban ne se plie jamais


func _draw_wyrm() -> void:
	if _wy_head == null:
		_wy_head = load("res://assets/fx/wu_wyrm_head.png")
		_wy_body = load("res://assets/fx/wu_wyrm_body.png")
	var k := height / 190.0
	draw_set_transform(Vector2(0, -gz), 0.0, Vector2(dir, 1.0))
	# corps : du poing (ou du bout de la queue) jusqu'au cou ; il sort de la main en s'élargissant, jamais coupé net
	var half := 64.0 * k * 1.02
	var d0 := maxf(0.0, wy_d - wy_len * k)
	var neck := wy_d + 16.0 * k * smoothstep(20.0, 80.0, wy_d)      # le cou passe sous la crinière
	var span := neck - d0
	if span > 4.0:
		var n := maxi(2, int(ceil(span / 9.0)))
		var prev: Array = []
		for i in n + 1:
			var d := d0 + span * i / n
			var tan := Vector2(2.0, _wy_y(d + 1.0) - _wy_y(d - 1.0)).normalized()
			var nor := Vector2(-tan.y, tan.x)
			var open_ := smoothstep(-14.0, 46.0, d) if d0 <= 0.0 else 1.0
			var u := (neck - d) / (wy_len * k + 16.0 * k)
			var c := Vector2(d, _wy_y(d))
			var row := [c - nor * half * 0.56 * 2.0 * open_, c + nor * half * 0.44 * 2.0 * open_, u, Color(1, 1, 1, clampf(open_ * 1.4, 0.0, 1.0) * smoothstep(0.0, 24.0 * k, neck - d))]      # la nuque se fond dans la crinière
			if not prev.is_empty():
				# deux triangles directs : aucun morceau ne saute, même dans un virage serré
				draw_primitive(PackedVector2Array([prev[0], row[0], row[1]]), PackedColorArray([prev[3], row[3], row[3]]),
					PackedVector2Array([Vector2(prev[2], 0), Vector2(row[2], 0), Vector2(row[2], 1)]), _wy_body)
				draw_primitive(PackedVector2Array([prev[0], row[1], prev[1]]), PackedColorArray([prev[3], row[3], prev[3]]),
					PackedVector2Array([Vector2(prev[2], 0), Vector2(row[2], 1), Vector2(prev[2], 1)]), _wy_body)
			prev = row
	# tête : posée sur le cou, inclinée dans le sens du trajet
	var hk := 0.64 * k * lerpf(0.35, 1.0, smoothstep(0.0, 60.0, wy_d))
	var a := atan2(_wy_y(wy_d + 8.0) - _wy_y(wy_d - 24.0), 32.0)
	draw_set_transform(Vector2(wy_d * dir, _wy_y(wy_d) - gz), a * dir, Vector2(dir * hk, hk))
	draw_texture(_wy_head, Vector2(-62, -129))
	draw_set_transform(Vector2.ZERO)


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
	elif kind == "wyrm":
		# il jaillit, se déroule tout entier depuis le poing, puis file : la queue sort de l'écran en dernier
		wy_d += wy_speed * lerpf(0.75, 1.35, clampf(float(life_max - life) / 50.0, 0.0, 1.0))
		if int(wy_d) % 3 == 0 and G.game != null:
			var em: Fx = G.game._fx("ember", position.x + dir * (wy_d - randf_range(0.0, 160.0)), position.y, gz + randf_range(-24.0, 24.0), randi_range(16, 28))
			em.vel = Vector2(dir * randf_range(-1.0, 2.0), randf_range(-0.6, 1.4))
			em.gold = true
	elif kind == "sheet":
		if life_max - life >= launch_at:
			position.x += vel.x
		if fly:
			gz += vel.y
			if life % 2 == 0 and G.game != null:
				var dv := Vector2(vel.x, vel.y).normalized()
				var back: float = height * float(sheet.w) / float(sheet.h) * 0.45
				var sm: Fx = G.game._fx("smoke", position.x - dv.x * back, position.y - 2, gz - dv.y * back, 40)
				sm.size = height * 0.28
		if is_instance_valid(follow):
			position = Vector2(roundf(follow.gx + follow_dx), roundf(follow.gy) + 3)
			dy = height * 0.5 - follow.gz - follow_dz
	elif kind == "ember":
		position.x += vel.x
		gz = maxf(0.0, gz + vel.y)
		vel.y -= 0.16
		vel.x *= 0.97
	elif kind == "sand":
		# nuage de sable : avance, monte un peu, ralentit
		position.x += vel.x
		gz = maxf(0.0, gz + vel.y)
		vel *= 0.975
	elif kind == "missile":
		position.x += vel.x
		gz += vel.y
		if life % 2 == 0 and G.game != null:
			var sm: Fx = G.game._fx("smoke", position.x - vel.x * 2.0, position.y - 2, gz - vel.y * 2.0, 34)
			sm.size = 9.0 * size / 20.0
	elif kind == "plume":
		position.x += vel.x
		gz += vel.y + 0.3
		vel *= 0.93
	elif kind == "smoke":
		gz += 0.45
		position.x += vel.x
	elif kind == "mote":
		position.x += vel.x
		gz += vel.y
	if life <= 0:
		queue_free()
	queue_redraw()


## Plongeon dans l'eau du port : éclair blanc, colonne d'eau qui jaillit puis s'effondre, couronne de gouttes
## qui retombent, écume, ronds qui s'élargissent et bulles qui remontent. size = largeur du trou.
func _draw_splash(t: float) -> void:
	var f := float(life_max - life)
	var s := size / 30.0
	var white := Color(0.95, 1.0, 1.0)
	var aqua := Color(0.55, 0.85, 0.95)
	# ronds dans l'eau (trois, en cascade)
	for j in 3:
		var rt := clampf(t * 1.4 - j * 0.18, 0.0, 1.0)
		if rt > 0.0 and rt < 1.0:
			_ring(Vector2.ZERO, (8.0 + rt * 46.0) * s, (2.6 + rt * 13.0) * s, Color(0.75, 0.95, 1.0, 0.7 * (1.0 - rt)))
	# écume au ras de l'eau
	if t < 0.75:
		var fa := 1.0 - t / 0.75
		_ellipse(Vector2.ZERO, (10.0 + t * 30.0) * s, (3.0 + t * 6.0) * s, Color(0.85, 0.97, 1.0, 0.55 * fa))
		for k in 10:
			var a := ang + k * TAU / 10.0
			var r := (9.0 + t * 26.0 + sin(k * 3.1) * 3.0) * s
			draw_circle(Vector2(cos(a) * r, sin(a) * r * 0.28), (2.2 - t * 1.6) * s + 0.6, Color(white, 0.8 * fa))
	# éclair blanc à l'impact
	if t < 0.12:
		_ellipse(Vector2(0, -2), 16.0 * s, 6.0 * s, Color(1, 1, 1, 0.9 * (1.0 - t / 0.12)))
	# gerbe : un éventail de jets irréguliers (plus large en haut) qui jaillit puis retombe en pluie
	var ch: float = 0.0
	if t < 0.2:
		ch = sin(t / 0.2 * PI * 0.5) * 44.0 * s
	elif t < 0.5:
		ch = 44.0 * s * (1.0 - (t - 0.2) / 0.3)
	if ch > 2.0:
		var fade := 1.0 if t < 0.3 else 1.0 - (t - 0.3) / 0.2
		for j in 7:
			var u := (j - 3) / 3.0                       # -1 .. 1 : jets penchés vers l'extérieur
			var hj := ch * (1.0 - absf(u) * 0.35) * (0.85 + 0.3 * absf(sin(ang * 5.0 + j * 1.7)))
			var tip := Vector2(u * 16.0 * s + sin(f * 0.3 + j) * 1.5, -hj)
			var base := Vector2(u * 5.0 * s, 0)
			var w0 := (3.2 - absf(u) * 1.2) * s
			var pts := PackedVector2Array([base + Vector2(-w0, 0), tip + Vector2(-w0 * 0.5, 0), tip + Vector2(w0 * 0.5, 0), base + Vector2(w0, 0)])
			draw_colored_polygon(pts, Color(aqua, 0.55 * fade))
			draw_line(base, tip, Color(white, 0.7 * fade), 1.0)
			# le bout du jet éclate en gouttelettes
			for q in 4:
				var o := Vector2(sin(j * 3.0 + q * 2.1) * 3.0, cos(j * 1.3 + q * 1.7) * 2.5 - q * 1.2) * s
				draw_rect(Rect2((tip + o).round(), Vector2(1, 1)), Color(white, 0.9 * fade))
	# couronne de gouttes : partent en éventail et retombent (gravité)
	for k in 26:
		var a := ang * 7.0 + k * 2.399
		var spread := cos(a)
		var vx := spread * (1.1 + fmod(k * 0.37, 1.0) * 1.6) * s
		var vy := (2.6 + fmod(k * 0.61, 1.0) * 2.6) * s
		var y := vy * f - 0.11 * f * f
		if y < 0.0 and f > 4.0:
			continue
		var p := Vector2(vx * f, -y + sin(a) * 3.0 * s)
		var col := white if k % 3 == 0 else aqua
		draw_rect(Rect2(p.round(), Vector2(1, 2 if vy * 1.0 - 0.22 * f > 0 else 1)), Color(col, 0.95))
	# bulles qui remontent ensuite
	if t > 0.35:
		for k in 6:
			var bt := fmod((t - 0.35) * 2.2 + k * 0.21, 1.0)
			var bx := sin(k * 2.7 + f * 0.08) * 7.0 * s
			draw_arc(Vector2(bx, -1.0 - bt * 2.0), 0.8 + bt * 1.2, 0, TAU, 8, Color(white, 0.7 * (1.0 - bt)), 1.0)


func _ring(c0: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 29:
		var a := TAU * i / 28.0
		pts.append(c0 + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, 1.0)


func _draw() -> void:
	var t := 1.0 - float(life) / life_max
	var c := Vector2(0, -gz)
	match kind:
		"wyrm":
			_draw_wyrm()
		"sheet":
			# planche tirée d'une vidéo sur fond noir : en mode additif le noir disparaît, le feu éclaire
			var n: int = sheet.frames
			var i := mini(int((life_max - life) * sheet.fps / 60.0), n - 1)
			if fly or loop:
				i = int((life_max - life) * sheet.fps / 60.0) % n
			var fi := int((life_max - life) * sheet.fps / 60.0)
			var head_dx := 0.0
			if hold_b >= 0 and fi > hold_b:
				var span: int = maxi(1, hold_b - hold_a)
				var p: int = (fi - hold_b) % (2 * span)
				i = hold_b - p if p <= span else hold_a + (p - span)
				modulate.a = clampf(life / 18.0, 0.0, 1.0)
				if sheet.has("heads"):
					# la tête reste sur sa trajectoire : seul le corps ondule
					head_dx = float(sheet.heads[i]) - float(sheet.heads[hold_b])
			if loop:
				modulate.a = clampf(life / 14.0, 0.0, 1.0) * clampf((life_max - life) / 6.0, 0.0, 1.0)
			var w: float = sheet.w
			var h: float = sheet.h
			var src := Rect2((i % int(sheet.cols)) * w, (i / int(sheet.cols)) * h, w, h)
			# cadre agrandi autour du dessin (rien ne touche le bord) : l'échelle vient de la hauteur d'origine
			var k := height / float(sheet.get("ref_h", h)) * float(sheet.get("boost", 1.0))
			var ax: float = sheet.ax
			if flip:
				ax = 1.0 - ax
			var lift := 0.0
			if lock_y > 0.0 and sheet.has("exits") and hold_b >= 0:
				lift = (float(sheet.exits[hold_b]) - float(sheet.exits[i])) * k * lock_y
			var dst := Rect2(-w * k * ax - head_dx * k * (-1.0 if flip else 1.0), -h * k + float(sheet.get("pad", 0.0)) * k + dy + lift, w * k, h * k)
			if fly:
				# missile : centré sur sa position en vol, pointe dans le sens de la vitesse
				draw_set_transform(Vector2(0, -gz), atan2(-vel.y, vel.x))
				dst = Rect2(-w * k * 0.5, -h * k * 0.5, w * k, h * k)
			if flip:
				# largeur négative = miroir SUR PLACE (Godot ne décale pas le rectangle)
				dst = Rect2(dst.position.x, dst.position.y, -dst.size.x, dst.size.y)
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
			if G.flip < 0.0:
				draw_set_transform(Vector2(0, c.y * 2.0), 0.0, Vector2(1, -1))      # écran renversé : le texte reste lisible
			if big:
				# annonce grave (vie perdue) : grande, claire et cernée de noir
				draw_string_outline(f, c + Vector2(-300, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 600, fs, 6 if fs > 15 else 4, Color(0.05, 0.02, 0.04, a))
				draw_string(f, c + Vector2(-300, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 600, fs, Color(col.lightened(0.25), a))
				return
			draw_string(f, c + Vector2(-129, 1), txt, HORIZONTAL_ALIGNMENT_CENTER, 260, 10, Color(0, 0, 0, a))
			draw_string(f, c + Vector2(-130, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 260, 10, Color(col, a))
		"splash":
			_draw_splash(t)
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
			var fc := Color(0.65, 0.3, 1.0) if violet else (Color(1.0, 0.82, 0.3) if gold else Color(1.0, 0.55, 0.15))
			_ellipse(c, size * (0.4 + 1.1 * e) * 1.25, size * (0.4 + 1.1 * e) * 0.55, fc * Color(1, 1, 1, 0.55 * (1 - t)))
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
					var colr: Color = ([Color(0.35, 0.05, 0.6, 0.75), Color(0.68, 0.3, 1.0, 0.95), Color(0.95, 0.85, 1.0, 0.95)] if violet else [Color(0.6, 0.07, 0.04, 0.75), Color(1.0, 0.42, 0.08, 0.95), Color(1.0, 0.9, 0.5, 0.95)])[layer]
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
				_ellipse(c, 14.0 * (1 - t), 4.0 * (1 - t), (Color(0.85, 0.6, 1.0) if violet else Color(1.0, 0.8, 0.4)) * Color(1, 1, 1, 0.8 * (1 - t)))
		"ember":
			var ec := Color(0.5 + 0.3 * t, 0.8 - 0.2 * t, 1.0, 1 - t) if blue else (Color(1.0, 0.92 - 0.25 * t, 0.45, 1 - t) if gold else Color(1.0, 0.75 - 0.4 * t, 0.2, 1 - t))
			if violet:
				ec = Color(0.8 - 0.2 * t, 0.45, 1.0, 1 - t)
			draw_line(c, c - Vector2(vel.x, -vel.y) * 2.2, ec, 2.0)
			draw_circle(c, 1.2, Color(1, 0.95, 0.7, 1 - t))
		"smoke":
			draw_circle(c, size * (0.4 + 0.8 * t), Color(0.16, 0.13, 0.16, 0.5 * (1 - t) * minf(1.0, t * 6.0)))
		"plume":
			# panache de tir : fumée claire et épaisse, trois boules qui gonflent
			var a := 0.75 * minf(1.0, t * 10.0) * minf(1.0, (1.0 - t) * 2.2)
			var r := size * (0.45 + 0.75 * sqrt(t))
			draw_circle(c + Vector2(-r * 0.45, r * 0.15), r * 0.75, Color(0.50, 0.46, 0.50, a))
			draw_circle(c + Vector2(r * 0.4, r * 0.2), r * 0.7, Color(0.56, 0.52, 0.55, a))
			draw_circle(c + Vector2(0, -r * 0.2), r * 0.9, Color(0.68, 0.64, 0.65, a))
			draw_circle(c + Vector2(-r * 0.1, -r * 0.45), r * 0.5, Color(0.82, 0.78, 0.76, a * 0.8))
		"sand":
			# bouffée de sable opaque à 80 % : trois boules qui gonflent, plus claires en haut
			var a := 0.8 * minf(1.0, t * 8.0) * minf(1.0, (1.0 - t) * 3.0)
			var r := size * (0.55 + 0.6 * t)
			var sc := Color(0.80, 0.62, 0.38, a)
			draw_circle(c + Vector2(-r * 0.45, r * 0.15), r * 0.75, sc)
			draw_circle(c + Vector2(r * 0.45, r * 0.2), r * 0.7, sc)
			draw_circle(c + Vector2(0, -r * 0.2), r, sc)
			draw_circle(c + Vector2(-r * 0.15, -r * 0.45), r * 0.55, Color(0.93, 0.80, 0.58, a * 0.7))
		"missile":
			# missile : corps gris, ogive rouge, flamme et lueur à la queue
			# size = échelle (20 = missile de base)
			var k := size / 20.0
			var dv := Vector2(vel.x, -vel.y).normalized()
			var nn := Vector2(-dv.y, dv.x)
			draw_circle(c - dv * 12.0 * k, (6.0 + randf() * 3.0) * k, Color(1.0, 0.4, 0.1, 0.35))
			draw_colored_polygon(PackedVector2Array([c + dv * 11.0 * k, c + nn * 2.6 * k + dv * 6.0 * k, c + nn * 2.6 * k - dv * 8.0 * k, c - nn * 2.6 * k - dv * 8.0 * k, c - nn * 2.6 * k + dv * 6.0 * k]), Color(0.62, 0.64, 0.6))
			draw_colored_polygon(PackedVector2Array([c - dv * 8.0 * k + nn * 2.6 * k, c - dv * 11.0 * k + nn * 4.5 * k, c - dv * 11.0 * k - nn * 4.5 * k, c - dv * 8.0 * k - nn * 2.6 * k]), Color(0.42, 0.45, 0.4))
			draw_circle(c + dv * 9.0 * k, 2.2 * k, Color(0.85, 0.2, 0.15))
			draw_circle(c - dv * 11.0 * k, (4.0 + randf() * 2.0) * k, Color(1.0, 0.55, 0.15, 0.85))
			draw_circle(c - dv * 10.0 * k, 2.2 * k, Color(1.0, 0.95, 0.7))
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
			if violet:
				# flamme violette (bras de Bu pendant sa rafale) : halo violet, cœur lavande
				_ellipse(c, size * (1 - t) * 0.55, size * (1 - t), Color(0.6, 0.2 + 0.15 * (1 - t), 1.0, 0.6 * (1 - t)))
				_ellipse(c, size * (1 - t) * 0.25, size * (1 - t) * 0.6, Color(0.93, 0.82, 1.0, 0.75 * (1 - t)))
			else:
				_ellipse(c, size * (1 - t) * 0.55, size * (1 - t), Color(1.0, (0.75 if gold else 0.5) + 0.2 * (1 - t), 0.1 + (0.2 if gold else 0.0), 0.7 * (1 - t)))
				_ellipse(c, size * (1 - t) * 0.25, size * (1 - t) * 0.6, Color(1, 0.95, 0.75, 0.8 * (1 - t)))


		# ---------------- supers de Wu ----------------
		"fist":
			# poing fantôme doré : traînée de vitesse terminée par un impact de lumière
			var a := 1.0 - t
			var tip := c + Vector2(dir * size * (0.4 + 0.6 * minf(1.0, t * 3.0)), 0)
			var halo := Color(0.62, 0.25, 1.0) if violet else Color(1.0, 0.78, 0.3)
			var core := Color(0.92, 0.8, 1.0) if violet else Color(1.0, 0.95, 0.7)
			draw_line(tip - Vector2(dir * size, 0), tip, halo * Color(1, 1, 1, 0.4 * a), 11.0)
			draw_line(tip - Vector2(dir * size * 0.7, 0), tip, core * Color(1, 1, 1, 0.8 * a), 3.0)
			draw_circle(tip, 8.0 * a + 2.0, halo * Color(1, 1, 1, 0.75 * a))
			draw_circle(tip, 2.8 * a + 0.8, Color(1, 1, 0.92, a))
		"dragon":
			# dragon d'or qui jaillit du dernier poing : ruban ondulant, tête en avant, s'efface en fin de course
			var grow := 1.0 - pow(1.0 - minf(1.0, t * 1.6), 3.0)
			var fade := clampf((1.0 - t) * 2.5, 0.0, 1.0)
			var n := 28
			var body := PackedVector2Array()
			for i in n + 1:
				var k := float(i) / n
				var x := dir * size * grow * k
				var y := sin(k * 7.0 - t * 22.0) * 16.0 * k - k * 30.0 * grow
				body.append(c + Vector2(x, y))
			for i in n:
				var k := float(i) / n
				var w := 4.0 + 16.0 * k
				draw_line(body[i], body[i + 1], Color(0.95, 0.45, 0.08, 0.5 * fade), w + 8.0)
				if i % 3 == 0:
					var sp := body[i] + Vector2(0, -w * 0.6)
					draw_line(sp, sp + Vector2(-dir * 7.0, -9.0), Color(1.0, 0.85, 0.4, 0.9 * fade), 2.5)
				draw_line(body[i], body[i + 1], Color(1.0, 0.8, 0.25, 0.9 * fade), w)
				draw_line(body[i], body[i + 1], Color(1, 0.98, 0.8, fade), maxf(1.0, w * 0.35))
			var head := body[n]
			draw_circle(head, 19.0, Color(0.95, 0.45, 0.08, 0.6 * fade))
			draw_circle(head, 15.0, Color(1.0, 0.8, 0.25, 0.95 * fade))
			draw_colored_polygon(PackedVector2Array([head + Vector2(dir * 8, -8), head + Vector2(dir * 30, 0), head + Vector2(dir * 8, 9)]), Color(1.0, 0.85, 0.35, fade))
			draw_circle(head + Vector2(dir * 6.0, -5.0), 3.5, Color(1, 1, 0.95, fade))
			for side in [-1.0, 1.0]:
				draw_line(head + Vector2(-dir * 4.0, -10.0 * side), head + Vector2(-dir * 30.0, -22.0 * side - 8.0), Color(1.0, 0.9, 0.5, fade), 3.5)
			# moustaches du dragon
			for sgn in [-1.0, 1.0]:
				draw_line(head + Vector2(dir * 14.0, 4.0 * sgn), head + Vector2(dir * 44.0, 14.0 * sgn + sin(t * 30.0 + sgn) * 6.0), Color(1, 0.95, 0.6, 0.85 * fade), 2.0)
		"rune":
			# cercle de sort violet à plat sur le sol : double anneau, glyphes qui tournent, lueur qui pulse
			var a := minf(1.0, t * 6.0) * minf(1.0, (1.0 - t) * 4.0)
			var r := size * (0.85 + 0.15 * minf(1.0, t * 5.0))
			var rot := ang + t * 6.0
			_ellipse(c, r * 1.05, r * 0.28, Color(0.5, 0.15, 0.9, 0.18 * a))
			for rr in [r, r * 0.72]:
				var pts := PackedVector2Array()
				for i in 41:
					var an := TAU * i / 40.0
					pts.append(c + Vector2(cos(an) * rr, sin(an) * rr * 0.26))
				draw_polyline(pts, Color(0.75, 0.45, 1.0, 0.9 * a), 2.0)
			for i in 8:
				var an := rot + TAU * i / 8.0
				var p := c + Vector2(cos(an) * r * 0.86, sin(an) * r * 0.86 * 0.26)
				var q := Vector2(cos(an + 1.3), sin(an + 1.3) * 0.26) * 5.0
				draw_line(p - q, p + q, Color(0.95, 0.85, 1.0, a), 2.0)
				draw_line(p, p + Vector2(0, -4.0 - 2.0 * sin(t * 20.0 + i)), Color(0.85, 0.6, 1.0, 0.8 * a), 1.5)
			# étoile à 5 branches inscrite
			var star := PackedVector2Array()
			for i in 6:
				var an := -rot * 0.5 + TAU * (i * 2 % 5) / 5.0
				star.append(c + Vector2(cos(an) * r * 0.7, sin(an) * r * 0.7 * 0.26))
			draw_polyline(star, Color(0.8, 0.5, 1.0, 0.7 * a), 1.5)
		# ---------------- coups chargés (sorts) ----------------
		"mote":
			# grain de lumière qui monte autour d'un héros qui charge
			var a := sin(t * PI)
			draw_circle(c, 2.6, Color(col, 0.35 * a))
			draw_circle(c, 1.2, Color(1, 1, 1, 0.9 * a))
		"sandblade":
			# LAME DES DUNES (Sheira) : croissant de sable qui file au ras du sol, sillage de poussière
			var p := c + Vector2(dir * travel * t, 0)
			var a := minf(1.0, (1.0 - t) * 3.0)
			for layer in 3:
				var rr: float = size * (1.0 - layer * 0.16)
				var colr: Color = [Color(0.72, 0.5, 0.25, 0.55), Color(0.95, 0.78, 0.45, 0.85), Color(1.0, 0.96, 0.82, 0.95)][layer]
				colr.a *= a
				var pts := PackedVector2Array()
				for i in 17:
					var an := -PI * 0.5 + PI * i / 16.0
					pts.append(p + Vector2(dir * cos(an) * rr * 0.45, sin(an) * rr - rr * 0.6))
				draw_polyline(pts, colr, 7.0 - layer * 2.0)
			for i in 6:
				var k := float(i) / 6.0
				var q := p - Vector2(dir * (14.0 + k * 50.0), 4.0 + sin(ang + i * 1.7 + t * 20.0) * 6.0)
				draw_circle(q, 5.0 * (1.0 - k), Color(0.85, 0.68, 0.4, 0.35 * a * (1.0 - k)))
		"chi":
			# PAUME DU DRAGON CÉLESTE (Bu) : boule d'énergie dorée qui file, spirale et traînée
			var p := c + Vector2(dir * travel * t, 0)
			var a := minf(1.0, (1.0 - t) * 3.0)
			draw_line(p - Vector2(dir * 46.0, 0), p, Color(1.0, 0.72, 0.2, 0.35 * a), 16.0)
			draw_line(p - Vector2(dir * 30.0, 0), p, Color(1.0, 0.88, 0.45, 0.6 * a), 8.0)
			draw_circle(p, size * 0.62, Color(1.0, 0.7, 0.2, 0.4 * a))
			draw_circle(p, size * 0.42, Color(1.0, 0.86, 0.4, 0.9 * a))
			draw_circle(p, size * 0.22, Color(1, 1, 0.92, a))
			for i in 3:
				var an := ang + t * 26.0 + TAU * i / 3.0
				draw_arc(p, size * 0.8, an, an + 1.4, 8, Color(1.0, 0.9, 0.55, 0.8 * a), 2.0)
		"grenade":
			# MORTIER (Walker) : grenade lancée en cloche jusqu'au point d'impact
			var p := c + Vector2(dir * travel * t, -sin(t * PI) * size)
			draw_circle(p, 3.2, Color(0.22, 0.28, 0.14))
			draw_circle(p + Vector2(-1, -1), 1.2, Color(0.6, 0.7, 0.4))
			if int(t * 20.0) % 2 == 0:
				draw_circle(p + Vector2(0, -4), 1.6, Color(1.0, 0.6, 0.2))
		"orb":
			# orbe de sort violet qui file vers l'avant en laissant une traînée
			var a := 1.0 - t
			var p := c + Vector2(dir * size * t, -sin(t * PI) * 10.0)
			draw_line(p - Vector2(dir * 22.0, 0), p, Color(0.6, 0.25, 1.0, 0.5 * a), 6.0)
			draw_circle(p, 7.0, Color(0.55, 0.2, 1.0, 0.55 * a))
			draw_circle(p, 4.0, Color(0.9, 0.75, 1.0, a))
			draw_circle(p, 1.8, Color(1, 1, 1, a))
		"wings":
			# ailes de phénix : plumes de feu effilées qui rayonnent vers le haut et l'arrière
			var a := 1.0 - t
			for side in [1.0, -1.0]:          # aile du fond puis aile de devant
				var reach: float = size * (0.75 if side > 0 else 1.0)
				for f in 8:
					var k := f / 7.0
					var an: float = lerpf(PI * 0.42, PI * 0.95, k) + side * 0.12 + sin(ang + k * 4.0) * 0.05
					var dvec := Vector2(cos(an) * dir, -sin(an))
					var ln := reach * (0.55 + 0.45 * sin(k * PI * 0.9 + 0.3))
					var nrm := Vector2(-dvec.y, dvec.x)
					for layer in 3:
						var wk: float = [1.0, 0.65, 0.3][layer]
						var colr: Color = [Color(0.85, 0.18, 0.04, 0.6), Color(1.0, 0.55, 0.1, 0.8), Color(1.0, 0.93, 0.6, 0.9)][layer]
						colr.a *= a * (0.75 if side > 0 else 1.0)
						var bw := 7.0 * wk
						var tip := c + dvec * ln * (1.0 - layer * 0.15)
						draw_colored_polygon(PackedVector2Array([c + nrm * bw, tip, c - nrm * bw]), colr)


func _ellipse(p: Vector2, rx: float, ry: float, col_: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col_)
