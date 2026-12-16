extends TestCase
## Campanha P0/P1: desbloqueio por pré-requisitos, consequências com teto, persistência.

const CAMPAIGN: StringName = &"campaign.kharon_frontier"


func _play_mission(cs: CampaignState, mid: StringName, win: bool) -> Dictionary:
	var m := catalog.mission(mid)
	var arch := cs.allowed_archetypes(catalog, m)[0]
	cs.begin(m, arch)
	var session := MatchSession.new_match(catalog, m.scenario_id, m.match_seed, CampaignState.match_archetypes(catalog, m, arch), cs.match_options(m))
	check(cs.matches_active(catalog, session.state), "partida reconhecida como missão ativa")
	var s := session.state
	var human := CampaignState._human(s)
	var r := MatchResult.new()
	r.outcome = MatchResult.OUTCOME_VICTORY
	r.reason = MatchResult.REASON_CORE_DESTROYED
	r.winner_participant_id = human.entity_id if win else s.opponent_of(human.entity_id).entity_id
	s.result = r
	return cs.record_result(catalog, s)


func test_missions_unlock_in_order() -> void:
	var cs := CampaignState.create(catalog.campaign(CAMPAIGN))
	var ids := cs.available_missions(catalog).map(func(m): return m.definition_id)
	check_eq(ids, [&"mission.m01_first_contact"], "só a primeira missão liberada")
	var rep := _play_mission(cs, &"mission.m01_first_contact", false)
	check_eq(rep["outcome"], "defeat", "derrota registrada")
	check(not cs.is_completed(&"mission.m01_first_contact"), "derrota não conclui")
	check_eq(cs.bonus_metal, 0, "derrota não dá recompensa")
	_play_mission(cs, &"mission.m01_first_contact", true)
	check_eq(cs.bonus_metal, 15, "recompensa da m01")
	check_eq(int(cs.attempts["mission.m01_first_contact"]), 2, "tentativas contadas")
	ids = cs.available_missions(catalog).map(func(m): return m.definition_id)
	check_eq(ids, [&"mission.m02_iron_belt"], "m02 liberada")
	_play_mission(cs, &"mission.m02_iron_belt", true)
	ids = cs.available_missions(catalog).map(func(m): return m.definition_id)
	check(ids.has(&"mission.m03_sentinel_moon") and ids.has(&"mission.m04_storm_season"), "ramos m03/m04 liberados")
	_play_mission(cs, &"mission.m03_sentinel_moon", true)
	check(cs.bonus_techs.has("technology.defense.shield_harmonics_1"), "tecnologia concedida")
	check(not cs.is_finished(catalog), "campanha ainda não terminou")
	var ids5 := cs.available_missions(catalog).map(func(m): return m.definition_id)
	check(ids5.has(&"mission.m05_wandering_planetoid") and ids5.has(&"mission.m06_crystal_route"), "escolha entre as duas rotas finais")
	_play_mission(cs, &"mission.m05_wandering_planetoid", true)
	check(cs.is_finished(catalog), "missão opcional não é exigida")
	check_eq(cs.ending_mission(catalog).definition_id, &"mission.m05_wandering_planetoid", "final da conquista")
	check(not cs.is_unlocked(catalog.mission(&"mission.m06_crystal_route"), catalog), "rota não escolhida fica fechada")
	check(cs.available_missions(catalog).is_empty(), "nada mais a jogar depois do final")


func test_alternate_ending_by_economic_route() -> void:
	var cs := CampaignState.create(catalog.campaign(CAMPAIGN))
	for mid in [&"mission.m01_first_contact", &"mission.m02_iron_belt", &"mission.m03_sentinel_moon", &"mission.m06_crystal_route"]:
		_play_mission(cs, mid, true)
	check(cs.is_finished(catalog), "final alternativo encerra a campanha")
	check_eq(cs.epilogue_key(catalog), &"content.mission.m06.ending", "epílogo do comércio")
	check(cs.choice_taken_instead(catalog.mission(&"mission.m05_wandering_planetoid"), catalog) != null, "planetoide virou caminho não escolhido")


func test_campaign_graph_validation_rejects_cycles_and_lonely_choices() -> void:
	var c := CampaignDefinition.new()
	c.definition_id = &"campaign.test"
	c.name_key = &"x"
	c.description_key = &"x"
	c.mission_ids = PackedStringArray(["mission.m02_iron_belt"])  # exige m01, fora da campanha
	var r := ValidationResult.new()
	c._validate_graph(r, catalog, "c")
	check(not r.is_valid(), "pré-requisito fora da campanha é erro")
	var r2 := ValidationResult.new()
	c.mission_ids = PackedStringArray(["mission.m01_first_contact", "mission.m02_iron_belt", "mission.m03_sentinel_moon", "mission.m05_wandering_planetoid"])
	c._validate_graph(r2, catalog, "c")
	check(not r2.is_valid(), "grupo de escolha com uma só opção é erro")
	var r3 := ValidationResult.new()
	catalog.campaign(CAMPAIGN).validate_definition(r3, catalog)
	check(r3.is_valid(), "campanha real válida: " + r3.describe())


func test_bonuses_apply_to_next_match_and_are_capped() -> void:
	var cs := CampaignState.create(catalog.campaign(CAMPAIGN))
	cs.bonus_metal = 58
	cs.bonus_techs.append("technology.defense.shield_harmonics_1")
	var rep := _play_mission(cs, &"mission.m01_first_contact", true)
	check_eq(cs.bonus_metal, 60, "teto de Metal da campanha")
	var capped := false
	for rw in rep["rewards"]:
		capped = capped or rw["kind"] == "capped"
	check(capped, "relatório indica teto")
	var m := catalog.mission(&"mission.m02_iron_belt")
	var arch := cs.allowed_archetypes(catalog, m)[0]
	var plain := MatchSession.new_match(catalog, m.scenario_id, m.match_seed, CampaignState.match_archetypes(catalog, m, arch), {"mode_id": String(m.mode_id)})
	var boosted := MatchSession.new_match(catalog, m.scenario_id, m.match_seed, CampaignState.match_archetypes(catalog, m, arch), cs.match_options(m))
	var hp := boosted.state.home_planet(CampaignState._human(boosted.state).entity_id)
	var pp := plain.state.home_planet(CampaignState._human(plain.state).entity_id)
	check_eq(hp.wallet.get_balance(EconomyRules.METAL) - pp.wallet.get_balance(EconomyRules.METAL), 60, "bônus de Metal aplicado")
	check(hp.research.has_completed(&"technology.defense.shield_harmonics_1"), "tecnologia de campanha concluída no início")
	check_eq(boosted.state.mode_id, &"mode.duel.points", "modo da missão")


func test_campaign_roundtrip_and_rejects_unknown_content() -> void:
	var cs := CampaignState.create(catalog.campaign(CAMPAIGN))
	_play_mission(cs, &"mission.m01_first_contact", true)
	cs.begin(catalog.mission(&"mission.m02_iron_belt"), &"faction.archetype.industrial")
	var text := JSON.stringify(cs.to_dict())
	var back := CampaignState.from_dict(JSON.parse_string(text), catalog)
	check(back != null, "carregado")
	if back != null:
		check_eq(JSON.stringify(back.to_dict()), text, "ida e volta idênticas")
		check_eq(back.active_mission_id, &"mission.m02_iron_belt", "missão ativa preservada")
	var bad := cs.to_dict()
	bad["completed"]["mission.unknown"] = {"outcome": "victory"}
	check(CampaignState.from_dict(bad, catalog) == null, "missão desconhecida rejeitada")
	var path := "user://test_campaign.json"
	check(cs.save(path), "gravado")
	var loaded := CampaignState.load_or_create(catalog, CAMPAIGN, path)
	check(loaded.is_completed(&"mission.m01_first_contact"), "carregado do disco")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
