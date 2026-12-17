extends SceneTree
## Galeria da aparência procedural: cada linha é um planeta do catálogo e cada coluna uma seed.
## Uso: godot --path . --rendering-method gl_compatibility -s res://tests/tools/screenshot_planets.gd -- <dir>

const COLS := 6
var _frames := 0
var _out := "user://"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	var cat := ContentCatalog.new()
	cat.load_manifest("res://data/catalogs/content_manifest.tres")
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.015, 0.02, 0.045)
	env.environment = e
	root.add_child(env)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 5.2)
	cam.fov = 50
	root.add_child(cam)
	var ids: Array = []
	for id in cat.ids_of(PlanetDefinition):
		ids.append(id)
	var rows := ids.size()
	for r in rows:
		var pdef := cat.planet(ids[r])
		for c in COLS:
			var vp := VoxelPlanet.new()
			vp.setup(0.3, pdef, 1000 + c * 7919 + r)
			vp.position = Vector3((c - (COLS - 1) * 0.5) * 0.78, ((rows - 1) * 0.5 - r) * 0.78, 0)
			vp.rotation = Vector3(0.35, c * 0.9, 0)
			vp.set_light_position(Vector3(-6, 4, 6))
			root.add_child(vp)


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 8:
		get_root().get_texture().get_image().save_png(_out.path_join("v_galeria_planetas.png"))
		return true
	return false
