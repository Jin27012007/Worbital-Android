extends TestCase
## Planeta em voxels (apresentação): crateras removem crosta e expõem manto/núcleo, o núcleo baixo
## aprofunda as feridas, a destruição estilhaça o corpo e o resultado é o mesmo para o mesmo estado.


func _planet(seed_value: int = 7) -> VoxelPlanet:
	var vp := VoxelPlanet.new()
	vp.setup(0.26, catalog.planet(&"planet.terrestrial.terra_nova"), seed_value)
	return vp


func test_craters_carve_and_expose_deeper_layers() -> void:
	var vp := _planet()
	var full := vp.solid_count()
	check(full > 1000, "esfera sólida inicial")
	check(vp.mesh != null and vp.mesh.get_surface_count() == 1, "malha só com faces expostas")
	var craters := [{"angle": 0.4, "size": 1.0, "round": 1}, {"angle": 2.1, "size": 1.5, "round": 2}]
	check(vp.apply_damage(craters, 1.0, false), "reconstrói com crateras")
	var after := vp.solid_count()
	check(after < full, "crateras removem voxels")
	check(not vp.apply_damage(craters, 1.0, false), "mesmo estado: nada a refazer")
	vp.apply_damage(craters, 0.2, false)
	check(vp.solid_count() < after, "núcleo baixo aprofunda as feridas")
	var deep := false
	for l in vp.last_removed_layers:
		deep = deep or l >= 1
	check(deep, "feridas profundas alcançam o manto ou o núcleo")
	vp.free()


func test_destruction_shatters_and_is_deterministic() -> void:
	var a := _planet(11)
	var b := _planet(11)
	var craters := [{"angle": 1.0, "size": 1.0, "round": 1}]
	var full := a.solid_count()
	a.apply_damage(craters, 0.0, true)
	b.apply_damage(craters, 0.0, true)
	check(a.solid_count() < full / 2, "destruído: mais da metade estilhaçada")
	check_eq(a.solid_count(), b.solid_count(), "mesmo estado, mesmo resultado")
	a.free()
	b.free()


func test_procedural_look_is_deterministic_and_varies_by_seed() -> void:
	var pdef := catalog.planet(&"planet.terrestrial.terra_nova")
	var a := VoxelPlanet.palette(pdef, 101)
	check_eq(str(a), str(VoxelPlanet.palette(pdef, 101)), "mesma seed, mesma aparência")
	var distinct := {}
	for sd in 12:
		var look := VoxelPlanet.palette(pdef, sd)
		distinct[str(look["land_a"]) + str(look["cont_scale"])] = true
		check(float(look["water_level"]) > 0.3, "planeta com oceano mantém água em toda variação")
	check(distinct.size() >= 10, "seeds diferentes dão aparências diferentes")
	var ferrum := VoxelPlanet.palette(catalog.planet(&"planet.metallic.ferrum"), 5)
	check(float(ferrum["metallic_surface"]) > 0.0, "metálico continua metálico")
