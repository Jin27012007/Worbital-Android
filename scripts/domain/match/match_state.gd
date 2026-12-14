class_name MatchState
extends RefCounted
## Estado autoritativo completo da partida. Alterado somente pela MatchSession.

enum Phase {
	INITIALIZING, TURN_START, AWAITING_COMMAND, VALIDATING_COMMAND, COMMITTING_ACTION,
	ADVANCING_TIME, RESOLVING_STEP_EVENTS, CHECKING_TERMINATION, TURN_END, ROUND_UPKEEP,
	MATCH_FINISHED, ERROR_RECOVERY,
}

var match_id: StringName
var scenario_id: StringName
var root_seed: int
var rng_states: Dictionary = {}  # nome do fluxo -> estado (int)
var turn_physics_ticks: int
var simulation_tick: int = 0
var round_number: int = 1
var turn_number: int = 1
var phase: Phase = Phase.INITIALIZING
var active_participant_index: int = 0
var state_revision: int = 0
var next_event_sequence: int = 1
var next_entity_serial: int = 1

var system: StarSystemState
var star: StarState
var planets: Array[PlanetState] = []
var orbits: Array[OrbitState] = []
var factions: Array[FactionState] = []
var participants: Array[ParticipantState] = []
var weapons: Array[WeaponState] = []
var projectiles: Array[ProjectileState] = []
var dynamic_events: Array[DynamicEventState] = []
## Primeira rodada em que um novo evento dinâmico pode ser sorteado.
var next_event_round: int = 1
var event_log: Array[DomainEvent] = []
## command_id -> resumo do resultado original (idempotência).
var processed_commands: Dictionary = {}
var processed_command_order: Array[StringName] = []
var result: MatchResult = null


static func phase_name(p: Phase) -> StringName:
	return StringName(Phase.keys()[p])


static func phase_from_name(n: String) -> int:
	return Phase.keys().find(n)


func allocate_entity_id() -> StringName:
	var id := StringName("ent_%06d" % next_entity_serial)
	next_entity_serial += 1
	return id


func is_finished() -> bool:
	return result != null


func active_participant() -> ParticipantState:
	return participants[active_participant_index]


func get_planet(id: StringName) -> PlanetState:
	for p in planets:
		if p.entity_id == id:
			return p
	return null


func get_orbit(id: StringName) -> OrbitState:
	for o in orbits:
		if o.entity_id == id:
			return o
	return null


func get_participant(id: StringName) -> ParticipantState:
	for p in participants:
		if p.entity_id == id:
			return p
	return null


func get_faction(id: StringName) -> FactionState:
	for f in factions:
		if f.entity_id == id:
			return f
	return null


func get_weapon(id: StringName) -> WeaponState:
	for w in weapons:
		if w.entity_id == id:
			return w
	return null


## Primeira arma do planeta (ordem de criação) ou null se o planeta não tiver arma.
func weapon_of_planet(planet_id: StringName) -> WeaponState:
	for w in weapons:
		if w.planet_id == planet_id:
			return w
	return null


func weapons_of_planet(planet_id: StringName) -> Array[WeaponState]:
	var out: Array[WeaponState] = []
	for w in weapons:
		if w.planet_id == planet_id:
			out.append(w)
	return out


func archetype_id_of_planet(planet_id: StringName) -> StringName:
	var p := get_planet(planet_id)
	var f := get_faction(p.owner_faction_id) if p != null else null
	return f.definition_id if f != null else &""


func active_events() -> Array[DynamicEventState]:
	var out: Array[DynamicEventState] = []
	for e in dynamic_events:
		if e.is_active(round_number):
			out.append(e)
	return out


func home_planet(participant_id: StringName) -> PlanetState:
	var part := get_participant(participant_id)
	return get_planet(part.home_planet_id) if part != null else null


func owner_participant_of_planet(planet_id: StringName) -> ParticipantState:
	for p in participants:
		if p.home_planet_id == planet_id:
			return p
	return null


func opponent_of(participant_id: StringName) -> ParticipantState:
	for p in participants:
		if p.entity_id != participant_id:
			return p
	return null


func planet_position(planet_id: StringName, tick: int, frac: float = 0.0) -> Vector2:
	var p := get_planet(planet_id)
	return OrbitalModel.position_at(get_orbit(p.orbit_id), star.position_uw, tick, frac)


func planet_velocity(planet_id: StringName, tick: int, frac: float = 0.0) -> Vector2:
	var p := get_planet(planet_id)
	return OrbitalModel.velocity_at(get_orbit(p.orbit_id), tick, frac)


func active_projectiles_of(participant_id: StringName) -> int:
	var n := 0
	for p in projectiles:
		if p.owner_participant_id == participant_id:
			n += 1
	return n
