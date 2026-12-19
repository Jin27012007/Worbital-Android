class_name OrbitState
extends RefCounted
## Órbita controlada analítica. Posição e velocidade são derivadas, nunca armazenadas.

const MODEL_CIRCULAR: StringName = &"circular"
## Incursão: planeta errante em linha reta a partir de uma fenda, desviado por impulsos.
## Posição = pai + p0 + v·t + Σ Δv·(t − tᵢ) para cada impulso já aplicado.
const MODEL_INCURSION: StringName = &"incursion"

var entity_id: StringName
var orbit_model: StringName = MODEL_CIRCULAR
var parent_body_id: StringName
var orbiter_body_id: StringName
var semi_major_axis_uw: float
var eccentricity: float = 0.0
var inclination_rad: float = 0.0
var ascending_node_rad: float = 0.0
var argument_of_periapsis_rad: float = 0.0
var mean_anomaly_at_epoch_rad: float = 0.0
var epoch_tick: int = 0
var period_ticks: int = 1
## Somente no modelo de incursão (UW, UW/s, tick de partida e impulsos [[tick, dvx, dvy], ...]).
var track_p0: Vector2 = Vector2.ZERO
var track_v: Vector2 = Vector2.ZERO
var track_t0: int = 0
var impulses: Array = []
## Espiral para o buraco negro (só órbitas da estrela): a partir de `decay_t0` o raio encolhe
## em `decay_ticks` ticks (a = a0·(1−s)^0.4, ângulo pela 3ª lei de Kepler). -1 = órbita estável.
var decay_t0: int = -1
var decay_ticks: int = 0


func is_decaying() -> bool:
	return decay_t0 >= 0 and decay_ticks > 0


func is_incursion() -> bool:
	return orbit_model == MODEL_INCURSION


## Impulso aplicado a partir do fim do `tick` (não muda o passado nem o tick em curso).
func add_impulse(tick: int, dv: Vector2) -> void:
	impulses.append([tick, dv.x, dv.y])


func to_dict() -> Dictionary:
	var d := {
		"entity_id": String(entity_id), "orbit_model": String(orbit_model),
		"parent_body_id": String(parent_body_id), "orbiter_body_id": String(orbiter_body_id),
		"semi_major_axis_uw": semi_major_axis_uw, "eccentricity": eccentricity,
		"inclination_rad": inclination_rad, "ascending_node_rad": ascending_node_rad,
		"argument_of_periapsis_rad": argument_of_periapsis_rad,
		"mean_anomaly_at_epoch_rad": mean_anomaly_at_epoch_rad,
		"epoch_tick": epoch_tick, "period_ticks": period_ticks,
	}
	if is_incursion():
		d["track_p0"] = [track_p0.x, track_p0.y]
		d["track_v"] = [track_v.x, track_v.y]
		d["track_t0"] = track_t0
		d["impulses"] = impulses.duplicate(true)
	if is_decaying():
		d["decay_t0"] = decay_t0
		d["decay_ticks"] = decay_ticks
	return d


static func from_dict(d: Dictionary) -> OrbitState:
	var o := OrbitState.new()
	o.entity_id = StringName(d.get("entity_id", ""))
	o.orbit_model = StringName(d.get("orbit_model", ""))
	o.parent_body_id = StringName(d.get("parent_body_id", ""))
	o.orbiter_body_id = StringName(d.get("orbiter_body_id", ""))
	o.semi_major_axis_uw = float(d.get("semi_major_axis_uw", NAN))
	o.eccentricity = float(d.get("eccentricity", NAN))
	o.inclination_rad = float(d.get("inclination_rad", NAN))
	o.ascending_node_rad = float(d.get("ascending_node_rad", NAN))
	o.argument_of_periapsis_rad = float(d.get("argument_of_periapsis_rad", NAN))
	o.mean_anomaly_at_epoch_rad = float(d.get("mean_anomaly_at_epoch_rad", NAN))
	o.epoch_tick = int(d.get("epoch_tick", -1))
	o.period_ticks = int(d.get("period_ticks", 0))
	if o.is_incursion():
		var p0: Array = d.get("track_p0", [0.0, 0.0])
		var v: Array = d.get("track_v", [0.0, 0.0])
		o.track_p0 = Vector2(float(p0[0]), float(p0[1]))
		o.track_v = Vector2(float(v[0]), float(v[1]))
		o.track_t0 = int(d.get("track_t0", 0))
		for imp in d.get("impulses", []):
			o.impulses.append([int(imp[0]), float(imp[1]), float(imp[2])])
	o.decay_t0 = int(d.get("decay_t0", -1))
	o.decay_ticks = int(d.get("decay_ticks", 0))
	return o
