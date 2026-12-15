class_name SimpleAI
extends RefCounted
## IA local baseada em regras + utilidade. Usa somente consultas públicas da sessão
## (mesma prévia de trajetória do jogador) e emite comandos pelo mesmo validador.
## Determinística: sem RNG, desempates por ordem fixa de prioridade.

const OPENING_ROUNDS: int = 3
const PRIORITY: Array[StringName] = [GameCommand.FIRE, GameCommand.REPAIR, GameCommand.BUILD, GameCommand.LAUNCH_SHIP,
	GameCommand.RECYCLE, GameCommand.RESEARCH, GameCommand.PASS]
## Nunca escolhida pela IA: SURRENDER. RECYCLE apenas para limpar destroços.


class Candidate:
	var command_type: StringName
	var payload: Dictionary
	var utility: float
	var reason: String

	func _init(t: StringName, p: Dictionary, u: float, r: String) -> void:
		command_type = t
		payload = p
		utility = u
		reason = r


## Máximo de armas avaliadas por decisão (custo de CPU da busca de mira em Android/web).
const MAX_WEAPONS_EVALUATED: int = 2
## Máximo de planetas inimigos avaliados por arma quando há vários adversários.
const MAX_ENEMIES_EVALUATED: int = 2


## Adversários ativos ordenados por prioridade: distância atual × integridade do núcleo
## (mais perto e mais avariado primeiro); desempate estável pela ordem da partida.
static func rank_enemies(session: MatchSession, participant_id: StringName) -> Array[ParticipantState]:
	var state := session.state
	var home := state.home_planet(participant_id)
	var here := state.planet_position(home.entity_id, state.simulation_tick)
	var scored := []
	for e in state.enemies_of(participant_id):
		var p := state.get_planet(e.home_planet_id)
		var d := here.distance_to(state.planet_position(p.entity_id, state.simulation_tick))
		var frac := float(p.combat.core) / float(maxi(p.combat.core_max, 1))
		scored.append([d * (0.55 + 0.45 * frac), e.turn_order_index, e])
	scored.sort_custom(func(x, y): return x[0] < y[0] if x[0] != y[0] else x[1] < y[1])
	var out: Array[ParticipantState] = []
	for row in scored:
		out.append(row[2])
	return out


## Retorna {"command_type", "payload", "reason", "candidates": [...]} para o participante ativo.
## Preferências de construção/pesquisa vêm do arquétipo (ai_build_bias/ai_research_bias);
## a IA nunca recebe recursos ou informação extra.
static func decide(session: MatchSession, participant_id: StringName) -> Dictionary:
	var state := session.state
	var catalog := session.catalog
	var me := state.get_participant(participant_id)
	var profile := catalog.ai_profile(me.ai_profile_id)
	var planet := state.get_planet(me.home_planet_id)
	var archetype := catalog.faction(state.archetype_id_of_planet(planet.entity_id))
	# Com vários adversários, prioriza o mais próximo e mais avariado (só dados públicos).
	var enemies := rank_enemies(session, participant_id)
	var enemy_part: ParticipantState = enemies[0] if not enemies.is_empty() else state.opponent_of(participant_id)
	var enemy := state.get_planet(enemy_part.home_planet_id)
	var enemy_planets: Array[StringName] = []
	for e in enemies.slice(0, MAX_ENEMIES_EVALUATED):
		enemy_planets.append(e.home_planet_id)
	if enemy_planets.is_empty():
		enemy_planets.append(enemy.entity_id)
	var energy := planet.wallet.get_balance(EconomyRules.ENERGY)
	var metal := planet.wallet.get_balance(EconomyRules.METAL)
	var under_pressure := planet.combat.last_damaged_round >= state.round_number - 2
	var candidates: Array[Candidate] = []
	var mode := session.mode
	var control_mode := mode != null and mode.victory_kind == MatchModeDefinition.VICTORY_CONTROL
	var points_mode := mode != null and mode.victory_kind == MatchModeDefinition.VICTORY_POINTS
	# Percepção (IA_E_FACOES Fase 0): ameaças em voo previstas com o mesmo horizonte do jogador.
	var threats := assess_threats(session, participant_id)
	var interceptable_threats := 0
	for t in threats:
		if bool(t["interceptable"]):
			interceptable_threats += 1
	me.ai_state["threats"] = threats.size()
	me.ai_state["last_round"] = state.round_number

	candidates.append(Candidate.new(GameCommand.PASS, {}, 1.0, "sem ação melhor"))

	# --- Disparo: avalia as armas prontas de maior dano com o mesmo simulador do jogador.
	var weapons := state.weapons_of_planet(planet.entity_id).filter(
		func(w: WeaponState) -> bool: return state.round_number >= w.ready_round)
	weapons.sort_custom(func(a: WeaponState, b: WeaponState) -> bool:
		var da := catalog.weapon(a.definition_id).salvo_damage()
		var db := catalog.weapon(b.definition_id).salvo_damage()
		return da > db if da != db else String(a.entity_id) < String(b.entity_id))
	var has_weapon := not state.weapons_of_planet(planet.entity_id).is_empty()
	var truce := state.diplomacy.truce_active(state.round_number)
	# Alvo secundário: posto inimigo no planetoide (controle) ou o mais valioso (pontos).
	var outpost_target: MinorBodyState = null
	if control_mode or points_mode:
		for b in state.minor_bodies:
			if not b.is_claimed() or b.owner_participant_id == participant_id:
				continue
			if outpost_target == null or (b.kind == MinorBodyDefinition.KIND_PLANETOID and outpost_target.kind != MinorBodyDefinition.KIND_PLANETOID):
				outpost_target = b
	for wi in (0 if truce else mini(weapons.size(), MAX_WEAPONS_EVALUATED)):
		var weapon: WeaponState = weapons[wi]
		var wdef := catalog.weapon(weapon.definition_id)
		var ammo_id := choose_ammo(session, weapon, enemy)
		var targets: Array[StringName] = enemy_planets.duplicate()
		if outpost_target != null and wi == 0:
			targets.append(outpost_target.entity_id)
		for target_id in targets:
			var aim := find_best_shot(session, planet.entity_id, target_id, profile, weapon.entity_id, ammo_id)
			if aim.is_empty():
				continue
			var dmg_factor := float(wdef.base_damage) / 25.0
			var u := 0.0
			var why := ""
			var is_outpost := not enemy_planets.has(target_id)
			var target_planet := state.get_planet(target_id)
			if aim["hit"]:
				u = profile.weight_fire_hit * (0.75 + 0.25 * dmg_factor) + (15.0 if target_planet != null and target_planet.combat.shield == 0 else 0.0)
				if target_planet != null and target_id != enemy.entity_id:
					u -= 3.0  # alvo secundário: leve preferência pelo prioritário
				if is_outpost:
					u *= 1.25 if control_mode and outpost_target.control_streak >= mode.control_rounds_to_win - 3 else 0.8
				why = ("%s: trajetória confirmada até o alvo, %.1fs" if aim["confirmed"] else "%s: estimativa de acerto em %.1fs") % [wdef.definition_id, aim["flight_s"]]
			else:
				u = profile.weight_fire_near_miss * maxf(0.0, 1.0 - float(aim["miss_uw"]) / 300.0)
				why = "%s: melhor tiro passa a %.0f UW do alvo" % [wdef.definition_id, aim["miss_uw"]]
			if is_outpost:
				why += " (posto em %s)" % outpost_target.definition_id
			var payload := {"weapon_instance_id": String(weapon.entity_id), "origin_entity_id": String(planet.entity_id),
				"angle_rad": aim["angle"], "power": aim["power"], "target_hint_id": String(target_id)}
			if not String(ammo_id).is_empty():
				payload["ammo_id"] = String(ammo_id)
			candidates.append(Candidate.new(GameCommand.FIRE, payload, u, why))

	# --- Reparo.
	var core_frac := float(planet.combat.core) / float(planet.combat.core_max)
	if core_frac < profile.repair_core_threshold:
		candidates.append(Candidate.new(GameCommand.REPAIR, {"planet_id": String(planet.entity_id)},
			profile.weight_repair * (1.2 - core_frac), "núcleo em %d%%" % int(core_frac * 100.0)))

	# --- Reparo de estruturas danificadas (armas e produção primeiro).
	for st in planet.structures:
		if st.is_destroyed() or not st.is_complete() or st.integrity >= st.integrity_max:
			continue
		var sdef := catalog.structure(st.definition_id)
		var missing := 1.0 - float(st.integrity) / float(st.integrity_max)
		var w := profile.weight_repair * 0.45 * missing * (1.4 if sdef.is_weapon() else 1.0)
		candidates.append(Candidate.new(GameCommand.REPAIR, {"planet_id": String(planet.entity_id), "structure_id": String(st.entity_id)},
			w, "reparar %s (%d%%)" % [sdef.definition_id, int((1.0 - missing) * 100.0)]))
	# --- Limpar destroços quando faltar espaço.
	if planet.free_slot_index() < 0:
		for st in planet.structures:
			if st.is_destroyed():
				candidates.append(Candidate.new(GameCommand.RECYCLE, {"planet_id": String(planet.entity_id), "structure_id": String(st.entity_id)},
					profile.weight_build * 0.9, "limpar destroços no slot %d" % st.slot_index))
				break
	# --- Naves: extrator para o melhor corpo livre; sonda sobre o adversário sem defesa.
	if planet.has_structure(&"structure.orbital_dock"):
		var best_body: MinorBodyState = null
		var best_value := 0.0
		for b in state.minor_bodies:
			if b.is_claimed():
				continue
			var bdef := catalog.minor_body(b.definition_id)
			var value := float(bdef.yield_per_round) + float(bdef.control_points_per_round) * (4.0 if control_mode else 1.0)
			var eta := session.ship_eta(planet.entity_id, &"ship.extractor", b.entity_id)
			value /= float(eta + 1)
			if value > best_value:
				best_value = value
				best_body = b
		if best_body != null:
			var w := 0.9 + best_value * 0.4
			if control_mode and best_body.kind == MinorBodyDefinition.KIND_PLANETOID:
				w += 1.2
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.extractor", "target_body_id": String(best_body.entity_id)},
				profile.weight_build * w, "extrator para %s" % best_body.definition_id))
		if me.intel_until_round < state.round_number and EconomyRules.intercept_charges_for(catalog, enemy) == 0:
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.probe", "target_body_id": String(enemy.entity_id)},
				profile.weight_research * 0.5, "sonda de reconhecimento"))

	# --- Construção: viés do arquétipo + necessidades da situação.
	var slot := planet.free_slot_index()
	if slot >= 0:
		var order: Array[StringName] = []
		if archetype != null:
			for sid in archetype.ai_build_bias:
				order.append(StringName(sid))
		for sid in [&"structure.weapon.kinetic_battery", &"structure.basic_mine", &"structure.basic_reactor", &"structure.basic_laboratory"]:
			if not order.has(sid):
				order.append(sid)
		# Ameaça interceptável sem defesa: antiaéreo; corpos disputáveis: doca orbital.
		if interceptable_threats > 0 and not order.has(&"structure.point_defense"):
			order.push_front(&"structure.point_defense")
		if not state.minor_bodies.is_empty() and not order.has(&"structure.orbital_dock"):
			order.insert(mini(2, order.size()), &"structure.orbital_dock")
		var rank := 0
		for sid in order:
			var sdef := catalog.structure(sid)
			rank += 1
			if sdef == null:
				continue
			var costs := EconomyRules.structure_costs(catalog, state, planet, sdef)
			if energy - int(costs.get(EconomyRules.ENERGY, 0)) < profile.energy_reserve and not (sdef.is_weapon() and not has_weapon):
				continue
			var w := 1.0 - 0.07 * float(rank - 1)
			var why := "construir %s" % sid
			if sdef.is_weapon():
				if not has_weapon:
					w = 3.0
					why = "sem arma instalada: construir %s" % sid
				elif state.weapons_of_planet(planet.entity_id).size() >= 2:
					w *= 0.3
			elif planet.count_structure(sid) > 0:
				w *= 0.35  # diversificar antes de repetir
			if sid == &"structure.basic_reactor" and energy < 25:
				w += 0.3
			if sid == &"structure.basic_mine" and metal < 40:
				w += 0.3
			if sdef.category == StructureDefinition.CATEGORY_DEFENSE and under_pressure:
				w += 0.3
			if sdef.is_interceptor() and interceptable_threats > 0:
				w += 0.8
			if sid == &"structure.orbital_dock" and (control_mode or points_mode):
				w += 0.9
			if sdef.category == StructureDefinition.CATEGORY_RESEARCH and state.round_number > 15:
				w *= 0.3
			# Abertura: nas primeiras rodadas, sem pressão, investir rende mais que um disparo isolado.
			if state.round_number <= OPENING_ROUNDS and not under_pressure:
				w *= 3.0
				why += " (abertura)"
			candidates.append(Candidate.new(GameCommand.BUILD, {"planet_id": String(planet.entity_id),
				"structure_definition_id": String(sid), "slot_id": slot}, profile.weight_build * w, why))

	# --- Pesquisa: ordem do arquétipo; sob pressão, defesa primeiro.
	if String(planet.research.active_technology_id).is_empty():
		var techs: Array[StringName] = []
		if archetype != null:
			for tid in archetype.ai_research_bias:
				techs.append(StringName(tid))
		for tid in catalog.ids_of(TechnologyDefinition):
			if not techs.has(tid):
				techs.append(tid)
		var bonus := 1.0
		for tid in techs:
			if planet.research.has_completed(tid):
				continue
			var tdef := catalog.technology(tid)
			var u := profile.weight_research * bonus
			if under_pressure and tdef.branch == &"defense":
				u += 6.0
			candidates.append(Candidate.new(GameCommand.RESEARCH, {"planet_id": String(planet.entity_id),
				"technology_id": String(tid)}, u, "pesquisar %s" % tid))
			bonus *= 0.9

	# Filtra pelo validador oficial e escolhe a maior utilidade; desempate por prioridade.
	var best: Candidate = null
	var diag := []
	for c in candidates:
		var cmd := GameCommand.create(state, participant_id, c.command_type, c.payload, &"ai_probe")
		var code := session.check_command(cmd)
		diag.append({"type": String(c.command_type), "utility": c.utility, "valid": code == &"", "code": String(code), "reason": c.reason})
		if code != &"":
			continue
		if best == null or c.utility > best.utility or (is_equal_approx(c.utility, best.utility) and PRIORITY.find(c.command_type) < PRIORITY.find(best.command_type)):
			best = c
	me.ai_state["last_decision"] = String(best.command_type)
	return {"command_type": best.command_type, "payload": best.payload, "reason": best.reason, "candidates": diag}


## Ação livre antes da ação principal (diplomacia). Retorna {} se nada a fazer.
## Aceita trégua quando está em desvantagem clara ou desarmada; propõe quando perde muito.
static func decide_free(session: MatchSession, participant_id: StringName) -> Dictionary:
	var state := session.state
	if state.is_multi():
		return {}  # trégua bilateral só existe no duelo
	var d := state.diplomacy
	var me := state.get_participant(participant_id)
	var mine := state.get_planet(me.home_planet_id).combat
	var theirs := state.get_planet(state.opponent_of(participant_id).home_planet_id).combat
	var my_frac := float(mine.core) / float(mine.core_max)
	var their_frac := float(theirs.core) / float(theirs.core_max)
	var unarmed := state.weapons_of_planet(me.home_planet_id).is_empty()
	if d.has_pending() and d.pending_from != participant_id:
		var accept := unarmed or my_frac < their_frac - 0.15
		return {"command_type": GameCommand.DIPLO_RESPOND, "payload": {"accept": accept},
			"reason": "aceitar trégua: desvantagem" if accept else "recusar trégua: vantagem ou equilíbrio"}
	var propose := GameCommand.create(state, participant_id, GameCommand.DIPLO_PROPOSE, {"kind": "truce"}, &"ai_probe")
	if my_frac < 0.35 and their_frac > my_frac + 0.25 and session.check_command(propose) == &"":
		return {"command_type": GameCommand.DIPLO_PROPOSE, "payload": {"kind": "truce"}, "reason": "propor trégua para reconstruir"}
	return {}


## Ameaças: projéteis inimigos que, dentro do horizonte de prévia do próprio planeta, atingem
## o planeta (a IA vê o que o jogador vê: posições e velocidades públicas).
static func assess_threats(session: MatchSession, participant_id: StringName) -> Array:
	var state := session.state
	var me := state.get_participant(participant_id)
	var out := []
	var horizon := session.preview_horizon(me.home_planet_id) * 2
	for proj in state.projectiles:
		if proj.owner_participant_id == participant_id:
			continue
		var traj := session.simulator.simulate(proj, state.simulation_tick, me.home_planet_id, 4, horizon)
		if traj.outcome == TrajectoryResult.Outcome.HIT and traj.hit_body_id == me.home_planet_id:
			out.append({"projectile_id": String(proj.entity_id), "ticks": traj.flight_ticks, "interceptable": proj.interceptable,
				"damage": proj.damage})
	return out


## Munição pelo perfil (vale para qualquer arma e munição do catálogo): a que mais ignora o escudo
## contra escudo alto; a de estilhaços/explosiva contra planeta sem escudo e com muitas estruturas.
static func choose_ammo(session: MatchSession, weapon: WeaponState, enemy: PlanetState) -> StringName:
	var avail := session.available_ammo(weapon.entity_id)
	if avail.is_empty():
		return &""
	var planet := session.state.get_planet(weapon.planet_id)
	var wdef := session.catalog.weapon(weapon.definition_id)
	var best := &""
	var best_score := 0
	for aid in avail:
		var a := session.catalog.ammo(aid)
		var score := 0
		if a.shield_bypass_pct > 0 and enemy.combat.shield >= wdef.salvo_damage():
			score = 2 + a.shield_bypass_pct
		elif enemy.combat.shield == 0 and enemy.operational_structures().size() >= 4 \
				and (a.splash_pct > 0 or a.damage_type_override == &"explosive"):
			score = 1 + maxi(a.splash_pct, 25)
		if score > best_score and planet.wallet.can_afford(session.fire_costs(planet.entity_id, weapon.entity_id, aid)):
			best = aid
			best_score = score
	return best


## Busca limitada de ângulo/potência contra qualquer corpo. Retorna {} se não houver arma.
static func find_best_shot(session: MatchSession, planet_id: StringName, target_id: StringName, profile: AIProfileDefinition,
		weapon_id: StringName = &"", ammo_id: StringName = &"") -> Dictionary:
	if session.state.weapons_of_planet(planet_id).is_empty():
		return {}
	var state := session.state
	var origin := state.planet_position(planet_id, state.simulation_tick)
	var target := state.body_position(target_id, state.simulation_tick)
	var base_angle := (target - origin).angle()
	var best := {}
	var best_score := -INF
	var a_n := profile.aim_angle_samples
	var p_n := profile.aim_power_samples
	var angle_step := TAU / float(a_n)
	var power_step := 1.0 / float(p_n)
	var center_angle := base_angle
	var center_power := 0.5
	var candidates := []
	for i in a_n:
		for j in p_n:
			candidates.append([base_angle + angle_step * float(i), power_step * (float(j) + 0.5)])
	for pass_i in profile.aim_refine_passes + 1:
		for cand in candidates:
			var angle: float = wrapf(cand[0], -PI, PI)
			var power: float = clampf(cand[1], 0.0, 1.0)
			var traj := session.preview_fire(planet_id, angle, power, target_id, false, weapon_id, ammo_id)
			var score := 0.0
			var hit := traj.outcome == TrajectoryResult.Outcome.HIT and traj.hit_body_id == target_id
			var miss := 0.0
			var eta := traj.flight_ticks
			if hit:
				score = 10000.0 - float(traj.flight_ticks)
			elif traj.outcome == TrajectoryResult.Outcome.HIT:
				score = -100000.0 if traj.hit_body_id == planet_id else -50000.0
				miss = INF
			elif traj.outcome == TrajectoryResult.Outcome.HORIZON:
				# Além do horizonte a IA só estima (linha reta + órbita pública do alvo), como o jogador.
				var est := estimate_beyond_horizon(session, traj, target_id, profile.estimate_with_star_gravity)
				miss = est[0]
				eta = traj.flight_ticks + int(est[1])
				score = (5000.0 - float(eta)) if miss <= 0.0 else -miss
			else:
				miss = traj.closest_target_distance_uw
				score = -miss - 1000.0
			if score > best_score:
				best_score = score
				best = {"angle": angle, "power": power, "hit": hit or (traj.outcome == TrajectoryResult.Outcome.HORIZON and miss <= 0.0),
					"confirmed": hit, "flight_s": SimConstants.ticks_to_seconds(float(eta)), "miss_uw": maxf(miss, 0.0)}
				center_angle = angle
				center_power = power
		# Refinamento em grade 3x3 ao redor do melhor.
		angle_step *= 0.4
		power_step *= 0.4
		candidates = []
		for di in [-1, 0, 1]:
			for dj in [-1, 0, 1]:
				if di == 0 and dj == 0:
					continue
				candidates.append([center_angle + angle_step * di, center_power + power_step * dj])
	return best


## Estimativa após o horizonte, só com dados públicos: continua o voo sob a gravidade da estrela
## (ou em linha reta, na dificuldade mais baixa) e compara com a posição orbital futura do alvo.
## Retorna [distância à superfície (<=0 = provável acerto), ticks adicionais].
static func estimate_beyond_horizon(session: MatchSession, traj: TrajectoryResult, target_id: StringName,
		star_gravity: bool = true) -> Array:
	const STEP := 4
	const MAX_TICKS := 900
	var state := session.state
	var p := traj.impact_position
	var v := traj.impact_velocity
	var t0 := traj.end_tick + 1
	var radius := state.body_radius(target_id)
	var gm := session.scenario.gravitational_constant * state.star.mass_um if star_gravity else 0.0
	var star_pos := state.star.position_uw
	var dt := SimConstants.ticks_to_seconds(float(STEP))
	var best := INF
	var best_k := 0
	var k := 0
	while k <= MAX_TICKS:
		var d := p.distance_to(state.body_position(target_id, t0 + k)) - radius
		if d < best:
			best = d
			best_k = k
		if d <= 0.0:
			break
		var rel := p - star_pos
		var r := rel.length()
		if r <= state.star.radius_uw:
			break
		# Euler semi-implícito: barato e suficiente para uma estimativa.
		v -= rel * (gm / (r * r * r)) * dt
		p += v * dt
		k += STEP
	return [best, best_k]
