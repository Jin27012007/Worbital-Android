extends SceneTree
## Ferramenta de verificação visual: abre a partida, joga alguns turnos e salva capturas.
## Uso: godot --path . --rendering-method gl_compatibility -s res://tests/tools/screenshot_match.gd -- <dir>

var _frames: int = 0
var _out: String = "user://shots"
var _controller: Node = null
var _step: int = 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		var app := root.get_node("AppState")
		app.session = MatchSession.new_match(app.catalog, app.DEFAULT_SCENARIO, 4242)
		change_scene_to_file("res://scenes/match/match.tscn")
		return false
	if _controller == null or not is_instance_valid(_controller) or _controller.name != "Match":
		_controller = current_scene
		return false
	match _frames:
		20:
			_shot("01_inicio")
			_controller.call("_on_fire")
		60:
			_shot("02_disparo_em_voo")
		400:
			_shot("03_apos_ia")
		420:
			quit()
	return false
