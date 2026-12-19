extends SceneTree
## Galeria dos modelos 3D de estruturas (StructureModels): todas as estruturas do catálogo numa
## grade, mais uma fileira com os estados (obra, avariada, crítica, destruída).
## DISPLAY=:99 godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s res://tests/tools/screenshot_structures.gd -- <arquivo.png>

var _out := "user://estruturas.png"
var _frames := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]


func _build() -> void:
	var catalog: ContentCatalog = root.get_node("AppState").catalog
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.04, 0.05, 0.1)
	world.add_child(env)
	var ids: Array = []
	for cat in StructureDefinition.CATEGORIES:
		for sid in catalog.ids_of(StructureDefinition):
			if catalog.structure(sid).category == cat:
				ids.append(sid)
	var cols := 9
	for i in ids.size():
		var sdef := catalog.structure(ids[i])
		var m := StructureModels.build(ids[i], sdef.category, StructureState.CONDITION_OPERATIONAL)
		m.position = Vector3(float(i % cols) * 1.25, 0, float(i / cols) * 1.25)
		world.add_child(m)
	var states := [StructureState.CONDITION_BUILDING, StructureState.CONDITION_DAMAGED, StructureState.CONDITION_CRITICAL, StructureState.CONDITION_DESTROYED]
	var row := ids.size() / cols + 1
	for i in states.size():
		var m := StructureModels.build(&"structure.weapon.heavy_cannon_battery", &"weapon", states[i])
		m.position = Vector3(float(i) * 1.25, 0, float(row) * 1.25)
		world.add_child(m)
	var cam := Camera3D.new()
	world.add_child(cam)
	var center := Vector3(float(cols - 1) * 1.25 * 0.5, 0, float(row) * 1.25 * 0.5)
	cam.look_at_from_position(center + Vector3(0, 7.6, 6.6), center, Vector3.UP)
	cam.fov = 50
	cam.current = true


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_build()
	if _frames == 10:
		root.get_viewport().get_texture().get_image().save_png(_out)
		print("captura: ", _out)
		return true
	return false
