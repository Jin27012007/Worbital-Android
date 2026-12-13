class_name SimpleAI
extends RefCounted
## IA local baseada em regras + utilidade. Usa somente consultas públicas da sessão
## (mesma prévia de trajetória do jogador) e emite comandos pelo mesmo validador.
## Determinística: sem RNG, desempates por ordem fixa de prioridade.

const PRIORITY: Array[StringName] = [GameCommand.FIRE, GameCommand.REPAIR, GameCommand.BUILD, GameCommand.RESEARCH, GameCommand.PASS]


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


## Retorna {"command_type", "payload", "reason", "candidates": [...]} para o participante ativo.
static func decide(session: MatchSession, participant_id: StringName) -> Dictionary:
	var state := session.state
	var catalog := session.catalog
	var scenario := session.scenario
	var me := state.get_participant(participant_id)
	var profile := catalog.ai_profile(me.ai_profile_id)
	var planet := state.get_planet(me.home_planet_id)
	var enemy_part := state.opponent_of(participant_id)
	var enemy := state.get_planet(enemy_part.home_planet_id)
	var energy := planet.wallet.get_balance(EconomyRules.ENERGY)
	var metal := planet.wallet.get_balance(EconomyRules.METAL)
	var candidates: Array[Candidate] = []

	candidates.append(Candidate.new(GameCommand.PASS, {}, 1.0, "sem ação melhor"))

	# --- Disparo: busca em grade + refinamento com o mesmo simulador do jogador.
	var weapon := state.weapon_of_planet(planet.entity_id)
	var aim := find_best_shot(session, planet.entity_id, enemy.entity_id, profile)
	if not aim.is_empty():
		var u := 0.0
		var why := ""
		if aim["hit"]:
			u = profile.weight_fire_hit + (15.0 if enemy.combat.shield == 0 else 0.0)
			why = ("trajetória confirmada até o alvo, %.1fs" if aim["confirmed"] else "estimativa de acerto em %.1fs") % aim["flight_s"]
		else:
			u = profile.weight_fire_near_miss * maxf(0.0, 1.0 - float(aim["miss_uw"]) / 300.0)
			why = "melhor tiro passa a %.0f UW do alvo" % aim["miss_uw"]
		candidates.append(Candidate.new(GameCommand.FIRE, {
			"weapon_instance_id": String(weapon.entity_id), "origin_entity_id": String(planet.entity_id),
			"angle_rad": aim["angle"], "power": aim["power"]}, u, why))

	# --- Reparo.
	var core_frac := float(planet.combat.core) / float(planet.combat.core_max)
	if core_frac < profile.repair_core_threshold:
		candidates.append(Candidate.new(GameCommand.REPAIR, {"planet_id": String(planet.entity_id)},
			profile.weight_repair * (1.0 - core_frac), "núcleo em %d%%" % int(core_frac * 100.0)))

	# --- Construção.
	var slot := planet.free_slot_index()
	if slot >= 0:
		var reserve := profile.energy_reserve
		var options := [
			[&"structure.basic_reactor", 1.0 if energy < 25 else 0.6],
			[&"structure.basic_mine", 1.0 if metal < 40 else 0.5],
			[&"structure.basic_laboratory", 0.8 if state.round_number <= 15 else 0.2],
		]
		for opt in options:
			var sid: StringName = opt[0]
			if planet.has_structure(sid):
				continue
			var sdef := catalog.structure(sid)
			if energy - sdef.energy_cost < reserve:
				continue
			candidates.append(Candidate.new(GameCommand.BUILD, {"planet_id": String(planet.entity_id),
				"structure_definition_id": String(sid), "slot_id": slot},
				profile.weight_build * float(opt[1]), "construir %s" % sid))

	# --- Pesquisa: proteção se estamos sob pressão, artilharia caso contrário.
	if String(planet.research.active_technology_id).is_empty():
		var under_pressure := planet.combat.last_damaged_round >= state.round_number - 2
		var techs := [&"technology.defense.shield_harmonics_1", &"technology.ballistics.kinetic_artillery_1"]
		if not under_pressure:
			techs.reverse()
		var bonus := 1.0
		for tid in techs:
			candidates.append(Candidate.new(GameCommand.RESEARCH, {"planet_id": String(planet.entity_id),
				"technology_id": String(tid)}, profile.weight_research * bonus, "pesquisar %s" % tid))
			bonus = 0.8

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
	return {"command_type": best.command_type, "payload": best.payload, "reason": best.reason, "candidates": diag}


## Busca limitada de ângulo/potência. Retorna {} se não houver arma.
static func find_best_shot(session: MatchSession, planet_id: StringName, target_id: StringName, profile: AIProfileDefinition) -> Dictionary:
	var state := session.state
	var origin := state.planet_position(planet_id, state.simulation_tick)
	var target := state.planet_position(target_id, state.simulation_tick)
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
			var traj := session.preview_fire(planet_id, angle, power, target_id)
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
				var est := estimate_beyond_horizon(session, traj, target_id)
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


## Estimativa grosseira após o horizonte: extrapola em linha reta e compara com a posição orbital
## futura do alvo. Retorna [distância à superfície (<=0 = provável acerto), ticks adicionais].
static func estimate_beyond_horizon(session: MatchSession, traj: TrajectoryResult, target_id: StringName) -> Array:
	var p := traj.impact_position
	var v := traj.impact_velocity
	var t0 := traj.end_tick + 1
	var radius := session.state.get_planet(target_id).radius_uw
	var best := INF
	var best_k := 0
	var k := 0
	while k <= 360:
		var tp := session.state.planet_position(target_id, t0 + k)
		var d := (p + v * SimConstants.ticks_to_seconds(float(k))).distance_to(tp) - radius
		if d < best:
			best = d
			best_k = k
		k += 6
	return [best, best_k]
