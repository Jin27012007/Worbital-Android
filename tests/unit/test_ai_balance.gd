extends TestCase
## Decisões da IA ajustadas pelas simulações de balanceamento (tests/tools/balance_multi.gd):
## laboratório ocioso, renovação de slots cheios sem laço e refinaria quando falta Cristal.


func _me(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.active_participant().entity_id)


func _fill_slots(session: MatchSession, planet: PlanetState, ids: Array) -> void:
	var slot := planet.free_slot_index()
	var i := 0
	while slot >= 0 and i < 12:
		session.install_structure(planet, catalog.structure(StringName(ids[i % ids.size()])), slot)
		slot = planet.free_slot_index()
		i += 1


func _rich(p: PlanetState) -> void:
	p.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		p.wallet.balances[k] = 300


func test_renovation_swaps_weakest_weapon_for_unlocked_stronger_one() -> void:
	var session := new_session(71)
	session.state.round_number = 12
	var me := _me(session)
	_rich(me)
	for st in me.structures.duplicate():
		me.structures.erase(st)
	for w in session.state.weapons_of_planet(me.entity_id):
		session.state.weapons.erase(w)
	_fill_slots(session, me, ["structure.weapon.kinetic_battery", "structure.weapon.rocket_launcher", "structure.basic_mine", "structure.refinery", "structure.basic_laboratory", "structure.basic_reactor"])
	me.research.completed.append(&"technology.ballistics.kinetic_artillery_1")
	# Morteiro (34 com 3° de dispersão) rende menos por salva que o canhão (25 com 1°): não é troca.
	check(SimpleAI._renovation(session, me, 25, {&"ballistic": true, &"missile": true}, 10).is_empty(), "morteiro não substitui o canhão")
	me.research.completed.append(&"technology.energy.plasma_containment_1")
	var renew := SimpleAI._renovation(session, me, 25, {&"ballistic": true, &"missile": true}, 10)
	check(not renew.is_empty(), "propõe troca")
	check_eq(renew[2], "structure.weapon.plasma_projector", "o projetor de plasma entra")
	check_eq(String(me.get_structure(StringName(renew[0])).definition_id), "structure.weapon.kinetic_battery", "sai a arma de menor salva")


func test_renovation_skips_replacement_that_cannot_be_built() -> void:
	# Perfurador de núcleo exige Oficina: sem ela, reciclar só abriria um buraco (era um laço nas simulações).
	var session := new_session(72)
	session.state.round_number = 12
	var me := _me(session)
	_rich(me)
	for st in me.structures.duplicate():
		me.structures.erase(st)
	for w in session.state.weapons_of_planet(me.entity_id):
		session.state.weapons.erase(w)
	_fill_slots(session, me, ["structure.weapon.kinetic_battery", "structure.weapon.rocket_launcher", "structure.basic_mine", "structure.refinery", "structure.basic_laboratory", "structure.basic_reactor"])
	me.research.completed.append(&"technology.artillery.core_piercer_1")
	var renew := SimpleAI._renovation(session, me, 99, {&"ballistic": true, &"missile": true}, 10)
	check(renew.is_empty() or renew[2] != "structure.weapon.core_piercer_battery", "não troca pelo perfurador sem Oficina")


func test_idle_lab_with_banked_data_starts_research_over_a_routine_shot() -> void:
	var session := new_session(73)
	for p in session.state.participants:
		p.ai_profile_id = &"ai.profile.standard"
	session.state.round_number = 8
	var me := _me(session)
	session.install_structure(me, catalog.structure(&"structure.basic_laboratory"), me.free_slot_index())
	me.wallet.capacity = 999
	me.wallet.balances[EconomyRules.SCIENCE] = 60
	me.wallet.balances[EconomyRules.ENERGY] = 150
	me.wallet.balances[EconomyRules.METAL] = 150
	var d := SimpleAI.decide(session, session.state.active_participant().entity_id)
	var best_research := 0.0
	var best_fire := 0.0
	for c in d["candidates"]:
		if c["code"] != "":
			continue
		if c["type"] == GameCommand.RESEARCH:
			best_research = maxf(best_research, c["utility"])
		elif c["type"] == GameCommand.FIRE:
			best_fire = maxf(best_fire, c["utility"])
	check(best_fire > 0.0, "há disparo candidato")
	check(best_research > best_fire, "laboratório parado com 60 Dados: pesquisar vale mais que um disparo comum (%.0f > %.0f)" % [best_research, best_fire])
