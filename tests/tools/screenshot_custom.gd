extends SceneTree
## Verificação visual da partida customizada: tela de escaramuça com 3 inimigos e 6 planetas,
## partida todos contra todos (2 neutros), placar, disparo com resposta das IAs e resultado.
## Uso: godot --path . --rendering-method gl_compatibility -s res://tests/tools/screenshot_custom.gd -- <dir> [mode_id] [participantes] [neutros]

var _frames: int = 0
var _out: String = "user://shots"
var _controller: Node = null
var _t0: int = -1
var _fired: bool = false
var _t_back: int = -1
var _mode_id: String = "mode.duel.classic"
var _participants: int = 4
var _neutrals: int = 2


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 3:
		_mode_id = args[1]
		_participants = int(args[2])
		_neutrals = int(args[3])
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _app() -> Node:
	return root.get_node("AppState")


func _process(_delta: float) -> bool:
	_frames += 1
	match _frames:
		2:
			_app().pending_mission = null
			change_scene_to_file("res://scenes/menus/archetype_select.tscn")
		12:
			current_scene.get("_enemies").value = 3
			current_scene.get("_planets").value = 6
		18:
			_shot("c0_escaramuca_custom")
			_app().start_new_match(777, &"faction.archetype.belligerent", &"random", _app().PROCEDURAL_SCENARIO,
				{"mode_id": _mode_id, "ai_profile_id": "ai.profile.standard", "arena_seed": 777,
				"participants": _participants, "neutral_planets": _neutrals})
	if _frames <= 18:
		return false
	if _controller == null or not is_instance_valid(_controller) or _controller.name != "Match":
		_controller = current_scene
		return false
	var mode := int(_controller.get("mode"))
	if _t0 < 0:
		if mode == 0:
			_t0 = _frames
		return false
	var hud: Node = _controller.get("hud")
	var f := _frames - _t0
	if f == 5:
		_shot("c1_partida_4_participantes")
		hud.call("show_tab", 5)
	elif f == 12:
		_shot("c2_placar")
		hud.call("show_tab", 0)
		_controller.call("_on_fire")
		_fired = true
	elif _fired and f > 20 and _t_back < 0 and mode == 0:
		_t_back = _frames
	elif _t_back > 0 and _frames - _t_back == 5:
		_shot("c3_apos_turnos_das_ias")
		quit()
	elif f > 4000:
		_shot("c3_timeout")
		quit()
	return false
