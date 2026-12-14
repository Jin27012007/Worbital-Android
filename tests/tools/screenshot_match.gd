extends SceneTree
## Ferramenta de verificação visual: seleção de arquétipo, partida em ¾ e alguns turnos.
## Uso: godot --path . --rendering-method gl_compatibility -s res://tests/tools/screenshot_match.gd -- <dir>

var _frames: int = 0
var _out: String = "user://shots"
var _controller: Node = null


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
		change_scene_to_file("res://scenes/menus/archetype_select.tscn")
		return false
	if _frames == 12:
		_shot("00_selecao_arquetipo")
		var app := root.get_node("AppState")
		app.session = MatchSession.new_match(app.catalog, app.DEFAULT_SCENARIO, 4242,
			{0: &"faction.archetype.belligerent", 1: &"faction.archetype.fortified"})
		change_scene_to_file("res://scenes/match/match.tscn")
		return false
	if _frames < 12:
		return false
	if _controller == null or not is_instance_valid(_controller) or _controller.name != "Match":
		_controller = current_scene
		return false
	match _frames:
		30:
			_shot("01_inicio")
			_controller.call("_on_fire")
		75:
			_shot("02_disparo_em_voo")
		420:
			_shot("03_apos_ia")
			_controller.get("hud").call("show_tab", 1)
		430:
			_shot("04_aba_construir")
			_controller.get("hud").call("show_tab", 3)
		440:
			_shot("05_aba_planeta")
			_controller.get("view").call("orbit_camera", 0.6, -0.25)
		450:
			_shot("06_camera_girada")
			quit()
	return false
