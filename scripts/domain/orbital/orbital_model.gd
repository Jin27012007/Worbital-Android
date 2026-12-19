class_name OrbitalModel
extends RefCounted
## Órbitas circulares coplanares analíticas. A fase é calculada a partir de ticks inteiros
## (módulo do período), de modo que centenas de rodadas não acumulam deriva.


static func angle_at(orbit: OrbitState, tick: int, frac: float) -> float:
	var phase_ticks := posmod(tick - orbit.epoch_tick, orbit.period_ticks)
	return orbit.mean_anomaly_at_epoch_rad + TAU * (float(phase_ticks) + frac) / float(orbit.period_ticks)


## Expoente da espiral: a = a0·(1−s)^DECAY_POW. Pela 3ª lei, ω = ω0·(1−s)^(−1.5·DECAY_POW).
const DECAY_POW: float = 0.4


## Progresso s ∈ [0, 1] da espiral no instante (0 antes do colapso).
static func decay_progress(orbit: OrbitState, tick: int, frac: float = 0.0) -> float:
	if not orbit.is_decaying():
		return 0.0
	return clampf((float(tick - orbit.decay_t0) + frac) / float(orbit.decay_ticks), 0.0, 1.0)


## Raio atual da órbita (encolhe durante a espiral).
static func radius_at(orbit: OrbitState, tick: int, frac: float = 0.0) -> float:
	var s := decay_progress(orbit, tick, frac)
	if s <= 0.0:
		return orbit.semi_major_axis_uw
	return orbit.semi_major_axis_uw * pow(1.0 - s, DECAY_POW)


## Ângulo na espiral: contínuo com a órbita circular no tick do colapso e acelerando ao cair.
static func _decay_angle(orbit: OrbitState, tick: int, frac: float) -> float:
	var theta_c := angle_at(orbit, orbit.decay_t0, 0.0)
	var t := minf(float(tick - orbit.decay_t0) + frac, float(orbit.decay_ticks))
	var s := t / float(orbit.decay_ticks)
	var w0 := TAU / float(orbit.period_ticks)  # rad/tick
	return theta_c + w0 * float(orbit.decay_ticks) * (1.0 - pow(1.0 - s, DECAY_POW)) / DECAY_POW


static func position_at(orbit: OrbitState, parent_position: Vector2, tick: int, frac: float = 0.0) -> Vector2:
	if orbit.orbit_model == OrbitState.MODEL_INCURSION:
		return parent_position + track_position(orbit, tick, frac)
	if orbit.is_decaying() and float(tick - orbit.decay_t0) + frac > 0.0:
		var da := _decay_angle(orbit, tick, frac)
		return parent_position + Vector2(cos(da), sin(da)) * radius_at(orbit, tick, frac)
	var a := angle_at(orbit, tick, frac)
	return parent_position + Vector2(cos(a), sin(a)) * orbit.semi_major_axis_uw


static func angular_velocity(orbit: OrbitState) -> float:
	return TAU / SimConstants.ticks_to_seconds(float(orbit.period_ticks))


static func velocity_at(orbit: OrbitState, tick: int, frac: float = 0.0) -> Vector2:
	if orbit.orbit_model == OrbitState.MODEL_INCURSION:
		return track_velocity(orbit, tick, frac)
	if orbit.is_decaying() and float(tick - orbit.decay_t0) + frac > 0.0:
		var s := decay_progress(orbit, tick, frac)
		if s >= 1.0:
			return Vector2.ZERO
		var da := _decay_angle(orbit, tick, frac)
		var a0 := orbit.semi_major_axis_uw
		var per_s := 1.0 / SimConstants.DT  # ticks por segundo
		var rr := a0 * pow(1.0 - s, DECAY_POW)
		var r_dot := -DECAY_POW * a0 * pow(1.0 - s, DECAY_POW - 1.0) / float(orbit.decay_ticks) * per_s
		var th_dot := TAU / float(orbit.period_ticks) * pow(1.0 - s, -1.5 * DECAY_POW) * per_s
		var u := Vector2(cos(da), sin(da))
		return u * r_dot + Vector2(-u.y, u.x) * rr * th_dot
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
