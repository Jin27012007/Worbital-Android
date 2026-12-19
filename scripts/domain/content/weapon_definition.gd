class_name WeaponDefinition
extends ContentDefinition
## Ficha universal de arma (SISTEMA_DE_COMBATE §7). A arma é concedida por uma estrutura;
## custos de disparo são pagos por tiro. Parâmetros independentes: dano, custo, velocidade,
## gravidade sentida, propulsão, guiagem, interceptabilidade e recarga.

const CLASSES: Array[StringName] = [&"ballistic", &"rocket", &"guided", &"energy", &"gravitic"]
## Tipos de dano (SISTEMA_DE_COMBATE §5.4). Efeitos em CombatRules: parte que vai à estrutura
## atingida, estilhaços nos slots vizinhos, multiplicadores no escudo e no núcleo.
const DAMAGE_TYPES: Array[StringName] = [&"kinetic", &"explosive", &"energy", &"thermal", &"electromagnetic", &"seismic"]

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
@export_group("Impacto")
## Parte do dano que ignora o escudo (soma-se à da munição, limitada a 60%).
@export var shield_bypass_pct: int = 0
## Parte do dano que vai à estrutura do slot atingido (-1 = a do tipo de dano).
@export var structure_share_pct: int = -1
## Estilhaços: % do dano que atinge cada estrutura vizinha (-1 = a do tipo de dano) e alcance em slots.
@export var splash_pct: int = -1
@export var splash_radius_slots: int = 1
## Espoleta de proximidade: detona a esta distância (UW) da superfície de um planeta que não o de origem.
## O dano cai até 60% na borda do raio. 0 = só no contato.
@export var proximity_fuse_uw: float = 0.0
## Pulso eletromagnético: rodadas em que o planeta atingido fica sem recarga de escudo e sem
## interceptação, com dispersão +50% (SISTEMA_DE_COMBATE §13). Não acumula: renova.
@export var emp_rounds: int = 0
## Projetor de singularidade: onde o projétil termina (impacto ou fim do tempo de voo) abre um poço
## gravitacional com esta massa (UM), ativo a partir da rodada seguinte por `gravity_well_rounds`.
@export var gravity_well_um: float = 0.0
@export var gravity_well_rounds: int = 0
## Incursão: empurrão no planeta errante por ponto de dano (multiplicador). -1 = o do tipo de dano
## (cinético 1, explosivo 1,2, sísmico 1,5, térmico/energia 0,35, EMP 0), triplicado nas armas gravíticas.
## Armas de desvio (aríete, carga de empuxo, laser de ablação) têm o próprio valor.
@export var deflection_factor: float = -1.0
@export_group("Salva")
## Projéteis por disparo (enxame). Cada um tem o dano base; espalhados em leque de `salvo_spread_deg`.
@export var projectiles_per_shot: int = 1
@export var salvo_spread_deg: float = 0.0
@export_group("Munição")
## Munições aceitas; a primeira é a padrão. Vazio = sem escolha de munição.
@export var ammo_ids: PackedStringArray = PackedStringArray()


func expected_namespace() -> String:
	return "weapon"


func speed_for_power(power: float) -> float:
	return lerpf(min_speed_uw_s, max_speed_uw_s, clampf(power, 0.0, 1.0))


const DEFLECTION_BY_TYPE: Dictionary = {&"kinetic": 1.0, &"explosive": 1.2, &"seismic": 1.5, &"thermal": 0.35,
	&"energy": 0.35, &"electromagnetic": 0.0}


## Multiplicador de empurrão na Incursão (ver `deflection_factor`).
func deflection_strength() -> float:
	if deflection_factor >= 0.0:
		return deflection_factor
	var k := float(DEFLECTION_BY_TYPE.get(damage_type, 1.0))
	return k * 3.0 if weapon_class == &"gravitic" else k


func is_guided() -> bool:
	return guidance_turn_rate_rad_s > 0.0


## Dano nominal de uma salva inteira (para ordenar armas e para a HUD).
func salvo_damage() -> int:
	return base_damage * maxi(1, projectiles_per_shot)


## Desvio fixo de cada projétil da salva em relação ao ângulo escolhido (rad), simétrico.
func salvo_offset_rad(index: int) -> float:
	if projectiles_per_shot <= 1:
		return 0.0
	var half := float(projectiles_per_shot - 1) * 0.5
	return deg_to_rad(salvo_spread_deg) * (float(index) - half) / half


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
	# > 1: projéteis pesados "atraídos" pelos corpos (torpedo gravitacional); < 0: repelidos (canhão repulsor).
	r.check_range(gravity_scale, -1.5, 2.5, p + ".gravity_scale")
	if gravity_well_um < 0.0 or (gravity_well_um > 0.0) != (gravity_well_rounds > 0) or gravity_well_rounds > 4:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".gravity_well")
	if shield_bypass_pct < 0 or shield_bypass_pct > 60 or structure_share_pct > 100 or splash_pct > 100:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".impact")
	if splash_radius_slots < 0 or splash_radius_slots > 3 or emp_rounds < 0 or emp_rounds > 2:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".impact")
	r.check_non_negative(proximity_fuse_uw, p + ".proximity_fuse_uw")
	if deflection_factor != -1.0:
		r.check_range(deflection_factor, 0.0, 6.0, p + ".deflection_factor")
	if projectiles_per_shot < 1 or projectiles_per_shot > 8 or projectiles_per_shot > max_active_projectiles_per_owner:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".projectiles_per_shot")
	r.check_range(salvo_spread_deg, 0.0, 20.0, p + ".salvo_spread_deg")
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
