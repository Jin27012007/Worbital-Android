extends SceneTree
## Bancada de CPU (headless): custo da malha voxel, do dano, da prévia de tiro e da IA.
## godot --headless --path . -s res://tests/tools/bench_cpu.gd

func _initialize() -> void:
	var catalog := ContentCatalog.new()
	catalog.load_manifest("res://data/catalogs/content_manifest.tres")
	var pdef := catalog.planet(&"planet.terrestrial.terra_nova")
	var vp := VoxelPlanet.new()
	var t0 := Time.get_ticks_usec()
	vp.setup(1.0, pdef, 123)
	var t_setup := Time.get_ticks_usec() - t0
	var craters := []
	var t_dmg := 0
	for i in 6:
		craters.append({"angle": 0.7 * i, "size": 2, "round": 1})
		t0 = Time.get_ticks_usec()
		vp.apply_damage(craters, 1.0 - 0.1 * i, false)
		t_dmg += Time.get_ticks_usec() - t0
	t0 = Time.get_ticks_usec()
	vp._rebuild()
	var t_rebuild := Time.get_ticks_usec() - t0
	print("BENCH voxel setup=%.1f ms  dano(média)=%.1f ms  só malha=%.1f ms  tris=%d" % [t_setup / 1000.0, t_dmg / 6000.0, t_rebuild / 1000.0,
		vp.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3])
	vp.free()
	var s := MatchSession.new_match(catalog, &"scenario.arena.procedural", 777, {0: &"faction.archetype.belligerent", 1: &"faction.archetype.belligerent"},
		{"participants": 2, "arena_seed": 777})
	var me := s.state.home_planet(s.state.active_participant().entity_id)
	t0 = Time.get_ticks_usec()
	for i in 20:
		s.preview_fire(me.entity_id, 0.1 * i, 0.6)
	print("BENCH prévia de tiro=%.2f ms" % ((Time.get_ticks_usec() - t0) / 20000.0))
	quit()
