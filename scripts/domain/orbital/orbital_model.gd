class_name OrbitalModel
extends RefCounted
## Órbitas circulares coplanares analíticas. A fase é calculada a partir de ticks inteiros
## (módulo do período), de modo que centenas de rodadas não acumulam deriva.


static func angle_at(orbit: OrbitState, tick: int, frac: float) -> float:
	var phase_ticks := posmod(tick - orbit.epoch_tick, orbit.period_ticks)
	return orbit.mean_anomaly_at_epoch_rad + TAU * (float(phase_ticks) + frac) / float(orbit.period_ticks)


static func position_at(orbit: OrbitState, parent_position: Vector2, tick: int, frac: float = 0.0) -> Vector2:
	if orbit.orbit_model == OrbitState.MODEL_INCURSION:
		return parent_position + track_position(orbit, tick, frac)
	var a := angle_at(orbit, tick, frac)
	return parent_position + Vector2(cos(a), sin(a)) * orbit.semi_major_axis_uw


static func angular_velocity(orbit: OrbitState) -> float:
	return TAU / SimConstants.ticks_to_seconds(float(orbit.period_ticks))


static func velocity_at(orbit: OrbitState, tick: int, frac: float = 0.0) -> Vector2:
	if orbit.orbit_model == OrbitState.MODEL_INCURSION:
		return track_velocity(orbit, tick, frac)
	var a := angle_at(orbit, tick, frac)
	return Vector2(-sin(a), cos(a)) * orbit.semi_major_axis_uw * angular_velocity(orbit)


## Trajetória retilínea da incursão (relativa ao pai). Impulso do tick tᵢ vale a partir de tᵢ + 1.
static func track_position(orbit: OrbitState, tick: int, frac: float = 0.0) -> Vector2:
	var p := orbit.track_p0 + orbit.track_v * ((float(tick - orbit.track_t0) + frac) * SimConstants.DT)
	for imp in orbit.impulses:
		var dt := float(tick - int(imp[0]) - 1) + frac
		if dt > 0.0:
			p += Vector2(float(imp[1]), float(imp[2])) * (dt * SimConstants.DT)
	return p


static func track_velocity(orbit: OrbitState, tick: int, frac: float = 0.0) -> Vector2:
	var v := orbit.track_v
	for imp in orbit.impulses:
		if float(tick - int(imp[0]) - 1) + frac > 0.0:
			v += Vector2(float(imp[1]), float(imp[2]))
	return v
