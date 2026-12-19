extends SceneTree
## Capturas do minimapa em pizza e da nova mira: painel com setores, setor sem arma, modo de mira
## ligado (arrastar) e o disparo por toque duplo na vista.
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_minimap.gd -- <dir>

var _out := "user://shots"
var _frames := 0
var _stage := 0
var _t0 := 0
var _c: Node = null


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _shot(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("captura: ", name)


func _touch(p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = p
	e.pressed = pressed
	Input.parse_input_event(e)


func _process(_delta: float) -> bool:
	_frames += 1
	var k := _frames - _t0
	match _stage:
		0:
			if _frames == 2:
				var app := root.get_node("AppState")
				var s := MatchSession.new_match(app.catalog, &"scenario.arena.procedural", 915,
					{0: &"faction.archetype.belligerent", 1: &"faction.archetype.energetic"}, {"participants": 2, "arena_seed": 915})
				# Algumas estruturas a mais para o minimapa mostrar categorias diferentes.
				var me := s.state.home_planet(s.state.participants[0].entity_id)
				for sid in [&"structure.basic_mine", &"structure.basic_laboratory", &"structure.point_defense",
						&"structure.weapon.missile_silo", &"structure.basic_reactor", &"structure.radar"]:
					s.install_structure(me, app.catalog.structure(sid), me.free_slot_index())
				app.session = s
				app.campaign_session = false
				change_scene_to_file("res://scenes/match/match.tscn")
				_stage = 1
		1:
			if current_scene != null and current_scene.name == "Match" and int(current_scene.get("mode")) == 0:
				_c = current_scene
				_t0 = _frames
				_stage = 2
		2:
			if k == 20:
				# Close do seu planeta na vista ¾: os modelos 3D das estruturas.
				var v: Node = _c.get("view")
				var me: PlanetState = (_c.get("session") as MatchSession).state.home_planet((_c.get("session") as MatchSession).state.participants[0].entity_id)
				var bp: Vector2 = (v.get("_body_pos") as Dictionary)[me.entity_id]
				v.set("_target", Vector3(bp.x * 0.01, 0, bp.y * 0.01))
				v.set("_dist", float(v.get("_home_dist")) * 0.11)
				v.call("_update_camera")
			if k == 28:
				_shot("mm_00_estruturas_3d")
			if k == 30:
				_shot("mm_01_setores")
				_c.call("_on_sector_selected", 6)
			if k == 40:
				_shot("mm_02_setor_livre")
				_c.call("_on_sector_selected", 0)
				_c.call("_toggle_aim")
			if k == 50:
				_touch(Vector2(300, 420), true)
			if k == 51:
				_touch(Vector2(300, 420), false)
			if k == 60:
				_shot("mm_03_mirando")
				# Toque duplo no mesmo quadro (a captura roda a poucos quadros por segundo).
				for pressed in [true, false, true, false]:
					_touch(Vector2(300, 420), pressed)
			if k == 90:
				_shot("mm_04_disparo_toque_duplo")
				print("modo após toque duplo: ", int(_c.get("mode")))
				return true
	return false
