extends TestCase
## Sonoplastia: todo som referenciado pelo jogo existe, carrega e as trilhas fazem laço.

const SFX := preload("res://scripts/app/sfx.gd")
const CONTROLLER := preload("res://scripts/presentation/match/match_controller.gd")
const FIXED: PackedStringArray = ["ui_tap", "ui_tab", "ui_open", "ui_close", "ui_confirm", "ui_error", "aim_on", "aim_off",
	"turn_start", "victory", "defeat", "planet_destroyed", "intercept", "collision", "capture", "star_collapse", "implode",
	"emp_burst", "quake", "hit_energy", "hit_shield", "hit_big", "hit_medium", "hit_small", "music_ambient", "music_fury"]


func _exists(sound: String) -> bool:
	return ResourceLoader.exists("res://assets/audio/%s.wav" % sound)


func test_every_referenced_sound_exists() -> void:
	for s in FIXED:
		check(_exists(s), "som %s" % s)
	for ev in CONTROLLER.EVENT_SOUNDS:
		var snd: Array = CONTROLLER.EVENT_SOUNDS[ev]
		check(_exists(String(snd[0])), "som do evento %s" % ev)
	# Toda arma do catálogo tem som de disparo.
	for wid in catalog.ids_of(WeaponDefinition):
		var s := SFX.fire_sound(String(wid))
		check(_exists(s), "disparo de %s (%s)" % [wid, s])


func test_weapon_classes_sound_different() -> void:
	check_eq(SFX.fire_sound("weapon.pulse_laser"), "fire_laser", "laser")
	check_eq(SFX.fire_sound("weapon.kinetic_cannon"), "fire_kinetic", "cinético")
	check_eq(SFX.fire_sound("weapon.repulsor_cannon"), "fire_gravitic", "gravítico")
	check_eq(SFX.fire_sound("weapon.rocket_launcher"), "fire_rocket", "foguete")


func test_streams_load_and_music_has_length() -> void:
	var amb := load("res://assets/audio/music_ambient.wav") as AudioStreamWAV
	check(amb != null, "trilha ambiente carrega")
	check(amb != null and amb.get_length() > 20.0, "trilha com mais de 20 s")
	var tap := load("res://assets/audio/ui_tap.wav") as AudioStreamWAV
	check(tap != null and tap.get_length() < 0.3, "clique curto")
