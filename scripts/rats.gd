class_name RatColony
extends Node2D
## RATS QUI GROUILLENT autour d'un abri (dessous d'une épave, tas de pneus...).
## Purement décoratifs : ils fouinent, se figent, détalent quand on approche et filent se cacher sous l'abri,
## puis ressortent un par un quand le calme revient. Dessinés au niveau du sol, sous les personnages.

const FLEE_DIST := 80.0
const C_BODY := Color("2e2321")
const C_OUT := Color("0e0a10")
const C_BACK := Color("5a4840")
const C_BELLY := Color("7a685c")
const C_PINK := Color("c98b84")
const C_EYE := Color("ffd166")

var home := Vector2.ZERO     # abri (coordonnées monde au sol)
var spread := 70.0           # rayon de fouille autour de l'abri
var roam := Vector2.ZERO     # centre de la zone de fouille (devant l'épave, pour qu'on les voie)
var rats: Array = []         # {p, v, dir, mode, t, ph, size}
var on_screen := false
static var _tex: Texture2D
static var _meta: Dictionary


func setup(at: Vector2, count: int, radius := 70.0, roam_off := Vector2.ZERO) -> void:
	if _tex == null:
		_tex = G.load_texture("res://assets/props/rat.png")
		_meta = G.load_json("res://assets/props/rat.json")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	home = at
	spread = radius
	roam = at + roam_off
	for i in count:
		rats.append({
			"p": roam + Vector2(randf_range(-spread, spread), randf_range(-12, 12)),
			"v": Vector2.ZERO, "dir": 1.0 if randf() < 0.5 else -1.0,
			"mode": "idle", "t": randi_range(10, 90), "ph": randf() * TAU,
			"size": randf_range(1.0, 1.25), "tgt": home,
		})


func _physics_process(_d: float) -> void:
	# hors de l'écran (avec une marge) : la colonie ne coûte rien
	var vis := absf(roam.x - (G.arena_l + G.GAME_W * 0.5)) < G.GAME_W * 0.5 + spread + 80
	if vis != on_screen:
		on_screen = vis
		queue_redraw()
	if not on_screen:
		return
	var ps := get_tree().get_nodes_in_group("players") + get_tree().get_nodes_in_group("enemies")
	for r in rats:
		r.ph += 0.35
		r.t -= 1
		# le danger le plus proche (joueuse ou ennemi qui passe)
		var threat := Vector2.INF
		for f in ps:
			var fp := Vector2(f.gx, f.gy)
			if fp.distance_to(r.p) < FLEE_DIST and fp.distance_to(r.p) < threat.distance_to(r.p):
				threat = fp
		if threat != Vector2.INF and r.mode != "hidden" and r.mode != "flee":
			r.mode = "flee"
			# fuite vers l'abri s'il est du bon côté, sinon droit devant
			var away: Vector2 = (r.p - threat).normalized()
			var to_home: Vector2 = (home - r.p)
			r.tgt = home if to_home.length() < 50 or to_home.normalized().dot(away) > -0.2 else r.p + away * 140
		match r.mode:
			"idle":
				r.v *= 0.6
				if r.t <= 0:
					# petite course de fouille, parfois saccadée
					r.mode = "scurry"
					r.tgt = roam + Vector2(randf_range(-spread, spread), randf_range(-12, 12))
					r.t = randi_range(25, 70)
			"scurry":
				var d: Vector2 = r.tgt - r.p
				var sp := 1.6 if fmod(r.ph, 2.0) < 1.4 else 0.4
				r.v = d.normalized() * minf(sp, d.length())
				if d.length() < 2 or r.t <= 0:
					r.mode = "idle"
					r.t = randi_range(15, 80)
			"flee":
				var d: Vector2 = r.tgt - r.p
				r.v = d.normalized() * minf(3.6, d.length())
				if d.length() < 3:
					r.mode = "hidden"
					r.t = randi_range(120, 300)
			"hidden":
				r.v = Vector2.ZERO
				if r.t <= 0:
					if threat == Vector2.INF:
						r.p = home + Vector2(randf_range(-10, 10), randf_range(-4, 4))
						r.mode = "scurry"
						r.tgt = roam + Vector2(randf_range(-spread, spread), randf_range(-12, 12))
						r.t = 60
					else:
						r.t = 40
		r.p += r.v
		r.p.y = clampf(r.p.y, G.band(r.p.x, r.p.y).x, G.band(r.p.x, r.p.y).y)
		if absf(r.v.x) > 0.1:
			r.dir = signf(r.v.x)
	queue_redraw()


func _draw() -> void:
	if not on_screen:
		return
	var fw: float = _meta.w
	var fh: float = _meta.h
	var r3: float = _meta.res
	for r in rats:
		if r.mode == "hidden":
			continue
		# près de l'abri en fuite : ils s'y engouffrent (fondu)
		var a := 1.0
		if r.mode == "flee" and r.tgt == home:
			a = clampf(r.p.distance_to(home) / 14.0, 0.0, 1.0)
		var moving: bool = r.v.length() > 0.3
		# images 0-1 : à l'arrêt (il renifle, puis lève la tête) ; 2-5 : course
		var fr := (2 + int(r.ph * 0.55) % 4) if moving else (int(r.ph * 0.04 + r.size * 7.0) % 2)
		var k: float = r.size / r3
		var p: Vector2 = r.p - position
		draw_set_transform(p, 0.0, Vector2(r.dir * k, k))
		draw_texture_rect_region(_tex, Rect2(-fw * 0.5, -fh + 2.0, fw, fh), Rect2(fr * fw, 0, fw, fh), Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
