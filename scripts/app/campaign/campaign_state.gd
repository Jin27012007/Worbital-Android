class_name CampaignState
extends RefCounted
## Progresso persistente da campanha roteirizada (CAMPANHA §4–§6, P0/P1):
## missões concluídas, resultados, consequências acumuladas (com teto anti-snowball)
## e histórico. Gravado em JSON separado do save de partida.

const FORMAT_VERSION: int = 1
const DEFAULT_PATH: String = "user://campaign.json"

var campaign_id: StringName
var completed: Dictionary = {}   # mission_id -> {"outcome", "reason", "round", "secondary", "archetype"}
var attempts: Dictionary = {}    # mission_id -> int
var bonus_metal: int = 0
var bonus_crystal: int = 0
var bonus_techs: Array[String] = []
var history: Array = []          # [{"mission", "outcome", "round", "summary"}]
## Missão em andamento (permite reconhecer a partida ao continuar de um save).
var active_mission_id: StringName = &""
var active_archetype_id: StringName = &""


static func create(campaign: CampaignDefinition) -> CampaignState:
	var s := CampaignState.new()
	s.campaign_id = campaign.definition_id
	return s


func is_completed(mission_id: StringName) -> bool:
	return completed.has(String(mission_id)) and completed[String(mission_id)]["outcome"] == "victory"


## Liberada quando todos os pré-requisitos foram vencidos e nenhuma outra escolha do mesmo
## grupo foi vencida (ramificação exclusiva).
func is_unlocked(mission: MissionDefinition, catalog: ContentCatalog = null) -> bool:
	for req in mission.requires_mission_ids:
		if not is_completed(StringName(req)):
			return false
	return catalog == null or choice_taken_instead(mission, catalog) == null


## Outra missão do mesmo grupo de escolha já vencida (null = escolha em aberto).
func choice_taken_instead(mission: MissionDefinition, catalog: ContentCatalog) -> MissionDefinition:
	if String(mission.branch_group).is_empty():
		return null
	for mid in catalog.campaign(campaign_id).mission_ids:
		var other := catalog.mission(StringName(mid))
		if other.definition_id != mission.definition_id and other.branch_group == mission.branch_group and is_completed(other.definition_id):
			return other
	return null


## Final alcançado: a missão de final vencida (null = ainda sem final).
func ending_mission(catalog: ContentCatalog) -> MissionDefinition:
	for mid in catalog.campaign(campaign_id).mission_ids:
		var m := catalog.mission(StringName(mid))
		if not String(m.ending_key).is_empty() and is_completed(m.definition_id):
			return m
	return null


## Epílogo do final alcançado (ou o epílogo geral da campanha).
func epilogue_key(catalog: ContentCatalog) -> StringName:
	var m := ending_mission(catalog)
	return m.ending_key if m != null else catalog.campaign(campaign_id).epilogue_key


func available_missions(catalog: ContentCatalog) -> Array[MissionDefinition]:
	var out: Array[MissionDefinition] = []
	var c := catalog.campaign(campaign_id)
	for mid in c.mission_ids:
		var m := catalog.mission(StringName(mid))
		if is_unlocked(m, catalog) and not is_completed(m.definition_id) and ending_mission(catalog) == null:
			out.append(m)
	return out


## Campanha concluída: todas as missões obrigatórias vencidas.
func is_finished(catalog: ContentCatalog) -> bool:
	if ending_mission(catalog) != null:
		return true
	var c := catalog.campaign(campaign_id)
	for mid in c.mission_ids:
		if not String(catalog.mission(StringName(mid)).ending_key).is_empty():
			return false  # campanha com finais alternativos: termina ao vencer um deles
	for mid in c.mission_ids:
		var m := catalog.mission(StringName(mid))
		if not String(m.ending_key).is_empty() or not String(m.branch_group).is_empty():
			continue  # finais e escolhas: basta um
		if not m.optional and not is_completed(m.definition_id):
			return false
	return true


func allowed_archetypes(catalog: ContentCatalog, mission: MissionDefinition) -> Array[StringName]:
	var out: Array[StringName] = []
	if mission.allowed_player_archetypes.is_empty():
		return catalog.archetype_ids()
	for a in mission.allowed_player_archetypes:
		out.append(StringName(a))
	return out


## Opções de partida para MatchSession.new_match (inclui consequências acumuladas).
func match_options(mission: MissionDefinition) -> Dictionary:
	var o := {"mode_id": String(mission.mode_id), "ai_profile_id": String(mission.ai_profile_id),
		"bonus_metal": bonus_metal, "bonus_crystal": bonus_crystal, "bonus_techs": bonus_techs.duplicate()}
	if mission.arena_seed >= 0:
		o["arena_seed"] = mission.arena_seed
	return o


## {ordem: arquétipo} a partir dos papéis do cenário-base.
static func match_archetypes(catalog: ContentCatalog, mission: MissionDefinition, player_archetype: StringName) -> Dictionary:
	var out := {}
	var order := 0
	for setup in catalog.scenario(mission.scenario_id).planet_setups():
		out[order] = player_archetype if setup.participant_kind == ParticipantState.KIND_HUMAN else mission.ai_archetype_id
		order += 1
	return out


func begin(mission: MissionDefinition, player_archetype: StringName) -> void:
	active_mission_id = mission.definition_id
	active_archetype_id = player_archetype
	attempts[String(mission.definition_id)] = int(attempts.get(String(mission.definition_id), 0)) + 1


## A partida em `state` é a missão ativa? (mesmo cenário e seed).
func matches_active(catalog: ContentCatalog, state: MatchState) -> bool:
	if String(active_mission_id).is_empty():
		return false
	var m := catalog.mission(active_mission_id)
	return m != null and m.scenario_id == state.scenario_id and m.match_seed == state.root_seed and m.mode_id == state.mode_id


## Registra o resultado da missão ativa e aplica consequências na vitória.
## Retorna o relatório pós-missão.
func record_result(catalog: ContentCatalog, state: MatchState) -> Dictionary:
	var mission := catalog.mission(active_mission_id)
	var campaign := catalog.campaign(campaign_id)
	var human := _human(state)
	var won := state.result != null and state.result.winner_participant_id == human.entity_id
	var secondary := 0
	for oid in state.objectives_done:
		if state.objectives_done[oid] == String(human.entity_id):
			secondary += 1
	var report := {"mission": String(mission.definition_id), "outcome": "victory" if won else "defeat",
		"reason": String(state.result.reason) if state.result != null else "", "round": state.round_number,
		"secondary": secondary, "score": human.score_total(), "rewards": []}
	var key := String(mission.definition_id)
	var previous: Dictionary = completed.get(key, {})
	if won and previous.get("outcome", "") != "victory":
		var add_metal := mission.reward_starting_metal + mission.reward_metal_per_secondary * secondary
		var gained_metal := mini(bonus_metal + add_metal, campaign.max_bonus_metal) - bonus_metal
		var gained_crystal := mini(bonus_crystal + mission.reward_starting_crystal, campaign.max_bonus_crystal) - bonus_crystal
		bonus_metal += gained_metal
		bonus_crystal += gained_crystal
		if gained_metal > 0:
			report["rewards"].append({"kind": "metal", "amount": gained_metal})
		if gained_crystal > 0:
			report["rewards"].append({"kind": "crystal", "amount": gained_crystal})
		if add_metal > gained_metal or mission.reward_starting_crystal > gained_crystal:
			report["rewards"].append({"kind": "capped"})
		if not String(mission.reward_technology_id).is_empty() and not bonus_techs.has(String(mission.reward_technology_id)):
			bonus_techs.append(String(mission.reward_technology_id))
			report["rewards"].append({"kind": "technology", "id": String(mission.reward_technology_id)})
	if won or previous.get("outcome", "") != "victory":
		completed[key] = {"outcome": report["outcome"], "reason": report["reason"], "round": report["round"],
			"secondary": secondary, "archetype": String(active_archetype_id)}
	history.append({"mission": key, "outcome": report["outcome"], "round": report["round"], "secondary": secondary})
	active_mission_id = &""
	active_archetype_id = &""
	return report


static func _human(state: MatchState) -> ParticipantState:
	for p in state.participants:
		if not p.is_ai():
			return p
	return state.participants[0]


# ---------------------------------------------------------------- Persistência

func to_dict() -> Dictionary:
	return {"format_version": FORMAT_VERSION, "campaign_id": String(campaign_id), "completed": completed.duplicate(true),
		"attempts": attempts.duplicate(), "bonus_metal": bonus_metal, "bonus_crystal": bonus_crystal,
		"bonus_techs": bonus_techs.duplicate(), "history": history.duplicate(true),
		"active_mission_id": String(active_mission_id), "active_archetype_id": String(active_archetype_id)}


## Retorna null se o documento for inválido ou referenciar conteúdo inexistente.
static func from_dict(d: Dictionary, catalog: ContentCatalog) -> CampaignState:
	if int(d.get("format_version", 0)) != FORMAT_VERSION:
		return null
	var s := CampaignState.new()
	s.campaign_id = StringName(str(d.get("campaign_id", "")))
	var c := catalog.campaign(s.campaign_id)
	if c == null:
		return null
	for k in (d.get("completed", {}) as Dictionary):
		if catalog.mission(StringName(k)) == null:
			return null
		var e: Dictionary = (d["completed"][k] as Dictionary).duplicate(true)
		e["round"] = int(e.get("round", 0))
		e["secondary"] = int(e.get("secondary", 0))
		s.completed[k] = e
	for k in (d.get("attempts", {}) as Dictionary):
		s.attempts[k] = int(d["attempts"][k])
	s.bonus_metal = clampi(int(d.get("bonus_metal", 0)), 0, c.max_bonus_metal)
	s.bonus_crystal = clampi(int(d.get("bonus_crystal", 0)), 0, c.max_bonus_crystal)
	for t in d.get("bonus_techs", []):
		if catalog.technology(StringName(t)) == null:
			return null
		s.bonus_techs.append(String(t))
	for h in d.get("history", []):
		var e: Dictionary = (h as Dictionary).duplicate(true)
		e["round"] = int(e.get("round", 0))
		e["secondary"] = int(e.get("secondary", 0))
		s.history.append(e)
	s.active_mission_id = StringName(str(d.get("active_mission_id", "")))
	if not String(s.active_mission_id).is_empty() and catalog.mission(s.active_mission_id) == null:
		s.active_mission_id = &""
	s.active_archetype_id = StringName(str(d.get("active_archetype_id", "")))
	return s


func save(path: String = DEFAULT_PATH) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(to_dict(), "\t", true))
	f.close()
	return DirAccess.rename_absolute(tmp, path) == OK


static func load_or_create(catalog: ContentCatalog, campaign_id: StringName, path: String = DEFAULT_PATH) -> CampaignState:
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			var s := from_dict(parsed, catalog)
			if s != null and s.campaign_id == campaign_id:
				return s
	return create(catalog.campaign(campaign_id))
