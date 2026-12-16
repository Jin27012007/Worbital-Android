extends TestCase
## Arsenal ampliado (SISTEMA_DE_COMBATE §7): salvas, espoleta de proximidade, EMP, tipos de dano
## térmico/eletromagnético/sísmico e munições/ogivas novas.

const BEL: StringName = &"faction.archetype.belligerent"
const NEW_WEAPONS: Array[StringName] = [&"weapon.fragmentation_cannon", &"weapon.orbital_mortar", &"weapon.core_piercer",
	&"weapon.micro_missile_swarm", &"weapon.piercing_missile", &"weapon.gravity_torpedo", &"weapon.plasma_cannon",
	&"weapon.particle_lance", &"weapon.emp_pulse", &"weapon.seismic_charge"]


func _me(session: MatchSession) -> PlanetState:
	return session.state.home_planet(session.state.active_participant().entity_id)


func _rich(p: PlanetState) -> void:
	p.wallet.capacity = 999
	for k in EconomyRules.SLICE_RESOURCES:
		p.wallet.balances[k] = 500


## Planeta só com a arma pedida (instalada diretamente, sem pesquisa).
func _armed_with(session: MatchSession, structure_id: StringName) -> WeaponState:
	var p := _me(session)
	_rich(p)
	p.structures.clear()
	session.state.weapons.clear()
	session.install_structure(p, catalog.structure(structure_id), 0)
	return session.state.weapons_of_planet(p.entity_id)[0]


func test_every_new_weapon_has_structure_and_reachable_technology() -> void:
	for wid in NEW_WEAPONS:
		var wdef := catalog.weapon(wid)
		check(wdef != null, "arma %s no catálogo" % wid)
		var host: StructureDefinition = null
		for sid in catalog.ids_of(StructureDefinition):
			if catalog.structure(sid).grants_weapon_id == wid:
				host = catalog.structure(sid)
		check(host != null, "%s tem estrutura" % wid)
		if host != null and not String(host.required_technology_id).is_empty():
			check(catalog.technology(host.required_technology_id) != null, "%s: tecnologia existe" % wid)
	for aid in [&"ammo.kinetic.high_velocity", &"ammo.kinetic.calibrated", &"ammo.kinetic.fragmentation",
			&"ammo.kinetic.incendiary", &"ammo.warhead.piercing", &"ammo.warhead.fragmentation", &"ammo.warhead.thermal"]:
		check(catalog.ammo(aid) != null, "munição %s" % aid)
	check(catalog.weapon(&"weapon.unguided_rocket").ammo_ids.has("ammo.warhead.piercing"), "foguete aceita ogivas")


func test_swarm_fires_a_salvo_of_five_and_respects_the_limit() -> void:
	var session := new_session(9)
	var w := _armed_with(session, &"structure.weapon.swarm_pod")
	var p := _me(session)
	var payload := {"weapon_instance_id": String(w.entity_id), "origin_entity_id": String(p.entity_id), "angle_rad": 1.0, "power": 0.6}
	var r := session.submit(cmd(session, GameCommand.FIRE, payload))
	check(r.accepted, "salva aceita")
	var spawned := 0
	var angles := {}
	for e in r.events:
		if e.event_type == &"projectile.spawned":
			spawned += 1
			angles[snappedf(Vector2(e.payload["velocity_uw_s"][0], e.payload["velocity_uw_s"][1]).angle(), 0.001)] = true
	check_eq(spawned, 5, "cinco micro mísseis")
	check_eq(angles.size(), 5, "em leque (direções distintas)")
	check_eq(session.state.active_projectiles_of(session.state.participants[0].entity_id), 5, "cinco ativos")


func test_proximity_fuse_detonates_before_contact_and_preview_agrees() -> void:
	var session := new_session(9)
	var s := session.state
	var w := _armed_with(session, &"structure.weapon.fragmentation_battery")
	var me := _me(session)
	var target := s.planets[1]
	var wdef := catalog.weapon(&"weapon.fragmentation_cannon")
	var proj := session._make_projectile(me.entity_id, wdef, 0.0, 0.5, s.participants[0].entity_id, &"probe")
	var pos := s.planet_position(target.entity_id, s.simulation_tick)
	proj.position_uw = pos + Vector2(target.radius_uw + 120.0, 0.0)
	proj.velocity_uw_s = s.planet_velocity(target.entity_id, s.simulation_tick) + Vector2(-150.0, 0.0)
	var traj := session.simulator.simulate(proj, s.simulation_tick, target.entity_id)
	check_eq(traj.outcome, TrajectoryResult.Outcome.HIT, "detona")
	check_eq(traj.hit_body_id, target.entity_id, "perto do alvo")
	var gap := traj.impact_position.distance_to(session.simulator.body_position(session.simulator.body_index(target.entity_id), traj.end_tick, 1.0)) - target.radius_uw
	check(gap > 0.0 and gap <= wdef.proximity_fuse_uw + 0.01, "antes do contato (%.1f UW)" % gap)
	check(w != null, "arma instalada")


func test_fragmentation_splash_reaches_two_slots_each_side() -> void:
	var session := new_session(3)
	var s := session.state
	var p := s.planets[1]
	p.combat.shield = 0
	p.structures.clear()
	s.weapons = s.weapons.filter(func(x): return x.planet_id != p.entity_id)
	for i in 5:
		session.install_structure(p, catalog.structure(&"structure.basic_mine"), i)
	var res := CombatRules.resolve_planet_impact(catalog, s, p, 40, &"explosive", 0, 2, 0, 0,
		{"structure_share_pct": -1, "splash_pct": 45, "splash_radius": 2})
	var hit_slots := {}
	for sd in res["structures"]:
		hit_slots[p.get_structure(StringName(sd["id"])).slot_index] = true
	check_eq(hit_slots.size(), 5, "slot atingido + 2 de cada lado")


func test_emp_blocks_shield_recharge_interception_and_widens_dispersion() -> void:
	var session := new_session(13, {0: BEL, 1: &"faction.archetype.fortified"})
	var s := session.state
	var target := s.planets[1]
	var wdef := catalog.weapon(&"weapon.kinetic_cannon")
	var before := session.dispersion_rad(target, wdef)
	target.combat.shield = 10
	var proj := session._make_projectile(s.planets[0].entity_id, catalog.weapon(&"weapon.emp_pulse"), 0.0, 0.5,
		s.participants[0].entity_id, s.allocate_entity_id())
	var pos := s.planet_position(target.entity_id, s.simulation_tick)
	proj.position_uw = pos + Vector2(target.radius_uw + 40.0, 0.0)
	proj.velocity_uw_s = s.planet_velocity(target.entity_id, s.simulation_tick) + Vector2(-200.0, 0.0)
	s.projectiles.append(proj)
	var r := session.submit(cmd(session, GameCommand.PASS))
	var hit := false
	for e in r.events:
		hit = hit or e.event_type == &"planet.emp_disrupted"
	check(hit, "EMP atingiu")
	check(target.combat.emp_until_round >= s.round_number, "efeito ativo na rodada seguinte")
	check(session.is_emp_active(target), "sob EMP")
	check(is_equal_approx(session.dispersion_rad(target, wdef), before * 1.5), "dispersão +50%")
	var shield := target.combat.shield
	session.submit(cmd(session, GameCommand.PASS))  # fecha a rodada sob EMP
	check_eq(target.combat.shield, shield, "sem recarga de escudo sob EMP")
	# Saves preservam o efeito.
	var restored := SnapshotCodec.decode(CanonicalJson.decode_floats(JSON.parse_string(CanonicalJson.stringify(SnapshotCodec.encode(s, catalog)))), ValidationResult.new())
	check_eq(restored.get_planet(target.entity_id).combat.emp_until_round, target.combat.emp_until_round, "save guarda o EMP")


func test_electromagnetic_drains_shield_twice_and_seismic_cannot_kill() -> void:
	var session := new_session(3)
	var s := session.state
	var p := s.planets[1]
	p.combat.shield = 30
	p.combat.core = 100
	p.structures.clear()
	var res := CombatRules.resolve_planet_impact(catalog, s, p, 14, &"electromagnetic", 0, 0, 0, 0)
	check_eq(int(res["shield"]), 28, "14 de EM drenam 28 de escudo")
	check_eq(p.combat.core, 100, "núcleo intacto")
	p.combat.shield = 0
	p.combat.core = 10
	CombatRules.resolve_planet_impact(catalog, s, p, 45, &"seismic", 0, 0, 0, 0)
	check_eq(p.combat.core, 1, "carga sísmica sozinha não zera o núcleo")
	p.combat.core = 100
	CombatRules.resolve_planet_impact(catalog, s, p, 40, &"seismic", 0, 0, 0, 0)
	check_eq(p.combat.core, 80, "sísmico: metade ao núcleo")


func test_core_piercer_bypasses_shield_and_ammo_changes_speed_and_dispersion() -> void:
	var session := new_session(3)
	var s := session.state
	var p := s.planets[1]
	p.combat.shield = 60
	p.combat.core = 200
	p.structures.clear()
	var piercer := catalog.weapon(&"weapon.core_piercer")
	CombatRules.resolve_planet_impact(catalog, s, p, piercer.base_damage, piercer.damage_type, piercer.shield_bypass_pct, 0, 0, 0)
	check_eq(p.combat.core, 182, "30% de 60 atravessa o escudo")
	var me := s.planets[0]
	var cannon := catalog.weapon(&"weapon.kinetic_cannon")
	var fast := session._make_projectile(me.entity_id, cannon, 0.0, 1.0, &"", &"a", &"", catalog.ammo(&"ammo.kinetic.high_velocity"))
	var normal := session._make_projectile(me.entity_id, cannon, 0.0, 1.0, &"", &"b")
	var vp := s.planet_velocity(me.entity_id, s.simulation_tick)
	check(is_equal_approx((fast.velocity_uw_s - vp).length(), (normal.velocity_uw_s - vp).length() * 1.25), "alta velocidade: +25%")
	check(fast.damage < normal.damage, "e menos dano")
	var cal := session.dispersion_rad(me, cannon, catalog.ammo(&"ammo.kinetic.calibrated"))
	check(is_equal_approx(cal, session.dispersion_rad(me, cannon) * 0.4), "calibrada: −60% de dispersão")


func test_ai_planner_matches_synchronous_decision() -> void:
	for seed in [21, 22]:
		var a := new_session(seed, BOTH_ARMED)
		var b := new_session(seed, BOTH_ARMED)
		run_ai_turns(a, 6)
		run_ai_turns(b, 6)
		var pid := a.state.active_participant().entity_id
		var sync := SimpleAI.decide(a, pid)
		var planner := AIPlanner.new(b, pid)
		var steps := 0
		while not planner.step(1500):
			steps += 1
		check_eq(planner.result["command_type"], sync["command_type"], "mesmo tipo de comando (seed %d)" % seed)
		check_eq(var_to_str(planner.result["payload"]), var_to_str(sync["payload"]), "mesmo payload (seed %d, %d fatias)" % [seed, steps])
		check(SimpleAI._cache == null and not SimpleAI._prefetch, "cache desligado depois do planejamento")


func test_ai_climbs_weapon_ladder_in_free_combat() -> void:
	var session := new_session(23, BOTH_ARMED, &"scenario.duel.two_planets", {"mode_id": "mode.free_combat"})
	run_ai_turns(session, 60)
	var used := {}
	for e in session.state.event_log:
		if e.event_type == &"projectile.spawned":
			used[StringName(e.payload["weapon_definition_id"])] = true
	check(used.size() >= 2, "a IA usa mais de uma arma (%s)" % str(used.keys()))
