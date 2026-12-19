extends SceneTree
## Capturas dos corpos errantes: Incursão tripla, fenda cósmica aleatória numa partida comum e
## estilhaços do intruso destruído.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_rogues.gd -- <dir>

var _out := "user://shots"
var _frames := 0
var _stage := 0
var _t0 := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _start(mode: String, rounds_ahead: int) -> void:
	var app := root.get_node("AppState")
	var opts := {"arena_seed": 7}
	if not mode.is_empty():
		opts["mode_id"] = mode
	var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 31,
		{0: &"faction.archetype.belligerent", 1: &"faction.archetype.belligerent"}, opts)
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
				_start("mode.incursion_triple", 2)
				_stage = 1
		1:
			if _ready_match():
				_t0 = _frames
				_stage = 2
		2:
			if _frames - _t0 == 90:
				_shot("rog_01_tripla")
				_start("", 1)
				_stage = 3
		3:
			if _ready_match():
				_t0 = _frames
				_stage = 4
		4:
			if _frames - _t0 == 30:
				# Fenda aleatória no meio da partida: corpo novo aparece na vista.
				var session: MatchSession = current_scene.get("session")
				var s := session.state
				var ev := DynamicEventState.new()
				ev.entity_id = s.allocate_entity_id()
				ev.definition_id = &"event.orbital.cosmic_rift"
				ev.target_id = s.home_planet(s.participants[0].entity_id).entity_id
				session._start_event_effect(ev, session.catalog.dynamic_event(ev.definition_id), s.owned_planets())
				current_scene.get("view").call("sync_from_state")
				current_scene.call("_refresh_hud")
			if _frames - _t0 == 200:
				_shot("rog_02_fenda_evento")
				_start("mode.incursion", 5)
				_stage = 5
		5:
			if _ready_match():
				_t0 = _frames
				_stage = 6
		6:
			if _frames - _t0 == 30:
				var session: MatchSession = current_scene.get("session")
				var s := session.state
				s.get_planet(IncursionRules.invader_planet_id(s)).combat.core = 0
				session._playback = TurnPlayback.new()
				session._check_core_termination()
				current_scene.get("view").call("sync_from_state")
				current_scene.call("_refresh_hud")
			if _frames - _t0 == 220:
				_shot("rog_03_estilhacos")
				return true
	return false
