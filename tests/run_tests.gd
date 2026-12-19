extends SceneTree
## Executor headless: godot --headless --path . -s res://tests/run_tests.gd

const SUITES: Array[String] = [
	"res://tests/unit/test_content.gd",
	"res://tests/unit/test_orbital_physics.gd",
	"res://tests/unit/test_turns_commands.gd",
	"res://tests/unit/test_combat_economy.gd",
	"res://tests/unit/test_persistence.gd",
	"res://tests/unit/test_ai_determinism.gd",
	"res://tests/unit/test_archetypes_arsenal.gd",
	"res://tests/unit/test_prototype_systems.gd",
	"res://tests/unit/test_campaign.gd",
	"res://tests/unit/test_multi_arena.gd",
	"res://tests/unit/test_new_arsenal.gd",
	"res://tests/unit/test_new_weapons.gd",
	"res://tests/unit/test_doc_systems.gd",
	"res://tests/unit/test_fleet_alliance_gravity.gd",
	"res://tests/unit/test_ai_balance.gd",
	"res://tests/unit/test_solar_fury.gd",
	"res://tests/unit/test_voxel_planet.gd",
	"res://tests/unit/test_incursion.gd",
	"res://tests/unit/test_rogue_bodies.gd",
	"res://tests/unit/test_new_archetypes.gd",
	"res://tests/unit/test_touch_scroll.gd",
	"res://tests/unit/test_audio.gd",
	"res://tests/unit/test_black_hole.gd",
]


var _ran: bool = false


## Roda no primeiro quadro: a Viewport raiz já está na árvore (testes de interface e toque).
func _process(_delta: float) -> bool:
	if not _ran:
		_ran = true
		_run_all()
	return false


func _run_all() -> void:
	var catalog := ContentCatalog.new()
	var cres := catalog.load_manifest("res://data/catalogs/content_manifest.tres")
	var total := 0
	var failed := 0
	if not cres.is_valid():
		print("CATÁLOGO INVÁLIDO:\n" + cres.describe())
		quit(2)
		return
	# Filtro opcional: -- <trecho do nome da suíte>
	var only := ""
	if not OS.get_cmdline_user_args().is_empty():
		only = OS.get_cmdline_user_args()[0]
	for path in SUITES:
		if not only.is_empty() and not path.contains(only):
			continue
		var suite: TestCase = load(path).new()
		suite.catalog = catalog
		suite.tree = self
		var methods := []
		for m in suite.get_method_list():
			if String(m["name"]).begins_with("test_"):
				methods.append(m["name"])
		methods.sort()
		for m in methods:
			total += 1
			suite.current_test = "%s::%s" % [path.get_file(), m]
			var before := suite.failures.size()
			var t0 := Time.get_ticks_msec()
			suite.call(m)
			var dt := Time.get_ticks_msec() - t0
			if suite.failures.size() > before:
				failed += 1
				print("FALHOU  %s (%d ms)" % [suite.current_test, dt])
				for i in range(before, suite.failures.size()):
					print("        - " + suite.failures[i].left(400))
			else:
				print("ok      %s (%d ms)" % [suite.current_test, dt])
	print("\n%d testes, %d falhas" % [total, failed])
	quit(1 if failed > 0 else 0)
