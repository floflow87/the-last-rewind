class_name Kairos
extends Node2D
## LA CITÉ KAIROS : la ville au loin et tous les pièges du monde (world.json, "kairos").
## Drones à cône (alarme et tourelle), arrosage acide par rangées, barrières laser, caisses du pont roulant, pesanteur faible
## dans la colonne, failles du temps aux archives, décharges du réacteur, dalles de lumière. Tout est annoncé avant de frapper.
## Ce nœud dessine le sol ; "over" dessine ce qui passe devant les personnages, "city" la ville derrière le décor.

const GREEN := Color(0.45, 1.0, 0.45)
const RED := Color(1.0, 0.25, 0.18)
const BAND := 104.0
const CONE := Vector2(40.0, 15.0)
const BOMB := 52                 # tir de tourelle : préavis
const ROWS := 3                  # rangées d'arrosage et de décharges
const TILE_ON := 230             # dalle de lumière : allumée, puis elle clignote, puis éteinte
const TILE_WARN := 60
const TILE_OFF := 70
const LOW_G := 0.45
## Une faille change l'époque : les ennemis présents sont remplacés par ceux d'un monde déjà traversé
const ERAS := [
	{"n": "NEW YORK, 1983", "c": Color(1.0, 0.55, 0.2), "l": ["batter", "roller", "chains", "batter"]},
	{"n": "L'ANTIQUITÉ", "c": Color(1.0, 0.8, 0.35), "l": ["spear", "net", "shield", "spear"]},
	{"n": "LE BAS-PORT", "c": Color(0.35, 0.65, 0.95), "l": ["hooker", "docker", "hooker", "docker"]},
	{"n": "2080", "c": Color(0.45, 1.0, 0.55), "l": ["guard", "tracker", "hound", "sniper"]}]

## Planches lues d'avance puis rendues : [vague de chargement, vague de libération, noms]. Tout garder prendrait 2 Go de mémoire vidéo.
const STAGES := [
	[9, 17, ["captain", "varron", "aurelio", "rail"]],
	[15, 20, ["batter", "roller", "chains", "spear", "net", "shield", "hooker", "docker"]],
	[20, 99, ["regent"]]]

var stage := {}                  # étape -> chemins encore en lecture
var d := {}
var tex := {}
var res := 2.0
var city: Node2D
var over: Node2D
var scans: Array = []            # {x0, x1, gun, t, x, y, alarm, shots, sent}
var bombs: Array = []            # [x, y, t, caisse ?]
var row_t := 0                   # arrosage et décharges
var row_i := 0
var crate_t := 90
var era := -1
var rift_t := 0
var flash := 0.0
var t := 0
var _cd := {}                    # combattant -> image du dernier coup de piège
var _air := {}
var _foe: Enemy                  # auteur des coups de piège (jamais dans la scène)


func setup(data: Dictionary, lvl: String, r: float, bg: Node2D, world: Node2D) -> void:
	d = data
	res = r
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for n in ["ville_loin", "ville", "dalle", "drone", "tourelle", "caisse_labo", "pylone_laser"]:
		tex[n] = G.load_texture(lvl + n + ".png")
	city = Node2D.new()
	city.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	city.draw.connect(_draw_city)
	bg.add_child(city)
	over = Node2D.new()
	over.z_index = 3
	over.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	over.draw.connect(_draw_over)
	world.add_child(over)
	for s in d.get("scan", []):
		var q: Dictionary = s.duplicate()
		q.merge({"t": randi() % 200, "x": float(s.x0), "y": 300.0, "alarm": 0, "shots": 0, "sent": false})
		scans.append(q)
		_post("tourelle", float(s.gun), 262.0, world)
	for l in d.get("laser", []):
		for y in [0.0, BAND + 6.0]:
			_post("pylone_laser", float(l[0]), float(d.laser_top) + y, world)
	_foe = Enemy.new()
	_foe.setup("guard")


func _exit_tree() -> void:
	if is_instance_valid(_foe):
		_foe.free()
	G.grav = G.GRAV


func _post(n: String, x: float, y: float, world: Node2D) -> void:
	var sp := Sprite2D.new()
	sp.texture = tex[n]
	sp.centered = false
	sp.scale = Vector2.ONE / res
	sp.offset = Vector2(-sp.texture.get_width() * 0.5, -sp.texture.get_height())
	sp.position = Vector2(x, y)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.add_child(sp)


# ------------------------------------------------------------------ coups
func _all() -> Array:
	return G.game.players + get_tree().get_nodes_in_group("enemies")


func _can(f, wait := 50) -> bool:
	if not is_instance_valid(f) or f.hp <= 0 or f.invuln > 0 or f.has_meta("falling") or t - int(_cd.get(f, -999)) < wait:
		return false
	if f is Player and (f.lives <= 0 or not f.visible):
		return false
	if f is Enemy and (f.entering or f.dropping or f.is_boss or f.cell_t > 0):
		return false
	return not (f.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE, G.ST.GRABBED, G.ST.GETUP])


## Un piège frappe tout le monde, ennemis compris
func _hurt(f: Fighter, mv: String, x: float) -> void:
	_cd[f] = t
	_foe.team = 0 if f is Enemy else 1
	_foe.gx = x if absf(x - f.gx) > 1.0 else f.gx - f.facing * 4.0
	_foe.gy = f.gy
	_foe.facing = 1 if f.gx >= _foe.gx else -1
	f.take_hit(_foe, Moves.get_move(mv))
	G.game.fx_spark(f.gx, f.gy + 1, f.gz + 34.0, false, f)


func _boom(x: float, y: float, h: float, r: Vector2) -> void:
	Audio.cue("shotgun", -4.0, 0.3)
	G.shake = maxf(G.shake, 5.0)
	G.game.fx_sheet("explosion", x, y + 3, h, randf() < 0.5, false, false, true)
	for f in _all():
		if _can(f, 10) and f.gz < 46.0 and Vector2((f.gx - x) / r.x, (f.gy - y) / r.y).length() < 1.0:
			_hurt(f, "e_rocket", x)


func _seen(x0: float, x1: float) -> bool:
	return G.game.cam_x + G.GAME_W > x0 and G.game.cam_x < x1


# ------------------------------------------------------------------ mémoire
func _load_tick() -> void:
	var w: int = G.game.wave_i
	for i in STAGES.size():
		var st: Array = STAGES[i]
		if w >= st[0] and w < st[1]:
			if not stage.has(i):
				stage[i] = []
				for k in st[2]:
					for f in Enemy.files_of(k):
						var q: String = G._lowres_path(f)
						if ResourceLoader.exists(q) and ResourceLoader.load_threaded_request(q) == OK:
							stage[i].append(q)
				stage[[i, "ref"]] = []
			elif not stage[i].is_empty():
				# une image à la fois : jamais d'à-coup
				if ResourceLoader.load_threaded_get_status(stage[i][0]) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					stage[[i, "ref"]].append(ResourceLoader.load_threaded_get(stage[i].pop_front()))
				if stage[i].is_empty():
					for k in st[2]:
						Enemy.preload_kind(k)
					stage[[i, "ref"]] = []
		elif w >= st[1] and not stage.has([i, "out"]) and not G.game.locked:
			if get_tree().get_nodes_in_group("enemies").any(func(e): return e.kind in st[2]):
				continue
			stage[[i, "out"]] = true
			for k in st[2]:
				Enemy.release_kind(k)


# ------------------------------------------------------------------ une image
func _physics_process(_d: float) -> void:
	if G.game == null or G.game.ultra_t > 0 or G.game.rewind_t > 0 or G.game.tour:
		city.queue_redraw()
		queue_redraw()
		return
	t += 1
	_load_tick()
	_scan_tick()
	_bombs_tick()
	_rows_tick()
	_laser_tick()
	_crates_tick()
	_rift_tick()
	_tiles_tick()
	var lx: Array = d.get("low", [])
	var lead: float = G.game.player.gx
	G.grav = G.GRAV * (LOW_G if not lx.is_empty() and lead > float(lx[0]) + 10.0 and lead < float(lx[1]) and G.game.lift != null and G.game.lift.riding else 1.0)
	if G.grav < G.GRAV and not has_meta("low_said"):
		set_meta("low_said", true)
		G.game.fx_text(G.game.cam_x + 320.0, G.game.player.gy, 90, "PESANTEUR FAIBLE !", GREEN, true)
	var cp := int(d.get("checkpoint", -1))
	if cp >= 0 and G.game.wave_i >= cp and G.checkpoint.is_empty() and G.mode == "story":
		G.checkpoint = {"world": G.world_id, "x": float(d.cp_x)}
		if G.game.wave_i == cp:
			G.game.fx_text(G.game.cam_x + 320.0, G.game.player.gy, 90, "POINT DE REPRISE", GREEN, true)
	city.queue_redraw()
	over.queue_redraw()
	queue_redraw()


# ------------------------------------------------------------------ drones de surveillance
func _scan_tick() -> void:
	for s in scans:
		if not _seen(float(s.x0) - 200.0, float(s.x1) + 200.0):
			continue
		s.t += 1
		if s.alarm > 0:
			s.alarm -= 1
			if s.shots > 0 and s.alarm % 34 == 0:
				s.shots -= 1
				var p: Fighter = G.game.players.filter(func(q): return q.lives > 0 and q.state != G.ST.DEAD).pick_random()
				if p != null:
					bombs.append([p.gx + p.vx * 10.0, p.gy, 0, false])
					Audio.cue("slide", -8.0)
			continue
		var k: float = s.t * 0.011
		s.x = lerpf(float(s.x0), float(s.x1), 0.5 - 0.5 * cos(k))
		s.y = 298.0 + 34.0 * sin(k * 2.7)
		for p in G.game.players:
			if p.lives > 0 and p.gz < 34.0 and p.invuln <= 0 and p.state != G.ST.DEAD and Vector2((p.gx - s.x) / CONE.x, (p.gy - s.y) / CONE.y).length() < 1.0:
				s.alarm = 300
				s.shots = 4
				Audio.cue("metal", 0.0)
				G.game.fx_text(s.x, s.y, 110, "ALARME !", RED, true)
				if not s.sent and G.game.locked:
					s.sent = true
					G.game.spawn_queue.append("raptor")
				break


func _bombs_tick() -> void:
	for b in bombs:
		b[2] += 1
		if b[2] >= BOMB:
			if b[3]:
				# caisse du pont roulant : elle éclate au sol
				var o := Prop.new()
				o.setup("kairos_caisse_labo", "can" if randf() < 0.12 else "")
				o.gx = b[0]
				o.gy = b[1]
				G.game.world.add_child(o)
				o.sync_node()
				o._break(1 if randf() < 0.5 else -1)
				G.shake = maxf(G.shake, 6.0)
				for f in _all():
					if _can(f, 10) and f.gz < 50.0 and Vector2((f.gx - b[0]) / 40.0, (f.gy - b[1]) / 16.0).length() < 1.0:
						_hurt(f, "e_rocket", b[0])
			else:
				_boom(b[0], b[1], 130.0, Vector2(38, 15))
	bombs = bombs.filter(func(b): return b[2] < BOMB)


# ------------------------------------------------------------------ arrosage de la serre, décharges du réacteur
## {x0, x1, top, volt} de la zone à l'écran, ou null
func _row_zone() -> Variant:
	for z in d.get("spray", []):
		if _seen(float(z.x0) + 200.0, float(z.x1) - 200.0):
			return z
	var v: Dictionary = d.get("volt", {})
	if not v.is_empty() and _seen(float(v.x0) + 200.0, float(v.x1) - 200.0):
		return v
	return null


func _rows_tick() -> void:
	var z = _row_zone()
	if z == null or not G.game.locked:
		row_t = -100
		return
	row_t += 1
	if row_t == 1:
		row_i = (row_i + 1 + randi() % (ROWS - 1)) % ROWS
		Audio.cue("metal_hit", -8.0)
	if row_t == 60:
		Audio.cue("slide", -4.0)
	var volt: bool = z.has("waves")
	var last := 96 if volt else 130
	if row_t > 60 and row_t < last:
		var y0: float = float(z.top) + BAND * row_i / ROWS
		for f in _all():
			if f.gy >= y0 and f.gy < y0 + BAND / ROWS and f.gz < (14.0 if volt else 60.0) and f.gx > float(z.x0) and f.gx < float(z.x1) and _can(f, 44):
				if f is Enemy and f.gz > 20.0:
					continue
				_hurt(f, "e_zap" if volt else "e_acid", f.gx)
	if row_t > last + (100 if volt else 130):
		row_t = 0


# ------------------------------------------------------------------ barrières laser
func _laser_on(i: int) -> int:                  # 0 éteinte, 1 préavis, 2 allumée
	var u := (t + 130 * int(d.laser[i][1])) % 260
	return 2 if u < 120 else (1 if u > 222 else 0)


func _laser_tick() -> void:
	var ls: Array = d.get("laser", [])
	if ls.is_empty() or not _seen(float(ls[0][0]) - 100.0, float(ls[-1][0]) + 100.0):
		return
	for i in ls.size():
		if _laser_on(i) != 2:
			continue
		var x := float(ls[i][0])
		for f in _all():
			if absf(f.gx - x) < 12.0 and f.gz < 84.0 and _can(f, 34):
				_hurt(f, "e_zap", x)


# ------------------------------------------------------------------ pont roulant du labo
func _crates_tick() -> void:
	var c: Dictionary = d.get("crates", {})
	if c.is_empty() or G.game.wave_i != int(c.wave) or not G.game.locked:
		return
	crate_t -= 1
	if crate_t <= 0:
		crate_t = randi_range(100, 170)
		var p: Fighter = G.game.players.pick_random()
		var x := clampf((p.gx if randf() < 0.6 else randf_range(float(c.x0), float(c.x1))), float(c.x0), float(c.x1))
		bombs.append([x, clampf(p.gy + randf_range(-20, 20), float(c.top) + 8.0, float(c.top) + BAND - 8.0), 0, true])
		Audio.cue("metal_hit", -8.0)


# ------------------------------------------------------------------ failles du temps
func _rift_tick() -> void:
	flash = maxf(0.0, flash - 0.03)
	var r: Dictionary = d.get("rift", {})
	if r.is_empty():
		return
	var on: bool = G.game.locked and G.game.wave_i in r.waves.map(func(v): return int(v))
	if not on:
		if era >= 0 and not G.game.locked:
			era = -1
			flash = 0.6
		rift_t = 240
		return
	rift_t -= 1
	if rift_t == 40:
		G.game.fx_text(G.game.cam_x + 320.0, G.game.player.gy, 100, "FAILLE !", GREEN, true)
		Audio.cue("slide", 0.0)
	if rift_t > 0:
		return
	rift_t = 430
	flash = 1.0
	G.shake = maxf(G.shake, 6.0)
	Audio.cue("metal", 2.0)
	era = (era + 1) % ERAS.size()
	G.game.fx_text(G.game.cam_x + 320.0, G.game.player.gy, 60, ERAS[era].n, ERAS[era].c, true)
	var i := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.hp <= 0 or e.state in [G.ST.DEAD, G.ST.GRABBED] or e.has_meta("falling"):
			continue
		var n := Enemy.new()
		n.setup(ERAS[era].l[i % 4])
		i += 1
		n.hp = maxi(1, roundi(n.hp_max * float(e.hp) / e.hp_max))
		n.gx = e.gx
		n.gy = e.gy
		n.facing = e.facing
		n.entering = e.entering
		G.game.world.add_child(n)
		n.sync_node()
		Tech.spawn("blink", n, n.gx, n.gy)
		e.token_release()
		e.queue_free()


# ------------------------------------------------------------------ dalles de lumière
func _tile_state(i: int) -> int:                # 0 allumée, 1 elle clignote, 2 éteinte
	var u := (t + (i % 2) * int((TILE_ON + TILE_WARN + TILE_OFF) / 2.0)) % (TILE_ON + TILE_WARN + TILE_OFF)
	return 0 if u < TILE_ON else (1 if u < TILE_ON + TILE_WARN else 2)


func _tile_at(x: float) -> int:
	var tl: Dictionary = d.get("tiles", {})
	if tl.is_empty():
		return -1
	for i in tl.x.size():
		if x >= float(tl.x[i]) and x < float(tl.x[i]) + float(tl.w):
			return i
	return -1


## Le bord solide le plus proche
func _solid_near(x: float) -> float:
	var best := x
	var bd := INF
	for s in d.get("solid", []):
		var c := clampf(x, float(s[0]) + 26.0, float(s[1]) - 26.0)
		if absf(c - x) < bd:
			bd = absf(c - x)
			best = c
	return best


func _tiles_tick() -> void:
	var tl: Dictionary = d.get("tiles", {})
	if tl.is_empty() or not _seen(float(tl.x[0]) - 300.0, float(tl.x[-1]) + 450.0):
		return
	for i in tl.x.size():
		var st := _tile_state(i)
		if st == 1 and _tile_state_at(i, t - 1) == 0 and _seen(float(tl.x[i]), float(tl.x[i]) + float(tl.w)):
			Audio.cue("metal_hit", -12.0)
	for f in _all():
		if not is_instance_valid(f) or f.gz > 0.5 or f.has_meta("falling") or f.state in [G.ST.DEAD, G.ST.JUMP, G.ST.GRABBED]:
			continue
		if f is Player and (f.lives <= 0 or not f.visible or f.invuln > 0 and f.state != G.ST.KNOCKDOWN):
			continue
		var i := _tile_at(f.gx)
		if i < 0:
			continue
		var st := _tile_state(i)
		if f is Enemy and st > 0 and f.state in [G.ST.IDLE, G.ST.WALK]:
			f.gx += 2.6 * signf(_solid_near(f.gx) - f.gx)       # ils connaissent leurs dalles
		if st == 2 and _tile_state(maxi(0, _tile_at(f.gx))) == 2 and _tile_at(f.gx) >= 0:
			if f is Player:
				f.set_meta("pit_x", _solid_near(f.gx))
			G.game.street._start_fall(f, Vector2(f.gx, f.gy), true)


func _tile_state_at(i: int, tt: int) -> int:
	var t0 := t
	t = tt
	var s := _tile_state(i)
	t = t0
	return s


## Un pickup ou un objet de démonstration : le petit robot attend que la dalle se rallume
func bot_help(p: Player, h: Dictionary) -> void:
	var here := _tile_at(p.gx)
	var next := _tile_at(p.gx + 34.0)
	if here >= 0 and _tile_state(here) > 0:
		h.attack = false
		h.super = false
		var go := 1 if next < 0 or (next != here and _tile_state(next) == 0) else -1
		h.right = go > 0
		h.left = go < 0
		h.run = true
	elif next >= 0 and next != here and h.right and (_tile_state(next) > 0 or _tile_state_at(next, t + 60) > 0):
		h.right = false


# ------------------------------------------------------------------ dessin : la ville
func _band(n: String, y: float, par: float, spd: float) -> void:
	var tx: Texture2D = tex[n]
	var w := tx.get_width() / res
	var hh := tx.get_height() / res
	var cx: float = G.game.cam_x
	var run: float = G.game.ride.dist if G.game.ride != null else 0.0
	var x := cx - fposmod(cx * par + run * spd, w) - 20.0
	while x < cx + G.GAME_W + 40.0:
		city.draw_texture_rect(tx, Rect2(x, y - hh, w, hh), false)
		x += w


func _draw_city() -> void:
	if G.game == null:
		return
	var cy: float = G.game.cam_y
	var low := -cy * 0.13                       # vue d'en haut : la ville s'enfonce
	_band("ville_loin", cy + 214.0 + low * 0.5, 0.05, 0.05)
	var y := cy + 236.0 + low
	_band("ville", y, 0.16, 0.42)
	var x: float = G.game.cam_x - 20.0
	var a := Color(0.03, 0.10, 0.13)
	var b := Color(0.10, 0.38, 0.36)
	city.draw_polygon(PackedVector2Array([Vector2(x, y - 1), Vector2(x + 700, y - 1), Vector2(x + 700, cy + 400), Vector2(x, cy + 400)]), PackedColorArray([a, a, b, b]))


# ------------------------------------------------------------------ dessin : au sol
func _ell(c: CanvasItem, o: Vector2, r: Vector2, col: Color, w := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 29:
		pts.append(o + Vector2(cos(TAU * i / 28.0) * r.x, sin(TAU * i / 28.0) * r.y))
	if w > 0.0:
		c.draw_polyline(pts, col, w)
	else:
		c.draw_colored_polygon(pts.slice(0, 28), col)


func _draw() -> void:
	if G.game == null:
		return
	var cx: float = G.game.cam_x
	var tl: Dictionary = d.get("tiles", {})
	if not tl.is_empty():
		var tx: Texture2D = tex.dalle
		for i in tl.x.size():
			var x := float(tl.x[i])
			if x > cx + G.GAME_W or x + float(tl.w) < cx:
				continue
			var st := _tile_state(i)
			var a := 0.92 + 0.08 * sin(t * 0.1 + i)
			if st == 1:
				a = 0.9 if int(t / 5.0) % 2 == 0 else 0.35
			elif st == 2:
				a = 0.10
			draw_texture_rect(tx, Rect2(x, float(tl.top) - 10.0, tx.get_width() / res, tx.get_height() / res), false, Color(1.0, 0.55, 0.5, a) if st == 1 else Color(1, 1, 1, a))
	for s in scans:
		if _seen(float(s.x0) - 100.0, float(s.x1) + 100.0):
			var c := RED if s.alarm > 0 else GREEN
			_ell(self, Vector2(s.x, s.y), CONE, Color(c, 0.22))
			_ell(self, Vector2(s.x, s.y), CONE, Color(c, 0.8), 1.5)
			_ell(self, Vector2(s.x, s.y), CONE * (0.3 + 0.7 * fmod(t * 0.02, 1.0)), Color(c, 0.4), 1.0)
	for b in bombs:
		var k := float(b[2]) / BOMB
		var r := Vector2(40, 16)
		if b[3]:
			_ell(self, Vector2(b[0], b[1]), r * (0.4 + 0.6 * k), Color(0, 0, 0, 0.2 + 0.35 * k))
			_ell(self, Vector2(b[0], b[1]), r, Color(1.0, 0.7, 0.2, 0.8), 1.5)
		else:
			_ell(self, Vector2(b[0], b[1]), r, Color(GREEN, 0.10 + 0.25 * k))
			_ell(self, Vector2(b[0], b[1]), r, Color(GREEN, 0.9), 1.5)
			_ell(self, Vector2(b[0], b[1]), r * (1.0 - k), Color(0.95, 1.0, 0.9, 0.9), 1.5)
	var z = _row_zone()
	if z != null and row_t > 0:
		var volt: bool = z.has("waves")
		var last := 96 if volt else 130
		var h := BAND / ROWS
		var y0: float = float(z.top) + h * row_i
		var x0 := maxf(cx - 10.0, float(z.x0))
		var x1 := minf(cx + G.GAME_W + 10.0, float(z.x1))
		if row_t < 60:
			var a := 0.12 + 0.2 * absf(sin(row_t * 0.2))
			draw_rect(Rect2(x0, y0, x1 - x0, h), Color(Color(0.4, 1.0, 0.9) if volt else GREEN, a))
			for q in [y0, y0 + h]:
				draw_line(Vector2(x0, q), Vector2(x1, q), Color(GREEN, 0.7), 1.0)
		elif row_t < last:
			draw_rect(Rect2(x0, y0, x1 - x0, h), Color(0.45, 1.0, 0.5, 0.34 if volt else 0.25))
			if volt:
				for q in 3:
					var pts := PackedVector2Array()
					var x := x0
					while x < x1:
						pts.append(Vector2(x, y0 + randf() * h))
						x += randf_range(10.0, 26.0)
					if pts.size() > 1:
						draw_polyline(pts, Color(0.3, 1.0, 0.6, 0.5), 4.0)
						draw_polyline(pts, Color(0.92, 1.0, 0.95, 0.95), 1.4)


# ------------------------------------------------------------------ dessin : devant les personnages
func _draw_over() -> void:
	if G.game == null:
		return
	var cx: float = G.game.cam_x
	var o := over
	# rayons des barrières : quatre traits de l'arrière à l'avant du sol
	var ls: Array = d.get("laser", [])
	for i in ls.size():
		var x := float(ls[i][0])
		if x < cx - 30.0 or x > cx + G.GAME_W + 30.0:
			continue
		var st := _laser_on(i)
		if st == 0:
			continue
		var top := float(d.laser_top)
		for zz in [16.0, 36.0, 56.0, 76.0]:
			var a := Vector2(x, top - zz)
			var b := Vector2(x, top + BAND + 6.0 - zz)
			if st == 1:
				if int(t / 4.0) % 2 == 0:
					o.draw_line(a, b, Color(RED, 0.5), 1.0)
			else:
				var j := 1.0 + 0.3 * sin(t * 0.7 + zz)
				o.draw_line(a, b, Color(GREEN, 0.28), 9.0 * j)
				o.draw_line(a, b, Color(GREEN, 0.8), 4.0 * j)
				o.draw_line(a, b, Color(0.95, 1.0, 0.95), 1.6)
	# pluie acide sur la rangée
	var z = _row_zone()
	if z != null and not z.has("waves") and row_t > 60 and row_t < 136:
		var y0: float = float(z.top) + BAND * row_i / ROWS
		for i in 90:
			var x := cx + fposmod(i * 71.3 + t * 1.7, G.GAME_W)
			var yb := y0 + fposmod(i * 13.7, BAND / ROWS)
			var u := fposmod(i * 0.37 + t * 0.06, 1.0)
			if x > float(z.x0) and x < float(z.x1):
				var y := yb - 190.0 * (1.0 - u)
				o.draw_line(Vector2(x, y - 13.0), Vector2(x, y), Color(0.55, 1.0, 0.4, 0.65), 1.4)
				if u > 0.85:
					_ell(o, Vector2(x, yb), Vector2(5, 2), Color(0.7, 1.0, 0.5, 0.6), 1.0)
	# drones et leur cône
	var dt: Texture2D = tex.drone
	for s in scans:
		if not _seen(float(s.x0) - 100.0, float(s.x1) + 100.0):
			continue
		var c := RED if s.alarm > 0 else GREEN
		var h := Vector2(s.x, 96.0 + 5.0 * sin(t * 0.05))
		o.draw_polygon(PackedVector2Array([h + Vector2(-5, 14), h + Vector2(5, 14), Vector2(s.x + CONE.x, s.y), Vector2(s.x - CONE.x, s.y)]),
			PackedColorArray([Color(c, 0.42), Color(c, 0.42), Color(c, 0.07), Color(c, 0.07)]))
		o.draw_texture_rect(dt, Rect2(h.x - dt.get_width() / res * 0.5, h.y - 20.0, dt.get_width() / res, dt.get_height() / res), false)
	# projectiles qui tombent
	for b in bombs:
		var k := float(b[2]) / BOMB
		if k < 0.45:
			continue
		var y: float = b[1] - 340.0 * (1.0 - (k - 0.45) / 0.55)
		if b[3]:
			var ct: Texture2D = tex.caisse_labo
			o.draw_texture_rect(ct, Rect2(b[0] - ct.get_width() / res * 0.5, y - ct.get_height() / res + 8.0, ct.get_width() / res, ct.get_height() / res), false)
		else:
			o.draw_line(Vector2(b[0], y - 46), Vector2(b[0], y - 8), Color(GREEN, 0.5), 7.0)
			o.draw_line(Vector2(b[0], y - 26), Vector2(b[0], y), Color(0.95, 1.0, 0.92), 3.0)
	# faille : lumière d'une autre époque, balayée de statique
	if era >= 0 or flash > 0.0:
		var c: Color = ERAS[maxi(era, 0)].c
		var r := Rect2(cx - 10.0, G.game.cam_y - 10.0, G.GAME_W + 20.0, G.GAME_H + 20.0)
		if era >= 0 and era != 3:
			o.draw_rect(r, Color(c, 0.13))
		if flash > 0.0:
			o.draw_rect(r, Color(0.8, 1.0, 0.85, flash * 0.55))
			for i in 26:
				o.draw_rect(Rect2(cx, G.game.cam_y + randf() * G.GAME_H, G.GAME_W, randf_range(1.0, 6.0)), Color(GREEN, flash * 0.4))
