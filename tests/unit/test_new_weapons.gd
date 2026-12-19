extends TestCase
## Armas novas: canhão de trilho, foguete termobárico, míssil de cruzeiro e canhão de antimatéria
## (combate) e as armas de desvio da Incursão (aríete cinético, carga de empuxo, laser de ablação e
## âncora gravitacional).

const COMBAT: Array[StringName] = [&"weapon.railgun", &"weapon.thermobaric_rocket", &"weapon.cruise_missile", &"weapon.antimatter_cannon"]
const DEFLECTORS: Array[StringName] = [&"weapon.kinetic_ram", &"weapon.standoff_charge", &"weapon.ablation_laser", &"weapon.tug_anchor"]


func _host(wid: StringName) -> StructureDefinition:
	for sid in catalog.ids_of(StructureDefinition):
		if catalog.structure(sid).grants_weapon_id == wid:
			return catalog.structure(sid)
	return null


func test_every_new_weapon_has_structure_and_reachable_technology() -> void:
	for wid in COMBAT + DEFLECTORS:
		check(catalog.weapon(wid) != null, "arma %s no catálogo" % wid)
		var host := _host(wid)
		check(host != null, "%s tem estrutura" % wid)
		if host == null:
			continue
		var tech := catalog.technology(host.required_technology_id)
		check(tech != null and tech.effect_target_id == host.definition_id, "%s: tecnologia libera a estrutura" % wid)
		for pre in tech.prerequisites:
			check(catalog.technology(StringName(pre)) != null, "%s: pré-requisito %s existe" % [wid, pre])
	# Papéis: o trilho é o mais rápido dos balísticos; a antimatéria, a maior salva do jogo.
	var rail := catalog.weapon(&"weapon.railgun")
	var best := 0
	for wid in catalog.ids_of(WeaponDefinition):
		var w := catalog.weapon(wid)
		if w.weapon_class == &"ballistic" and wid != &"weapon.railgun":
			check(w.max_speed_uw_s < rail.max_speed_uw_s, "trilho mais rápido que %s" % wid)
		if wid != &"weapon.antimatter_cannon":
			best = maxi(best, w.salvo_damage())
	check(catalog.weapon(&"weapon.antimatter_cannon").salvo_damage() > best, "antimatéria é a maior salva")
	check(catalog.technology(_host(&"weapon.kinetic_ram").required_technology_id).tier == 1, "aríete acessível cedo (tier 1)")


func test_deflectors_push_the_invader_much_more_than_a_cannon() -> void:
	var session := new_session(31, BOTH_ARMED, &"scenario.arena.procedural", {"mode_id": "mode.incursion", "arena_seed": 7})
	var inv := session.state.get_planet(IncursionRules.invader_planet_id(session.state))
	var cannon := catalog.weapon(&"weapon.kinetic_cannon")
	var base := _push(inv, cannon)
	for wid in DEFLECTORS:
		var w := catalog.weapon(wid)
		check(w.deflection_strength() >= 3.0, "%s: fator de desvio alto" % wid)
		check(_push(inv, w) > base * 1.4, "%s empurra mais que o canhão (%.3f > %.3f)" % [wid, _push(inv, w), base])
		check(w.base_damage < cannon.base_damage * 2, "%s: arma de desvio, não de dano" % wid)
	# Armas antigas mantêm o valor de antes (tipo de dano; gravítica triplica).
	check_eq(catalog.weapon(&"weapon.repulsor_cannon").deflection_strength(), 3.0, "repulsor triplica")
	check_eq(catalog.weapon(&"weapon.emp_pulse").deflection_strength(), 0.0, "EMP não empurra")


func _push(inv: PlanetState, w: WeaponDefinition) -> float:
	var proj := ProjectileState.new()
	proj.damage = w.base_damage
	proj.damage_type = w.damage_type
	proj.weapon_definition_id = w.definition_id
	return IncursionRules.impact_delta_v(catalog, inv, proj, Vector2(0, 100)).length()


func test_railgun_fires_fast_and_flat() -> void:
	var session := new_session(9)
	var s := session.state
	var p := s.home_planet(s.active_participant().entity_id)
	p.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		p.wallet.balances[k] = 500
	p.structures.clear()
	s.weapons.clear()
	session.install_structure(p, catalog.structure(&"structure.weapon.railgun_mount"), 0)
	var w := s.weapons_of_planet(p.entity_id)[0]
	var r := session.submit(cmd(session, GameCommand.FIRE, {"weapon_instance_id": String(w.entity_id),
		"origin_entity_id": String(p.entity_id), "angle_rad": 1.0, "power": 1.0}))
	check(r.accepted, "disparo aceito")
	for e in r.events:
		if e.event_type == &"projectile.spawned":
			var v := Vector2(e.payload["velocity_uw_s"][0], e.payload["velocity_uw_s"][1]) - s.planet_velocity(p.entity_id, s.simulation_tick)
			check(v.length() > 400.0, "sai muito rápido (%.0f UW/s)" % v.length())
	check(s.round_number <= 2 and s.weapons_of_planet(p.entity_id)[0].ready_round > 1, "recarga de 1 rodada")


func test_ai_incursion_target_researches_and_prefers_deflectors() -> void:
	var session := new_session(31, BOTH_ARMED, &"scenario.arena.procedural", {"mode_id": "mode.incursion", "arena_seed": 7})
	var s := session.state
	var me := s.participants[0]
	me.ai_profile_id = &"ai.profile.standard"
	var planet := s.home_planet(me.entity_id)
	check(planet.entity_id == IncursionRules.target_planet_id(s), "o primeiro participante é o alvo")
	# Com o laser de ablação e o canhão cinético instalados, a IA atira com o laser (mais empurrão).
	planet.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		planet.wallet.balances[k] = 500
	session.install_structure(planet, catalog.structure(&"structure.weapon.ablation_laser_array"), 5)
	var d := SimpleAI.decide(session, me.entity_id)
	if d["command_type"] == GameCommand.FIRE:
		var w := s.get_weapon(StringName(d["payload"]["weapon_instance_id"]))
		check_eq(w.definition_id, &"weapon.ablation_laser", "dispara a arma de desvio")
	# Fator de desvio entra no valor esperado só para o alvo da Incursão.
	var ram := catalog.weapon(&"weapon.kinetic_ram")
	var cannon := catalog.weapon(&"weapon.kinetic_cannon")
	check(SimpleAI._expected_damage(ram, false, true) > SimpleAI._expected_damage(cannon, false, true), "aríete vale mais na Incursão")
	check(SimpleAI._expected_damage(ram) < SimpleAI._expected_damage(cannon) * 2, "fora da Incursão vale pelo dano")
