class_name Street
extends Node2D
## PIÈGES ET ENTRÉES DE LA RUE (Néon-Boulevard) : plaques d'égout ouvertes où l'on tombe,
## portes du club et cabines téléphoniques d'où sortent des renforts.
## Les plaques sont peintes au sol (sous les personnages) ; les portes et cabines font partie du fond.

const MH_SCALE := 0.5                  # plaques : 90 px d'image -> 45 unités
const HOLE_OFS := Vector2(23.5, 11.5)  # centre du trou dans l'image de la plaque ouverte (unités)
const HOLE_R := Vector2(15.0, 6.0)     # demi-axes de la zone où l'on bascule
const DOOR_OPEN := 70                  # images où la porte reste ouverte après une sortie
const BOOTH_SCALE := 0.7
const CELL_SCALE := 0.4       # charrette-cachot : 2,5 pixels par unité

static var _tex: Dictionary = {}
var pre := ""                # préfixe des images de la Strate (Bas-Port : "port_", trappes du quai)
var hole_ofs := HOLE_OFS
var hole_r := HOLE_R
var fall_text := "AUX ÉGOUTS !"
var water := false         # trous qui donnent sur l'eau (gerbe au lieu du choc sourd)
var holes: Array = []       # [centre du trou, ouverte ?, position de l'image]
var spawners: Array = []    # {x, y, kind ("door"/"booth"), node, open_t}
var cell_tex := "jardins_cell"
var glass: Array = []       # verrières : {c (centre), t (fatigue), crack}
const GLASS_CRACK := 40.0    # fatigue à laquelle la vitre se fend, puis cède
const GLASS_BREAK := 100.0
var falls: Array = []       # chutes en cours (voir _start_fall)
var bits: Array = []        # gravillons [position, vitesse, âge, taille, sol]
var streak: Array = []      # l'air qui file au-dessus de celui qui tombe
var bench := "--chutes" in OS.get_cmdline_user_args()      # banc d'essai : on tombe toutes les trois secondes
var air: Node2D             # ce qui se dessine devant les personnages
var back: Node2D            # portes et cabines, dans le décor du fond


static func tex(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = G.load_texture("res://assets/props/%s.png" % n)
	return _tex[n]


func setup(d: Dictionary, bg_root: Node2D) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pre = d.get("prop_prefix", "")
	if d.has("hole"):
		hole_ofs = Vector2(d.hole[0], d.hole[1])
		hole_r = Vector2(d.hole[2], d.hole[3])
	fall_text = d.get("fall_text", fall_text)
	water = d.get("weather", "") == "fog" or d.get("water_holes", false)    # Le Bas-Port : les trappes donnent sur l'eau
	cell_tex = d.get("cell_tex", cell_tex)
	for g in d.get("glass", []):
		glass.append({"c": Vector2(g[0], g[1]), "t": 0.0, "crack": false})
	if not glass.is_empty():
		hole_ofs = Vector2(66.0, 25.0)
		hole_r = Vector2(42.0, 12.0)
	for m in d.get("manholes", []):
		var open: bool = m[2]
		var img: Texture2D = tex(pre + ("manhole_open" if open else "manhole_closed"))
		var tl := Vector2(m[0], m[1]) - (hole_ofs if open else Vector2(img.get_width(), img.get_height()) * MH_SCALE * 0.5)
		holes.append([tl + hole_ofs, open, tl, img])
	for g in d.get("drains", []):
		var img: Texture2D = tex(pre + "drain")
		holes.append([Vector2(g[0], g[1]), false, Vector2(g[0], g[1]) - Vector2(img.get_width(), img.get_height()) * MH_SCALE * 0.5, img])
	back = Node2D.new()
	back.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bg_root.add_child(back)
	var dr = d.get("door", null)
	if dr != null:
		# la porte du club est peinte fermée dans la façade : la version ouverte se pose par-dessus
		var sp := Sprite2D.new()
		sp.texture = tex("disco_door_open")
		sp.centered = false
		sp.position = Vector2(dr[0], dr[1])
		sp.scale = Vector2(dr[2] / sp.texture.get_width(), dr[3] / sp.texture.get_height())
		sp.visible = false
		back.add_child(sp)
		spawners.append({"x": dr[0] + dr[2] * 0.5, "y": G.FLOOR_TOP + 4.0, "kind": "door", "node": sp, "open_t": 0})
	for b in d.get("booths", []):
		var sp := Sprite2D.new()
		sp.texture = tex("booth_closed")
		sp.centered = false
		sp.scale = Vector2.ONE * BOOTH_SCALE
		sp.position = Vector2(b[0] - sp.texture.get_width() * BOOTH_SCALE * 0.5, b[1] - sp.texture.get_height() * BOOTH_SCALE)
		back.add_child(sp)
		spawners.append({"x": float(b[0]), "y": G.FLOOR_TOP + 4.0, "kind": "booth", "node": sp, "open_t": 0, "used": false})
	# Jardins : la charrette-cachot ; sa porte s'ouvre à la vague et plusieurs gladiateurs en sortent
	for c in d.get("cells", []):
		var sh := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 24:
			pts.append(Vector2(cos(TAU * i / 24.0) * 118.0, sin(TAU * i / 24.0) * 9.0))
		sh.polygon = pts
		sh.color = Color(0.05, 0.02, 0.08, 0.45)
		sh.position = Vector2(c[0], c[1] - 3.0)
		back.add_child(sh)
		var sp := Sprite2D.new()
		sp.texture = tex(cell_tex + "_closed")
		sp.centered = false
		sp.scale = Vector2.ONE * CELL_SCALE
		sp.position = Vector2(c[0] - sp.texture.get_width() * CELL_SCALE * 0.5, c[1] - sp.texture.get_height() * CELL_SCALE)
		back.add_child(sp)
		spawners.append({"x": float(c[0]) + float(c[2]), "y": float(c[1]) + 8.0, "kind": "cell", "node": sp, "open_t": 0,
			"left": int(c[3]), "px": sp.position.x, "used": false})


## Cachot encore plein, visible dans l'arène (null sinon)
func cell_in(l: float, r: float, y: float) -> Variant:
	for s in spawners:
		if s.kind == "cell" and s.left > 0 and s.x > l + 30 and s.x < r - 30 and absf(s.y - y) < 120.0:
			return s
	return null


## Un prisonnier de moins ; la porte reste ouverte ensuite
func open_cell(s: Dictionary) -> void:
	s.left -= 1
	if not s.used:
		Audio.cue("metal_hit", -2.0)
	s.used = true
	s.node.position.x = s.px
	s.node.texture = tex(cell_tex + "_open")


## Bas-Port : une trappe ouverte visible dans l'arène, au hasard (null s'il n'y en a pas)
func trap_near(l: float, r: float) -> Variant:
	var c: Array = holes.filter(func(h): return h[1] and h[0].x > l + 40 and h[0].x < r - 40)
	return null if c.is_empty() else c[randi() % c.size()][0]


## Trappe ouverte sur l'eau à moins de r px du point (x, y) et visible à l'écran (null sinon)
func trap_close(x: float, y: float, r: float, l: float, rr: float) -> Variant:
	for h in holes:
		if h[1] and h[0].x > l + 30 and h[0].x < rr - 30 and absf(h[0].x - x) < r and absf(h[0].y - y) < r * 0.8:
			return h[0]
	return null


## Une porte ou une cabine visible dans l'arène, au hasard (null s'il n'y en a pas).
## Une cabine ne laisse sortir qu'un seul ennemi : une fois servie, elle ne sert plus.
func pick_spawner(l: float, r: float) -> Variant:
	var c: Array = spawners.filter(func(s): return s.x > l + 30 and s.x < r - 30 and s.kind != "cell" and s.open_t <= 0 and not s.get("used", false))
	return null if c.is_empty() else c[randi() % c.size()]


## Cabine la plus proche de x (null s'il n'y en a pas) ; free_only : seulement une cabine encore inoccupée
func booth_near(x: float, free_only := false) -> Variant:
	var best = null
	for s in spawners:
		if s.kind == "booth" and not (free_only and s.used) and (best == null or absf(s.x - x) < absf(best.x - x)):
			best = s
	return best


## Un Surineur est au téléphone dedans : la porte reste ouverte jusqu'à ce qu'il sorte
func hold_booth(x: float) -> void:
	var s = booth_near(x)
	if s != null:
		s.open_t = 1 << 30
		s.used = true
		s.node.texture = tex("booth_open")


func release_booth(x: float) -> void:
	var s = booth_near(x)
	if s != null:
		s.open_t = DOOR_OPEN
		Audio.cue("wood_hit", -8.0)


## Les prisonniers secouent la porte quand un héros approche
func _cell_shake(s: Dictionary) -> void:
	if s.used or G.game == null:
		return
	var t := Engine.get_physics_frames() % 100
	var near := false
	for p in G.game.players:
		near = near or (absf(p.gx - s.x) < 260.0 and absf(p.gy - s.y) < 120.0)
	s.node.position.x = s.px + (([0.8, -0.8][int(t / 3.0) % 2]) if near and t < 18 else 0.0)
	if near and t == 0:
		Audio.cue("metal_hit", -16.0)


func open(s: Dictionary) -> void:
	s.open_t = DOOR_OPEN
	if s.kind == "booth":
		s.used = true
	if s.kind == "door":
		s.node.visible = true
	else:
		s.node.texture = tex("booth_open")
	Audio.cue("wood_hit", -8.0)


func _physics_process(_d: float) -> void:
	for s in spawners:
		if s.kind == "cell":
			_cell_shake(s)
			continue
		if s.open_t > 0:
			s.open_t -= 1
			if s.open_t == 0:
				if s.kind == "door":
					s.node.visible = false
				else:
					s.node.texture = tex("booth_closed")
	if G.game == null or G.game.ultra_t > 0 or G.game.rewind_t > 0 or G.game.tour:
		return
	# qui marche sur un trou ouvert bascule
	var who: Array = G.game.get_tree().get_nodes_in_group("enemies") + G.game.players
	_glass_tick(who)
	if bench:
		_bench(who)
	for f in who:
		if not is_instance_valid(f) or f.gz > 0.5 or f.state in [G.ST.DEAD, G.ST.GRABBED] or f.has_meta("falling"):
			continue
		if f is Player and (f.invuln > 0 or not f.visible or f.lives <= 0):
			continue
		if f is Enemy and (f.is_boss or f.entering or f.riding or f.kind == "diver"):
			continue
		for h in holes:
			if not h[1]:
				continue
			var dx: float = (f.gx - h[0].x) / hole_r.x
			var dy: float = (f.gy - h[0].y) / hole_r.y
			if dx * dx + dy * dy < 1.0:
				_start_fall(f, h[0])
				break
		# passerelle : mis à terre près du bord, on bascule dans le vide
		if f.state == G.ST.KNOCKDOWN and f.invuln <= 0 and not f.has_meta("falling"):
			var r = G.floor_region(f.gx, f.gy)
			if r != null and r.get("void", false) and f.gy > float(r.top) + float(r.h) * 0.45:
				_start_fall(f, Vector2(f.gx + 6.0 * signf(f.vx), float(r.top) + float(r.h) + 16.0), true)
	for fa in falls:
		_fall_tick(fa)
	falls = falls.filter(func(fa): return not fa.end)
	_bits_tick()
	queue_redraw()


## Banc d'essai --chutes : une fois un ennemi, une fois le héros, dans le trou ouvert le plus proche (ou dans le vide)
func _bench(who: Array) -> void:
	if Engine.get_physics_frames() % 180 != 60 or not falls.is_empty():
		return
	var pl: bool = Engine.get_physics_frames() % 360 > 180
	for f in who:
		if not is_instance_valid(f) or (f is Player) != pl or f.hp <= 0 or f.state == G.ST.DEAD:
			continue
		if absf(f.gx - G.game.cam_x - 320.0) > 330.0:
			continue
		if "--projete" in OS.get_cmdline_user_args() or Engine.get_physics_frames() % 720 > 360:
			f.state = G.ST.AIRBORNE         # une fois sur deux : projeté
		var op := holes.filter(func(h): return h[1] and absf(h[0].x - f.gx) < 400.0)
		if op.is_empty():
			var i := -1
			if G.game.ride != null:
				i = G.game.ride._near(f.gx)
			if i > 0:
				f.invuln = 0
				f.gx = float(G.game.ride.gaps[i][0]) - 16.0
				G.game.ride._drop(f, i, -1)
			else:
				_start_fall(f, Vector2(f.gx, f.gy), true)
		else:
			f.gx = op[0][0].x - 34.0
			f.gy = op[0][0].y
			_start_fall(f, op[0][0])
		return


func _bits_tick() -> void:
	if air == null:
		air = Node2D.new()
		air.z_index = 3
		air.draw.connect(_draw_air)
		G.game.world.add_child(air)
	if bits.is_empty() and streak.is_empty():
		return
	for b in bits:
		b[2] += 1
		b[1].y += 0.24
		b[0] += b[1]
		if b[0].y > b[4] and b[1].y > 0.0:
			b[2] = 99
	bits = bits.filter(func(b): return b[2] < 60)
	for s in streak:
		s[1] += 1
	streak = streak.filter(func(s): return s[1] < 12)
	air.queue_redraw()


func _draw_air() -> void:
	for b in bits:
		air.draw_rect(Rect2(b[0] - Vector2(b[3], b[3]) * 0.5, Vector2(b[3], b[3])), Color(0.05, 0.04, 0.07))
		air.draw_rect(Rect2(b[0] - Vector2(b[3], b[3]) * 0.3, Vector2(b[3], b[3]) * 0.6), Color(0.55, 0.53, 0.56))
	for s in streak:
		air.draw_line(s[0], s[0] + Vector2(0, -26.0), Color(0.9, 0.97, 1.0, 0.45 * (1.0 - s[1] / 12.0)), 1.0)


## Verrières : la vitre fatigue sous les pieds, se fend, puis cède. Un corps jeté dessus la brise bien plus vite.
func _glass_tick(who: Array) -> void:
	for g in glass:
		var add := 0.0
		for f in who:
			if not is_instance_valid(f) or f.gz > 0.5 or absf(f.gx - g.c.x) > 54.0 or absf(f.gy - g.c.y) > 18.0:
				continue
			if f.state == G.ST.KNOCKDOWN:
				add += 2.0
			elif f is Player:
				add += 1.0
			elif f.is_boss == false:
				add += 0.2
		g.t += add
		if not g.crack and g.t >= GLASS_CRACK:
			g.crack = true
			Audio.cue("metal_hit", -8.0)
			G.game.fx_text(g.c.x, g.c.y - 14, 60, "CRAC !", G.C_DANGER)
		if g.t >= GLASS_BREAK:
			var img := tex("dore_glass_open")
			holes.append([g.c, true, g.c - hole_ofs, img])
			Audio.cue("metal_break", -2.0)
			G.shake = maxf(G.shake, 3.0)
			for i in 5:
				G.game.fx_spark(g.c.x + randf_range(-40, 40), g.c.y + randf_range(-8, 8), randf_range(4, 26), false)
	glass = glass.filter(func(g): return g.t < GLASS_BREAK)


## LA CHUTE, en trois temps : il bat des bras au bord (sauf s'il arrive en l'air), il tombe, puis on l'entend toucher le fond.
## Debout ou en saut, il tombe droit, la tête en haut ; projeté ou déjà à terre (« flat »), il tombe à l'horizontale.
func _start_fall(f: Fighter, c: Vector2, void_ := false) -> void:
	var flying: bool = f.state in [G.ST.AIRBORNE, G.ST.JUMP, G.ST.KNOCKDOWN] or f.gz > 0.5 or f is Enemy and f.hop_t > 0
	var flat: bool = f.state in [G.ST.AIRBORNE, G.ST.KNOCKDOWN]
	f.set_meta("falling", true)
	f.token_release()
	f.move = null
	if f.state == G.ST.ATTACK:
		f.state = G.ST.IDLE        # tombé en plein coup
	f.vx = 0.0
	f.vz = 0.0
	if f is Player and f.held != null and is_instance_valid(f.held):
		f.held.state = G.ST.IDLE     # il lâche l'ennemi qu'il tenait
		f.held = null
	f.fall_on = true
	var dx := signf(c.x - f.gx)
	if dx == 0.0 or void_ and absf(c.x - f.gx) < 8.0:
		dx = float(f.facing)
	# au bord d'un trou, il vacille un peu en retrait ; dans le vide, il est déjà au-dessus
	falls.append({"f": f, "t": 0 if not flying else TEETER, "c": c, "from": Vector2(f.gx, f.gy), "void": void_, "dir": dx,
		"rot": 0.0, "end": false, "flying": flying, "flat": flat, "gone": false, "side": f.get_meta("gap") if f.has_meta("gap") else null})
	f.remove_meta("gap")
	if void_ and G.demo:
		print("[vide] chute de %s en x=%d" % ["la joueuse" if f is Player else "l'ennemi", int(f.gx)])
	if flying:
		_tip(falls[-1])
	else:
		Audio.cue("slide", -8.0)
		G.game.fx_text(f.gx, f.gy, f.body_h + 14.0, "!", G.C_DANGER)


const TEETER := 22           # images passées à battre des bras au bord
const TUMBLE := 46           # images de la chute


## Il part : poussière et gravillons au bord, sifflement
func _tip(fa: Dictionary) -> void:
	var f: Fighter = fa.f
	if fa.void and fa.t <= TEETER + 1:
		Audio.cue("fall", -5.0, 0.08)
	G.game.fx_dust(f.gx - fa.dir * 8.0, f.gy)
	for i in 5:
		bits.append([Vector2(f.gx + randf_range(-9, 9), f.gy + randf_range(-3, 3)), Vector2(fa.dir * randf_range(0.2, 1.4), randf_range(-1.8, -0.4)), 0, randf_range(1.2, 2.6), f.gy + 5.0 if not fa.void else INF])


func _fall_tick(fa: Dictionary) -> void:
	if not is_instance_valid(fa.f):      # à vérifier avant de le ranger dans une variable typée
		fa.end = true
		return
	var f: Fighter = fa.f
	fa.t += 1
	f.hitstop = 2       # figé dans sa chute (ni IA ni commandes)
	var c: Vector2 = fa.c
	var u: int = fa.t - TEETER
	var size := 1.0
	var at: Vector2 = fa.from       # les pieds
	var down := 0.0
	if u <= 0:
		# les bras battent l'air, le corps penche d'avant en arrière, chaque fois un peu plus loin
		var k := float(fa.t) / TEETER
		f.fall_p = -0.35 - 0.6 * absf(sin(fa.t * 0.3))      # négatif : encore debout, il titube
		fa.rot = fa.dir * (sin(fa.t * 0.5) * 0.16 + 0.30 * k * k)
		if not fa.void:
			at = fa.from.lerp(Vector2(c.x - fa.dir * hole_r.x * 0.8, c.y), minf(1.0, k * 2.0))
		if fa.t % 7 == 0:
			G.game.fx_dust(at.x, at.y)
		if u == 0:
			_tip(fa)
			fa.from = at
		f.gx = at.x
		f.gy = at.y
	else:
		var k := float(u) / TUMBLE
		# petit saut de surprise, puis la pesanteur
		down = -2.2 * u + 0.115 * u * u if not fa.flying else 0.9 * u + 0.10 * u * u
		if fa.flat and not fa.void:
			down = -1.7 * u + 0.11 * u * u       # petit rebond au-dessus du trou, puis avalé de tout son long
		if fa.flat:
			f.fall_p = 0.30 + 0.28 * absf(sin(u * 0.42))
			fa.rot = fa.dir * 0.22 * k          # il reste à l'horizontale, à peine incliné
		else:
			f.fall_p = -0.35 - 0.6 * absf(sin(u * 0.35))         # debout : les bras battent l'air
			fa.rot = lerpf(fa.rot, f.facing * 0.24 + sin(u * 0.45) * 0.07, 0.25)      # il se redresse, tête en haut
		var m := minf(1.0, u / 11.0)
		at = Vector2(lerpf(fa.from.x, c.x, m), lerpf(fa.from.y, c.y, m))
		f.gx = at.x
		f.gy = at.y
		if fa.void:
			size = 1.0 - 0.42 * smoothstep(0.1, 1.0, k)
	var rot: float = fa.rot
	var half: float = f.body_h * (0.2 if fa.flat else 0.5)       # projeté, il est couché : son milieu est plus bas
	var mid := at + Vector2(0, -half + down - f.gz)       # le corps tourne autour de son milieu
	if u <= 0:
		mid = at + Vector2(0, -half - f.gz).rotated(rot)      # au bord, il pivote sur ses pieds
	if u > 11 and not fa.void:
		# un trou : il y disparaît d'un bloc, les pieds d'abord (ou de tout son long s'il était projeté)
		if mid.y + half > c.y and u % 4 == 0 and not fa.gone:
			G.game.fx_dust(c.x + randf_range(-0.8, 0.8) * hole_r.x, c.y + hole_r.y)
		if mid.y - half - 8.0 > c.y + hole_r.y and not fa.gone:
			fa.gone = true
			_splash_down(c)
	f.gz = maxf(0.0, f.gz - 4.0)
	f.rotation = rot
	f.scale = Vector2(size, size)
	f.position = mid + Vector2(0, half + f.gz).rotated(rot) * size
	var deep := clampf(float(u) / TUMBLE, 0.0, 1.0)
	f.modulate = Color(1.0 - 0.5 * deep, 1.0 - 0.45 * deep, 1.0 - 0.35 * deep, 1.0)
	var mat := f.material as ShaderMaterial
	if not fa.void and u > 11:
		# le bord avant du trou cache ce qui est passé dessous
		var o: Vector2 = get_global_transform() * c
		mat.set_shader_parameter("hole", Vector4(o.x, o.y, hole_r.x + 2.0, hole_r.y + 1.0))
	var rail: bool = fa.side != null and G.game.ride != null and not G.game.ride.sky
	if rail and u > 26:
		# entre deux wagons : il touche la voie et le train l'emporte
		if u == 27:
			_sparks(Vector2(at.x, at.y + down))
		if u > 27:
			fa.from.x -= 5.0
			fa.c.x -= 5.0
		var g: Vector2 = fa.side
		var gt := get_global_transform()
		mat.set_shader_parameter("side", Vector2((gt * Vector2(g.x, 0)).x, (gt * Vector2(g.y, 0)).x))
	f.queue_redraw()
	if u > 6 and u % 3 == 0 and fa.void:
		streak.append([mid + Vector2(randf_range(-14, 14), -half * 0.6), 0])
	if u < TUMBLE and not fa.gone:
		return
	fa.end = true
	_land(fa)


## Le bruit du fond : gerbe d'eau, ou choc sourd et bouffée qui remonte
func _splash_down(c: Vector2) -> void:
	if water:
		var sp: Fx = G.game._fx("splash", c.x, c.y + 3, 0, 70)
		sp.size = hole_r.x * 2.0
		Audio.splash()
		G.shake = maxf(G.shake, 2.5)
		return
	Audio.cue("wood_hit", -4.0, 0.1)
	G.shake = maxf(G.shake, 3.0)
	for i in 5:
		var sm: Fx = G.game._fx("smoke", c.x + randf_range(-0.6, 0.6) * hole_r.x, c.y + 1, randf_range(0, 6), randi_range(30, 50))
		sm.size = randf_range(6.0, 11.0)
	for i in 7:
		bits.append([c + Vector2(randf_range(-0.6, 0.6) * hole_r.x, 0), Vector2(randf_range(-1.3, 1.3), randf_range(-4.2, -2.0)), 0, randf_range(1.2, 2.4), c.y + 8.0])


func _sparks(p: Vector2) -> void:
	Audio.cue("metal_hit", 0.0)
	Audio.cue("metal", -4.0)
	G.shake = maxf(G.shake, 5.0)
	for i in 5:
		G.game.fx_spark(p.x + randf_range(-16, 16), p.y, randf_range(0, 24), i == 0)


## Le temps recule : le héros sort du vide sans perdre de vie
func rescue(p: Player) -> void:
	falls = falls.filter(func(fa): return not (is_instance_valid(fa.f) and fa.f == p))
	if not p.fall_on and not p.has_meta("falling"):
		return
	var mat := p.material as ShaderMaterial
	mat.set_shader_parameter("hole", Vector4(0.0, 100000.0, 1.0, 0.0))
	mat.set_shader_parameter("side", Vector2(-100000.0, 100000.0))
	p.fall_on = false
	p.rotation = 0.0
	p.scale = Vector2.ONE
	p.modulate = Color.WHITE
	for k in ["falling", "pit_x", "gap"]:
		if p.has_meta(k):
			p.remove_meta(k)


## Fin de la chute : l'ennemi ne remonte pas, le héros perd une vie
func _land(fa: Dictionary) -> void:
	var f: Fighter = fa.f
	var mat := f.material as ShaderMaterial
	mat.set_shader_parameter("hole", Vector4(0.0, 100000.0, 1.0, 0.0))
	mat.set_shader_parameter("side", Vector2(-100000.0, 100000.0))
	f.fall_on = false
	f.rotation = 0.0
	f.scale = Vector2.ONE
	f.modulate = Color.WHITE
	f.gz = 0.0
	f.remove_meta("falling")
	f.hitstop = 0
	var c: Vector2 = fa.c
	if f is Enemy:
		# un ennemi qui tombe ne remonte pas : KO compté, et son Éclat ressort du trou vers le héros
		var pk := Pickup.new()
		pk.setup("eclat", c.x, c.y)
		G.game.world.add_child(pk)
		G.game.kos += 1
		if G.pidx_of(f.last_hitter) >= 0:
			G.pkos[G.pidx_of(f.last_hitter)] += 1
		G.add_score(f.hp_max * 3, f.last_hitter)
		G.game.fx_text(c.x, c.y - 20, 60, G.game.wdata.get("void_text", fall_text) if fa.void else fall_text, G.C_DANGER)
		f.token_release()      # tombé pendant son tour : il rend sa place aux autres
		f.queue_free()
		return
	# un joueur revient à côté du trou, une vie en moins : c'est la règle pour tous les vides du jeu
	var p: Player = f
	var out := _safe_side(c, 1.0 if fa.from.x >= c.x else -1.0)
	p.gx = out.x
	p.gy = out.y
	var bd := G.band(fa.from.x, fa.from.y)
	if fa.void:
		p.gx = fa.from.x
		p.gy = bd.x + 8.0      # remonté du côté du parapet, loin du vide
	if p.has_meta("pit_x"):
		# ascenseurs jumeaux : la chute est mortelle ; il reviendra sur la plateforme d'où il a sauté
		p.gx = p.get_meta("pit_x")
		p.remove_meta("pit_x")
		var lt: float = G.game.lift.reg.top if G.game.lift != null else bd.x
		p.gy = lt + 52.0
		p._fpx = p.gx
		p._fpy = p.gy
	G.game.fx_text(clampf(p.gx, G.game.cam_x + 90.0, G.game.cam_x + G.GAME_W - 90.0), p.gy - 50, 70, "UNE VIE PERDUE !", G.C_DANGER, true)
	G.shake = maxf(G.shake, 4.0)
	# la chute achève : on passe par la mort normale (vies, rembobinage proposé), mais plus de corps à terre
	p.fell = true
	p.alpha = 0.0
	p.hp = 0
	p.state = G.ST.DEAD
	p.timer = 70
	p.sync_node()


## Où ressortir d'un trou : le bord le plus proche du côté d'où l'on venait, jamais dans un autre trou ni sur une verrière
func _safe_side(c: Vector2, side: float) -> Vector2:
	var best := Vector2(c.x, c.y)
	var best_bad := INF
	for i in 12:
		var d := side if i % 2 == 0 else -side
		var x := c.x + d * (hole_r.x + 22.0 + 18.0 * float(i / 2))
		if x < G.arena_l + 20.0 or x > G.arena_r - 20.0:
			continue
		var bd := G.band(x, c.y)
		var pt := Vector2(x, clampf(c.y + 10.0, bd.x + 6.0, bd.y - 6.0))
		var bad := float(i) * 0.01
		for h in holes:
			if h[1] and absf(pt.x - h[0].x) < hole_r.x + 14.0 and absf(pt.y - h[0].y) < hole_r.y + 6.0:
				bad += 10.0
		for g in glass:
			if absf(pt.x - g.c.x) < 58.0 and absf(pt.y - g.c.y) < 20.0:
				bad += 1.0
		if bad < best_bad:
			best_bad = bad
			best = pt
	return best


func _draw() -> void:
	var cx: float = G.game.cam_x if G.game != null else 0.0
	for g in glass:
		if absf(g.c.x - cx - G.GAME_W * 0.5) < G.GAME_W * 0.5 + 80.0:
			var gi := tex("dore_glass_crack" if g.crack else "dore_glass")
			var jit := Vector2(randf_range(-0.6, 0.6), 0) if g.t > 75.0 else Vector2.ZERO
			draw_texture_rect(gi, Rect2(g.c - hole_ofs + jit, Vector2(gi.get_width(), gi.get_height()) * MH_SCALE), false)
	for h in holes:
		var tl: Vector2 = h[2]
		var img: Texture2D = h[3]
		if tl.x > cx + G.GAME_W + 20 or tl.x + img.get_width() * MH_SCALE < cx - 20:
			continue
		draw_texture_rect(img, Rect2(tl, Vector2(img.get_width(), img.get_height()) * MH_SCALE), false)
		if h[1] and hole_r.x < 40.0:
			# lueur verdâtre qui monte du trou, pour qu'on le repère de loin
			var a := 0.18 + 0.08 * sin(Time.get_ticks_msec() * 0.004 + tl.x)
			draw_set_transform(h[0], 0.0, Vector2(1.0, 0.4))
			draw_circle(Vector2.ZERO, hole_r.x + 4.0, Color(0.4, 1.0, 0.6, a * 0.5) if pre == "" else Color(0.35, 0.8, 1.0, a * 0.45))
			draw_set_transform(Vector2.ZERO)
