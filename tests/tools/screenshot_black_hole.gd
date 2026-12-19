extends SceneTree
## Capturas da estrela destrutível: estrela ferida, colapso (encolhe, detona, onda de choque),
## buraco negro com disco e redemoinho, e o sistema depois de algumas rodadas de espiral.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_black_hole.gd -- <dir>

var _out := "user://shots"
var _frames := 0
var _stage := 0
var _t0 := 0
var _view: Node = null
var _shots := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura: " + name)


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				var app := root.get_node("AppState")
				var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 921,
					{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic"}, {"participants": 4, "neutral_planets": 2, "arena_seed": 921})
				s.state.star.integrity = 90
				app.session = s
				app.campaign_session = false
				change_scene_to_file("res://scenes/match/match.tscn")
				_stage = 1
		1:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				_view = current_scene.get("view")
				_view.set("aim_enabled", false)
				_t0 = _frames
				_stage = 2
		2:
			if _frames - _t0 == 15:
				_view.set("_dist", float(_view.get("_home_dist")) * 0.55)
				_view.call("_update_camera")
			if _frames - _t0 == 25:
				_shot("bh_00_estrela_ferida")
				var session: MatchSession = current_scene.get("session")
				session._collapse_star(&"", session.state.simulation_tick)
				_view.call("add_flash", session.state.star.position_uw, 0, "collapse", session.state.star.entity_id, &"")
				_t0 = _frames
				_stage = 3
		3:
			var k := _frames - _t0
			if k % 3 == 0 and _shots < 10:
				_shot("bh_%02d_colapso" % (1 + _shots))
				_shots += 1
			if k == 40:
				_shot("bh_11_buraco_negro")
				_view.set("_dist", float(_view.get("_home_dist")) * 0.8)
				_view.call("_update_camera")
				# Avança a simulação (sem turnos) para ver a espiral dos planetas.
				var session: MatchSession = current_scene.get("session")
				session.state.simulation_tick += 1800
				_view.call("sync_from_state")
			if k == 48:
				_shot("bh_12_redemoinho")
				var session: MatchSession = current_scene.get("session")
				session.state.simulation_tick += 2400
				_view.call("sync_from_state")
			if k == 56:
				_shot("bh_13_espiral_avancada")
				_view.set("_dist", float(_view.get("_home_dist")) * 0.18)
				_view.call("_update_camera")
			if k == 62:
				_shot("bh_14_close")
				return true
	return false
