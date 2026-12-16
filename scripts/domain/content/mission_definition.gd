class_name MissionDefinition
extends ContentDefinition
## Missão orientada a dados (CAMPANHA §4, P0/P1): contexto, briefing, estado inicial,
## objetivo principal (vencer a partida no modo indicado), secundários (objetivos do modo),
## restrições e consequências persistentes concedidas em caso de sucesso.

@export var context_key: StringName
@export var briefing_key: StringName
@export var restrictions_key: StringName
@export var scenario_id: StringName
## >= 0: arena procedural gerada a partir do cenário-base com esta seed.
@export var arena_seed: int = -1
@export var mode_id: StringName = &"mode.duel.classic"
## Arquétipos permitidos ao jogador (vazio = todos).
@export var allowed_player_archetypes: PackedStringArray = PackedStringArray()
@export var ai_archetype_id: StringName
@export var ai_profile_id: StringName = &"ai.profile.standard"
@export var match_seed: int = 1
## Missões que precisam estar concluídas para liberar esta.
@export var requires_mission_ids: PackedStringArray = PackedStringArray()
@export var optional: bool = false
@export_group("Ramificação")
## Missões do mesmo grupo são escolhas exclusivas: vencer uma fecha as outras (CAMPANHA P2).
@export var branch_group: StringName
## Final alternativo: vencer esta missão encerra a campanha com este epílogo.
@export var ending_key: StringName
@export_group("Consequências")
## Bônus permanentes da campanha ao vencer (aplicados nas missões seguintes).
@export var reward_starting_metal: int = 0
@export var reward_starting_crystal: int = 0
@export var reward_technology_id: StringName
## Metal extra por objetivo secundário cumprido nesta missão.
@export var reward_metal_per_secondary: int = 0


func expected_namespace() -> String:
	return "mission"


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not c.has_definition_of(scenario_id, ScenarioDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".scenario_id", scenario_id)
	if not c.has_definition_of(mode_id, MatchModeDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".mode_id", mode_id)
	if not c.has_definition_of(ai_archetype_id, FactionArchetype):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".ai_archetype_id", ai_archetype_id)
	if not c.has_definition_of(ai_profile_id, AIProfileDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".ai_profile_id", ai_profile_id)
	for a in allowed_player_archetypes:
		if not c.has_definition_of(StringName(a), FactionArchetype):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".allowed_player_archetypes", a)
	for m in requires_mission_ids:
		if not c.has_definition_of(StringName(m), MissionDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".requires_mission_ids", m)
	if not String(reward_technology_id).is_empty() and not c.has_definition_of(reward_technology_id, TechnologyDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".reward_technology_id", reward_technology_id)
	if reward_starting_metal < 0 or reward_starting_crystal < 0 or reward_metal_per_secondary < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".rewards")
