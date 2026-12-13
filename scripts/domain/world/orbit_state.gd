class_name OrbitState
extends RefCounted
## Órbita controlada analítica. Posição e velocidade são derivadas, nunca armazenadas.

const MODEL_CIRCULAR: StringName = &"circular"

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


func to_dict() -> Dictionary:
	return {
		"entity_id": String(entity_id), "orbit_model": String(orbit_model),
		"parent_body_id": String(parent_body_id), "orbiter_body_id": String(orbiter_body_id),
		"semi_major_axis_uw": semi_major_axis_uw, "eccentricity": eccentricity,
		"inclination_rad": inclination_rad, "ascending_node_rad": ascending_node_rad,
		"argument_of_periapsis_rad": argument_of_periapsis_rad,
		"mean_anomaly_at_epoch_rad": mean_anomaly_at_epoch_rad,
		"epoch_tick": epoch_tick, "period_ticks": period_ticks,
	}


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
	return o
