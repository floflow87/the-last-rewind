class_name Entree
extends Node2D
## LE DÉVOILEMENT D'UN BOSS, le même pour tous : noir, un projecteur s'allume dans son dos et compte 3, 2, 1 ;
## la lumière se fait, il prend la pose, son nom s'affiche du côté libre, sa barre se remplit, il lance sa réplique.
## Pendant ce temps personne ne bouge ni ne prend de coup ; attaque = passer. Une seule fois par partie et par boss.

const LEADER := 34               # images par chiffre du décompte
const REVEAL := 34 + LEADER * 3  # la lumière se fait
const LEN := REVEAL + 170
const FS := 13                   # taille du nom (le plan est serré : elle paraît une fois et demie plus grande)

## col : lumière du monde ; o : hauteur du centre du projecteur ; r : rayon ; pose : [animation, de, à, images] à la suite ;
## hit : images (après la lumière) où il frappe le sol ; snd : son de la pose ; say : réplique (les autres la disent eux-mêmes)
const CAST := {
	"boss": {"col": Color(1.0, 0.60, 0.26), "o": 104.0, "r": 104.0, "pose": [["roar", 0, 9, 24], ["roar", 9, 27, 70], ["roar", 27, 33, 26]], "hit": [26], "snd": "roar", "say": "TU VAS FINIR À LA CASSE !"},
	"queen": {"col": Color(1.0, 0.42, 0.82), "o": 66.0, "r": 92.0, "pose": [["attack", 0, 11, 26], ["attack", 0, 11, 26], ["stop", 0, 32, 74]], "hit": [2, 54], "snd": "metal", "say": "C'EST MON BOULEVARD !"},
	"captain": {"col": Color(0.55, 0.86, 1.0), "o": 88.0, "r": 94.0, "pose": [["slam", 0, 11, 56], ["slam", 12, 27, 64]], "hit": [57], "snd": "horn", "say": "LA MARÉE NOIRE T'EMPORTE !"},
	"varron": {"col": Color(1.0, 0.80, 0.46), "o": 84.0, "r": 92.0, "pose": [["block", 0, 6, 24], ["block", 6, 6, 34], ["attack", 0, 15, 58]], "hit": [24], "snd": "metal_hit", "say": "À GENOUX DEVANT L'ARÈNE !"},
	"aurelio": {"col": Color(1.0, 0.84, 0.40), "o": 88.0, "r": 92.0, "pose": [["order", 0, 7, 44], ["order", 8, 13, 56], ["order", 14, 17, 20]], "hit": [], "snd": "reload", "say": "PERSONNE NE VOLE LES VALCROZE."},
	"rail": {"col": Color(1.0, 0.88, 0.52), "o": 92.0, "r": 96.0, "pose": [["rage", 0, 18, 64], ["order", 2, 19, 60]], "hit": [26], "snd": "metal_hit", "say": "TERMINUS. TOUT LE MONDE DESCEND."},
	"regent": {"col": Color(0.66, 1.0, 0.72), "o": 88.0, "r": 90.0, "pose": [["attack", 0, 9, 40], ["attack", 10, 13, 46], ["attack", 14, 19, 34]], "hit": [40], "snd": "slide", "say": ""},
	"patron": {"col": Color(0.86, 1.0, 0.92), "o": 94.0, "r": 96.0, "pose": [["order", 0, 11, 54], ["order", 11, 11, 34], ["order", 12, 17, 32]], "hit": [46], "snd": "metal_hit", "say": ""},
	"editor": {"col": Color(1.0, 0.95, 0.84), "o": 88.0, "r": 92.0, "pose": [["splice", 0, 8, 40], ["splice", 9, 12, 36], ["splice", 13, 17, 20], ["plant", 0, 15, 34]], "hit": [], "snd": "reload", "say": ""},
	"marius": {"col": Color(1.0, 0.94, 0.76), "o": 92.0, "r": 88.0, "pose": [["conduct", 4, 12, 70], ["raise", 0, 9, 50], ["raise", 9, 13, 46]], "hit": [104], "snd": "metal_hit", "say": ""},
}

static var cur: Entree = null
static var _font: FontVariation = null
var e: Enemy
var c: Dictionary
var u := 0
var skip := false
var title: PackedStringArray


## Vrai pendant un dévoilement
static func on() -> bool:
	return is_instance_valid(cur) and cur.u > 0


## Place le boss à l'écran et lance son dévoilement ; faux s'il a déjà eu lieu (ou bancs d'essai)
static func start(who: Enemy) -> bool:
	var g = G.game
	if not CAST.has(who.kind) or g.training or g.has_meta("vu_" + who.kind) or who.has_meta("jauge"):
		return false
	for a in OS.get_cmdline_user_args():
		if a == "--sansintro" or a.begins_with("--jauge"):
			return false
	g.set_meta("vu_" + who.kind, true)
	var n := Entree.new()
	n.e = who
	n.c = CAST[who.kind]
	n.title = who.display_name.split(" - ")
	n.z_index = 3
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mid := 0.0
	var hs: Array = n._heroes()
	for h in hs:
		mid += h.gx / hs.size()
		h.running = false
	var x0: float = g.lock_x
	who.entering = false
	who.gx = x0 + (430.0 if mid < x0 + G.GAME_W * 0.5 else G.GAME_W - 430.0)
	var b := G.band(who.gx, who.gy)
	who.gy = b.x + minf(34.0, (b.y - b.x) * 0.4)
	if g.trains != null:
		who.gy = g.trains.safe_y(who.gx, who.gy)
	who.facing = 1 if mid >= who.gx else -1
	who.z_index = 4
	who.spec = "k_devoile"
	n.u = 1
	cur = n
	g.world.add_child(n)
	g.hud.visible = false
	Audio.stop_music(0.6)
	return true


func _heroes() -> Array:
	return G.game.players.filter(func(p): return is_instance_valid(p) and p.lives > 0 and p.state != G.ST.DEAD)


## La pose à l'instant k (images depuis la lumière)
func _pose(k: int) -> Array:
	var l: Array = c.pose
	for s in l:
		if k < int(s[3]) or s == l[-1]:
			return _clip(s[0], int(s[1]) + int(clampf(float(k) / int(s[3]), 0.0, 1.0) * (int(s[2]) - int(s[1]) + 0.999)))
		k -= int(s[3])
	return _clip("idle", 0)


func _clip(n: String, i: int) -> Array:
	return [n, clampi(i, 0, int(Enemy._anims[e.kind][n].frames) - 1)]


func _physics_process(_d: float) -> void:
	if u <= 0:
		return
	if not is_instance_valid(e) or e.hp <= 0:
		_finish()
		return
	u += 1
	if skip and u > 40 and u < LEN - 50:
		u = LEN - 50 if u > REVEAL else REVEAL - 1       # attaque : on passe
	skip = false
	for h in _heroes():
		h.invuln = maxi(h.invuln, 3)
		if h.state in [G.ST.IDLE, G.ST.WALK]:
			h.vx = 0.0
			h.facing = 1 if e.gx >= h.gx else -1
	var k := u - REVEAL
	e.invuln = maxi(e.invuln, 2)
	e.self_modulate = Color(0.03, 0.02, 0.05) if k < 0 else Color.WHITE
	e.pose = _clip("idle", (u / 8) % int(Enemy._anims[e.kind]["idle"].frames)) if k < 0 else _pose(k)
	if k < 0:
		if u > 26 and (u - 34) % (LEADER / 2) == 0:
			Audio.cue("tick", 2.0, 0.0)
		if u == 30:
			Audio.cue("reload", 0.0, 0.0)
	if k == 0:
		G.super_flash = 14
		G.shake = 14.0
		Audio.cue("gong", 5.0, 0.0)
		Audio.music("boss01", 0.6)
		_ring_fx()
	if k == 8:
		Audio.cue(c.snd, 1.0)
	if k > 0 and k in c.hit:
		G.shake = maxf(G.shake, 8.0)
		Audio.cue("metal_hit", 2.0)
		_ring_fx()
	if u == LEN - 50:
		e._take_script()                                 # la barre se remplit avec toutes ses jauges
		G.game.hud.visible = true
	if k >= 0:
		e.hp = maxi(1, roundi(e.hp_max * clampf((u - LEN + 48) / 40.0, 0.0, 1.0)))
	if u >= LEN:
		_finish()
	queue_redraw()


func _ring_fx() -> void:
	for i in 3:
		var fx: Fx = G.game._fx("ring", e.gx, e.gy, 2.0, 40 + i * 14)
		if fx != null:
			fx.size = 300.0
			fx.col = c.col


## Tout le monde reprend la main
func _finish() -> void:
	if u <= 0:
		return
	u = 0
	if is_instance_valid(e):
		e.z_index = 0
		e.self_modulate = Color.WHITE
		e.spec = ""
		e.pose = []
		e.invuln = 0
		e.attack_cd = maxi(e.attack_cd, 40)
		if e.hp > 0:
			e.hp = e.hp_max if not "--low" in OS.get_cmdline_user_args() else 12
		if e is Boss:
			e.intro_done = true                          # il a déjà rugi
		if c.say != "" and G.game != null:
			G.game.fx_text(G.game.cam_x + 320.0, e.gy, 120, c.say, c.col, true, FS)
	if G.game != null:
		if is_instance_valid(G.game.hud):
			G.game.hud.visible = true
		G.game.cam.zoom = Vector2.ONE
	queue_free()


func _exit_tree() -> void:
	_finish()


# ------------------------------------------------------------------ plan serré
func zoom_k() -> float:
	return 1.0 + 0.42 * smoothstep(0.0, REVEAL, u) * (1.0 - smoothstep(LEN - 50.0, LEN, u)) + 0.10 * exp(-absf(u - REVEAL) * 0.12)


func frame_cam(cam: Camera2D) -> void:
	var z := zoom_k()
	cam.zoom = Vector2(z, z)
	var f := Vector2(e.gx - cam.position.x, 190.0)
	cam.position += f - f / z


# ------------------------------------------------------------------ dessin
func _draw() -> void:
	if u <= 0 or not is_instance_valid(e):
		return
	var t := float(u)
	var out := 1.0 - smoothstep(LEN - 50.0, LEN - 8.0, t)
	var dark := smoothstep(0.0, 28.0, t) * (1.0 - 0.45 * smoothstep(REVEAL, REVEAL + 12.0, t)) * out
	var cx: float = G.game.cam_x
	var cy: float = G.game.cam_y
	draw_rect(Rect2(cx - 40.0, cy - 40.0, G.GAME_W + 80.0, G.GAME_H + 80.0), Color(0.01, 0.0, 0.03, 0.94 * dark))
	var lit := t > 30.0 and (t > 44.0 or u % 4 < 2)
	var o := Vector2(e.gx, e.gy - float(c.o))
	var f := _face()
	var col: Color = c.col
	var ink := col.darkened(0.88)
	if lit and t < REVEAL + 40.0:
		# l'amorce du film : cercles, croix, volet qui tourne, chiffre
		var k := 1.0 - smoothstep(REVEAL, REVEAL + 40.0, t)
		var r: float = float(c.r) * (1.0 + maxf(0.0, t - REVEAL) * 0.06)
		draw_circle(o, r * 1.12, Color(col, 0.16 * k))
		draw_circle(o, r, Color(col, 0.62 * k))
		if t < REVEAL:
			var at := fposmod(t - 34.0, LEADER) / LEADER
			var pts := PackedVector2Array([o])
			for i in 25:
				pts.append(o + Vector2.from_angle(-PI * 0.5 + TAU * at * i / 24.0) * r)
			if at > 0.02:
				draw_colored_polygon(pts, Color(col.darkened(0.7), 0.42))
			var n := str(clampi(3 - int((t - 34.0) / LEADER), 1, 3))
			for q in [-1, 1]:                              # le chiffre de part et d'autre de sa silhouette
				draw_string(f, o + Vector2(q * r * 0.68 - 20.0, -r * 0.36), n, HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color(ink, 0.9))
		for q in [0.72, 0.97]:
			draw_arc(o, r * q, 0, TAU, 48, Color(ink, 0.7 * k), 2.0)
		draw_line(o - Vector2(r, 0), o + Vector2(r, 0), Color(ink, 0.45 * k), 1.0)
		draw_line(o - Vector2(0, r), o + Vector2(0, r), Color(ink, 0.45 * k), 1.0)
	if lit:
		_shaft(e.gx, e.gy, float(c.r) * 0.7, 0.30 * (1.0 - smoothstep(LEN - 60.0, LEN - 10.0, t)))
	for i in 26:                                       # poussière dans la lumière
		draw_circle(Vector2(e.gx + sin(i * 2.4 + t * 0.012) * (20.0 + (i % 5) * 11.0), e.gy - fposmod(i * 37.0 + t * 0.35, 210.0)), 0.8 + (i % 3) * 0.4, Color(col, 0.6 * dark))
	# son nom, du côté libre, jamais sur lui
	var ta := smoothstep(REVEAL + 16.0, REVEAL + 34.0, t) * (1.0 - smoothstep(LEN - 62.0, LEN - 46.0, t))
	if ta <= 0.0:
		return
	var sub := title[1] if title.size() > 1 else ""
	var nw := f.get_string_size(title[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x
	var wide := maxf(nw, f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x) * 0.5 + 18.0
	var side := -1.0 if e.gx - cx > G.GAME_W * 0.5 else 1.0
	var m := Vector2(e.gx + side * 158.0, cy + 190.0 + (262.0 - 190.0) / zoom_k())
	var w := wide * smoothstep(REVEAL + 12.0, REVEAL + 44.0, t)
	draw_rect(Rect2(m.x - w, m.y - 17.0, w * 2.0, 32.0), Color(0.02, 0.0, 0.02, 0.72 * ta))
	for y in [-17.0, 15.0]:
		draw_line(Vector2(m.x - w, m.y + y), Vector2(m.x + w, m.y + y), Color(col.lerp(Color(1.0, 0.72, 0.3), 0.4), ta), 1.0)
	var at0 := m + Vector2(-wide, 1.0)
	draw_string_outline(f, at0, title[0], HORIZONTAL_ALIGNMENT_CENTER, wide * 2.0, FS, 4, Color(0.05, 0.02, 0.03, ta))
	draw_string(f, at0, title[0], HORIZONTAL_ALIGNMENT_CENTER, wide * 2.0, FS, Color(col.lightened(0.25), ta))
	draw_string(f, at0 + Vector2(0, 10.0), sub, HORIZONTAL_ALIGNMENT_CENTER, wide * 2.0, 7, Color(0.80, 0.96, 0.96, ta))


## Police du nom : lettres espacées, comme un générique
static func _face() -> FontVariation:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.spacing_glyph = 2
	return _font


## Rai de projecteur tombé des cintres
func _shaft(x: float, y: float, w: float, a: float) -> void:
	var y0: float = G.game.cam_y - 30.0
	var col: Color = c.col
	draw_polygon(PackedVector2Array([Vector2(x - w * 0.18, y0), Vector2(x + w * 0.18, y0), Vector2(x + w, y), Vector2(x, y + w * 0.3), Vector2(x - w, y)]),
		PackedColorArray([Color(col, a), Color(col, a), Color(col, a * 0.4), Color(col, a * 0.4), Color(col, a * 0.4)]))
	var pts := PackedVector2Array()
	for i in 28:
		pts.append(Vector2(x + cos(TAU * i / 28.0) * w, y + sin(TAU * i / 28.0) * w * 0.3))
	draw_colored_polygon(pts, Color(col, a * 0.7))
