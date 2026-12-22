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
var _acc := 0.0
var _t := 0


func setup(d: Dictionary, dir: String, res: float, world: Node2D) -> void:
	reg = G.floors[int(d.region)]
	wave = int(d.wave)
	speed = float(d.speed)
	back_y = float(d.back)
	goal = float(reg.lift)
	for n in ["lift_dock", "lift", "lift_front"]:
		var sp := Sprite2D.new()
		sp.texture = G.load_texture(dir + n + ".png")
		sp.centered = false
		sp.scale = Vector2.ONE / res
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if n == "lift_dock":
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
	_place()


func _place() -> void:
	position = Vector2(float(reg.x0), float(reg.top))
	dock.visible = arrived()
	front.position = Vector2(float(reg.x0), float(reg.top) + float(reg.h) - 6.0)


func arrived() -> bool:
	return float(reg.top) <= goal


## Partie commencée plus loin (bancs de test) : il est déjà en haut
func skip() -> void:
	reg.top = goal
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
	n = mini(n, int(float(reg.top) - goal))
	var y0 := float(reg.top)
	if n > 0:
		reg.top = y0 - n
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
	# le plancher est en perspective : plus étroit au fond, on ne marche pas dans le vide des coins
	for f in G.game.players + G.game.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(f):
			continue
		f.gy = clampf(f.gy, float(reg.top) + 2.0, float(reg.top) + float(reg.h) - 2.0)
		var k := clampf((f.gy - float(reg.top)) / float(reg.h), 0.0, 1.0)
		var m := lerpf(118.0, 44.0, k)
		f.gx = clampf(f.gx, float(reg.x0) + m, float(reg.x1) - m)
	if arrived() and done:
		riding = false
