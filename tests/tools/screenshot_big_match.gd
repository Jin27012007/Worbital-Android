extends SceneTree
## Captura de uma partida personalizada cheia: jogador + 10 IAs e 16 planetas.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_big_match.gd -- <arquivo.png>

var _out := "user://big_match.png"
var _frames := 0
var _stage := 0
var _t0 := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				var app := root.get_node("AppState")
				var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 933,
					{0: &"faction.archetype.belligerent"}, {"participants": 11, "neutral_planets": 5, "arena_seed": 933})
				app.session = s
				app.campaign_session = false
				change_scene_to_file("res://scenes/match/match.tscn")
				_stage = 1
		1:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				var view: Node = current_scene.get("view")
				view.set("_dist", float(view.get("_fit_dist")))
				view.set("_target", Vector3.ZERO)
				view.call("_update_camera")
				_t0 = _frames
				_stage = 2
		2:
			if _frames - _t0 == 12:
				root.get_viewport().get_texture().get_image().save_png(_out)
				print("captura: " + _out)
				return true
	return false
