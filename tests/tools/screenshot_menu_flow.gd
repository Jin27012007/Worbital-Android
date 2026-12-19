extends SceneTree
## Verificação visual do fluxo de entrada: menu principal por modos, preparação com nome do
## governo (modo Incursão escolhido no menu), tela de carregamento e a partida com o nome na HUD.
## Uso: godot --path . --rendering-method gl_compatibility -s res://tests/tools/screenshot_menu_flow.gd -- <dir>

var _frames: int = 0
var _out: String = "user://shots"
var _loading_seen: int = 0
var _t0: int = -1


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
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
			change_scene_to_file("res://scenes/menus/main_menu.tscn")
		14:
			_shot("m0_menu_principal")
			_app().go_to_skirmish(&"mode.incursion")
		26:
			(current_scene.get("_gov") as LineEdit).text = "República [Austral]"
			_shot("m1_preparacao")
			current_scene.call("_on_start")
	if _frames <= 26:
		return false
	var loading := root.get_node_or_null("Loading_screen")
	if loading != null:
		_loading_seen += 1
		if _loading_seen == 3:
			_shot("m2_carregando")
		return false
	var c := current_scene
	if c == null or c.name != "Match" or int(c.get("mode")) != 0:
		if _frames > 3000:
			_shot("m3_timeout")
			quit()
		return false
	if _t0 < 0:
		_t0 = _frames
	if _frames - _t0 == 6:
		var s: MatchSession = c.get("session")
		print("governo: ", s.state.participants[0].government_name, " | salvo no perfil: ", _app().government_name)
		_shot("m3_partida")
		quit()
	return false
