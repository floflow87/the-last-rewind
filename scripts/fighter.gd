class_name Fighter
extends Node2D
## PERSONNAGE GÉNÉRIQUE (joueuse et ennemis)
## gx = position horizontale, gy = profondeur au sol, gz = hauteur au-dessus du sol.
## Le nœud est placé en (gx, gy) : le tri par y (y_sort) gère l'ordre d'affichage.

const ST = G.ST

var team := 0
var last_hitter = null      # dernier joueur qui l'a touché (score du KO en coop)
var hp := 100
var hp_max := 100
var gx := 0.0
var _fpx := NAN             # position au sol à l'image précédente (zones de sol, voir G.floor_fix)
var _fpy := NAN
var gy := 0.0
var gz := 0.0
var vx := 0.0
var vz := 0.0
var facing := 1
var state: int = ST.IDLE
var move = null                 # Dictionary du coup en cours, ou null
var mframe := 0
var hit_list: Array = []
var hitstop := 0
var hit_flash := 0
var stun := 0
var timer := 0
var invuln := 0
var juggles := 0
# COMBO MORTEL (ennemis ordinaires) : voir _link()
var relance := ""            # dernière relance reçue
var quick := false              # sa dernière relance était parfaite : il récupère plus vite
var streak := 0              # sa plus longue suite de parfaits depuis qu'il a quitté le sol
var faults := 0              # relances ratées depuis qu'il a quitté le sol : chacune coûte plus cher
var recent: Array = []       # les dernières relances : aucune ne resert avant trois autres
var relance_f := -999
var perfects := 0            # relances parfaites d'affilée depuis qu'il a quitté le sol
var otg_n := 0               # ramassages au sol ratés depuis le début du combo
var spike_ok := true
var chain_ok := true          # la dernière relance au sol était bien placée : le piqué rendra sa hauteur
var bounced := false
var has_token := false
var meter := 0
var body_w := 22.0
var body_h := 50.0
var anim := 0                   # compteur d'images, pour l'animation
var alpha := 1.0
var running := false
var vis_scale := 1.0             # agrandissement d'affichage (G.CHAR_SCALE pour les personnages)
var fall_on := false             # il tombe dans un trou ou dans le vide : street.gd pose et fait tourner tout le corps
var fall_p := 0.0                # pose de la chute (0 à 1 dans l'animation « projeté »)
var fell := false                # tombé : invisible jusqu'à son retour
var spiked := false              # écrasé par un piqué : rebondira haut en touchant le sol

static var _flash_shader: Shader


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR   # planches HD : lissées à l'affichage
	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = """
shader_type canvas_item;
uniform float flash = 0.0;
uniform float hue = 0.0;
uniform float sat = 1.0;
uniform float val = 1.0;
uniform float lift = 0.0;      // relève les tons sombres (costume bleu nuit), sans toucher aux contours ni aux blancs
uniform bool protect_skin = false;
uniform vec4 hole = vec4(0.0, 100000.0, 1.0, 0.0);   // centre et demi-axes du trou où il tombe (repère du canevas)
uniform vec2 side = vec2(-100000.0, 100000.0);      // les bords d'un vide : ce qui dépasse passe derrière
varying float ly;
varying vec2 wp;
void vertex() { ly = VERTEX.y; wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
void fragment() {
	// chute dans une plaque d'égout : ce qui est sous le niveau de la rue disparaît
	float hx = (wp.x - hole.x) / hole.z;
	if (wp.y > hole.y + hole.w * sqrt(max(0.0, 1.0 - hx * hx)) || wp.x < side.x || wp.x > side.y) { discard; }
	vec4 c = texture(TEXTURE, UV) * COLOR;
	// variante de couleur (ennemis recolorés) : on ne touche pas aux tons chair (teinte 0.0-0.11)
	if (hue != 0.0 || sat != 1.0 || val != 1.0) {
		vec3 h = rgb2hsv(c.rgb);
		if (!protect_skin || h.x > 0.12 || h.y < 0.25) { h.x = fract(h.x + hue); }
		h.y = clamp(h.y * sat, 0.0, 1.0);
		h.z = clamp(h.z * val, 0.0, 1.0);
		c.rgb = hsv2rgb(h);
	}
	if (lift > 0.0 && c.a > 0.6) {
		float l = max(c.r, max(c.g, c.b));
		float k = clamp((l - 0.05) / 0.10, 0.0, 1.0) * clamp((0.85 - l) / 0.4, 0.0, 1.0);
		c.rgb *= 1.0 + k * (min(pow(max(l, 0.02), -lift), 1.9) - 1.0);
	}
	// l'ombre (alpha faible) ne clignote pas
	if (c.a > 0.6) { c.rgb = mix(c.rgb, vec3(1.0), flash); }
	COLOR = c;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _flash_shader
	material = mat


# ------------------------------------------------------------------ coups
func move_start(n: String) -> void:
	var m: Dictionary = Moves.get_move(n, move_hero())
	move = m
	mframe = 0
	if m.get("anim", "") == "slide":
		Audio.cue("slide", -3.0)         # glissade au sol
	hit_list = []
	state = ST.ATTACK
	if m.move_vx != 0.0:
		vx = facing * m.move_vx
	elif not m.air:
		vx = 0.0
	if m.move_vz != 0.0:
		vz = m.move_vz
		gz = max(gz, 0.5)
	quick = false
	if m.meter_cost > 0:
		meter -= m.meter_cost
	if m.invuln > 0:
		invuln = max(invuln, m.invuln)
	if m.is_super:
		G.super_flash = 14
		G.shake = max(G.shake, 3.0)


func move_total() -> int:
	return move.startup + move.active + move.recovery


func move_is_active() -> bool:
	return mframe > move.startup and mframe <= move.startup + move.active


## Hitbox monde du coup en cours : [gauche, droite, z bas, z haut]
func move_hitbox(m: Dictionary = move) -> Array:
	var hb: Array = (m.hb as Array).map(func(v): return v * vis_scale)
	if m.travel > 0.0 and m == move and mframe > m.startup:
		# sort qui file : la zone de frappe est une bande de 56 px qui avance avec lui
		var front: float = m.travel * vis_scale * clampf(float(mframe - m.startup) / m.active, 0.0, 1.0)
		hb[1] = maxf(hb[0] + 30.0, front + 18.0)
		hb[0] = maxf(hb[0], front - 38.0)
	var l: float
	var r: float
	if m.both_sides:
		l = gx - hb[1]
		r = gx + hb[1]
	else:
		var a: float = gx + facing * hb[0]
		var b: float = gx + facing * hb[1]
		l = min(a, b)
		r = max(a, b)
	return [l, r, gz + hb[2], gz + hb[3]]


func hurtbox() -> Array:
	var h := body_h
	if state == ST.KNOCKDOWN or state == ST.GETUP or state == ST.DEAD:
		h = 14.0
	return [gx - body_w / 2, gx + body_w / 2, gz, gz + h]


func can_hit(t: Fighter, hb: Array, m: Dictionary) -> bool:
	if t.state == ST.DEAD or t.invuln > 0 or hit_list.has(t):
		return false
	var tol: float = G.DEPTH_TOL + m.depth_bonus
	if m.get("name", "") in RELANCES and t._mortal(self):
		if t.hp <= 0:
			return false            # il est mort : on le laisse retomber
		tol += 10.0                 # ↓+J fait glisser d'un cran : les relances pardonnent la profondeur, pas le moment
	if absf(t.gy - gy) > tol:
		return false
	if t.state == ST.GETUP:
		return false
	var fresh: bool = t.state == ST.KNOCKDOWN and t.perfects > 0 and t.timer >= 38 - PERFECT_DOWN and m.get("name", "") in RELANCES and t._mortal(self)
	if t.state == ST.KNOCKDOWN and not fresh and (not m.otg or t.otg_n >= 3):      # ramassé trois fois de travers : il se relève
		return false
	var hu := t.hurtbox()
	if fresh:
		hu[3] += 36.0               # tout juste tombé : le lanceur l'attrape encore en montant
	if m.get("name", "") == "dash_slide" and t.gz > 0.5 and t._mortal(self):
		hu[0] -= 14.0               # la charge passe vite dessous : un peu de largeur pour cueillir un ennemi en l'air
		hu[1] += 14.0
	if hu[1] < hb[0] or hu[0] > hb[1]:
		return false
	if hu[3] < hb[2] or hu[2] > hb[3]:
		return false
	return true


var target_p: Fighter = null
var retarget_t := 0


## Coop : chaque ennemi choisit le joueur debout le plus proche (et garde sa cible un moment)
func pick_player() -> Fighter:
	retarget_t -= 1
	if target_p == null or not is_instance_valid(target_p) or target_p.state == G.ST.DEAD or not target_p.visible or retarget_t <= 0:
		retarget_t = 90
		var best: Fighter = null
		var bd := INF
		for p in get_tree().get_nodes_in_group("players"):
			if p.state == G.ST.DEAD or not p.visible:
				continue
			var d := absf(p.gx - gx) + absf(p.gy - gy) * 2.0
			if target_p == p:
				d -= 60.0      # un peu d'obstination : pas de va-et-vient entre deux joueurs
			if d < bd:
				bd = d
				best = p
		target_p = best
	return target_p


func targets() -> Array:
	if team == 0:
		return get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("props")
	return get_tree().get_nodes_in_group("players")


## Teste le coup en cours contre les adversaires. Renvoie le nombre de touches.
func attack_check(m: Dictionary = move) -> int:
	var hb := move_hitbox(m)
	var hits := 0
	for t in targets():
		if not is_instance_valid(t):
			continue
		if team == 1 and t is Player and t.parry_open(self) and not hit_list.has(t):
			# parade : on regarde si le coup l'aurait touché là d'où il est parti
			var x0: float = t.gx
			var inv: int = t.invuln
			t.gx = t.parry_x
			t.invuln = 0
			var caught := can_hit(t, hb, m)
			t.gx = x0
			t.invuln = inv
			if caught:
				hit_list.append(t)
				t.parry(self)
				return 0
		if not can_hit(t, hb, m):
			continue
		hit_list.append(t)
		t.take_hit(self, m)
		hits += 1
		if team == 0:
			G.add_score(m.dmg * 5 + mini(G.combo, 50) * 2, self)
			if t is Enemy:
				G.game.focus = t
				G.game.focus_t = 0
		# éclat SUR l'ennemi touché : sur la face tournée vers l'attaquant, à la hauteur où le coup arrive (dans son corps)
		var tx: float = t.gx
		var side: float = signf(gx - tx) if absf(gx - tx) > 1.0 else -float(facing)
		var fx_x: float = tx + side * t.body_w * 0.25
		var fx_z: float = clampf((maxf(hb[2], t.gz) + minf(hb[3], t.gz + t.body_h)) * 0.5, t.gz + t.body_h * 0.3, t.gz + t.body_h * 0.85)
		G.game.fx_spark(fx_x, t.gy + 1, fx_z, m.hitstop >= 8 and not m.get("small_spark", false), t)
	if hits > 0:
		hitstop = m.hitstop
		G.shake = max(G.shake, m.shake)
		if team == 0:
			G.combo += hits
			G.combo_timer = G.COMBO_WINDOW
			meter = min(G.METER_MAX, meter + roundi(m.meter * hits * G.METER_GAIN))
			if gz > 0 and m.air and not m.spike:   # (la plongée, elle, continue jusqu'au sol)
				vz = max(vz, float(m.get("air_lift", 2.4)))   # suspension en l'air quand on touche
	return hits


## Appliqué sur la VICTIME
func take_hit(att: Fighter, m: Dictionary) -> void:
	if fall_on:
		return               # déjà dans le vide
	if att != null and att.team == 0 and att != self:
		last_hitter = att       # pour créditer le KO au bon joueur
	var dir := att.facing
	if m.both_sides:
		dir = int(signf(gx - att.gx))
		if dir == 0:
			dir = att.facing
	# dégressivité des dégâts sur les longs combos (les jongles restent possibles, pas les KO express)
	var dmg: int = m.dmg
	if att.team == 0 and team == 1 and not m.get("super_hit", false):
		dmg = maxi(1, roundi(dmg * maxf(0.8 if perfects > 0 and m.get("name", "") in RELANCES else 0.35, 1.0 - G.combo * 0.02)))      # (les relances parfaites gardent leur force)
	elif att.team == 1 and team == 0:
		dmg = roundi(dmg * G.foe_dmg)
	if G.demo_mul > 1.0:                 # banc --costaud=N : le robot va au bout du niveau
		dmg = maxi(1, roundi(dmg / 3.0)) if self is Player else roundi(dmg * (G.demo_mul if not get("is_boss") else maxf(1.0, G.demo_mul * 0.4)))
	hp -= dmg
	if att.team == 0 and team == 1:
		# son : impact selon la force du coup, cri de douleur si c'est un homme (la patineuse ne crie pas en homme)
		var force := 2 if (m.hitstop >= 10 or m.get("super_hit", false)) else (1 if m.hitstop >= 7 else 0)
		var k: String = get("kind") if get("kind") != null else ""
		var impact := ""
		# lame qui touche : un vrai impact (le sifflement de lame est réservé aux coups dans le vide)
		if att.get("hero_id") == "gravel" and m.name == "super_spin":
			impact = "none"
		Audio.hit(force, self, k != "skater", k in ["brute", "boss"], hp <= 0 or m.get("launch_vz", 0.0) > 0.0, impact)
	hitstop = m.hitstop
	hit_flash = 8
	facing = -dir
	move = null
	token_release()
	if team == 0:
		G.combo = 0
		meter = min(G.METER_MAX, meter + 2)

	var in_air := gz > 0.5 or state == ST.AIRBORNE or state == ST.JUMP
	var perfect := _link(att, m, in_air)
	if m.spike and hp > 0:
		# PIQUÉ : écrasé vers le sol, rebondira haut (voir air_physics)
		vz = -9.0
		vx = dir * 0.5
		gz = maxf(gz, 0.5)
		spiked = true
		state = ST.AIRBORNE
	elif in_air:
		# JONGLE : chaque coup en l'air relance, de moins en moins haut
		juggles = maxi(0, juggles - 4) if perfect else juggles + 1
		var pop: float = m.juggle_vz if m.juggle_vz > 0 else max(m.launch_vz, 2.5)
		pop *= max(0.55, 1.0 - juggles * 0.05)
		var held := false            # il reste à portée au lieu d'être repoussé
		if perfect:
			pop = maxf(pop, 6.2)
		elif _mortal(att) and String(m.get("name", "")).begins_with("jab") and juggles <= 8:
			held = true
			pop = maxf(pop, 3.4)      # une série au sol peut le porter jusqu'au coup final
		vz = pop
		held = held or perfect or (_mortal(att) and chain_ok and m.get("name", "") == "super_spin" and relance == "super_spin")
		vx = dir * (0.5 if held else max(m.launch_vx, 0.8))      # parfait : il reste au-dessus du héros
		if perfect and m.name == "dash_slide":
			vz = 7.2 if gz < 32.0 else 5.0            # la charge l'emporte avec elle, assez haut pour qu'elle se relève à temps
			vx = dir * 1.6
		gz = max(gz, 0.5)
		state = ST.AIRBORNE
	elif state == ST.KNOCKDOWN:
		# coup sur un adversaire au sol (OTG) : il est relevé de force et renvoyé en l'air
		vz = m.otg_vz if m.otg_vz > 0 else 3.0
		if perfect:
			vz = maxf(vz, 6.2)
			juggles = maxi(0, juggles - 4)
			otg_n = 0
		elif _mortal(att):
			vz *= maxf(0.45, 1.0 - otg_n * 0.25)      # ramassé trop tard : de moins en moins haut
			otg_n += 1
		vx = dir * (0.4 if m.otg_vz > 0 else 1.0)
		if perfect and m.name == "dash_slide":
			vz = 7.2
			vx = dir * 1.6
		gz = 0.5
		juggles += 1 if m.otg_vz > 0 else 2
		state = ST.AIRBORNE
	elif m.launch_vz > 0 or hp <= 0:
		# PROJECTION
		juggles = 0
		perfects = 0
		otg_n = 0
		bounced = false
		vz = max(m.launch_vz, 4.0)
		vx = dir * max(m.launch_vx, 2.0)
		gz = 0.5
		state = ST.AIRBORNE
	else:
		# SONNÉ DEBOUT
		state = ST.HITSTUN
		stun = m.hitstun
		vx = dir * m.kb
	on_hurt()


## COMBO MORTEL : un ennemi ordinaire peut être tenu en l'air jusqu'à sa mort, à condition de VARIER et de tomber juste.
## Six relances ; une relance ne resert qu'après trois autres. Lanceur, faucheuse et charge doivent le cueillir au ras du sol,
## pendant sa chute ; piqué, coup final et super prolongent une relance bien placée. Entre deux, les coups simples (J au sol
## ou en l'air) sont libres. Une relance parfaite lui rend toute sa hauteur ; répétée ou mal placée, il s'alourdit et tombe.
const RELANCES := {"rising": "LANCEUR", "spike": "PIQUÉ", "scoop": "FAUCHEUSE", "dash_slide": "CHARGE", "finisher": "COUP FINAL", "super_spin": "SUPER"}
const REST := 3                # nombre d'autres relances à placer avant de pouvoir reprendre la même
const PERFECT_Z := 40.0        # hauteur sous laquelle il faut le cueillir
const PERFECT_DOWN := 8        # ou : images après avoir touché le sol

func _mortal(att: Fighter) -> bool:
	return team == 1 and att != null and att.team == 0 and not get("is_boss")


## La relance reçue est-elle parfaite ?
func _link(att: Fighter, m: Dictionary, in_air: bool) -> bool:
	var n: String = m.get("name", "")
	if not n in RELANCES or not _mortal(att):
		return false
	var f: int = G.game.frame
	if n == relance and f - relance_f < 30:
		relance_f = f           # même coup qui touche plusieurs fois : la charge et le coup final gardent leur effet
		return in_air and chain_ok and n in ["dash_slide", "finisher"]
	var same := n in recent
	relance = n
	relance_f = f
	if not in_air and state != ST.KNOCKDOWN:
		chain_ok = true
		recent = [n]
		faults = 0
		streak = 0
		return false            # il quitte le sol : le combo commence
	recent.append(n)
	if recent.size() > REST:
		recent.pop_front()
	var timed: bool = chain_ok if n in ["spike", "finisher", "super_spin"] else (vz < 5.0 and gz <= PERFECT_Z if in_air else timer >= 38 - PERFECT_DOWN)
	var good := timed and not same
	spike_ok = good
	chain_ok = good
	if not good:
		# répétée, trop haut ou trop tard : il s'alourdit, de plus en plus si la série était déjà longue
		if streak >= 3:
			faults += 1
			juggles += 6 * faults
		elif n in ["rising", "scoop", "spike"]:
			juggles += 4
		if perfects > 1:
			G.game.fx_text(gx, gy + 2, maxf(gz, att.gz) + body_h + 24.0, "DÉJÀ VU" if same else ("TROP TÔT" if in_air else "TROP TARD"), Color(1.0, 0.45, 0.35))
		perfects = 0
		return false
	att.quick = true
	perfects += 1
	streak = maxi(streak, perfects)
	if perfects > 1:
		G.game.fx_text(gx, gy + 2, maxf(gz, att.gz) + body_h + 24.0, "%s ×%d" % [Txt.t(RELANCES[n]), perfects], Color(1.0, 0.85, 0.35))
	if hp <= 0 and perfects >= 4 and not has_meta("mortel"):
		set_meta("mortel", true)
		G.game.fx_text(gx, gy + 2, maxf(gz, att.gz) + body_h + 42.0, "COMBO MORTEL !", Color(1.0, 0.35, 0.3))
	return true


func on_hurt() -> void:
	pass


# ------------------------------------------------------------------ jetons d'attaque
func token_take() -> bool:
	if G.tokens > 0:
		G.tokens -= 1
		has_token = true
		return true
	return false


func token_release() -> void:
	if has_token:
		has_token = false
		G.tokens = mini(G.max_tokens, G.tokens + 1)


# ------------------------------------------------------------------ physique
## Physique d'un personnage projeté / jonglé. Renvoie true à l'atterrissage.
func air_physics() -> bool:
	gx += vx
	gz += vz
	# un super bien placé dans un combo le laisse flotter, le temps que le héros se relève
	var hang: bool = team == 1 and relance == "super_spin" and chain_ok and perfects > 0 and G.game.frame - relance_f < 100
	vz -= G.grav * minf(1.6, 1.0 + juggles * 0.03) * (0.36 if hang else 1.0)   # la gravité augmente doucement avec les jongles
	if team == 1 and G.game != null and G.game.training:
		# dojo : un anneau doré au sol dit quand relancer (lanceur ou faucheuse)
		var z7 := gz + vz * 7.0 - G.grav * 24.5
		if vz < 0.0 and z7 <= PERFECT_Z - 8.0 and z7 - vz > PERFECT_Z - 8.0:
			var cue: Fx = G.game._fx("ring", gx, gy, 0, 12)
			cue.size = 34
			cue.col = Color(1.0, 0.85, 0.35, 0.95)

	# rebond sur les bords de l'arène (à la Streets of Rage 4)
	if (gx < G.arena_l + 10 and vx < -2.5) or (gx > G.arena_r - 10 and vx > 2.5):
		vx = -vx * 0.5
		G.shake = max(G.shake, 3.0)
		G.game.fx_spark(gx, gy, gz + 20, false)

	if gz <= 0:
		gz = 0.0
		if spiked:
			# REBOND DE PIQUÉ : l'ennemi repart en l'air, prêt à être rattrapé
			spiked = false
			vz = 6.4 if spike_ok else 3.6      # deux piqués de suite : il ne rebondit presque plus
			vx *= 0.3
			gz = 0.5
			bounced = true
			if spike_ok:
				juggles = maxi(0, juggles - 3)
			G.shake = max(G.shake, 4.0)
			G.game.fx_dust(gx - 10, gy)
			G.game.fx_dust(gx + 10, gy)
			G.game.fx_spark(gx, gy + 1, 10, false, self)
			return false
		if vz < -5.5 and not bounced:
			# rebond au sol
			vz = -vz * 0.42
			vx *= 0.6
			bounced = true
			gz = 0.5
			G.shake = max(G.shake, 2.0)
			G.game.fx_dust(gx, gy)
			return false
		vz = 0.0
		vx = 0.0
		bounced = false
		if team == 0:
			juggles = 0
		G.game.fx_dust(gx, gy)
		if hp <= 0:
			state = ST.DEAD
			timer = 70
		else:
			state = ST.KNOCKDOWN
			timer = 38
		return true
	return false


func common_tick() -> void:
	hit_flash = maxi(0, hit_flash - 1)
	invuln = maxi(0, invuln - 1)
	anim += 1
	if G.floors.is_empty():
		gy = clampf(gy, G.FLOOR_TOP, G.FLOOR_BOTTOM)
	else:
		var fp := G.floor_fix(gx, gy, gx if is_nan(_fpx) else _fpx, gy if is_nan(_fpy) else _fpy)
		gx = fp.x
		gy = fp.y
		if team == 0:
			gy = clampf(gy, G.arena_t, G.arena_b)
		_fpx = gx
		_fpy = gy


## Zone d'une image dans sa planche. "res" = finesse de la planche : les planches HD sont 3× plus détaillées
## que la taille logique (w, h, origin restent en pixels de jeu, donc coups et déplacements ne changent pas).
func src_rect(a: Dictionary, i: int) -> Rect2:
	var r := float(a.get("res", 1))
	var cols := int(a.get("cols", 100000))     # planches très longues rangées sur plusieurs lignes
	return Rect2((i % cols) * float(a.w) * r, (i / cols) * float(a.h) * r, float(a.w) * r, float(a.h) * r)


## Dessine l'image i de l'animation a dans la case logique (-origin, dw × dh).
## Planche repackée ("t", voir tools/trim_sheets.py) : seule la zone visible de l'image est dessinée, à sa place.
func draw_frame(a: Dictionary, i: int, dw: float, dh: float, tint := Color.WHITE) -> void:
	if not a.has("t"):
		draw_texture_rect_region(a.tex, Rect2(-a.origin[0], -a.origin[1], dw, dh), src_rect(a, i), tint)
		return
	var t: Array = a.t
	var j := i * 6
	var r := float(a.get("res", 1))
	var kx := dw / (float(a.w) * r)
	var ky := dh / (float(a.h) * r)
	draw_texture_rect_region(a.tex, Rect2(-float(a.origin[0]) + t[j + 4] * kx, -float(a.origin[1]) + t[j + 5] * ky, t[j + 2] * kx, t[j + 3] * ky),
		Rect2(t[j], t[j + 1], t[j + 2], t[j + 3]), tint)


## Image i de l'animation a, recomposée à la taille de sa case (planches repackées comprises)
static func frame_image(a: Dictionary, i: int) -> Image:
	var img: Image = a.tex.get_image()
	if not a.has("t"):
		var r := float(a.get("res", 1))
		var cols := int(a.get("cols", 100000))
		return img.get_region(Rect2i(int((i % cols) * a.w * r), int((i / cols) * a.h * r), int(a.w * r), int(a.h * r)))
	var t: Array = a.t
	var j := i * 6
	var rr := float(a.get("res", 1))
	var out := Image.create(int(a.w * rr), int(a.h * rr), false, img.get_format())
	out.blit_rect(img, Rect2i(t[j], t[j + 1], t[j + 2], t[j + 3]), Vector2i(t[j + 4], t[j + 5]))
	return out


## invulnérable sans clignoter (ex. transformation de Varron)
func steady() -> bool:
	return false


func sync_node() -> void:
	if fall_on:
		queue_redraw()
		return
	if G.game != null and not is_in_group("props"):
		G.game.block(self)
	position = Vector2(roundf(gx), roundf(gy))
	# plus de flash blanc à l'impact (ni joueuse ni ennemis) : on tremble à la place, voir hit_shake_x()
	var a := alpha
	var blink := 0.0
	if invuln > 0 and state != ST.GRABBED and state != ST.ATTACK and state != ST.DODGE and state != ST.LAND and not steady() and anim % 6 < 3:   # pas de clignotement à la réception d'un super
		if solid():
			blink = 0.38        # il reste opaque : c'est la lumière qui clignote
		else:
			a *= 0.5
	(material as ShaderMaterial).set_shader_parameter("flash", blink)
	modulate.a = a
	queue_redraw()


## Kade-Cop ne devient jamais translucide
func solid() -> bool:
	return false


# ------------------------------------------------------------------ dessin commun
func draw_shadow(scale_w: float = 1.0) -> void:
	if rotation != 0.0:              # collé à la boule de Mary : plus d'ombre au sol
		return
	if fall_on:
		return
	# l'ombre reste au sol (y) : c'est ce qui donne la lecture de la hauteur
	var w := (13.0 + maxf(0.0, 9.0 - gz * 0.08)) * scale_w
	var pts := PackedVector2Array()
	for i in 16:
		var t := TAU * i / 16.0
		pts.append(Vector2(cos(t) * w, sin(t) * 3.5))
	draw_colored_polygon(pts, Color(0.04, 0.02, 0.08, 0.45))


func draw_debug_boxes() -> void:
	if not G.debug:
		return
	var hu := hurtbox()
	draw_rect(Rect2(hu[0] - gx, -hu[3], hu[1] - hu[0], hu[3] - hu[2]), Color(0.3, 1, 0.3), false)
	draw_line(Vector2(-20, -G.DEPTH_TOL), Vector2(20, -G.DEPTH_TOL), Color(1, 1, 1, 0.3))
	draw_line(Vector2(-20, G.DEPTH_TOL), Vector2(20, G.DEPTH_TOL), Color(1, 1, 1, 0.3))
	if state == ST.ATTACK and move != null and move_is_active():
		var hb := move_hitbox()
		draw_rect(Rect2(hb[0] - gx, -hb[3], hb[1] - hb[0], hb[3] - hb[2]), Color(1, 0.2, 0.2), false)
	var names := ["idle", "walk", "jump", "attack", "hitstun", "air", "down", "getup", "taunt", "dodge", "land", "dead", "pickup"]
	var s: String = names[state]
	if state == ST.ATTACK and move != null:
		s = "%s %d" % [move.name, mframe]
	Txt.draw(self, Txt.body(), Vector2(-30, -gz - body_h - 26), s, HORIZONTAL_ALIGNMENT_CENTER, 60, 8)


## Héros dont on lit la table de coups (vide : pas un joueur)
func move_hero() -> String:
	return ""
