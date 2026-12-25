class_name CoeurFoes
## LES GENS DU CINÉMA (Le Cœur) : ce que chaque ennemi du monde 8 sait faire. Appelé par enemy.gd.

const KINDS := ["extra", "usher", "automat", "clocker", "stunt", "camera", "reeler", "counter"]
const CUT := 8                   # Figurant : images entre deux sauts d'image
const BOOST := 420               # Automate : durée de sa remontée
## portée, coup, largeur, hauteur, armure
const BODY := {
	"extra": [78.0, "e_cane", 22.0, 70.0, 0], "usher": [58.0, "e_club", 22.0, 74.0, 0], "automat": [120.0, "e_spring", 24.0, 78.0, 1],
	"clocker": [94.0, "e_staff", 24.0, 76.0, 0], "stunt": [128.0, "e_lash", 22.0, 74.0, 0], "camera": [66.0, "e_camslam", 28.0, 80.0, 1],
	"reeler": [92.0, "e_mace", 30.0, 72.0, 1], "counter": [86.0, "e_iron", 40.0, 92.0, 4]}


static func setup(e: Enemy, k: String) -> void:
	var b: Array = BODY[k]
	e.reach = b[0]
	e.atk_move = b[1]
	e.body_w = b[2]
	e.body_h = b[3]
	e.armor = b[4]
	e.throw_cd = randi_range(50, 150)


static func pick(e: Enemy, _p: Fighter) -> String:
	match e.kind:
		"extra":
			return "e_fkick" if randf() < 0.4 else "e_cane"
		"counter":
			return "e_ball" if randf() < 0.5 else "e_iron"
	return e.atk_move


## Vrai si l'ennemi a déjà géré cette image
static func tick(e: Enemy, p: Fighter) -> bool:
	if p == null or p.state == G.ST.DEAD:
		return false
	var dx := absf(p.gx - e.gx)
	var dy := absf(p.gy - e.gy)
	var to := 1 if p.gx >= e.gx else -1
	var free: bool = not e.has_token and e.gx > G.arena_l + 16 and e.gx < G.arena_r - 16
	var cut := int(e.get_meta("cut", 0))
	if cut > 0:
		# le film saute : il est ici, puis d'un coup plus près
		e.set_meta("cut", cut - 1)
		e.state = G.ST.IDLE
		e.facing = to
		e.alpha = 0.35 if cut % CUT > CUT - 3 else 1.0
		if cut % CUT == 0 and dx > 44.0:
			e.gx = clampf(e.gx + to * 36.0, G.arena_l + 14.0, G.arena_r - 14.0)
			e.gy = move_toward(e.gy, p.gy, 9.0)
			Audio.cue("select", -14.0, 0.2)
		if cut == 1:
			e.alpha = 1.0
			if dy < 9.0 and dx < 90.0:
				e.move_start("e_cane")
		return true
	var boost := int(e.get_meta("boost", 0))
	if boost > 0:
		e.set_meta("boost", boost - 1)
		if boost % 14 == 0:
			G.game.fx_dust(e.gx - e.facing * 16.0, e.gy)
		if boost == 1:
			e.spd /= 1.6
			e.cd_mul /= 0.45
	if e.throw_cd > 0 or not free:
		return false
	match e.kind:
		"extra":
			if dx > 100.0 and dx < 260.0:
				e.throw_cd = randi_range(240, 380)
				e.set_meta("cut", CUT * 3)
				return true
		"usher":
			if dx > 50.0 and dx < 135.0 and dy < 8.0 and p.gz < 20.0 and e._kairos_others(["e_beam"]) == 0:
				return _go(e, to, "e_beam", 260, 380, "cone")
		"automat":
			if dx > 130.0 and boost == 0:
				e.set_meta("wound", false)
				return _go(e, to, "e_wind", 560, 760)
		"clocker":
			if dx < 280.0 and e._kairos_others(["e_dial"]) == 0:
				return _go(e, to, "e_dial", 420, 560)
		"stunt":
			if dx > 90.0 and dx < 210.0 and dy < 12.0 and p.gz < 20.0:
				return _go(e, to, "e_salto", 200, 320)
		"camera":
			if dx > 90.0 and dx < 215.0 and dy < 12.0 and e._kairos_others(["e_film"]) == 0:
				return _go(e, to, "e_film", 300, 420, "film")
		"reeler":
			if dx > 80.0 and dy < 16.0 and e._kairos_others(["e_roll"]) == 0:
				return _go(e, to, "e_roll", 280, 400)
	return false


static func _go(e: Enemy, f: int, m: String, c0: int, c1: int, tool := "") -> bool:
	e.throw_cd = randi_range(c0, c1)
	e.facing = f
	e.vx = 0.0
	e.thrown = false
	e.move_start(m)
	if tool != "":
		Seance.spawn(tool, e, e.gx, e.gy)
	return true


## Pendant un coup
static func attack(e: Enemy) -> void:
	var su: int = e.move.startup
	var f := e.mframe
	var p := e.pick_player()
	match e.move.name:
		"e_wind":
			# il se remonte : on a le temps de le faire taire
			if f % 12 == 0:
				Audio.cue("metal_hit", -12.0, 0.2)
			if f == su and not e.get_meta("wound", false):
				e.set_meta("wound", true)
				e.set_meta("boost", BOOST)
				e.spd *= 1.6
				e.cd_mul *= 0.45
				Audio.cue("metal", 0.0)
				G.game.fx_text(e.gx, e.gy, e.body_h + 8.0, "REMONTÉ À BLOC !", Seance.BRASS)
		"e_dial":
			if f == su and p != null:
				Audio.cue("metal", -4.0)
				G.game.fx_dust(e.gx + e.facing * 20.0, e.gy)
				var b := G.band(p.gx, p.gy)
				Seance.spawn("slow", e, clampf(p.gx, G.arena_l + 60.0, G.arena_r - 60.0), clampf(p.gy, b.x + 18.0, b.y - 14.0))
		"e_salto":
			# roulé en l'air, puis le pied
			if f >= 8 and f <= su + 8:
				var k := float(f - 8) / su
				e.gz = sin(PI * k) * 46.0
				e.gx = clampf(e.gx + e.facing * 5.0, G.arena_l + 14.0, G.arena_r - 14.0)
				if p != null:
					e.gy = move_toward(e.gy, p.gy, 0.7)
			elif f == su + 9:
				e.gz = 0.0
				G.game.fx_dust(e.gx, e.gy)
		"e_roll":
			if f > su and f <= su + e.move.active:
				e.gx += e.facing * 6.0
				if p != null and not e.thrown:
					e.gy = move_toward(e.gy, p.gy, 0.5)
				if f % 6 == 0:
					G.game.fx_dust(e.gx - e.facing * 18.0, e.gy)
				if e.gx < G.arena_l + 26.0 and e.facing < 0 or e.gx > G.arena_r - 26.0 and e.facing > 0:
					# il rebondit sur le bord de l'image et repart
					e.facing = -e.facing
					e.hit_list = []
					Audio.cue("metal_hit", -4.0)
					G.shake = maxf(G.shake, 2.5)
		"e_ball":
			if f == su + 1:
				G.shake = maxf(G.shake, 7.0)
				Audio.cue("metal", 0.0)
				G.game.fx_dust(e.gx + e.facing * 96.0, e.gy)
				for d in [-1, 1]:
					var wv := Projectile.new()       # une onde de chaque côté du boulet : on saute
					wv.wave_from(e.gx + e.facing * 96.0 + d * 14.0, e.gy, d, e)
					G.game.world.add_child(wv)
