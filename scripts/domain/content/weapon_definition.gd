class_name WeaponDefinition
extends ContentDefinition
## Ficha universal de arma (SISTEMA_DE_COMBATE §7). A arma é concedida por uma estrutura;
## custos de disparo são pagos por tiro. Parâmetros independentes: dano, custo, velocidade,
## gravidade sentida, propulsão, guiagem, interceptabilidade e recarga.

const CLASSES: Array[StringName] = [&"ballistic", &"rocket", &"guided", &"energy"]
const DAMAGE_TYPES: Array[StringName] = [&"kinetic", &"explosive", &"energy"]

@export var weapon_class: StringName = &"ballistic"
@export var damage_type: StringName = &"kinetic"
@export var base_damage: int = 25
@export var energy_cost: int = 10
@export var metal_cost: int = 0
@export var min_speed_uw_s: float = 70.0
@export var max_speed_uw_s: float = 240.0
@export var projectile_lifetime_ticks: int = 900
@export var spawn_offset_uw: float = 2.0
@export var max_active_projectiles_per_owner: int = 3
## Rodadas de espera após um disparo desta instância (0 = pode disparar toda rodada).
@export var cooldown_rounds: int = 0
## Dispersão conhecida (SISTEMA_DE_COMBATE §93, ESPECIFICACOES §117): semiângulo máximo, em graus,
## somado ao ângulo escolhido. O desvio sai de um fluxo de RNG da partida, registrado e reproduzível.
@export var dispersion_deg: float = 0.0
@export_group("Voo")
## Fração da gravidade sentida (1 = balístico; 0 = feixe em linha reta).
@export var gravity_scale: float = 1.0
## Propulsão ao longo da velocidade durante os primeiros `thrust_ticks`.
@export var thrust_accel_uw_s2: float = 0.0
@export var thrust_ticks: int = 0
## Correção máxima de rumo em direção ao alvo indicado (0 = sem guiagem).
@export var guidance_turn_rate_rad_s: float = 0.0
## Pode ser destruída por defesas automáticas (antiaéreo/interceptor).
@export var interceptable: bool = false
## Fator de arrasto atmosférico (1 = munição física; 0 = feixe). FISICA_PLANETARIA §4.
@export var drag_factor: float = 1.0
@export_group("Munição")
## Munições aceitas; a primeira é a padrão. Vazio = sem escolha de munição.
@export var ammo_ids: PackedStringArray = PackedStringArray()


func expected_namespace() -> String:
	return "weapon"


func speed_for_power(power: float) -> float:
	return lerpf(min_speed_uw_s, max_speed_uw_s, clampf(power, 0.0, 1.0))


func is_guided() -> bool:
	return guidance_turn_rate_rad_s > 0.0


func _validate_specific(r: ValidationResult, c: ContentCatalog, p: String) -> void:
	if not CLASSES.has(weapon_class):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".weapon_class", weapon_class)
	if not DAMAGE_TYPES.has(damage_type):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".damage_type", damage_type)
	if base_damage <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".base_damage")
	if energy_cost < 0 or metal_cost < 0 or cooldown_rounds < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".cost")
	r.check_positive(min_speed_uw_s, p + ".min_speed_uw_s")
	r.check_positive(max_speed_uw_s, p + ".max_speed_uw_s")
	if max_speed_uw_s < min_speed_uw_s:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".max_speed_uw_s", "menor que min")
	if projectile_lifetime_ticks <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".projectile_lifetime_ticks")
	r.check_non_negative(spawn_offset_uw, p + ".spawn_offset_uw")
	r.check_range(gravity_scale, 0.0, 1.0, p + ".gravity_scale")
	r.check_non_negative(thrust_accel_uw_s2, p + ".thrust_accel_uw_s2")
	r.check_non_negative(guidance_turn_rate_rad_s, p + ".guidance_turn_rate_rad_s")
	if thrust_ticks < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".thrust_ticks")
	r.check_range(drag_factor, 0.0, 2.0, p + ".drag_factor")
	for a in ammo_ids:
		if not c.has_definition_of(StringName(a), AmmoDefinition):
			r.add_error(&"ERR_BROKEN_REFERENCE", p + ".ammo_ids", a)
	if max_active_projectiles_per_owner <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".max_active_projectiles_per_owner")
