extends Node
## Son du jeu (autoload « Audio ») : une piste de musique avec fondus, et une petite réserve de voies pour les bruitages.
##   Audio.music("theme")            accueil
##   Audio.music("map1")             Strate 1 : ouverture puis boucle, dans le même fichier (point de boucle à la fin de l'ouverture)
##   Audio.music("boss01", 1.5)      fondu de sortie de la piste en cours, puis le boss (qui repart en fondu à sa fin)
##   Audio.music("game_over", 0.4)   écran de fin de partie
##   Audio.hit(force, ennemi)        coup qui touche : impact selon la force, et cri de douleur si l'ennemi est un homme

const MUSIC := {
	"theme": {"path": "res://assets/audio/music/theme.ogg", "loop": true, "db": -4.0},
	"map1": {"path": "res://assets/audio/music/map1.wav", "loop": true, "db": -5.0},
	"boss01": {"path": "res://assets/audio/music/boss01.ogg", "loop": false, "refade": true, "db": -4.0},
	"game_over": {"path": "res://assets/audio/music/game_over.wav", "loop": false, "db": -4.0},
}
const REFADE := 2.5          # boss : secondes de fondu avant la fin, puis il repart du début
const VOICES := 10

var _player: AudioStreamPlayer
var _cur := ""
var _next := ""
var _fade_out := 0.0         # durée du fondu de sortie en cours (0 : aucun)
var _fade_t := 0.0
var _vol := 1.0              # volume relatif de la piste (fondus)
var _fade_in := 0.0
var _voices: Array[AudioStreamPlayer] = []
var _vi := 0
var _hits := {"leger": [], "moyen": [], "lourd": []}
var _grunts := {"court": [], "long": []}
var _cues := {}              # bruitages nommés (métal, nourriture, éclat, pas...) : clé -> [AudioStream]
var _step_i := 0             # alternance des deux bruits de pas sur terre
var _grunt_cd := {}          # ennemi -> image du dernier cri (pas un cri à chaque coup d'un jongle)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.bus = "Musique"
	add_child(_player)
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		v.volume_db = -3.0
		v.bus = "Effets"
		add_child(v)
		_voices.append(v)
	for k in _hits:
		_hits[k] = _load_dir("res://assets/audio/sfx/coups", k + "_")
	for k in _grunts:
		_grunts[k] = _load_dir("res://assets/audio/sfx/degats", "homme_" + k + "_")
	_scan_cues("res://assets/audio/sfx")


## Bruitages déposés dans assets/audio/sfx (sous-dossiers compris), reconnus à leur nom, quelle que soit
## l'orthographe exacte : « bruit metal », « bruit metal cassé », « food », « pickup_eclat »,
## « footstep dirt standart » (+ « 02 »), « footstep water ».
func _scan_cues(dir: String) -> void:
	var da := DirAccess.open(dir)
	if da == null:
		return
	for sub in da.get_directories():
		_scan_cues(dir + "/" + sub)
	var seen := {}
	for f in da.get_files():
		var fn: String = f.trim_suffix(".import").trim_suffix(".remap")
		if not fn.get_extension().to_lower() in ["wav", "ogg", "mp3"] or seen.has(fn):
			continue
		seen[fn] = true
		var n := fn.get_basename().to_lower().replace(" ", "_").replace("-", "_").replace("é", "e").replace("è", "e")
		var key := ""
		if "selection" in n:
			key = "select"             # choix du perso : passer d'un Égaré à l'autre
		elif "menu2a" in n:
			key = "hero_ok"            # perso choisi
		elif "item2a" in n:
			key = "item_ok"            # compétence achetée chez le projectionniste
		elif "jingle" in n or "achiev" in n:
			key = "jingle"             # écran de victoire
		elif "caisse" in n or "bois" in n or "wood" in n:
			key = "wood_break" if ("cass" in n or "break" in n) else "wood_hit"
		elif "chute" in n:
			key = "fall"               # on tombe dans un trou
		elif "glissade" in n or "slide" in n:
			key = "slide"
		elif "check_yeah" in n:
			key = "check_f"            # check entre héros avec une héroïne : « Yeah ! »
		elif "check_buddy" in n:
			key = "check_m"            # check entre deux héros : « Ok buddy ! »
		elif "reload" in n or "recharg" in n:
			key = "reload"             # fusil à pompe qu'on réarme (intimidation de Walker)
		elif "shotgun" in n or "fusil" in n:
			key = "shotgun"            # coup de fusil à pompe de Walker
		elif "sword" in n:
			key = "sword"              # lame qui fend l'air (chaque coup de sabre)
		elif "melee" in n:
			key = "melee"              # lame qui touche (à la place de l'impact de poing)
		elif "metal" in n:
			key = "metal_break" if ("cass" in n or "break" in n or "broke" in n) else "metal"
		elif "food" in n or "manger" in n or "nourrit" in n:
			key = "food"
		elif "eclat" in n:
			key = "eclat"
		elif "verre" in n or "glass" in n:
			key = "glass"              # vitre brisée
		elif "cor_de_brume" in n:
			key = "horn"
		elif "grande_vague" in n:
			key = "wave"
		elif "dragon" in n:
			key = "roar"
		elif "tictac" in n:
			key = "tick"
		elif "gong" in n:
			key = "gong"
		elif "tornade" in n:
			key = "wind"
		elif "footstep" in n or "pas_" in n or "step" in n:
			key = "step_water" if ("water" in n or "eau" in n) else "step_dirt"
		if key == "":
			continue
		var p := dir + "/" + fn
		if not ResourceLoader.exists(p):
			continue
		if not _cues.has(key):
			_cues[key] = []
		_cues[key].append(load(p))
	for k in _cues:
		_cues[k].sort_custom(func(a, b): return a.resource_path < b.resource_path)


const CUE_ALIAS := {"metal_hit": "metal", "clash": "metal", "whoosh": "slide"}      # noms employés dans le code sans fichier à eux


## Joue un bruitage nommé (rien si le son n'est pas encore dans le projet). var : variation de hauteur.
func cue(key: String, db := 0.0, var_pitch := 0.06) -> void:
	var lst: Array = _cues.get(CUE_ALIAS.get(key, key), [])
	if lst.is_empty():
		return
	sfx(lst.pick_random(), randf_range(1.0 - var_pitch, 1.0 + var_pitch), db)


## Plongeon : le pas dans l'eau, très grave (gros plouf) puis un peu moins grave (retombée des gouttes)
func splash() -> void:
	var lst: Array = _cues.get("step_water", [])
	if lst.is_empty():
		return
	sfx(lst.pick_random(), 0.45, 6.0)
	sfx(lst.pick_random(), 0.7, 0.0)


## Bruit de pas : les deux pas sur terre en alternance, ou le pas dans l'eau dans une flaque
func step(water: bool) -> void:
	var lst: Array = _cues.get("step_water" if water else "step_dirt", [])
	if lst.is_empty() and water:
		lst = _cues.get("step_dirt", [])
	if lst.is_empty():
		return
	_step_i += 1
	sfx(lst[_step_i % lst.size()], randf_range(0.95, 1.05), -8.0)


func _load_dir(dir: String, prefix: String) -> Array:
	var out := []
	for i in range(1, 40):
		var p := "%s/%s%02d.wav" % [dir, prefix, i]
		if ResourceLoader.exists(p):
			out.append(load(p))
	return out


## Change de musique. fade : secondes de fondu de sortie de la piste en cours (0 = coupe net).
func music(id: String, fade := 0.0) -> void:
	if id == _cur and _next == "" and _player.playing:
		return
	if fade > 0.0 and _player.playing:
		_next = id
		_fade_out = fade
		_fade_t = 0.0
		return
	_start(id)


func stop_music(fade := 0.0) -> void:
	music("", fade)


func _start(id: String) -> void:
	_cur = id
	_next = ""
	_fade_out = 0.0
	_vol = 1.0
	_player.stop()
	if id == "" or not MUSIC.has(id):
		return
	var m: Dictionary = MUSIC[id]
	if not ResourceLoader.exists(m.path):
		return
	var st: AudioStream = load(m.path)
	if st is AudioStreamOggVorbis:
		st.loop = m.loop
	_player.stream = st
	_player.volume_db = m.db
	_player.play()


func _process(d: float) -> void:
	if _cur == "" and _next == "":
		return
	var m: Dictionary = MUSIC.get(_cur, {})
	if _fade_out > 0.0:
		_fade_t += d
		_vol = clampf(1.0 - _fade_t / _fade_out, 0, 1)
		if _fade_t >= _fade_out:
			var nx := _next
			_fade_out = 0.0
			_start(nx)
			return
	elif m.get("refade", false) and _player.playing and _player.stream != null:
		# boss : fondu avant la fin du morceau, puis il repart du début
		var left := _player.stream.get_length() - _player.get_playback_position()
		_vol = clampf(left / REFADE, 0, 1)
		if left <= 0.05:
			_player.play(0.0)
			_fade_in = 0.0
	elif m.get("refade", false) and not _player.playing:
		_player.play(0.0)
		_fade_in = 0.0
	if m.get("refade", false) and _player.get_playback_position() < 1.0:
		_fade_in += d
		_vol = minf(_vol, clampf(_fade_in / 0.8, 0, 1))
	elif m.get("loop", false) and not _player.playing and _player.stream != null:
		# filet de sécurité (le web ignore parfois la boucle du WAV) : la piste repart à son point de boucle
		var from := 0.0
		var w := _player.stream as AudioStreamWAV
		if w != null and w.loop_mode != AudioStreamWAV.LOOP_DISABLED and w.mix_rate > 0:
			from = float(w.loop_begin) / w.mix_rate
		_player.play(from)
	if not m.is_empty():
		_player.volume_db = m.db + linear_to_db(maxf(_vol, 0.0001))


func _voice() -> AudioStreamPlayer:
	for i in VOICES:
		var v := _voices[(_vi + i) % VOICES]
		if not v.playing:
			_vi = (_vi + i + 1) % VOICES
			return v
	_vi = (_vi + 1) % VOICES
	return _voices[_vi]


func sfx(st: AudioStream, pitch := 1.0, db := 0.0) -> void:
	if st == null:
		return
	var v := _voice()
	v.stream = st
	v.pitch_scale = pitch
	# navigateur : le plafond du bus « Effets » n'y agit pas toujours, on baisse donc les bruitages d'un ULTRA
	if OS.has_feature("web") and G.game != null and is_instance_valid(G.game) and G.game.ultra_t > 0:
		db -= 7.0
	v.volume_db = db
	v.play()


## Coup donné dans le vide : le même son de coup, plus grave et plus discret
func whiff(force: int) -> void:
	var lst: Array = _hits[["leger", "moyen", "lourd"][clampi(force, 0, 2)]]
	if not lst.is_empty():
		sfx(lst.pick_random(), randf_range(0.8, 0.9), -9.0 if force == 0 else -7.0)


## Coup qui touche un ennemi. force : 0 léger, 1 moyen, 2 lourd. male : cri de douleur d'homme.
## impact : "" coup normal, "blade" son de lame, "none" pas d'impact (la Salve de Walker n'a que ses coups de fusil)
func hit(force: int, target: Node, male: bool, deep := false, ko := false, impact := "") -> void:
	var k: String = ["leger", "moyen", "lourd"][clampi(force, 0, 2)]
	var lst: Array = _hits[k]
	if impact == "none":
		pass
	elif impact == "blade" and _cues.has("melee"):
		cue("melee", -1.0 if force == 2 else -3.0)      # coup de lame : le son de lame remplace l'impact de poing
	elif not lst.is_empty():
		sfx(lst.pick_random(), randf_range(0.94, 1.06), -1.0 if force == 2 else -3.0)
	if not male:
		return
	var f := Engine.get_physics_frames()
	var last: int = _grunt_cd.get(target, -999)
	# un cri par ennemi toutes les ~0,4 s, toujours quand il tombe ou encaisse un gros coup
	if not ko and force < 2 and f - last < 24:
		return
	if not ko and force == 0 and randf() < 0.45:
		return
	_grunt_cd[target] = f
	var g: Array = _grunts["long" if ko or force == 2 else "court"]
	if not g.is_empty():
		sfx(g.pick_random(), randf_range(0.8, 0.88) if deep else randf_range(0.96, 1.06), -4.0)
	if _grunt_cd.size() > 64:
		_grunt_cd.clear()
