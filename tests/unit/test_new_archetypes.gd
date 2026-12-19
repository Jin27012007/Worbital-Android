extends TestCase
## Arquétipos Gravitacional, Corsária, Cristalina e Sitiante: modificadores e habilidades exclusivas.

const GRAV: StringName = &"faction.archetype.gravitic"
const COR: StringName = &"faction.archetype.corsair"
const CRY: StringName = &"faction.archetype.crystalline"
const SIE: StringName = &"faction.archetype.siege"
const IND: StringName = &"faction.archetype.industrial"


func _pass_round(session: MatchSession) -> void:
	var r0 := session.state.round_number
	for i in 8:
		if session.state.round_number != r0:
			return
		session.submit(cmd(session, GameCommand.PASS))


func _events(session: MatchSession, type: StringName) -> Array:
	return session.state.event_log.filter(func(e): return e.event_type == type)


func test_new_archetypes_are_registered_and_valid() -> void:
	for aid in [GRAV, COR, CRY, SIE]:
		var a := catalog.faction(aid)
		check(a != null, "%s no catálogo" % aid)
		var ex := catalog.structure(a.exclusive_structure_id)
		check(ex != null and ex.exclusive_archetype_id == aid, "%s tem exclusiva própria" % aid)
		var session := new_session(11, {0: aid, 1: IND})
		var v := MatchStateValidator.validate(session.state, catalog)
		check(v.is_valid(), "%s gera partida válida: %s" % [aid, v.describe()])


func test_crystalline_refines_more_crystal() -> void:
	var session := new_session(3, {0: CRY, 1: IND})
	var p := session.state.planets[0]
	var refinery := catalog.structure(&"structure.refinery")
	var crystal := int(EconomyRules.production_for(catalog, session.state, p, session.scenario)[EconomyRules.CRYSTAL])
	check_eq(crystal, EconomyRules.apply_pct(refinery.production_per_round, 25), "refinaria cristalina +25%")
	check(crystal > refinery.production_per_round, "o bônus rende ao menos +1")


func test_corsair_ships_cost_less_metal() -> void:
	var session := new_session(3, {0: COR, 1: IND})
	var corvette := catalog.ship(&"ship.corvette")
	var pc := session.state.planets[0]
	var pi := session.state.planets[1]
	check_eq(int(EconomyRules.ship_costs(corvette, catalog, session.state, pc)[EconomyRules.METAL]),
			EconomyRules.apply_pct(corvette.metal_cost, -20), "corveta corsária −20%")
	check_eq(int(EconomyRules.ship_costs(corvette, catalog, session.state, pi)[EconomyRules.METAL]), corvette.metal_cost, "corveta industrial normal")
	check_eq(int(EconomyRules.ship_costs(corvette)[EconomyRules.METAL]), corvette.metal_cost, "sem planeta: custo base")


func test_gravitic_discount_only_on_gravitic_kit() -> void:
	var session := new_session(3, {0: GRAV, 1: IND})
	var p := session.state.planets[0]
	for sid in [&"structure.weapon.repulsor_battery", &"structure.gravity_lens", &"structure.exclusive.tidal_lens"]:
		var d := catalog.structure(sid)
		check_eq(int(EconomyRules.structure_costs(catalog, session.state, p, d)[EconomyRules.METAL]),
				EconomyRules.apply_pct(d.metal_cost, -20), "%s −20%%" % sid)
	var mine := catalog.structure(&"structure.basic_mine")
	check_eq(int(EconomyRules.structure_costs(catalog, session.state, p, mine)[EconomyRules.METAL]), mine.metal_cost, "mina sem desconto")
	var tidal := catalog.structure(&"structure.exclusive.tidal_lens")
	check(tidal.gravity_lens_um < catalog.structure(&"structure.gravity_lens").gravity_lens_um, "lente de maré repele mais forte")


func test_siege_damage_bonus_and_magazine_overcharge_consumed_once() -> void:
	var session := new_session(5, {0: SIE, 1: IND})
	var p := session.state.home_planet(session.state.active_participant().entity_id)
	var w := session.state.weapon_of_planet(p.entity_id)
	var wdef := catalog.weapon(w.definition_id)
	var base := CombatRules.projectile_damage(wdef, p.research, catalog, null)
	var n0 := session.state.projectiles.size()
	check(session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.3, 0.5))).accepted, "disparo sitiante")
	check_eq(session.state.projectiles[n0].damage, maxi(1, EconomyRules.apply_pct(base, 10)), "+10% de dano")
	# Paiol pronto: o próximo disparo sai com +35% e a habilidade entra em recarga.
	var mag := session.install_structure(p, catalog.structure(&"structure.exclusive.siege_magazine"), p.free_slot_index())
	for i in 8:
		if session.state.home_planet(session.state.active_participant().entity_id) == p \
				and session.check_command(cmd(session, GameCommand.FIRE, fire_payload(session, 0.3, 0.5))) == &"":
			break
		session.submit(cmd(session, GameCommand.PASS))
	check(mag.ability_ready(session.state.round_number), "paiol pronto")
	n0 = session.state.projectiles.size()
	check(session.submit(cmd(session, GameCommand.FIRE, fire_payload(session, 0.3, 0.5))).accepted, "disparo sobrecarregado")
	check_eq(session.state.projectiles[n0].damage, maxi(1, EconomyRules.apply_pct(base, 45)), "+10% +35%")
	check(not mag.ability_ready(session.state.round_number), "sobrecarga consumida")
	check_eq(mag.ability_ready_round, session.state.round_number + 3, "recarga de 3 rodadas")


func test_corsair_dock_releases_metal() -> void:
	var session := new_session(5, {0: COR, 1: IND})
	var p := session.state.planets[0]
	session.install_structure(p, catalog.structure(&"structure.exclusive.plunder_dock"), p.free_slot_index())
	# Instalada agora, fica pronta na rodada seguinte.
	_pass_round(session)
	check_eq(_events(session, &"economy.metal_released").size(), 0, "ainda não pronta")
	_pass_round(session)
	var ev := _events(session, &"economy.metal_released")
	check_eq(ev.size(), 1, "doca rende uma vez")
	check(ev.size() == 1 and int(ev[0].payload["amount"]) > 0, "Metal creditado")
	_pass_round(session)
	check_eq(_events(session, &"economy.metal_released").size(), 1, "em recarga na rodada seguinte")


func test_crystal_resonator_restores_shield() -> void:
	var session := new_session(5, {0: CRY, 1: IND})
	var p := session.state.planets[0]
	session.install_structure(p, catalog.structure(&"structure.exclusive.crystal_resonator"), p.free_slot_index())
	p.combat.shield_max = maxi(p.combat.shield_max, 60)
	_pass_round(session)
	p.combat.shield = 0
	_pass_round(session)
	var ev := _events(session, &"planet.shield_burst")
	check_eq(ev.size(), 1, "ressonador dispara")
	check(ev.size() == 1 and int(ev[0].payload["amount"]) == 30, "+30 de escudo")
	check(p.combat.shield >= 30, "escudo restaurado")
