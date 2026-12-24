class_name Lift
extends Node2D
## MONTE-CHARGE (Quartier Doré) : une plateforme qui monte pendant un combat. Sa zone de sol monte pour de bon ;
## tout ce qui est posé dessus (héros, ennemis, objets, effets) est emmené, et la caméra suit.
## Le fond (plancher, garde-corps) passe sous les personnages ; les montants avant passent devant eux.

const FAST := 2.0            # vitesse une fois la vague nettoyée
var reg: Dictionary          # sa zone de sol (world.json, "regions")
var wave := 0                # vague pendant laquelle il monte
var speed := 0.5
var goal := 0.0              # hauteur d'arrivée
var riding := false
var back_y := 0.0            # hauteur de l'arrière du plancher dans l'image (unités)
var front: Sprite2D
var dock: Sprite2D           # bout de palier entre la plateforme et les toits, montré à l'arrivée
var gear: LiftGear          # le treuil : roues et câbles entraînés par la course
var _acc := 0.0
var _t := 0


func setup(d: Dictionary, dir: String, res: float, world: Node2D) -> void:
	reg = G.floors[int(d.region)]
	wave = int(d.wave)
	speed = float(d.speed)
	back_y = float(d.back)
	goal = float(reg.lift)
	twin = bool(d.get("twin", false))
	var img := str(d.get("img", "lift"))
	for n in ["lift_dock", "lift", "lift_front"]:
		var sp := Sprite2D.new()
		sp.texture = G.load_texture(dir + n.replace("lift", img) + ".png")
		sp.centered = false
		sp.scale = Vector2.ONE / res
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if n == "lift_dock" and twin:
			sp.offset = Vector2(0, -back_y * res)      # tronçon central : il relie les deux plateformes jusqu'au départ
			dock = sp
			add_child(sp)
		elif n == "lift_dock":
			sp.position = Vector2(float(reg.x1) - float(reg.x0) - sp.texture.get_width() / res, -10.0)
			sp.visible = false
			dock = sp
			add_child(sp)
		elif n == "lift":
			sp.offset = Vector2(0, -back_y * res)
			add_child(sp)
		else:
			# trié avec les personnages : ancré au bord avant du plancher
			sp.offset = Vector2(0, -(back_y + float(reg.h) - 6.0) * res)
			front = sp
			world.add_child(sp)
	if twin:
		_make_shade()
	if FileAccess.file_exists(dir + "roue_engrenage.png") or ResourceLoader.exists(dir + "roue_engrenage.png"):
		gear = LiftGear.new()
		gear.setup(dir, back_y)
		add_child(gear)
	_place()


func _place() -> void:
	position = Vector2(float(reg.x0), float(reg.top))
	if not twin:
		dock.visible = arrived()
	front.position = Vector2(float(reg.x0), float(reg.top) + float(reg.h) - 6.0)


func arrived() -> bool:
	return float(reg.top) >= goal if twin else float(reg.top) <= goal


## Partie commencée plus loin (bancs de test) : il est déjà en haut
func skip() -> void:
	reg.top = goal
	if twin:
		dock.visible = false
	_place()


func start() -> void:
	riding = true
	_t = 0
	Audio.cue("metal", -2.0)
	G.shake = maxf(G.shake, 5.0)
	for p in G.game.players:
		p.gx = clampf(p.gx, float(reg.x0) + 60.0, float(reg.x1) - 60.0)


## Une image de montée ; done : la vague est nettoyée, on accélère
func tick(done: bool) -> void:
	_t += 1
	if _t > 40 and not arrived():
		_acc += (FAST if done else speed) * clampf((_t - 40) / 60.0, 0.1, 1.0)
	var n := int(_acc)           # pas entiers : personnages et plancher restent calés au pixel
	_acc -= n
	n = mini(n, int(absf(float(reg.top) - goal)))
	var y0 := float(reg.top)
	if n > 0:
		if twin:
			n = -n             # ceux-là descendent
		reg.top = y0 - n
		if gear != null:
			gear.turn(-n)
		for c in G.game.world.get_children():
			if c == front or not (c is Node2D) or c.position.x < float(reg.x0) - 40.0 or c.position.x > float(reg.x1) + 40.0:
				continue
			if absf(c.position.y - y0) > 420.0:
				continue
			c.position.y -= n
			if "gy" in c:
				c.gy -= n
			if c is Fighter and not is_nan(c._fpy):
				c._fpy -= n
		_place()
		if arrived():
			G.shake = maxf(G.shake, 6.0)
			Audio.cue("metal", 0.0)
			G.game.fx_dust(float(reg.x0) + 60.0, float(reg.top) + float(reg.h) - 4.0)
			G.game.fx_dust(float(reg.x1) - 60.0, float(reg.top) + float(reg.h) - 4.0)
	if _t % 46 == 0 and not arrived():
		Audio.cue("metal_hit", -20.0)
	if twin:
		_twin_tick()
	# le plancher est en perspective : plus étroit au fond, on ne marche pas dans le vide des coins
	for f in G.game.players + G.game.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(f) or f.has_meta("falling"):
			continue
		f.gy = clampf(f.gy, float(reg.top) + 2.0, float(reg.top) + float(reg.h) - 2.0)
		var k := clampf((f.gy - float(reg.top)) / float(reg.h), 0.0, 1.0)
		var m := lerpf(118.0, 44.0, k)
		f.gx = clampf(f.gx, float(reg.x0) + m, float(reg.x1) - m)
	if arrived() and done:
		riding = false
		dock.visible = dock.visible and not twin


# ------------------------------------------------------------------ ascenseurs jumeaux
## Deux plateformes côte à côte, un vide au milieu. On le franchit d'un saut ; qui y retombe est perdu.
## Les ennemis bondissent d'une plateforme à l'autre pour rejoindre leur cible ; frappés en plein vol, ils tombent.
const EDGE_IN := 9.0         # rive : un pied dans le vide se rattrape
var twin := false
var break_t := -1            # chute du tronçon central
var _side := {}              # combattant -> plateforme (-1 gauche, 1 droite) où il a eu les pieds en dernier
var _air := {}               # il était en l'air à l'image précédente
var _hop_cd := {}


var shade: Polygon2D = null  # l'obscurité au fond du vide


func _make_shade() -> void:
	shade = Polygon2D.new()
	var a := pit().x - float(reg.x0)
	var b := pit().y - float(reg.x0)
	var h := float(reg.h)
	shade.polygon = PackedVector2Array([Vector2(a, -4), Vector2(b, -4), Vector2(b, h * 0.55), Vector2(b, h + 90), Vector2(a, h + 90), Vector2(a, h * 0.55)])
	var c := Color(0.015, 0.01, 0.03)
	shade.vertex_colors = PackedColorArray([Color(c, 0.35), Color(c, 0.35), Color(c, 0.85), Color(c, 0.97), Color(c, 0.97), Color(c, 0.85)])
	shade.modulate.a = 0.0
	add_child(shade)
	move_child(shade, 0)


func pit() -> Vector2:
	return Vector2(float(reg.pit[0]), float(reg.pit[1])) if twin else Vector2.ZERO


## Le vide est ouvert (après la chute du tronçon, jusqu'à l'arrivée en bas)
func pit_open() -> bool:
	return twin and riding and break_t > 8 and not arrived()


func side_of(x: float) -> int:
	return -1 if x < (pit().x + pit().y) * 0.5 else 1


func _twin_tick() -> void:
	var pt := pit()
	if pit_open():
		# un objet lâché au-dessus du vide glisse jusqu'à la plateforme la plus proche : le ramasser ne doit pas être un piège
		for it in get_tree().get_nodes_in_group("pickups"):
			if it.gx > pt.x - 14.0 and it.gx < pt.y + 14.0:
				it.gx += 2.5 * side_of(it.gx)
				it.vx = 0.0
	if _t == 24:
		G.game.fx_text((pt.x + pt.y) * 0.5, float(reg.top) + 30.0, 70, "LE PLANCHER LÂCHE !", G.C_DANGER)
		Audio.cue("metal_break", 0.0)
	if _t >= 24 and _t < 70 and _t % 4 == 0:
		G.shake = maxf(G.shake, 2.5)
		G.game.fx_spark(randf_range(pt.x, pt.y), float(reg.top) + randf_range(10.0, 90.0), randf_range(0.0, 20.0), false)
	if _t == 70:
		break_t = 0
		Audio.cue("metal_break", 2.0)
		G.shake = maxf(G.shake, 9.0)
		for p in G.game.players + G.game.get_tree().get_nodes_in_group("enemies"):
			if p.gx > pt.x - 14.0 and p.gx < pt.y + 14.0:
				p.gx = pt.x - 16.0 if side_of(p.gx) < 0 else pt.y + 16.0       # il saute sur le côté à temps
	if break_t >= 0 and shade != null:
		shade.modulate.a = minf(1.0, break_t / 20.0) if not arrived() else maxf(0.0, shade.modulate.a - 0.05)
	if break_t >= 0 and dock.visible:
		break_t += 1
		dock.position = Vector2(sin(break_t * 0.3) * 2.0, 0.16 * break_t * break_t)
		dock.rotation = break_t * 0.0012
		if break_t > 70:
			dock.visible = false
	if not pit_open():
		return
	for f in G.game.players + G.game.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(f) or f.has_meta("falling"):
			continue
		var up: bool = f.gz > 0.5 or f.state in [G.ST.AIRBORNE, G.ST.JUMP] or f.get("dropping") == true
		if up:
			_air[f] = true
			continue
		var inside: bool = f.gx > pt.x + EDGE_IN and f.gx < pt.y - EDGE_IN
		if inside and _air.get(f, false) and f.state != G.ST.DEAD:
			_drop(f)
			continue
		_air[f] = false
		if f.gx > pt.x - 4.0 and f.gx < pt.y + 4.0:
			# au bord, on s'arrête : seul un saut raté ou une projection fait tomber
			var sd: int = _side.get(f, side_of(f.gx)) if inside else side_of(f.gx)
			f.gx = pt.x - 4.0 if sd < 0 else pt.y + 4.0
		_side[f] = side_of(f.gx)
		if f is Enemy:
			_hop_think(f, pt)


func _hop_think(e: Enemy, pt: Vector2) -> void:
	var cd: int = _hop_cd.get(e, randi_range(20, 70))
	_hop_cd[e] = maxi(0, cd - 1)
	if cd > 0 or not (e.state in [G.ST.IDLE, G.ST.WALK]) or e.hop_t > 0 or e.entering:
		return
	var p: Fighter = e.pick_player()
	if p == null or p.state == G.ST.DEAD or side_of(p.gx) == side_of(e.gx) or p.has_meta("falling"):
		return
	# les tireurs restent volontiers en face ; les autres prennent leur élan depuis la rive
	if e.kind == "gunner" and randf() > 0.004:
		return
	var rim := pt.x - 4.0 if side_of(e.gx) < 0 else pt.y + 4.0
	if absf(e.gx - rim) > (90.0 if e.kind != "vault" else 40.0):
		return
	var land := pt.y + randf_range(26.0, 70.0) if side_of(e.gx) < 0 else pt.x - randf_range(26.0, 70.0)
	e.hop_to(land)
	_hop_cd[e] = randi_range(150, 260)


## Dans le vide : l'ennemi est éliminé, le héros perd une vie
func _drop(f: Fighter) -> void:
	_air[f] = false
	var c := Vector2((pit().x + pit().y) * 0.5, f.gy)
	if f is Player:
		if f.invuln > 0 and f.state != G.ST.LAND and f.state != G.ST.KNOCKDOWN:
			f.gx = pit().x - 14.0 if _side.get(f, -1) < 0 else pit().y + 14.0
			return
		f.set_meta("pit_x", pit().x - 40.0 if _side.get(f, -1) < 0 else pit().y + 40.0)
	G.game.street._start_fall(f, c, true)


## Le petit robot de démonstration sait traverser
func bot_help(p: Player, h: Dictionary, best: Fighter) -> void:
	if not pit_open() or best == null or side_of(best.gx) == side_of(p.gx):
		return
	var d := side_of(best.gx)
	h.attack = false
	h.super = false
	h.jump = false
	h.dodge = false
	h.right = d > 0
	h.left = d < 0
	h.run = true
	var rim := pit().x if d > 0 else pit().y
	if absf(p.gx - rim) < 16.0 and p.gz <= 0.0:
		h.jump = p.demo_frame % 6 < 3
