class_name Ambient
extends Node2D
## DÉCOR VIVANT : flammes animées sur les barils en feu peints dans le décor,
## braises qui montent, fumée, lueur vacillante, cendres qui flottent devant la caméra.

# position (x, haut du baril) des feux repérés dans le décor peint (unités de jeu)
const FIRES_FERRAILLES := [[65, 214], [457, 214], [961, 214], [1732, 215], [3737, 219],
	[4133, 220], [4634, 220], [5193, 210], [5515, 209], [2290, 189]]

var FIRES: Array = []      # feux de la Strate (seulement Les Ferrailles)
var vents: Array = []      # [x, y, tuyau ?] bouches d'aération, clims et tuyaux qui fument
var steam: Array = []      # [x, y, vx, vy, rayon, âge, durée, sorte, croissance]
const ASHTRAY := Vector2(8130, 212)   # cendrier posé sur le bidon, salle du boss (Néon-Boulevard)
var dry: Array = []        # [x0, x1] des intérieurs : il n'y pleut pas
var rain: Array = []       # Néon-Boulevard : pluie [x écran, y, vitesse, longueur, profondeur, y d'impact, teinte]
var splashes: Array = []   # éclaboussures : [x, y, âge, taille, teinte, devant ?]
var dusty := false         # Les Jardins Suspendus : ni pluie ni brouillard, de la poussière dorée
var front: Node2D = null   # pluie proche, dessinée devant les personnages
var wind := -0.25          # inclinaison de la pluie (rafales)
const RAIN_N := 320
const RAIN_SPLIT := 0.55   # au-delà de cette profondeur, la goutte passe devant les personnages
var t := 0
var embers: Array = []     # [x, y, vx, vy, vie, vie_max]
var smoke: Array = []      # [x, y, rayon, vie, vie_max]
var ash: Array = []        # cendres en suspension sur tout l'écran
var glow: Node2D           # lueurs additives
var neons: Array = []      # [x0, y0, x1, y1] des tags néon roses peints
var neon_state: Array = [] # [intensité, minuteur de panne]
var puddles: Array = []    # [x, y, cyan?] points lumineux des flaques
var ripples: Array = []    # [x, y, âge, cyan]
var glints: Array = []     # reflets qui glissent : [x, y, âge, durée, cyan]
var fences: Array = []     # [x0, x1] des clôtures barbelées (étincelles)
var sparks: Array = []     # [x, y, vx, vy, âge]
var arcs: Array = []       # [x, y, âge] éclairs électriques
var flashes: Array = []    # [x, y, âge]
var spouts: Array = []     # gouttières qui coulent : [x, y bouche, y arrivée] (Le Bas-Port)
var pump: Dictionary = {}  # salle des pompes (boss du Bas-Port) : chutes d'eau, canal, rambarde, cendrier
var fog: Array = []        # Le Bas-Port : nappes de brouillard [x écran, y, rayon, vitesse, phase, devant ?]


func _ready() -> void:
	glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat
	glow.draw.connect(_draw_glow)
	add_child(glow)
	var dir := G.lvl_dir()
	var ferr := dir.ends_with("/ferrailles/")
	if ferr:
		FIRES = FIRES_FERRAILLES
	var d: Dictionary = G.load_json(dir + "ambient.json")
	neons = d.get("neons", [])
	if d.has("fires"):
		FIRES = d.fires
	vents = d.get("vents", [])
	if FileAccess.file_exists(dir + "world.json"):
		# fumée qui sort des grilles et des plaques d'égout de la rue, et du cendrier du repaire de la Reine
		var wd: Dictionary = G.load_json(dir + "world.json")
		spouts = wd.get("spouts", [])
		pump = wd.get("pump_room", {})
		for a in pump.get("ashtrays", []):
			vents.append([float(a[0]), float(a[1]), 4])
		if wd.get("weather", "") != "fog":      # (les trappes du port ne fument pas)
			for g in wd.get("drains", []):
				vents.append([float(g[0]), float(g[1]) - 2.0, 2])
			for m in wd.get("manholes", []):
				vents.append([float(m[0]), float(m[1]) - 3.0, 2])
		if wd.has("garage") and pump.is_empty():
			vents.append([ASHTRAY.x, ASHTRAY.y, 3])
	puddles = d.get("puddles", [])
	for n in neons:
		# néon à moitié cassé (6e valeur) : éteint, il ne se rallume que par à-coups
		neon_state.append([0.0 if n.size() > 5 else 1.0, randi_range(60, 400)])
	var meta: Dictionary = G.load_json(dir + "level.json")
	for z in meta.zones:
		if z.name == "04_grillage":
			fences.append([float(z.x) + 10, float(z.x) + float(z.w) - 10])
	if FileAccess.file_exists(dir + "world.json"):
		dry = G.load_json(dir + "world.json").get("interiors", [])
	var weather: String = G.load_json(dir + "world.json").get("weather", "") if FileAccess.file_exists(dir + "world.json") else ""
	var foggy := weather == "fog"
	dusty = weather == "dust"
	if foggy:
		# brouillard du port : de grandes nappes bleu-vert qui dérivent, au fond et au ras du quai devant les personnages
		for i in 34:
			var near := i % 3 == 0
			fog.append([randf() * (G.GAME_W + 300) - 150, randf_range(250, 350) if near else randf_range(110, 300),
				randf_range(70, 150), randf_range(0.08, 0.3) * (1.6 if near else 1.0), randf() * TAU, near])
		front = Node2D.new()
		front.draw.connect(_draw_front)
	elif not ferr and not dusty:
		for i in RAIN_N:
			var r := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0]
			_rain_spawn(r)
			r[1] = randf_range(-40.0, r[5])
			rain.append(r)
		front = Node2D.new()
		front.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		front.draw.connect(_draw_front)
	for i in (70 if ferr or dusty else 0):
		ash.append([randf() * G.GAME_W, randf() * G.GAME_H, randf_range(-0.25, 0.1), randf_range(-0.15, 0.1), randf() * TAU])


func _cam_y() -> float:
	return G.game.cam.position.y if G.game != null and G.game.cam != null else 0.0


func _cam_x() -> float:
	return G.game.cam.position.x if G.game != null and G.game.cam != null else 0.0


func _physics_process(_d: float) -> void:
	t += 1
	var cx := _cam_x()
	for f in FIRES:
		if f[0] < cx - 60 or f[0] > cx + G.GAME_W + 60:
			continue
		if randf() < 0.35:
			embers.append([f[0] + randf_range(-6, 6), f[1] - randf_range(4, 12), randf_range(-0.3, 0.3), randf_range(-1.4, -0.6), 0, randi_range(40, 90)])
		if t % 9 == 0:
			smoke.append([f[0] + randf_range(-3, 3), f[1] - 20, randf_range(3, 5), 0, randi_range(90, 140)])
	for e in embers:
		e[4] += 1
		e[0] += e[2] + sin((t + e[5]) * 0.12) * 0.25
		e[1] += e[3]
		e[3] *= 0.992
	embers = embers.filter(func(e): return e[4] < e[5])
	for s in smoke:
		s[3] += 1
		s[1] -= 0.35
		s[0] += 0.12 + sin((t + s[4]) * 0.03) * 0.15
		s[2] += 0.09
	smoke = smoke.filter(func(s): return s[3] < s[4])
	_tick_neons(cx)
	_tick_puddles(cx)
	_tick_sparks(cx)
	if not rain.is_empty():
		_tick_rain(cx)
	for f in fog:
		f[0] -= f[3]
		if f[0] < -170:
			f[0] += G.GAME_W + 340
	if front != null and not fog.is_empty():
		front.modulate = get_parent().modulate
		front.queue_redraw()
	for a in ash:
		a[0] += a[2] + sin(t * 0.02 + a[4]) * 0.15
		a[1] += a[3] + cos(t * 0.017 + a[4]) * 0.08
		a[0] = fposmod(a[0], G.GAME_W)
		a[1] = fposmod(a[1], G.GAME_H)
	queue_redraw()
	glow.queue_redraw()


func _flicker(seed: float) -> float:
	return 0.5 + 0.3 * sin(t * 0.31 + seed) + 0.2 * sin(t * 0.73 + seed * 2.3)


func _tongue(x: float, y: float, w: float, h: float, ph: float, col: Color) -> void:
	var sway := sin(t * 0.21 + ph) * w * 0.6
	var pts := PackedVector2Array([
		Vector2(x - w, y),
		Vector2(x - w * 0.8 + sway * 0.3, y - h * 0.45),
		Vector2(x + sway, y - h),
		Vector2(x + w * 0.8 + sway * 0.5, y - h * 0.4),
		Vector2(x + w, y)])
	draw_colored_polygon(pts, col)


func _draw() -> void:
	var cx := _cam_x()
	# fumée derrière les flammes
	for s in smoke:
		var k: float = float(s[3]) / s[4]
		draw_circle(Vector2(s[0], s[1]), s[2], Color(0.16, 0.12, 0.16, 0.35 * (1.0 - k) * minf(1.0, k * 6.0)))
	# flammes
	for f in FIRES:
		var x: float = f[0]
		if x < cx - 60 or x > cx + G.GAME_W + 60:
			continue
		if f.size() > 2:
			continue            # brasero : sa flamme peinte est animée (Living)
		var y: float = f[1]
		var fl := _flicker(x)
		for i in 5:
			var ox := (i - 2) * 3.2
			var ph := x * 0.1 + i * 1.7
			var h := 13.0 + 7.0 * sin(t * 0.37 + ph) + 5.0 * fl - absf(ox) * 0.9
			_tongue(x + ox, y, 3.6, h, ph, Color(0.86, 0.22, 0.08, 0.9))
		for i in 3:
			var ox := (i - 1) * 2.6
			var ph := x * 0.13 + i * 2.1
			var h := 9.0 + 5.0 * sin(t * 0.43 + ph) + 3.0 * fl
			_tongue(x + ox, y, 2.6, h, ph + 1.0, Color(1.0, 0.55, 0.12, 0.95))
		_tongue(x, y, 2.0, 6.0 + 3.0 * sin(t * 0.5 + x), x, Color(1.0, 0.9, 0.5, 1.0))
	_draw_extras()
	# braises
	for e in embers:
		var k: float = float(e[4]) / e[5]
		var c := Color(1.0, 0.75 - k * 0.4, 0.3 - k * 0.2, 1.0 - k)
		draw_rect(Rect2(roundf(e[0]), roundf(e[1]), 1, 1), c)
	# vapeur des clims et des tuyaux
	for p in steam:
		var k: float = float(p[5]) / p[6]
		var a: float = (1.0 - k) * minf(1.0, k * 6.0)
		var pos := Vector2(p[0], p[1])
		if p[7] == 5:
			# filet continu : une bouffée par image, qui s'étale et pâlit en montant
			_disc(pos, p[4], Color(0.78, 0.8, 0.88, 0.17 * a))
			continue
		if p[7] == 3:
			# fumée de cigarette : fine, bleutée
			_disc(pos, p[4], Color(0.8, 0.82, 0.9, 0.3 * a))
			continue
		# bouffée douce : un halo large et un cœur plus dense, teinté par les néons
		var tint := Color(0.82, 0.76, 0.9) if p[7] != 2 else Color(0.78, 0.8, 0.88)
		_disc(pos, p[4] * 1.6, Color(tint, 0.07 * a))
		_disc(pos, p[4], Color(tint, 0.15 * a))
		_disc(pos + Vector2(-p[4] * 0.3, -p[4] * 0.25), p[4] * 0.55, Color(tint.lightened(0.15), 0.1 * a))
	_draw_spouts(cx)
	_draw_pump(cx)
	# pluie lointaine et moyenne : derrière les personnages
	_draw_rain(self, cx, false)
	_draw_fog(self, cx, false)
	# cendres qui flottent devant la caméra (repère écran)
	for a in ash:
		var p := Vector2(cx + a[0], _cam_y() + a[1])
		var al := 0.25 + 0.2 * sin(t * 0.05 + a[4])
		if dusty:
			# Les Jardins : poussière d'or dans le couchant
			draw_rect(Rect2(p, Vector2(1, 1)), Color(1.0, 0.84, 0.45, al + 0.1))
			continue
		if int(a[4] * 10) % 4 == 0:
			draw_rect(Rect2(p, Vector2(1, 1)), Color(1.0, 0.6, 0.3, al + 0.2))
		else:
			draw_rect(Rect2(p, Vector2(1, 1)), Color(0.75, 0.7, 0.72, al))


static var _disc_tex: Texture2D


## Disque plein (vapeur) : un seul carré texturé au lieu d'un cercle découpé en dizaines de triangles,
## même forme et même couleur, bien moins cher à dessiner quand il y en a des centaines par image
func _disc(c: Vector2, r: float, col: Color) -> void:
	if _disc_tex == null:
		var n := 128
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var h := n / 2.0
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - h, y + 0.5 - h).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(h - d, 0.0, 1.0)))
		_disc_tex = ImageTexture.create_from_image(img)
	draw_texture_rect(_disc_tex, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), false, col)


## Salle des pompes : l'eau qui jaillit des trois bouches et file dans le canal, derrière la rambarde peinte
func _pump_hidden(x: float, y: float) -> bool:
	var rl: Array = pump.get("rail", [0, 0])
	if y >= rl[0] and y <= rl[1]:
		return true
	for po in pump.get("posts", []):
		if x >= po[0] and x <= po[1]:
			return true
	return false


func _draw_pump(cx: float) -> void:
	if pump.is_empty():
		return
	var ch: Array = pump.channel
	if ch[1] < cx - 20 or ch[0] > cx + G.GAME_W + 20:
		return
	for f in pump.falls:
		var x0: float = f[0]
		var x1: float = f[1]
		var y0: float = f[2]
		var y1: float = f[3]
		# rideau d'eau : chaque colonne a ses filets clairs qui descendent, à sa propre vitesse
		for xi in range(int(x0), int(x1)):
			var x := float(xi)
			var hsh := fmod(sin(xi * 12.9898) * 43758.5453, 1.0)
			hsh = absf(hsh)
			var spd := 1.4 + hsh * 0.9
			for yi in range(int(y0), int(y1)):
				var y := float(yi)
				if _pump_hidden(x, y):
					continue
				var v := fmod(y - t * spd + hsh * 40.0, 7.0)
				if v < 0.0:
					v += 7.0
				if v < 2.2:
					var k := (y - y0) / (y1 - y0)
					draw_rect(Rect2(x, y, 1, 1), Color(0.78, 0.95, 1.0, (0.28 + 0.3 * k) * (1.0 - v / 2.2)))
		# écume au pied de la chute : gerbes blanches qui sautent et retombent
		var w := x1 - x0
		for j in 14:
			var ph := fmod(t * (0.045 + (j % 4) * 0.008) + j * 0.29, 1.0)
			var px := x0 + fmod(j * 7.31, w) + (ph - 0.5) * 3.0
			var py := y1 - 1.0 - sin(ph * PI) * (2.0 + (j % 3) * 1.6)
			if not _pump_hidden(px, py):
				draw_rect(Rect2(roundf(px), roundf(py), 1, 1), Color(0.92, 1.0, 1.0, 0.85 * (1.0 - ph)))
		# brume qui monte de l'impact
		for j in 3:
			var ph := fmod(t * 0.006 + j * 0.33, 1.0)
			var mx := x0 + w * (0.25 + 0.25 * j) + sin(t * 0.02 + j) * 2.0
			draw_circle(Vector2(mx, y1 - 2.0 - ph * 12.0), 3.0 + ph * 5.0, Color(0.7, 0.92, 0.95, 0.07 * sin(ph * PI)))
	# le canal : reflets qui filent vers la droite, plus agités près des chutes
	var cw: float = ch[1] - ch[0]
	for i in 70:
		var sp := 0.25 + (i % 5) * 0.07
		var x: float = ch[0] + fmod(i * 53.7 + t * sp, cw)
		var y: float = ch[2] + 1.0 + fmod(i * 3.7, ch[3] - ch[2] - 2.0)
		var ln := 2.0 + (i % 4)
		var a := 0.22 + 0.18 * sin(t * 0.08 + i)
		if a <= 0.02:
			continue
		for d in int(ln):
			var xx := roundf(x + d)
			var yy := roundf(y + sin((xx + t * 0.6) * 0.3) * 0.6)
			if not _pump_hidden(xx, yy) and xx < ch[1]:
				draw_rect(Rect2(xx, yy, 1, 1), Color(0.72, 0.95, 1.0, a))


## Eau qui tombe d'une gouttière : filet qui ondule, reflets qui descendent, éclaboussures et ronds dans l'eau
func _draw_spouts(cx: float) -> void:
	for sp in spouts:
		var x: float = sp[0]
		if x < cx - 40 or x > cx + G.GAME_W + 40:
			continue
		var y0: float = sp[1]
		var y1: float = sp[2]
		var n := int((y1 - y0) / 2.0)
		# le filet : trois brins qui ondulent un peu, plus large en bas
		for strand in 3:
			var pts := PackedVector2Array()
			for i in n + 1:
				var y := y0 + i * 2.0
				var k := float(i) / n
				var w := 0.6 + k * 1.4
				pts.append(Vector2(x + (strand - 1) * w + sin(t * 0.45 + y * 0.35 + strand * 2.0) * (0.3 + k * 0.6), y))
			draw_polyline(pts, Color(0.62, 0.86, 0.95, [0.35, 0.6, 0.35][strand]), 1.0)
		# reflets qui glissent vers le bas
		for j in 4:
			var yy := y0 + fmod(t * 2.2 + j * (y1 - y0) / 4.0, y1 - y0)
			draw_rect(Rect2(x - 0.5 + sin(t * 0.45 + yy * 0.35) * 0.5, yy, 1.0, 2.5), Color(0.92, 0.98, 1.0, 0.8))
		# éclaboussures à l'arrivée
		for j in 6:
			var ph := fmod(t * 0.07 + j * 0.37, 1.0)
			var dir := -1.0 if j % 2 == 0 else 1.0
			var px := x + dir * (1.0 + ph * (4.0 + j))
			var py := y1 - sin(ph * PI) * (3.0 + (j % 3) * 1.5)
			draw_rect(Rect2(px, py, 1, 1), Color(0.8, 0.94, 1.0, 0.85 * (1.0 - ph)))
		# ronds dans l'eau du tonneau
		for j in 2:
			var ph := fmod(t * 0.025 + j * 0.5, 1.0)
			draw_set_transform(Vector2(x, y1 + 1.0), 0.0, Vector2(1.0, 0.3))
			draw_arc(Vector2.ZERO, 2.0 + ph * 9.0, 0, TAU, 18, Color(0.75, 0.92, 1.0, 0.5 * (1.0 - ph)), 1.0)
			draw_set_transform(Vector2.ZERO)


func _draw_glow() -> void:
	var cx := _cam_x()
	_draw_glow_extras()
	for f in FIRES:
		var x: float = f[0]
		if x < cx - 90 or x > cx + G.GAME_W + 90:
			continue
		var y: float = f[1]
		var fl := _flicker(x)
		var a := 0.10 + 0.06 * fl
		for r in [60.0, 40.0, 22.0]:
			_halo(glow, Vector2(x, y - 8), r * (0.95 + 0.08 * fl) * 1.25, Color(0.9, 0.35, 0.08, a * 2.0))
		# reflet au sol
		glow.draw_set_transform(Vector2(x, y + 62.0 if dusty else 252.0), 0.0, Vector2(1.0, 0.25))
		glow.draw_circle(Vector2.ZERO, 46.0 * (0.9 + 0.1 * fl), Color(0.8, 0.3, 0.06, a * 0.8))
		glow.draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------ néons qui grésillent
func _tick_steam(cx: float) -> void:
	for v in vents:
		if v[0] < cx - 60 or v[0] > cx + G.GAME_W + 60:
			continue
		var kd: int = int(v[2])
		match kd:
			0:   # toits : clims et cheminées, panaches épais
				if randf() < 0.22:
					steam.append([v[0] + randf_range(-4, 4), v[1], randf_range(0.05, 0.3), randf_range(-0.6, -0.35), randf_range(3.5, 5.5), 0, randi_range(90, 140), 0, 0.07])
			1:   # tuyaux le long des murs : petits jets de côté
				if randf() < 0.09:
					var side := 1.0 if randf() < 0.5 else -1.0
					steam.append([v[0] + randf_range(-3, 3), v[1], randf_range(0.2, 0.45) * side, randf_range(-0.4, -0.2), randf_range(2.5, 4.0), 0, randi_range(80, 120), 1, 0.09])
			2:   # grilles et plaques d'égout : vapeur qui rampe puis monte
				if randf() < 0.14:
					steam.append([v[0] + randf_range(-10, 10), v[1], randf_range(-0.15, 0.15), randf_range(-0.45, -0.25), randf_range(3.0, 5.0), 0, randi_range(90, 140), 2, 0.13])
			3:   # cendrier : un mince filet de fumée (bien moins que le reste)
				if randf() < 0.07:
					steam.append([v[0] + randf_range(-2, 2), v[1], randf_range(-0.04, 0.04), randf_range(-0.32, -0.22), randf_range(0.8, 1.3), 0, randi_range(70, 110), 3, 0.025])
			4:   # cendrier du capitaine : un filet continu qui ondule et part vers la gauche, comme la fumée peinte
				steam.append([v[0] + randf_range(-0.3, 0.3), v[1], randf_range(-0.1, -0.05), randf_range(-0.3, -0.26), 0.7, 0, randi_range(130, 170), 5, 0.02])
	for p in steam:
		p[5] += 1
		var sway: float = 0.35 if p[7] == 3 else (0.22 if p[7] == 5 else 0.12)
		p[0] += p[2] + sin((t + p[6]) * 0.05) * sway
		p[1] += p[3]
		p[3] *= 0.996
		p[4] += p[8]
	steam = steam.filter(func(p): return p[5] < p[6])


func _tick_neons(_cx: float) -> void:
	_tick_steam(_cx)
	for i in neon_state.size():
		if neons[i].size() > 5:
			var b = neon_state[i]
			# cassé : noir la plupart du temps, puis deux ou trois éclairs secs
			b[1] -= 1
			if b[1] <= 0:
				if b[0] > 0.0:
					b[0] = 0.0
					b[1] = randi_range(5, 160) if randf() < 0.7 else randi_range(200, 500)
				else:
					b[0] = 0.8
					b[1] = randi_range(2, 5)
	for i in neon_state.size():
		if neons[i].size() > 5:
			continue
		var st = neon_state[i]
		st[1] -= 1
		if st[1] <= 0:
			if st[0] >= 0.99 and randf() < 0.6:
				# panne : clignotements rapides pendant 10 à 30 images
				st[1] = randi_range(10, 30)
				st[0] = 0.0
			else:
				st[0] = 1.0
				st[1] = randi_range(90, 420)
		elif st[0] < 0.99:
			st[0] = 1.0 if randf() < 0.35 else 0.0   # grésillement pendant la panne


# ------------------------------------------------------------------ flaques : reflets + gouttes
func _tick_puddles(cx: float) -> void:
	if puddles.is_empty():
		return
	var vis: Array = []
	for i in 6:
		var p = puddles[randi() % puddles.size()]
		if p[0] > cx - 10 and p[0] < cx + G.GAME_W + 10:
			vis.append(p)
	if vis.size() > 0 and randf() < 0.10:
		var p = vis[0]
		ripples.append([p[0], p[1], 0, p[2]])
	if vis.size() > 1 and randf() < 0.22:
		var p = vis[1]
		glints.append([p[0], p[1], 0, randi_range(30, 60), p[2]])
	for r in ripples:
		r[2] += 1
	ripples = ripples.filter(func(r): return r[2] < 45)
	for gl in glints:
		gl[2] += 1
		gl[0] += 0.12
	glints = glints.filter(func(gl): return gl[2] < gl[3])


# ------------------------------------------------------------------ câbles : étincelles
func _tick_sparks(cx: float) -> void:
	if randf() < 0.012:
		var cands: Array = []
		for f in fences:
			var x0 := maxf(f[0], cx + 10)
			var x1 := minf(f[1], cx + G.GAME_W - 10)
			if x1 > x0:
				cands.append([x0, x1])
		if cands.size() > 0:
			var c = cands[randi() % cands.size()]
			var x := randf_range(c[0], c[1])
			var y := 172.0 + randf_range(-2, 2)
			flashes.append([x, y, 0])
			arcs.append([x, y, 0])
			for i in randi_range(8, 14):
				sparks.append([x, y, randf_range(-1.6, 1.6), randf_range(-1.8, 0.4), 0])
	for sp in sparks:
		sp[4] += 1
		sp[0] += sp[2]
		sp[1] += sp[3]
		sp[3] += 0.12
	sparks = sparks.filter(func(sp): return sp[4] < 34 and sp[1] < 250)
	for a in arcs:
		a[2] += 1
	arcs = arcs.filter(func(a): return a[2] < 6)
	for f in flashes:
		f[2] += 1
	flashes = flashes.filter(func(f): return f[2] < 10)


func _draw_extras() -> void:
	# gouttes dans les flaques : cercles écrasés qui s'élargissent
	for r in ripples:
		var k: float = r[2] / 45.0
		var col := Color(0.55, 1.0, 0.95, 0.55 * (1.0 - k)) if r[3] else Color(1.0, 0.7, 0.4, 0.5 * (1.0 - k))
		draw_set_transform(Vector2(r[0], r[1]), 0.0, Vector2(1.0, 0.3))
		draw_arc(Vector2.ZERO, 2.0 + k * 11.0, 0, TAU, 20, col, 1.0)
		if k > 0.25:
			draw_arc(Vector2.ZERO, (k - 0.25) * 9.0, 0, TAU, 16, Color(col, col.a * 0.6), 1.0)
	draw_set_transform(Vector2.ZERO)
	# éclairs électriques sur le barbelé
	for a in arcs:
		var pts := PackedVector2Array()
		var x: float = a[0] - 8
		for i in 7:
			pts.append(Vector2(x + i * 2.7, a[1] + randf_range(-2.5, 2.5)))
		draw_polyline(pts, Color(0.85, 0.95, 1.0, 1.0 - a[2] / 6.0), 1.0)
	for sp in sparks:
		var k: float = sp[4] / 34.0
		draw_line(Vector2(sp[0], sp[1]), Vector2(sp[0] - sp[2] * 1.5, sp[1] - sp[3] * 1.5), Color(1.0, 0.95 - k * 0.4, 0.6 - k * 0.5, 1.0 - k), 1.0)


func _draw_glow_extras() -> void:
	var cx := _cam_x()
	for i in neons.size():
		var n = neons[i]
		if n[2] < cx - 40 or n[0] > cx + G.GAME_W + 40:
			continue
		var on: float = neon_state[i][0]
		if on <= 0.0:
			continue
		var c := Vector2((n[0] + n[2]) / 2.0, (n[1] + n[3]) / 2.0)
		var rx: float = (n[2] - n[0]) / 2.0 + 10.0
		var ry: float = (n[3] - n[1]) / 2.0 + 8.0
		var pulse := 0.85 + 0.15 * sin(t * 0.09 + n[0])
		glow.draw_set_transform(c, 0.0, Vector2(1.0, ry / rx))
		var cyan: bool = n.size() > 4 and n[4] == 1
		glow.draw_circle(Vector2.ZERO, rx * 1.25, Color(0.1, 0.7, 0.9, 0.09 * pulse) if cyan else Color(0.9, 0.1, 0.55, 0.10 * pulse))
		glow.draw_circle(Vector2.ZERO, rx * 0.85, Color(0.2, 0.85, 1.0, 0.12 * pulse) if cyan else Color(1.0, 0.2, 0.6, 0.14 * pulse))
		glow.draw_set_transform(Vector2.ZERO)
	# reflets qui glissent sur l'eau
	for gl in glints:
		var k: float = float(gl[2]) / gl[3]
		var a := sin(k * PI) * 0.55
		var col := Color(0.4, 1.0, 0.95, a) if gl[4] else Color(1.0, 0.6, 0.25, a)
		glow.draw_line(Vector2(gl[0] - 4, gl[1]), Vector2(gl[0] + 4, gl[1]), col, 1.0)
		glow.draw_line(Vector2(gl[0] - 1.5, gl[1] + 1.5), Vector2(gl[0] + 2.5, gl[1] + 1.5), Color(col, a * 0.6), 1.0)
	# éclair des étincelles
	for f in flashes:
		var a: float = 0.5 * (1.0 - f[2] / 10.0)
		glow.draw_circle(Vector2(f[0], f[1]), 18.0, Color(0.5, 0.75, 1.0, a * 0.5))
		glow.draw_circle(Vector2(f[0], f[1]), 7.0, Color(0.8, 0.9, 1.0, a))

# ------------------------------------------------------------------ pluie
## Une goutte repart du haut : sa profondeur fixe sa vitesse, sa longueur et l'endroit où elle touche le sol
func _rain_spawn(r: Array) -> void:
	var d := pow(randf(), 0.85)
	r[4] = d
	r[0] = randf() * (G.GAME_W + 120) - 10
	r[1] = randf_range(-40.0, -4.0)
	if d > 0.93:
		# rideau tout près de la caméra : longs traits flous qui traversent l'écran
		r[2] = randf_range(11.0, 13.5)
		r[3] = randf_range(20.0, 32.0)
		r[5] = G.GAME_H + 40.0
	else:
		r[2] = lerpf(4.2, 9.5, d) * randf_range(0.9, 1.1)
		r[3] = lerpf(4.0, 15.0, d)
		r[5] = lerpf(226.0, 358.0, d / 0.93)   # trottoir au fond, chaussée devant
	var c := randf()
	r[6] = 1 if c < 0.12 else (2 if c < 0.2 else 0)


func _is_dry(x: float) -> bool:
	for d in dry:
		if x > d[0] and x < d[1]:
			return true
	return false


func _tick_rain(cx: float) -> void:
	# rafales : l'inclinaison et la force varient lentement
	wind = -0.18 - 0.2 * (0.5 + 0.5 * sin(t * 0.011)) * (0.65 + 0.35 * sin(t * 0.037 + 1.3))
	var dens := _rain_density()
	for i in rain.size():
		var r = rain[i]
		r[1] += r[2]
		r[0] += r[2] * wind
		if r[1] >= r[5]:
			var wx: float = cx + r[0]
			if r[5] < G.GAME_H + 10 and float(i) / RAIN_N < dens and not _is_dry(wx) and randf() < 0.8:
				splashes.append([wx, r[5], 0, 0.55 + r[4] * 0.9, r[6], r[4] >= RAIN_SPLIT])
				if randf() < 0.06 and not puddles.is_empty():
					var p = puddles[randi() % puddles.size()]
					if p[0] > cx and p[0] < cx + G.GAME_W:
						ripples.append([p[0], p[1], 0, p[2]])
			_rain_spawn(r)
		elif r[0] < -30:
			r[0] += G.GAME_W + 100
	for sp in splashes:
		sp[2] += 1
	splashes = splashes.filter(func(sp): return sp[2] < 14)
	if front != null:
		front.modulate = get_parent().modulate
		front.queue_redraw()


func _rain_density() -> float:
	# averse qui forcit et faiblit
	return 0.72 + 0.28 * (0.5 + 0.5 * sin(t * 0.005 + 0.8))


func _rain_col(k: int, a: float) -> Color:
	match k:
		1: return Color(1.0, 0.62, 0.86, a)
		2: return Color(0.6, 1.0, 0.95, a)
	return Color(0.74, 0.8, 1.0, a)


## La pluie passe toute derrière les personnages : rien ne tombe ni n'éclabousse sur eux (near est ignoré)
func _draw_rain(cv: CanvasItem, cx: float, _near: bool) -> void:
	var dens := _rain_density()
	# toutes les gouttes partent en deux appels (traits fins, traits épais) au lieu d'un appel par goutte
	var p1 := PackedVector2Array()
	var c1 := PackedColorArray()
	var p2 := PackedVector2Array()
	var c2 := PackedColorArray()
	for i in rain.size():
		var r = rain[i]
		if float(i) / RAIN_N >= dens:
			continue
		var p0 := Vector2(cx + r[0], r[1])
		if _is_dry(p0.x):
			continue
		var d: float = r[4]
		# nappes plus denses qui balaient la rue
		var sheet := 0.75 + 0.3 * sin(p0.x * 0.011 - t * 0.08)
		var tail := Vector2(-r[3] * wind, -r[3])
		if d > 0.93:
			p2.append(p0)
			p2.append(p0 + tail)
			c2.append(_rain_col(r[6], 0.10 * sheet))
			p1.append(p0)
			p1.append(p0 + tail * 0.6)
			c1.append(_rain_col(r[6], 0.14 * sheet))
		else:
			p1.append(p0)
			p1.append(p0 + tail)
			c1.append(_rain_col(r[6], lerpf(0.14, 0.38, d) * sheet))
	if not p2.is_empty():
		cv.draw_multiline_colors(p2, c2, 2.0)
	if not p1.is_empty():
		cv.draw_multiline_colors(p1, c1, 1.0)
	for sp in splashes:
		var k: float = sp[2] / 14.0
		var s: float = sp[3]
		var col := _rain_col(sp[4], 0.85 * (1.0 - k * k))
		# couronne écrasée au sol + deux ou trois gouttelettes qui sautent
		cv.draw_set_transform(Vector2(sp[0], sp[1]), 0.0, Vector2(1.0, 0.35))
		cv.draw_arc(Vector2.ZERO, 1.0 + k * 5.5 * s, 0.0, TAU, 12, Color(col, col.a * 0.7), 1.0)
		cv.draw_set_transform(Vector2.ZERO)
		var hop := sin(k * PI)
		for j in 3:
			var dx := (j - 1) * (1.0 + k * 3.5) * s
			var dy := -hop * (2.5 + (j % 2) * 2.5) * s
			cv.draw_rect(Rect2(roundf(sp[0] + dx), roundf(sp[1] + dy), 1, 1), col)


func _draw_front() -> void:
	if not fog.is_empty():
		_draw_fog(front, _cam_x(), true)


## Nappes de brouillard : ellipses très douces, plus denses en bas ; celles « devant » passent sur les personnages
func _draw_fog(cv: CanvasItem, cx: float, near: bool) -> void:
	for f in fog:
		if f[5] != near:
			continue
		var r: float = f[2] * (1.0 + 0.08 * sin(t * 0.01 + f[4]))
		var a := (0.05 if near else 0.085) * (0.75 + 0.25 * sin(t * 0.007 + f[4] * 3.0))
		cv.draw_set_transform(Vector2(cx + f[0], f[1]), 0.0, Vector2(1.0, 0.32))
		cv.draw_circle(Vector2.ZERO, r, Color(0.55, 0.76, 0.8, a))
		cv.draw_circle(Vector2.ZERO, r * 0.6, Color(0.62, 0.82, 0.86, a))
	cv.draw_set_transform(Vector2.ZERO)


## Halo de feu en dégradé : pas de bord de disque visible, même sur un mur sombre
static var _halo_tex: GradientTexture2D = null


func _halo(cv: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	if _halo_tex == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
		_halo_tex = GradientTexture2D.new()
		_halo_tex.gradient = gr
		_halo_tex.width = 128
		_halo_tex.height = 128
		_halo_tex.fill = GradientTexture2D.FILL_RADIAL
		_halo_tex.fill_from = Vector2(0.5, 0.5)
		_halo_tex.fill_to = Vector2(1.0, 0.5)
	cv.draw_texture_rect(_halo_tex, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false, col)
