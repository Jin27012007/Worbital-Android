extends Node
## Autoload de ciclo de vida da aplicação: catálogo de conteúdo, navegação e sessão atual.
## A sessão é criada/destruída explicitamente; módulos de domínio não são autoloads.

const MANIFEST_PATH: String = "res://data/catalogs/content_manifest.tres"
const DEFAULT_SCENARIO: StringName = &"scenario.duel.two_planets"
const MENU_SCENE: String = "res://scenes/menus/main_menu.tscn"
const MATCH_SCENE: String = "res://scenes/match/match.tscn"
const ARCHETYPE_SCENE: String = "res://scenes/menus/archetype_select.tscn"
const CAMPAIGN_SCENE: String = "res://scenes/menus/campaign_menu.tscn"
const DEFAULT_CAMPAIGN: StringName = &"campaign.kharon_frontier"
## Mapas da escaramuça (o procedural usa a seed informada).
const SKIRMISH_SCENARIOS: Array[StringName] = [&"scenario.duel.two_planets", &"scenario.duel.belt", &"scenario.duel.storm", &"scenario.arena.procedural"]
const PROCEDURAL_SCENARIO: StringName = &"scenario.arena.procedural"

var catalog: ContentCatalog
var catalog_issues: ValidationResult
var session: MatchSession = null
var last_message: String = ""
var campaign: CampaignState = null
## A sessão atual é uma missão da campanha.
var campaign_session: bool = false
## Missão escolhida no menu da campanha (a tela de arquétipo vira briefing).
var pending_mission: MissionDefinition = null


func _ready() -> void:
	catalog = ContentCatalog.new()
	catalog_issues = catalog.load_manifest(MANIFEST_PATH)
	if not catalog_issues.is_valid():
		push_error("Conteúdo inválido:\n" + catalog_issues.describe())


func is_content_valid() -> bool:
	return catalog_issues != null and catalog_issues.is_valid()


## `player_archetype`/`ai_archetype` vazios = padrão do cenário; `ai_archetype` "random" = sorteio pela seed.
## `options`: mode_id, arena_seed, ai_profile_id (escaramuça).
func start_new_match(root_seed: int = -1, player_archetype: StringName = &"", ai_archetype: StringName = &"",
		scenario_id: StringName = DEFAULT_SCENARIO, options: Dictionary = {}) -> void:
	if root_seed < 0:
		root_seed = int(Time.get_unix_time_from_system()) % 1000000
	if scenario_id == PROCEDURAL_SCENARIO and int(options.get("arena_seed", -1)) < 0:
		options["arena_seed"] = root_seed
	campaign_session = false
	pending_mission = null
	var choice := archetype_choice(root_seed, player_archetype, ai_archetype, scenario_id, int(options.get("participants", 2)))
	session = MatchSession.new_match(catalog, scenario_id, root_seed, choice, options)
	get_tree().change_scene_to_file(MATCH_SCENE)


## Monta {ordem: arquétipo}. O sorteio da IA é determinístico pela seed (reproduzível).
## Com vários adversários (`participants` > 2), "random" sorteia um arquétipo para cada IA;
## um arquétipo escolhido vale para todas.
func archetype_choice(root_seed: int, player_archetype: StringName, ai_archetype: StringName,
		scenario_id: StringName = DEFAULT_SCENARIO, participants: int = 2) -> Dictionary:
	var out := {}
	var scenario := catalog.scenario(scenario_id)
	var order := 0
	var ids := catalog.archetype_ids()
	for setup in scenario.planet_setups():
		if setup.participant_kind == ParticipantState.KIND_HUMAN and not String(player_archetype).is_empty():
			out[order] = player_archetype
		elif setup.participant_kind == ParticipantState.KIND_LOCAL_AI and not String(ai_archetype).is_empty():
			out[order] = ids[posmod(hash("ai_archetype:%d" % root_seed), ids.size())] if ai_archetype == &"random" else ai_archetype
		order += 1
	for extra in range(2, participants):
		if String(ai_archetype).is_empty():
			break
		out[extra] = ids[posmod(hash("ai_archetype:%d:%d" % [root_seed, extra]), ids.size())] if ai_archetype == &"random" else ai_archetype
	return out


func go_to_archetype_select() -> void:
	pending_mission = null
	get_tree().change_scene_to_file(ARCHETYPE_SCENE)


# ---------------------------------------------------------------- Campanha

func get_campaign() -> CampaignState:
	if campaign == null:
		campaign = CampaignState.load_or_create(catalog, DEFAULT_CAMPAIGN)
	return campaign


func go_to_campaign() -> void:
	pending_mission = null
	get_tree().change_scene_to_file(CAMPAIGN_SCENE)


## Abre o briefing da missão (tela de arquétipo restrita às doutrinas permitidas).
func open_mission_briefing(mission: MissionDefinition) -> void:
	pending_mission = mission
	get_tree().change_scene_to_file(ARCHETYPE_SCENE)


func start_mission(mission: MissionDefinition, player_archetype: StringName) -> void:
	var c := get_campaign()
	c.begin(mission, player_archetype)
	c.save()
	session = MatchSession.new_match(catalog, mission.scenario_id, mission.match_seed,
		CampaignState.match_archetypes(catalog, mission, player_archetype), c.match_options(mission))
	campaign_session = true
	pending_mission = null
	get_tree().change_scene_to_file(MATCH_SCENE)


func active_mission() -> MissionDefinition:
	if not campaign_session:
		return null
	return catalog.mission(get_campaign().active_mission_id)


## Registra o resultado da missão ativa (uma vez); retorna o relatório ou {}.
func record_campaign_result(s: MatchSession) -> Dictionary:
	if not campaign_session or s == null or not s.state.is_finished():
		return {}
	var c := get_campaign()
	if not c.matches_active(catalog, s.state):
		return {}
	var report := c.record_result(catalog, s.state)
	c.save()
	return report


func reset_campaign() -> void:
	campaign = CampaignState.create(catalog.campaign(DEFAULT_CAMPAIGN))
	campaign.save()


func continue_match() -> bool:
	var outcome := SaveService.load_session(catalog)
	if not outcome.ok():
		last_message = "Não foi possível carregar: " + ", ".join(outcome.issues.error_codes())
		return false
	session = outcome.session
	campaign_session = get_campaign().matches_active(catalog, session.state)
	last_message = "Save principal inválido; backup carregado." if outcome.used_backup else ""
	get_tree().change_scene_to_file(MATCH_SCENE)
	return true


func save_current() -> ValidationResult:
	if session == null:
		var r := ValidationResult.new()
		r.add_error(&"ERR_NO_SESSION", "session")
		return r
	return SaveService.save(session)


func go_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
