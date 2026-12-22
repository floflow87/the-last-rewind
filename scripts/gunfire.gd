class_name Gunfire
extends Node2D
## RAFALE DU PORTE-FLINGUE (Quartier Doré) : pendant la visée, sa ligne de tir s'allume au sol ;
## puis cinq balles filent sur cette ligne. On l'évite en changeant de profondeur, en sautant,
## ou en se mettant derrière un obstacle (taxi, piano, table de jeu).

const MUZZLE := Vector2(50.0, 71.0)      # bouche du canon : distance devant lui, hauteur
const LANE := 9.0                        # demi-largeur de la ligne de tir
const SHOTS := 5
const EVERY := 7
const HOP := 34.0                        # au-dessus de cette hauteur, les balles passent dessous

var who: Enemy
var dir := 1
var x_end := 0.0
var over: Node2D                         # traçantes (la flamme est peinte dans la planche) : devant les personnages
var tr: Array = []                       # [âge, x de fin]
var shots := 0


func setup(e: Enemy) -> void:
	who = e
	dir = e.facing
	over = Node2D.new()
	over.draw.connect(_draw_over)
	G.game.world.add_child(over)
	_place()


func _place() -> void:
	position = Vector2(roundf(who.gx), roundf(who.gy))
	over.position = position + Vector2(0, 1)


func _exit_tree() -> void:
	if is_instance_valid(over):
		over.queue_free()


## Où s'arrête une balle : bord de l'arène ou premier obstacle sur la ligne
func _reach() -> float:
	var x0 := who.gx + dir * 20.0
	var x1 := G.arena_r + 20.0 if dir > 0 else G.arena_l - 20.0
	for w in get_tree().get_nodes_in_group("wrecks"):
		var b: Array = w.box()
		if who.gy > b[2] - 5.0 and who.gy < b[3] + 5.0:
			var near: float = b[0] if dir > 0 else b[1]
			if (near - x0) * dir > 0.0 and (x1 - near) * dir > 0.0:
				x1 = near
	return x1


func _fire() -> void:
	shots += 1
	Audio.cue("shotgun", -9.0, 0.18)
	var best: Fighter = null
	for p in G.game.players:
		if not is_instance_valid(p) or p.invuln > 0 or p.gz > HOP or p.state in [G.ST.DEAD, G.ST.KNOCKDOWN, G.ST.AIRBORNE]:
			continue
		if absf(p.gy - who.gy) > LANE + 3.0 or (p.gx - who.gx) * dir < 0.0 or (x_end - p.gx) * dir < 0.0:
			continue
		if best == null or absf(p.gx - who.gx) < absf(best.gx - who.gx):
			best = p
	if best != null:
		best.take_hit(who, Moves.get_move("e_bullet_end" if shots == SHOTS else "e_bullet"))
		G.game.fx_spark(best.gx - dir * 6.0, best.gy + 1, best.gz + 46.0, false, best)
		tr.append([0, best.gx])
	else:
		tr.append([0, x_end])
		if absf(x_end - who.gx) > 30.0 and x_end > G.arena_l and x_end < G.arena_r:
			G.game.fx_spark(x_end, who.gy + 1, 30.0, false)


func _physics_process(_d: float) -> void:
	if G.game != null and G.game.ultra_t > 0:
		return
	for a in tr:
		a[0] += 1
	tr = tr.filter(func(a): return a[0] < 5)
	var on: bool = is_instance_valid(who) and who.state == G.ST.ATTACK and who.move != null and who.move.name == "e_burst"
	if not on or who.mframe > who.move.startup + who.move.active:
		if tr.is_empty():
			queue_free()
			return
	elif who.hitstop <= 0:
		_place()
		x_end = _reach()
		var k: int = who.mframe - who.move.startup
		if k > 0 and k % EVERY == 1 and shots < SHOTS:
			_fire()
	queue_redraw()
	over.queue_redraw()


## La ligne de tir au sol : elle se resserre et s'embrase juste avant la rafale
func _draw() -> void:
	if not is_instance_valid(who) or who.move == null:
		return
	var k := clampf(float(who.mframe) / who.move.startup, 0.0, 1.0)
	var live: bool = who.mframe > who.move.startup
	var x0 := dir * 26.0
	var x1 := x_end - position.x
	if (x1 - x0) * dir <= 0.0:
		return
	var hw := lerpf(LANE + 7.0, LANE - 3.0, k)
	var a := 0.10 + 0.30 * k + (0.18 if int(who.mframe / 3.0) % 2 == 0 and k > 0.6 else 0.0)
	var col := Color(1.0, 0.16, 0.12) if not live else Color(1.0, 0.75, 0.3)
	draw_rect(Rect2(minf(x0, x1), -hw, absf(x1 - x0), hw * 2.0), Color(col, a * 0.55))
	for s in [-1.0, 1.0]:
		draw_line(Vector2(x0, s * hw), Vector2(x1, s * hw), Color(col, minf(1.0, a * 1.8)), 1.0)
	# tirets qui filent vers la cible
	var n := int(absf(x1 - x0) / 34.0)
	for i in n + 1:
		var u := i * 34.0 + fmod(who.mframe * (1.0 + 2.0 * k), 34.0)
		if u + 14.0 < absf(x1 - x0):
			draw_line(Vector2(x0 + dir * u, 0), Vector2(x0 + dir * (u + 14.0), 0), Color(1.0, 0.82, 0.55, minf(1.0, a * 1.7)), 1.5)


func _draw_over() -> void:
	var m := Vector2(dir * MUZZLE.x, -MUZZLE.y) * (who.vis_scale if is_instance_valid(who) else 1.0)
	for a in tr:
		var k: float = 1.0 - a[0] / 5.0
		var x1: float = a[1] - over.position.x
		if a[0] < 3:
			over.draw_line(m, Vector2(x1, m.y + 6.0), Color(1.0, 0.86, 0.5, 0.75 * k), 2.0)
			over.draw_line(m, Vector2(x1, m.y + 6.0), Color(1, 1, 0.92, k), 1.0)
