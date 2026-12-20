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
## Armas instaladas a partir das quais a IA só troca por uma melhor (slots são escassos).
const MAX_WEAPON_STRUCTURES: int = 3
const COUNTERMEASURES: Array[StringName] = [&"structure.reactive_armor", &"structure.dispersion_field", &"structure.decoy_launcher",
	&"structure.auto_repairer", &"structure.orbital_defense_platform", &"structure.recon_satellite", &"structure.gravity_lens"]
## Valor relativo dos recursos para o comércio (Cristal e Dados são mais escassos).
const TRADE_VALUE: Dictionary = {&"resource.metal": 1.0, &"resource.energy": 1.0, &"resource.crystal": 3.0, &"resource.science_data": 2.0}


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
		# Fúria solar: mata-mata, acabar com o mais avariado vale mais que a distância.
		var w := (0.25 + 0.75 * frac) if state.is_solar_fury() else (0.55 + 0.45 * frac)
		# Incursão: o alvo concentra fogo no planeta errante (desviar ou destruir), e o intruso no alvo.
		if IncursionRules.is_active(state):
			if home.entity_id == IncursionRules.target_planet_id(state) and IncursionRules.is_invader_planet(state, p.entity_id):
				w *= 0.25
			elif IncursionRules.is_invader_planet(state, home.entity_id) and p.entity_id == IncursionRules.target_planet_id(state):
				w *= 0.5
		scored.append([d * w, e.turn_order_index, e])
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
	# Errantes da fenda rumo a este planeta (Incursão ou fenda aleatória): as armas valem pelo
	# empurrão que dão neles, e eles entram primeiro na lista de alvos.
	var rogues := IncursionRules.threats_to(state, planet.entity_id)
	var deflect := not rogues.is_empty()
	var enemy_planets: Array[StringName] = []
	for t in rogues.slice(0, 2):
		enemy_planets.append(StringName(t["planet"]))
	for e in enemies.slice(0, MAX_ENEMIES_EVALUATED):
		if not enemy_planets.has(e.home_planet_id):
			enemy_planets.append(e.home_planet_id)
	if enemy_planets.is_empty():
		enemy_planets.append(enemy.entity_id)
	var energy := planet.wallet.get_balance(EconomyRules.ENERGY)
	var metal := planet.wallet.get_balance(EconomyRules.METAL)
	var crystal := planet.wallet.get_balance(EconomyRules.CRYSTAL)
	var crystal_income := int(EconomyRules.production_for(catalog, state, planet, session.scenario).get(EconomyRules.CRYSTAL, 0))
	var under_pressure := planet.combat.last_damaged_round >= state.round_number - 2
	var candidates: Array[Candidate] = []
	var mode := session.mode
	var control_mode := mode != null and mode.victory_kind == MatchModeDefinition.VICTORY_CONTROL
	var points_mode := mode != null and mode.victory_kind == MatchModeDefinition.VICTORY_POINTS
	# Coalizão da sobrevivência: relógio curto e alvo único; investimento longo (renovação, laboratório extra,
	# pesquisa acima do disparo) só atrasa o cerco.
	var coalition := mode != null and mode.victory_kind == MatchModeDefinition.VICTORY_SURVIVAL and me.is_ai()
	# Fúria solar (relógio estourado): mata-mata. Sem escudo nem reparo, investir não paga mais; atirar paga.
	var fury := state.is_solar_fury()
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
	# Ordem de avaliação: maior salva, descontando foguetes e mísseis quando o inimigo tem antiaéreo.
	var enemy_charges := EconomyRules.intercept_charges_for(catalog, enemy) + session.patrol_count(enemy)
	weapons.sort_custom(func(a: WeaponState, b: WeaponState) -> bool:
		var wa := catalog.weapon(a.definition_id)
		var wb := catalog.weapon(b.definition_id)
		var da := float(wa.salvo_damage()) * (0.6 if wa.interceptable and enemy_charges > 0 else 1.0) * (wa.deflection_strength() if deflect else 1.0)
		var db := float(wb.salvo_damage()) * (0.6 if wb.interceptable and enemy_charges > 0 else 1.0) * (wb.deflection_strength() if deflect else 1.0)
		return da > db if da != db else String(a.entity_id) < String(b.entity_id))
	var has_weapon := not state.weapons_of_planet(planet.entity_id).is_empty()
	var best_owned_damage := 0
	var owned_classes := {}
	for w in state.weapons_of_planet(planet.entity_id):
		best_owned_damage = maxi(best_owned_damage, _expected_damage(catalog.weapon(w.definition_id), enemy_charges > 0, deflect))
		owned_classes[catalog.weapon(w.definition_id).weapon_class] = true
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
			var why_suffix := ""
			var is_outpost := not enemy_planets.has(target_id)
			var target_planet := state.get_planet(target_id)
			if aim["hit"]:
				u = profile.weight_fire_hit * (0.75 + 0.25 * dmg_factor) + (15.0 if target_planet != null and target_planet.combat.shield == 0 else 0.0)
				if target_planet != null and target_id != enemy.entity_id:
					u -= 3.0  # alvo secundário: leve preferência pelo prioritário
				# Antiaéreo/patrulha no alvo derruba foguetes e mísseis: um balístico ou laser certeiro rende mais.
				if wdef.interceptable and target_planet != null \
						and EconomyRules.intercept_charges_for(catalog, target_planet) + session.patrol_count(target_planet) > 0:
					u *= 0.6
					why_suffix = " (alvo com antiaéreo)"
				if is_outpost:
					u *= 1.25 if control_mode and outpost_target.control_streak >= mode.control_rounds_to_win - 3 else 0.8
				why = ("%s: trajetória confirmada até o alvo, %.1fs" if aim["confirmed"] else "%s: estimativa de acerto em %.1fs") % [wdef.definition_id, aim["flight_s"]] + why_suffix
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
	# --- Renovação: com os slots cheios, a pesquisa só vira poder trocando a arma mais fraca (ou o laboratório
	# extra, já no fim da partida) pela arma nova ou pela doca de um casco já pesquisado.
	# (Em duelo há dano quase toda rodada: o critério é a saúde do núcleo, não a pressão.)
	if not coalition and not fury and planet.free_slot_index() < 0 and state.round_number > OPENING_ROUNDS + 4 \
			and float(planet.combat.core) >= 0.5 * float(planet.combat.core_max):
		var renew := _renovation(session, planet, best_owned_damage, owned_classes, profile.energy_reserve, enemy_charges > 0, deflect)
		if not renew.is_empty():
			candidates.append(Candidate.new(GameCommand.RECYCLE, {"planet_id": String(planet.entity_id), "structure_id": String(renew[0])},
				profile.weight_fire_hit * 1.35, "reciclar %s para abrir espaço a %s" % [renew[1], renew[2]]))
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
		# Naves P1: cargueiro para o posto mais rendoso; corveta contra planeta sem defesa; mina no corpo
		# para onde vai uma nave inimiga.
		var best_post: MinorBodyState = null
		for b in state.bodies_owned_by(participant_id):
			if best_post == null or catalog.minor_body(b.definition_id).yield_per_round > catalog.minor_body(best_post.definition_id).yield_per_round:
				best_post = b
		if best_post != null:
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.cargo", "target_body_id": String(best_post.entity_id)},
				profile.weight_build * (0.55 + 0.12 * float(catalog.minor_body(best_post.definition_id).yield_per_round)), "cargueiro para %s" % best_post.definition_id))
		if not truce and EconomyRules.intercept_charges_for(catalog, enemy) == 0:
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.corvette", "target_body_id": String(enemy.entity_id)},
				profile.weight_fire_hit * 1.0, "corveta contra planeta sem antiaéreo"))
		for s in state.ships:
			if s.owner_participant_id == participant_id or state.get_minor_body(s.target_body_id) == null:
				continue
			if not state.enemies_of(participant_id).has(state.get_participant(s.owner_participant_id)):
				continue
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.orbital_mine", "target_body_id": String(s.target_body_id)},
				profile.weight_build * 0.9, "mina no destino de uma nave inimiga"))
			break
		# P2: fragata em cerco contra o inimigo; interceptadores quando há naves hostis vindo ou em cerco.
		if not truce:
			var charges := EconomyRules.intercept_charges_for(catalog, enemy) + session.patrol_count(enemy)
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.frigate", "target_body_id": String(enemy.entity_id)},
				profile.weight_fire_hit * (1.3 if charges <= 1 else 0.8), "fragata em cerco"))
		var hostile_ships := 0
		for s in state.ships:
			if s.target_body_id == planet.entity_id and s.owner_participant_id != participant_id \
					and state.enemies_of(participant_id).has(state.get_participant(s.owner_participant_id)):
				hostile_ships += 1
		if hostile_ships > 0 or interceptable_threats > 0:
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.interceptor", "target_body_id": String(planet.entity_id)},
				profile.weight_fire_hit * (1.3 if hostile_ships > 0 else 0.6), "interceptador em patrulha"))
		if me.intel_until_round < state.round_number and EconomyRules.intercept_charges_for(catalog, enemy) == 0:
			candidates.append(Candidate.new(GameCommand.LAUNCH_SHIP, {"planet_id": String(planet.entity_id),
				"ship_definition_id": "ship.probe", "target_body_id": String(enemy.entity_id)},
				profile.weight_research * 0.5, "sonda de reconhecimento"))

	# --- Construção: viés do arquétipo + necessidades da situação.
	var slot := planet.free_slot_index()
	var pending_upgrade := false  # arma já liberada à espera de recursos: poupar cristal para ela
	if slot >= 0:
		var order: Array[StringName] = []
		if archetype != null:
			for sid in archetype.ai_build_bias:
				order.append(StringName(sid))
		for sid in [&"structure.weapon.kinetic_battery", &"structure.basic_mine", &"structure.basic_reactor", &"structure.basic_laboratory", &"structure.refinery"]:
			if not order.has(sid):
				order.append(sid)
		# Escada de armas: qualquer arma já liberada pela pesquisa entra na lista (as mais fortes primeiro).
		var unlocked := []
		for sid in catalog.ids_of(StructureDefinition):
			var udef := catalog.structure(sid)
			if not udef.is_weapon() or not String(udef.exclusive_archetype_id).is_empty() or order.has(sid):
				continue
			if not String(udef.required_technology_id).is_empty() and not planet.research.has_completed(udef.required_technology_id):
				continue
			unlocked.append([_expected_damage(catalog.weapon(udef.grants_weapon_id), enemy_charges > 0, deflect), String(sid)])
		unlocked.sort_custom(func(x, y): return x[0] > y[0] if x[0] != y[0] else x[1] < y[1])
		for row in unlocked:
			order.append(StringName(row[1]))
		# Contramedidas e unidades orbitais (o validador descarta as ainda bloqueadas).
		for sid in COUNTERMEASURES:
			if not order.has(sid):
				order.append(sid)
		# Ameaça interceptável sem defesa: antiaéreo; corpos disputáveis: doca orbital.
		if interceptable_threats > 0 and not order.has(&"structure.point_defense"):
			order.push_front(&"structure.point_defense")
		if not state.minor_bodies.is_empty() and not order.has(&"structure.orbital_dock"):
			order.insert(mini(2, order.size()), &"structure.orbital_dock")
		# Casco de combate já pesquisado e sem doca: a doca vira prioridade (senão a pesquisa é desperdiçada).
		if not planet.has_structure(&"structure.orbital_dock") and _has_combat_hull(planet):
			order.erase(&"structure.orbital_dock")
			order.insert(mini(1, order.size()), &"structure.orbital_dock")
		var rank := 0
		for sid in order:
			var sdef := catalog.structure(sid)
			rank += 1
			if sdef == null or (fury and not sdef.is_weapon()):
				continue
			var costs := EconomyRules.structure_costs(catalog, state, planet, sdef)
			if energy - int(costs.get(EconomyRules.ENERGY, 0)) < profile.energy_reserve and not (sdef.is_weapon() and not has_weapon):
				continue
			var w := 1.0 - 0.07 * float(rank - 1)
			var why := "construir %s" % sid
			var priority := false  # pesquisa convertida em poder: precisa vencer um disparo comum
			if sdef.is_weapon():
				var owned := state.weapons_of_planet(planet.entity_id).size()
				# Arma nova = mais dano, ou uma classe que ainda não tem (energia, míssil...): diversifica o arsenal.
				var upgrade := planet.count_structure(sid) == 0 \
					and (_expected_damage(catalog.weapon(sdef.grants_weapon_id), enemy_charges > 0, deflect) > best_owned_damage or not owned_classes.has(catalog.weapon(sdef.grants_weapon_id).weapon_class))
				if not has_weapon:
					w = 3.0
					why = "sem arma instalada: construir %s" % sid
				elif upgrade and owned < MAX_WEAPON_STRUCTURES and state.round_number > OPENING_ROUNDS:
					if not String(sdef.required_technology_id).is_empty() and planet.research.has_completed(sdef.required_technology_id):
						pending_upgrade = true
					# Entre duas novas, a de salva maior (senão a recém-reciclada voltaria por ser "classe nova").
					w = 2.5 + 0.1 * float(owned == 1) + 0.006 * float(_expected_damage(catalog.weapon(sdef.grants_weapon_id), enemy_charges > 0, deflect))
					why = "nova arma liberada pela pesquisa: construir %s" % sid
					priority = true
				elif owned >= 2:
					w *= 0.3
			elif planet.count_structure(sid) > 0:
				w *= 0.35  # diversificar antes de repetir
			if sid == &"structure.basic_reactor" and energy < 25:
				w += 0.3
			# Cristal: sem renda, pesquisa e armas avançadas travam; a refinaria (exige mina) destrava.
			if crystal_income <= 0 and crystal < 20 and state.round_number > OPENING_ROUNDS:
				if sid == &"structure.refinery":
					w += 2.2
					why = "refinaria: sem renda de Cristal"
				elif sid == &"structure.basic_mine" and not planet.has_structure(&"structure.basic_mine"):
					w += 1.9
					why = "mina para liberar a refinaria"
			if sid == &"structure.basic_mine" and metal < 40:
				w += 0.3
			if sdef.category == StructureDefinition.CATEGORY_DEFENSE and under_pressure:
				w += 0.3
			if sdef.is_interceptor() and interceptable_threats > 0:
				w += 0.8
			if sid == &"structure.orbital_dock" and (control_mode or points_mode):
				w += 0.9
			if sid == &"structure.orbital_dock" and _has_combat_hull(planet) and state.round_number > OPENING_ROUNDS:
				w += 1.6
				why = "doca para o casco pesquisado"
				priority = true
			if sdef.category == StructureDefinition.CATEGORY_RESEARCH and state.round_number > 15:
				w *= 0.3
			# Progressão: sem laboratório não há Dados nem pesquisa; armado, o primeiro laboratório vem cedo.
			if sid == &"structure.basic_laboratory" and has_weapon and planet.count_structure(sid) == 0 and state.round_number <= 15:
				w += 0.9
				why = "laboratório para pesquisar armas novas"
			# Meio de partida estável: um segundo laboratório dobra os Dados (as árvores tier 3–4 ficam alcançáveis).
			elif not coalition and sid == &"structure.basic_laboratory" and planet.count_structure(sid) == 1 and state.round_number >= 8 \
					and state.round_number <= 22 and core_frac >= 0.55 and not under_pressure:
				w = maxf(w, profile.weight_build * 1.15)
				why = "segundo laboratório"

			# Abertura: nas primeiras rodadas, sem pressão, investir rende mais que um disparo isolado.
			if state.round_number <= OPENING_ROUNDS and not under_pressure:
				w *= 3.0
				why += " (abertura)"
			candidates.append(Candidate.new(GameCommand.BUILD, {"planet_id": String(planet.entity_id),
				"structure_definition_id": String(sid), "slot_id": slot},
				maxf(profile.weight_build * w, profile.weight_fire_hit * 1.15 + profile.weight_build * w * 0.25) if priority else profile.weight_build * w, why))

	# --- Pesquisa: ordem do arquétipo; sob pressão, defesa primeiro.
	if String(planet.research.active_technology_id).is_empty() and not fury:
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
			# Sem projeto ativo, começar um rende por muitas rodadas (o progresso é automático).
			# Em duelo há dano quase toda rodada, então o critério é a saúde do núcleo, não a pressão.
			if state.round_number >= 3 and core_frac >= 0.45 and (not pending_upgrade or tdef.crystal_start_cost == 0):
				u = maxf(u, profile.weight_fire_hit * 1.05 * bonus)
				# Laboratório ocioso acumulando Dados (teto de armazenagem): cada rodada parada é pesquisa perdida,
				# então iniciar o projeto passa a valer mais que um disparo comum.
				var banked := planet.wallet.get_balance(EconomyRules.SCIENCE)
				if banked >= 16 and not coalition:
					u = maxf(u, profile.weight_fire_hit * (1.05 + minf(float(banked) / 80.0, 0.6)) * bonus)
			# Progressão: depois da abertura, tecnologias que liberam uma arma nova valem mais.
			if tdef.effect_kind == &"unlock.structure" and state.round_number > OPENING_ROUNDS:
				var unlock := catalog.structure(tdef.effect_target_id)
				if unlock != null and unlock.is_weapon():
					u *= 1.3
			# Incursão: tecnologias de armas de desvio passam à frente (o prazo é curto), desde o início.
			if deflect and tdef.effect_kind == &"unlock.structure":
				var dunlock := catalog.structure(tdef.effect_target_id)
				if dunlock != null and dunlock.is_weapon() and catalog.weapon(dunlock.grants_weapon_id).deflection_strength() >= 2.5:
					u = maxf(u, profile.weight_fire_hit * 1.2) * 2.0
			# Frota: a partir do meio da partida, cascos novos também abrem opções de ataque/defesa.
			if tdef.effect_kind == &"unlock.ship" and state.round_number > OPENING_ROUNDS + 4:
				u *= 1.2
			candidates.append(Candidate.new(GameCommand.RESEARCH, {"planet_id": String(planet.entity_id),
				"technology_id": String(tid)}, u, "pesquisar %s" % tid))
			bonus *= 0.9

	# Incursão: para o alvo, cada acerto no planeta errante empurra a rota; atirar nele vale mais que tudo.
	if deflect:
		for c in candidates:
			if c.command_type == GameCommand.FIRE and c.utility > 0.0 \
					and IncursionRules.is_rogue_planet(state, StringName(c.payload.get("target_hint_id", ""))):
				c.utility *= 3.0
			# Construir a primeira arma de desvio vale tanto quanto atirar: cada acerto dela empurra 3–5× mais.
			elif c.command_type == GameCommand.BUILD and not c.payload.is_empty():
				var bdef := catalog.structure(StringName(c.payload.get("structure_definition_id", "")))
				if bdef != null and bdef.is_weapon() and planet.count_structure(bdef.definition_id) == 0 \
						and catalog.weapon(bdef.grants_weapon_id).deflection_strength() >= 2.5:
					c.utility *= 3.6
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
	var d := state.diplomacy
	# Comércio: responde à proposta dirigida a ela pelo valor relativo dos recursos.
	if d.has_pending() and d.pending_kind == DiplomacyState.PROPOSAL_TRADE and d.pending_from != participant_id \
			and (String(d.pending_to).is_empty() or d.pending_to == participant_id):
		var t := d.pending_terms
		var wallet := state.home_planet(participant_id).wallet
		var receive := float(TRADE_VALUE.get(StringName(t["give_resource"]), 1.0)) * float(t["give_amount"])
		var pay := float(TRADE_VALUE.get(StringName(t["get_resource"]), 1.0)) * float(t["get_amount"])
		var keeps := wallet.get_balance(StringName(t["get_resource"])) - int(t["get_amount"]) >= 15
		var ok := keeps and receive >= pay * 1.1
		return {"command_type": GameCommand.DIPLO_RESPOND, "payload": {"accept": ok},
			"reason": "aceitar troca vantajosa" if ok else "recusar troca"}
	# Aliança (3+ participantes): aceita de quem não lidera o placar; propõe contra o líder.
	if d.has_pending() and d.pending_kind == DiplomacyState.PROPOSAL_ALLIANCE and d.pending_to == participant_id:
		var proposer := state.get_participant(d.pending_from)
		var leader := _score_leader(state, &"")
		var accept_ally := proposer != null and leader != null and (leader.entity_id != proposer.entity_id or leader.entity_id == participant_id)
		return {"command_type": GameCommand.DIPLO_RESPOND, "payload": {"accept": accept_ally},
			"reason": "aceitar aliança contra o líder" if accept_ally else "recusar aliança com o líder do placar"}
	# Aliado disparou no placar e ainda há outro inimigo: rompe antes que ele vença sozinho.
	for ally_id in d.allies_of(participant_id):
		var ally := state.get_participant(ally_id)
		var me_part := state.get_participant(participant_id)
		if ally != null and not ally.is_eliminated and state.enemies_of(participant_id).size() >= 1 \
				and ally.score_total() > int(me_part.score_total() * 1.35) + 30:
			var brk := {"to_participant_id": String(ally_id)}
			if session.check_command(GameCommand.create(state, participant_id, GameCommand.DIPLO_DECLARE_WAR, brk, &"ai_probe")) == &"":
				return {"command_type": GameCommand.DIPLO_DECLARE_WAR, "payload": brk, "reason": "romper aliança: o aliado virou o líder"}
	if state.is_multi() and not state.ai_coalition and state.round_number >= 4 and d.allies_of(participant_id).is_empty():
		var leader := _score_leader(state, &"")
		var me_score := state.get_participant(participant_id).score_total()
		if leader != null and leader.entity_id != participant_id and leader.score_total() > int(me_score * 1.2) + 15:
			var partner: ParticipantState = null
			for other in state.others_alive(participant_id):
				if other.entity_id == leader.entity_id:
					continue
				if partner == null or other.score_total() > partner.score_total() \
						or (other.score_total() == partner.score_total() and String(other.entity_id) < String(partner.entity_id)):
					partner = other
			if partner != null:
				var ally := {"kind": "alliance", "to_participant_id": String(partner.entity_id)}
				if session.check_command(GameCommand.create(state, participant_id, GameCommand.DIPLO_PROPOSE, ally, &"ai_probe")) == &"":
					return {"command_type": GameCommand.DIPLO_PROPOSE, "payload": ally, "reason": "propor aliança contra o líder"}
	if state.is_multi():
		return {}  # trégua bilateral só existe no duelo
	# Proposta de comércio quando sobra Metal e falta Cristal.
	var mywallet := state.home_planet(participant_id).wallet
	if not ResourceWalletState.UNIFIED and not d.has_pending() and state.round_number >= d.next_trade_round and mywallet.get_balance(EconomyRules.METAL) > 160 \
			and mywallet.get_balance(EconomyRules.CRYSTAL) < 6:
		var trade := {"kind": "trade", "give_resource": String(EconomyRules.METAL), "give_amount": 40,
			"get_resource": String(EconomyRules.CRYSTAL), "get_amount": 10}
		if session.check_command(GameCommand.create(state, participant_id, GameCommand.DIPLO_PROPOSE, trade, &"ai_probe")) == &"":
			return {"command_type": GameCommand.DIPLO_PROPOSE, "payload": trade, "reason": "trocar Metal excedente por Cristal"}
	if not ResourceWalletState.UNIFIED and not d.has_pending() and state.round_number >= d.next_trade_round and mywallet.get_balance(EconomyRules.ENERGY) > 150 \
			and mywallet.get_balance(EconomyRules.CRYSTAL) < 8:
		var etrade := {"kind": "trade", "give_resource": String(EconomyRules.ENERGY), "give_amount": 40,
			"get_resource": String(EconomyRules.CRYSTAL), "get_amount": 10}
		if session.check_command(GameCommand.create(state, participant_id, GameCommand.DIPLO_PROPOSE, etrade, &"ai_probe")) == &"":
			return {"command_type": GameCommand.DIPLO_PROPOSE, "payload": etrade, "reason": "trocar Energia excedente por Cristal"}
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


## Participante vivo de maior pontuação (desempate pelo id), ignorando `skip`.
static func _score_leader(state: MatchState, skip: StringName) -> ParticipantState:
	var best: ParticipantState = null
	for p in state.participants:
		if p.is_eliminated or p.entity_id == skip:
			continue
		if best == null or p.score_total() > best.score_total() or (p.score_total() == best.score_total() and String(p.entity_id) < String(best.entity_id)):
			best = p
	return best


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
## Com um cache ativo (planejamento incremental, ver AIPlanner), devolve o resultado já calculado
## ou, em modo de pré-busca, registra o pedido e devolve {} sem simular.
static func find_best_shot(session: MatchSession, planet_id: StringName, target_id: StringName, profile: AIProfileDefinition,
		weapon_id: StringName = &"", ammo_id: StringName = &"") -> Dictionary:
	if session.state.weapons_of_planet(planet_id).is_empty():
		return {}
	if _cache != null:
		var key := ShotSearch.key_of(session, planet_id, target_id, profile, weapon_id, ammo_id)
		if _cache.has(key):
			return (_cache[key] as Dictionary).duplicate()
		if _prefetch:
			_pending.append([planet_id, target_id, profile, weapon_id, ammo_id])
			return {}
	var search := ShotSearch.new(session, planet_id, target_id, profile, weapon_id, ammo_id)
	while not search.step(1 << 30):
		pass
	if _cache != null:
		_cache[search.key] = search.best.duplicate()
	return search.best


## Cache de buscas de mira do planejamento incremental (null = desligado: chamadas síncronas).
static var _cache = null
static var _prefetch: bool = false
static var _pending: Array = []


## Busca de mira retomável: avalia candidatos aos poucos (step) e chega exatamente ao mesmo
## resultado da busca síncrona, qualquer que seja o orçamento por quadro.
class ShotSearch:
	extends RefCounted
	var session: MatchSession
	var planet_id: StringName
	var target_id: StringName
	var profile: AIProfileDefinition
	var weapon_id: StringName
	var ammo_id: StringName
	var key: String
	var best := {}
	var best_score := -INF
	var angle_step: float
	var power_step: float
	var center_angle: float
	var center_power := 0.5
	var candidates := []
	var pass_i := 0
	var cand_i := 0
	var done := false

	static func key_of(s: MatchSession, pid: StringName, tid: StringName, prof: AIProfileDefinition, wid: StringName, aid: StringName) -> String:
		return "%d|%d|%d|%s|%s|%s|%s|%s" % [s.get_instance_id(), s.state.turn_number, s.state.simulation_tick, pid, tid,
			prof.definition_id, wid, aid]

	func _init(s: MatchSession, pid: StringName, tid: StringName, prof: AIProfileDefinition, wid: StringName, aid: StringName) -> void:
		session = s
		planet_id = pid
		target_id = tid
		profile = prof
		weapon_id = wid
		ammo_id = aid
		key = key_of(s, pid, tid, prof, wid, aid)
		var state := s.state
		var origin := state.planet_position(pid, state.simulation_tick)
		var target := state.body_position(tid, state.simulation_tick)
		var base_angle := (target - origin).angle()
		angle_step = TAU / float(prof.aim_angle_samples)
		power_step = 1.0 / float(prof.aim_power_samples)
		center_angle = base_angle
		for i in prof.aim_angle_samples:
			for j in prof.aim_power_samples:
				candidates.append([base_angle + angle_step * float(i), power_step * (float(j) + 0.5)])

	## Avalia até max_evals candidatos. Retorna true quando a busca terminou.
	func step(max_evals: int) -> bool:
		var evals := 0
		while not done and evals < max_evals:
			if cand_i >= candidates.size():
				_next_pass()
				continue
			_evaluate(candidates[cand_i])
			cand_i += 1
			evals += 1
		return done

	func _next_pass() -> void:
		pass_i += 1
		if pass_i > profile.aim_refine_passes:
			done = true
			return
		# Refinamento em grade 3x3 ao redor do melhor.
		angle_step *= 0.4
		power_step *= 0.4
		candidates = []
		cand_i = 0
		for di in [-1, 0, 1]:
			for dj in [-1, 0, 1]:
				if di == 0 and dj == 0:
					continue
				candidates.append([center_angle + angle_step * di, center_power + power_step * dj])

	func _evaluate(cand: Array) -> void:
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
			var est := SimpleAI.estimate_beyond_horizon(session, traj, target_id, profile.estimate_with_star_gravity)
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


## Já tem pesquisado um casco que precisa de doca orbital (corveta, fragata, interceptador).
static func _has_combat_hull(planet: PlanetState) -> bool:
	for tid in [&"technology.industry.corvette_hull_1", &"technology.industry.frigate_hull_1", &"technology.defense.interceptor_wing_1"]:
		if planet.research.has_completed(tid):
			return true
	return false


## Troca que vale a pena com os slots cheios: [id da estrutura a reciclar, o que ela é, o que entra no lugar],
## ou vazio. Só propõe quando a substituta já está liberada e paga, para não abrir um buraco à toa.
static func _renovation(session: MatchSession, planet: PlanetState, best_owned_damage: int, owned_classes: Dictionary, reserve: int, enemy_aa: bool = false, deflect: bool = false) -> Array:
	var catalog := session.catalog
	var state := session.state
	var want: StringName = &""
	var want_damage := 0
	for sid in catalog.ids_of(StructureDefinition):
		var udef := catalog.structure(sid)
		if not udef.is_weapon() or planet.count_structure(sid) > 0:
			continue
		if not String(udef.exclusive_archetype_id).is_empty() or String(udef.required_technology_id).is_empty() \
				or not planet.research.has_completed(udef.required_technology_id):
			continue
		var wdef := catalog.weapon(udef.grants_weapon_id)
		if _expected_damage(wdef, enemy_aa, deflect) <= best_owned_damage and owned_classes.has(wdef.weapon_class):
			continue
		if not _buildable_now(session, planet, udef, reserve):
			continue
		if _expected_damage(wdef, enemy_aa, deflect) > want_damage:
			want = sid
			want_damage = _expected_damage(wdef, enemy_aa, deflect)
	if want == &"" and not planet.has_structure(&"structure.orbital_dock") and _has_combat_hull(planet):
		var dock := catalog.structure(&"structure.orbital_dock")
		if dock != null and _buildable_now(session, planet, dock, reserve):
			want = &"structure.orbital_dock"
	# Sem renda de Cristal e com mina: a refinaria destrava pesquisa e armas avançadas.
	var crystal_starved := want == &"" and not planet.has_structure(&"structure.refinery") and planet.has_structure(&"structure.basic_mine") \
			and int(EconomyRules.production_for(catalog, state, planet, session.scenario).get(EconomyRules.CRYSTAL, 0)) <= 0 \
			and planet.wallet.get_balance(EconomyRules.CRYSTAL) < 10
	if crystal_starved:
		var refinery := catalog.structure(&"structure.refinery")
		if refinery != null and _buildable_now(session, planet, refinery, reserve):
			want = &"structure.refinery"
	if want == &"":
		return []
	# Vítima: laboratório extra depois da rodada 20 (ou para a refinaria); um reator sobrando, se a Energia
	# está no teto; senão a arma de menor salva (com ao menos 2 armas).
	var victim: StructureState = null
	if want == &"structure.refinery" and planet.wallet.get_balance(EconomyRules.ENERGY) >= 150:
		for st in planet.structures:
			if st.definition_id == &"structure.basic_reactor" and st.is_complete() and not st.is_destroyed():
				victim = st
	if victim == null and (state.round_number > 20 or want == &"structure.refinery") \
			and planet.count_structure(&"structure.basic_laboratory") > 1:
		for st in planet.structures:
			if st.definition_id == &"structure.basic_laboratory" and st.is_complete() and not st.is_destroyed():
				victim = st
	if victim == null and state.weapons_of_planet(planet.entity_id).size() >= 2:
		var worst := 1 << 30
		for w in state.weapons_of_planet(planet.entity_id):
			var st := planet.get_structure(w.structure_id)
			if st == null or not st.is_complete() or not catalog.structure(st.definition_id).recyclable:
				continue
			var dmg := _expected_damage(catalog.weapon(w.definition_id), enemy_aa, deflect)
			if want.begins_with("structure.weapon.") and dmg * 5 > want_damage * 4:
				continue  # a nova precisa ser ao menos 25% mais forte que a substituída
			if dmg < worst:
				worst = dmg
				victim = st
	if victim == null or not catalog.structure(victim.definition_id).recyclable:
		return []
	return [victim.entity_id, String(victim.definition_id), String(want)]


## A substituta passaria no validador assim que houver slot (requisitos, limite, custo e reserva de Energia
## da IA): sem isso a troca vira um laço de reciclar e reconstruir a mesma arma.
static func _buildable_now(session: MatchSession, planet: PlanetState, sdef: StructureDefinition, reserve: int) -> bool:
	var catalog := session.catalog
	var state := session.state
	if EconomyRules.build_block_reason(catalog, state, planet, sdef) != &"":
		return false
	var costs := EconomyRules.structure_costs(catalog, state, planet, sdef)
	if not planet.wallet.can_afford(costs):
		return false
	return planet.wallet.get_balance(EconomyRules.ENERGY) - int(costs.get(EconomyRules.ENERGY, 0)) >= reserve


## Dano esperado de uma salva para comparar armas: a dispersão maior erra mais (morteiro de 34 com 3° rende
## menos que o canhão de 25 com 1°), então trocar uma pela outra não seria progresso.
## Contra antiaéreo, foguetes e mísseis (interceptáveis) rendem 60%: o enxame deixa de parecer a melhor arma.
## Na Incursão, como alvo (`deflect`), vale o empurrão no planeta errante: dano × fator de desvio.
static func _expected_damage(wdef: WeaponDefinition, enemy_aa: bool = false, deflect: bool = false) -> int:
	var d := float(wdef.salvo_damage()) / (0.75 + 0.25 * wdef.dispersion_deg)
	if enemy_aa and wdef.interceptable:
		d *= 0.6
	if deflect:
		d *= wdef.deflection_strength()
	return int(round(d))
