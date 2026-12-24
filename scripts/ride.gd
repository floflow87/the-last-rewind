class_name Ride
extends Node2D
## LE TOIT DE LA RAME : pendant deux vagues, le métro aérien file au-dessus de la ville. Le train est immobile dans le niveau,
## c'est la ville qui défile (horizon, immeubles, garde-corps du viaduc) ; la caméra reste entre ses deux bouts.

const VMAX := 9.0
var x0 := 0.0
var x1 := 0.0
var top := 0.0
var via := 0.0               # niveau du quai et du viaduc (le toit est un peu plus bas)
var tun_wave := -1           # vague pendant laquelle la rame traverse un tunnel
var tun := Vector2(INF, INF) # entrée et sortie du tunnel, en x du niveau : elles filent vers la gauche
var tun_t := 0
var shade: Node2D = null     # la pénombre, par-dessus les personnages
var glow: Node2D = null      # et la lueur des lampes qui passent
var w0 := 0                  # première et dernière vague du trajet
var w1 := 0
var v := 0.0
var dist := 0.0
var res := 2.0
var tex := {}
var sky := false             # Cité Kairos : des plateformes qui volent, la ville est dessinée par kairos.gd
var streaks: Array = []
var gaps: Array = []         # vides à sauter : après le quai, puis entre deux voitures ([gauche, droite])
var gate := -1.0             # barrière du bout du quai : on l'enjambe, puis on saute sur le toit
var gate_w := 0.0            # elle est posée de biais : décalage entre le fond et le bord du quai
var _side := {}              # combattant -> [vide, rive (-1 gauche, 1 droite)] où il a eu les pieds en dernier
var _air := {}
var _hop_cd := {}
var _wait := {}


func setup(d: Dictionary, lvl: String, r: float) -> void:
	x0 = d.x0
	x1 = d.x1
	top = d.top
	via = d.get("via", top)
	tun_wave = int(d.get("tunnel", -1))
	w0 = int(d.from)
	w1 = int(d.to)
	res = r
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	gaps = d.get("gaps", [])
	gate = d.get("gate", -1.0)
	gate_w = d.get("gate_w", 0.0)
	sky = d.get("sky", false)
	for n in ([] if sky else ["horizon", "immeubles", "viaduc", "voie", "tunnel", "bouche"]):
		tex[n] = G.load_texture(lvl + "ride_%s.png" % n)
	for i in 14:
		streaks.append(Vector2(randf() * 700.0, randf_range(-160.0, 20.0)))


## Le trajet est commencé et la rame n'est pas encore à quai
func rolling() -> bool:
	return G.game.wave_i <= w1 and (G.game.wave_i > w0 or (G.game.wave_i == w0 and G.game.locked)) or v > 0.05


func _physics_process(_d: float) -> void:
	if G.game == null or G.game.ultra_t > 0 or G.game.rewind_t > 0:
		return
	var on: bool = G.game.wave_i <= w1 and (G.game.wave_i > w0 or (G.game.wave_i == w0 and G.game.locked))
	if on and v == 0.0:
		G.game.fx_text(G.game.cam_x + 320.0, top + 20.0, 60, "LES TERRASSES DÉCOLLENT !" if sky else "ACCROCHE-TOI !", Color(1.0, 0.82, 0.3), true)
		Audio.cue("slide" if sky else "metal", 0.0)
		G.shake = maxf(G.shake, 5.0)
	var v0 := v
	v = move_toward(v, VMAX if on else 0.0, 0.07 if on else 0.11)
	if v0 > 0.0 and v == 0.0:
		G.shake = maxf(G.shake, 4.0)
		Audio.cue("metal", -2.0)
	dist += v
	_tunnel_tick()
	_gaps_tick()
	if not sky and v > 6.0 and Engine.get_physics_frames() % 34 == 0:
		G.shake = maxf(G.shake, 1.2)       # les joints des rails
		Audio.cue("metal_hit", -22.0)
	visible = G.game.cam_x + G.GAME_W > x0 - 700.0 and G.game.cam_x < x1 + 100.0
	queue_redraw()


## Un calque qui défile sans fin, posé sur la ligne "y" (bas de l'image)
func _band(n: String, y: float, par: float, spd: float) -> void:
	var t: Texture2D = tex[n]
	var w := t.get_width() / res
	var h := t.get_height() / res
	var cx: float = G.game.cam_x
	var off := fposmod(cx * par + dist * spd, w)
	var x := cx - off - 20.0
	while x < cx + G.GAME_W + 40.0:
		draw_texture_rect(t, Rect2(x, y - h, w, h), false)
		x += w


func _draw() -> void:
	if G.game == null:
		return
	if sky:
		_draw_wind()
		return
	var cy: float = G.game.cam_y
	_band("horizon", cy * 0.75 + 130.0, 0.12, 0.05)
	_band("immeubles", cy * 0.5 + 196.0, 0.35, 0.34)
	draw_rect(Rect2(G.game.cam_x - 20, cy * 0.5 + 194.0, 700, 300), Color(0.045, 0.05, 0.08))
	_band("viaduc", via + 8.0, 1.0, 1.0)
	_draw_tunnel()
	# au fond des vides : la voie défile sous les attelages
	for g in gaps:
		var a := float(g[0])
		var b := float(g[1])
		if b < G.game.cam_x or a > G.game.cam_x + G.GAME_W:
			continue
		var t: Texture2D = tex.voie
		var tw := t.get_width() / res
		var th := t.get_height() / res
		draw_rect(Rect2(a, via + 8.0, b - a, 180.0), Color(0.02, 0.018, 0.035))
		var u := fposmod(dist * 1.6 + a, tw)
		var x := a
		while x < b:
			var w := minf(b - x, tw - u)
			draw_texture_rect_region(t, Rect2(x, top + 44.0, w, th * 1.35), Rect2(u * res, 0, w * res, t.get_height()), Color(0.95, 0.95, 1.05))
			x += w
			u = 0.0
		draw_polygon(PackedVector2Array([Vector2(a, top + 42), Vector2(b, top + 42), Vector2(b, top + 74), Vector2(a, top + 74)]),
			PackedColorArray([Color(0.02, 0.018, 0.035), Color(0.02, 0.018, 0.035), Color(0.02, 0.018, 0.035, 0.0), Color(0.02, 0.018, 0.035, 0.0)]))
		if a >= x0:
			# attelage entre deux voitures
			draw_rect(Rect2(a - 2, top + 84, b - a + 4, 9), Color(0.03, 0.03, 0.045))
			draw_rect(Rect2(a - 2, top + 85, b - a + 4, 3), Color(0.30, 0.30, 0.34))
			draw_rect(Rect2((a + b) * 0.5 - 9, top + 80, 18, 17), Color(0.03, 0.03, 0.045))
			draw_rect(Rect2((a + b) * 0.5 - 7, top + 82, 14, 5), Color(0.38, 0.36, 0.38))
			draw_rect(Rect2((a + b) * 0.5 - 7, top + 88, 14, 7), Color(0.20, 0.19, 0.23))
		for s in [[a, 12.0], [b, -12.0]]:
			# ombre portée des bouts de voiture
			draw_polygon(PackedVector2Array([Vector2(s[0], via + 8), Vector2(s[0] + s[1], via + 8), Vector2(s[0] + s[1], top + 168), Vector2(s[0], top + 168)]),
				PackedColorArray([Color(0, 0, 0, 0.7), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.7)]))
	_draw_wind()


## L'air file entre la ville et la rame
func _draw_wind() -> void:
	if v > 3.0:
		for s in streaks:
			var x: float = G.game.cam_x + 660.0 - fposmod(s.x + dist * 2.4, 720.0)
			draw_line(Vector2(x, top + s.y), Vector2(x + 26.0 + v * 3.0, top + s.y), Color(0.8, 0.9, 1.0, 0.10 * v / VMAX), 1.0)


# ------------------------------------------------------------------ le tunnel
const TUN_LEN := 9000.0      # environ 17 secondes à pleine vitesse
const LAMPS := [0.0735, 0.647, 1.353, 1.9265]      # une lampe sur deux, en largeurs de salle (l'image est suivie de son miroir)


func _tunnel_tick() -> void:
	if tun_wave < 0:
		return
	if shade == null:
		shade = Node2D.new()
		shade.z_index = 4
		shade.draw.connect(_draw_shade)
		G.game.world.add_child(shade)
		glow = Node2D.new()
		glow.z_index = 4
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = m
		glow.draw.connect(_draw_glow)
		G.game.world.add_child(glow)
	if tun.x == INF:
		if G.game.wave_i == tun_wave and G.game.locked and v > 6.0:
			tun_t += 1
		if tun_t == 60:
			G.game.fx_text(G.game.cam_x + 320.0, top + 20.0, 70, "TUNNEL !", Color(1.0, 0.82, 0.3), true)
			Audio.cue("metal", -4.0)
		if tun_t > 150:
			tun = Vector2(G.game.cam_x + 760.0, G.game.cam_x + 760.0 + TUN_LEN)
		return
	if tun.y < x0 - 800.0:
		if shade.visible:
			shade.visible = false
			glow.visible = false
		return
	var was := tun
	tun -= Vector2(v, v)
	var mid: float = G.game.cam_x + 320.0
	if (was.x > mid and tun.x <= mid) or (was.y > mid and tun.y <= mid):
		G.shake = maxf(G.shake, 5.0)        # le souffle à l'entrée et à la sortie
		Audio.cue("metal", 0.0)
	shade.queue_redraw()
	glow.queue_redraw()


## La partie de l'écran qui est sous terre (le dépôt garde sa propre lumière)
func _tun_span() -> Vector2:
	return Vector2(maxf(tun.x, G.game.cam_x - 20.0), minf(minf(tun.y, G.game.cam_x + G.GAME_W + 20.0), x1))


func _draw_tunnel() -> void:
	if tun.x == INF:
		return
	var sp := _tun_span()
	var t: Texture2D = tex.tunnel
	var w := t.get_width() / res
	var h := t.get_height() / res
	if sp.y > sp.x:
		draw_rect(Rect2(sp.x, via - 420.0, sp.y - sp.x, 430.0), Color(0.03, 0.028, 0.045))
		var x := sp.x
		while x < sp.y - 0.01:
			var u := fposmod(x - tun.x, w)
			var n := minf(w - u, sp.y - x)
			draw_texture_rect_region(t, Rect2(x, via + 8.0 - h, n, h), Rect2(u * res, 0, n * res, t.get_height()))
			x += maxf(n, 0.05)
	var b: Texture2D = tex.bouche
	var bw := b.get_width() / res
	var bh := b.get_height() / res
	if tun.x > G.game.cam_x - 100.0 and tun.x < x1:
		draw_texture_rect(b, Rect2(tun.x - 20.0, via + 8.0 - bh, bw, bh), false)
	if tun.y > G.game.cam_x - 100.0 and tun.y < x1:
		draw_set_transform(Vector2(tun.y * 2.0, 0.0), 0.0, Vector2(-1, 1))
		draw_texture_rect(b, Rect2(tun.y - 20.0, via + 8.0 - bh, bw, bh), false)
		draw_set_transform(Vector2.ZERO)


func _draw_shade() -> void:
	if tun.x == INF:
		return
	var sp := _tun_span()
	if sp.y > sp.x:
		shade.draw_rect(Rect2(sp.x, via - 420.0, sp.y - sp.x, 700.0), Color(0.03, 0.03, 0.10, 0.22))


## La lueur chaude des lampes balaie le toit et les personnages
func _draw_glow() -> void:
	if tun.x == INF:
		return
	var sp := _tun_span()
	var w: float = tex.tunnel.get_width() / res
	var base := tun.x + floorf((sp.x - tun.x) / w) * w
	while base < sp.y + 60.0:
		for k in LAMPS:
			var x: float = base + k * w * 0.5
			if x - 70.0 > sp.x and x + 70.0 < sp.y:
				var c := Color(0.55, 0.36, 0.14, 0.34)
				var o := Color(c, 0.0)
				var y0 := via - 96.0
				var y1 := top + 130.0
				glow.draw_polygon(PackedVector2Array([Vector2(x, y0), Vector2(x + 14, y0), Vector2(x + 70, y1), Vector2(x, y1)]), PackedColorArray([c, o, o, Color(c, 0.12)]))
				glow.draw_polygon(PackedVector2Array([Vector2(x, y0), Vector2(x - 14, y0), Vector2(x - 70, y1), Vector2(x, y1)]), PackedColorArray([c, o, o, Color(c, 0.12)]))
		base += w


# ------------------------------------------------------------------ les vides
const EDGE_IN := 5.0
const RIM := 4.0


## Le vide à cet endroit (marge comprise), ou -1
func gap_at(x: float, m := 0.0) -> int:
	for i in gaps.size():
		if x > float(gaps[i][0]) - m and x < float(gaps[i][1]) + m:
			return i
	return -1


## Un point d'arrivée sur du solide
func solid_x(x: float) -> float:
	var i := gap_at(x, 30.0)
	if i < 0:
		return x
	var l := float(gaps[i][0]) - 34.0
	var r := float(gaps[i][1]) + 34.0
	return l if i > 0 and x - l < r - x and l > G.arena_l + 20.0 else r


func _gaps_tick() -> void:
	if gaps.is_empty() or G.game.cam_x + G.GAME_W < gate:
		return
	for it in get_tree().get_nodes_in_group("pickups"):
		var gi := gap_at(it.gx, 14.0)
		if gi >= 0:          # un objet lâché au-dessus du vide glisse jusqu'au toit
			it.gx += 2.5 if gi == 0 or it.gx > (float(gaps[gi][0]) + float(gaps[gi][1])) * 0.5 else -2.5
			it.vx = 0.0
	for f in G.game.players + get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(f) or f.has_meta("falling") or f.state == G.ST.DEAD or f.state == G.ST.GRABBED:
			continue
		if f is Player and f.vault_t > 0:
			_air[f] = false
			continue
		var up: bool = f.gz > 0.5 or f.state in [G.ST.AIRBORNE, G.ST.JUMP] or f.get("dropping") == true
		# la barrière : impossible de la passer autrement qu'en l'enjambant
		var gate_x := gate + gate_w * clampf((f.gy - via + 6.0) / 112.0, 0.0, 1.0)
		if f.gx > gate_x - 14.0 and f.gx < float(gaps[0][0]) + EDGE_IN and f.gy < via + 130.0:
			if f is Player and f.lives > 0 and (up or f.state in [G.ST.IDLE, G.ST.WALK, G.ST.LAND]) and (f.in_x > 0 or up):
				f.vault(gate_x, float(gaps[0][1]) + 44.0, top - via)
				continue
			f.gx = gate_x - 14.0
			continue
		if up:
			_air[f] = true
			continue
		var i := gap_at(f.gx, RIM)
		if i < 0:
			_air[f] = false
			var n := _near(f.gx)
			_side[f] = [n, -1 if f.gx < float(gaps[n][0]) + 1.0 else 1]
			if f is Enemy:
				_hop_think(f)
			continue
		var a := float(gaps[i][0])
		var b := float(gaps[i][1])
		var sd := -1 if f.gx < (a + b) * 0.5 else 1
		var last: Array = _side.get(f, [-1, 0])
		if int(last[0]) == i:
			sd = int(last[1])
		if i == 0:
			sd = 1
		var inside: bool = f.gx > a + EDGE_IN and f.gx < b - EDGE_IN
		if inside and _air.get(f, false):
			_air[f] = false
			_drop(f, i, sd)
			continue
		_air[f] = false
		# au bord, on s'arrête : seul un saut raté ou une projection fait tomber
		f.gx = a - RIM if (sd < 0 if inside else f.gx < (a + b) * 0.5) else b + RIM
		if f is Enemy:
			_hop_think(f)


func _near(x: float) -> int:
	var best := 0
	for i in gaps.size():
		if absf((float(gaps[i][0]) + float(gaps[i][1])) * 0.5 - x) < absf((float(gaps[best][0]) + float(gaps[best][1])) * 0.5 - x):
			best = i
	return best


## Dans le vide : l'ennemi est éliminé, le héros perd une vie
func _drop(f: Fighter, i: int, sd: int) -> void:
	var a := float(gaps[i][0])
	var b := float(gaps[i][1])
	if f is Player:
		if a - 40.0 < G.arena_l + 14.0:
			sd = 1
		if f.invuln > 0 and f.state != G.ST.LAND and f.state != G.ST.KNOCKDOWN:
			f.gx = a - 14.0 if sd < 0 else b + 14.0
			return
		f.set_meta("pit_x", a - 40.0 if sd < 0 else b + 40.0)
	f.set_meta("gap", Vector2(a, b))
	G.game.street._start_fall(f, Vector2((a + b) * 0.5, f.gy), true)


## Le premier vide à franchir pour aller de xa à xb, ou -1
func between(xa: float, xb: float) -> int:
	var best := -1
	var bd := INF
	for i in gaps.size():
		var m := (float(gaps[i][0]) + float(gaps[i][1])) * 0.5
		if (xa < m) != (xb < m) and absf(xa - m) < bd:
			bd = absf(xa - m)
			best = i
	return best


func _hop_think(e: Enemy) -> void:
	var cd: int = _hop_cd.get(e, randi_range(15, 60))
	_hop_cd[e] = maxi(0, cd - 1)
	if cd > 0 or not (e.state in [G.ST.IDLE, G.ST.WALK]) or e.hop_t > 0 or e.entering:
		return
	var p: Fighter = e.pick_player()
	if p == null or p.state == G.ST.DEAD or p.has_meta("falling"):
		return
	var i := between(e.gx, p.gx)
	if i < 1:
		return
	var right: bool = p.gx > e.gx
	var rim := float(gaps[i][0]) - RIM if right else float(gaps[i][1]) + RIM
	if absf(e.gx - rim) > 90.0:
		# trop loin pour prendre son élan : au bout d'un moment, il vient jusqu'au bord (jamais d'ennemi oublié en face)
		_wait[e] = int(_wait.get(e, 0)) + 1
		if int(_wait[e]) > 90:
			e.gx += (2.0 if right else -2.0)
		return
	_wait[e] = 0
	e.hop_to(float(gaps[i][1]) + randf_range(26.0, 70.0) if right else float(gaps[i][0]) - randf_range(26.0, 70.0))
	_hop_cd[e] = randi_range(150, 260)


## Le petit robot de démonstration saute de voiture en voiture
func bot_help(p: Player, h: Dictionary, best: Fighter) -> void:
	if p.gx < gate - 40.0 or p.gx > x1:
		return
	var d := 0
	if best != null:
		d = signi(int(best.gx - p.gx)) if between(p.gx, best.gx) >= 1 else 0
	elif h.right:
		d = 1
	if d == 0:
		return
	var i := _near(p.gx)
	if i < 1:
		return
	var rim := float(gaps[i][0]) if d > 0 else float(gaps[i][1])
	if best != null:
		h.attack = false
		h.super = false
		h.dodge = false
		h.jump = false
		h.right = d > 0
		h.left = d < 0
	if (rim - p.gx) * d > -6.0 and (rim - p.gx) * d < 60.0:
		h.run = true
	if absf(p.gx - rim) < 16.0 and p.gz <= 0.0:
		h.jump = p.demo_frame % 6 < 3
