class_name TrajectoryResult
extends RefCounted
## Resultado de uma prévia (consulta sem commit).

## HORIZON: a prévia parou no limite de horizonte sem colisão (voo continua na resolução real).
enum Outcome { HIT, OUT_OF_BOUNDS, EXPIRED, HORIZON }

var outcome: Outcome = Outcome.EXPIRED
var points: PackedVector2Array = PackedVector2Array()
var hit_body_id: StringName = &""
var end_tick: int = 0
var end_fraction: float = 0.0
var impact_position: Vector2 = Vector2.ZERO
var impact_velocity: Vector2 = Vector2.ZERO
var flight_ticks: int = 0
var closest_target_distance_uw: float = INF


func flight_seconds() -> float:
	return SimConstants.ticks_to_seconds(float(flight_ticks))
