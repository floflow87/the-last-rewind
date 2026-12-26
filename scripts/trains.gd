class_name Trains
extends Node2D
## RAMES DE MÉTRO : chaque voie est une bande du sol. La rame est annoncée (cloche, phares, voie qui clignote), puis elle
## traverse : tout ce qui est sur la voie est emporté. Un héros y perd une vie, un ennemi est KO : on peut l'y pousser.

const WARN := 130            # préavis (images)
const SPEED := 17.0
const GAP := 4.0
var dir_lvl := ""
var tracks: Array = []       # {x0, x1, y0, y1, base, dir, every, t, st ("off", "wait", "warn", "pass"), x, node, by}
var cars: Array = []         # textures : tête, puis voitures
var widths: Array = []
var length := 0.0
var res := 2.0


func setup(list: Array, lvl: String, r: float, world: Node2D) -> void:
	dir_lvl = lvl
	res = r
	for n in ["rame_tete", "rame", "rame"]:
		var tx := G.load_texture(lvl + n + ".png")
		cars.append(tx)
		widths.append(tx.get_width() / r)
		length += tx.get_width() / r + GAP
	for d in list:
		var tk: Dictionary = d.duplicate()
		tk.t = int(d.first)
		tk.st = "wait"
		tk.x = 0.0
		tk.by = null
		tk.node = TrainCar.new()
		tk.node.setup(self, tk)
		tk.node.position = Vector2(0, float(d.base))
		world.add_child(tk.node)
		tracks.append(tk)


func _in_view(tk: Dictionary) -> bool:
	var c: float = G.game.cam_x
	return c + G.GAME_W > float(tk.x0) + 60.0 and c < float(tk.x1) - 60.0


## Une rame sur commande (le boss siffle) ; false si la voie est déjà prise
func call_train(i: int, by = null) -> bool:
	var tk: Dictionary = tracks[i]
	if tk.st in ["warn", "pass"]:
		return false
	_warn(tk)
	tk.by = by
	return true


## Voies visibles en ce moment
func here() -> Array:
	var o: Array = []
	for i in tracks.size():
		if _in_view(tracks[i]):
			o.append(i)
	return o


## La voie libre la plus proche (aucune rame lancée dessus) ; -1 s'il n'y en a pas
func free_track(x: float, y: float) -> int:
	var best := -1
	var bd := 1e9
	for i in tracks.size():
		var tk: Dictionary = tracks[i]
		var d := absf((float(tk.y0) + float(tk.y1)) * 0.5 - y)
		if tk.st == "wait" and x > float(tk.x0) + 40.0 and x < float(tk.x1) - 40.0 and d < bd:
			bd = d
			best = i
	return best


func _warn(tk: Dictionary) -> void:
	tk.st = "warn"
	tk.t = WARN
	tk.by = null
	Audio.cue("metal", -4.0)
	var side: float = G.game.cam_x + (70.0 if int(tk.dir) > 0 else G.GAME_W - 70.0)
	G.game.fx_text(side, float(tk.y1) + 60.0, 90 if float(tk.y1) - float(tk.y0) < 40.0 else 84, "ÇA ARRIVE !", G.C_DANGER, true)


func _physics_process(_d: float) -> void:
	if G.game == null or G.game.ultra_t > 0 or G.game.rewind_t > 0 or Entree.on():
		return
	for tk in tracks:
		tk.t -= 1
		match tk.st:
			"wait":
				if not _in_view(tk) or G.game.finished:
					tk.t = maxi(tk.t, 90)
				elif tk.t <= 0:
					# jamais deux rames annoncées en même temps
					var busy := tracks.any(func(o): return o != tk and o.st in ["warn", "pass"])
					if busy:
						tk.t = 60
					else:
						_warn(tk)
			"warn":
				if tk.t % 26 == 0:
					Audio.cue("metal_hit", -9.0)
				G.shake = maxf(G.shake, 0.6 + 1.6 * (1.0 - float(tk.t) / WARN))
				if tk.t <= 0:
					tk.st = "pass"
					# elle surgit du bord de l'écran ; "x" = nez de la rame
					tk.x = G.game.cam_x - 40.0 if int(tk.dir) > 0 else G.game.cam_x + G.GAME_W + 40.0
					Audio.cue("slide", 4.0)
					Audio.cue("metal", 2.0)
			"pass":
				tk.x += SPEED * int(tk.dir)
				G.shake = maxf(G.shake, 2.4)
				if tk.t % 12 == 0:
					Audio.cue("metal_hit", -8.0)
				_run_over(tk)
				var tail: float = tk.x - length * int(tk.dir)
				if (int(tk.dir) > 0 and tail > G.game.cam_x + G.GAME_W + 60.0) or (int(tk.dir) < 0 and tail < G.game.cam_x - 60.0):
					tk.st = "wait"
					tk.t = int(tk.every) + randi_range(-60, 120)
		tk.node.queue_redraw()
	queue_redraw()


func _on(tk: Dictionary, x: float, y: float) -> bool:
	return y >= float(tk.y0) - 2.0 and y <= float(tk.y1) and x > float(tk.x0) and x < float(tk.x1)


func _run_over(tk: Dictionary) -> void:
	var a: float = minf(tk.x, tk.x - length * int(tk.dir))
	var b: float = maxf(tk.x, tk.x - length * int(tk.dir))
	for f in G.game.players + get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(f) or f.hp <= 0 or f.state == G.ST.DEAD or f.gz > 110.0 or f.has_meta("falling"):
			continue
		if f.gx < a or f.gx > b or not _on(tk, f.gx, f.gy):
			continue
		if f is Player and (f.invuln > 0 or not f.visible or f.lives <= 0):
			continue
		if f is Enemy and (f.entering or f.cell_t > 0 or f.dropping):
			continue
		if f.is_in_group("players"):
			_smash_player(f, tk)
		elif f.is_boss:
			if f.get_meta("train_t", -999) < Engine.get_physics_frames() - 120:
				f.set_meta("train_t", Engine.get_physics_frames())
				f.train_hit(int(tk.dir))
		else:
			_smash_enemy(f, tk)
	# le mobilier posé sur la voie vole en éclats
	for p in get_tree().get_nodes_in_group("props"):
		if is_instance_valid(p) and not p.broken and p.gx > a and p.gx < b and _on(tk, p.gx, p.gy):
			p._break(int(tk.dir))


func _smash_player(p: Player, tk: Dictionary) -> void:
	if p.held != null and is_instance_valid(p.held):
		p.held.state = G.ST.IDLE
		p.held = null
	_fly(p, tk)
	p.hp = 0
	G.combo = 0
	G.shake = maxf(G.shake, 9.0)
	Audio.hit(2, p, true, false, true, "")
	G.game.fx_spark(p.gx, p.gy + 1, 40, true, p)
	G.game.fx_text(clampf(p.gx, G.game.cam_x + 90.0, G.game.cam_x + G.GAME_W - 90.0), p.gy - 50, 80, "UNE VIE PERDUE !", G.C_DANGER, true)
	if G.demo:
		print("[rame] un héros emporté en x=%d" % int(p.gx))


func _smash_enemy(e: Enemy, tk: Dictionary) -> void:
	e._spec_stop()
	_fly(e, tk)
	e.hp = 0
	G.shake = maxf(G.shake, 5.0)
	Audio.hit(2, e, true, false, true, "")
	G.game.fx_spark(e.gx, e.gy + 1, 40, true, e)
	G.game.fx_text(e.gx, e.gy - 30, 70, "PRENDS LE MÉTRO !", Color(1.0, 0.82, 0.3))
	if G.demo:
		print("[rame] ennemi emporté en x=%d (%s)" % [int(e.gx), e.kind])


func _fly(f: Fighter, tk: Dictionary) -> void:
	f.token_release()
	f.move = null
	f.state = G.ST.AIRBORNE
	f.juggles = 0
	f.bounced = false
	f.gz = maxf(f.gz, 2.0)
	f.vz = 7.5
	f.vx = 6.5 * int(tk.dir)
	f.facing = -int(tk.dir)
	f.hit_flash = 10


# ------------------------------------------------------------------ pour l'IA
## Une rame est annoncée ou passe sur cette voie
func danger(x: float, y: float) -> bool:
	for tk in tracks:
		if tk.st in ["warn", "pass"] and _on(tk, x, y):
			return true
	return false


## Même endroit, ramené hors des voies
func safe_y(x: float, y: float) -> float:
	for tk in tracks:
		if _on(tk, x, y) or (x > float(tk.x0) and x < float(tk.x1) and absf(y - (float(tk.y0) + float(tk.y1)) * 0.5) < 12.0):
			var r = G.floor_region(x, y)
			if r == null:
				return y
			return float(tk.y1) + 8.0 if float(tk.y0) < float(r.top) + 10.0 else float(tk.y0) - 8.0
	return y


# ------------------------------------------------------------------ préavis au sol, sous les personnages
func _draw() -> void:
	for tk in tracks:
		if not (tk.st in ["warn", "pass"]):
			continue
		var c: float = G.game.cam_x
		var x0 := maxf(float(tk.x0), c - 10.0)
		var x1 := minf(float(tk.x1), c + G.GAME_W + 10.0)
		if x1 <= x0:
			continue
		var y0: float = tk.y0
		var h: float = float(tk.y1) - y0
		var k := 1.0 - clampf(float(tk.t) / WARN, 0.0, 1.0) if tk.st == "warn" else 1.0
		var pulse := 0.5 + 0.5 * sin(frame_t() * (0.18 + 0.25 * k))
		draw_rect(Rect2(x0, y0, x1 - x0, h), Color(1.0, 0.16, 0.1, 0.10 + 0.20 * pulse))
		draw_rect(Rect2(x0, y0, x1 - x0, 1.5), Color(1.0, 0.35, 0.2, 0.5 + 0.4 * pulse))
		draw_rect(Rect2(x0, y0 + h - 1.5, x1 - x0, 1.5), Color(1.0, 0.35, 0.2, 0.5 + 0.4 * pulse))
		if tk.st != "warn":
			continue
		# chevrons dans le sens de la marche
		var d := int(tk.dir)
		var my := y0 + h * 0.5
		var sh := fmod(frame_t() * 3.0, 80.0) * d
		var x := floorf(x0 / 80.0) * 80.0 - 80.0
		while x < x1 + 80.0:
			var q := x + sh
			if q > x0 + 12.0 and q < x1 - 12.0:
				var col := Color(1.0, 0.85, 0.4, 0.35 + 0.4 * pulse)
				draw_line(Vector2(q - 6 * d, my - 7), Vector2(q + 4 * d, my), col, 3.0)
				draw_line(Vector2(q + 4 * d, my), Vector2(q - 6 * d, my + 7), col, 3.0)
			x += 80.0
		# les phares balaient la voie avant la rame
		var hx := x0 if d > 0 else x1
		var reach := (120.0 + 460.0 * k) * d
		var lit := Color(1.0, 0.92, 0.65, 0.5 * k)
		draw_polygon(PackedVector2Array([Vector2(hx, y0 + 2), Vector2(hx + reach, y0 - 4), Vector2(hx + reach, y0 + h + 4), Vector2(hx, y0 + h - 2)]),
			PackedColorArray([lit, Color(lit, 0.0), Color(lit, 0.0), lit]))


func frame_t() -> float:
	return float(Engine.get_physics_frames())
