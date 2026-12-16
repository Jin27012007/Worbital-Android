extends SceneTree
## Capturas do relógio da partida e da fúria solar (estrela em erupção, defesas desligadas).
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_turn14.gd -- <dir>

var _out := "res://docs/img"
var _frames := 0
var _controller: Node = null
var _stage := 0
var _t0 := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _setup() -> void:
	var app := root.get_node("AppState")
	var cat: ContentCatalog = app.catalog
	var s := MatchSession.new_match(cat, &"scenario.arena.procedural", 914,
		{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic", 2: &"faction.archetype.industrial"},
		{"participants": 3, "arena_seed": 914})
	# Faltando 1:30 no relógio.
	s.advance_clock(s.state.clock_limit_ms - 90 * 1000)
	app.session = s
	app.campaign_session = false


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				_setup()
				change_scene_to_file("res://scenes/match/match.tscn")
				_stage = 1
		1:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				_controller = current_scene
				_t0 = _frames
				_stage = 2
		2:
			match _frames - _t0:
				8:
					_shot("22_relogio")
					var session: MatchSession = _controller.get("session")
					session.advance_clock(session.state.clock_limit_ms)
					var res := session.submit(GameCommand.create(session.state, session.state.active_participant().entity_id,
						GameCommand.PASS, {}, &"shot_pass"))
					for e in res.events:
						_controller.call("_log_event", e)
					_controller.call("_refresh_hud")
				40:
					_shot("23_furia_solar")
					quit()
	return false
