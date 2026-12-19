class_name StarCollapseRules
extends RefCounted
## Estrela destrutível: o bombardeio zera a integridade e a estrela colapsa num buraco negro.
## O horizonte é menor que a estrela, a massa cresce e todas as órbitas da estrela viram
## espirais (redemoinho) que começam lentas e aceleram até engolir o corpo.

## Raio do horizonte de eventos em relação ao raio da estrela.
const HORIZON_FRACTION: float = 0.3
## Massa do buraco negro em relação à da estrela (projéteis curvam mais perto dele).
const MASS_FACTOR: float = 1.5
## Captura: o corpo é engolido quando a borda chega a este múltiplo do horizonte.
const CAPTURE_HORIZONS: float = 1.5
## Duração da espiral, em rodadas: a órbita mais interna (~500 UW) cai em ROUNDS_BASE rodadas
## e cada 270 UW a mais somam ROUNDS_PER_STEP.
const ROUNDS_BASE: float = 5.0
const ROUNDS_PER_STEP: float = 3.0


static func decay_ticks(state: MatchState, a0: float, alive: int) -> int:
	var rounds := ROUNDS_BASE + ROUNDS_PER_STEP * maxf(0.0, a0 - 500.0) / 270.0
	return maxi(state.turn_physics_ticks, int(round(rounds * float(maxi(1, alive)) * float(state.turn_physics_ticks))))


static func capture_radius(state: MatchState, body_radius: float) -> float:
	return state.star.radius_uw * CAPTURE_HORIZONS + body_radius


## Rodadas estimadas até a captura de um corpo (para a HUD); -1 sem espiral.
static func rounds_left(state: MatchState, orbit: OrbitState, body_radius: float) -> float:
	if not orbit.is_decaying():
		return -1.0
	var cap := capture_radius(state, body_radius)
	var s_cap := 1.0 - pow(clampf(cap / orbit.semi_major_axis_uw, 0.0, 1.0), 1.0 / OrbitalModel.DECAY_POW)
	var t_cap := float(orbit.decay_t0) + s_cap * float(orbit.decay_ticks)
	var alive := 0
	for p in state.participants:
		if not p.is_eliminated:
			alive += 1
	return maxf(0.0, (t_cap - float(state.simulation_tick)) / float(state.turn_physics_ticks * maxi(1, alive)))
