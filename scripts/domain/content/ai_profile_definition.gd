class_name AIProfileDefinition
extends ContentDefinition
## Dificuldade altera apenas a qualidade do planejamento (busca de mira e pesos),
## nunca recursos, dano ou informação.

@export var aim_angle_samples: int = 16
@export var aim_power_samples: int = 4
@export var aim_refine_passes: int = 2
## Estimativa após o horizonte da prévia: true = segue a gravidade (pública) da estrela; false = linha reta.
## A dificuldade melhora a estimativa, não a precisão (IA_E_FACOES §13).
@export var estimate_with_star_gravity: bool = true
@export var repair_core_threshold: float = 0.6
@export var weight_fire_hit: float = 70.0
@export var weight_fire_near_miss: float = 15.0
@export var weight_repair: float = 90.0
@export var weight_build: float = 30.0
@export var weight_research: float = 26.0
@export var energy_reserve: int = 10


func expected_namespace() -> String:
	return "ai"


func _validate_specific(r: ValidationResult, _c: ContentCatalog, p: String) -> void:
	if aim_angle_samples < 4 or aim_power_samples < 1 or aim_refine_passes < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".aim_samples")
	r.check_range(repair_core_threshold, 0.0, 1.0, p + ".repair_core_threshold")
