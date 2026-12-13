extends TestCase


func test_catalog_loads_and_is_valid() -> void:
	check(catalog.has_definition_of(&"weapon.kinetic_cannon", WeaponDefinition), "canhão cinético no catálogo")
	check(catalog.has_definition_of(&"scenario.duel.two_planets", ScenarioDefinition), "cenário no catálogo")
	check_eq(catalog.ids_of(ResourceDefinition).size(), 4, "quatro recursos")
	check(not catalog.content_hash.is_empty(), "hash de conteúdo")


func test_duplicate_ids_rejected() -> void:
	var a := StarDefinition.new()
	a.definition_id = &"star.test"
	a.name_key = &"x"
	var b := StarDefinition.new()
	b.definition_id = &"star.test"
	b.name_key = &"y"
	var c := ContentCatalog.new()
	var r := c.build(&"t", 1, [a, b] as Array[ContentDefinition])
	check(r.error_codes().has(&"ERR_DUPLICATE_ID"), "ID duplicado rejeitado")


func test_broken_reference_and_nan_rejected() -> void:
	var s := StructureDefinition.new()
	s.definition_id = &"structure.test"
	s.name_key = &"x"
	s.produces_resource_id = &"resource.inexistente"
	var st := StarDefinition.new()
	st.definition_id = &"star.bad"
	st.name_key = &"x"
	st.base_mass_um = NAN
	var c := ContentCatalog.new()
	var r := c.build(&"t", 1, [s, st] as Array[ContentDefinition])
	var codes := r.error_codes()
	check(codes.has(&"ERR_BROKEN_REFERENCE"), "referência quebrada")
	check(codes.has(&"ERR_NOT_FINITE"), "NaN rejeitado")


func test_bad_namespace_rejected() -> void:
	var w := WeaponDefinition.new()
	w.definition_id = &"star.not_a_weapon"
	w.name_key = &"x"
	var r := ContentCatalog.new().build(&"t", 1, [w] as Array[ContentDefinition])
	check(r.error_codes().has(&"ERR_BAD_NAMESPACE"), "namespace errado")


func test_validation_is_deterministic() -> void:
	var make := func() -> Array[StringName]:
		var x := StarDefinition.new()
		x.definition_id = &"bad"
		x.base_radius_uw = -1.0
		return ContentCatalog.new().build(&"t", 1, [x] as Array[ContentDefinition]).error_codes()
	check_eq(make.call(), make.call(), "mesma ordem de issues")


func test_instance_does_not_mutate_resource() -> void:
	var session := new_session()
	var planet := session.state.planets[0]
	var def := catalog.planet(planet.definition_id)
	var before := def.base_radius_uw
	planet.radius_uw = 999.0
	check_eq(def.base_radius_uw, before, "Resource compartilhado intacto")


func test_match_builds_without_scene() -> void:
	var session := new_session(7)
	var r := MatchStateValidator.validate(session.state, catalog)
	check(r.is_valid(), "estado inicial válido: " + r.describe())
	check_eq(session.state.planets.size(), 2, "dois planetas")
	check_eq(session.state.participants[1].participant_kind, &"local_ai", "segundo participante é IA")
