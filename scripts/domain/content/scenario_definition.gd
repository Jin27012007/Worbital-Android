class_name ScenarioDefinition
extends ContentDefinition
## Cenário e parâmetros de balanceamento centralizados (provisórios, a calibrar em testes).

@export_group("Física")
@export var star_definition_id: StringName
@export var gravitational_constant: float = 1.0
@export var region_radius_uw: float = 1400.0
@export var turn_physics_ticks: int = 120
@export var initial_phase_jitter_rad: float = 0.0
## Horizonte da prévia de mira (igual para jogador e IA). 0 = trajetória completa.
@export var preview_horizon_ticks: int = 150

@export_group("Partida")
@export var max_rounds: int = 40
@export var planets: Array[Resource] = []
## Luas, asteroides e planetoides (ScenarioBodySetup).
@export var minor_bodies: Array[Resource] = []

@export_group("Economia")
@export var starting_energy: int = 30
@export var starting_metal: int = 60
@export var starting_science_data: int = 0
@export var starting_crystal: int = 0
@export var base_energy_per_round: int = 15
@export var base_metal_per_round: int = 5
@export var storage_capacity: int = 200

@export_group("Eventos dinâmicos")
@export var event_definition_ids: PackedStringArray = PackedStringArray()
@export var event_first_round: int = 3
@export var event_min_gap_rounds: int = 4
@export var event_chance_pct: int = 40

@export_group("Defesa")
@export var core_max: int = 100
@export var shield_max: int = 40
@export var shield_recharge_per_round: int = 10
@export var shield_recharge_energy_cost: int = 5
@export var repair_amount: int = 20
@export var repair_metal_cost: int = 25
@export var repair_energy_cost: int = 10
@export var repair_cooldown_rounds: int = 3

const PARTICIPANT_KINDS: Array[StringName] = [&"human", &"local_ai", &"neutral"]
const KIND_NEUTRAL: StringName = &"neutral"
## Limites da partida customizada (todos contra todos): participantes e planetas no total.
const MAX_PARTICIPANTS: int = 11
const MAX_PLANETS: int = 16


func expected_namespace() -> String:
	return "scenario"


func turn_seconds() -> float:
	return float(turn_physics_ticks) / float(SimConstants.TICKS_PER_SECOND)


func body_setups() -> Array[ScenarioBodySetup]:
	var out: Array[ScenarioBodySetup] = []
	for b in minor_bodies:
		out.append(b as ScenarioBodySetup)
	return out


func planet_setups() -> Array[ScenarioPlanetSetup]:
	var out: Array[ScenarioPlanetSetup] = []
	for p in planets:
		out.append(p as ScenarioPlanetSetup)
	return out


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not c.has_definition_of(star_definition_id, StarDefinition):
		r.add_error(&"ERR_BROKEN_REFERENCE", p + ".star_definition_id", star_definition_id)
	for eid in event_definition_ids:
		if not c.has_definition_of(StringName(eid), DynamicEventDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".event_definition_ids", eid)
	if event_first_round < 1 or event_min_gap_rounds < 1 or event_chance_pct < 0 or event_chance_pct > 100:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".events")
	r.check_positive(gravitational_constant, p + ".gravitational_constant")
	r.check_positive(region_radius_uw, p + ".region_radius_uw")
	r.check_non_negative(initial_phase_jitter_rad, p + ".initial_phase_jitter_rad")
	if turn_physics_ticks <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".turn_physics_ticks", "deve ser inteiro > 0")
	if preview_horizon_ticks < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".preview_horizon_ticks")
	if max_rounds <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".max_rounds")
	var n_part := 0
	for res in planets:
		if res is ScenarioPlanetSetup and (res as ScenarioPlanetSetup).participant_kind != KIND_NEUTRAL:
			n_part += 1
	if n_part < 2 or n_part > MAX_PARTICIPANTS or planets.size() > MAX_PLANETS:
		r.add_error(&"ERR_UNSUPPORTED_SCENARIO", p + ".planets", "de 2 a %d participantes e até %d planetas" % [MAX_PARTICIPANTS, MAX_PLANETS])
	for value in [starting_energy, starting_metal, starting_science_data, starting_crystal, base_energy_per_round,
			base_metal_per_round, shield_recharge_per_round, shield_recharge_energy_cost,
			repair_amount, repair_metal_cost, repair_energy_cost, repair_cooldown_rounds]:
		if int(value) < 0:
			r.add_error(&"ERR_OUT_OF_RANGE", p + ".balance", str(value))
	if storage_capacity <= 0 or core_max <= 0 or shield_max < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".limits")
	var bi := 0
	for res in minor_bodies:
		var bp := "%s.minor_bodies[%d]" % [p, bi]
		bi += 1
		var bs := res as ScenarioBodySetup
		if bs == null:
			r.add_error(&"ERR_WRONG_TYPE", bp)
			continue
		if not c.has_definition_of(bs.body_definition_id, MinorBodyDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", bp + ".body_definition_id", bs.body_definition_id)
		var pi := bs.parent_planet_index()
		if bs.parent != "star" and (pi < 0 or pi >= planets.size()):
			r.add_error(&"ERR_BROKEN_REFERENCE", bp + ".parent", bs.parent)
		r.check_positive(bs.orbit_radius_uw, bp + ".orbit_radius_uw")
		if bs.period_ticks <= 0:
			r.add_error(&"ERR_OUT_OF_RANGE", bp + ".period_ticks")
	var i := 0
	for res in planets:
		var pp := "%s.planets[%d]" % [p, i]
		var setup := res as ScenarioPlanetSetup
		i += 1
		if setup == null:
			r.add_error(&"ERR_WRONG_TYPE", pp)
			continue
		if not c.has_definition_of(setup.planet_definition_id, PlanetDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", pp + ".planet_definition_id", setup.planet_definition_id)
		if setup.participant_kind != KIND_NEUTRAL and not c.has_definition_of(setup.faction_archetype_id, FactionArchetype):
			r.add_error(&"ERR_BROKEN_REFERENCE", pp + ".faction_archetype_id", setup.faction_archetype_id)
		if not PARTICIPANT_KINDS.has(setup.participant_kind):
			r.add_error(&"ERR_UNKNOWN_ENUM", pp + ".participant_kind", setup.participant_kind)
		if setup.participant_kind == &"local_ai" and not c.has_definition_of(setup.ai_profile_id, AIProfileDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", pp + ".ai_profile_id", setup.ai_profile_id)
		r.check_positive(setup.orbit_radius_uw, pp + ".orbit_radius_uw")
		r.check_finite(setup.initial_phase_rad, pp + ".initial_phase_rad")
		if setup.period_ticks <= 0:
			r.add_error(&"ERR_OUT_OF_RANGE", pp + ".period_ticks")
