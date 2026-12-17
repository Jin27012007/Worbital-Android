extends SceneTree
## Capturas da repaginada visual: sistema inteiro, planeta em voxels ferido (crosta, manto e núcleo
## expostos), planeta destruído e telas de menu.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_visual.gd -- <dir> [estágio]

var _out := "res://docs/img"
var _frames := 0
var _controller: Node = null
var _stage := 0
var _t0 := 0
var _only := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	if args.size() > 1:
		_only = args[1]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _setup() -> void:
	var app := root.get_node("AppState")
	var cat: ContentCatalog = app.catalog
	var s := MatchSession.new_match(cat, &"scenario.arena.procedural", 915,
		{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic", 2: &"faction.archetype.industrial"},
		{"participants": 3, "arena_seed": 915})
	var st := s.state
	# Planeta do 2º participante bem ferido; o do 3º, destruído.
	var hurt := st.home_planet(st.participants[1].entity_id)
	for i in 9:
		hurt.craters.append({"angle": -0.6 + 0.25 * float(i), "size": 2 + i % 3, "round": 1})
	hurt.combat.core = int(hurt.combat.core_max * 0.22)
	var me := st.home_planet(st.participants[0].entity_id)
	for i in 3:
		me.craters.append({"angle": 1.2 + 0.5 * float(i), "size": 2, "round": 1})
	me.combat.core = int(me.combat.core_max * 0.8)
	app.session = s
	app.campaign_session = false


func _focus(planet_index: int, dist_frac: float) -> void:
	var view: Node = _controller.get("view")
	var session: MatchSession = _controller.get("session")
	var p := session.state.home_planet(session.state.participants[planet_index].entity_id)
	var nodes: Dictionary = (view.get("_planet_nodes") as Dictionary)[p.entity_id]
	view.set("_target", (nodes["root"] as Node3D).position)
	view.set("_dist", float(view.get("_fit_dist")) * dist_frac * 1.6)
	view.call("_update_camera")


func _process(_delta: float) -> bool:
	_frames += 1
	match _stage:
		0:
			if _frames == 2:
				if _only == "menu":
					change_scene_to_file("res://scenes/menus/main_menu.tscn")
					_stage = 10
					_t0 = _frames
					return false
				if _only == "setup":
					change_scene_to_file("res://scenes/menus/archetype_select.tscn")
					_stage = 10
					_t0 = _frames
					return false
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
				10:
					_shot("v1_sistema")
					_focus(1, 0.035)
				16:
					_shot("v2_planeta_ferido")
					_focus(0, 0.04)
				22:
					_shot("v3_planeta_crateras")
					var session: MatchSession = _controller.get("session")
					var dead := session.state.home_planet(session.state.participants[2].entity_id)
					dead.combat.core = 0
					_controller.get("view").call("_sync_structures")
					_focus(2, 0.06)
				40:
					_shot("v4_planeta_destruido")
					var v: Node = _controller.get("view")
					var ss: MatchSession = _controller.get("session")
					v.set("_target", v.call("w3", ss.state.star.position_uw))
					v.set("_dist", float(v.get("_fit_dist")) * 0.16)
					v.call("_update_camera")
				46:
					_shot("v5_estrela")
					quit()
		10:
			if _frames - _t0 == 20:
				_shot("v_" + _only)
				quit()
	return false
