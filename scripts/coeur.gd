class_name Coeur
extends Kairos
## LE CŒUR : les mécaniques du dernier monde (world.json, "coeur").
## Film muet en noir et blanc dont l'image saute ; pellicule dont les images brûlent et percent ; roues dentées qui emportent tout
## le monde ; souvenir de la fille de Marius ; ville où la pesanteur se renverse (l'écran bascule) ; balanciers du puits ;
## et, Marius vaincu, le choix de la fin. Tout est annoncé avant de frapper.

const TEAL := Color(0.35, 0.95, 0.9)
const EMBER := Color(1.0, 0.55, 0.15)
const HOLE := [330, 90, 150]     # une image du film : tient, brûle, percée
const JUMP_EVERY := 380          # saut d'image : période
const JUMP_WARN := 60
const GEAR := Vector2(150.0, 46.0)
const GEAR_SPIN := 0.027         # un tour en moins de quatre secondes : on n'y tient pas en marchant
const FLING := 0.0045            # et la force centrifuge pousse vers le bord
const WHEEL_R := 68.0            # la roue à pics, dressée au fond de chaque plateau
const FLIP_WARN := 46            # tout se met à flotter
const FLIP_LEN := 84             # le monde fait un demi-tour complet
const FLIP_LAND := 14            # on retombe
const PEND_T := 200.0            # période d'un balancier
const PEND_ROD := 300.0
const PEND_SWING := 0.95
const CHOICE_HOLD := 80          # images à rester sur le cercle
const ENDS := {
	"rembobiner": ["Tu rends le film à Marius.", "Il sourit, il oublie, il t'ouvre la porte du Paladium.", "« Encore un Égaré… Bienvenue. »"],
	"arreter": ["Le Pendule s'arrête.", "Marius décroche le ciré jaune et le serre contre lui.", "Pour la première fois, dimanche prend fin."]}

const SEUIL := [                 # le vieux Marius attend devant la dernière porte et dit qui on va affronter
	"« Tu es allé jusqu'au bout, Égaré.\nAlors je te dois la vérité. »",
	"« Il y a vingt ans, j'ai construit cette machine\npour revoir ma fille. »",
	"« Depuis, cette nuit-là recommence sans fin.\nEt moi, j'y suis encore. »",
	"« L'homme derrière cette porte, c'est moi,\nvingt ans plus jeune. »",
	"« Il refuse de la laisser partir. Moi, j'ai vieilli.\nArrête-le… arrête-moi. »"]
const SEUIL_T := 215

var old: Sprite2D = null         # le vieux Marius, au seuil
var seuil_t := -1
var seuil_next := false
var card_who := ""
var layer: CanvasLayer
var grey: ColorRect
var jump_t := 0
var skip_t := 0                  # image sautée : quelques images figées
var flip := 1.0                  # 1 à l'endroit, -1 au plafond
var flip_goal := 1.0
var flip_t := 0
var flip_u := 0.0                # avancement du demi-tour (0..1)
var floats := {}                 # combattant -> hauteur avant de flotter
var tumble: ColorRect
var wheels: Array = []           # roues à pics : {x, y, n, hit}
var last := {}
var card := ""
var card_t := 0
var said_lines := {}
var said_waves := {}
var pends: Array = []            # {x, lane, n (nœud), t0, cd}
var end_t := -1                  # fin : -1 pas commencée, 0.. choix ouvert
var hold := {"rembobiner": 0, "arreter": 0}
var chosen := ""
var out_t := 0


func setup(data: Dictionary, lvl: String, r: float, bg: Node2D, world: Node2D) -> void:
	d = data
	res = r
	stages = d.stages
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for n in ["vide", "disque", "balancier"]:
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
	for p in d.pends:
		var n := Node2D.new()
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var w := {"x": float(p[0]), "lane": int(p[1]), "n": n, "t": randi() % 60}
		n.draw.connect(_draw_pend.bind(w))
		world.add_child(n)
		pends.append(w)
	for g in d.gears:
		var n := Node2D.new()
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var w := {"x": float(g[0]), "y": float(g[1]) - GEAR.y, "n": n, "hit": 0}
		n.position = Vector2(w.x, w.y)
		n.draw.connect(_draw_wheel.bind(w))
		world.add_child(n)
		wheels.append(w)
	layer = CanvasLayer.new()
	layer.layer = 1
	G.game.add_child(layer)
	grey = ColorRect.new()
	grey.size = Vector2(4000, 3000)
	grey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grey.visible = false
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float k = 0.0;
uniform float warm = 0.0;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 u = SCREEN_UV;
	vec3 c = texture(scr, u).rgb;
	float g = dot(c, vec3(0.34, 0.5, 0.16));
	g = clamp((g - 0.03) * 1.18, 0.0, 1.0);
	g += (h(floor(u * vec2(640.0, 360.0)) + seed) - 0.5) * 0.07;
	float sx = h(vec2(floor(seed * 3.0), 1.0));
	g += 0.16 * step(abs(u.x - sx), 0.0008);
	g *= 1.0 - 0.55 * pow(length((u - 0.5) * vec2(1.15, 1.0)) * 1.35, 3.0);
	COLOR = vec4(mix(c, mix(vec3(g), vec3(g * 1.06, g * 0.98, g * 0.84), warm), k), 1.0);
}"
	var m := ShaderMaterial.new()
	m.shader = sh
	grey.material = m
	layer.add_child(grey)
	tumble = ColorRect.new()
	tumble.size = Vector2(4000, 3000)
	tumble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tumble.visible = false
	var ts := Shader.new()
	ts.code = TUMBLE
	var tm := ShaderMaterial.new()
	tm.shader = ts
	tm.set_shader_parameter("sky", tex.vide)
	tumble.material = tm
	layer.add_child(tumble)
	_foe = Enemy.new()
	_foe.setup("extra")


func _exit_tree() -> void:
	super()
	G.flip = 1.0


# ------------------------------------------------------------------ une image
func _physics_process(_d: float) -> void:
	if G.game == null or G.game.ultra_t > 0 or G.game.rewind_t > 0 or G.game.tour:
		if grey.visible:
			_grey_tick()
		city.queue_redraw()
		queue_redraw()
		return
	t += 1
	_load_tick()
	_grey_tick()
	_jump_tick()
	_holes_tick()
	_gears_tick()
	_wheels_tick()
	_flip_tick()
	_pend_tick()
	_dream_tick()
	_seuil_tick()
	_end_tick()
	var cp := int(d.get("checkpoint", -1))
	if G.game.wave_i >= cp and G.checkpoint.is_empty() and G.mode == "story":
		G.checkpoint = {"world": G.world_id, "x": float(d.cp_x)}
		if G.game.wave_i == cp:
			G.game.fx_text(G.game.cam_x + 320.0, G.game.player.gy, 90, "POINT DE REPRISE", TEAL, true)
	city.queue_redraw()
	over.queue_redraw()
	queue_redraw()


func _cx() -> float:
	return G.game.cam_x + G.GAME_W * 0.5


## Noir et blanc : franc dans le film muet, il se lève en passant sur la pellicule
func _grey_tick() -> void:
	var c := _cx()
	var k := clampf((c - float(d.nb[0]) + 60.0) / 120.0, 0.0, 1.0) * clampf((float(d.nb[1]) + 60.0 - c) / 120.0, 0.0, 1.0)
	if G.game.ultra_t > 0:
		k = 0.0                          # un ULTRA garde ses couleurs
	grey.visible = k > 0.01
	if grey.visible:
		grey.material.set_shader_parameter("k", k)
		grey.material.set_shader_parameter("warm", 0.35)
		grey.material.set_shader_parameter("seed", float((t / 4) % 97) * 0.37)


func _in(z: Array, x: float) -> bool:
	return x >= float(z[0]) and x < float(z[1])


# ------------------------------------------------------------------ film muet : l'image saute
func _jump_tick() -> void:
	card_t = maxi(0, card_t - 1)
	var w: int = G.game.wave_i
	if G.game.locked and d.cards.has(str(w)) and not said_waves.has(w):
		said_waves[w] = true
		card = d.cards[str(w)]
		card_t = 150
		Audio.cue("reload", -4.0, 0.0)
	if skip_t > 0:
		skip_t -= 1
		for f in _all():
			if is_instance_valid(f):
				f.hitstop = maxi(f.hitstop, 2)
	if not G.game.locked or not _in(d.nb, _cx()):
		jump_t = 0
		return
	jump_t += 1
	if jump_t in [JUMP_EVERY - JUMP_WARN, JUMP_EVERY - JUMP_WARN / 2]:
		Audio.cue("select", -6.0, 0.0)
	if jump_t < JUMP_EVERY:
		return
	jump_t = 0
	skip_t = 7
	G.shake = maxf(G.shake, 4.0)
	Audio.cue("reload", 0.0, 0.0)
	# il manque des images : les figurants ont changé de place, jamais collés à un héros
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.hp <= 0 or e.entering or e.is_boss or e.state in [G.ST.GRABBED, G.ST.AIRBORNE, G.ST.KNOCKDOWN]:
			continue
		for i in 8:
			var x: float = clampf(e.gx + randf_range(110.0, 260.0) * (1 if randf() < 0.5 else -1), G.arena_l + 30.0, G.arena_r - 30.0)
			if G.game.players.all(func(p): return absf(p.gx - x) > 60.0):
				e.gx = x
				e.facing = 1 if G.game.player.gx >= x else -1
				break
		e.sync_node()


# ------------------------------------------------------------------ pellicule : les images brûlent
func _hole_state(i: int, tt := -1) -> int:            # 0 entière, 1 elle brûle, 2 percée
	var u := ((t if tt < 0 else tt) + i * 190) % (HOLE[0] + HOLE[1] + HOLE[2])
	return 0 if u < HOLE[0] else 1 if u < HOLE[0] + HOLE[1] else 2


func _hole_at(x: float, y: float, m := 0.0) -> int:
	if y < float(d.hy[0]) - m or y > float(d.hy[1]) + m:
		return -1
	var k := (y - float(d.hy[0])) / (float(d.hy[1]) - float(d.hy[0]))
	for i in d.holes.size():
		var h: Array = d.holes[i]
		if x > lerpf(float(h[0]), float(h[3]), k) - m and x < lerpf(float(h[1]), float(h[2]), k) + m:
			return i
	return -1


func _holes_tick() -> void:
	if not _seen(float(d.vide[0][0]) - 50.0, float(d.vide[0][1]) + 50.0):
		return
	for i in d.holes.size():
		if _hole_state(i) == 1 and _hole_state(i, t - 1) == 0 and _seen(float(d.holes[i][0]), float(d.holes[i][1])):
			Audio.cue("slide", -10.0)
	for f in _all():
		if not is_instance_valid(f) or f.gz > 0.5 or f.has_meta("falling") or f.state in [G.ST.DEAD, G.ST.JUMP, G.ST.GRABBED]:
			continue
		if f is Player and (f.lives <= 0 or not f.visible or f.invuln > 0 and f.state != G.ST.KNOCKDOWN):
			continue
		var i := _hole_at(f.gx, f.gy)
		if i < 0:
			continue
		var h: Array = d.holes[i]
		var mid := (float(h[0]) + float(h[1])) * 0.5
		var side := float(h[0]) - 26.0 if f.gx < mid else float(h[1]) + 26.0
		if f is Enemy and _hole_state(i) > 0 and f.state in [G.ST.IDLE, G.ST.WALK]:
			f.gx += 2.8 * signf(side - f.gx)
		if _hole_state(i) == 2 and _hole_at(f.gx, f.gy, -5.0) >= 0:
			if f is Player:
				f.set_meta("pit_x", side)
			G.game.street._start_fall(f, Vector2(f.gx, f.gy), true)


# ------------------------------------------------------------------ grand engrenage
func _gears_tick() -> void:
	for g in d.gears:
		var c := Vector2(float(g[0]), float(g[1]))
		if not _seen(c.x - 200.0, c.x + 200.0):
			continue
		var w := _spin(g)
		if t % 480 == 440:
			G.game.fx_text(c.x, c.y - 30.0, 60, "IL CHANGE DE SENS !", Color(1.0, 0.76, 0.34))
			Audio.cue("metal_hit", -4.0)
		for f in _all() + get_tree().get_nodes_in_group("props"):
			if not is_instance_valid(f) or f.gz > 0.5 or f is Enemy and f.entering:
				continue
			var q := Vector2((f.gx - c.x) / GEAR.x, (f.gy - c.y) / GEAR.y)
			if q.length() < 1.0:
				q = q.rotated(w)
				q *= 1.0 + FLING * absf(w) / GEAR_SPIN
				var b := G.band(f.gx, f.gy)
				f.gx = clampf(c.x + q.x * GEAR.x, G.arena_l + 10.0, G.arena_r - 10.0)
				f.gy = clampf(c.y + q.y * GEAR.y, b.x + 1.0, b.y - 1.0)


## La roue à pics : le plateau y mène tout droit. Elle prend la moitié de la vie d'un héros ; les ennemis n'y résistent pas mieux.
func _wheels_tick() -> void:
	for w in wheels:
		w.n.visible = _seen(w.x - 120.0, w.x + 120.0)
		if not w.n.visible:
			continue
		w.n.queue_redraw()
		w.hit = maxi(0, int(w.hit) - 1)
		if t % 46 == 0:
			Audio.cue("slide", -9.0, 0.2)
		for f in _all():
			if not is_instance_valid(f) or f is Enemy and f.entering:
				continue
			if absf(f.gx - w.x) > 46.0 or f.gy > w.y + 13.0 or f.gz > WHEEL_R * 1.7 or not _can(f, 90):
				continue
			var from: float = w.x + (-30.0 if f.gx >= w.x else 30.0)
			if f is Player:
				var had: int = f.hp
				_hurt(f, "e_pendule", from)
				if f.hp < had or f.hp <= 0:                 # le coup a porté (ni parade ni invincibilité)
					f.hp = maxi(0, had - ceili(f.hp_max * 0.5))
					if f.hp <= 0 and f.state != G.ST.DEAD:
						f.state = G.ST.KNOCKDOWN
			else:
				_hurt(f, "e_rocket", from)
			f.gy = minf(G.band(f.gx, f.gy).y - 2.0, w.y + 26.0)       # rejeté vers l'avant
			w.hit = 16
			G.shake = maxf(G.shake, 10.0)
			Audio.cue("metal_hit", 2.0)
			G.game.fx_sheet("hit_heavy", f.gx, f.gy + 2, 120.0, f.gx < w.x)


func _draw_wheel(w: Dictionary) -> void:
	var n: Node2D = w.n
	var tx := Seance.img("roue")
	var a := t * 0.19
	var o := Vector2(0, -WHEEL_R * 0.78)
	_ell(n, Vector2(0, 2), Vector2(WHEEL_R * 0.86, 9.0), Color(0, 0, 0, 0.55))
	# rougeoiement, filé, puis la roue ; le bas s'enfonce dans la fente du sol
	for i in 3:
		n.draw_circle(o, WHEEL_R * (1.12 - i * 0.12), Color(1.0, 0.25 + 0.1 * i, 0.08, 0.05 + 0.04 * int(int(w.hit) > 0)))
	n.draw_circle(o, WHEEL_R * 0.66, Color(0.05, 0.02, 0.03, 0.72))     # fond sombre : la roue se détache du décor
	for i in [2, 1, 0]:
		n.draw_set_transform(o, a - i * 0.10, Vector2.ONE)
		n.draw_texture_rect(tx, Rect2(-WHEEL_R, -WHEEL_R, WHEEL_R * 2.0, WHEEL_R * 2.0), false, Color(1, 1, 1, [1.0, 0.22, 0.1][i]))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_colored_polygon(PackedVector2Array([Vector2(-52, -1), Vector2(52, -1), Vector2(58, 16), Vector2(-58, 16)]), Color(0.10, 0.07, 0.06))
	n.draw_line(Vector2(-52, -1), Vector2(52, -1), Color(0.85, 0.55, 0.25), 2.0)
	for i in 8:                                          # chevrons de danger sur la fente
		n.draw_colored_polygon(PackedVector2Array([Vector2(-50 + i * 13, 4), Vector2(-43 + i * 13, 4), Vector2(-46 + i * 13, 12), Vector2(-53 + i * 13, 12)]), Color(0.95, 0.65, 0.15, 0.85))
	for i in 5:
		var p := Vector2(randf_range(-40, 40), -2)
		n.draw_line(p, p + Vector2(randf_range(4, 18), -randf_range(4, 22)), Color(1.0, 0.85, 0.45, 0.8), 1.0)


func _spin(g: Array) -> float:
	# elle ralentit, s'arrête et repart dans l'autre sens
	var u := t % 960
	var k := clampf((u if u < 480 else u - 480) / 40.0, 0.0, 1.0) * clampf((480 - u % 480) / 40.0, 0.0, 1.0)
	return GEAR_SPIN * float(g[2]) * (1.0 if u < 480 else -1.0) * k


func _gear_angle(g: Array) -> float:
	# somme des pas de _spin sur une période : aller puis retour exact
	var u := t % 960
	var v := u if u < 480 else 960 - u
	var a := 0.0
	if v < 40:
		a = v * v / 80.0
	elif v < 440:
		a = 20.0 + (v - 40)
	else:
		a = 440.0 - pow(480.0 - v, 2.0) / 80.0
	return GEAR_SPIN * float(g[2]) * a


# ------------------------------------------------------------------ la pesanteur se renverse
## L'image entière est une plaque qui pivote sur son axe horizontal, en perspective, au-dessus du vide
const TUMBLE := "shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D sky : filter_linear, repeat_enable;
uniform float a = 0.0;
uniform float p = 0.0;
uniform float t = 0.0;
void fragment() {
	vec2 q = (SCREEN_UV - 0.5) * vec2(16.0 / 9.0, 1.0);
	float r = 0.16 * p * sign(a);
	q = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * q;
	vec2 w = q;
	q *= 1.0 + 0.42 * p;
	float D = 1.5;
	float den = cos(a) * D - q.y * sin(a);
	float v = q.y * D / (abs(den) < 0.0001 ? 0.0001 : den);
	float x = q.x * (D + v * sin(a)) / D;
	vec2 h = vec2(0.5 * 16.0 / 9.0, 0.5);
	float ang = atan(w.y, w.x);
	float len = length(w);
	vec3 bg = texture(sky, vec2(w.x * 0.45 + 0.5 + t * 0.03, w.y * 0.6 + 0.5 + a * 0.12)).rgb * (0.45 + 0.35 * p);
	float ray = pow(max(0.0, sin(ang * 23.0 + sin(ang * 7.0) * 3.0)), 14.0) * smoothstep(0.15, 0.9, len);
	bg += vec3(0.25, 0.85, 0.8) * ray * 0.35 * p;
	vec2 e = abs(vec2(x, v)) - h;
	float m = max(e.x, e.y);
	vec3 c = bg;
	if (den > 0.0 && m < 0.0) {
		vec2 uv = vec2(x / (16.0 / 9.0) + 0.5, v + 0.5);
		float b = 0.0016 * p;
		c = vec3(texture(scr, uv + vec2(0.0, b)).r, texture(scr, uv).g, texture(scr, uv - vec2(0.0, b)).b);
		c *= mix(1.0, 0.45 + 0.55 * abs(cos(a)), p);
		c = mix(c, vec3(1.0, 0.72, 0.3), smoothstep(-0.018, 0.0, m) * p);
	} else if (den > 0.0) {
		c += vec3(0.3, 0.95, 0.9) * exp(-m * 26.0) * 0.7 * p;
	}
	COLOR = vec4(c, 1.0);
}"


## Une seule séquence : on bascule à la première vague de la ville, on reste au plafond jusqu'à la dernière, on revient.
func _flip_tick() -> void:
	var w: int = G.game.wave_i
	var want := -1.0 if d.flip.any(func(v): return int(v) == w) and (G.game.locked or flip_goal < 0.0) else 1.0
	if want != flip_goal and flip_t <= 0:
		flip_goal = want
		flip_t = FLIP_WARN + FLIP_LEN + FLIP_LAND
		G.game.fx_text(_cx(), G.game.player.gy, 90, "LA PESANTEUR BASCULE !" if want < 0.0 else "RETOUR AU SOL", TEAL, true)
		Audio.cue("gong", 2.0, 0.0)
	if flip_t > 0:
		flip_t -= 1
		var at := FLIP_WARN + FLIP_LEN + FLIP_LAND - flip_t
		var u := clampf((at - FLIP_WARN) / float(FLIP_LEN), 0.0, 1.0)
		flip_u = u * u * u * (u * (u * 6.0 - 15.0) + 10.0)            # départ et arrivée tout en douceur
		flip = -flip_goal if flip_u < 0.5 else flip_goal
		# personne ne tient plus au sol : tout le monde flotte, puis retombe d'un coup
		var up := smoothstep(0.0, 1.0, clampf(at / float(FLIP_WARN), 0.0, 1.0))
		var down := clampf((at - FLIP_WARN - FLIP_LEN) / float(FLIP_LAND), 0.0, 1.0)
		up *= 1.0 - down * down
		var i := 0
		for f in _all():
			i += 1
			if not is_instance_valid(f) or f.has_meta("falling") or f is Enemy and f.entering:
				continue
			if not floats.has(f):
				floats[f] = f.gz
			f.hitstop = maxi(f.hitstop, 2)
			f.gz = maxf(float(floats[f]), (34.0 + (i % 3) * 13.0 + 5.0 * sin(t * 0.07 + i * 1.9)) * up)
			f.queue_redraw()
		if at % 5 == 0 and at < FLIP_WARN + FLIP_LEN:                  # poussière et gravats aspirés vers le haut
			for q in 3:
				var em: Fx = G.game._fx("ember", G.game.cam_x + randf() * G.GAME_W, G.game.player.gy + randf_range(-30, 40), 2, 60)
				em.vel = Vector2(randf_range(-0.4, 0.4), randf_range(1.6, 4.0))
				em.gold = true
		G.shake = maxf(G.shake, 0.5 + 1.5 * clampf(at / float(FLIP_WARN), 0.0, 1.0)) if at < FLIP_WARN else G.shake
		if at == FLIP_WARN:
			Audio.cue("wind", 2.0, 0.0)
		if flip_t == 1:
			G.shake = maxf(G.shake, 9.0)
			Audio.cue("metal", 2.0)
			for f in floats:
				if is_instance_valid(f):
					f.gz = float(floats[f])
					if f.gz <= 0.0:
						G.game.fx_dust(f.gx - 8.0, f.gy)
						G.game.fx_dust(f.gx + 8.0, f.gy)
			floats.clear()
	else:
		flip = flip_goal
		flip_u = 0.0
	var on := flip_t > 0 and flip_u > 0.001 and flip_u < 0.999
	tumble.visible = on
	if on:
		# deuxième moitié : la caméra est déjà retournée, on finit de redresser l'image
		var a := flip_u * PI if flip_u < 0.5 else (flip_u - 1.0) * PI
		tumble.material.set_shader_parameter("a", a * -flip_goal)
		tumble.material.set_shader_parameter("p", sin(flip_u * PI))
		tumble.material.set_shader_parameter("t", float(t) / 60.0)
	G.flip = signf(flip) if flip != 0.0 else 1.0


## Image retournée autour du milieu de l'écran (appelé par game.gd après la caméra)
func frame_cam(cam: Camera2D) -> void:
	cam.zoom = Vector2(1.0, flip)
	if flip < 0.0:
		cam.position.y += G.GAME_H


# ------------------------------------------------------------------ balanciers du puits
func _pend_a(w: Dictionary) -> float:
	return PEND_SWING * sin(TAU * (t + w.t) / PEND_T)


## Il glisse d'une ligne à l'autre en haut de sa course, comme celui de Marius (il sautait d'un coup)
func _pend_y(w: Dictionary) -> float:
	var b := G.band(w.x, G.game.player.gy)
	var ph := (t + float(w.t)) / PEND_T * 2.0 + 0.5
	var i := int(floorf(ph)) + int(w.lane)
	var f := ph - floorf(ph)
	const L := [26.0, 78.0]
	var y: float = L[i % 2]
	if f < 0.3:
		y = lerpf(L[(i + 1) % 2], y, smoothstep(-0.3, 0.3, f))
	elif f > 0.7:
		y = lerpf(y, L[(i + 1) % 2], smoothstep(0.7, 1.3, f))
	return b.x + y


func _blade(w: Dictionary) -> Vector2:
	var a := _pend_a(w)
	return Vector2(w.x + sin(a) * PEND_ROD, 8.0 + PEND_ROD * (1.0 - cos(a)))


func _pend_tick() -> void:
	for w in pends:
		w.n.visible = _seen(w.x - 300.0, w.x + 300.0)
		if not w.n.visible:
			continue
		var y := _pend_y(w)
		w.n.position = Vector2(w.x, y)
		w.n.queue_redraw()
		var c := _blade(w)
		if (t + int(w.t)) % int(PEND_T * 0.5) == 0:
			Audio.cue("slide", -2.0)
		for f in _all():
			if not is_instance_valid(f):
				continue
			if absf(f.gx - c.x) < 40.0 and absf(f.gy - _slope(w, y, f.gx)) < 13.0 and f.gz < c.y + 76.0 and f.gz + f.body_h > c.y and _can(f, 60):
				_hurt(f, "e_pendule" if f is Player else "e_rocket", c.x - signf(cos(TAU * (t + w.t) / PEND_T)) * 40.0)


## La ligne du balancier suit la pente de la rampe
func _slope(w: Dictionary, y: float, x: float) -> float:
	return y + G.band(x, y).x - G.band(w.x, y).x


# ------------------------------------------------------------------ le souvenir
func _dream_tick() -> void:
	var x: float = G.game.player.gx
	if not _in(d.dream, x):
		return
	for l in d.lines:
		if x > float(l[0]) and not said_lines.has(l[1]):
			said_lines[l[1]] = true
			card = l[1]
			card_t = 170
			card_who = ""
			break


# ------------------------------------------------------------------ le seuil
## Vrai tant que le vieux Marius parle : les héros sont immobiles, attaque = réplique suivante
func talking() -> bool:
	return seuil_t >= 0 and seuil_t < SEUIL.size() * SEUIL_T


## Le vieux projectionniste, celui du Paladium, explique qui se bat derrière la porte. On ne passe pas avant la fin ;
## le bouton d'attaque fait avancer.
func _seuil_tick() -> void:
	if not d.has("seuil"):
		return
	var x0 := float(d.seuil[0])
	var x1 := float(d.seuil[1])
	var hero = G.game.player
	if old == null and seuil_t < 0 and hero.gx > x1 - 360.0 and hero.gx < x1 and not G.game.locked and G.game.wave_i == int(d.last):
		old = Sprite2D.new()
		var im := (load("res://assets/ui/marius_full.png") as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.resize(roundi(im.get_width() * 320.0 / im.get_height()), 320, Image.INTERPOLATE_LANCZOS)
		old.texture = ImageTexture.create_from_image(im)
		old.centered = false
		old.scale = Vector2(0.34, 0.34)
		old.offset = Vector2(-im.get_width() * 0.5, -316.0)
		old.flip_h = true
		old.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var front := 0.0                                             # toujours devant le groupe, à bonne distance des armes
		for p in G.game.players:
			if is_instance_valid(p) and p.lives > 0:
				front = maxf(front, p.gx)
		var ox := maxf(front + 135.0, x1 - 260.0)
		if ox > x1 - 45.0 and ox < x1 + 60.0:                        # pas derrière le pilier de la porte
			ox = x1 + 60.0
		ox = minf(ox, G.game.cam_x + G.GAME_W - 40.0)                # et toujours à l'image
		old.position = Vector2(ox, roundf(G.band(ox, hero.gy).x + 16.0))
		G.game.world.add_child(old)
	if old == null or not is_instance_valid(old):
		return
	if seuil_t < 0:
		seuil_t = 0
	var n := SEUIL.size() * SEUIL_T
	if seuil_t < n:
		var at := seuil_t % SEUIL_T
		if at == 0:
			card = SEUIL[seuil_t / SEUIL_T]
			card_who = "LE VIEUX MARIUS"
			card_t = SEUIL_T + (30 if seuil_t < SEUIL_T * (SEUIL.size() - 1) else 0)     # la bulle reste affichée d'une phrase à l'autre
		seuil_t += 1
		if at > 45 and seuil_next:
			seuil_t = (seuil_t / SEUIL_T + 1) * SEUIL_T
		seuil_next = false
		for p in G.game.players:                 # tout le monde s'arrête et l'écoute
			if is_instance_valid(p):
				p.running = false
				if p.state in [G.ST.IDLE, G.ST.WALK]:
					p.vx = 0.0
					p.facing = 1 if old.position.x >= p.gx else -1
		old.modulate.a = clampf(seuil_t / 30.0, 0.0, 1.0)
	else:
		seuil_t += 1
		var k := (seuil_t - n) / 50.0                                     # il s'efface comme une image surexposée
		old.modulate = Color(1.0 + k * 2.0, 1.0 + k * 2.0, 1.0 + k * 1.6, 1.0 - k)
		if k >= 1.0:
			old.queue_free()


# ------------------------------------------------------------------ la fin
## Le monde ne se termine que lorsque le joueur a choisi
func may_end() -> bool:
	if G.game.wave_i != int(d.last) or chosen != "" and out_t <= 0:
		return true
	if end_t < 0:
		end_t = 0
		Audio.stop_music(2.0)
	return false


func _pads() -> Dictionary:
	var b := G.band(float(d.end_x) + 320.0, G.game.player.gy)
	return {"rembobiner": Vector2(G.arena_l + 170.0, b.x + 60.0), "arreter": Vector2(G.arena_r - 170.0, b.x + 60.0)}


func _end_tick() -> void:
	if end_t < 0:
		return
	end_t += 1
	if end_t == 40:
		card_who = "MARIUS"
		card = "« Rends-moi mon film… ou arrête-le.\nMais choisis. »"
		card_t = 190
	if chosen == "":
		if end_t < 60:
			return
		var ps := _pads()
		for k in ps:
			var on: bool = G.game.players.any(func(p): return is_instance_valid(p) and p.lives > 0 and p.gz < 1.0 and Vector2((p.gx - ps[k].x) / 54.0, (p.gy - ps[k].y) / 20.0).length() < 1.0)
			hold[k] = hold[k] + 1 if on else maxi(0, hold[k] - 3)
			if on and hold[k] % 20 == 1:
				Audio.cue("select", -6.0, 0.0)
			if hold[k] >= CHOICE_HOLD:
				chosen = k
				out_t = 420
				card_t = 0
				G.save_ending(k)
				Audio.cue("metal", 2.0)
				G.super_flash = 12
				break
		return
	if out_t > 0:
		out_t -= 1
		if chosen == "arreter" and out_t == 420 - 82:       # l'écran est blanc : le film de la seconde fin, puis l'épilogue
			Fin.play(G.game)
		for p in G.game.players:
			p.hitstop = maxi(p.hitstop, 2)


func bot_help(p: Player, h: Dictionary) -> void:
	for k in ["attack", "super"]:
		if end_t >= 60 and chosen == "":
			h[k] = false
	if end_t >= 60 and chosen == "":
		var c: Vector2 = _pads()["rembobiner" if "--fin=rembobiner" in OS.get_cmdline_user_args() else "arreter"]
		h.right = c.x > p.gx + 8.0
		h.left = c.x < p.gx - 8.0
		h.down = c.y > p.gy + 4.0
		h.up = c.y < p.gy - 4.0
		h.run = false
		h.jump = false
		return
	for w in pends:      # puits : il monte entre les deux lignes, là où le balancier ne passe qu'en haut de sa course
		if absf(p.gx - float(w.x)) < 330.0 and not (h.left or h.attack):
			var y := G.band(p.gx, p.gy).x + 52.0
			h.up = p.gy > y + 4.0
			h.down = p.gy < y - 4.0
			h.right = absf(p.gy - y) < 12.0 or absf(p.gx - float(w.x)) > 300.0
			return
	if not _seen(float(d.vide[0][0]) - 50.0, float(d.vide[0][1]) + 50.0):
		return
	var here := _hole_at(p.gx, p.gy, 6.0)
	var next := _hole_at(p.gx + (34.0 if h.right else -34.0), p.gy, 6.0)
	if here >= 0 and _hole_state(here) > 0:
		var mid := (float(d.holes[here][0]) + float(d.holes[here][1])) * 0.5
		h.attack = false
		h.super = false
		h.right = p.gx >= mid
		h.left = not h.right
		h.run = true
	elif next >= 0 and (_hole_state(next) > 0 or _hole_state(next, t + 60) > 0):
		# il contourne par la bande perforée
		h.right = false
		h.left = false
		h.up = p.gy < (float(d.hy[0]) + float(d.hy[1])) * 0.5
		h.down = not h.up


# ------------------------------------------------------------------ dessin
func _draw_city() -> void:
	if G.game == null:
		return
	var cx: float = G.game.cam_x
	var cy: float = G.game.cam_y
	if not _seen(float(d.vide[0][0]) - 60.0, float(d.vide[0][1]) + 60.0):
		return
	var tx: Texture2D = tex.vide
	var w := tx.get_width() / res
	var x := cx - fposmod(cx * 0.12, w) - 20.0
	var i := int(cx * 0.12 / w)
	while x < cx + G.GAME_W + 40.0:
		city.draw_texture_rect(tx, Rect2(x, cy - 34.0, w if i % 2 == 0 else -w, tx.get_height() / res), false)
		x += w
		i += 1


func _quad(i: int, m := 0.0) -> PackedVector2Array:
	var h: Array = d.holes[i]
	var y0: float = float(d.hy[0]) + m * 0.4
	var y1: float = float(d.hy[1]) - m * 0.4
	return PackedVector2Array([Vector2(float(h[0]) + m, y0), Vector2(float(h[1]) - m, y0), Vector2(float(h[2]) - m, y1), Vector2(float(h[3]) + m, y1)])


## Bord irrégulier d'une brûlure : le quadrilatère, découpé et mordu, grandit avec k
func _burn(i: int, k: float) -> PackedVector2Array:
	var q := _quad(i, 1.0)
	var c := (q[0] + q[1] + q[2] + q[3]) * 0.25
	var out := PackedVector2Array()
	for s in 4:
		for n in 9:
			var p: Vector2 = q[s].lerp(q[(s + 1) % 4], n / 9.0)
			var j := 0.93 + 0.05 * sin((s * 9 + n) * 0.9 + i * 3.1) + 0.02 * sin((s * 9 + n) * 2.3)
			out.append(c + (p - c) * j * k)
	return out


func _draw() -> void:
	if G.game == null:
		return
	var cx: float = G.game.cam_x
	for i in d.holes.size():
		var h: Array = d.holes[i]
		if float(h[1]) < cx - 40.0 or float(h[0]) > cx + G.GAME_W + 40.0:
			continue
		var st := _hole_state(i)
		var u: int = (t + i * 190) % (HOLE[0] + HOLE[1] + HOLE[2])
		if st == 0:
			# le film se répare : l'image réapparaît
			if u < 24:
				draw_colored_polygon(_burn(i, 1.0 - u / 24.0), Color(0.02, 0.02, 0.05))
			continue
		var k: float = 1.0 if st == 2 else (u - HOLE[0]) / float(HOLE[1])
		if st == 1:
			draw_colored_polygon(_quad(i), Color(1.0, 0.45, 0.1, 0.15 + 0.35 * k * (0.6 + 0.4 * sin(t * 0.4))))
			var c := _quad(i)
			c.append(c[0])
			draw_polyline(c, Color(1.0, 0.8, 0.4, 0.5 + 0.5 * k), 1.5)
			k = 0.05 + 0.45 * k
		else:
			k = minf(1.0, 0.5 + (u - HOLE[0] - HOLE[1]) / 12.0)
		var b := _burn(i, k)
		draw_colored_polygon(b, Color(0.02, 0.02, 0.05))
		if st == 2:
			for n in 9:      # quelques étoiles de statique dans le trou
				var p := Vector2(lerpf(float(h[0]) + 20.0, float(h[1]) - 20.0, fposmod(n * 0.37 + i * 0.13, 1.0)), lerpf(float(d.hy[0]) + 8.0, float(d.hy[1]) - 8.0, fposmod(n * 0.61, 1.0)))
				draw_rect(Rect2(p, Vector2(2, 1)), Color(TEAL, 0.35 + 0.35 * sin(t * 0.1 + n)))
		b.append(b[0])
		draw_polyline(b, Color(0.25, 0.08, 0.02), 6.0)
		draw_polyline(b, Color(EMBER, 0.75 + 0.25 * sin(t * 0.3 + i)), 3.0)
		draw_polyline(b, Color(1.0, 0.92, 0.6), 1.0)
	for g in d.gears:
		var c := Vector2(float(g[0]), float(g[1]))
		if c.x < cx - 200.0 or c.x > cx + G.GAME_W + 200.0:
			continue
		var tx: Texture2D = tex.disque
		_ell(self, c + Vector2(0, 5), GEAR * 1.06, Color(0.04, 0.02, 0.03, 0.85))
		var flat := Transform2D(0.0, GEAR, 0.0, Vector2.ZERO)
		for k in [[Vector2(0, 4), Color(0.32, 0.22, 0.14)], [Vector2.ZERO, Color(0.86, 0.82, 0.78)]]:
			draw_set_transform_matrix(Transform2D(0.0, c + k[0]) * flat * Transform2D(_gear_angle(g), Vector2.ZERO))
			draw_texture_rect(tx, Rect2(-1.04, -1.04, 2.08, 2.08), false, k[1])
		draw_set_transform_matrix(Transform2D.IDENTITY)
		# flèches du sens de rotation
		var s := signf(_spin(g))
		for i in 6:
			var a := TAU * i / 6.0 + _gear_angle(g)
			var p := c + Vector2(cos(a), sin(a)) * GEAR * 0.86
			var q := c + Vector2(cos(a - 0.10 * s), sin(a - 0.10 * s)) * GEAR
			var o := c + Vector2(cos(a - 0.10 * s), sin(a - 0.10 * s)) * GEAR * 0.72
			draw_polyline(PackedVector2Array([q, p, o]), Color(TEAL, 0.55 * absf(s)), 2.0)
	for w in pends:
		if not _seen(w.x - 300.0, w.x + 300.0):
			continue
		var y := _pend_y(w)
		var l := Vector2(w.x - 245.0, _slope(w, y, w.x - 245.0))
		var r := Vector2(w.x + 245.0, _slope(w, y, w.x + 245.0))
		draw_colored_polygon(PackedVector2Array([l - Vector2(0, 11), r - Vector2(0, 11), r + Vector2(0, 11), l + Vector2(0, 11)]), Color(1.0, 0.35, 0.2, 0.13))
		for o in [-11.0, 11.0]:
			draw_line(l + Vector2(0, o), r + Vector2(0, o), Color(1.0, 0.5, 0.3, 0.5), 1.0)
		var c := _blade(w)
		var q := clampf(1.0 - c.y / 200.0, 0.2, 1.0)
		_ell(self, Vector2(c.x, _slope(w, y, c.x)), Vector2(44.0, 9.0) * q, Color(0, 0, 0, 0.5 * q))
	if end_t >= 60 and chosen == "":
		var ps := _pads()
		for k in ps:
			var col := Color(1.0, 0.72, 0.3) if k == "rembobiner" else TEAL
			var a := clampf((end_t - 60) / 30.0, 0.0, 1.0)
			_ell(self, ps[k], Vector2(54, 20), Color(col, 0.22 * a))
			_ell(self, ps[k], Vector2(54, 20) * (1.0 + 0.06 * sin(t * 0.12)), Color(col, 0.9 * a), 2.0)
			_ell(self, ps[k], Vector2(54, 20) * (float(hold[k]) / CHOICE_HOLD), Color(col, 0.7 * a))


func _draw_pend(w: Dictionary) -> void:
	var tx: Texture2D = tex.balancier
	var a := _pend_a(w)
	var s := (PEND_ROD + 40.0) / (tx.get_height() / res)
	var wd := tx.get_width() / res * s
	var n: Node2D = w.n
	var v := cos(TAU * (t + w.t) / PEND_T)
	for i in [2, 1, 0]:                                  # filé de vitesse, comme le balancier du boss
		if i > 0 and absf(v) < 0.35:
			continue
		n.draw_set_transform(Vector2(0, -8.0 - PEND_ROD), -(a - i * 0.055 * v), Vector2.ONE)
		n.draw_texture_rect(tx, Rect2(-wd * 0.5, -40.0, wd, PEND_ROD + 40.0), false, Color(1, 1, 1, [1.0, 0.26, 0.12][i]))
	n.draw_set_transform(Vector2.ZERO)
	var c := _blade(w)
	if c.y < 30.0:                                       # la lame racle le sol : étincelles
		for i in 4:
			var o := Vector2(c.x - w.x + randf_range(-20, 20), _slope(w, 0.0, c.x))
			n.draw_line(o - Vector2(0, randf() * 8.0), o + Vector2(randf_range(-20, 20), -randf() * 26.0), Color(1.0, 0.95, 0.6, 0.8), 1.0)


func _txt(o: CanvasItem, c: Vector2, s: String, sz: int, col: Color, w := 520.0) -> void:
	var f := ThemeDB.fallback_font
	o.draw_set_transform(c, 0.0, Vector2(1.0, G.flip))
	o.draw_string_outline(f, Vector2(-w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w, sz, 5, Color(0.03, 0.02, 0.03, col.a))
	o.draw_string(f, Vector2(-w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_CENTER, w, sz, col)
	o.draw_set_transform(Vector2.ZERO)


func _draw_over() -> void:
	if G.game == null:
		return
	var o := over
	var r := Rect2(G.game.cam_x - 10.0, G.game.cam_y - 10.0, G.GAME_W + 20.0, G.GAME_H + 20.0)
	var c := Vector2(_cx(), G.game.cam_y + 60.0)
	# saut d'image : la marque de changement de bobine clignote en haut à droite
	if jump_t > JUMP_EVERY - JUMP_WARN and jump_t % 14 < 9:
		var p := Vector2(r.end.x - 170.0, G.game.cam_y + 34.0)
		o.draw_circle(p, 13.0, Color(0.05, 0.05, 0.05))
		o.draw_circle(p, 10.5, Color(1, 1, 1))
		o.draw_circle(p, 6.0, Color(0.05, 0.05, 0.05))
	if skip_t > 0:
		o.draw_rect(Rect2(r.position, Vector2(r.size.x, 40.0 + skip_t * 8.0)), Color(0, 0, 0, 0.9))
		for i in 6:
			o.draw_line(Vector2(r.position.x + randf() * r.size.x, r.position.y), Vector2(r.position.x + randf() * r.size.x, r.end.y), Color(1, 1, 1, 0.6), 1.0)
		o.draw_rect(r, Color(1, 1, 1, skip_t * 0.05))
	# souvenir : la lumière baisse en arrivant à la salle de montage
	var x: float = G.game.player.gx
	if _in(d.dream, x):
		var k := clampf((x - float(d.dream[1]) + 170.0) / 150.0, 0.0, 1.0)
		if k > 0.0:
			o.draw_rect(r, Color(0.0, 0.0, 0.03, 0.62 * k))
	if card_t > 0 and card != "":
		var a := clampf(card_t / 20.0, 0.0, 1.0)
		var l := card.split("\n")
		var hh := 26.0 + 17.0 * l.size()
		if G.game.players.size() > 1:            # à plusieurs, sous les barres de vie
			c.y += 40.0
		var bx := Rect2(c.x - 210.0, c.y - 14.0, 420.0, hh)
		o.draw_rect(bx, Color(0.03, 0.02, 0.03, 0.88 * a))
		o.draw_rect(bx.grow(-4.0), Color(0.93, 0.88, 0.76, 0.9 * a), false, 1.2)
		if card_who != "":
			_txt(o, Vector2(c.x, c.y - 20.0), card_who, 10, Color(1.0, 0.78, 0.4, a), 400.0)
		for i in l.size():
			_txt(o, Vector2(c.x, c.y + 12.0 + i * 17.0), l[i], 12, Color(0.96, 0.92, 0.82, a), 400.0)
	if end_t >= 60 and chosen == "":
		var ps := _pads()
		_txt(o, ps.rembobiner - Vector2(0, 118), "REMBOBINER", 17, Color(1.0, 0.78, 0.4))
		_txt(o, ps.rembobiner - Vector2(0, 102), "Marius oublie, l'histoire recommence", 9, Color(1, 0.95, 0.85))
		_txt(o, ps.arreter - Vector2(0, 118), "ARRÊTER LE PENDULE", 17, TEAL)
		_txt(o, ps.arreter - Vector2(0, 102), "Le temps repart, Marius se souvient", 9, Color(0.9, 1, 1))
	if chosen != "":
		var u := 420 - out_t
		var bg := Color(0.02, 0.01, 0.02) if chosen == "rembobiner" else Color(0.97, 0.95, 0.88)
		if chosen == "rembobiner":
			for i in 18:
				var y := fposmod(i * 61.7 - t * 9.0, r.size.y)
				o.draw_rect(Rect2(r.position.x, r.position.y + y, r.size.x, randf_range(1.0, 5.0)), Color(1.0, 0.85, 0.6, 0.2))
		o.draw_rect(r, Color(bg, clampf((u - 20) / 60.0, 0.0, 1.0)))
		var ink := Color(0.98, 0.93, 0.82) if chosen == "rembobiner" else Color(0.98, 0.98, 1.0)
		var i := 0
		for s in ENDS[chosen]:
			_txt(o, Vector2(c.x, G.game.cam_y + 150.0 + i * 34.0), s, 15, Color(ink, clampf((u - 90 - i * 75) / 30.0, 0.0, 1.0)), 600.0)
			i += 1
