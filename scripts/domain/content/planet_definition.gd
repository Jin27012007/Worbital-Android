class_name PlanetDefinition
extends ContentDefinition
## Ficha física do planeta (FISICA_PLANETARIA §3–7, P0/P2). Massa e raio são a fonte;
## densidade e gravidade superficial são derivadas (nunca modificadores arbitrários).
## A composição define recursos locais e resistência moderada do núcleo; a atmosfera
## gera arrasto apenas no simulador de projéteis (mesma função da prévia).

const COMPOSITIONS: Array[StringName] = [&"rocky", &"metallic", &"icy", &"oceanic", &"volcanic", &"carbonaceous"]
const MAGNETIC_FIELDS: Array[StringName] = [&"none", &"weak", &"moderate", &"strong"]
## Planeta de referência para "g" e densidade relativas exibidas na ficha.
const REFERENCE_MASS_UM: float = 30000.0
const REFERENCE_RADIUS_UW: float = 26.0
## Altura da atmosfera simulada, em fração do raio sólido.
const ATMOSPHERE_HEIGHT_FRACTION: float = 0.35

@export var base_mass_um: float = 1.0
@export var base_radius_uw: float = 1.0
@export var build_slots: int = 3
@export_group("Ficha física")
@export var composition: StringName = &"rocky"
@export var secondary_composition: StringName = &""
## Pressão na superfície em atmosferas de referência (0 = sem atmosfera).
@export var atmosphere_pressure_atm: float = 0.0
@export var temperature_c: int = 15
@export var magnetic_field: StringName = &"weak"
@export_range(0, 90) var water_coverage_pct: int = 0
@export var axial_tilt_deg: float = 0.0
## Rotação da superfície (ticks por volta). Os slots acompanham a rotação: a posição do
## impacto define qual estrutura é atingida.
@export var rotation_period_ticks: int = 2400
@export_group("Composição aplicada")
## Bônus fixos por estrutura produtora (recursos locais da composição).
@export var mine_bonus: int = 0
@export var reactor_bonus: int = 0
@export var laboratory_bonus: int = 0
## Pontos percentuais de redução (+) ou aumento (−) do dano que chega ao núcleo; |v| ≤ 15.
@export var core_resistance_pct: int = 0
@export_group("Visual")
@export var base_color: Color = Color(0.3, 0.6, 1.0)
@export var accent_color: Color = Color(0.8, 0.9, 1.0)


func expected_namespace() -> String:
	return "planet"


func surface_gravity_rel() -> float:
	return (base_mass_um / (base_radius_uw * base_radius_uw)) / (REFERENCE_MASS_UM / (REFERENCE_RADIUS_UW * REFERENCE_RADIUS_UW))


func density_rel() -> float:
	return (base_mass_um / pow(base_radius_uw, 3.0)) / (REFERENCE_MASS_UM / pow(REFERENCE_RADIUS_UW, 3.0))


static func atmosphere_category(pressure: float) -> StringName:
	if pressure < 0.01:
		return &"none"
	if pressure < 0.2:
		return &"thin"
	if pressure <= 1.2:
		return &"moderate"
	return &"dense"


static func environment_category(temp_c: int) -> StringName:
	if temp_c < -100:
		return &"cryogenic"
	if temp_c < -20:
		return &"frozen"
	if temp_c <= 45:
		return &"temperate"
	if temp_c <= 150:
		return &"hot"
	return &"extreme"


## Redução percentual de penalidades eletromagnéticas (tempestade iônica) pelo campo magnético.
static func magnetic_protection_pct(field: StringName) -> int:
	match field:
		&"weak":
			return 25
		&"moderate":
			return 50
		&"strong":
			return 75
	return 0


func _validate_specific(r: ValidationResult, _c: ContentCatalog, p: String) -> void:
	r.check_positive(base_mass_um, p + ".base_mass_um")
	r.check_positive(base_radius_uw, p + ".base_radius_uw")
	if build_slots < 0 or build_slots > 12:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".build_slots")
	if not COMPOSITIONS.has(composition):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".composition", composition)
	if not String(secondary_composition).is_empty() and (not COMPOSITIONS.has(secondary_composition) or secondary_composition == composition):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".secondary_composition", secondary_composition)
	if not MAGNETIC_FIELDS.has(magnetic_field):
		r.add_error(&"ERR_UNKNOWN_ENUM", p + ".magnetic_field", magnetic_field)
	r.check_range(atmosphere_pressure_atm, 0.0, 3.0, p + ".atmosphere_pressure_atm")
	r.check_range(axial_tilt_deg, 0.0, 45.0, p + ".axial_tilt_deg")
	if rotation_period_ticks <= 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".rotation_period_ticks")
	if absi(core_resistance_pct) > 15 or mine_bonus < 0 or reactor_bonus < 0 or laboratory_bonus < 0:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".composition_effects")
	# Gravidade e densidade dentro das faixas de design (FISICA_PLANETARIA §3).
	var dens := density_rel()
	if dens < 0.5 or dens > 1.8:
		r.add_error(&"ERR_OUT_OF_RANGE", p + ".density", "%.2f fora de 0,5–1,8" % dens)
