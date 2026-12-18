extends SceneTree
## Capturas do modo Incursão: fenda abrindo com o planeta errante saindo, rota prevista no meio da
## partida e o choque planetário.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_incursion.gd -- <dir>

var _out := "user://shots"
var _frames := 0
var _stage := 0
var _t0 := 0
var _shots_c := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _start(rounds_ahead: int) -> void:
	var app := root.get_node("AppState")
	var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 31,
		{0: &"faction.archetype.belligerent", 1: &"faction.archetype.belligerent"}, {"mode_id": "mode.incursion", "arena_seed": 7})
	var n := 0
	while s.state.round_number <= rounds_ahead and not s.state.is_finished():
		s.submit(GameCommand.create(s.state, s.state.active_participant().entity_id, GameCommand.PASS, {}, StringName("pre%d" % n)))
		n += 1
	app.session = s
	app.campaign_session = false
	change_scene_to_file("res://scenes/match/match.tscn")


func _ready_match() -> bool:
	return current_scene != null and current_scene.name == "Match" and current_scene.get("session") != null


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				_start(0)
				_stage = 1
		1:
			if _ready_match():
				_t0 = _frames
				_stage = 2
		2:
			if _frames - _t0 == 40:
				_shot("inc_01_fenda_abrindo")
			if _frames - _t0 == 220:
				_shot("inc_02_saiu_da_fenda")
				_start(6)
				_stage = 3
		3:
			if _ready_match():
				_t0 = _frames
				_stage = 4
		4:
			if _frames - _t0 == 60:
				_shot("inc_03_rota_de_colisao")
				_start(11)
				_stage = 5
		5:
			if _ready_match():
				_t0 = _frames
				_stage = 6
		6:
			if _frames - _t0 == 40:
				_shot("inc_04_antes_do_choque")
				current_scene.call("_submit", GameCommand.PASS, {})
				_t0 = _frames
				_stage = 7
		7:
			var k := _frames - _t0
			if k % 15 == 0 and _shots_c < 30:
				_shot("inc_05_choque_%02d" % _shots_c)
				_shots_c += 1
			if _shots_c >= 30:
				return true
	return false
