extends Node
## Sonoplastia (autoload "Sfx"): efeitos e trilhas sintetizados por tools/gen_audio.py.
##
## - Interface: todo botão toca um clique ao ser acionado (meta "sfx" troca o som; "" silencia).
## - Partida: disparo por classe de arma, explosão pelo tipo de impacto, eventos e alertas.
## - Trilha: ambiente nos menus e na partida; tensão na fúria solar. Troca com transição suave.
## A preferência (tudo / só efeitos / mudo) fica em user://settings.cfg.

const DIR := "res://assets/audio/"
const SETTINGS := "user://settings.cfg"
const POOL := 14
## Intervalo mínimo entre duas execuções do mesmo som (evita metralhar em salvas e cachos).
const MIN_GAP_MS := 45
const MUSIC_DB := -15.0
const FADE_S := 1.6

enum Mode { ALL, SFX_ONLY, MUTE }
const MODE_NAMES: PackedStringArray = ["Som: tudo", "Som: só efeitos", "Som: mudo"]

var mode: int = Mode.ALL
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_ms: Dictionary = {}
var _music: Array[AudioStreamPlayer] = []
var _music_track: String = ""
var _music_active: int = 0
var _fade: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.volume_db = -80.0
		add_child(m)
		_music.append(m)
	_load_settings()
	get_tree().node_added.connect(_on_node_added)


# ---------------------------------------------------------------- Efeitos

func _stream(sound: String) -> AudioStream:
	if _streams.has(sound):
		return _streams[sound]
	var path := DIR + sound + ".wav"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	_streams[sound] = s
	return s


## Toca um efeito. `pitch_jitter` varia a altura um pouco para repetições não soarem iguais.
func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0, pitch_jitter: float = 0.04) -> void:
	if sound.is_empty() or mode == Mode.MUTE:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_ms.get(sound, -100000)) < MIN_GAP_MS:
		return
	_last_ms[sound] = now
	var s := _stream(sound)
	if s == null:
		return
	var p: AudioStreamPlayer = null
	for i in POOL:
		var cand := _players[(_next + i) % POOL]
		if not cand.playing:
			p = cand
			_next = (_next + i + 1) % POOL
			break
	if p == null:
		p = _players[_next]
		_next = (_next + 1) % POOL
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.25, pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter)))
	p.play()


## Toca depois de `delay` segundos (salvas e sequências).
func play_later(sound: String, delay: float, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if delay <= 0.0:
		play(sound, volume_db, pitch)
		return
	get_tree().create_timer(delay).timeout.connect(func(): play(sound, volume_db, pitch))


## Som do disparo pela arma (id da definição).
static func fire_sound(weapon_id: String) -> String:
	var w := weapon_id
	if w.contains("laser") or w.contains("lance") or w.contains("railgun"):
		return "fire_laser"
	if w.contains("plasma") or w.contains("antimatter"):
		return "fire_plasma"
	if w.contains("emp"):
		return "fire_emp"
	if w.contains("repulsor") or w.contains("singularity") or w.contains("tug_anchor") or w.contains("torpedo") or w.contains("gravit"):
		return "fire_gravitic"
	if w.contains("guided") or w.contains("cruise") or w.contains("standoff") or w.contains("piercing"):
		return "fire_missile"
	if w.contains("rocket") or w.contains("missile") or w.contains("swarm") or w.contains("thermobaric"):
		return "fire_rocket"
	if w.contains("mortar") or w.contains("seismic"):
		return "fire_mortar"
	if w.contains("heavy") or w.contains("kinetic_ram") or w.contains("core_piercer"):
		return "fire_heavy"
	return "fire_kinetic"


func play_fire(weapon_id: String, shots: int = 1) -> void:
	var s := fire_sound(weapon_id)
	play(s, -2.0)
	# Salva: mais alguns disparos defasados e mais baixos.
	for i in range(1, mini(shots, 4)):
		play_later(s, 0.07 * float(i), -6.0, 1.0 + 0.05 * float(i))


## Explosão de um impacto da reprodução (tipo do impacto, arma e dano).
func play_impact(kind: String, weapon_id: String, damage: int) -> void:
	match kind:
		"intercept":
			play("intercept", -3.0)
			return
		"collision":
			play("collision", 0.0, 1.0, 0.0)
			return
		"capture":
			play("capture", -2.0, 1.0, 0.0)
			return
		"collapse":
			play("star_collapse", 0.0, 1.0, 0.0)
			return
		"consumed":
			play("implode", -2.0, 0.8)
			return
	var w := weapon_id
	if w.contains("emp"):
		play("emp_burst", -2.0)
		return
	if w.contains("seismic") or w.contains("kinetic_ram"):
		play("quake", -1.0)
	if w.contains("torpedo") or w.contains("tug_anchor") or w.contains("singularity"):
		play("implode", -2.0)
	if w.contains("laser") or w.contains("lance") or w.contains("plasma") or w.contains("antimatter"):
		play("hit_energy", -3.0)
	if damage <= 0:
		play("hit_shield", -4.0)
		return
	if damage >= 45 or w.contains("heavy") or w.contains("cruise") or w.contains("antimatter") or w.contains("mortar"):
		play("hit_big", -1.0)
	elif damage >= 18:
		play("hit_medium", -2.0)
	else:
		play("hit_small", -3.0)


# ---------------------------------------------------------------- Interface

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("_sfx_bound"):
		n.set_meta("_sfx_bound", true)
		var b := n as BaseButton
		b.pressed.connect(func(): play(String(b.get_meta("sfx", "ui_tap")), -6.0, 1.0, 0.02))


# ---------------------------------------------------------------- Trilha

## Troca a trilha ("ambient", "fury" ou "" para silêncio) com transição.
func music(track: String) -> void:
	if track == _music_track:
		return
	_music_track = track
	_apply_music()


func _apply_music() -> void:
	var track := _music_track if mode == Mode.ALL else ""
	var cur := _music[_music_active]
	if track.is_empty():
		_fade = FADE_S
		return
	var s := _stream("music_" + track) as AudioStreamWAV
	if s == null:
		return
	if cur.playing and cur.stream == s:
		return
	if s.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * float(s.mix_rate))
	_music_active = 1 - _music_active
	var nxt := _music[_music_active]
	nxt.stream = s
	nxt.volume_db = -60.0
	nxt.play()
	_fade = FADE_S


func _process(delta: float) -> void:
	if _fade <= 0.0:
		return
	_fade = maxf(0.0, _fade - delta)
	var k := 1.0 - _fade / FADE_S
	var on := _music_track if mode == Mode.ALL else ""
	for i in 2:
		var m := _music[i]
		if not m.playing:
			continue
		var target := MUSIC_DB if (i == _music_active and not on.is_empty()) else -60.0
		m.volume_db = lerpf(m.volume_db, target, clampf(k, 0.0, 1.0))
		if _fade == 0.0 and target <= -60.0:
			m.stop()


# ---------------------------------------------------------------- Preferência

func cycle_mode() -> int:
	set_mode((mode + 1) % 3)
	return mode


func set_mode(m: int) -> void:
	mode = clampi(m, 0, 2)
	_apply_music()
	_save_settings()


func mode_name() -> String:
	return MODE_NAMES[mode]


func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		mode = clampi(int(cf.get_value("audio", "mode", Mode.ALL)), 0, 2)


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("audio", "mode", mode)
	cf.save(SETTINGS)
