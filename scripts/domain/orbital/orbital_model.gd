class_name OrbitalModel
extends RefCounted
## Órbitas circulares coplanares analíticas. A fase é calculada a partir de ticks inteiros
## (módulo do período), de modo que centenas de rodadas não acumulam deriva.


static func angle_at(orbit: OrbitState, tick: int, frac: float) -> float:
	var phase_ticks := posmod(tick - orbit.epoch_tick, orbit.period_ticks)
	return orbit.mean_anomaly_at_epoch_rad + TAU * (float(phase_ticks) + frac) / float(orbit.period_ticks)


static func position_at(orbit: OrbitState, parent_position: Vector2, tick: int, frac: float = 0.0) -> Vector2:
	var a := angle_at(orbit, tick, frac)
	return parent_position + Vector2(cos(a), sin(a)) * orbit.semi_major_axis_uw


static func angular_velocity(orbit: OrbitState) -> float:
	return TAU / SimConstants.ticks_to_seconds(float(orbit.period_ticks))


static func velocity_at(orbit: OrbitState, tick: int, frac: float = 0.0) -> Vector2:
	var a := angle_at(orbit, tick, frac)
	return Vector2(-sin(a), cos(a)) * orbit.semi_major_axis_uw * angular_velocity(orbit)
