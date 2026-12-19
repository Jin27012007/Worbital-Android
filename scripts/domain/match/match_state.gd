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
var minor_bodies: Array[MinorBodyState] = []
var ships: Array[ShipState] = []
var diplomacy: DiplomacyState = DiplomacyState.new()
## Modo de vitória e arena procedural (-1 = cenário fixo do catálogo).
var mode_id: StringName = &"mode.duel.classic"
var arena_seed: int = -1
## Sobrevivência: as IAs formam uma coalizão contra os humanos (não se atacam entre si).
var ai_coalition: bool = false
## Poços gravitacionais abertos por projetores de singularidade:
## {position: [x, y], mass_um, owner, start_round, end_round} (somente primitivos).
var gravity_wells: Array = []
## Relógio da partida (tempo de jogo, ms) e limite: ao estourar, a estrela entra em fúria solar
## (mata-mata: defesas desligadas, Energia abundante). A fúria é fixada numa rodada para o resto ser
## determinístico: o relógio só decide *quando* começa, no fim de um turno.
const DEFAULT_CLOCK_LIMIT_MS: int = 20 * 60 * 1000
var match_clock_ms: int = 0
var clock_limit_ms: int = DEFAULT_CLOCK_LIMIT_MS
var solar_fury_round: int = -1
## Corpos errantes vindos de fendas cósmicas (somente primitivos). Cada entrada: id, kind
## (main = intruso do modo Incursão, escort = errante extra da Incursão tripla, event = fenda
## aleatória, fragment = estilhaço), planet, invader (participante; vazio = errante neutro),
## target, status, rift, eta_tick, deflection_uw_s, end_round, end_tick, other, impact_frac,
## spawned, blocking, thrust_next_round. Ver IncursionRules.
var incursions: Array = []
## Compatibilidade: a entrada principal (o intruso do modo Incursão) ou {}. A leitura devolve a
## própria entrada (escrever nela altera o estado); atribuir troca/insere a principal.
var incursion: Dictionary:
	get:
		for e in incursions:
			if String(e.get("kind", "main")) == "main":
				return e
		return {}
	set(value):
		for i in incursions.size():
			if String(incursions[i].get("kind", "main")) == "main":
				if value.is_empty():
					incursions.remove_at(i)
				else:
					incursions[i] = value
				return
		if not value.is_empty():
			if not value.has("kind"):
				value["kind"] = "main"
			incursions.insert(0, value)
## objective_id -> participant_id de quem cumpriu primeiro.
var objectives_done: Dictionary = {}
## participant_id (String) -> {estatística: int} (somente primitivos).
var stats: Dictionary = {}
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


## Fúria solar em vigor (a partir da rodada em que o relógio estourou).
func is_solar_fury() -> bool:
	# O buraco negro apaga a estrela: sem tempestades solares depois do colapso.
	return solar_fury_round >= 0 and round_number >= solar_fury_round and not (star != null and star.is_black_hole())


func clock_remaining_ms() -> int:
	return maxi(0, clock_limit_ms - match_clock_ms) if clock_limit_ms > 0 else -1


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


## Primeiro adversário ainda ativo (no duelo, o único). Com vários, prefira `enemies_of`.
func opponent_of(participant_id: StringName) -> ParticipantState:
	var alive := enemies_of(participant_id)
	if not alive.is_empty():
		return alive[0]
	for p in participants:
		if p.entity_id != participant_id:
			return p
	return null


## Adversários ainda não eliminados, na ordem estável da partida.
func enemies_of(participant_id: StringName) -> Array[ParticipantState]:
	var out: Array[ParticipantState] = []
	var me := get_participant(participant_id)
	for p in participants:
		if p.entity_id != participant_id and not p.is_eliminated:
			if ai_coalition and me != null and me.is_ai() and p.is_ai():
				continue
			if diplomacy.are_allied(participant_id, p.entity_id):
				continue
			out.append(p)
	return out


## Todos os outros participantes vivos (aliados incluídos).
func others_alive(participant_id: StringName) -> Array[ParticipantState]:
	var out: Array[ParticipantState] = []
	for p in participants:
		if p.entity_id != participant_id and not p.is_eliminated:
			out.append(p)
	return out


## Partida com mais de dois participantes (todos contra todos): diplomacia bilateral desativada.
func is_multi() -> bool:
	return participants.size() > 2


## Planetas com dono (os neutros ficam fora de economia, eventos e reparos).
func owned_planets() -> Array[PlanetState]:
	var out: Array[PlanetState] = []
	for p in planets:
		if not p.is_neutral():
			out.append(p)
	return out


func planet_position(planet_id: StringName, tick: int, frac: float = 0.0) -> Vector2:
	return body_position(planet_id, tick, frac)


func planet_velocity(planet_id: StringName, tick: int, frac: float = 0.0) -> Vector2:
	return body_velocity(planet_id, tick, frac)


func get_minor_body(id: StringName) -> MinorBodyState:
	for b in minor_bodies:
		if b.entity_id == id:
			return b
	return null


func get_ship(id: StringName) -> ShipState:
	for s in ships:
		if s.entity_id == id:
			return s
	return null


func orbit_of_body(id: StringName) -> OrbitState:
	for o in orbits:
		if o.orbiter_body_id == id:
			return o
	return null


## Posição de qualquer corpo (estrela, planeta ou corpo menor) pela cadeia de órbitas.
func body_position(id: StringName, tick: int, frac: float = 0.0) -> Vector2:
	if id == star.entity_id:
		return star.position_uw
	var o := orbit_of_body(id)
	if o == null:
		return Vector2.ZERO
	return OrbitalModel.position_at(o, body_position(o.parent_body_id, tick, frac), tick, frac)


func body_velocity(id: StringName, tick: int, frac: float = 0.0) -> Vector2:
	if id == star.entity_id:
		return Vector2.ZERO
	var o := orbit_of_body(id)
	if o == null:
		return Vector2.ZERO
	return OrbitalModel.velocity_at(o, tick, frac) + body_velocity(o.parent_body_id, tick, frac)


func body_radius(id: StringName) -> float:
	if id == star.entity_id:
		return star.radius_uw
	var p := get_planet(id)
	if p != null:
		return p.radius_uw
	var b := get_minor_body(id)
	return b.radius_uw if b != null else 0.0


func ships_of(participant_id: StringName) -> Array[ShipState]:
	var out: Array[ShipState] = []
	for s in ships:
		if s.owner_participant_id == participant_id:
			out.append(s)
	return out


func bodies_owned_by(participant_id: StringName) -> Array[MinorBodyState]:
	var out: Array[MinorBodyState] = []
	for b in minor_bodies:
		if b.owner_participant_id == participant_id:
			out.append(b)
	return out


func active_projectiles_of(participant_id: StringName) -> int:
	var n := 0
	for p in projectiles:
		if p.owner_participant_id == participant_id:
			n += 1
	return n
